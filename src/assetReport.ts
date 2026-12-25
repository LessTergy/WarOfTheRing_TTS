import { collectAssets } from "./assets";
import { AssetResult } from "./checkAssets";

type Inventory = ReturnType<typeof collectAssets>;

/** Split a combined run by exact URL, retaining the edition's own source locations. */
export function assetReport(
    inventory: Inventory,
    revision: string,
    results: AssetResult[],
    checkedAt = new Date().toISOString()
) {
    const byUrl = new Map(results.map((result) => [result.url, result] as const));
    if (byUrl.size !== results.length) throw new Error("Duplicate URL in check results");
    const { version, saveName, review } = inventory;
    const summary = {
        urls: inventory.assets.length,
        uses: 0,
        ok: 0,
        broken: 0,
        unverified: 0,
        review: review.length,
    };
    const assets = inventory.assets.map(({ url, uses }) => {
        const result = byUrl.get(url);
        if (!result) throw new Error("Missing check result for " + url);
        summary[result.status]++;
        summary.uses += uses.length;
        return { ...result, uses };
    });
    const exitCode = summary.broken ? 1 : summary.unverified || summary.review ? 2 : 0;
    return { checkedAt, revision, version, saveName, summary, exitCode, review, assets };
}

// Keep the full set of references searchable without expanding each property to a line.
export function reportJson(report: ReturnType<typeof assetReport>) {
    const { assets, ...header } = report;
    const lines = assets.map(
        ({ uses, ...result }) =>
            "    " +
            JSON.stringify(result).slice(0, -1) +
            ',"uses":[\n' +
            uses.map((use) => "      " + JSON.stringify(use)).join(",\n") +
            "\n    ]}"
    );
    return (
        JSON.stringify(header, null, 2).slice(0, -2) +
        ',\n  "assets": [\n' +
        lines.join(",\n") +
        "\n  ]\n}\n"
    );
}
