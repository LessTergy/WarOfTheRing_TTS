import assert from "assert";
import { createHash } from "crypto";
import fs from "fs-extra";
import os from "os";
import path from "path";
import { compileLocalized } from "../src/compileLocalized";
import { readProfile, resolveProfile } from "../src/localization";
import { localizePanel, rollXml } from "../src/panelText";

const { test, mock } = require("node:test");

// Keep current edition checks separate from the frozen P2L saves.
const controls = {
    en: {
        rest: "69c428409eef4e4161109149d40293ccb6c85ae5184147348f785937358bbb38",
        panel: "d6cc2c3340f2bc370aad225f10edeab3932e9b5689c11d8afad31067ab4bbbb8",
        preferences: "ab7a01aad6bbc3a6166103cf16c047b367098df0000ffeb9eccb9f033b6eeb91"
    },
    ru: {
        rest: "f2e9a1abfb44bee7832a38d03762d3e4d67d955c0c2fd524a72b98f4c6baffae",
        panel: "45af0c99153a35be04e72ba6faa9c3f938948ea5dff208b6897c0157deeea0ba",
        preferences: "14f396168b2b23dc08a37035b77d3480eae260c00dbd4dc203f44c7cc7cf1dbf"
    }
};

// Compare the compiled cards with the catalog independently of the name builder.
function verifyEventNames(language: keyof typeof controls, objects: any[]) {
    const { cards } = fs.readJsonSync("mod/locales/cards/catalog.json");
    const events = Object.keys(cards).filter(key => cards[key].layout === "event");
    assert.strictEqual(events.length, 145);
    for (const key of events) {
        const [deck, guid, id] = key.split("/");
        const entries = deck === guid ? objects : objects.find(o => o.GUID === deck)?.ContainedObjects;
        const matches = entries?.filter((item: any) => item.GUID === guid && item.CardID === Number(id));
        assert.strictEqual(matches?.length, 1, key);
        const card = cards[key];
        const heading = (field: string) => {
            if (language === "ru") return card.ru[field];
            const value = card.fields.find((item: any) => item.field === field);
            return value.text ?? value.draft;
        };
        const title = heading("title");
        const combat = heading("combatTitle");
        assert.ok(title && combat && title !== combat, key);
        assert.strictEqual(matches[0].Nickname, title + " / " + combat, key);
    }
}

