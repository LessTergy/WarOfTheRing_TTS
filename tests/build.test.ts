import { SplitIO } from "@matanlurey/tts-expander";
import assert from "assert";
import { spawnSync } from "child_process";
import fs from "fs-extra";
import os from "os";
import path from "path";
import { compileSaveFile, createSymlink, extractSaveFile } from "../src";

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
    await fs.writeJson(manifest, { Save: { SaveName: "Local edits" }, ObjectPaths: [] });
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
    const { input, source } = files;
    const save = await fs.readJson(input);
    save.LuaScript = "----#include !/Missing\nprint(1)\n----#include !/Missing\n";
    await fs.writeJson(input, save);
    await checkFailure(
        () => extractSaveFile(input, source),
        [input, ...(await previousSources(files))],
        /Missing\.ttslua/
    );
});

saveTest(
    "extract: keep grouped cards and shared scripts when cards change order",
    async (files) => {
        const { input, source, manifest, output } = files;
        const folder = path.join(source, "Example", "Cards");
        const script = path.join(source, "includes", "Shared.ttslua");
        const reference = "#include ../../includes/Shared.ttslua";
        await fs.outputFile(script, "print('shared')");
        const save = await fs.readJson(input);
        save.ObjectStates = [];
        await fs.outputJson(manifest, {
            Save: save,
            ObjectPaths: ["./Cards/A.json", "./Cards/B.json"],
        });
        for (const [name, id] of [
            ["A", 10],
            ["B", 20],
        ] as const) {
            await fs.outputJson(path.join(folder, name + ".json"), {
                Object: { Name: "Card", GUID: "abc123", CardID: id, LuaScript: reference },
            });
        }
        await compileSaveFile(manifest, input);
        const edited = await fs.readJson(input);
        edited.ObjectStates.reverse();
        edited.ObjectStates[0].Nickname = "Changed";
        await fs.writeJson(input, edited);
        await extractSaveFile(input, source);
        assert.deepStrictEqual((await fs.readJson(manifest)).ObjectPaths, [
            "./Cards/B.json",
            "./Cards/A.json",
        ]);
        const card = await fs.readJson(path.join(folder, "B.json"));
        assert.strictEqual(card.Object.Nickname, "Changed");
        assert.strictEqual(card.Object.LuaScript, reference);
        await compileSaveFile(manifest, output);
        assert.deepStrictEqual(await fs.readJson(output), edited);

        edited.ObjectStates[0].LuaScript = "print('diverged')";
        await fs.writeJson(input, edited);
        await checkFailure(
            () => extractSaveFile(input, source),
            [manifest, script, path.join(folder, "B.json")],
            /Rebuilding/
        );
    }
);

saveTest("extract: refuse ambiguous GUID and CardID before overwriting either source", async files => {
    const { input, source, manifest } = files;
    const first = path.join(source, "Example", "A.json");
    const second = path.join(source, "Example", "B.json");
    await fs.outputJson(manifest, { Save: {}, ObjectPaths: ["A.json", "B.json"] });
    for (const file of [first, second]) {
        await fs.outputJson(file, { Object: { GUID: "abc123", CardID: 10 } });
    }
    await checkFailure(
        () => extractSaveFile(input, source),
        [manifest, first, second],
        /Ambiguous object.*A\.json.*B\.json/
    );
});

saveTest(
    "extract: refuse to overwrite a require with inline Lua",
    async ({ input, source, manifest }) => {
        const module = path.join(source, "includes", "Local.ttslua");
        const script = path.join(source, "Example.lua");
        await fs.outputFile(module, "print(1)");
        const save = await fs.readJson(input);
        save.LuaScript = "----#include !/Local\nprint(1)\n----#include !/Local\n";
        await fs.writeJson(input, save);
        await extractSaveFile(input, source);
        save.LuaScript = "print(1)\n";
        await fs.writeJson(input, save);
        await checkFailure(
            () => extractSaveFile(input, source),
            [manifest, script, module],
            /remove the reference/
        );
    }
);

async function findBackup(source: string) {
    const parent = path.dirname(source);
    const entries = await fs.readdir(parent);
    assert.ok(!entries.some((name) => name.startsWith(".wotr-extract-")));
    const backups = entries.filter((name) => name.startsWith(".wotr-backup-"));
    assert.strictEqual(backups.length, 1);
    return path.join(parent, backups[0]);
}

async function prepareLocalizedSave(files: Workspace) {
    const previous = await previousSources(files);
    const state = path.join(files.source, "Example.state.json");
    const notes = path.join(files.source, "Example", "notes.txt");
    await fs.outputFile(notes, "local notes");
    await fs.outputFile(state, "local state");
    const save = await fs.readJson(files.input);
    save.SaveName = "Война Кольца RUS + All DLC";
    save.LuaScript = "----#include !/Local\nlocal edits to Local.ttslua\n----#include !/Local\n";
    save.LuaScriptState = '{"turn":2}';
    save.XmlUI = '<Text id="info">Ход</Text>';
    await fs.writeJson(files.input, save);
    return [...previous, state, notes];
}

saveTest("extract: back up local changes and preserve localized save data", async (files) => {
    const { input, source, manifest, marker, output } = files;
    const previous = await prepareLocalizedSave(files);
    const originals = previous.map((file) => fs.readFileSync(file));
    await extractSaveFile(input, source);
    const backup = await findBackup(source);
    for (let i = 0; i < previous.length; i++) {
        const file = previous[i];
        const copy = path.join(backup, path.relative(source, file));
        if (file.endsWith(".txt") || file.endsWith(".ttslua")) {
            assert.deepStrictEqual(await fs.readFile(file), originals[i]);
            assert.strictEqual(await fs.pathExists(copy), false);
        } else {
            assert.deepStrictEqual(await fs.readFile(copy), originals[i]);
        }
    }
    assert.ok(await fs.pathExists(marker + ".xml"));
    assert.strictEqual(
        await fs.readFile(path.join(source, "Example.lua"), "utf8"),
        "require('!/Local')\n"
    );
    await compileSaveFile(manifest, output);
    assert.deepStrictEqual(await fs.readJson(output), await fs.readJson(input));
});

