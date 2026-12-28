import fs from "fs-extra";
import path from "path";
import { SourceObject } from "./objectTree";

// Paths identify the source assets even when two translated captions are identical.
const roles = new Map([
    ["BalrogStatus", ["Balrog_Status_Counter.792f54.json", "Custom_Model"]],
    ["BalrogDice", ["Dice/Balrog_Die.e7073a.json", "Custom_Model"]],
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
    // TTS may reuse a GUID in another deck. Resolve only in its original container.
    const events = registry.replace(/(\w+) = --\[\[event:(\w+):(\d+)\]\]"(\w+)"/g,
        (_, key, deck, card, guid) => {
            const role = "Cards." + key;
            if (seen.has(role)) throw new Error("Duplicate role " + role);
            seen.add(role);
            const parents = objects.filter(o => o.object.GUID === deck && o.object.Name.startsWith("Deck"));
            const matches = objects.filter(o => o.parent === parents[0]?.path && o.object.GUID === guid);
            const target = matches[0]?.object;
            if (parents.length !== 1 || matches.length !== 1 || target.Name !== "Card" ||
                target.CardID !== Number(card)) throw new Error("Invalid event binding " + role);
            return key + " = " + JSON.stringify(target.GUID);
        });
    if (events.includes("--[[event:")) throw new Error("Malformed event binding");
    const models = events.replace(/(\w+) = --\[\[models\]\](\{[^\n]+\})/g, (_, role, body: string) => {
        if (seen.has(role)) throw new Error("Duplicate model role " + role);
        seen.add(role);
        const bag = objects.find(o => o.object.GUID === "0e5fd1");
        for (const setting of ["2D", "3D", "Square"]) {
            const field = setting === "Square" ? setting : '\\["' + setting + '"\\]';
            const guid = new RegExp(field + ' = "([a-f0-9]{6})"').exec(body)?.[1];
            const matches = objects.filter(o => o.parent === bag?.path && o.object.GUID === guid);
            const desc = matches[0]?.object.Description || "";
            if (!guid || seen.has(guid) || matches.length !== 1 || !/^(Character|Minion);/.test(desc) ||
                !desc.includes(";" + setting + ";")) throw new Error("Invalid model " + role + "." + setting);
            seen.add(guid);
        }
        return role + " = " + body;
    });
    return models.replace(/(\w+) = --\[\[card:(\d+)\]\]"(\w+)"/g, (_, key, card, guid) => {
        const role = "Cards." + key;
        const targets = objects.filter(o => o.object.GUID === guid);
        const target = targets[0]?.object;
        if (seen.has(role) || targets.length !== 1 || target.Name !== "Card" || target.CardID !== Number(card))
            throw new Error("Invalid character binding " + role);
        seen.add(role);
        return key + " = " + JSON.stringify(target.GUID);
    });
}

export async function writeRoleIds(root: string, objects: SourceObject[]) {
    const file = path.join(root, "includes/IdController.ttslua");
    const registry = bindRoles(await fs.readFile(file, "utf8"), objects);
    await fs.writeFile(file, registry);
}
