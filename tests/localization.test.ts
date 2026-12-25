import assert from "assert";
import { createHash } from "crypto";
import { readJsonSync } from "fs-extra";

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

function checkEdition(edition: Edition, file: string) {
    const save: Save = readJsonSync(file);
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
        const data = JSON.stringify(normalize(save));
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
}

const paths = process.argv.slice(2);
if (paths.length !== 0 && paths.length !== 2) throw new Error("Provide both EN and RU save paths");
const root = "docs/generated/localization-baseline";
checkEdition("EN", paths[0] || root + "/EN/WarOfTheRing.json");
checkEdition("RU", paths[1] || root + "/RU/WarOfTheRing.json");
