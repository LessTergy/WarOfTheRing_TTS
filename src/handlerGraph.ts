import { parse, Node, Identifier, Expression } from "luaparse";
import { readScriptGraph } from "./scriptGraph";

type Scripts = ReturnType<typeof readScriptGraph> extends Promise<infer T> ? T : never;
interface Site {
    owner: string;
    file: string;
    line: number;
}
interface Reference extends Site {
    kind: string;
    target?: string;
    name?: string;
    placeholder?: boolean;
}

// luaparse leaves string values null in its default Unicode-safe mode.
// Escaped names need runtime interpretation.
function literal(expr?: Expression) {
    if (expr?.type !== "StringLiteral") return;
    return /^(["'])([^\\]*)\1$/.exec(expr.raw)?.[2];
}

function identifier(expr?: Expression) {
    return expr?.type === "Identifier" ? expr.name : undefined;
}

function local(id: Identifier) {
    return (id as Identifier & { isLocal?: boolean }).isLocal;
}

function fields(expr?: Expression) {
    const values = new Map<string, Expression>();
    if (expr?.type === "TableConstructorExpression") {
        for (const field of expr.fields) {
            if (field.type === "TableValue") continue;
            const key = field.type === "TableKeyString" ? field.key.name : literal(field.key);
            if (key) values.set(key, field.value);
        }
    }
    return values;
}

function zero(expr?: Expression) {
    return expr?.type === "NumericLiteral" && expr.value === 0;
}

function luaNodes(source: string, file: string) {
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

export function linkHandlers({ tree, files, links }: Scripts) {
    const global = tree.global.path;
    const definitions: (Site & { name: string })[] = [];
    const references: Reference[] = [];
    const dynamic = new Set<string>();
    const uncertain = new Set<string>();
    const seen = new Set<string>();
    const parsed = new Map<string, Node[]>();

    function guid(id?: string) {
        const matches = id && tree.byGuid.get(id);
        return matches && matches.length === 1 ? matches[0].path : undefined;
    }

    function scanLua(owner: string, file: string, nodes: Node[]) {
        const site = (node: Node) => ({ owner, file, line: node.loc!.start.line });
        function target(expr?: Expression) {
            if (expr?.type === "Identifier" && !local(expr)) {
                if (expr.name === "Global") return global;
                if (expr.name === "self") return owner;
            }
            if (
                expr?.type === "CallExpression" &&
                identifier(expr.base) === "getObjectFromGUID"
            )
                return guid(literal(expr.arguments[0]));
        }

        // A button factory can supply the owner before .click_function is assigned.
        const factories = new Map<string, string | undefined>();
        const templates = new Set<Node>();
        for (const node of nodes) {
            if (node.type !== "FunctionDeclaration" || node.identifier?.type !== "Identifier")
                continue;
            const body = node.body;
            if (body.length === 1 && body[0].type === "ReturnStatement") {
                const table = fields(body[0].arguments[0]);
                templates.add(body[0].arguments[0]);
                factories.set(node.identifier.name, target(table.get("function_owner")));
            }
        }
        const buttons = new Map<string, string | undefined>();

        for (const node of nodes) {
            if (
                node.type === "FunctionDeclaration" &&
                !node.isLocal &&
                node.identifier?.type === "Identifier" &&
                !local(node.identifier)
            ) {
                definitions.push({ ...site(node), name: node.identifier.name });
            }
            if (node.type === "LocalStatement" || node.type === "AssignmentStatement") {
                node.variables.forEach((v, i) => {
                    const value = node.init[i];
                    if (v.type === "Identifier") {
                        if (node.type === "AssignmentStatement" && !local(v)) {
                            if (value?.type === "FunctionDeclaration")
                                definitions.push({ ...site(v), name: v.name });
                            else if (
                                value?.type === "Identifier" ||
                                value?.type === "CallExpression"
                            )
                                uncertain.add(JSON.stringify([owner, v.name]));
                        }
                        const factory =
                            value?.type === "CallExpression" && identifier(value.base);
                        const buttonOwner = factory
                            ? factories.get(factory)
                            : target(fields(value).get("function_owner"));
                        buttons.set(
                            v.name,
                            buttons.has(v.name) && buttons.get(v.name) !== buttonOwner
                                ? undefined
                                : buttonOwner
                        );
                    }
                    if (
                        v.type === "IndexExpression" &&
                        ["_G", "_ENV"].includes(identifier(v.base) || "")
                    ) {
                        const name = literal(v.index);
                        if (name && value?.type === "FunctionDeclaration")
                            definitions.push({ ...site(v), name });
                        else dynamic.add(owner);
                    }
                    if (v.type !== "MemberExpression") return;
                    const key = identifier(v.base);
                    if (key && v.identifier.name === "function_owner")
                        buttons.set(key, target(value));
                    if (v.identifier.name === "click_function")
                        references.push({
                            ...site(v),
                            kind: "click_function",
                            target: key && buttons.get(key),
                            name: literal(value),
                        });
                });
            }
            if (node.type === "TableConstructorExpression") {
                const table = fields(node);
                const click = table.get("click_function");
                if (click)
                    references.push({
                        ...site(click),
                        kind: "click_function",
                        target: target(table.get("function_owner")),
                        name: literal(click),
                        placeholder:
                            templates.has(node) ||
                            (zero(table.get("width")) && zero(table.get("height"))),
                    });
            }
            if (node.type !== "CallExpression") continue;
            const [first, second] = node.arguments;
            if (identifier(node.base) === "startLuaCoroutine") {
                references.push({
                    ...site(node),
                    kind: "startLuaCoroutine",
                    target: target(first),
                    name: literal(second),
                });
            }
            if (node.base.type === "MemberExpression" && node.base.identifier.name === "call") {
                references.push({
                    ...site(node),
                    kind: "call",
                    target: target(node.base.base),
                    name: literal(first),
                });
            }
        }
    }

    for (const { owner, field, to: file } of links) {
        const key = JSON.stringify([owner, field, file]);
        if (seen.has(key) || field === "LuaScriptState") continue;
        seen.add(key);
        const source = files.get(file)!;
        if (field === "LuaScript") {
            const nodes = parsed.get(file) || luaNodes(source, file);
            parsed.set(file, nodes);
            scanLua(owner, file, nodes);
        } else {
            const xml = source.replace(/<!--[\s\S]*?-->|<!\[CDATA\[[\s\S]*?\]\]>/g, (match) =>
                match.replace(/[^\n]/g, " ")
            );
            const event = /\b(on[A-Z]\w*)\s*=\s*(["'])(.*?)\2/g;
            let match;
            while ((match = event.exec(xml))) {
                const parts = /^(?:(\w+)\/)?([a-zA-Z_]\w*)(?:\(.*\))?$/.exec(match[3].trim());
                const prefix = parts?.[1];
                references.push({
                    owner,
                    file,
                    line: xml.slice(0, match.index).split("\n").length,
                    kind: match[1],
                    name: parts?.[2],
                    target: !prefix ? owner : prefix === "Global" ? global : guid(prefix),
                });
            }
        }
    }
    // Keep every candidate. A menu can redefine the same global on each step.
    const index = new Map<string, typeof definitions>();
    for (const definition of definitions) {
        const key = JSON.stringify([definition.owner, definition.name]);
        const group = index.get(key) || [];
        group.push(definition);
        index.set(key, group);
    }
    const handlers = references.map((ref) => {
        const key = JSON.stringify([ref.target, ref.name]);
        const matches = index.get(key) || [];
        let reason: string | undefined;
        if (!ref.name) reason = "dynamic name";
        else if (!ref.target) reason = "unknown owner";
        else if (!matches.length) {
            if (ref.placeholder) reason = "label or button template";
            else if (dynamic.has(ref.target) || uncertain.has(key)) reason = "dynamic binding";
        }
        const status = matches.length ? "linked" : reason ? "review" : "error";
        return { ...ref, status, reason, matches };
    });
    return { definitions, handlers };
}
