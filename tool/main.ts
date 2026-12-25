import minimist from "minimist";
import { exit } from "shelljs";
import { compileSaveFile, createSymlink } from "../src";
import { compileLocalized, editions } from "../src/compileLocalized";

// Changes the default behavior of unhandled promises.
require("make-promises-safe");

(async () => {
    const args = minimist(process.argv.slice(2), { alias: { r: "reload" } });
    const positional = args._;
    switch (positional[0]) {
        case "compile":
            const reload = !!args["reload"];
            if (args.lang !== undefined) {
                await compileLocalized(positional[1], positional[2], args.lang, reload);
                break;
            }
            await compileSaveFile(positional[1], positional[2], { reload });
            break;
        case "extract":
            throw new Error("Import into shared sources is disabled. Edit mod/src and mod/locales.");
        case "develop":
            const languages = editions(args.lang);
            for (const language of languages) {
                await compileLocalized(positional[1], positional[2], language);
            }
            const symLink = await createSymlink(args["tts-home"], languages);
            console.info(`TTS saves: ${symLink} (${languages.join(", ")})`);
            break;
        case "generate":
            //await generateFiles();
            break;
        default:
            console.error("Unknown command", args);
            exit(1);
    }
})();
