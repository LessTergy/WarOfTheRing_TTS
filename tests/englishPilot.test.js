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
    assert.match(body.run.text, /\rTower\. If/);
    assert.equal(pilot.pilotStyle(body, split-1).font, "BookAntiqua-Bold");
    assert.equal(pilot.pilotStyle(body, split+1).font, "BookAntiqua");
    const title = targets[0];
    assert.equal(pilot.pilotStyle(title, 1).size, 9);
    assert.equal(pilot.pilotStyle(title, title.run.text.indexOf("\r")+1).size, 10);
    assert.throws(() => pilot.pilotRuns({lines:["**broken"]}), /emphasis/);
});
