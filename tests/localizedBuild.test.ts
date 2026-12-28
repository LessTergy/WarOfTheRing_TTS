import assert from "assert";
import { createHash } from "crypto";
import fs from "fs-extra";
import os from "os";
import path from "path";
import { compileLocalized } from "../src/compileLocalized";
import { readProfile, resolveProfile } from "../src/localization";
import { localizePanel } from "../src/panelText";

const { test, mock } = require("node:test");

// Keep current edition checks separate from the frozen P2L saves.
const controls = {
    en: {
        rest: "223295fbc4a0c73980d7c979bfd808f67d77db15016b1c35c368cd704ce4f1e0",
        panel: "9ddc1791d08675e2493cb49346e0b9033293754e80bc6b6aa7171d6e9e87165e",
        preferences: "917e8579ffdf861f322631e376ef6d1f7af8ae85f4b0dbf0f596bd44d566d7e9"
    },
    ru: {
        rest: "8325ad45cb39b14f418da755db941526ba81a36823acaca65cf7e1ef86e57d25",
        panel: "e717260600654a898c1f86c7f03f2a0e76709291e1c37b322c626835311a29f6",
        preferences: "856e955d237c6cfb336dc2bbab782a6b4cda7ec8044bf148f929e01a1f86a13b"
    }
};

function verifyEdition(language: keyof typeof controls, data: string) {
    const save = JSON.parse(data);
    const panel = save.ObjectStates.find((o: { GUID: string }) => o.GUID === "6158a0");
    const prefs = save.ObjectStates.find((o: { GUID: string }) => o.GUID === "c35be9");
    const hash = (value: unknown) =>
        createHash("sha256").update(JSON.stringify(value).replace(/\\r\\n/g, "\\n")).digest("hex");
    assert.strictEqual(hash(panel.LuaScript), controls[language].panel, language + " panel script");
    assert.strictEqual(hash(prefs.LuaScript), controls[language].preferences, language + " preferences script");
    delete prefs.LuaScript;
    delete panel.LuaScript;
    assert.strictEqual(hash(save), controls[language].rest, language + " outside panel script");
}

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
            for (const [name, source] of Array.from(result.scripts)) {
                const expected = source.replace(/\r\n/g, "\n").trim();
                assert.ok(scripts.some((script) => script.includes(expected)), language + " " + name);
            }
        }
        assert.ok(en !== ru);
        assert.ok(read("en") === en);
        await build("en");
        assert.ok(read("en") === en && read("ru") === ru);
        assert.strictEqual(snapshot(mod), original);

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
        data.Object.Description = "shared test value";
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
            map.Description = "shared test value";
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
