import fs from "fs-extra";
import path from "path";
import { SourceObject } from "./objectTree";

// Paths identify the source assets even when two translated captions are identical.
const roles = new Map([
    ["Cards.RingBearers", ["CharacterCardsBase/The_Ring-bearers_Frodo_&_Samwise.a456d0.208920.json", "Card"]],
    ["RingModels.Flat", ["Components_Bag/CharacterUnits/The_Ring-bearers_2D.json", "Figurine_Custom"]],
    ["RingModels.Solid", ["Components_Bag/CharacterUnits/The_Ring-bearers_3D.json", "Custom_Model"]],
    ["RingModels.Square", ["Components_Bag/CharacterUnits/The_Ring-bearers_Square.json", "Custom_Model"]],
]);

export function bindRoles(source: string, objects: SourceObject[]) {
    const seen = new Set<string>();
    const registry = source.replace(/--\[\[id:([\w.]+)\]\]"([a-f0-9]{6})"/g, (_, key, fallback) => {
        const role = roles.get(key);
        if (!role || seen.has(key)) throw new Error("Unknown or duplicate role " + key);
        seen.add(key);
        const targets = objects.filter(entry => entry.path.replace(/\\/g, "/") === "WarOfTheRing/" + role[0]);
        const object = targets[0]?.object;
        if (targets.length !== 1 || object.Name !== role[1] || object.GUID !== fallback ||
            objects.filter(entry => entry.object.GUID === fallback).length !== 1)
            throw new Error("Missing, ambiguous or invalid role " + key);
        return JSON.stringify(object.GUID);
    });
    for (const key of Array.from(roles.keys())) {
        if (!seen.has(key)) throw new Error("Missing binding " + key);
    }
    return registry;
}

export async function writeRoleIds(root: string, objects: SourceObject[]) {
    const file = path.join(root, "includes/IdController.ttslua");
    const registry = bindRoles(await fs.readFile(file, "utf8"), objects);
    await fs.writeFile(file, registry);
}
