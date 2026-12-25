import { Node, parse, TableConstructorExpression } from "luaparse";

// Each selector identifies one table in the shared Lua source. Only its specified
// numeric literals are replaced, so heights and other script text stay shared.
type Vector = [number, number, number];
interface Position {
    key: string;
    owner: string;
    original: Vector;
    axes: string;
}

export const positions: Record<string, Position[]> = {
    "ArmySpawnController.ttslua": [
        {
            key: "elves.regular",
            owner: "local ElvesRegularConfig",
            original: [12.28, 1.08, 17.81],
            axes: "xz",
        },
        {
            key: "elves.elite",
            owner: "local ElvesEliteConfig",
            original: [13.55, 1.08, 17.85],
            axes: "xz",
        },
        {
            key: "elves.leader",
            owner: "local ElvesLeaderConfig",
            original: [11.99, 1.35, 15.96],
            axes: "xz",
        },
    ],
    "CharacterSpawnController.ttslua": [
        {
            key: "thranduil",
            owner: 'Name = "Thranduil: King of the Woodland Realm"',
            original: [14.87, 0.96, 15.15],
            axes: "xz",
        },
    ],
    "FateOfEreborExpansionController.ttslua": [
        {
            key: "erebor.stronghold",
            owner: "local ereborStrongholdPosition",
            original: [17.92, 1.16, 20.87],
            axes: "z",
        },
        {
            key: "erebor.control",
            owner: "local ereborControlMarkerPosition",
            original: [18.35, 9, 21.32],
            axes: "xz",
        },
        {
            key: "ironHills.city",
            owner: "local ironHillsPosition",
            original: [21.92, 1.09, 21.1],
            axes: "z",
        },
        {
            key: "ironHills.control",
            owner: "local ironHillsControlMarkerPosition",
            original: [21.45, 9, 21.3],
            axes: "xz",
        },
        {
            key: "dale.fort",
            owner: 'local Fort = getObjectFromGUID("42366d").clone',
            original: [17.65, 1.01, 15.43],
            axes: "x",
        },
        { key: "dale.fort", owner: "Fort.setPosition", original: [17.65, 0.93, 15.43], axes: "x" },
        { key: "dale.fort", owner: "Fort.setPosition", original: [17.65, 1.01, 15.43], axes: "x" },
    ],
    "KingsExpansionController.ttslua": [
        {
            key: "helmsDeep.overlay",
            owner: 'getObjectFromGUID("534719").setPosition',
            original: [0.04, 0.91, -6.31],
            axes: "z",
        },
    ],
};

// luaparse returns ranges when requested, but its Node typings omit them.
function range(node: Node) {
    return (node as Node & { range: [number, number] }).range;
}

export function localizePositions(
    file: string,
    source: string,
    numberFor: (key: string) => number
) {
    const owners: Node[] = [];
    const tables: TableConstructorExpression[] = [];
    parse(source, {
        luaVersion: "5.2",
        ranges: true,
        onCreateNode(node) {
            if (node.type === "LocalStatement" || node.type === "CallStatement") owners.push(node);
            if (node.type === "TableConstructorExpression") {
                if (node.fields.length === 3) tables.push(node);
                owners.push(node);
            }
        },
    });
    const edits = new Map<number, { end: number; value: number }>();
    for (const { key, owner, original, axes } of positions[file]) {
        const scopes = owners.filter((node) => {
            const text = source.slice(...range(node));
            const scope =
                node.type === "TableConstructorExpression" ? text.slice(1).trimStart() : text;
            return scope.startsWith(owner) && /^[\s(,=]/.test(scope.slice(owner.length));
        });
        const matches = tables.filter((table) => {
            const [start, end] = range(table);
            return (
                scopes.some((n) => range(n)[0] <= start && end <= range(n)[1]) &&
                table.fields.every(
                    (field, i) =>
                        (field.type === "TableValue" ||
                            (field.type === "TableKeyString" && field.key.name === "xyz"[i])) &&
                        source.slice(...range(field.value)) === String(original[i])
                )
            );
        });
        if (matches.length !== 1)
            throw new Error(`${file}: ${key} matched ${matches.length} positions`);
        for (const axis of axes.split("")) {
            const [start, end] = range(matches[0].fields["xyz".indexOf(axis)].value);
            if (edits.has(start)) throw new Error(`${file}: duplicate target ${key}.${axis}`);
            edits.set(start, { end, value: numberFor(key + "." + axis) });
        }
    }
    for (const [start, edit] of Array.from(edits).sort(([a], [b]) => b - a)) {
        source = source.slice(0, start) + edit.value + source.slice(edit.end);
    }
    return source;
}
