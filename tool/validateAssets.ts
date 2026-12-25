import { checkAssets } from "../src/checkAssets";
import { inspectMod } from "./validate";

async function run() {
    const { assets: inventory } = await inspectMod(process.argv[2] || "mod/src/WarOfTheRing.json");
    console.info("Checking " + inventory.assets.length + " URLs (" + inventory.version + ")");
    const results = await checkAssets(inventory.assets);
    let broken = 0;
    let unverified = 0;
    const sources = new Map(inventory.assets.map((a) => [a.url, a.uses] as const));
    for (const entry of inventory.review)
        console.info("unverified", entry.reason, entry.file, entry.field, entry.line || "");
    for (const result of results) {
        if (result.status === "ok") continue;
        if (result.status === "broken") broken++;
        else unverified++;
        console.info(result.status, result.httpStatus || "-", result.reason, result.url);
        const uses = sources.get(result.url)!;
        const first = uses[0];
        console.info(
            "  " + first.file,
            first.field,
            first.guid ? first.guid + " " + first.name : first.name,
            "(" + uses.length + (uses.length === 1 ? " use)" : " uses)")
        );
    }
    const ok = results.filter((r) => r.status === "ok").length;
    console.info("Assets: " + ok + " OK, " + broken + " broken, " + unverified + " unverified");
    if (inventory.review.length)
        console.info("Additional references for review:", inventory.review.length);
    if (broken || unverified || inventory.review.length) process.exitCode = broken ? 1 : 2;
}

run().catch((error) => {
    console.error(error.message);
    process.exitCode = 2;
});
