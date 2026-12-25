import TTS, { OutgoingJsonObject } from "@matanlurey/tts-editor";
import * as expander from "@matanlurey/tts-expander";
import { execFileSync } from "child_process";
import { ObjectState } from "@matanlurey/tts-save-files";
import fs from "fs-extra";
import os from "os";
import path from "path";

export { extractSaveFile } from "./extract";

function concatAllObjectScripts(
    states: ObjectState[],
    buffer?: OutgoingJsonObject[]
): OutgoingJsonObject[] {
    const writeBuffer = buffer || [];
    states.forEach((state) => {
        const { GUID } = state;
        if (!GUID) {
            return;
        }
        writeBuffer.push({
            guid: GUID,
            script: state.LuaScript,
            ui: state.XmlUI,
        });
        if (state.ContainedObjects) {
            concatAllObjectScripts(state.ContainedObjects, writeBuffer);
        }
    });
    return writeBuffer;
}

export async function compileSaveFile(
    source: string,
    output: string,
    options?: { reload: boolean }
): Promise<void> {
    if (!(await fs.pathExists(source))) {
        throw new Error(`No source file "${source}".`);
    }
    if (await fs.pathExists(output)) {
        const input = await fs.stat(source);
        const target = await fs.stat(output);
        if (input.dev === target.dev && input.ino === target.ino) {
            throw new Error(`Cannot overwrite the source file "${source}".`);
        }
    }

    console.info(`Reading "${source}"...`);
    const splitter = new expander.SplitIO();
    const saveFile = await splitter.readAndCollapse(source);
    console.info(`Writing "${output}"...`);
    const outputDir = path.dirname(output);
    await fs.ensureDir(outputDir);
    // Keep the staging file on the same volume so replacement needs one rename.
    const staging = await fs.mkdtemp(path.join(outputDir, ".wotr-"));
    try {
        const temporary = path.join(staging, path.basename(output));
        await fs.writeJson(temporary, saveFile);
        const written = await fs.readJson(temporary);
        if (JSON.stringify(written) !== JSON.stringify(saveFile)) {
            throw new Error(`Failed to verify the save for "${output}".`);
        }
        await fs.rename(temporary, output);
    } finally {
        // A cleanup error must not mask a failed build or report a committed save as failed.
        await fs.remove(staging).catch((error) => {
            console.warn(
                `Could not remove temporary directory "${staging}".`,
                error
            );
        });
    }
    console.info(`Wrote "${output}"...`);
    if (options?.reload) {
        const api = new TTS();
        const json: OutgoingJsonObject[] = [
            {
                guid: "-1",
                script: saveFile.LuaScript,
                ui: saveFile.XmlUI,
            },
            ...concatAllObjectScripts(saveFile.ObjectStates),
        ];
        try {
            await api.saveAndPlay(json);
            console.info(`Sent reload command!`);
        } catch (e) {
            console.warn(`Could not reload. Is TTS currently running?`, e);
        }
    }
}

function ttsHome() {
    if (os.platform() !== "win32") throw new Error("Specify --tts-home outside Windows");
    // Documents can be redirected to OneDrive, including a localized folder name.
    const docs = execFileSync("powershell.exe", [
        "-NoProfile", "-NonInteractive", "-Command",
        "[Console]::OutputEncoding = [Text.Encoding]::UTF8; [Environment]::GetFolderPath('MyDocuments')",
    ], { encoding: "utf8", windowsHide: true }).trim();
    if (!path.isAbsolute(docs)) throw new Error("Cannot locate Documents. Specify --tts-home");
    return path.join(docs, "My Games", "Tabletop Simulator");
}

export async function createSymlink(homeDir = ttsHome(), languages = ["en", "ru"], output = "dist") {
    const folder = path.resolve(homeDir, "Saves", "TTSDevLink");
    const dist = await fs.realpath(output);
    await fs.ensureDir(folder);
    if ((await fs.lstat(folder)).isSymbolicLink()) {
        if (await fs.realpath(folder) === dist) return folder;
        throw new Error(`Existing link points elsewhere: ${folder}`);
    }
    const pending = [];
    for (const language of languages) {
        const link = path.join(folder, language);
        const target = await fs.realpath(path.join(dist, language));
        if (await fs.pathExists(link)) {
            if (await fs.realpath(link) !== target) throw new Error(`Existing save path: ${link}`);
        } else {
            pending.push({ target, link });
        }
    }
    for (const { target, link } of pending) {
        await fs.symlink(target, link, os.platform() === "win32" ? "junction" : "dir");
    }
    return folder;
}
