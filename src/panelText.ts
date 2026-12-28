import fs from "fs-extra";
import path from "path";

const parameters = new Map([
    ["numArmy", "AllyArmyCount"],
    ["unitOf", "mapCaption(UnitNation)"],
    ["destNation", "mapCaption(RegionNation)"],
    ["moving", "mapCaption(Params.Name)"],
    ["fromCell", "mapCaption(Params.FromLocation)"],
    ["toCell", "mapCaption(Params.ToLocation)"],
    ["namedUnit", "mapCaption(UnitName)"],
    ["sourceCell", "mapCaption(FromLocation)"],
    ["targetCell", "mapCaption(ToLocation)"],
    ["rollerSide", "mapCaption(SideName)"],
    ["rolledFace", "diceCaption(getObjectFromGUID(Dice.Action[Side].RolledTable[1]).getRotationValue())"],
    ["rolledQty", "#Dice.Action[Side].RolledTable"],
    ["seatName", "mapCaption(PlayerColor)"],
    ["seatId", "player_color"],
    ["oldScore", "previous"],
    ["newScore", "value"],
    ["trackScore", "tostring(FellowshipTrack)"],
    ["resultFace", "diceCaption(collisionObject.getRotationValue())"],
    ["dieName", "collisionObject.getName()"],
    ["site", "mapCaption(Region)"],
    ["owner", "mapCaption(Regions[Region].Control)"],
    ["people", "mapCaption(nation)"],
    ["oldLevel", "previous"],
    ["newLevel", "state.Level"],
    ["castle", "StrongholdObj.getName()"],
    ["origin", "OriginObject.getName()"],
    ["armyCount", "ArmyCount"],
    ["city", "SrcObj.getName()"],
    ["enemies", "#EnemyUnits"],
    ["side", "side"],
    ["primary", "mapCaption(info.max_loc_name)"],
    ["secondary", "mapCaption(info.min_loc_name)"],
    ["regular", "info.regulars"],
    ["elite", "info.elites"],
    ["leaders", "info.leaders"],
    ["total", "(info.regulars + info.elites)"],
    ["strength", "(info.regulars + info.elites + info.bonus_strength)"],
    ["bonus", "possible_bonus_strength"],
    ["leadership", "info.leadership"],
    ["characters", "info.characters"],
    ["nazgul", "info.nazgul"],
    ["armyPiece", "Params.ArmyObj.getName()"],
    ["quantity", "self.getQuantity()"],
    ["poolSize", "HuntPool.getQuantity()"],
    ["companion", "companionCaption"],
    ["heroCard", "CardObj.getName()"],
    ["chosenCard", "Obj.getName()"],
    ["hero", "CompanionObj.getName()"],
    ["size", "CompanionCount"],
    ["place", "mapCaption(SeparateRegion)"],
    ["highest", "HighestLevel"],
    ["piece", "Params.UnitObj.getName()"],
    ["mover", "mapCaption(Params.Color)"],
    ["before", "mapCaption(LastRegion)"],
    ["after", "mapCaption(Region)"],
    ["begin", "tostring(OldValue)"],
    ["finish", "tostring(OldValue + 1)"],
    ["blue", "Player.Blue.steam_name"],
    ["green", "Player.Green.steam_name"],
    ["yellow", "Player.Yellow.steam_name"],
    ["mode", "VersusMode"],
    ["shadowTokens", "SPTCount"],
    ["freeTokens", "FPTCount"],
    ["selection", "selectedButton.label"],
    ["guide", "companionCaption(CompanionNames[1])"],
    ["missing", "next(pending)"],
    ["turn", "Turn"],
    ["round", "Round"],
    ["distance", "FellowshipTrack"],
    ["corruption", "CorruptionTrack"],
    ["shadowPoints", "ShadowVP"],
    ["freePoints", "FreePeoplesVP"],
    ["leader", "name"],
    ["freeColor", "seatCaption(fp)"],
    ["shadowColor", "seatCaption(shadow)"],
    ["gimli", "gimliStart"],
    ["outside", "TokenCount"],
    ["minimum", "MinimumAllocation"],
    ["maximum", "MaximumAllocation"],
    ["recovered", "recoveredMovementDice"],
    ["movement", "movementDice"],
    ["companions", "FellowshipCount"],
    ["die", "Obj.hit_object.getName()"],
    ["index", "I"],
    ["player", "seatCaption(Params.player)"],
    ["count", "DrawCount"],
    ["cards", "cards"],
    ["extraEvents", "(EventCount - EventLimit)"],
    ["extraFactions", "(FactionCount - FactionLimit)"],
    ["eventCount", "EventCount"],
    ["eventLimit", "EventLimit"],
    ["factionCount", "FactionCount"],
    ["factionLimit", "FactionLimit"],
    ["model", "Template.getName()"],
    ["removed", 'table.concat(removed, "\\n")'],
]);

