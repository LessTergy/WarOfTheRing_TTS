import fs from "fs-extra";
import path from "path";
import { collectAssets } from "../src/assets";
import { scriptSources } from "../src/scriptSources";
import { linkHandlers } from "../src/handlerGraph";
import { readScriptGraph } from "../src/scriptGraph";
import { defaultManifest, editions, withLocalizedSource } from "../src/compileLocalized";
import { Profile } from "../src/localization";

export async function inspectMod(manifest: string, profile?: Profile) {
    const scripts = await readScriptGraph(manifest);
    const { tree, links, files } = scripts;
    const sources = scriptSources(scripts);
    const { definitions, handlers } = linkHandlers(scripts, sources);
    const version = profile?.locale.toUpperCase();
    const keys = new Map(
        profile?.bindings.map(([key, guid, field]) => [guid + ".Object." + field, key])
    );
    const assets = collectAssets(scripts, sources, version);
    for (const asset of assets.assets) {
        for (const use of asset.uses) {
            const key = keys.get(use.guid + "." + use.field);
            if (key) use.profileKey = key;
        }
    }
    const objects = tree.objects.map(({ object, ...entry }) => {
        const { GUID, Name, Nickname, CardID } = object;
        const profileKey = keys.get(GUID + ".Object.reference");
        return { ...entry, GUID, Name, Nickname, CardID, profileKey };
    });
    const repeatedGuids = Array.from(tree.byGuid)
        .filter(([, entries]) => entries.length > 1)
        .map(([guid, entries]) => ({ guid, paths: entries.map((entry) => entry.path) }));
    return {
        objects: { version, global: tree.global.path, objects, repeatedGuids },
        dependencies: { version, files: Array.from(files.keys()), links },
        handlers: { version, definitions, handlers },
        assets,
    };
}

export function sourcesFor(args: string[]): { manifest: string; language?: string }[] {
    if (args.length === 1 && !args[0].startsWith("-")) return [{ manifest: args[0] }];
    if (args.length && (args.length !== 2 || args[0] !== "--lang")) {
        throw new Error("Expected [manifest] or --lang en|ru");
    }
    return editions(args[1]).map((language) => ({ manifest: defaultManifest, language }));
}

export async function inspectSource(manifest: string, language?: string) {
    return language ? withLocalizedSource(manifest, language, inspectMod) : inspectMod(manifest);
}

export async function runCheck(writeReports: boolean) {
    try {
        for (const { manifest, language } of sourcesFor(process.argv.slice(2))) {
            if (language) console.info(language.toUpperCase());
            const reports = await inspectSource(manifest, language);
            const { objects, repeatedGuids } = reports.objects;
            const { files, links } = reports.dependencies;
            const { handlers } = reports.handlers;
            const errors = handlers.filter((h) => h.status === "error");
            const review = handlers.filter((h) => h.status === "review").length;
            console.info(`Objects: ${objects.length}, repeated GUIDs: ${repeatedGuids.length}`);
            console.info(`Dependencies: ${links.length} links to ${files.length} files`);
            const linked = handlers.length - review - errors.length;
            const count = errors.length === 1 ? "1 error" : `${errors.length} errors`;
            console.info(`Handlers: ${linked} linked, ${review} for review, ${count}`);
            const inventory = reports.assets;
            const uses = inventory.assets.reduce((total, item) => total + item.uses.length, 0);
            console.info(
                `Assets (${inventory.version}): ${inventory.assets.length} URLs, ${uses} uses, ` +
                    `${inventory.review.length} for review`
            );
            for (const { file, line, owner, kind, name, target } of errors) {
                console.error(
                    `${file}:${line} (${owner}) ${kind}: missing handler "${name}" in ${target}`
                );
            }
            if (errors.length) process.exitCode = 1;

            if (writeReports) {
                for (const [name, data] of Object.entries(reports)) {
                    const file = path.join("docs", "generated", language || "", name + ".json");
                    await fs.outputFile(file, JSON.stringify(data, null, 2) + "\n");
                    console.info(file);
                }
            }
        }
    } catch (error) {
        console.error(error.message);
        process.exitCode = 1;
    }
}

if (require.main === module) runCheck(false);
