import { SplitIO } from "@matanlurey/tts-expander";
import assert from "assert";
import { spawnSync } from "child_process";
import fs from "fs-extra";
import os from "os";
import path from "path";
import { compileSaveFile, extractSaveFile } from "../src";

// The project's @types/node 12 predates the built-in test runner.
const { test, mock } = require("node:test");

interface Workspace {
    input: string;
    source: string;
    manifest: string;
    marker: string;
    output: string;
}

function saveTest(name: string, run: (files: Workspace) => Promise<void>) {
    test(name, async () => {
        const root = await fs.mkdtemp(path.join(os.tmpdir(), "wotr-test-"));
        try {
            mock.method(console, "info", () => {});
            const input = path.join(root, "input", "Example.json");
            const source = path.join(root, "source");
            const manifest = path.join(source, "Example.json");
            const marker = path.join(source, "Example", "Bag", "Маркер.d4e5f6");
            const output = path.join(root, "output", "Example.json");
            await fs.copy(path.join(__dirname, "fixtures", "Example.json"), input);
            await run({ input, source, manifest, marker, output });
        } finally {
            mock.restoreAll();
            await fs.remove(root);
        }
    });
}

saveTest(
    "extract and compile a nested TTS save",
    async ({ input, source, manifest, marker, output }) => {
        const expected = await fs.readJson(input);
        await extractSaveFile(input, source);
        const object = expected.ObjectStates[0].ContainedObjects[0];
        assert.strictEqual(await fs.readFile(marker + ".lua", "utf8"), object.LuaScript);
        assert.strictEqual(await fs.readFile(marker + ".xml", "utf8"), object.XmlUI);
        assert.strictEqual(
            await fs.readFile(marker + ".state.json", "utf8"),
            object.LuaScriptState
        );

        await compileSaveFile(manifest, output);
        assert.deepStrictEqual(await fs.readJson(output), expected);
    }
);

async function checkFailure(
    operation: () => Promise<void>,
    protectedFiles: string[],
    expectedError?: RegExp
) {
    const original = protectedFiles.map((file) => fs.readFileSync(file));
    const error = await operation().then(
        () => undefined,
        (reason) => reason
    );
    if (expectedError) {
        assert.ok(expectedError.test(String(error)), String(error));
    }
    const changes: string[] = [];
    protectedFiles.forEach((file, i) => {
        if (!fs.existsSync(file)) {
            changes.push("deleted " + file);
        } else if (!fs.readFileSync(file).equals(original[i])) {
            changes.push("overwritten " + file);
        }
    });
    assert.ok(changes.length === 0, [error || "Unexpected success", ...changes].join("\n"));
    assert.ok(error, "Expected the operation to reject");
}

async function previousBuild(output: string) {
    const neighbor = path.join(path.dirname(output), "Other.json");
    await fs.outputJson(output, { SaveName: "Previous", ObjectStates: [] });
    await fs.outputFile(neighbor, "independent save");
    return [output, neighbor];
}

async function checkOutputDirectory(output: string) {
    assert.deepStrictEqual((await fs.readdir(path.dirname(output))).sort(), [
        "Example.json",
        "Other.json",
    ]);
}

async function checkBuildFailure(files: Workspace, reason: RegExp) {
    const { manifest, output } = files;
    const previous = await previousBuild(output);
    await checkFailure(() => compileSaveFile(manifest, output), previous, reason);
    await checkOutputDirectory(output);
}

async function previousSources({ source, manifest, marker }: Workspace) {
    const files = [
        manifest,
        path.join(source, "Example.lua"),
        path.join(source, "Example.xml"),
        marker + ".lua",
        path.join(source, "includes", "Local.ttslua"),
        path.join(source, "notes.txt"),
    ];
    for (const file of files) {
        await fs.outputFile(file, "local edits to " + path.basename(file));
    }
    return files;
}

for (const kind of ["missing", "malformed"]) {
    const reason = kind === "missing" ? /ENOENT|No source|not found/i : /SyntaxError|JSON/i;
    saveTest(`compile: preserve the last build on ${kind} input`, async (files) => {
        if (kind === "malformed") {
            await fs.outputFile(files.manifest, "{");
        }
        await checkBuildFailure(files, reason);
    });

    saveTest(`extract: preserve local edits on ${kind} input`, async (files) => {
        const { input, source } = files;
        if (kind === "missing") {
            await fs.unlink(input);
        } else {
            await fs.writeFile(input, "{");
        }
        await checkFailure(
            () => extractSaveFile(input, source),
            await previousSources(files),
            reason
        );
    });
}

saveTest("compile: missing nested Lua include", async (files) => {
    await extractSaveFile(files.input, files.source);
    await fs.unlink(files.marker + ".lua");
    await checkBuildFailure(files, /Маркер\.d4e5f6\.lua/);
});

