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
        rest: "1105e6efe56386f19ef81852eccd5858ccc5cb18ac869065acf3d16ca980e3c4",
        panel: "a8bc3c1303133886df7c3c1ecb5af5cb6b2e921e9a8652c1a7cce9fd97626be6",
        preferences: "15b1c65ebd52bb717df8ea44aeef22c6c4cc5d1aa94a12f733fe164d68b7adc9"
    },
    ru: {
        rest: "6b1c5a90ceb964f2dcf4f0764283df834bb363fcb1ff3cb24e2dd3074f9a2911",
        panel: "067ece44559c76f990571feafb072fbb97c57f127720e81a74549b1cb90053b7",
        preferences: "f5a3f65a2cadbf97a2e4587fc7ca58829008bb93e72d95cce0f89944e794832a"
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
