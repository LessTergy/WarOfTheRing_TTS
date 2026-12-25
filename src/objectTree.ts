import { ExpandedObjectState, ExpandedSaveState } from "@matanlurey/tts-expander";
import fs from "fs-extra";
import path from "path";

export interface SourceObject {
    /** Paths relative to the manifest directory, including the parent JSON file. */
    path: string;
    parent: string;
    /** Original link for extraction, including its spelling and subfolders. */
    reference: string;
    state?: string;
    /** Preserve raw TTS fields, including inline content and #include directives. */
    object: ExpandedObjectState["Object"];
}

// The expander uses the part before the first dot, omitting GUID and extension.
export function objectFolder(file: string) {
    return path.join(path.dirname(file), path.basename(file).split(".")[0]);
}

export function isInside(root: string, file: string) {
    const relative = path.relative(root, file);
    return (
        relative !== "" &&
        relative !== ".." &&
        !relative.startsWith(".." + path.sep) &&
        !path.isAbsolute(relative)
    );
}

function isRecord(value: unknown) {
    return value !== null && typeof value === "object" && !Array.isArray(value);
}

/** Read the reachable source tree in save order without expanding or executing scripts. */
export async function readObjectTree(manifest: string) {
    const directory = await fs.realpath(path.dirname(path.resolve(manifest)));
    const name = path.basename(manifest);
    const root: ExpandedSaveState = await fs.readJson(manifest);
    if (!isRecord(root?.Save)) {
        throw new Error(`Expected an existing source manifest at "${manifest}".`);
    }

    const base = objectFolder(name);
    const boundary = path.join(directory, base);
    const objects: SourceObject[] = [];
    const byGuid = new Map<string, SourceObject[]>();
    const active = new Map<string, string>();

    async function visit(
        parent: string,
        folder: string,
        reference: string,
        field: string,
        state?: string
    ) {
        const origin = `${parent} ${field} -> ${reference}`;
        const link = typeof reference === "string" ? reference.replace(/\\/g, "/") : "";
        const file = path.resolve(directory, folder, link);
        if (
            !link.endsWith(".json") ||
            link.startsWith("/") ||
            link.includes(":") ||
            !isInside(boundary, file)
        ) {
            throw new Error(`Invalid object path: ${origin}`);
        }

        const relative = path.relative(directory, file).split(path.sep).join("/");
        let data: ExpandedObjectState;
        let real: string;
        try {
            real = await fs.realpath(file);
            if (!isInside(boundary, real)) throw new Error("Invalid object path through link");
            if (active.has(real)) {
                const chain = Array.from(active.values()).concat(relative);
                throw new Error(`Object cycle: ${chain.join(" -> ")}`);
            }
            data = await fs.readJson(real);
            if (!isRecord(data?.Object)) {
                throw new Error("Expected an Object record");
            }
            if (data.StatesPaths !== undefined && !isRecord(data.StatesPaths)) {
                throw new Error("Expected a mapping in StatesPaths");
            }
        } catch (error) {
            throw new Error(`${origin} (${relative}): ${error.message}`);
        }

        const entry = { path: relative, parent, reference, state, object: data.Object };
        objects.push(entry);
        const guid = data.Object.GUID;
        if (guid) {
            const matches = byGuid.get(guid) || [];
            matches.push(entry);
            byGuid.set(guid, matches);
        }

        active.set(real, relative);
        const children = objectFolder(relative);
        await visitList(relative, children, "ContainedObjectPaths", data.ContainedObjectPaths);
        for (const [key, ref] of Object.entries(data.StatesPaths || {})) {
            await visit(relative, children + ".States", ref, `StatesPaths[${key}]`, key);
        }
        active.delete(real);
    }

    async function visitList(
        parent: string,
        folder: string,
        field: string,
        refs: string[] = []
    ) {
        if (!Array.isArray(refs)) throw new Error(`${parent}: expected an array in ${field}`);
        for (let i = 0; i < refs.length; i++) {
            await visit(parent, folder, refs[i], `${field}[${i}]`);
        }
    }

    await visitList(name, base, "ObjectPaths", root.ObjectPaths);
    return { global: { path: name, save: root.Save }, objects, byGuid };
}
