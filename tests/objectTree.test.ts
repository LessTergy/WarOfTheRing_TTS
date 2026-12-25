import assert from "assert";
import { spawnSync } from "child_process";
import fs from "fs-extra";
import os from "os";
import path from "path";
import { readObjectTree } from "../src/objectTree";
import { readScriptGraph } from "../src/scriptGraph";
import { linkHandlers } from "../src/handlerGraph";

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
    "CLI: deterministic reports, read-only validation and actionable errors",
    async (manifest, folder) => {
        const root = path.dirname(manifest);
        const output = path.join(root, "docs", "generated");
        const lua = path.join(folder, "Deck.lua");
        const source = 'Global.call("Ready")\nself.call(computed)\n';
        await fs.outputFile(path.join(root, "Example.lua"), "function Ready() end");
        await fs.writeJson(path.join(folder, "Deck.123abc.json"), {
            Object: { GUID: "123abc", LuaScript: "#include ./Deck.lua" },
        });
        await fs.outputFile(lua, source);

        function run(command: string, expected = 0) {
            const result = spawnSync(
                process.execPath,
                [
                    "-r",
                    require.resolve("ts-node/register/transpile-only"),
                    path.resolve("tool", command + ".ts"),
                    manifest,
                ],
                {
                    cwd: root,
                    encoding: "utf8",
                    env: { ...process.env, TS_NODE_PROJECT: path.resolve("tsconfig.json") },
                }
            );
            assert.strictEqual(result.status, expected, result.stderr + result.stdout);
            return result;
        }

        assert.ok(run("validate").stdout.includes("1 linked, 1 for review, 0 errors"));
        assert.ok(!(await fs.pathExists(output)));
        const reports = () =>
            Promise.all(
                ["objects", "dependencies", "handlers"].map((name) =>
                    fs.readFile(path.join(output, name + ".json"), "utf8")
                )
            );
        run("analyze");
        const first = await reports();
        assert.strictEqual(JSON.parse(first[0]).objects[0].GUID, "123abc");
        assert.strictEqual(JSON.parse(first[1]).links.length, 2);
        assert.strictEqual(JSON.parse(first[2]).handlers[1].reason, "dynamic name");
        run("analyze");
        assert.deepStrictEqual(await reports(), first);
        assert.strictEqual(await fs.readFile(lua, "utf8"), source);

        await fs.appendFile(lua, 'Global.call("Missing")');
        assert.ok(
            /Example\/Deck\.lua:3.*Missing.*Example\.json/.test(run("validate", 1).stderr)
        );
        assert.deepStrictEqual(await reports(), first);
        run("analyze", 1);
        assert.strictEqual(JSON.parse((await reports())[2]).handlers[2].status, "error");
        await fs.appendFile(lua, "\nrequire('!/Lost')");
        assert.ok(/Deck\.lua:4.*includes\/Lost\.ttslua/.test(run("validate", 1).stderr));
    }
);

treeTest(
    "handlers: restrict names to their owner and ignore comments and strings",
    async (manifest, folder) => {
        await fs.outputFile(
            path.join(path.dirname(manifest), "Example.lua"),
            `
function onLoad() end
function GlobalOnly() end
getObjectFromGUID("123abc").call("Nested")
getObjectFromGUID(id).call("Nested")
-- Global.call("Comment")
--[=[ function Missing() end ]=]
local text = [[startLuaCoroutine(self, "Comment")]]
`
        );
        const owner = "Example/Deck.123abc.json";
        await fs.writeJson(path.join(folder, "Deck.123abc.json"), {
            Object: {
                GUID: "123abc",
                LuaScript: "#include ./Deck.lua",
                XmlUI: "#include ./Deck.xml",
            },
        });
        await fs.outputFile(
            path.join(folder, "Deck.lua"),
            `
function onLoad()
    function Nested() end
    local function Private() end
    self.createButton({click_function="GlobalOnly", function_owner=Global})
    self.createButton({function_owner=self, click_function="GlobalOnly"})
    self.createButton({function_owner=self, click_function="Label", width=0, height=0})
    startLuaCoroutine(self, "Private")
    Global.call("Missing")
    Global.call("Dynamic" .. suffix)
    self.call("onLoad")
end`
        );
        await fs.outputFile(
            path.join(folder, "Deck.xml"),
            `<!-- onClick="Ignored" -->
<Button onClick="Nested" onMouseEnter='Global/GlobalOnly' />`
        );
        const { handlers } = linkHandlers(await readScriptGraph(manifest));
        assert.deepStrictEqual(
            handlers.map((h) => [h.name, h.status]),
            [
                ["Nested", "linked"],
                ["Nested", "review"],
                ["GlobalOnly", "linked"],
                ["GlobalOnly", "error"],
                ["Label", "review"],
                ["Private", "error"],
                ["Missing", "error"],
                [undefined, "review"],
                ["onLoad", "linked"],
                ["Nested", "linked"],
                ["GlobalOnly", "linked"],
            ]
        );
        assert.deepStrictEqual(
            handlers[8].matches.map((d) => d.owner),
            [owner]
        );
        assert.strictEqual(handlers[9].line, 2);
    }
);

