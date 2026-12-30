import assert from "assert";
import fs from "fs-extra";
import os from "os";
import path from "path";
import { profileValues, readProfile, resolveProfile } from "../src/localization";
import { localizePositions } from "../src/localizedPositions";
import { bindRoles } from "../src/roleIds";
import { eventSearchName, localizeObjects } from "../src/cardText";

const { test } = require("node:test");
const manifest = "mod/src/WarOfTheRing.json";

test("event headings preserve punctuation and require reviewed English text", () => {
    const event = {
        layout: "event", ru: { title: "А / Б", combatTitle: "А / Б" },
        fields: [{ field: "title", text: "A / B" }, { field: "combatTitle", draft: "C!" }]
    };
    assert.strictEqual(eventSearchName(event, "ru", "key", "А / Б"), "А / Б");
    assert.throws(() => eventSearchName(event, "en", "key", "A / B"), /unreviewed/);
    event.fields[1].text = "D!";
    assert.strictEqual(eventSearchName(event, "en", "key", "A / B"), "A / B / D!");
    assert.throws(() => eventSearchName(event, "en", "key", "A"), /Mismatched/);
});

test("dual names change only event card Nicknames", async () => {
    for (const language of ["en", "ru"]) {
        const { tree } = await resolveProfile(manifest, await readProfile(language));
        const expected = tree.objects.map(entry => ({ ...entry, object: { ...entry.object } }));
        await localizeObjects(expected, "mod/locales", "events", language, new Map());
        await localizeObjects(tree.objects, "mod/locales", "events", language);
        const names: [string, string][] = await fs.readJson("mod/locales/events/" + language + ".json");
        // The compiled-save test checks the actual strings. Allow only these fields to differ.
        for (const [key] of names) {
            const [, guid, id] = key.split("/");
            if (!id) continue;
            const index = expected.findIndex(e => e.object.GUID === guid && e.object.CardID === Number(id));
            expected[index].object.Nickname = tree.objects[index].object.Nickname;
        }
        assert.deepStrictEqual(tree.objects, expected);
    }
});

test("search names are scoped to a card and applied only after source validation", async () => {
    const key = "f8a472/96df91/206600";
    for (const language of ["en", "ru"]) {
        const { tree } = await resolveProfile(manifest, await readProfile(language));
        const first = tree.byGuid.get("96df91")![0].object;
        const title = language === "en" ? "A Great Fleet" : "Великий флот";
        const search = title + " / A / B (C)";
        const apply = (objects = tree.objects) =>
            localizeObjects(objects, "mod/locales", "cards", language, new Map([[key, search]]));
        for (const change of [{ CardID: 206601 }, { Nickname: search }]) {
            const copy = tree.objects.map(entry => ({
                ...entry, object: entry.object === first ? { ...first, ...change } : { ...entry.object }
            }));
            await assert.rejects(apply(copy), /mismatched card f8a472\/96df91/);
        }
        await apply();
        assert.strictEqual(first.Nickname, search);
        assert.strictEqual(tree.byGuid.get("ca392c")![0].object.Nickname, title);
        assert.strictEqual(tree.byGuid.get("de958e")![0].object.Nickname,
            language === "en" ? "Gimli: Dwarven Lord" : "Гимли — Владыка гномов");
    }
});

