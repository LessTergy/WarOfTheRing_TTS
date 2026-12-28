import fs from "fs-extra";
import os from "os";
import path from "path";
import { compileSaveFile } from "./index";
import { Profile, readProfile, resolveProfile } from "./localization";
import { objectFolder } from "./objectTree";
import { localizePanel, rollXml } from "./panelText";
import { writeRoleIds } from "./roleIds";
import { localizeObjects } from "./cardText";

export const defaultManifest = "mod/src/WarOfTheRing.json";

export function editions(language?: string) {
    if (language === undefined) return ["en", "ru"];
    if (language !== "en" && language !== "ru") throw new Error("Unknown locale: " + language);
    return [language];
}

/** Keep the same temporary source layout for compilation, checks and analysis. */
export async function withLocalizedSource<T>(
    manifest: string,
    language: string,
    use: (file: string, profile: Profile) => Promise<T>
) {
    const source = path.dirname(path.resolve(manifest));
    const locales = path.join(source, "..", "locales");
    const profile = await readProfile(language, locales);
    const temporary = await fs.mkdtemp(path.join(os.tmpdir(), "wotr-locale-"));
    try {
        const root = path.join(temporary, "src");
        await fs.copy(source, root, { dereference: true });
        const objects = path.join(root, "WarOfTheRing");
        await localizePanel(path.join(objects, "Game_Panel.6158a0.lua"), locales, language, [
            "panel",
            "setup",
            "turn",
        ]);
        await localizePanel(path.join(objects, "Preferences_Panel.c35be9.lua"), locales, language, [
            "preferences",
        ]);
        const staged = path.join(root, path.basename(manifest));
        const { tree, references, scripts } = await resolveProfile(staged, profile);
        await writeRoleIds(root, tree.objects);
        const localized = new Set<string>();
        for (const group of ["events", "cards", "heroes", "huntObjects", "units", "mapObjects", "diceObjects", "extras", "objectHints"]) {
            const paths = await localizeObjects(tree.objects, locales, group, language);
            paths.forEach(file => localized.add(file));
        }
        const data = await fs.readJson(staged);
        data.Save = tree.global.save;
        const changed = new Set(profile.bindings.map(([, guid]) => guid));
        for (const entry of tree.objects) {
            if (!localized.has(entry.path) && (!entry.object.GUID || !changed.has(entry.object.GUID))) continue;
            const file = path.join(root, entry.path);
            const record = await fs.readJson(file);
            record.Object = entry.object;
            await fs.writeJson(file, record);
            const reference = references.get(entry.path);
            if (reference && reference !== entry.reference) {
                const index = data.ObjectPaths.indexOf(entry.reference);
                if (index < 0) throw new Error("Missing book reference: " + entry.path);
                await fs.move(file, path.join(objectFolder(staged), reference));
                data.ObjectPaths[index] = reference;
            }
        }
        await fs.writeJson(staged, data);
        for (const [file, text] of Array.from(scripts)) {
            await fs.writeFile(path.join(root, "includes", file), text);
        }
        const rollers = ["Combat_Roll_Panel.4b6f4c", "Combat_Hunt_Roll_Panel.92a611"];
        const panels = new Map<string, string>();
        for (const file of rollers) {
            panels.set(file.split(".")[1], await fs.readFile(path.join(objects, file + ".xml"), "utf8"));
        }
        const translated = rollXml(panels, await fs.readJson(path.join(locales, "rollXml/en.json")),
            await fs.readJson(path.join(locales, "rollXml/ru.json")), language);
        for (const file of rollers) {
            await fs.writeFile(path.join(objects, file + ".xml"), translated.get(file.split(".")[1])!);
        }
        const handScripts = [
            "Corruption_Marker.abe1b3.lua",
            ...(await fs.readdir(path.join(objects, "Reserves"))).filter(file => file.endsWith(".lua"))
                .map(file => path.join("Reserves", file)),
            ...rollers.map(file => file + ".lua"),
            "Free_Peoples_Used_Dice_Area.028249.lua",
            "Shadow_Used_Dice_Area.9a38bc.lua",
            "Fellowship_Progress_Counter.6b62ef.lua",
            "To_the_Hunt_Box.dcf102.lua",
            "Free_Peoples_Call_to_Battle_Cards_go_here.9fca62.lua",
            "Free_Peoples_Faction_Discards_go_here.2d4c4f.lua",
            "FreePeoples_Event_Discard.b18c8a.lua",
            "Shadow_Call_to_Battle_Cards_go_here.9e8059.lua",
            "Shadow_Event_Discards_go_here.61c02b.lua",
            "Shadow_Faction_Discards_go_here.bbab30.lua",
        ].map(file => path.join(objects, file));
        await localizePanel([
            path.join(root, "WarOfTheRing.lua"),
            path.join(root, "includes/DiceRole.ttslua"),
            path.join(root, "includes/KingsExpansionController.ttslua"),
            path.join(root, "includes/FateOfEreborExpansionController.ttslua"),
            path.join(root, "includes/BreakingOfTheFellowshipController.ttslua"),
            path.join(objects, "Ruler_Corruption_Board.3caf09.lua"),
            path.join(objects, "Hunt_Pool.002387.lua"),
            ...handScripts,
        ], locales, language, ["hand", "fellowship", "botf", "rulers", "hunt", "army", "regions", "map", "faces", "stats", "misc"]);
        return await use(staged, profile);
    } finally {
        await fs.remove(temporary).catch((error) => {
            console.warn(`Could not remove temporary directory "${temporary}".`, error);
        });
    }
}

export function compileLocalized(
    manifest: string,
    output: string,
    language: string,
    reload = false
) {
    return withLocalizedSource(manifest, language, (staged, profile) => {
        const target = path.join(path.dirname(output), profile.locale, path.basename(output));
        return compileSaveFile(staged, target, { reload });
    });
}