saveTest(
    "extract: restore the first replaced file if the next replacement fails",
    async (files) => {
        const { input, source } = files;
        const previous = await prepareLocalizedSave(files);
        // Make every generated file an existing local edit, regardless of enumeration order.
        for (const suffix of [".json", ".xml", ".state.json"]) {
            const file = files.marker + suffix;
            await fs.outputFile(file, "local edit");
            previous.push(file);
        }
        const bag = path.join(source, "Example", "Bag.a1b2c3.json");
        await fs.outputFile(bag, "local bag");
        previous.push(bag);
        const rename = fs.rename;
        let replaced = "";
        mock.method(fs, "rename", async (from: string, to: string) => {
            if (replaced) throw new Error("interrupted after first file");
            const before = await fs.readFile(to);
            await rename(from, to);
            assert.ok(!(await fs.readFile(to)).equals(before));
            replaced = to;
        });
        await checkFailure(
            () => extractSaveFile(input, source),
            [input, ...previous],
            /interrupted after first file/
        );
        assert.ok(previous.includes(replaced));
        const backup = await findBackup(source);
        assert.deepStrictEqual(
            await fs.readFile(path.join(backup, path.relative(source, replaced))),
            await fs.readFile(replaced)
        );
    }
);

saveTest(
    "extract: remove newly installed files and directories on rollback",
    async ({ input, source }) => {
        const rename = fs.rename;
        let writes = 0;
        mock.method(fs, "rename", async (from: string, to: string) => {
            if (++writes === 2) throw new Error("interrupted installation");
            await rename(from, to);
        });
        await checkFailure(
            () => extractSaveFile(input, source),
            [input],
            /interrupted installation/
        );
        assert.strictEqual(await fs.pathExists(source), false);
    }
);

saveTest("extract: stop before replacing any file if the backup is incomplete", async (files) => {
    const previous = await prepareLocalizedSave(files);
    const copy = fs.copy;
    let backups = 0;
    mock.method(fs, "copy", async (from: string, to: string) => {
        if (to.includes(".wotr-backup-") && ++backups === 2) throw new Error("backup failed");
        await copy(from, to);
    });
    const rename = mock.method(fs, "rename");
    await checkFailure(() => extractSaveFile(files.input, files.source), previous, /backup failed/);
    assert.strictEqual(rename.mock.callCount(), 0);
    assert.deepStrictEqual((await fs.readdir(path.dirname(files.source))).sort(), [
        "input",
        "source",
    ]);
});

saveTest("extract: reject changed data even if the staged files compile", async (files) => {
    const previous = await prepareLocalizedSave(files);
    const write = SplitIO.prototype.writeSplit;
    mock.method(
        SplitIO.prototype,
        "writeSplit",
        async function (this: SplitIO, dir: string, tree: Parameters<typeof write>[1]) {
            const manifest = await write.call(this, dir, tree);
            await fs.writeFile(path.join(dir, "Example.xml"), "<Text>changed</Text>");
            return manifest;
        }
    );
    await checkFailure(() => extractSaveFile(files.input, files.source), previous, /Rebuilding/);
    assert.deepStrictEqual((await fs.readdir(path.dirname(files.source))).sort(), [
        "input",
        "source",
    ]);
});

async function failWrite(file: string) {
    await fs.outputFile(file, "partial");
    throw new Error("simulated write failure");
}

saveTest("develop: preserve saves, reuse edition links and reject collisions", async ({ source }) => {
    const root = path.dirname(source);
    const folder = path.join(root, "Saves", "TTSDevLink");
    const output = path.join(root, "dist");
    const old = path.join(folder, "old.json");
    await fs.outputFile(old, "previous table");
    for (const lang of ["en", "ru"]) await fs.outputFile(path.join(output, lang, "table.json"), lang);
    await createSymlink(root, ["en"], output);
    await createSymlink(root, ["en", "ru"], output);
    for (const lang of ["en", "ru"]) {
        assert.strictEqual(await fs.readFile(path.join(folder, lang, "table.json"), "utf8"), lang);
    }
    assert.strictEqual(await fs.readFile(old, "utf8"), "previous table");
    const other = path.join(root, "other");
    await fs.ensureDir(path.join(other, "en"));
    await assert.rejects(createSymlink(root, ["en"], other), /Existing save path/);
    assert.strictEqual(await fs.readFile(path.join(folder, "en/table.json"), "utf8"), "en");
});

saveTest("extract: CLI blocks import even with a valid save and manifest", async ({input, source, manifest}) => {
    await extractSaveFile(input, source);
    const before = await fs.readFile(manifest);
    const save = await fs.readJson(input);
    save.SaveName = "Imported edit";
    await fs.writeJson(input, save);
    const result = spawnSync(process.execPath, ["-r", require.resolve("ts-node/register/transpile-only"),
        path.resolve("tool/main.ts"), "extract", input, source], {encoding: "utf8"});
    assert.strictEqual(result.status, 1, result.stderr);
    assert.ok(result.stderr.includes("Import into shared sources is disabled"));
    assert.deepStrictEqual(await fs.readFile(manifest), before);
});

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
