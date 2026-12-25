import assert from "assert";
import { spawnSync } from "child_process";
import dns from "dns";
import { EventEmitter } from "events";
import fs from "fs-extra";
import https from "https";
import os from "os";
import path from "path";
import { PassThrough } from "stream";
import { URL } from "url";
import { Sample, sampleAsset } from "../src/assetHttp";
import { checkAssets } from "../src/checkAssets";

const { test, mock } = require("node:test");
const asset = (kind = "model", url = "https://assets.test/mesh") => ({ url, uses: [{ kind }] });
const obj = "# test model\nv 1 2 3\nv 0 0 1\nf 1 2 3";
const noWait = async () => {};
function reply(status = 200, body = "", headers: Sample["headers"] = {}): Sample {
    return { status, headers, body: Buffer.from(body, "latin1") };
}

test("assets: HEAD refusal, GET fallback and shared mesh/collider URL", async () => {
    const calls: string[] = [];
    const results = await checkAssets([asset(), asset("collider")], async (_, method) => {
        calls.push(method);
        return method === "HEAD"
            ? reply(405)
            : reply(206, obj, {
                  "content-range": "bytes 0-35/100",
                  "content-type": "application/octet-stream",
              });
    });
    assert.deepStrictEqual(calls, ["HEAD", "GET"]);
    assert.strictEqual(results.length, 1);
    assert.strictEqual(results[0].status, "ok");
    assert.strictEqual(results[0].httpStatus, 206);
});

test("assets: distinguish invalid bodies, missing files and incomplete checks", async () => {
    const cases: [Sample, string, string][] = [
        [reply(200, obj), "ok", "model prefix"],
        [
            reply(200, " <!DOCTYPE html><html>", { "content-type": "text/plain" }),
            "broken",
            "HTML instead of asset",
        ],
        [reply(200), "broken", "empty"],
        [reply(204), "broken", "empty"],
        [reply(404), "broken", "missing"],
        [reply(410), "broken", "missing"],
        [reply(401), "unverified", "access denied"],
        [reply(403), "unverified", "access denied"],
        [reply(429), "unverified", "rate limited"],
        [reply(503), "unverified", "server error"],
        [reply(200, "# long header"), "unverified", "unrecognized prefix"],
        [reply(200, "GIF89a"), "broken", "unexpected image"],
        [reply(206, obj, { "content-range": "bytes 33-68/100" }), "unverified", "unexpected range"],
    ];
    for (const [response, status, reason] of cases) {
        const [result] = await checkAssets([asset()], async () => response, noWait);
        assert.strictEqual(result.status, status);
        assert.strictEqual(result.reason, reason);
        assert.strictEqual(result.httpStatus, response.status);
    }
});

test("assets: recognize CDN prefixes without a specific MIME type", async () => {
    for (const [kind, data] of [
        ["atlas", "\x89PNG\r\n\x1a\n"],
        ["texture", "\xff\xd8\xff"],
        ["back", "GIF89a"],
        ["background", "RIFF\0\0\0\0WEBP"],
        ["pdf", "%PDF-1.6"],
        ["bundle", "UnityFS\0"],
    ]) {
        const [r] = await checkAssets([asset(kind)], async () =>
            reply(200, data, { "content-type": "application/octet-stream" })
        );
        assert.strictEqual(r.status, "ok", kind);
    }
});

test("assets: audio always uses metadata even with a rejected HEAD or a shared URL", async () => {
    for (const [code, type, status] of [
        [200, "audio/mpeg", "ok"],
        [200, "application/octet-stream", "unverified"],
        [405, "", "unverified"],
        [403, "", "unverified"],
        [404, "", "broken"],
    ] as const) {
        const calls: string[] = [];
        const [r] = await checkAssets([asset("other"), asset("audio")], async (_, method) => {
            calls.push(method);
            return reply(code, "", { "content-type": type });
        });
        assert.deepStrictEqual(calls, ["HEAD"]);
        assert.strictEqual(r.status, status);
    }
});

test("assets: one retry for temporary failures, respect Retry-After", async () => {
    for (const status of [429, 503]) {
        let requests = 0;
        const delays: number[] = [];
        const [r] = await checkAssets(
            [asset()],
            async () =>
                ++requests === 1 ? reply(status, "", { "retry-after": "1" }) : reply(200, obj),
            async (ms) => {
                delays.push(ms);
            }
        );
        assert.strictEqual(r.status, "ok");
        assert.deepStrictEqual(delays, [1000]);
    }
    let attempts = 0;
    const [busy] = await checkAssets([asset()], async () => {
        attempts++;
        return reply(429, "", { "retry-after": "60" });
    });
    assert.strictEqual(busy.status, "unverified");
    assert.strictEqual(attempts, 1);
    attempts = 0;
    const [failed] = await checkAssets(
        [asset()],
        async () => {
            attempts++;
            throw new Error("timeout");
        },
        noWait
    );
    assert.strictEqual(attempts, 2);
    assert.strictEqual(failed.reason, "timeout");
    assert.strictEqual(failed.status, "unverified");
});

test("assets: never request a body when HEAD identifies unexpected audio", async () => {
    const calls: string[] = [];
    const [result] = await checkAssets([asset("other")], async (_, method) => {
        calls.push(method);
        return reply(200, "", { "content-type": "audio/ogg" });
    });
    assert.deepStrictEqual(calls, ["HEAD"]);
    assert.strictEqual(result.status, "unverified");
});

