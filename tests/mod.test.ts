import { ObjectState } from "@matanlurey/tts-save-files";
import assert from "assert";
import fs from "fs-extra";
import os from "os";
import path from "path";
import { isDeepStrictEqual } from "util";
import { compileSaveFile, extractSaveFile } from "../src";
import { readScriptGraph } from "../src/scriptGraph";
import { linkHandlers } from "../src/handlerGraph";

// Verify the source walk against the expander's independently assembled save.
async function verifyTree(manifest: string, objects: ObjectState[]) {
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
            if (child.GUID && (tree.byGuid.get(child.GUID)?.length || 0) > 1) {
                assert.strictEqual(
                    child.CardID,
                    object.DeckIDs?.[slot],
                    `${entry.path} DeckIDs[${slot}] does not match ${child.Nickname}`
                );
            }
            check(child, entry.path);
        });
        for (const [key, child] of Object.entries(object.States || {})) check(child, entry.path, key);
    }
    for (const object of objects) check(object, tree.global.path);
    assert.strictEqual(index, tree.objects.length);
    const repeated = Array.from(tree.byGuid.values()).filter(matches => matches.length > 1);
    // A repeated GUID alone cannot identify a card during extraction.
    for (const matches of repeated) {
        const ids = new Set<number>();
        for (const { object, path } of matches) {
            assert.ok(typeof object.CardID === "number", `Review repeated GUID at ${path}`);
            assert.ok(!ids.has(object.CardID), `Ambiguous GUID and CardID at ${path}`);
            ids.add(object.CardID);
        }
    }
    console.info(`Tree: ${index} objects, ${tree.byGuid.size} GUIDs, ${repeated.length} repeated GUIDs`);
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

async function verifyMod() {
    const root = await fs.mkdtemp(path.join(os.tmpdir(), "wotr-mod-"));
    try {
        const source = path.join(root, "src");
        const manifest = path.join(source, "WarOfTheRing.json");
        const save = path.join(root, "dist", "WarOfTheRing.json");
        await fs.copy(path.resolve(process.argv[2] || "mod/src"), source, { dereference: true });
        const originals = await snapshot(source);
        await compileSaveFile(manifest, save);
        const expected = await fs.readJson(save);
        await verifyTree(manifest, expected.ObjectStates);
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

verifyMod().catch((error) => {
    console.error(error);
    process.exitCode = 1;
});
