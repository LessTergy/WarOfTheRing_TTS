import { ObjectState } from "@matanlurey/tts-save-files";
import assert from "assert";
import fs from "fs-extra";
import os from "os";
import path from "path";
import { isDeepStrictEqual } from "util";
import { compileSaveFile, extractSaveFile } from "../src";
import { readScriptGraph } from "../src/scriptGraph";
import { linkHandlers } from "../src/handlerGraph";
import { defaultManifest, editions, withLocalizedSource } from "../src/compileLocalized";

// Verify the source walk against the expander's independently assembled save.
async function verifyTree(manifest: string, objects: ObjectState[], language?: string) {
    const scripts = await readScriptGraph(manifest);
    const { tree, links, files } = scripts;
    const { handlers, definitions } = linkHandlers(scripts);
    const panel = "WarOfTheRing/Game_Panel.6158a0.json";
    const combat = "WarOfTheRing/Combat_Hunt_Roll_Panel.92a611.json";
    for (const [owner, kind, name, target] of [
        [panel, "call", "UpdateIDs", tree.global.path],
        [panel, "startLuaCoroutine", "MainCoroutine", panel],
        [panel, "click_function", "Choose1v1", panel],
        [combat, "onClick", "uiSelectGeneral", combat],
    ]) {
        assert.ok(
            handlers.some(
                (h) =>
                    h.owner === owner &&
                    h.kind === kind &&
                    h.name === name &&
                    h.target === target &&
                    h.status === "linked"
            ),
            `Missing ${owner} -> ${name}`
        );
    }
    for (const owner of [tree.global.path, panel, combat]) {
        assert.ok(definitions.some((d) => d.owner === owner && d.name === "onLoad"));
    }
    for (const status of ["linked", "review", "error"]) {
        console.info(
            `Handlers ${status}: ${handlers.filter((h) => h.status === status).length}`
        );
    }
    assert.deepStrictEqual(
        handlers.filter((h) => h.status === "error"),
        []
    );
    for (const [owner, module] of [
        [tree.global.path, "IdController"],
        ["WarOfTheRing/Game_Panel.6158a0.json", "ArmySpawnController"],
    ]) {
        assert.ok(links.some(link => link.owner === owner && link.to === `includes/${module}.ttslua`),
            `Missing ${owner} -> ${module}`);
    }
    console.info(`Scripts: ${links.length} links, ${files.size} files`);
    let index = 0;
    function check(object: ObjectState, parent: string, state?: string) {
        const entry = tree.objects[index++];
        assert.ok(entry, `Missing child of ${parent}`);
        assert.strictEqual(entry.parent, parent);
        assert.strictEqual(entry.state, state);
        for (const key of ["GUID", "CardID", "Name", "Nickname"] as const) {
            assert.strictEqual(entry.object[key], object[key], entry.path);
        }
        if (object.GUID) assert.ok(tree.byGuid.get(object.GUID)?.includes(entry), entry.path);
        (object.ContainedObjects || []).forEach((child, slot) => {
            if (object.DeckIDs && child.CardID != null) {
                assert.strictEqual(
                    child.CardID,
                    object.DeckIDs[slot],
                    `${entry.path} DeckIDs[${slot}] does not match ${child.Nickname}`
                );
            }
            check(child, entry.path);
        });
        for (const [key, child] of Object.entries(object.States || {})) check(child, entry.path, key);
    }
    for (const object of objects) check(object, tree.global.path);
    assert.strictEqual(index, tree.objects.length);
    if (language) {
        const { cards } = await fs.readJson("mod/locales/cards/catalog.json");
        for (const group of ["events", "cards"]) {
            const names: [string, string][] = await fs.readJson(path.join("mod/locales", group, language + ".json"));
            for (const [key, name] of names) {
                const [, guid, card] = key.split("/");
                if (!card) continue;
                const entry = tree.byGuid.get(guid)![0];
                assert.strictEqual(entry.object.CardID, Number(card), key);
                const row = cards[key];
                assert.ok(row, key);
                const combat = row.fields.find((item: { field: string }) => item.field === "combatTitle");
                const second: string | undefined = language === "ru" ? row.ru.combatTitle : combat?.text ?? combat?.draft;
                const expected: string = row.layout === "event" && second && second !== name ? name + " / " + second : name;
                assert.strictEqual(entry.object.Nickname, expected, key);
            }
        }
        assert.strictEqual(tree.byGuid.get("95b968")![0].object.Nickname,
            language === "ru" ? "Страх! Огонь! Враги! / Стена щитов" : "Fear! Fire! Foes! / Shield-Wall");
        assert.strictEqual(tree.byGuid.get("ff6585")![0].object.Nickname,
            language === "ru" ? "Мертвецы Дунхарга / Внезапный удар" : "Dead Men of Dunharrow / Sudden Strike");
    }
    tree.byGuid.forEach((matches, guid) => {
        assert.strictEqual(matches.length, 1, `GUID ${guid}: ${matches.map(m => m.path).join(", ")}`);
    });
    const controller = files.get("includes/IdController.ttslua") || "";
    const balrog = /\bBalrogOfMoriaCard\s*=\s*"([0-9a-f]{6})"/.exec(controller);
    assert.ok(balrog, "Missing BalrogOfMoriaCard in IdController");
    const card = tree.byGuid.get(balrog[1])?.[0];
    assert.strictEqual(card?.object.CardID, 205616, "Balrog of Moria");
    assert.strictEqual(card?.parent, tree.byGuid.get("8c377e")?.[0].path);
    assert.strictEqual(card?.object.Name, "Card");
    console.info(`Tree: ${index} objects, ${tree.byGuid.size} unique GUIDs`);
}

