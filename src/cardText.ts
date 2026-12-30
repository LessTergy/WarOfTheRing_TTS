import fs from "fs-extra";
import path from "path";
import { SourceObject } from "./objectTree";

interface CatalogEvent {
    layout: string;
    ru: { title: string; combatTitle: string };
    fields: { field: string; text?: string; draft?: string; reviewedBy?: string }[];
}

export function eventSearchName(event: CatalogEvent, language: string, key: string, title: string) {
    if (event?.layout !== "event") throw new Error("Missing event in card catalog: " + key);
    const heading = (field: "title" | "combatTitle") => {
        if (language === "ru") return event.ru[field];
        const matches = event.fields.filter(item => item.field === field);
        if (matches.length !== 1) throw new Error("Expected one " + field + " for " + key);
        const item = matches[0];
        return item.text ?? (item.reviewedBy === "Codex" ? item.draft : undefined);
    };
    const combat = heading("combatTitle");
    if (heading("title") !== title || !combat?.trim())
        throw new Error("Mismatched or unreviewed event headings: " + key);
    return title === combat ? title : title + " / " + combat;
}

// The parent scopes reused GUIDs. A standalone card uses its own GUID as the parent.
export async function localizeObjects(
    objects: SourceObject[], locales: string, group: string, language: string,
    searchNames?: ReadonlyMap<string, string>
) {
    const read = async (locale: string) => {
        const file = path.join(locales, group, locale + ".json");
        const result = new Map<string, string>();
        for (const row of await fs.readJson(file)) {
            if (!Array.isArray(row) || row.length !== 2 || !/^[a-f0-9]{6}(\/[a-f0-9]{6}\/\d+|(?:\+[a-f0-9]{6})+)?$/.test(row[0]) ||
                result.has(row[0]) || typeof row[1] !== "string" || !row[1].trim())
                throw new Error(file + ": invalid or duplicate card " + row[0]);
            result.set(row[0], row[1]);
        }
        return result;
    };
    const en = await read("en");
    const ru = await read("ru");
    if (en.size !== ru.size) throw new Error(group + ": different dictionary sizes");
    if (group === "events" && !searchNames) {
        const { cards } = await fs.readJson(path.join(locales, "cards/catalog.json"));
        const titles = language === "ru" ? ru : en;
        const names = new Map<string, string>();
        titles.forEach((title, key) => {
            if (key.includes("/")) names.set(key, eventSearchName(cards[key], language, key, title));
        });
        searchNames = names;
    }
    const field = group === "objectHints" ? "Description" : "Nickname";
    const changed = new Set<string>();
    for (const [key, name] of Array.from(en)) {
        if (group !== "cards" && group !== "events") {
            for (const id of key.split("+")) {
                const matches = objects.filter(o => o.object.GUID === id);
                const entry = matches[0];
                if (!ru.has(key) || matches.length !== 1 || changed.has(entry.path) || entry.object[field] !== name)
                    throw new Error(group + ": missing or mismatched model " + id);
                if (language === "ru") entry.object[field] = ru.get(key)!;
                changed.add(entry.path);
            }
            continue;
        }
        const [deck, guid, card] = key.split("/");
        const parents = objects.filter(o => o.object.GUID === deck && !o.state &&
            (deck === guid ? o.object.Name === "Card" : o.object.Name.startsWith("Deck") || (!guid && o.object.Name === "Custom_Token")));
        const targets = guid && deck !== guid
            ? objects.filter(o => o.parent === parents[0]?.path && o.object.GUID === guid)
            : parents;
        const target = targets[0]?.object;
        if (!ru.has(key) || parents.length !== 1 || targets.length !== 1 || target.Nickname !== name ||
            (guid && (target.Name !== "Card" || target.CardID !== Number(card))))
            throw new Error(group + ": missing or mismatched card " + key + " " + name);
        // Validate the source English name above, before applying a localized search name.
        const title = language === "ru" ? ru.get(key)! : name;
        target.Nickname = guid ? searchNames?.get(key) ?? title : title;
        changed.add(targets[0].path);
    }
    for (const entry of objects) {
        if (changed.has(entry.parent) && entry.object.Name === "Card" && !changed.has(entry.path))
            throw new Error(group + ": unlisted card " + entry.path);
    }
    return changed;
}
