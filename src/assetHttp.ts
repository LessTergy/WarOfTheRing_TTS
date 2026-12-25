import dns from "dns";
import http from "http";
import https from "https";
import { isIP, LookupFunction } from "net";
import { URL } from "url";

// The runtime is Node 24, while the project's Node 12 declarations predate BlockList.
const { BlockList } = require("net");
const excluded = new BlockList();
for (const subnet of [
    "0.0.0.0/8",
    "10.0.0.0/8",
    "100.64.0.0/10",
    "127.0.0.0/8",
    "169.254.0.0/16",
    "172.16.0.0/12",
    "192.0.0.0/24",
    "192.0.2.0/24",
    "192.88.99.0/24",
    "192.168.0.0/16",
    "198.18.0.0/15",
    "198.51.100.0/24",
    "203.0.113.0/24",
    "224.0.0.0/3",
    "2001::/23",
    "2001:db8::/32",
    "2002::/16",
    "3fff::/20",
]) {
    const [address, bits] = subnet.split("/");
    excluded.addSubnet(address, Number(bits), isIP(address) === 6 ? "ipv6" : "ipv4");
}

function isPublic(address: string) {
    if (isIP(address) === 4) return !excluded.check(address, "ipv4");
    // Only global unicast. In particular, never accept mapped IPv4 or link-local IPs.
    return (
        isIP(address) === 6 && /^[23][\da-f]{3}:/i.test(address) && !excluded.check(address, "ipv6")
    );
}

export class UnsafeTarget extends Error {}

function checkTarget(url: URL) {
    const host = url.hostname.replace(/^\[|\]$/g, "");
    if (
        !["http:", "https:"].includes(url.protocol) ||
        url.username ||
        url.password ||
        !host ||
        /(^|\.)localhost\.?$/i.test(host) ||
        (isIP(host) && !isPublic(host))
    ) {
        throw new UnsafeTarget("blocked target");
    }
}

// Resolve inside the connection so a second DNS lookup cannot change the approved IP.
function publicLookup(proxyDns: boolean): LookupFunction {
    return (host, _, done) => {
        dns.lookup(host, { all: true }, (error, addresses) => {
            if (error) return done(error, "", 0);
            // Some local DNS proxies map public CDN names into the benchmark range.
            // Only opt in for the two known hosts, never for a literal or arbitrary redirect.
            const trusted =
                proxyDns && ["steamusercontent-a.akamaihd.net", "i.imgur.com"].includes(host);
            const target =
                addresses.find((a) => isPublic(a.address)) ||
                (trusted &&
                    addresses.find((a) => a.family === 4 && /^198\.(18|19)\./.test(a.address)));
            if (!target) return done(new UnsafeTarget("no public address"), "", 0);
            done(null, target.address, target.family);
        });
    };
}

export const sampleLimit = 8192;
export interface Sample {
    status: number;
    headers: http.IncomingHttpHeaders;
    body: Buffer;
}

function request(
    url: URL,
    method: "HEAD" | "GET",
    timeout: number,
    proxyDns: boolean
): Promise<Sample> {
    return new Promise((resolve, reject) => {
        const options = {
            method,
            agent: false,
            lookup: publicLookup(proxyDns && !url.port),
            autoSelectFamily: false,
            headers: {
                "Accept-Encoding": "identity",
                ...(method === "GET" ? { Range: "bytes=0-" + (sampleLimit - 1) } : {}),
            },
        };
        const client = url.protocol === "https:" ? https : http;
        const req = client.request(url, options, (response) => {
            const { headers, statusCode: status = 0 } = response;
            const chunks: Buffer[] = [];
            let size = 0;
            const finish = () => {
                clearTimeout(timer);
                resolve({ status, headers, body: Buffer.concat(chunks, size) });
                response.destroy();
            };
            response.on("error", fail);
            if (
                method === "HEAD" ||
                ![200, 206].includes(status) ||
                /^audio\//i.test(headers["content-type"] || "")
            )
                return finish();
            response.on("data", (chunk: Buffer) => {
                const part = chunk.slice(0, sampleLimit - size);
                chunks.push(part);
                size += part.length;
                if (size === sampleLimit) finish(); // also cap servers ignoring Range
            });
            response.on("end", finish);
        });
        function fail(error: Error) {
            clearTimeout(timer);
            reject(error);
            req.destroy();
        }
        // Absolute deadline covers DNS, connection, headers and slow response bodies.
        const timer = setTimeout(() => fail(new Error("timeout")), timeout);
        req.on("error", fail);
        req.end();
    });
}

export async function sampleAsset(
    address: string,
    method: "HEAD" | "GET",
    timeout = 10000,
    proxyDns = false
) {
    const deadline = Date.now() + timeout;
    const visited = new Set<string>();
    let url = new URL(address);
    for (;;) {
        checkTarget(url);
        url.hash = "";
        if (visited.has(url.href)) throw new UnsafeTarget("redirect loop");
        if (visited.size > 3) throw new UnsafeTarget("too many redirects");
        visited.add(url.href);
        const remaining = deadline - Date.now();
        if (remaining <= 0) throw new Error("timeout");
        const response = await request(url, method, remaining, proxyDns);
        if (![301, 302, 303, 307, 308].includes(response.status)) return response;
        if (!response.headers.location) throw new UnsafeTarget("missing redirect location");
        const next = new URL(response.headers.location, url);
        if (url.protocol === "https:" && next.protocol === "http:")
            throw new UnsafeTarget("insecure redirect");
        url = next;
    }
}
