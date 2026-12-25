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
import { assetReport, reportJson } from "../src/assetReport";
import { inspectMod } from "../tool/validate";

const { test, mock } = require("node:test");
const asset = (kind = "model", url = "https://assets.test/mesh") => ({ url, uses: [{ kind }] });
const obj = "# test model\nv 1 2 3\nv 0 0 1\nf 1 2 3";
const noWait = async () => {};
function reply(status = 200, body = "", headers: Sample["headers"] = {}): Sample {
    return { status, headers, body: Buffer.from(body, "latin1") };
}

test("reports: the two historical 404s affect Gimli and four panels in c8a4924", async () => {
    const root = await fs.mkdtemp(path.join(os.tmpdir(), "wotr-missing-"));
    try {
        const manifest = path.join(root, "Example.json");
        const base = "https://steamusercontent-a.akamaihd.net/ugc/";
        const gimli = base + "1593666374176375017/A1A8A4515C0ED81564921BD007D81D62686F8B9A/";
        const panel = base + "777364374937637307/90282A489F876A964E7E718BC3D7F8E7BBECD54A/";
        const ids = ["eefb8f", "637507", "f50dab", "63319b", "9847f7"];
        await fs.writeJson(manifest, {
            Save: { SaveName: "WarOfTheRing" },
            ObjectPaths: ids.map((id) => "./" + id + ".json"),
        });
        for (const id of ids) {
            await fs.outputJson(path.join(root, "Example", id + ".json"), {
                Object: { GUID: id, CustomMesh: { MeshURL: id === ids[0] ? gimli : panel } },
            });
        }
        const { assets } = await inspectMod(manifest);
        const results = await checkAssets(assets.assets, async () => reply(404));
        const report = assetReport(assets, "c8a4924", results.reverse());
        assert.strictEqual(report.exitCode, 1);
        assert.deepStrictEqual(report.summary, {
            urls: 2,
            uses: 5,
            ok: 0,
            broken: 2,
            unverified: 0,
            review: 0,
        });
        const saved = JSON.parse(reportJson(report));
        assert.strictEqual(saved.revision, "c8a4924");
        assert.ok(Number.isFinite(Date.parse(saved.checkedAt)));
        assert.ok(report.assets.every((a) => a.httpStatus === 404 && a.reason === "missing"));
        assert.deepStrictEqual(
            report.assets.find((a) => a.url === panel)!.uses.map((u) => u.guid),
            ids.slice(1)
        );
        assert.strictEqual(report.assets.find((a) => a.url === gimli)!.uses[0].guid, "eefb8f");
        assert.deepStrictEqual(saved, JSON.parse(JSON.stringify(report)));
        assert.throws(() => assetReport(assets, "c8a4924", results.slice(1)), /Missing/);
        assert.throws(() => assetReport(assets, "c8a4924", results.concat(results)), /Duplicate/);
    } finally {
        await fs.remove(root);
    }
});

test("reports: shared URLs checked once, status, counts and locations split by edition", async () => {
    const root = await fs.mkdtemp(path.join(os.tmpdir(), "wotr-editions-"));
    try {
        const editions = [];
        for (const SaveName of ["WarOfTheRing", "Война Кольца RUS + All DLC"]) {
            const manifest = path.join(root, SaveName + ".json");
            const SkyURL = "https://assets.test/sky";
            await fs.writeJson(manifest, {
                Save: {
                    SaveName,
                    SkyURL,
                    ImageURL: editions.length ? "https://assets.test/ru" : "https://assets.test/en",
                },
            });
            editions.push((await inspectMod(manifest)).assets);
        }
        const calls: string[] = [];
        const results = await checkAssets(
            editions.flatMap((e) => e.assets),
            async (url, method) => {
                if (method === "GET") calls.push(url);
                return url.endsWith("/ru") ? reply(403) : reply(200, "GIF89a");
            }
        );
        assert.strictEqual(calls.length, 3);
        const reports = editions.map((e) => assetReport(e, "1234567", results));
        assert.deepStrictEqual(
            reports.map((r) => r.exitCode),
            [0, 2]
        );
        for (const report of reports) {
            assert.strictEqual(report.summary.urls, 2);
            assert.strictEqual(report.summary.uses, 2);
            assert.ok(
                report.assets.every((a) => a.uses.every((u) => u.version === report.version))
            );
        }
        assert.strictEqual(reports[1].summary.unverified, 1);
    } finally {
        await fs.remove(root);
    }
});

test("assets: HEAD 404 alone cannot establish that the map is missing", async () => {
    const [result] = await checkAssets([asset("image")], async (_, method) =>
        method === "HEAD"
            ? reply(404, "", { "content-type": "text/html" })
            : reply(206, "\xff\xd8\xff", {
                  "content-type": "image/jpeg",
                  "content-range": "bytes 0-2/8059778",
              })
    );
    assert.strictEqual(result.status, "ok");
    assert.strictEqual(result.httpStatus, 206);
});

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
        ["bundle", "UnityFS\0"],
    ]) {
        const [r] = await checkAssets([asset(kind)], async () =>
            reply(200, data, { "content-type": "application/octet-stream" })
        );
        assert.strictEqual(r.status, "ok", kind);
    }
});

