import { Sample, sampleAsset, sampleLimit, UnsafeTarget } from "./assetHttp";

interface Asset {
    url: string;
    uses: { kind: string }[];
}

interface Verdict {
    status: "ok" | "broken" | "unverified";
    reason: string;
    httpStatus?: number;
    contentType?: string;
}

export type AssetResult = Verdict & { url: string };

function coversWholeFile({ status, headers, body }: Sample) {
    // Content-Length on a 206 describes the range, not the document.
    if (status === 206) {
        const range = headers["content-range"]?.toLowerCase();
        return range === `bytes 0-${body.length - 1}/${body.length}`;
    }
    const length = headers["content-length"];
    return length === undefined ? body.length < sampleLimit : Number(length) === body.length;
}

function inspect(response: Sample, kinds: Set<string>, audio: boolean): Verdict {
    const { status, body, headers } = response;
    const type = (headers["content-type"] || "").split(";")[0].trim().toLowerCase();
    const result = (verdict: Verdict["status"], reason: string): Verdict => ({
        status: verdict,
        reason,
        httpStatus: status,
        contentType: type,
    });
    // Steam CDN can return HEAD 404 for a resource that GET serves normally.
    // Audio is metadata-only, so we cannot confirm a missing file there.
    if (audio && (status === 404 || status === 410 || status === 204))
        return result("unverified", "inconclusive audio HEAD");
    if (status === 404 || status === 410) return result("broken", "missing");
    if (status === 401 || status === 403) return result("unverified", "access denied");
    if (status === 408) return result("unverified", "timeout");
    if (status === 429) return result("unverified", "rate limited");
    if (status >= 500) return result("unverified", "server error");
    if (status === 204 || (status === 416 && headers["content-range"] === "bytes */0"))
        return result("broken", "empty");
    if (status !== 200 && status !== 206) return result("unverified", "unexpected HTTP status");
    if (audio) {
        if (headers["content-length"] === "0") return result("unverified", "zero audio length");
        return type.startsWith("audio/") || type === "application/ogg"
            ? result("ok", "audio metadata only")
            : result("unverified", "inconclusive audio metadata");
    }
    if (type.startsWith("audio/")) return result("unverified", "unexpected audio response");
    if (headers["content-encoding"] && headers["content-encoding"] !== "identity")
        return result("unverified", "encoded response");
    if (status === 206 && !/^bytes 0-/i.test(headers["content-range"] || ""))
        return result("unverified", "unexpected range");
    if (!body.length) return result("broken", "empty");
    const text = body.toString("utf8").trimStart();
    if (/^(?:<!doctype\s+html|<html\b|<head\b|<body\b)/i.test(text))
        return result("broken", "HTML instead of asset");
    if (type === "text/html" || type === "application/xhtml+xml")
        return result("unverified", "HTML content type");

    // A generic octet-stream is common on the CDN. Check the prefix itself.
    const prefix = body.toString("latin1", 0, 16);
    const signatures = {
        model: /^\s*(?:v|vt|vn|f)\s+[-+.\d]/m.test(text),
        // eslint-disable-next-line no-control-regex -- The PNG signature contains byte 0x1a.
        image: /^(?:\x89PNG\r\n\x1a\n|\xff\xd8\xff|GIF8[79]a|RIFF[\s\S]{4}WEBP|BM|DDS )/.test(
            prefix
        ),
        pdf: prefix.startsWith("%PDF-"),
        bundle: /^Unity(?:FS|Raw|Web|Archive)/.test(prefix),
    };
    const expected = new Set<string>();
    kinds.forEach((kind) => {
        if (["texture", "image", "atlas", "back", "background"].includes(kind))
            expected.add("image");
        else if (kind === "collider") expected.add("model");
        else expected.add(kind);
    });
    if (expected.size !== 1 || expected.has("other"))
        return result("unverified", "ambiguous asset type");
    const actual = Object.keys(signatures).find(
        (key) => signatures[key as keyof typeof signatures]
    );
    if (!actual) return result("unverified", "unrecognized prefix");
    if (!expected.has(actual)) return result("broken", "unexpected " + actual);
    if (actual === "pdf" && coversWholeFile(response) && !body.includes("%%EOF"))
        return result("broken", "missing PDF end marker");
    return result("ok", actual + " prefix");
}

function retryDelay(value?: string) {
    if (!value) return 500;
    const ms = /^\d+$/.test(value) ? Number(value) * 1000 : Date.parse(value) - Date.now();
    return Number.isNaN(ms) ? 500 : Math.max(500, ms);
}

const wait = (ms: number) => new Promise<void>((resolve) => setTimeout(resolve, ms));

async function check(
    asset: Asset,
    sample: typeof sampleAsset,
    pause: typeof wait
): Promise<Verdict> {
    const kinds = new Set(asset.uses.map((use) => use.kind));
    const audio = kinds.has("audio");
    for (let attempt = 0; ; attempt++) {
        try {
            let response = await sample(asset.url, "HEAD");
            const code = response.status;
            // Some hosts reject HEAD. Confirm with a small GET, unless rate limited or down.
            const audioHeader = /^audio\//i.test(response.headers["content-type"] || "");
            if (
                !audio &&
                !audioHeader &&
                code !== 429 &&
                code !== 408 &&
                (code < 500 || code === 501)
            )
                response = await sample(asset.url, "GET");
            const status = response.status;
            if (!attempt && (status === 408 || status === 429 || status >= 500)) {
                const ms = retryDelay(response.headers["retry-after"]);
                if (ms <= 2000) {
                    await pause(ms);
                    continue;
                }
            }
            return inspect(response, kinds, audio);
        } catch (error) {
            if (error instanceof UnsafeTarget || error.code === "ERR_INVALID_URL")
                return { status: "unverified", reason: error.message };
            const reason = error.code || error.message;
            if (attempt || !["timeout", "ETIMEDOUT", "ECONNRESET", "EAI_AGAIN"].includes(reason))
                return { status: "unverified", reason };
            await pause(500);
        }
    }
}

/** One check per URL, stable inventory order regardless of completion order. */
export async function checkAssets(
    assets: Asset[],
    sample = sampleAsset,
    pause = wait,
    onResult?: (result: AssetResult) => void
) {
    const unique = new Map<string, Asset>();
    for (const { url, uses } of assets) {
        const existing = unique.get(url);
        if (existing) existing.uses.push(...uses);
        else unique.set(url, { url, uses: uses.slice() });
    }
    const queue = Array.from(unique.values());
    const results: AssetResult[] = [];
    let cursor = 0;
    async function worker() {
        while (cursor < queue.length) {
            const index = cursor++;
            const asset = queue[index];
            results[index] = { url: asset.url, ...(await check(asset, sample, pause)) };
            if (onResult) onResult(results[index]);
        }
    }
    await Promise.all(Array.from({ length: Math.min(4, queue.length) }, worker));
    return results;
}
