import assert from "assert";
import fs from "fs-extra";
import os from "os";
import path from "path";
import { readObjectTree } from "../src/objectTree";

const { test, mock } = require("node:test");

function treeTest(name: string, run: (manifest: string, folder: string) => Promise<void>) {
    test(name, async () => {
        const root = await fs.mkdtemp(path.join(os.tmpdir(), "wotr-tree-"));
        try {
            const manifest = path.join(root, "Example.json");
            const folder = path.join(root, "Example");
            await fs.writeJson(manifest, {
                Save: { SaveName: "Example", LuaScript: "#include ./Example.lua" },
                ObjectPaths: ["./Deck.123abc.json"],
            });
            await fs.outputJson(path.join(folder, "Deck.123abc.json"), {
                Object: { GUID: "123abc", Name: "Deck", Nickname: "Колода" },
                ContainedObjectPaths: ["./Cards/B.json", "./Cards/A.json"],
            });
            await run(manifest, folder);
        } finally {
            mock.restoreAll();
            await fs.remove(root);
        }
    });
}

treeTest(
    "tree: preserve deck order, sources, states and every GUID match",
    async (manifest, folder) => {
        const card = {
            GUID: "000abc",
            Name: "Card",
            Nickname: "Карта",
            CardID: 101,
            LuaScript: "#include ../../../includes/card.ttslua",
            XmlUI: "#include ./B.xml",
            LuaScriptState: "#include ./B.state.json",
        };
        const cards = path.join(folder, "Deck", "Cards");
        await fs.outputJson(path.join(cards, "B.json"), {
            Object: card,
            StatesPaths: { "2": "./Alt.json" },
        });
        await fs.outputJson(path.join(cards, "B.States", "Alt.json"), {
            Object: { Name: "Card", LuaScriptState: '{"turn":2}' },
        });
        await fs.outputJson(path.join(cards, "A.json"), { Object: { ...card, CardID: 102 } });
        await fs.outputJson(path.join(cards, "Unused.json"), { Object: card });

        const tree = await readObjectTree(manifest);
        assert.strictEqual(tree.global.path, "Example.json");
        assert.strictEqual(tree.global.save.LuaScript, "#include ./Example.lua");
        const deck = "Example/Deck.123abc.json";
        const first = "Example/Deck/Cards/B.json";
        const last = "Example/Deck/Cards/A.json";
        assert.deepStrictEqual(
            tree.objects.map((o) => [o.path, o.parent]),
            [
                [deck, "Example.json"],
                [first, deck],
                ["Example/Deck/Cards/B.States/Alt.json", first],
                [last, deck],
            ]
        );
        assert.deepStrictEqual(tree.objects[1].object, card);
        assert.strictEqual(tree.objects[2].state, "2");
        assert.strictEqual(tree.objects[2].object.LuaScriptState, '{"turn":2}');
        assert.strictEqual(tree.byGuid.size, 2);
        assert.deepStrictEqual(
            tree.byGuid.get("000abc")!.map((o) => o.path),
            [first, last]
        );
        assert.deepStrictEqual(await readObjectTree(manifest), tree);
    }
);

