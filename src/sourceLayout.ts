import { SplitObjectState, SplitSaveState } from "@matanlurey/tts-expander";
import fs from "fs-extra";
import path from "path";
import { objectFolder, readObjectTree } from "./objectTree";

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
    const tree = await readObjectTree(manifest);
    const objects = new Map<string, Source>();
    for (const entry of tree.objects) {
        // Extraction may only reuse references local to the destination container.
        localPath(entry.reference);
        if (!entry.object.GUID) continue;
        const key = identity(entry.object);
        const file = path.join(path.dirname(manifest), entry.path);
        const previous = objects.get(key);
        if (previous) {
            throw new Error(`Ambiguous object ${key} in "${previous.file}" and "${file}".`);
        }
        objects.set(key, {
            file,
            reference: entry.reference,
            script: entry.object.LuaScript,
        });
    }
    return { objects, script: tree.global.save.LuaScript };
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
        const base = objectFolder(file);
        for (const nested of node.children || []) await visit(nested, base);
        for (const state of Object.values(node.states))
            await visit(state, base + ".States");
    }
    for (const child of tree.children || []) {
        await visit(child, objectFolder(tree.metadata.filePath));
    }
}
