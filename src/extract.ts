import { splitSave, SplitIO, SplitObjectState } from "@matanlurey/tts-expander";
import fs from "fs-extra";
import path from "path";
import { isDeepStrictEqual } from "util";
import { reuseSourceLayout } from "./sourceLayout";

type Save = Parameters<typeof splitSave>[0];
type SaveObject = Save["ObjectStates"][number];

// The expander supplies empty strings for omitted script fields on collapse.
function normalizeScripts(item: Save | SaveObject) {
    item.LuaScript = item.LuaScript ?? "";
    item.LuaScriptState = item.LuaScriptState ?? "";
    item.XmlUI = item.XmlUI ?? "";
    if ("ObjectStates" in item) {
        item.ObjectStates.forEach(normalizeScripts);
    } else {
        item.ContainedObjects?.forEach(normalizeScripts);
        Object.values(item.States || {}).forEach(normalizeScripts);
    }
}

function checkObjectNames(object: SplitObjectState) {
    // The library sanitizes nicknames but appends GUID and CardID verbatim.
    if (/[\\/:]/.test(object.metadata.filePath)) {
        throw new Error(`Invalid object filename: ${object.metadata.filePath}`);
    }
    object.children?.forEach((child) => checkObjectNames(child.contents));
    Object.values(object.states).forEach((state) =>
        checkObjectNames(state.contents)
    );
}

async function stageSave(source: string, staging: string, output: string) {
    const save: Save = await fs.readJson(source);
    const name = path.parse(source).name;
    if (
        !name ||
        /^\.|[\\/:]/.test(name) ||
        name.split(".")[0].trim().toLowerCase() === "includes"
    ) {
        throw new Error(`Invalid save filename: ${source}`);
    }
    // File paths follow the build manifest, even when SaveName is localized.
    const tree = splitSave({ ...save, SaveName: name });
    tree.metadata.contents.SaveName = save.SaveName;
    if (tree.luaScriptState) {
        tree.metadata.contents.LuaScriptState = `#include ./${tree.luaScriptState.filePath}`;
    }
    tree.children?.forEach((child) => checkObjectNames(child.contents));
    if (
        path.relative(source, path.join(output, tree.metadata.filePath)) === ""
    ) {
        throw new Error(`Cannot overwrite the source save "${source}".`);
    }
    await reuseSourceLayout(tree, output, staging);

    const splitter = new SplitIO({ normalizeNewLines: false });
    const manifest = await splitter.writeSplit(staging, tree);
    const modules = path.join(output, "includes");
    if (await fs.pathExists(modules)) {
        await fs.copy(modules, path.join(staging, "includes"));
    }
    const rebuilt = await splitter.readAndCollapse(manifest);
    normalizeScripts(save);
    if (!isDeepStrictEqual(rebuilt, save)) {
        throw new Error(`Rebuilding the extracted files changed "${source}".`);
    }
}

interface Change {
    relative: string;
    directory: boolean;
    existing: boolean;
}

// Keep the original formatting and Unicode escapes of unchanged metadata.
async function unchanged(target: string, staged: string) {
    if (target.endsWith(".json") && !target.endsWith(".state.json")) {
        const before = await fs.readJson(target, { throws: false });
        const after = await fs.readJson(staged);
        // The expander emits an empty state map even for objects without states.
        if (before?.Object) {
            normalizeScripts(before.Object);
            if (!("StatesPaths" in before)) before.StatesPaths = {};
        }
        return isDeepStrictEqual(before, after);
    }
    return (await fs.readFile(target)).equals(await fs.readFile(staged));
}

async function planChanges(source: string, staging: string, output: string) {
    const input = await fs.stat(source);
    const changes: Change[] = [];
    async function visit(relative: string, directory: boolean) {
        const target = path.join(output, relative);
        const current = await fs.lstat(target).catch((error) => {
            if (error.code !== "ENOENT") throw error;
            return undefined;
        });
        if (current) {
            if (directory ? !current.isDirectory() : !current.isFile()) {
                throw new Error(`Unexpected file type at "${target}".`);
            }
            if (current.dev === input.dev && current.ino === input.ino) {
                throw new Error(
                    `Cannot overwrite the source save "${source}".`
                );
            }
            if (
                !directory &&
                (await unchanged(target, path.join(staging, relative)))
            )
                return;
        }
        if (!directory || !current) {
            changes.push({ relative, directory, existing: !!current });
        }
        if (directory) {
            const entries = await fs.promises.readdir(
                path.join(staging, relative),
                { withFileTypes: true }
            );
            for (const entry of entries) {
                if (!relative && entry.name === "includes") continue;
                await visit(
                    path.join(relative, entry.name),
                    entry.isDirectory()
                );
            }
        }
    }
    await visit("", true);
    return changes;
}

async function backupSources(changes: Change[], output: string) {
    const existing = changes.filter((change) => change.existing);
    if (!existing.length) return "";
    const backup = await fs.mkdtemp(
        path.join(path.dirname(output), ".wotr-backup-")
    );
    try {
        for (const { relative } of existing) {
            await fs.copy(
                path.join(output, relative),
                path.join(backup, relative)
            );
        }
    } catch (error) {
        await fs.remove(backup);
        throw error;
    }
    console.info(`Previous source files saved in "${backup}".`);
    return backup;
}

async function installSave(source: string, staging: string, output: string) {
    const changes = await planChanges(source, staging, output);
    const backup = await backupSources(changes, output);
    const applied: Change[] = [];
    try {
        for (const change of changes) {
            const target = path.join(output, change.relative);
            if (change.directory) {
                await fs.mkdir(target);
            } else {
                await fs.rename(path.join(staging, change.relative), target);
            }
            applied.push(change);
        }
    } catch (error) {
        const failures: string[] = [];
        for (const change of applied.reverse()) {
            const target = path.join(output, change.relative);
            try {
                if (change.existing) {
                    await fs.copyFile(
                        path.join(backup, change.relative),
                        target
                    );
                } else if (change.directory) {
                    await fs.rmdir(target);
                } else {
                    await fs.unlink(target);
                }
            } catch (restoreError) {
                failures.push(`${target}: ${restoreError}`);
            }
        }
        if (failures.length) {
            const recovery = backup ? ` Backup: "${backup}".` : "";
            throw new Error(
                `${error}\nRollback incomplete.${recovery}\n${failures.join(
                    "\n"
                )}`
            );
        }
        throw error;
    }
}

export async function extractSaveFile(
    source: string,
    output: string
): Promise<void> {
    if (!(await fs.pathExists(source))) {
        throw new Error(`No source file "${source}".`);
    }
    const destination = path.resolve(output);
    const parent = path.dirname(destination);
    await fs.ensureDir(parent);
    const staging = await fs.mkdtemp(path.join(parent, ".wotr-extract-"));
    try {
        await stageSave(source, staging, destination);
        await installSave(source, staging, destination);
        console.info(`Wrote "${destination}"...`);
    } finally {
        await fs.remove(staging).catch((error) => {
            console.warn(
                `Could not remove temporary directory "${staging}".`,
                error
            );
        });
    }
}