saveTest("extract: preserve local edits when a module cannot be resolved", async (files) => {
    const { input, source, manifest, output } = files;
    const save = await fs.readJson(input);
    save.LuaScript = "----#include !/Missing\nprint(1)\n----#include !/Missing\n";
    await fs.writeJson(input, save);
    // The original extractor restores require('!/Missing') without reading the module.
    await checkFailure(
        async () => {
            await extractSaveFile(input, source);
            await compileSaveFile(manifest, output);
        },
        [input, ...(await previousSources(files))],
        /Missing\.ttslua/
    );
});

async function failWrite(file: string) {
    await fs.outputFile(file, "partial");
    throw new Error("simulated write failure");
}

saveTest("compile: partial write", async (files) => {
    await extractSaveFile(files.input, files.source);
    mock.method(fs, "writeJson", failWrite);
    await checkBuildFailure(files, /simulated write failure/);
});

saveTest("compile: reject a valid but incomplete temporary JSON", async (files) => {
    await extractSaveFile(files.input, files.source);
    mock.method(fs, "writeJson", (file: string) => fs.writeFile(file, "{}"));
    await checkBuildFailure(files, /verify/);
});

saveTest("compile: failed replacement preserves the previous build", async (files) => {
    await extractSaveFile(files.input, files.source);
    mock.method(fs, "rename", async () => {
        throw new Error("simulated rename failure");
    });
    await checkBuildFailure(files, /simulated rename failure/);
});

saveTest("extract: partial write", async (files) => {
    const previous = await previousSources(files);
    mock.method(SplitIO.prototype, "writeSplit", (dir: string) =>
        failWrite(path.join(dir, "Example.json"))
    );
    await checkFailure(
        () => extractSaveFile(files.input, files.source),
        previous,
        /simulated write failure/
    );
});

saveTest(
    "compile: output collides with input manifest",
    async ({ input, source, manifest, marker }) => {
        await extractSaveFile(input, source);
        await checkFailure(
            () => compileSaveFile(manifest, manifest),
            [manifest, marker + ".lua"],
            /overwrite the source/
        );
    }
);

saveTest("extract: output manifest collides with the original save", async ({ input }) => {
    const destination = path.dirname(input);
    const local = path.join(destination, "Example", "local.lua");
    await fs.outputFile(local, "local edits");
    await checkFailure(() => extractSaveFile(input, destination), [input, local]);
});

saveTest(
    "compile: repeated build preserves neighboring saves",
    async ({ input, source, marker, manifest, output }) => {
        await extractSaveFile(input, source);
        await compileSaveFile(manifest, output);
        const neighbor = path.join(path.dirname(output), "Other.json");
        await fs.writeFile(neighbor, "independent save");
        const expected = await fs.readJson(input);
        const updated = "print('Updated')\n";
        expected.ObjectStates[0].ContainedObjects[0].LuaScript = updated;
        await fs.writeFile(marker + ".lua", updated);
        await compileSaveFile(manifest, output);
        assert.deepStrictEqual(await fs.readJson(output), expected);
        assert.strictEqual(await fs.readFile(neighbor, "utf8"), "independent save");
        await checkOutputDirectory(output);
    }
);

saveTest(
    "compile: CLI reports success and failure",
    async ({ input, source, manifest, output }) => {
        await extractSaveFile(input, source);
        const compile = () =>
            spawnSync(
                process.execPath,
                [
                    "-r",
                    require.resolve("ts-node/register"),
                    path.resolve(__dirname, "../tool/main.ts"),
                    "compile",
                    manifest,
                    output,
                ],
                { encoding: "utf8" }
            );
        const success = compile();
        assert.strictEqual(success.status, 0, success.stderr);
        const expected = await fs.readFile(output);
        await fs.writeFile(manifest, "{");
        const failure = compile();
        assert.strictEqual(failure.status, 1, failure.stderr);
        assert.ok(/SyntaxError/.test(failure.stderr), failure.stderr);
        assert.deepStrictEqual(await fs.readFile(output), expected);
    }
);

saveTest(
    "extract: repeated extraction preserves modules and unrelated files",
    async ({ input, source, manifest, output }) => {
        await extractSaveFile(input, source);
        const moduleFile = path.join(source, "includes", "Local.ttslua");
        const notes = path.join(source, "notes.txt");
        await fs.outputFile(moduleFile, "local module");
        await fs.writeFile(notes, "local notes");
        await extractSaveFile(input, source);
        assert.strictEqual(await fs.readFile(moduleFile, "utf8"), "local module");
        assert.strictEqual(await fs.readFile(notes, "utf8"), "local notes");
        await compileSaveFile(manifest, output);
        assert.deepStrictEqual(await fs.readJson(output), await fs.readJson(input));
    }
);
