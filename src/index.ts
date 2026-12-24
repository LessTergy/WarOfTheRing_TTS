import TTS, { OutgoingJsonObject } from "@matanlurey/tts-editor";
import * as expander from "@matanlurey/tts-expander";
import * as steam from "@matanlurey/tts-runner/steam_finder";
import { ObjectState } from "@matanlurey/tts-save-files";
import fs from "fs-extra";
import os from "os";
import path from "path";

/**
 * Reads a `{TTS-SAVE-FILE}.json`, and replaces the contents of a directory.
 */
export async function extractSaveFile(
    source: string,
    output: string
): Promise<void> {
    if (!fs.pathExists(source)) {
        throw new Error(`No source file "${source}".`);
    }
    if (!fs.pathExists(output)) {
        console.info(`Creating output directory "${output}"`);
        await fs.mkdirp(output);
    } else {
        const baseName = path.basename(source).split(".")[0];
        const modOutput = path.join(output, baseName);
        console.info(`Clearing output directory "${modOutput}"`);
        await fs.remove(modOutput);
        await fs.mkdirp(modOutput);
        console.info(`Cleared "${modOutput}"`);
    }
    const splitter = new expander.SplitIO();
    const modTree = await splitter.readSaveAndSplit(source);
    await splitter.writeSplit(output, modTree);
    console.info(`Wrote "${output}"...`);
}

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

export async function destroySymlink(homeDir?: string): Promise<void> {
    // TODO: Add non-win32 support.
    if (!homeDir) {
        if (os.platform() !== "win32") {
            throw new Error(`Unsupported platform: ${os.platform()}`);
        }
        homeDir = steam.homeDir.win32(process.env);
    }
    const from = path.join(homeDir, "Saves", "TTSDevLink");
    return fs.remove(from);
}

export async function createSymlink(homeDir?: string): Promise<string> {
    // TODO: Add non-win32 support.
    if (!homeDir) {
        if (os.platform() !== "win32") {
            throw new Error(`Unsupported platform: ${os.platform()}`);
        }
        homeDir = steam.homeDir.win32(process.env);
    }
    await destroySymlink(homeDir);
    const from = path.join(homeDir, "Saves", "TTSDevLink");
    await fs.symlink(
        path.resolve("dist"),
        from,
        os.platform() === "win32" ? "junction" : "dir"
    );
    return from;
}
