import fs from "fs-extra";
import os from "os";
import path from "path";
import { compileSaveFile } from "./index";
import { readProfile, resolveProfile } from "./localization";
import { objectFolder } from "./objectTree";

/** Materialize one edition in isolation, then use the normal atomic save writer. */
export async function compileLocalized(
    manifest: string,
    output: string,
    language: string,
    reload = false
) {
    const source = path.dirname(path.resolve(manifest));
    const profile = await readProfile(language, path.join(source, "..", "locales"));
    const target = path.join(path.dirname(output), profile.locale, path.basename(output));
    const temporary = await fs.mkdtemp(path.join(os.tmpdir(), "wotr-locale-"));
    try {
        const root = path.join(temporary, "src");
        await fs.copy(source, root, { dereference: true });
        const staged = path.join(root, path.basename(manifest));
        const { tree, references, scripts } = await resolveProfile(staged, profile);
        const data = await fs.readJson(staged);
        data.Save = tree.global.save;
        const changed = new Set(profile.bindings.map(([, guid]) => guid));
        for (const entry of tree.objects) {
            if (!entry.object.GUID || !changed.has(entry.object.GUID)) continue;
            const file = path.join(root, entry.path);
            const record = await fs.readJson(file);
            record.Object = entry.object;
            await fs.writeJson(file, record);
            const reference = references.get(entry.path);
            if (reference && reference !== entry.reference) {
                const index = data.ObjectPaths.indexOf(entry.reference);
                if (index < 0) throw new Error("Missing book reference: " + entry.path);
                await fs.move(file, path.join(objectFolder(staged), reference));
                data.ObjectPaths[index] = reference;
            }
        }
        await fs.writeJson(staged, data);
        for (const [file, text] of Array.from(scripts)) {
            await fs.writeFile(path.join(root, "includes", file), text);
        }
        await compileSaveFile(staged, target, { reload });
    } finally {
        await fs.remove(temporary).catch((error) => {
            console.warn(`Could not remove temporary directory "${temporary}".`, error);
        });
    }
}
