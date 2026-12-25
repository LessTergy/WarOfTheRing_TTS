import fs from "fs-extra";
import path from "path";
import { sampleAsset } from "../src/assetHttp";
import { assetReport, reportJson } from "../src/assetReport";
import { checkAssets } from "../src/checkAssets";
import { inspectSource, sourcesFor } from "./validate";

function inputs(args: string[]): {revision: string; manifest: string; language?: string}[] {
    if (args[0] !== "--report") return sourcesFor(args).map(source => ({ ...source, revision: "" }));
    const jobs = [];
    for (let i = 0; i < args.length; i += 3) {
        const [flag, revision, manifest] = args.slice(i, i + 3);
        if (flag !== "--report" || !manifest || !/^[0-9a-f]{7,40}$/i.test(revision))
            throw new Error("Expected [manifest] or --report <commit> <manifest> per source tree");
        jobs.push({ revision, manifest });
    }
    return jobs;
}

async function run() {
    const args = process.argv.slice(2);
    const proxyDns = args.includes("--proxy-dns");
    const jobs = inputs(args.filter((arg) => arg !== "--proxy-dns"));
    const editions = await Promise.all(
        jobs.map(async ({ revision, manifest, language }) => {
            const { assets: inventory } = await inspectSource(manifest, language);
            return { revision, inventory, language };
        })
    );
    const assets = editions.flatMap((e) => e.inventory.assets);
    const count = new Set(assets.map((a) => a.url)).size;
    console.info(
        "Checking " + count + " URLs (" + editions.map((e) => e.inventory.version).join(", ") + ")"
    );
    let completed = 0;
    const results = await checkAssets(
        assets,
        (url, method) => sampleAsset(url, method, 10000, proxyDns),
        undefined,
        () => {
            if (++completed % 50 === 0) console.info(completed + "/" + count);
        }
    );

    const checkedAt = new Date().toISOString();
    let code = 0;
    for (const { revision, inventory, language } of editions) {
        const report = assetReport(inventory, revision, results, checkedAt);
        if (revision || language) {
            const file = path.join(
                "docs",
                "generated",
                "asset-checks",
                language || "",
                [checkedAt.replace(/:/g, "-"), report.version, revision].filter(Boolean).join("-") + ".json"
            );
            await fs.outputFile(file, reportJson(report), { flag: "wx" });
            console.info(file);
        }
        for (const entry of report.review)
            console.info("unverified", entry.reason, entry.file, entry.field, entry.line || "");
        for (const result of report.assets) {
            if (result.status === "ok") continue;
            console.info(result.status, result.httpStatus || "-", result.reason, result.url);
            const { uses } = result;
            const first = uses[0];
            console.info(
                "  " + (first.profileKey ? `mod/locales/${language}.json ${first.profileKey}` : first.file),
                first.field,
                first.guid ? first.guid + " " + first.name : first.name,
                "(" + uses.length + (uses.length === 1 ? " use)" : " uses)")
            );
        }
        const { ok, broken, unverified, review } = report.summary;
        console.info(
            report.version +
                " assets: " +
                ok +
                " OK, " +
                broken +
                " broken, " +
                unverified +
                " unverified"
        );
        if (review) console.info("Additional references for review:", review);
        if (code !== 1) code = report.exitCode || code;
    }
    process.exitCode = code;
}

run().catch((error) => {
    console.error(error.message);
    process.exitCode = 2;
});