// Keep this independent of the extractor's own comparison and path matching.
async function snapshot(folder: string, relative = "", files = new Map<string, Buffer>()) {
    for (const entry of await fs.promises.readdir(path.join(folder, relative), {
        withFileTypes: true,
    })) {
        const name = path.join(relative, entry.name);
        if (entry.isDirectory()) {
            await snapshot(folder, name, files);
        } else {
            files.set(name, await fs.readFile(path.join(folder, name)));
        }
    }
    return files;
}

async function verifyMod(input: string, language?: string) {
    const root = await fs.mkdtemp(path.join(os.tmpdir(), "wotr-mod-"));
    try {
        const source = path.join(root, "src");
        const manifest = path.join(source, "WarOfTheRing.json");
        const save = path.join(root, "dist", "WarOfTheRing.json");
        await fs.copy(path.resolve(input), source, { dereference: true });
        const originals = await snapshot(source);
        await compileSaveFile(manifest, save);
        const expected = await fs.readJson(save);
        await verifyTree(manifest, expected.ObjectStates, language);
        for (let cycle = 1; cycle <= 2; cycle++) {
            await extractSaveFile(save, source);
            await compileSaveFile(manifest, save);
            assert.ok(isDeepStrictEqual(await fs.readJson(save), expected), "Save data changed");
            const files = await snapshot(source);
            assert.deepStrictEqual(
                Array.from(files.keys()).sort(),
                Array.from(originals.keys()).sort()
            );
            originals.forEach((data, name) => {
                assert.ok(files.get(name)?.equals(data), `Changed source file: ${name}`);
            });
            console.info(
                `Cycle ${cycle}: ${expected.SaveName}, ${files.size} unchanged source files`
            );
        }

        const module = "SettlementsControlMarker.ttslua";
        const tag = "WOTR_TEST_MODULE_EDIT";
        let links = 0;
        originals.forEach((data, name) => {
            if (name.endsWith(".json") && data.toString().includes("/includes/" + module)) links++;
        });
        assert.ok(links > 0, "No shared marker scripts found");
        await fs.appendFile(path.join(source, "includes", module), "\n-- " + tag);
        await compileSaveFile(manifest, save);
        assert.strictEqual((await fs.readFile(save, "utf8")).split(tag).length - 1, links);
        console.info(`Module edit reached ${links} objects`);
    } finally {
        await fs.remove(root);
    }
}

async function run() {
    const args = process.argv.slice(2);
    if (args.length === 1 && !args[0].startsWith("-")) return verifyMod(args[0]);
    if (args.length && (args.length !== 2 || args[0] !== "--lang")) throw new Error("Expected --lang en|ru");
    for (const language of editions(args[1])) {
        console.info(language.toUpperCase());
        await withLocalizedSource(defaultManifest, language, file => verifyMod(path.dirname(file), language));
    }
}

run().catch((error) => {
    console.error(error);
    process.exitCode = 1;
});
