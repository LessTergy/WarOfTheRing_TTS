import assert from "assert";
import fs from "fs-extra";
import os from "os";
import path from "path";
import { compileSaveFile, extractSaveFile } from "../src";

async function testSaveRoundTrip(): Promise<void> {
    const root = await fs.mkdtemp(path.join(os.tmpdir(), "wotr-test-"));
    try {
        const input = path.join(root, "input", "Example.json");
        const source = path.join(root, "source");
        const output = path.join(root, "output", "Example.json");
        await fs.copy(path.join(__dirname, "fixtures", "Example.json"), input);
        const expected = await fs.readJson(input);

        await extractSaveFile(input, source);
        const marker = expected.ObjectStates[0].ContainedObjects[0];
        const base = path.join(source, "Example", "Bag", "Маркер.d4e5f6");
        assert.strictEqual(
            await fs.readFile(base + ".lua", "utf8"),
            marker.LuaScript
        );
        assert.strictEqual(
            await fs.readFile(base + ".xml", "utf8"),
            marker.XmlUI
        );
        assert.strictEqual(
            await fs.readFile(base + ".state.json", "utf8"),
            marker.LuaScriptState
        );

        await compileSaveFile(path.join(source, "Example.json"), output);

        assert.deepStrictEqual(await fs.readJson(output), expected);
    } finally {
        await fs.remove(root);
    }
}

testSaveRoundTrip().then(
    () => console.log("PASS: extract and compile a nested TTS save"),
    (error) => {
        console.error(error);
        process.exitCode = 1;
    }
);
