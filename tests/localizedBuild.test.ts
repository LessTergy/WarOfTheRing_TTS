import assert from "assert";
import { createHash } from "crypto";
import fs from "fs-extra";
import os from "os";
import path from "path";
import { compileLocalized } from "../src/compileLocalized";
import { readProfile, resolveProfile } from "../src/localization";

const { test, mock } = require("node:test");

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
        }
        assert.strictEqual(snapshot(mod), edited);
        assert.strictEqual(await fs.readFile(output, "utf8"), "previous table");
    } finally {
        mock.restoreAll();
        await fs.remove(root);
    }
});