function dictionary(file: string, rows: unknown, keyPattern = /^[a-z]+\.[a-zA-Z][a-zA-Z0-9]*$/) {
    if (!Array.isArray(rows)) throw new Error(file + ": expected key/text pairs");
    const entries = new Map<string, string>();
    for (const row of rows) {
        const key = row?.[0];
        const error = file + ": " + key;
        if (
            !Array.isArray(row) ||
            row.length !== 2 ||
            typeof key !== "string" ||
            !keyPattern.test(key)
        )
            throw new Error(error + ": invalid entry");
        if (entries.has(key)) throw new Error(error + ": duplicate key");
        if (typeof row[1] !== "string" || !row[1].trim()) throw new Error(error + ": empty text");
        entries.set(key, row[1]);
    }
    return entries;
}

// Only known expressions may enter Lua. Player names are evaluated at menu creation.
function expression(value: string, context: string) {
    const names: string[] = [];
    const parts = value.split(/(\{[a-zA-Z]+\})/g).map((part, index) => {
        if (index % 2) {
            const name = part.slice(1, -1);
            const variable = parameters.get(name);
            if (!variable) throw new Error(context + ": unknown parameter " + name);
            names.push(name);
            return variable;
        }
        if (/[{}]/.test(part)) throw new Error(context + ": malformed parameter");
        // Lua 5.2 has no JSON \uXXXX escapes. Use fixed-width decimal escapes.
        return (
            part &&
            JSON.stringify(part).replace(
                /(\\\\)|\\u([0-9a-f]{4})/g,
                (match, escape, code) =>
                    escape || "\\" + String(parseInt(code, 16)).padStart(3, "0")
            )
        );
    });
    return { lua: parts.filter(Boolean).join(" .. "), names: names.sort().join(",") };
}

export async function localizePanel(
    files: string | string[],
    locales: string,
    language: string,
    groups: string[]
) {
    const dictionaries = new Map<string, Map<string, string>>();
    for (const group of groups) {
        for (const locale of ["en", "ru"]) {
            const name = path.join(locales, group, locale + ".json");
            dictionaries.set(name, dictionary(name, await fs.readJson(name)));
        }
    }
    const used = new Set<string>();
    for (const file of typeof files === "string" ? [files] : files) {
        const source = await fs.readFile(file, "utf8");
        // Keep English expressions executable without profiles. Bound complex expressions
        // explicitly so their surrounding Lua (including callback names) is never translated.
        const marker =
            /--\[\[ui:([\w.]+)\]\]("(?:\\.|[^"\\])*"(?: \.\.\s+(?:"(?:\\.|[^"\\])*"|[\w.]+))*)|--\[\[text:([\w.]+)\]\]([\s\S]*?)--\[\[\/text\]\]/g;
        const result = source
            .replace('--[[locale]]"en"', JSON.stringify(language))
            .replace(marker, (_, shortKey, literal, longKey, expressionText) => {
                const key: string = shortKey || longKey;
                const group = key.split(".")[0];
                const fallback: string = literal || expressionText;
                const read = (locale: string) => {
                    const name = path.join(locales, group, locale + ".json");
                    const value = dictionaries.get(name)?.get(key);
                    if (!value) throw new Error(name + ": missing " + key);
                    return expression(value, name + ": " + key);
                };
                const expected = read("en");
                const actual = read("ru");
                const normalized = fallback.replace(/" \.\.\s+"/g, "").replace(/ \.\.\s+/g, " .. ");
                if (expected.lua !== normalized)
                    throw new Error(
                        path.join(locales, group, "en.json") + ": " + key + ": differs from " + file
                    );
                if (actual.names !== expected.names)
                    throw new Error(
                        path.join(locales, group, "ru.json") + ": " + key + ": parameter mismatch"
                    );
                used.add(key);
                return language === "en" ? fallback : actual.lua;
            });
        await fs.writeFile(file, result);
    }
    for (const [name, entries] of Array.from(dictionaries)) {
        for (const key of Array.from(entries.keys())) {
            if (!used.has(key)) throw new Error(name + ": unused " + key);
        }
    }
}

// Only direct text nodes in the two roll panels are translatable.
export function rollXml(panels: Map<string, string>, english: unknown, russian: unknown, language: string) {
    const pattern = /^[a-f0-9]{6}\.\w+\.text$/;
    const en = dictionary("rollXml/en", english, pattern);
    const ru = dictionary("rollXml/ru", russian, pattern);
    const result = new Map<string, string>();
    const seen = new Set<string>();
    for (const [owner, xml] of Array.from(panels)) {
        const node = /<(Text|Button)\b([^<>]*)>([^<>]*)<\/\1>/g;
        result.set(owner, xml.replace(node, (original, tag, attributes, value) => {
            const id = attributes.match(/\bid="([^"]+)"/)?.[1];
            const key = owner + "." + id + ".text";
            if (!en.has(key) && !/[a-z]/i.test(value)) return original;
            if (!id || seen.has(key) || en.get(key) !== value || !ru.has(key))
                throw new Error("Missing, duplicate or mismatched XML target " + key);
            seen.add(key);
            if (language === "en") return original;
            const text = ru.get(key)!.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
            return "<" + tag + attributes + ">" + text + "</" + tag + ">";
        }));
    }
    if (seen.size !== en.size || seen.size !== ru.size) throw new Error("Unused XML target");
    return result;
}
