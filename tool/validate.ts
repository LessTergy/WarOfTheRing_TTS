import fs from "fs-extra";
import path from "path";
import { collectAssets } from "../src/assets";
import { scriptSources } from "../src/scriptSources";
import { linkHandlers } from "../src/handlerGraph";
import { readScriptGraph } from "../src/scriptGraph";

export async function inspectMod(manifest: string) {
    const scripts = await readScriptGraph(manifest);
    const { tree, links, files } = scripts;
    const sources = scriptSources(scripts);
    const { definitions, handlers } = linkHandlers(scripts, sources);
    const objects = tree.objects.map(({ object, ...entry }) => {
        const { GUID, Name, Nickname, CardID } = object;
        return { ...entry, GUID, Name, Nickname, CardID };
    });
    const repeatedGuids = Array.from(tree.byGuid)
        .filter(([, entries]) => entries.length > 1)
        .map(([guid, entries]) => ({ guid, paths: entries.map((entry) => entry.path) }));
    return {
        objects: { global: tree.global.path, objects, repeatedGuids },
        dependencies: { files: Array.from(files.keys()), links },
        handlers: { definitions, handlers },
        assets: collectAssets(scripts, sources),
    };
}

export async function runCheck(writeReports: boolean) {
    try {
        const reports = await inspectMod(process.argv[2] || "mod/src/WarOfTheRing.json");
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
                const file = path.join("docs", "generated", name + ".json");
                await fs.outputFile(file, JSON.stringify(data, null, 2) + "\n");
                console.info(file);
            }
        }
    } catch (error) {
        console.error(error.message);
        process.exitCode = 1;
    }
}

if (require.main === module) runCheck(false);
