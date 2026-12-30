const assert = require("node:assert/strict");
const { test } = require("node:test");
const fs = require("node:fs");
const vm = require("node:vm");
const rules = require("../tool/illustrator/EnglishPilot.json");
const pilot = {};
vm.runInNewContext(fs.readFileSync("tool/illustrator/EnglishPilot.jsx", "utf8"), pilot);

test("require every source frame exactly once on its own artboard", () => {
    const frames = rules.map(rule => ({ page: rule.page, frame: { contents: rule.old } }));
    const icon = { page: 22, frame: { contents: "2" } };
    const targets = pilot.pilotTargets([...frames, icon], rules, false);
    assert.equal(targets.length, 12);
    assert.ok(targets.every(t => t.frame !== icon.frame));
    assert.throws(() => pilot.pilotTargets(frames.slice(1), rules, false), /Missing/);
    assert.throws(() => pilot.pilotTargets([...frames, frames[0]], rules, false), /Ambiguous/);
    targets.forEach(t => { t.frame.contents = t.run.text; });
    assert.throws(() => pilot.pilotTargets(frames, rules, false), /Missing/);
    assert.equal(pilot.pilotTargets(frames, rules, true).length, 12);
});

test("keep paragraph breaks, inline weight and title initials", () => {
    const targets = rules.map(rule => ({rule, run: pilot.pilotRuns(rule)}));
    const body = targets.find(t => t.rule.field === "body2");
    const split = body.run.text.indexOf("Tower.") + 6;
    assert.match(body.run.text, /\rWhite Tower\. If/);
    assert.equal(pilot.pilotStyle(body, split-1).font, "BookAntiqua-Bold");
    assert.equal(pilot.pilotStyle(body, split+1).font, "BookAntiqua");
    const title = targets[0];
    assert.equal(pilot.pilotStyle(title, 1).size, 9.5);
    assert.equal(pilot.pilotStyle(title, title.run.text.indexOf("\r")+1).size, 11.8);
    assert.equal(pilot.pilotStyle(title, title.run.text.indexOf("Men")).size, 11.8);
    assert.throws(() => pilot.pilotRuns({lines:["**broken"]}), /emphasis/);
});

test("adjust slash spacing only in the bold Strider condition", () => {
    const matches = rules.filter(rule => rule.lines[0].includes("Strider/Aragorn"));
    const spacing = matches.map(rule => {
        const run = pilot.pilotRuns(rule);
        const slash = run.text.indexOf("/");
        return [-1, 0, 1].map(offset => pilot.pilotStyle({rule, run}, slash + offset).tracking);
    });
    assert.deepEqual(spacing, [[175, 100, 0], [-14, -14, -14]]);
});