treeTest(
    "handlers: keep dynamic registration and ambiguous GUIDs for review",
    async (manifest, folder) => {
        await fs.outputFile(
            path.join(path.dirname(manifest), "Example.lua"),
            `
_G[name] = function() end
Global.call("CreatedAtRuntime")
getObjectFromGUID("000abc").call("Shared")
`
        );
        for (const card of ["A", "B"]) {
            await fs.outputJson(path.join(folder, "Deck", "Cards", card + ".json"), {
                Object: { GUID: "000abc" },
            });
        }
        const { handlers } = linkHandlers(await readScriptGraph(manifest));
        assert.deepStrictEqual(
            handlers.map((h) => h.status),
            ["review", "review"]
        );
    }
);

treeTest(
    "scripts: preserve owners and repeated imports across shared modules",
    async (manifest, folder) => {
        const root = path.dirname(manifest);
        await fs.outputFile(path.join(root, "Example.lua"), "require('!/Common')");
        const cards = path.join(folder, "Deck", "Cards");
        for (const name of ["A", "B"]) {
            await fs.outputJson(path.join(cards, name + ".json"), {
                Object: {
                    GUID: "abc123",
                    LuaScript: "#include ../../../includes/Common.ttslua",
                },
            });
        }
        await fs.outputFile(
            path.join(root, "includes/Common.ttslua"),
            [
                "-- require('!/Ignored')",
                "require('!/Nested/Unit')",
                "require('!/Nested/Unit')",
            ].join("\n")
        );
        await fs.outputFile(path.join(root, "includes/Nested/Unit.ttslua"), "return 1");

        const graph = await readScriptGraph(manifest);
        const imports = graph.links.filter(
            (link) => link.to === "includes/Nested/Unit.ttslua"
        );
        assert.deepStrictEqual(
            imports.map((link) => [link.owner, link.line]),
            [
                ["Example.json", 2],
                ["Example.json", 3],
                ["Example/Deck/Cards/B.json", 2],
                ["Example/Deck/Cards/B.json", 3],
                ["Example/Deck/Cards/A.json", 2],
                ["Example/Deck/Cards/A.json", 3],
            ]
        );
        assert.strictEqual(graph.files.size, 3);
        assert.deepStrictEqual(await readScriptGraph(manifest), graph);
    }
);

treeTest("scripts: resolve XML includes and keep saved state as data", async (manifest) => {
    const root = path.dirname(manifest);
    await fs.writeJson(manifest, {
        Save: {
            XmlUI: "#include ./Example.xml",
            LuaScriptState: "#include ./Example.state.json",
        },
    });
    await fs.writeFile(path.join(root, "Example.xml"), "<!-- #include !/Panel -->");
    await fs.outputFile(path.join(root, "includes/Panel.xml"), "<Panel/>");
    await fs.writeFile(path.join(root, "Example.state.json"), "require('!/NotCode')");
    const graph = await readScriptGraph(manifest);
    assert.deepStrictEqual(
        graph.links.map((link) => [link.field, link.to]),
        [
            ["XmlUI", "Example.xml"],
            ["XmlUI", "includes/Panel.xml"],
            ["LuaScriptState", "Example.state.json"],
        ]
    );
});

treeTest(
    "scripts: reject missing targets, escapes and import cycles with context",
    async (manifest) => {
        await fs.writeJson(manifest, { Save: { LuaScript: "#include ./Example.lua" } });
        const root = path.dirname(manifest);
        const script = path.join(root, "Example.lua");
        await assert.rejects(
            readScriptGraph(manifest),
            /Example.json.*LuaScript.*Example.lua.*ENOENT/
        );
        await fs.writeFile(script, "require('!/Missing')");
        await assert.rejects(
            readScriptGraph(manifest),
            /Example.lua:1.*includes\/Missing.ttslua.*ENOENT/
        );
        await fs.writeFile(script, "require('!/../Outside')");
        await assert.rejects(readScriptGraph(manifest), /Invalid script path/);
        await fs.writeFile(script, "require('!/A')");
        await fs.outputFile(path.join(root, "includes/A.ttslua"), "require('!/B')");
        await fs.outputFile(path.join(root, "includes/B.ttslua"), "require('!/A')");
        await assert.rejects(
            readScriptGraph(manifest),
            /cycle.*A.ttslua.*B.ttslua.*A.ttslua/i
        );
        await fs.writeJson(manifest, { Save: { LuaScript: "#include ../Outside.lua" } });
        await assert.rejects(readScriptGraph(manifest), /Invalid script path/);
    }
);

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
