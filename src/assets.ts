import { Expression, Node } from "luaparse";
import { Scripts, scriptSources } from "./scriptSources";

interface Use {
    profileKey?: string;
    version: string;
    owner: string;
    guid: string | null;
    name: string;
    file: string;
    field: string;
    line?: number;
}

// Keep the full field path (including list indices) for locating the source.
function kind(field: string) {
    if (/MusicPlayer|AudioLibrary|AudioURL/i.test(field)) return "audio";
    if (/assetbundle/i.test(field)) return "bundle";
    if (/collider/i.test(field)) return "collider";
    if (/diffuse|\.normal(URL)?$/i.test(field)) return "texture";
    if (/\.mesh(URL)?$/i.test(field)) return "model";
    if (/faceURL/i.test(field)) return "atlas";
    if (/backURL/i.test(field)) return "back";
    if (/skyURL/i.test(field)) return "background";
    if (/pdf/i.test(field)) return "pdf";
    if (/image/i.test(field)) return "image";
    return "other";
}

interface Identity {
    GUID?: string;
    Nickname?: string;
    Name?: string;
}

type RecordValue = (
    value: string, field: string, line?: number, dynamic?: boolean, child?: Identity
) => void;

function scanData(value: unknown, path: string, record: RecordValue, child?: Identity) {
    if (typeof value === "string") record(value, path, undefined, false, child);
    else if (Array.isArray(value)) {
        // ChildObjects live inside the parent's JSON but have their own TTS identity.
        value.forEach((v, i) =>
            scanData(v, path + "[" + i + "]", record, path.endsWith(".ChildObjects") ? v : child)
        );
    } else if (value && typeof value === "object") {
        for (const [key, v] of Object.entries(value)) scanData(v, path + "." + key, record, child);
    }
}

function scanLua(nodes: Node[], record: RecordValue) {
    // A literal prefix of a generated URL must never enter the list of fetchable URLs.
    const fragments = new Map<Node, Node>();
    const labels = new Map<Node, string>();
    function asset(field: string, value?: Expression) {
        if (!value || !/(url|^mesh|^diffuse|^normal|^collider|^assetbundle|^WebRequest\.\w+)$/i.test(field))
            return;
        const label = "LuaScript." + field;
        labels.set(value, label);
        if (value.type !== "StringLiteral" && value.type !== "NilLiteral")
            record("", label, value.loc!.start.line, true);
    }
    for (const node of nodes) {
        if (node.type === "BinaryExpression" && node.operator === "..") {
            fragments.set(node.left, node);
            fragments.set(node.right, node);
        } else if (node.type === "TableKeyString") {
            asset(node.key.name, node.value);
        } else if (node.type === "LocalStatement" || node.type === "AssignmentStatement") {
            node.variables.forEach((v, i) => {
                if (v.type === "Identifier") asset(v.name, node.init[i]);
                if (v.type === "MemberExpression") asset(v.identifier.name, node.init[i]);
            });
        } else if (node.type === "CallExpression" && node.base.type === "MemberExpression") {
            const { base, identifier } = node.base;
            if (base.type === "Identifier" && base.name === "WebRequest")
                asset("WebRequest." + identifier.name, node.arguments[0]);
            if (identifier.name === "format" && node.arguments.length)
                fragments.set(node.arguments[0], node);
        }
    }
    for (const node of nodes) {
        if (node.type !== "StringLiteral") continue;
        const raw = node.raw;
        const bracket = /^\[=*\[/.exec(raw);
        const width = bracket ? bracket[0].length : 1;
        const text = raw.slice(width, -width);
        if (!/https?:\/\//i.test(text)) continue;
        let parent: Node = node;
        while (fragments.has(parent)) parent = fragments.get(parent)!;
        if (parent !== node && labels.has(parent)) continue; // already flagged at the assignment
        const computed = parent !== node || (!bracket && text.includes("\\"));
        record(text, labels.get(node) || "LuaScript", node.loc!.start.line, computed);
    }
}

function scanXml(xml: string, record: RecordValue) {
    const attribute = /([\w:.-]+)\s*=\s*(["'])([\s\S]*?)\2/g;
    let match;
    while ((match = attribute.exec(xml))) {
        const value = match[3].replace(/&amp;/g, "&");
        const dynamic = /\{.+?\}|\$\(/.test(value);
        if (!/https?:\/\//i.test(value) && !(dynamic && /url|image|src/i.test(match[1]))) continue;
        record(value, "XmlUI." + match[1], xml.slice(0, match.index).split("\n").length, dynamic);
    }
}

/** Offline inventory of reachable sources. Do not execute Lua or resolve URLs. */
export function collectAssets(graph: Scripts, sources = scriptSources(graph), edition?: string) {
    const { global, objects } = graph.tree;
    const saveName = global.save.SaveName;
    const version = edition || (saveName === "WarOfTheRing" ? "EN"
        : saveName === "Война Кольца RUS + All DLC" ? "RU" : "unknown");
    const byUrl = new Map<string, (Use & { kind: string })[]>();
    const review: (Use & { reason: string; value?: string })[] = [];
    const owners = new Map(objects.map(entry => [entry.path, entry.object] as const));

    function recorder(owner: string, file = owner): RecordValue {
        return (value, field, line, dynamic, child) => {
            const object = child || owners.get(owner);
            const guid = object?.GUID || null;
            const name = object ? object.Nickname || object.Name || owner : "Global";
            const use = { version, owner, guid, name, file, field, line };
            if (dynamic) {
                review.push({ ...use, reason: "computed address", value: value || undefined });
                return;
            }
            const url = value.trim();
            if (!/^https?:\/\//i.test(url)) return;
            if (/\s|[{}\\]/.test(url) || !/^https?:\/\/[^/?#]+/i.test(url)) {
                review.push({ ...use, reason: "ambiguous address", value });
                return;
            }
            const uses = byUrl.get(url) || [];
            uses.push({ ...use, kind: kind(field) });
            byUrl.set(url, uses);
        };
    }

    scanData(global.save, "Save", recorder(global.path));
    for (const entry of objects) scanData(entry.object, "Object", recorder(entry.path));
    for (const source of sources) {
        const record = recorder(source.owner, source.file);
        if (source.nodes) scanLua(source.nodes, record);
        else if (source.field === "XmlUI") scanXml(source.text, record);
        else {
            // LuaScriptState can also be arbitrary text. It is never executable code.
            let state: unknown = source.text;
            try {
                state = JSON.parse(source.text);
            } catch {
                // Keep the original text.
            }
            scanData(state, source.field, record);
        }
    }
    const assets = Array.from(byUrl.keys()).sort().map(url => ({ url, uses: byUrl.get(url)! }));
    return { version, saveName, assets, review };
}
