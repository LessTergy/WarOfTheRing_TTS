import { spawnSync } from "child_process";
import { existsSync, readFileSync, readdirSync } from "fs";
import { join } from "path";
import { luaNodes } from "../src/scriptSources";

function luaFiles(directory: string): string[] {
    const files: string[] = [];
    for (const entry of readdirSync(directory, { withFileTypes: true })) {
        const file = join(directory, entry.name);
        if (entry.isDirectory()) files.push(...luaFiles(file));
        else if (/\.(tts)?lua$/i.test(entry.name)) files.push(file);
    }
    return files;
}

// Ignore shifted lines, but keep the file, diagnostic, source text and occurrence count.
function fingerprint(message: string, source: string) {
    return message.replace(/ on line \d+/g, "") + " | " + source.trim();
}

const root = "mod/src";
const sources = new Map<string, string[]>();
for (const file of luaFiles(root)) {
    const source = readFileSync(file, "utf8");
    // Luacheck's lua52 standard selects globals, not the parser's grammar.
    luaNodes(source, file);
    sources.set(file.replace(/\\/g, "/"), source.split(/\r?\n/));
}
if (!sources.size) throw new Error(`No Lua sources in ${root}`);

const local = "dist/luacheck.exe";
const binary = process.platform === "win32" && existsSync(local) ? local : "luacheck";
const result = spawnSync(binary, [root, "--no-color", "--codes", "--formatter", "plain"], {
    encoding: "utf8",
});
if (result.error) {
    if (result.error.message.includes("ENOENT")) {
        throw new Error("Install Luacheck 1.2.0 on PATH or place luacheck.exe in dist/ on Windows");
    }
    throw result.error;
}
if (result.status !== 0 && result.status !== 1) {
    throw new Error(result.stderr || result.stdout || "Luacheck failed");
}

const warnings = result.stdout.split(/\r?\n/).filter(Boolean);
if (result.status === 1 && !warnings.length) throw new Error("Missing Luacheck diagnostics");
const baseline = readFileSync("tool/luacheck-baseline.txt", "utf8").split(/\r?\n/).filter(Boolean);
let added = 0;
for (const warning of warnings) {
    const match = /^(.+):(\d+):\d+: (\(W\d+\) .+)$/.exec(warning);
    if (!match) throw new Error(warning);
    const [, path, line, message] = match;
    const file = path.replace(/\\/g, "/");
    const source = sources.get(file)?.[Number(line) - 1];
    if (source === undefined) throw new Error(warning);
    const index = baseline.indexOf(file + " " + fingerprint(message, source));
    if (index >= 0) baseline.splice(index, 1);
    else {
        console.error(warning);
        added++;
    }
}
const known = warnings.length - added;
console.log(`${sources.size} files, ${known} known, ${added} new, ${baseline.length} resolved`);
if (added) process.exitCode = 1;
