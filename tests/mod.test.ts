import { ObjectState } from "@matanlurey/tts-save-files";
import assert from "assert";
import fs from "fs-extra";
import os from "os";
import path from "path";
import { isDeepStrictEqual } from "util";
import { compileSaveFile, extractSaveFile } from "../src";
import { readScriptGraph } from "../src/scriptGraph";

// Verify the source walk against the expander's independently assembled save.
async function verifyTree(manifest: string, objects: ObjectState[]) {
    const { tree, links, files } = await readScriptGraph(manifest);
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
        for (const child of object.ContainedObjects || []) check(child, entry.path);
        for (const [key, child] of Object.entries(object.States || {})) check(child, entry.path, key);
    }
    for (const object of objects) check(object, tree.global.path);
    assert.strictEqual(index, tree.objects.length);
    const repeated = Array.from(tree.byGuid.values()).filter(matches => matches.length > 1);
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
