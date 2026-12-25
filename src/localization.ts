import fs from "fs-extra";
import path from "path";
import { localizePositions, positions } from "./localizedPositions";
import { readObjectTree } from "./objectTree";

type Value = string | number;
type Binding = [string, string, string, number?];
export interface Profile {
    locale: string;
    bindings: Binding[];
    values: Map<string, Value>;
}

export async function readProfile(locale: string, directory = "mod/locales"): Promise<Profile> {
    if (locale !== "en" && locale !== "ru") throw new Error("Unknown locale: " + locale);
    const bindings: Binding[] = await fs.readJson(path.join(directory, "bindings.json"));
    const rows: unknown = await fs.readJson(path.join(directory, locale + ".json"));
    return { locale, bindings, values: profileValues(locale, rows, bindings) };
}

export function profileValues(locale: string, rows: unknown, bindings: Binding[]) {
    const keys = new Set(bindings.map(([key]) => key));
    for (const group of Object.values(positions)) {
        for (const { key, axes } of group) {
            for (const axis of axes.split("")) keys.add(key + "." + axis);
        }
    }
    if (!Array.isArray(rows)) throw new Error(`${locale}: expected profile entries`);
    const values = new Map<string, Value>();
    for (const row of rows) {
        if (!Array.isArray(row) || row.length !== 2 || typeof row[0] !== "string") {
            throw new Error(`${locale}: invalid profile entry ${JSON.stringify(row)}`);
        }
        const [key, value] = row;
        if (values.has(key)) throw new Error(`${locale}: duplicate key ${key}`);
        if (!keys.delete(key)) throw new Error(`${locale}: unknown key ${key}`);
        if (typeof value === "string" ? !value.trim() : !Number.isFinite(value)) {
            throw new Error(`${locale}: invalid value for ${key}`);
        }
        values.set(key, value);
    }
    if (keys.size) throw new Error(`${locale}: missing values for ${Array.from(keys).join(", ")}`);
    return values;
}

// Resolve against a fresh tree. No source file is written, even on failure.
export async function resolveProfile(manifest: string, profile: Profile) {
    const { locale, values, bindings } = profile;
    const tree = await readObjectTree(manifest);
    const references = new Map<string, string>();
    const scripts = new Map<string, string>();
    const targets = new Set<string>();

    function get(key: string, current: unknown, target: string) {
        const value = values.get(key);
        const label = `${locale}: ${key} at ${target}`;
        if (value === undefined) throw new Error(label + ": missing value");
        if (typeof value !== typeof current) throw new Error(label + ": invalid type or field");
        if (
            typeof value === "string" &&
            /URL$/i.test(target) &&
            !/^https:\/\/[^/\s]+\/\S+$/i.test(value)
        ) {
            throw new Error(label + ": invalid URL");
        }
        return value;
    }

    for (const [key, guid, field, card] of bindings) {
        const target = guid + "." + field;
        if (targets.has(target))
            throw new Error(`${locale}: duplicate target ${target} for ${key}`);
        targets.add(target);
        let object: unknown = tree.global.save;
        if (guid !== "save") {
            const matches = tree.byGuid.get(guid) || [];
            if (matches.length !== 1 || matches[0].state !== undefined) {
                throw new Error(`${locale}: ${key} at ${target}: expected one primary object`);
            }
            const entry = matches[0];
            if (entry.object.CardID !== card)
                throw new Error(`${key}: CardID mismatch at ${target}`);
            if (field === "reference") {
                const ref = get(key, entry.reference, target);
                if (
                    typeof ref !== "string" ||
                    !/^\.\/Rulebooks\/[\w-]+\.[a-f0-9]{6}\.json$/.test(ref) ||
                    !ref.endsWith("." + guid + ".json") ||
                    entry.parent !== tree.global.path
                ) {
                    throw new Error(`${key}: invalid reference at ${target}`);
                }
                references.set(entry.path, ref);
                continue;
            }
            object = entry.object;
        }
        const parts = field.split(".");
        const leaf = parts.pop()!;
        let record = object as Record<string, unknown>;
        for (const part of parts) {
            if (
                !Object.prototype.hasOwnProperty.call(record, part) ||
                !record[part] ||
                typeof record[part] !== "object"
            ) {
                throw new Error(`${key}: missing field ${target}`);
            }
            record = record[part] as Record<string, unknown>;
        }
        record[leaf] = get(key, record[leaf], target);
    }

    for (const file of Object.keys(positions)) {
        const source = await fs.readFile(
            path.join(path.dirname(manifest), "includes", file),
            "utf8"
        );
        scripts.set(
            file,
            localizePositions(file, source, (key) => get(key, 0, file) as number)
        );
    }
    // The deck-order utility uses the same atlas as the Shadow strategy deck.
    const deckPattern = get("atlas.shadowStrategy", "", "deck_order_updater.py");
    return { tree, references, scripts, deckPattern };
}
