import assert from "assert";
import { createHash } from "crypto";
import { readFileSync, readJsonSync } from "fs-extra";
import { readProfile, resolveProfile } from "../src/localization";
import { localizePositions } from "../src/localizedPositions";

// Frozen before migration. Preserve every array order, including decks and nested objects.
const baselines = {
    EN: {
        hash: "38130272e0b9e613ed5536d926c1c5805acad33da641c06a51b24685738b5074",
        x: 14.87,
        z: 15.15,
    },
    RU: {
        hash: "48fdc5942d488f115191a52f7daad14f77db92ab9cfc5e84e9f1f56df6d7f3d4",
        x: 13.3787,
        z: 14.9951,
    },
};

function normalize(value: unknown): unknown {
    if (typeof value === "string") return value.replace(/\r\n/g, "\n");
    if (Array.isArray(value)) return value.map(normalize);
    if (!value || typeof value !== "object") return value;
    const fields = value as Record<string, unknown>;
    const result: Record<string, unknown> = {};
    for (const key of Object.keys(fields).sort()) result[key] = normalize(fields[key]);
    return result;
}

interface Save {
    LuaScript: string;
    ObjectStates: {
        GUID: string;
        LuaScript: string;
        CustomImage?: { ImageURL: string };
        CustomPDF?: { PDFUrl: string };
    }[];
}

interface Asset {
    url: string;
    uses: { kind: string; guid: string }[];
}

type Edition = keyof typeof baselines;

function assetsFor(edition: Edition): Asset[] {
    return readJsonSync(`docs/asset-checks/2026-12-25/${edition}.json`).assets;
}

function mapUrl(assets: Asset[]) {
    const maps = assets.filter((a) => a.uses.some((u) => u.guid === "034932"));
    assert.strictEqual(maps.length, 1);
    return maps[0].url;
}

async function checkEdition(edition: Edition, file: string, english?: Save) {
    const byGuid = new Map<string, unknown>();
    const save: Save = JSON.parse(readFileSync(file, "utf8"), (_, item) => {
        if (item?.GUID) byGuid.set(item.GUID, item);
        return item;
    });
    const expected = baselines[edition];
    const objects = new Map(save.ObjectStates.map((o) => [o.GUID, o]));
    const board = objects.get("034932")!.CustomImage!;
    const panel = objects.get("6158a0")!;
    const assets = assetsFor(edition);
    const position =
        /Name = "Thranduil: King of the Woodland Realm",\s*Position = \{\s*x = ([\d.]+),\s*y = ([\d.]+),\s*z = ([\d.]+),/;

    function verify() {
        assert.strictEqual(board.ImageURL, mapUrl(assets), edition + " map 034932");
        const match = position.exec(panel.LuaScript);
        assert.deepStrictEqual(
            match && match.slice(1).map(Number),
            [expected.x, 0.96, expected.z],
            edition + " Thranduil"
        );
        const normalized = normalize(save) as Save;
        if (edition === "RU") {
            // The common TFoE module has one extra blank line relative to a9c735c.
            normalized.LuaScript = normalized.LuaScript.replace(
                /(EreborSettlement\.setRotation\(\{ 0, 180, 0 \}\)\n)\n(?= +local ereborPosition = ereborStrongholdPosition)/,
                "$1"
            );
        }
        const data = JSON.stringify(normalized);
        for (const asset of assets) {
            for (const use of asset.uses) {
                if (use.kind === "pdf") {
                    assert.strictEqual(
                        objects.get(use.guid)?.CustomPDF?.PDFUrl,
                        asset.url,
                        edition + " PDF " + use.guid
                    );
                }
            }
            assert.strictEqual(data.split(asset.url).length - 1, asset.uses.length, asset.url);
        }
        const hash = createHash("sha256").update(data).digest("hex");
        assert.strictEqual(hash, expected.hash, edition + " save differs from baseline");
    }

    verify();
    const profile = await readProfile(edition.toLowerCase());
    // Both P2L tables predate the translated 3D seat labels.
    const seats = (await readProfile("en")).values;
    // P2L predates publication of the Russian card faces and faction tiles.
    const frozenFaces = new Map<string, string>(edition === "RU" ? Object.entries({
        ...readJsonSync("tool/python/atlas_templates.json"),
        ...readJsonSync("tests/factionTileUrls.json"),
    }) : []);
    const result = await resolveProfile("mod/src/WarOfTheRing.json", profile);
    for (const [key, guid, field] of profile.bindings) {
        if (field === "reference") continue; // Only present in the source manifest.
        const owner = guid === "save" ? save : byGuid.get(guid);
        const actual = field
            .split(".")
            .reduce((value: unknown, part) => (value as Record<string, unknown>)[part], owner);
        // The frozen EN save predates the Game Name correction. Its full hash is checked above.
        const expectedValue = edition === "EN" && key === "save.GameMode"
            ? "Р’РѕР№РЅР° РљРѕР»СЊС†Р° (War of the Ring)"
            : key.startsWith("seat.") ? seats.get(key) : frozenFaces.get(key) ?? profile.values.get(key);
        assert.strictEqual(actual, expectedValue, `${edition} ${key} ${guid}.${field}`);
    }
    // The old RU Erebor controller omits one blank line after setRotation.
    const lua = (text: string) =>
        text
            .replace(/\r\n/g, "\n")
            .replace(/\n\n(?= +local ereborPosition = ereborStrongholdPosition)/, "\n")
            .trim();
    const scripts = [save, ...save.ObjectStates].map((item) => lua(item.LuaScript || ""));
    // Apply today's profile to the EN modules from the same frozen revision as the save.
    const base = english || save;
    const baseScripts = [base.LuaScript, base.ObjectStates.find((o) => o.GUID === "6158a0")!.LuaScript];
    for (const name of Array.from(result.scripts.keys())) {
        const marker = "----#include !/" + name.replace(/\.ttslua$/, "");
        const parts = baseScripts.join("\n").split(marker);
        assert.strictEqual(parts.length, 3, name);
        // The frozen module used the name as its first field, before roles were introduced.
        const title = 'Name = "Thranduil: King of the Woodland Realm"';
        const role = 'Role = "Thranduil"';
        const legacy = name === "CharacterSpawnController.ttslua";
        const input = legacy ? parts[1].replace(title, role) : parts[1];
        const positioned = localizePositions(name, input, (key) => profile.values.get(key) as number);
        const source = legacy ? positioned.replace(role, title) : positioned;
        assert.ok(
            scripts.some((script) => script.includes(lua(source))),
            edition + " " + name
        );
    }
    const other = edition === "EN" ? "RU" : "EN";
    const image = board.ImageURL;
    board.ImageURL = mapUrl(assetsFor(other));
    assert.throws(verify, /map 034932/);
    board.ImageURL = image;
    const script = panel.LuaScript;
    panel.LuaScript = script.replace(position, (block, x) =>
        block.replace(x, String(baselines[other].x))
    );
    assert.throws(verify, /Thranduil/);
    panel.LuaScript = script;
    console.info(`${edition}: baseline matches, map and Thranduil substitutions detected`);
    return save;
}

const paths = process.argv.slice(2);
if (paths.length !== 0 && paths.length !== 2) throw new Error("Provide both EN and RU save paths");
const root = "docs/generated/localization-baseline";
async function main() {
    const english = await checkEdition("EN", paths[0] || root + "/EN/WarOfTheRing.json");
    await checkEdition("RU", paths[1] || root + "/RU/WarOfTheRing.json", english);
}

main().catch((error) => {
    console.error(error);
    process.exitCode = 1;
});