test("assets: bounded workers preserve inventory order", async () => {
    let active = 0;
    let peak = 0;
    const items = Array.from({ length: 10 }, (_, i) => asset("model", "https://assets.test/" + i));
    const results = await checkAssets(items, async (url) => {
        peak = Math.max(peak, ++active);
        await new Promise((resolve) => setTimeout(resolve, url.endsWith("0") ? 10 : 1));
        active--;
        return reply(200, obj);
    });
    assert.strictEqual(peak, 4);
    assert.deepStrictEqual(
        results.map((r) => r.url),
        items.map((i) => i.url)
    );
});

// Use the production transport and fake only the Node client. No network sockets.
function fakeClient(send: (url: URL, options: any, response: PassThrough) => Sample | undefined) {
    const requests: EventEmitter[] = [];
    mock.method(https, "request", (url: URL, options: any, onResponse: Function) => {
        const req = Object.assign(new EventEmitter(), {
            destroy: mock.fn(),
            end() {
                const stream = new PassThrough();
                const sample = send(url, options, stream);
                if (!sample) return;
                onResponse(
                    Object.assign(stream, { statusCode: sample.status, headers: sample.headers })
                );
                stream.end(sample.body);
            },
        });
        requests.push(req);
        return req;
    });
    return requests;
}

test("transport: limit the body even without Range support, follow relative redirects", async () => {
    const ranges: string[] = [];
    try {
        fakeClient((url, options) => {
            ranges.push(options.headers.Range);
            return url.pathname === "/mesh"
                ? reply(302, "", { location: "./file" })
                : reply(200, "x".repeat(20000));
        });
        const data = await sampleAsset(asset().url, "GET");
        assert.strictEqual(data.body.length, 8192);
        assert.deepStrictEqual(ranges, ["bytes=0-8191", "bytes=0-8191"]);
    } finally {
        mock.restoreAll();
    }
});

test("transport: reject unsafe destinations, loops and excessive redirects", async () => {
    let location = "https://127.0.0.1/";
    try {
        const requests = fakeClient((url) =>
            reply(302, "", { location: location || url.pathname + "x" })
        );
        for (const url of [
            "file:///tmp/test",
            "https://localhost/",
            "https://[::1]/",
            "https://[::ffff:127.0.0.1]/",
            "https://169.254.169.254/",
            "https://user@assets.test/",
        ]) {
            await assert.rejects(sampleAsset(url, "HEAD"), /blocked/);
        }
        assert.strictEqual(requests.length, 0);
        await assert.rejects(sampleAsset(asset().url, "GET"), /blocked/);
        assert.strictEqual(requests.length, 1);
        location = "http://assets.test/test";
        await assert.rejects(sampleAsset(asset().url, "GET"), /insecure/);
        location = "#fragment";
        await assert.rejects(sampleAsset(asset().url, "GET"), /loop/);
        location = "";
        await assert.rejects(sampleAsset(asset().url, "GET"), /too many/);
        assert.strictEqual(requests.length, 7);
    } finally {
        mock.restoreAll();
    }
});

test("transport: DNS selection excludes internal addresses and timeout destroys request", async () => {
    try {
        let lookup: Function;
        let resolved = [{ address: "10.0.0.1", family: 4 }];
        mock.method(dns, "lookup", (_: string, options: any, done: Function) =>
            done(null, resolved)
        );
        const requests = fakeClient((_, options) => {
            lookup = options.lookup;
            return undefined;
        });
        await assert.rejects(sampleAsset(asset().url, "HEAD", 15), /timeout/);
        assert.strictEqual((requests[0] as any).destroy.mock.callCount(), 1);
        const resolve = () =>
            new Promise((ok, fail) =>
                lookup("assets.test", {}, (err: Error, address: string) =>
                    err ? fail(err) : ok(address)
                )
            );
        await assert.rejects(resolve(), /no public address/);
        resolved.push({ address: "8.8.8.8", family: 4 });
        assert.strictEqual(await resolve(), "8.8.8.8");
    } finally {
        mock.restoreAll();
    }
});

test("CLI: private URL is unverified without a request or writes", async () => {
    const dir = await fs.mkdtemp(path.join(os.tmpdir(), "wotr-assets-"));
    try {
        const manifest = path.join(dir, "Example.json");
        await fs.writeJson(manifest, { Save: { SkyURL: "http://127.0.0.1/sky" } });
        const result = spawnSync(
            process.execPath,
            [
                "-r",
                require.resolve("ts-node/register/transpile-only"),
                path.resolve("tool/validateAssets.ts"),
                manifest,
            ],
            {
                encoding: "utf8",
                cwd: dir,
                env: { ...process.env, TS_NODE_PROJECT: path.resolve("tsconfig.json") },
            }
        );
        assert.strictEqual(result.status, 2, result.stderr);
        assert.ok(result.stdout.includes("blocked target"));
        assert.ok(result.stdout.includes("Example.json Save.SkyURL"));
        assert.ok(result.stdout.includes("0 OK, 0 broken, 1 unverified"));
        assert.deepStrictEqual(await fs.readdir(dir), ["Example.json"]);
    } finally {
        await fs.remove(dir);
    }
});
