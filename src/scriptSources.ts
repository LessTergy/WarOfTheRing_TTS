import { Node, parse } from "luaparse";
import { readScriptGraph } from "./scriptGraph";

export type Scripts = ReturnType<typeof readScriptGraph> extends Promise<infer T> ? T : never;

export function luaNodes(source: string, file: string) {
    const nodes: Node[] = [];
    try {
        parse(source.replace(/^[ \t]*#include\s+!\/[^\r\n]*/gm, ""), {
            luaVersion: "5.2",
            locations: true,
            comments: false,
            scope: true,
            onCreateNode: (node) => nodes.push(node),
        });
    } catch (error) {
        throw new Error(`${file}: ${error.message}`);
    }
    return nodes;
}

/** Share one parse per file, keeping each distinct TTS owner. */
export function scriptSources({ files, links }: Scripts) {
    const sources = [];
    const seen = new Set<string>();
    const parsed = new Map<string, Node[]>();
    for (const { owner, field, to: file } of links) {
        const key = JSON.stringify([owner, field, file]);
        if (seen.has(key)) continue;
        seen.add(key);
        const source = files.get(file)!;
        if (field === "LuaScript") {
            const nodes = parsed.get(file) || luaNodes(source, file);
            parsed.set(file, nodes);
            sources.push({ owner, file, field, nodes });
        } else {
            const text = field === "XmlUI"
                ? source.replace(/<!--[\s\S]*?-->|<!\[CDATA\[[\s\S]*?\]\]>/g, (match) =>
                      match.replace(/[^\n]/g, " ")
                  )
                : source;
            sources.push({ owner, file, field, text });
        }
    }
    return sources;
}