test("Ring-bearer roles bind once to the correct objects", async () => {
    const { tree } = await resolveProfile(manifest, await readProfile("en"));
    const source = await fs.readFile("mod/src/includes/IdController.ttslua", "utf8");
    const card = tree.byGuid.get("a456d0")![0];
    assert.ok(bindRoles(source, tree.objects).includes('RingBearers = "a456d0"'));
    for (const binding of ["8c377e:205617", "240819:205616"]) {
        assert.throws(() => bindRoles(source.replace("8c377e:205616", binding), tree.objects), /Cards.BalrogOfMoria/);
    }
    assert.throws(() => bindRoles(source.replace("792f54", "e7073a"), tree.objects), /BalrogStatus/);
    assert.throws(() => bindRoles(source + source, tree.objects), /duplicate role/);
    assert.throws(() => bindRoles(source, tree.objects.filter(o => o !== card)), /Cards.RingBearers/);
    card.object.Name = "Deck";
    assert.throws(() => bindRoles(source, tree.objects), /Cards.RingBearers/);
    for (const file of ["WarOfTheRing.lua", "WarOfTheRing/Game_Panel.6158a0.lua",
        "includes/CharacterSpawnController.ttslua", "includes/BreakingOfTheFellowshipController.ttslua"]) {
        const code = await fs.readFile("mod/src/" + file, "utf8");
        assert.ok(!/"(a456d0|912c22|d67c12|b98185)"|[~=]=\s*"The Ring-bearers/.test(code), file);
    }
});

test("profiles: reject unknown languages, extra, repeated and missing keys", async () => {
    await assert.rejects(readProfile("fr"), /Unknown locale/);
    const { values, bindings } = await readProfile("ru");
    const rows = Array.from(values);
    assert.throws(() => profileValues("ru", [...rows, ["typo", 1]], bindings), /unknown key typo/);
    assert.throws(() => profileValues("ru", [...rows, rows[0]], bindings), /duplicate key/);
    for (const key of ["map.ImageURL", "thranduil.x"]) {
        assert.throws(
            () =>
                profileValues(
                    "ru",
                    rows.filter(([k]) => k !== key),
                    bindings
                ),
            (error) => error.message.includes("missing values for " + key)
        );
    }
});

test("profiles: reject conflicting field bindings and wrong card identities", async () => {
    const profile = await readProfile("en");
    const first = profile.bindings[0];
    profile.bindings = [first, first];
    await assert.rejects(resolveProfile(manifest, profile), /duplicate target/);
    profile.bindings = [[first[0], first[1], first[2], -1]];
    await assert.rejects(resolveProfile(manifest, profile), /CardID mismatch/);
});

test("profiles: refuse an ambiguous GUID even if one card matches", async () => {
    const root = await fs.mkdtemp(path.join(os.tmpdir(), "wotr-profile-"));
    try {
        const profile = await readProfile("ru");
        const [key, GUID, field, CardID] = profile.bindings[0];
        const file = path.join(root, "Example.json");
        await fs.writeJson(file, { Save: {}, ObjectPaths: ["./a.json", "./b.json"] });
        await fs.outputJson(path.join(root, "Example/a.json"), { Object: { GUID, CardID } });
        await fs.outputJson(path.join(root, "Example/b.json"), { Object: { GUID } });
        await assert.rejects(resolveProfile(file, profile), (error) =>
            error.message.includes(`${key} at ${GUID}.${field}: expected one primary object`)
        );
    } finally {
        await fs.remove(root);
    }
});

test("profiles: require exactly one position in its Lua context", async () => {
    const file = "CharacterSpawnController.ttslua";
    const source = await fs.readFile("mod/src/includes/" + file, "utf8");
    assert.throws(
        () => localizePositions(file, source.replace('Role = "Thranduil"', 'Role = "Other"'), () => 1),
        /thranduil matched 0/
    );
    assert.throws(
        () => localizePositions(file, source + "\n" + source, () => 1),
        /thranduil matched 2/
    );
});

for (const locale of ["en", "ru"]) {
    test(`profiles: ${locale} resolves every target and keeps shared values`, async () => {
        const profile = await readProfile(locale);
        const result = await resolveProfile(manifest, profile);
        const { tree, references, scripts, deckPattern } = result;
        const ru = locale === "ru";
        assert.strictEqual(profile.bindings.length, 326);
        assert.strictEqual(profile.values.size, 84);
        for (const [id, english, russian] of [
            ["c6a821", "Free Peoples (Gondor)", "Свободные народы (Гондор)"],
            ["a3fdbb", "Free Peoples (Rohan)", "Свободные народы (Рохан)"],
            ["c2de22", "Shadow (The Witch-King)", "Тьма (Король-чародей)"],
            ["039537", "Shadow (Saruman)", "Тьма (Саруман)"],
        ]) {
            const label = tree.byGuid.get(id)![0].object.Text as { Text: string };
            assert.strictEqual(label.Text, ru ? russian : english, id);
        }
        assert.strictEqual(tree.objects.length, 724);
        assert.strictEqual(references.size, 2);
        assert.strictEqual(scripts.size, 4);
        const report = await fs.readJson(
            `docs/asset-checks/2026-12-25/${locale.toUpperCase()}.json`
        );
        const urls = new Map<string, number>();
        for (const asset of report.assets) urls.set(asset.url, asset.uses.length);
        // The dated asset report describes the original clean templates.
        const templates = {
            ...await fs.readJson("tool/python/atlas_templates.json"),
            ...await fs.readJson("tests/factionTileUrls.json"),
        };
        const current = new Set<string>();
        let count = 0;
        for (const [key, guid, field] of profile.bindings) {
            if (!/URL$/i.test(field)) continue;
            const active = profile.values.get(key) as string;
            const published = ru && key in templates;
            const url = published ? templates[key] : active;
            if (published) {
                assert.ok(/^https:\/\/(steamusercontent-a\.akamaihd\.net|steamusercontent\.com)\/ugc\/\d+\/[a-f0-9]{40}\/?$/i.test(active), key);
                current.add(active);
            }
            assert.ok(urls.has(url), key);
            urls.set(url, urls.get(url)! - 1);
            const asset = report.assets.find((item: { url: string }) => item.url === url);
            assert.ok(
                asset.uses.some(
                    (use: { guid: string; field: string }) =>
                        use.guid === guid && use.field === "Object." + field
                ),
                key + " " + guid
            );
            count++;
        }
        assert.strictEqual(count, 300);
        if (ru) assert.strictEqual(current.size, 20);
        assert.strictEqual(Array.from(urls.values()).filter((n) => n === 0).length, 42);
        assert.strictEqual(deckPattern, profile.values.get("atlas.shadowStrategy"));
        assert.strictEqual(
            tree.global.save.SaveName,
            ru ? "Война Кольца RUS + All DLC" : "WarOfTheRing"
        );
        const book = tree.byGuid.get("74ba38")![0];
        assert.strictEqual(book.object.Nickname, ru ? "Almanac" : "War of the Ring FAQ");
        assert.strictEqual(
            references.get(book.path),
            ru ? "./Rulebooks/Almanac.74ba38.json" : "./Rulebooks/War_of_the_Ring_FAQ.74ba38.json"
        );
        const panel = scripts.get("CharacterSpawnController.ttslua")!;
        const match =
            /Name = "Thranduil: King of the Woodland Realm",\s*Position = \{\s*x = ([\d.]+),\s*y = ([\d.]+),\s*z = ([\d.]+)/.exec(
                panel
            );
        assert.deepStrictEqual(
            match && match.slice(1).map(Number),
            ru ? [13.3787, 0.96, 14.9951] : [14.87, 0.96, 15.15]
        );
    });
}