test("assets: PDFUrl distinguishes HTML and a truncated file from a partial PDF sample", async () => {
    const root = await fs.mkdtemp(path.join(os.tmpdir(), "wotr-pdf-"));
    try {
        const manifest = path.join(root, "Example.json");
        await fs.writeJson(manifest, {
            Save: { SaveName: "WarOfTheRing" },
            ObjectPaths: ["./rules.json"],
        });
        await fs.outputJson(path.join(root, "Example", "rules.json"), {
            Object: { GUID: "f7aed2", CustomPDF: { PDFUrl: "https://assets.test/rules" } },
        });
        const { assets } = await inspectMod(manifest);
        const binary = { "content-type": "application/octet-stream" };
        const prefix = "%PDF-1.6";
        const cases: [Sample, string, string][] = [
            [reply(200, prefix + "\n%%EOF\n", binary), "ok", "pdf prefix"],
            [reply(200, "<html>error</html>", binary), "broken", "HTML instead of asset"],
            [reply(200, prefix, binary), "broken", "missing PDF end marker"],
            [reply(200, prefix, { ...binary, "content-length": "8" }), "broken", "missing PDF end marker"],
            [reply(200, prefix.padEnd(8192), binary), "ok", "pdf prefix"],
            [reply(206, prefix, { ...binary, "content-range": "bytes 0-7/8" }),
                "broken", "missing PDF end marker"],
            [reply(206, prefix, { ...binary, "content-range": "bytes 0-7/999", "content-length": "8" }),
                "ok", "pdf prefix"],
        ];
        for (const [response, status, reason] of cases) {
            const [result] = await checkAssets(assets.assets, async () => response);
            assert.strictEqual(result.status, status);
            assert.strictEqual(result.reason, reason);
        }
        assert.strictEqual(assets.assets[0].uses[0].field, "Object.CustomPDF.PDFUrl");
    } finally {
        await fs.remove(root);
    }
});

test("assets: audio always uses metadata even with a rejected HEAD or a shared URL", async () => {
    for (const [code, type, status] of [
        [200, "audio/mpeg", "ok"],
        [200, "application/octet-stream", "unverified"],
        [405, "", "unverified"],
        [403, "", "unverified"],
        [404, "", "unverified"],
        [410, "", "unverified"],
        [204, "", "unverified"],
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

test("transport: proxy DNS is opt-in and limited to known hosts on standard ports", async () => {
    try {
        let address = "198.19.1.2";
        mock.method(dns, "lookup", (_: string, options: any, done: Function) =>
            done(null, [{ address, family: 4 }])
        );
        let resolve: Function;
        const requests = fakeClient((url, options) => {
            resolve = () =>
                new Promise((ok, fail) =>
                    options.lookup(url.hostname, {}, (err: Error, ip: string) =>
                        err ? fail(err) : ok(ip)
                    )
                );
            return reply();
        });
        const check = async (host: string, enabled: boolean) => {
            await sampleAsset("https://" + host + "/", "HEAD", 1000, enabled);
            return resolve();
        };
        await assert.rejects(check("i.imgur.com", false), /no public address/);
        await assert.rejects(check("i.imgur.com:8080", true), /no public address/);
        await assert.rejects(check("assets.test", true), /no public address/);
        assert.strictEqual(await check("steamusercontent-a.akamaihd.net", true), address);
        assert.strictEqual(await check("i.imgur.com", true), address);
        address = "10.0.0.1";
        await assert.rejects(check("i.imgur.com", true), /no public address/);
        await assert.rejects(check("198.19.1.2", true), /blocked/);
        assert.strictEqual(requests.length, 6);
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
        const run = spawnSync(
            process.execPath,
            [
                "-r",
                require.resolve("ts-node/register/transpile-only"),
                path.resolve("tool/validateAssets.ts"),
                "--report",
                "1234567",
                manifest,
            ],
            {
                encoding: "utf8",
                cwd: dir,
                env: { ...process.env, TS_NODE_PROJECT: path.resolve("tsconfig.json") },
            }
        );
        assert.strictEqual(run.status, 2, run.stderr);
        const folder = path.join(dir, "docs/generated/asset-checks");
        const files = await fs.readdir(folder);
        assert.strictEqual(files.length, 1);
        const saved = await fs.readJson(path.join(folder, files[0]));
        assert.strictEqual(saved.summary.unverified, 1);
        assert.strictEqual(saved.revision, "1234567");
        assert.strictEqual(saved.assets[0].uses[0].field, "Save.SkyURL");
    } finally {
        await fs.remove(dir);
    }
});
