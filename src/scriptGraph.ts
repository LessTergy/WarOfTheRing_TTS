import fs from "fs-extra";
import path from "path";
import { isInside, readObjectTree } from "./objectTree";

const fields = ["LuaScript", "XmlUI", "LuaScriptState"] as const;
type Field = typeof fields[number];

export interface ScriptLink {
    /** Manifest for Global, otherwise the object's JSON path (GUIDs can repeat). */
    owner: string;
    field: Field;
    from: string;
    line?: number;
    to: string;
}

// Only literal, standalone imports in source files. State is opaque TTS data.
function moduleName(line: string, field: Field) {
    if (field === "XmlUI") {
        return /^\s*<!--\s*#include\s+!\/(.+?)\s*-->\s*$/.exec(line)?.[1];
    }
    const call = /^\s*require\s*\(\s*(['"])!\/([^'"]+)\1\s*\)\s*;?\s*(?:--.*)?$/.exec(line);
    return call?.[2] || /^\s*#include\s+!\/(\S+)\s*$/.exec(line)?.[1];
}

/** Read each source once, but track its dependencies in every TTS environment. */
export async function readScriptGraph(manifest: string) {
    const tree = await readObjectTree(manifest);
    const root = await fs.realpath(path.dirname(path.resolve(manifest)));
    const modules = path.join(root, "includes");
    const files = new Map<string, string>();
    const links: ScriptLink[] = [];

    async function resolveSource(base: string, boundary: string, reference: string) {
        const link = reference.replace(/\\/g, "/");
        const file = path.resolve(base, link);
        if (link.startsWith("/") || link.includes(":") || !isInside(boundary, file)) {
            throw new Error("Invalid script path");
        }
        const real = await fs.realpath(file);
        if (!isInside(boundary, real)) throw new Error("Invalid script path through link");
        const to = path.relative(root, real).split(path.sep).join("/");
        let source = files.get(to);
        if (source === undefined) {
            source = await fs.readFile(real, "utf8");
            files.set(to, source);
        }
        return { to, source };
    }

    async function readOwner(owner: string, data: Partial<Record<Field, string>>) {
        for (const field of fields) {
            const value = data[field];
            if (!value) continue;
            const include = /^#include\s+(.+?)\s*$/.exec(value);
            if (!include) throw new Error(`${owner} ${field}: expected #include`);
            const expanded = new Set<string>();
            const active = new Set<string>();

            const visit = async (
                from: string,
                reference: string,
                line?: number
            ): Promise<void> => {
                const origin = line ? `${from}:${line}` : from;
                const context = `${owner} ${field}: ${origin} -> ${
                    line ? "includes/" : ""
                }${reference}`;
                const base = line ? modules : path.dirname(path.join(root, from));
                const boundary = line ? modules : root;
                const { to, source } = await resolveSource(base, boundary, reference).catch(
                    (error) => {
                        throw new Error(`${context}: ${error.message}`);
                    }
                );
                links.push({ owner, field, from, line, to });
                if (active.has(to)) {
                    throw new Error(
                        `${context}: import cycle: ${Array.from(active)
                            .concat(to)
                            .join(" -> ")}`
                    );
                }
                if (expanded.has(to)) return;
                if (field === "LuaScriptState") return;
                active.add(to);
                const extension = field === "XmlUI" ? ".xml" : ".ttslua";
                const lines = source.split(/\r?\n/);
                for (let i = 0; i < lines.length; i++) {
                    const name = moduleName(lines[i], field);
                    if (name) await visit(to, name + extension, i + 1);
                }
                active.delete(to);
                expanded.add(to);
            };

            await visit(owner, include[1]);
        }
    }

    await readOwner(tree.global.path, tree.global.save);
    for (const entry of tree.objects) await readOwner(entry.path, entry.object);
    return { tree, files, links };
}