treeTest(
    "tree: traverse a deck in a grouped bag and retain the original links",
    async (manifest, folder) => {
        const save = {
            SaveName: "Example",
            XmlUI: "#include ./Example.xml",
            LuaScriptState: "ready",
        };
        const bag = ".\\Bags\\Bag.123abc.json";
        await fs.writeJson(manifest, { Save: save, ObjectPaths: [bag, "./Table.json"] });
        await fs.outputJson(path.join(folder, "Bags", "Bag.123abc.json"), {
            Object: { Name: "Bag" },
            ContainedObjectPaths: ["Deck.abcdef.json"],
        });
        await fs.outputJson(path.join(folder, "Bags", "Bag", "Deck.abcdef.json"), {
            Object: { Name: "Deck" },
            ContainedObjectPaths: ["Card.json"],
        });
        await fs.outputJson(path.join(folder, "Bags", "Bag", "Deck", "Card.json"), {
            Object: { Name: "Card", LuaScript: "print(1)" },
        });
        await fs.outputJson(path.join(folder, "Table.json"), { Object: { Name: "Table" } });
        const tree = await readObjectTree(manifest);
        assert.deepStrictEqual(tree.global.save, save);
        assert.strictEqual(tree.objects[0].reference, bag);
        assert.deepStrictEqual(
            tree.objects.map((o) => o.path),
            [
                "Example/Bags/Bag.123abc.json",
                "Example/Bags/Bag/Deck.abcdef.json",
                "Example/Bags/Bag/Deck/Card.json",
                "Example/Table.json",
            ]
        );
        assert.strictEqual(tree.objects[2].object.LuaScript, "print(1)");
    }
);

treeTest(
    "tree: repeated references outside the active branch are not cycles",
    async (manifest, folder) => {
        await fs.outputJson(path.join(folder, "Deck", "Cards", "B.json"), {
            Object: { GUID: "000abc" },
            ContainedObjectPaths: ["../A.json"],
        });
        await fs.outputJson(path.join(folder, "Deck", "Cards", "A.json"), {
            Object: { GUID: "000abc" },
        });
        const tree = await readObjectTree(manifest);
        assert.deepStrictEqual(
            tree.byGuid.get("000abc")!.map((o) => o.parent),
            [
                "Example/Deck.123abc.json",
                "Example/Deck/Cards/B.json",
                "Example/Deck.123abc.json",
            ]
        );
    }
);

treeTest("tree: report missing file and referring object", async (manifest) => {
    await assert.rejects(
        readObjectTree(manifest),
        /Deck\.123abc\.json.*ContainedObjectPaths\[0\].*Cards\/B\.json.*ENOENT/
    );
});

treeTest("tree: report a cycle through normalized paths", async (manifest, folder) => {
    await fs.outputJson(path.join(folder, "Deck", "Cards", "B.json"), {
        Object: { GUID: "000abc" },
        ContainedObjectPaths: ["../../../Deck.123abc.json"],
    });
    await assert.rejects(
        readObjectTree(manifest),
        /cycle.*Deck\.123abc\.json.*Cards\/B\.json.*Deck\.123abc\.json/i
    );
});

treeTest("tree: reject object paths outside the source tree", async (manifest, folder) => {
    for (const reference of [
        "../../Outside.json",
        "..\\..\\Outside.json",
        "/outside.json",
        "C:\\outside.json",
    ]) {
        await fs.writeJson(path.join(folder, "Deck.123abc.json"), {
            Object: {},
            ContainedObjectPaths: [reference],
        });
        await assert.rejects(readObjectTree(manifest), /Invalid object path/);
    }
});

treeTest("tree: reject a directory link escaping the object folder", async (manifest) => {
    // Simulate the OS resolution without requiring permission to create links.
    const realpath = fs.realpath;
    mock.method(fs, "realpath", async (file: string) =>
        path.basename(file) === "B.json"
            ? path.join(path.dirname(manifest), "Outside.json")
            : realpath(file)
    );
    await assert.rejects(readObjectTree(manifest), /Invalid object path/);
});

treeTest("tree: reject malformed nodes and path lists", async (manifest, folder) => {
    const deck = path.join(folder, "Deck.123abc.json");
    await fs.writeJson(deck, { Object: { Name: "Deck" }, StatesPaths: [] });
    await assert.rejects(readObjectTree(manifest), /Deck\.123abc\.json.*StatesPaths/);
    await fs.writeJson(deck, { Object: {}, ContainedObjectPaths: "A.json" });
    await assert.rejects(readObjectTree(manifest), /Deck\.123abc\.json.*ContainedObjectPaths/);
    await fs.writeJson(deck, { Save: {} });
    await assert.rejects(readObjectTree(manifest), /Deck\.123abc\.json.*Object record/);
});
