import {
    ExpandedObjectState,
    ExpandedSaveState,
    SplitObjectState,
    SplitSaveState,
} from "@matanlurey/tts-expander";
import fs from "fs-extra";
import path from "path";

type Node = SplitSaveState | SplitObjectState;
type ObjectData = SplitObjectState["metadata"]["contents"];

interface Source {
    file: string;
    reference: string;
    script?: string;
}

// Several cards share a GUID, even within a single deck.
function identity(object: ObjectData) {
    return JSON.stringify([object.GUID, object.CardID]);
}

function localPath(reference: string) {
    const name = path.posix.normalize(reference.replace(/\\/g, "/"));
    if (
        !name.endsWith(".json") ||
        name.startsWith("/") ||
        name.includes(":") ||
        name.startsWith("../")
    ) {
        throw new Error(`Invalid object path "${reference}".`);
    }
    return name;
}

async function readSources(manifest: string) {
    const root: ExpandedSaveState = await fs.readJson(manifest);
    if (!root.Save) {
        throw new Error(
            `Expected an existing source manifest at "${manifest}".`
        );
    }
    const objects = new Map<string, Source>();
    async function readObject(folder: string, reference: string) {
        const file = path.join(folder, localPath(reference));
        const data: ExpandedObjectState = await fs.readJson(file);
        const key = identity(data.Object);
        if (data.Object.GUID) {
            if (objects.has(key)) {
                throw new Error(`Ambiguous object ${key} in "${file}".`);
            }
            objects.set(key, {
                file,
                reference,
                script: data.Object.LuaScript,
            });
        }
        const base = path.join(
            path.dirname(file),
            path.basename(file).split(".")[0]
        );
        for (const child of data.ContainedObjectPaths || []) {
            await readObject(base, child);
        }
        for (const state of Object.values(data.StatesPaths || {})) {
            await readObject(base + ".States", state);
        }
    }
    const base = path.join(
        path.dirname(manifest),
        path.basename(manifest).split(".")[0]
    );
    for (const child of root.ObjectPaths || []) {
        await readObject(base, child);
    }
    return { objects, script: root.Save.LuaScript };
}

function requiredModules(script: string) {
    const names: string[] = [];
    const requires = /^\s*require\(\s*['"]!\/([^'"]+)['"]\s*\)/gm;
    let match;
    while ((match = requires.exec(script))) names.push(match[1]);
    return names;
}

async function protectModules(
    node: Node,
    old: Source,
    output: string,
    file: string
) {
    if (!old.script?.startsWith("#include ")) return;
    const script = path.resolve(
        path.dirname(old.file),
        old.script.slice("#include ".length).trim()
    );
    const modules = path.join(output, "includes");
    if (script.startsWith(modules + path.sep)) {
        // The compiled save contains the module text without its source path.
        // Reuse the link and let the staged rebuild reject any conflicting edits.
        const link = path
            .relative(path.dirname(file), script)
            .split(path.sep)
            .join("/");
        node.metadata.contents.LuaScript = `#include ${link}`;
        delete node.luaScript;
        return;
    }
    if (!script.startsWith(output + path.sep) || !(await fs.pathExists(script)))
        return;
    const previous = await fs.readFile(script, "utf8");
    const extracted = requiredModules(node.luaScript?.contents || "");
    for (const name of requiredModules(previous)) {
        if (!extracted.includes(name)) {
            throw new Error(
                `Extraction would remove the reference to "${name}" in "${script}".`
            );
        }
    }
}

/** Reuse the project's paths while keeping the order from the incoming save. */
export async function reuseSourceLayout(
    tree: SplitSaveState,
    output: string,
    staging: string
) {
    const manifest = path.join(output, tree.metadata.filePath);
    if (!(await fs.pathExists(manifest))) return;
    const { objects, script } = await readSources(manifest);
    await protectModules(
        tree,
        { file: manifest, reference: tree.metadata.filePath, script },
        output,
        manifest
    );

    async function visit(
        child: { filePath: string; contents: SplitObjectState },
        folder: string
    ) {
        const node = child.contents;
        const old = objects.get(identity(node.metadata.contents));
        if (old) {
            child.filePath = old.reference;
            node.metadata.filePath = localPath(old.reference);
        }
        const name = node.metadata.filePath;
        const file = path.join(folder, name);
        if (old)
            await protectModules(node, old, output, path.join(output, file));
        // SplitIO writes all sidecars relative to the parent object's folder.
        if (path.dirname(name) !== ".")
            await fs.ensureDir(path.join(staging, path.dirname(file)));
        for (const [field, fragment, extension] of [
            ["LuaScript", node.luaScript, ".lua"],
            ["LuaScriptState", node.luaScriptState, ".state.json"],
            ["XmlUI", node.xmlUi, ".xml"],
        ] as const) {
            if (!fragment) continue;
            fragment.filePath = name.slice(0, -".json".length) + extension;
            node.metadata.contents[field] = `#include ./${path.basename(
                fragment.filePath
            )}`;
        }
        const base = path.join(
            path.dirname(file),
            path.basename(name).split(".")[0]
        );
        for (const nested of node.children || []) await visit(nested, base);
        for (const state of Object.values(node.states))
            await visit(state, base + ".States");
    }
    for (const child of tree.children || []) {
        await visit(child, tree.metadata.filePath.split(".")[0]);
    }
}