function verifyEdition(language: keyof typeof controls, data: string) {
    const save = JSON.parse(data);
    verifyEventNames(language, save.ObjectStates);
    if (language === "ru") {
        const publications = new Map([["0b9dcc", "Reminder v1.10"], ["74ba38", "Almanac"]]);
        const check = (item: any) => {
            const name = item.Nickname || "";
            if (/[A-Za-z]{2}/.test(name) && !/[А-Яа-яЁё]/.test(name))
                assert.strictEqual(name, publications.get(item.GUID), "Untranslated name " + item.GUID);
            assert.ok(!/[a-z]{3} [a-z]{3}/i.test(item.Description || "") || /[А-Яа-яЁё]/.test(item.Description),
                "Check description " + item.GUID);
            assert.ok(!/--\[\[(?:ui|text):/.test(item.LuaScript || ""));
            (item.ContainedObjects || []).forEach(check);
            Object.values(item.States || {}).forEach(check);
        };
        save.ObjectStates.forEach(check);
        assert.ok(!/--\[\[(?:ui|text):/.test(save.LuaScript));
    }
    const panel = save.ObjectStates.find((o: { GUID: string }) => o.GUID === "6158a0");
    const prefs = save.ObjectStates.find((o: { GUID: string }) => o.GUID === "c35be9");
    const hash = (value: unknown) =>
        createHash("sha256").update(JSON.stringify(value).replace(/\\r\\n/g, "\\n")).digest("hex");
    assert.strictEqual(hash(panel.LuaScript), controls[language].panel, language + " panel script");
    assert.strictEqual(hash(prefs.LuaScript), controls[language].preferences, language + " preferences script");
    delete prefs.LuaScript;
    delete panel.LuaScript;
    if (language === "ru") {
        // Preserve the original full-save hash while checking every published face.
        const templates = fs.readJsonSync("tool/python/atlas_templates.json");
        const profile = new Map<string, string>(fs.readJsonSync("mod/locales/ru.json"));
        const original = new Map(Object.keys(templates).map(key => [profile.get(key), templates[key]]));
        const tiles = fs.readJsonSync("tests/factionTileUrls.json");
        const history = fs.readJsonSync("mod/legacy-textures.json");
        for (const [key, oldUrl] of Object.entries({ ...templates, ...tiles })) {
            assert.ok(history.some((entry: any) =>
                entry.key === key && entry.oldUrl === oldUrl && entry.newUrl === profile.get(key)
            ), "Missing RU publication record for " + key);
        }
        const sides = new Map(Object.keys(tiles).map(key => [profile.get(key), tiles[key]]));
        let tileFaces = 0;
        let faces = 0;
        const visit = (item: any) => {
            if (!item || typeof item !== "object") return;
            if (typeof item.FaceURL === "string" && original.has(item.FaceURL)) {
                item.FaceURL = original.get(item.FaceURL);
                faces++;
            }
            if (item.Name === "Custom_Tile") {
                for (const field of ["ImageURL", "ImageSecondaryURL"]) {
                    const active = item.CustomImage?.[field];
                    if (typeof active === "string" && sides.has(active)) {
                        item.CustomImage[field] = sides.get(active);
                        tileFaces++;
                    }
                }
            }
            Object.values(item).forEach(visit);
        };
        visit(save);
        assert.strictEqual(faces, 265);
        assert.strictEqual(tileFaces, 12);
    }
    assert.strictEqual(hash(save), controls[language].rest, language + " outside panel script");
}

test("Russian companion choices match the corresponding card titles", () => {
    const labels = (group: string, language: string) =>
        new Map<string, string>(fs.readJsonSync(path.join("mod", "locales", group, language + ".json")));
    const cards = labels("cards", "ru");
    const choices = labels("setup", "ru");
    const originals = labels("cards", "en");
    let checked = 0;
    for (const [key, name] of Array.from(labels("setup", "en"))) {
        const title = name.replace(/\*$/, "");
        const matches = Array.from(originals).filter(([, value]) => value === title);
        if (!matches.length) continue;
        for (const [id] of matches) {
            assert.strictEqual(choices.get(key), cards.get(id) + name.slice(title.length), key + " / " + id);
        }
        checked++;
    }
    assert.strictEqual(checked, 14);
});

function snapshot(root: string) {
    const hash = createHash("sha256");
    function visit(directory: string) {
        for (const name of fs.readdirSync(directory).sort()) {
            const file = path.join(directory, name);
            hash.update(path.relative(root, file));
            if (fs.statSync(file).isDirectory()) visit(file);
            else hash.update(fs.readFileSync(file));
        }
    }
    visit(root);
    return hash.digest("hex");
}

test("localized builds isolate sources, editions and failed writes", async () => {
    const root = await fs.mkdtemp(path.join(os.tmpdir(), "wotr-build-test-"));
    const mod = path.join(root, "mod");
    const dist = path.join(root, "dist");
    const file = "WarOfTheRing.json";
    const output = path.join(dist, file);
    const build = (lang: string) => compileLocalized(path.join(mod, "src", file), output, lang);
    const read = (lang: string) => fs.readFileSync(path.join(dist, lang, file), "utf8");
    try {
        await fs.copy("mod/src", path.join(mod, "src"));
        await fs.copy("mod/locales", path.join(mod, "locales"));
        await fs.outputFile(output, "previous table");
        const original = snapshot(mod);
        await build("en");
        const en = read("en");
        await build("ru");
        const ru = read("ru");
        verifyEdition("en", en);
        verifyEdition("ru", ru);
        for (const [language, data] of [["en", en], ["ru", ru]]) {
            const profile = await readProfile(language, path.join(mod, "locales"));
            const result = await resolveProfile(path.join(mod, "src", file), profile);
            const save = JSON.parse(data);
            const gameMode = language === "en" ? "War of the Ring" : "Война Кольца (War of the Ring)";
            assert.strictEqual(profile.values.get("save.GameMode"), gameMode, language + " profile");
            assert.strictEqual(save.GameMode, gameMode, language + " Game Name");
            assert.strictEqual(save.SaveName, language === "en" ? "WarOfTheRing" : "Война Кольца RUS + All DLC");
            if (language === "en") {
                const manifest = await fs.readJson(path.join(mod, "src", file));
                assert.strictEqual(manifest.Save.GameMode, gameMode, "default Game Name");
            }
            const scripts = [save, ...save.ObjectStates].map((o) => (o.LuaScript || "").replace(/\r\n/g, "\n"));
            const map = new Map<string, string>(await fs.readJson(path.join(mod, "locales/map", language + ".json")));
            for (const [name, source] of Array.from(result.scripts)) {
                const expected = source.replace(/\r\n/g, "\n").trim().replace(
                    /--\[\[ui:(map\.\w+)\]\]"[^"]*"/g, (_, key) => JSON.stringify(map.get(key)));
                assert.ok(scripts.some((script) => script.includes(expected)), language + " " + name);
            }
        }
        assert.ok(en !== ru);
        assert.ok(read("en") === en);
        await build("en");
        assert.ok(read("en") === en && read("ru") === ru);
        assert.strictEqual(snapshot(mod), original);

        // One label has four consumers on each roller, including the reversed side.
        const statsFile = path.join(mod, "locales/stats/ru.json");
        const initialStats = await fs.readFile(statsFile, "utf8");
        const stats: string[][] = JSON.parse(initialStats);
        const label = stats.find(row => row[0] === "stats.free")!;
        const oldLabel = label[1];
        label[1] = "Проверка СН";
        await fs.writeJson(statsFile, stats);
        await build("ru");
        const expectedRollers = JSON.parse(ru);
        for (const id of ["92a611", "4b6f4c"]) {
            const roller = expectedRollers.ObjectStates.find((o: { GUID: string }) => o.GUID === id);
            const parts = roller.LuaScript.split(oldLabel);
            assert.strictEqual(parts.length, 5);
            roller.LuaScript = parts.join(label[1]);
        }
        assert.deepStrictEqual(JSON.parse(read("ru")), expectedRollers);
        await build("en");
        assert.strictEqual(read("en"), en);
        await fs.writeFile(statsFile, initialStats);
        await build("ru");
        assert.strictEqual(read("ru"), ru);

        const previous = snapshot(dist);
        const dictionary = path.join(mod, "locales/panel/ru.json");
        const originalText = await fs.readFile(dictionary, "utf8");
        const entries: [string, string][] = JSON.parse(originalText);
        const other = entries.filter(([key]) => key !== "panel.continue");
        for (const invalid of [other, [...entries, entries[entries.length - 1]],
            ...[" ", "Далее", "{blue}", "{mode}{mode}", "{mode", "{bogus}"].map(text =>
                [...other, ["panel.continue", text]])]) {
            await fs.writeJson(dictionary, invalid);
            await assert.rejects(build("ru"), /ru\.json.*panel\.continue/);
            assert.strictEqual(snapshot(dist), previous);
        }
        await fs.writeFile(dictionary, originalText);
        await assert.rejects(build("de"), /Unknown locale/);
        const write = fs.writeJson;
        mock.method(fs, "writeJson", async (target: string, value: unknown) => {
            if (path.dirname(path.dirname(target)) === path.join(dist, "ru")) {
                await fs.writeFile(target, "partial");
                throw new Error("simulated output failure");
            }
            await write(target, value);
        });
        await assert.rejects(build("ru"), /simulated output failure/);
        mock.restoreAll();
        assert.strictEqual(snapshot(dist), previous);
        assert.strictEqual(snapshot(mod), original);

        const board = path.join(mod, "src/WarOfTheRing/Map.034932.json");
        const data = await fs.readJson(board);
        data.Object.Description = "shared-test-value";
        await fs.writeJson(board, data);
        const profile = path.join(mod, "locales/ru.json");
        const rows: [string, string | number][] = await fs.readJson(profile);
        rows.find(([key]) => key === "map.posZ")![1] = 0.321;
        await fs.writeJson(profile, rows);
        const edited = snapshot(mod);
        for (const [lang, baseline] of [
            ["en", en],
            ["ru", ru],
        ]) {
            await build(lang);
            const expected = JSON.parse(baseline);
            const map = expected.ObjectStates.find((o: { GUID: string }) => o.GUID === "034932");
            map.Description = "shared-test-value";
            if (lang === "ru") map.Transform.posZ = 0.321;
            assert.deepStrictEqual(JSON.parse(read(lang)), expected);
            assert.throws(() => verifyEdition(lang as keyof typeof controls, read(lang)), /outside panel script/);
        }
        assert.strictEqual(snapshot(mod), edited);
        assert.strictEqual(await fs.readFile(output, "utf8"), "previous table");
    } finally {
        mock.restoreAll();
        await fs.remove(root);
    }
});

test("panel strings escape Lua literals without interpreting player data", async () => {
    const root = await fs.mkdtemp(path.join(os.tmpdir(), "wotr-text-"));
    try {
        const panel = path.join(root, "WarOfTheRing/Game_Panel.6158a0.lua");
        await fs.outputFile(panel, 'label = --[[ui:panel.blue]]"Blue " .. Player.Blue.steam_name');
        await fs.outputJson(path.join(root, "panel/en.json"), [["panel.blue", "Blue {blue}"]]);
        await fs.outputJson(path.join(root, "panel/ru.json"), [["panel.blue", '{blue} "да"\n\\путь\u00017']]);
        await localizePanel(panel, root, "ru", ["panel"]);
        assert.strictEqual(await fs.readFile(panel, "utf8"), 'label = Player.Blue.steam_name .. " \\"да\\"\\n\\\\путь\\0017"');
    } finally {
        await fs.remove(root);
    }
});

test("roll panel text is scoped, escaped and preserves callbacks", () => {
    const node = '<Button id="roll" onClick="uiRoll">ROLL</Button>';
    const panels = new Map([["4b6f4c", node], ["92a611", node]]);
    const en = [["4b6f4c.roll.text", "ROLL"], ["92a611.roll.text", "ROLL"]];
    const ru = [["4b6f4c.roll.text", 'А & <Б> "В"'], ["92a611.roll.text", "Г"]];
    const result = rollXml(panels, en, ru, "ru");
    assert.strictEqual(result.get("4b6f4c"), node.replace("ROLL", 'А &amp; &lt;Б&gt; "В"'));
    assert.strictEqual(result.get("92a611"), node.replace("ROLL", "Г"));
    assert.deepStrictEqual(rollXml(panels, en, ru, "en"), panels);
    assert.throws(() => rollXml(new Map([["4b6f4c", node]]), en, ru, "ru"), /Unused/);
    assert.throws(() => rollXml(new Map([["4b6f4c", node + node]]), en, ru, "ru"), /duplicate/);
});
