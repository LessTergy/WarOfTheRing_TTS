import { defaultManifest } from "../src/compileLocalized";
import { readProfile, resolveProfile } from "../src/localization";

// The Python updater must edit shared object paths even when filtering by the RU atlas.
async function main() {
    const profile = await readProfile(process.argv[2]);
    const { tree, deckPattern } = await resolveProfile(defaultManifest, profile);
    const files = tree.objects
        .filter(({ object }) =>
            Object.values(object.CustomDeck || {}).some((deck) => deck.FaceURL === deckPattern)
        )
        .map((entry) => entry.path);
    if (!files.length) throw new Error("No matching cards for atlas.shadowStrategy");
    console.log(JSON.stringify({ url: deckPattern, files }));
}

main().catch((error) => {
    console.error(error.message);
    process.exitCode = 1;
});
