// Only the two approved base artboards. This file is also exercised by Node tests.
function pilotRuns(rule) {
    var marked = rule.lines.join("\r"), parts = marked.split("**");
    if (parts.length !== 1 && (parts.length !== 3 || parts[0] || !parts[1]))
        throw Error("Unexpected emphasis: " + rule.field);
    return {text: parts.join(""), bold: parts.length === 3 ? parts[1].length : 0};
}

function pilotTargets(frames, rules, verify) {
    var targets = [];
    for (var i = 0; i < rules.length; i++) {
        var rule = rules[i], run = pilotRuns(rule), found = null;
        for (var j = 0; j < frames.length; j++) {
            var item = frames[j];
            if (item.page !== rule.page || item.frame.contents !== (verify ? run.text : rule.old)) continue;
            if (found) throw Error("Ambiguous frame: " + rule.old);
            found = item.frame;
        }
        if (!found) throw Error("Missing frame: " + rule.old);
        for (var k = 0; k < targets.length; k++)
            if (targets[k].frame === found) throw Error("Repeated target");
        targets.push({frame: found, rule: rule, run: run});
    }
    return targets;
}

function pilotStyle(target, index) {
    var rule = target.rule, text = target.run.text;
    var previous = text.charAt(index - 1);
    var initial = !index || previous === "\r" || (previous === " " && /[A-Z]/.test(text.charAt(index)));
    var tracking = rule.tracking;
    if (rule.page === 22 && rule.field === "effect" && rule.font === "BookAntiqua-Bold") {
        var start = text.indexOf("Strider/Aragorn");
        if (start < 0 || text.lastIndexOf("Strider/Aragorn") !== start) throw Error("Unexpected condition");
        if (index === start + 6) tracking = 175;
        if (index === start + 7) tracking = 100;
    }
    return {
        font: index < target.run.bold ? "BookAntiqua-Bold" :
            (rule.field === "body1" || rule.field === "body2" ? "BookAntiqua" : rule.font),
        size: rule.small && !initial ? rule.small : rule.size,
        tracking: tracking
    };
}

function pilotFrames(doc) {
    var frames = [], pages = [22, 98];
    for (var i = 0; i < doc.textFrames.length; i++) {
        var f = doc.textFrames[i], b = f.geometricBounds;
        var x = (b[0]+b[2])/2, y = (b[1]+b[3])/2;
        for (var p = 0; p < pages.length; p++) {
            var r = doc.artboards[pages[p]-1].artboardRect;
            if (x >= r[0] && x <= r[2] && y <= r[1] && y >= r[3])
                frames.push({frame:f, page:pages[p]});
        }
    }
    return frames;
}

function applyPilot(target) {
    var f = target.frame, rule = target.rule;
    if (!f.editable || f.kind !== TextType.AREATEXT || f.story.textFrames.length !== 1)
        throw Error("Cannot edit isolated area: " + rule.old);
    var board = app.activeDocument.artboards[rule.page - 1].artboardRect;
    f.textPath.width = rule.width;
    f.textPath.height = rule.height;
    f.left = board[0] + rule.x;
    f.top = board[1] - rule.y;
    f.contents = target.run.text;
    var a = f.textRange.characterAttributes;
    a.autoLeading = false;
    a.leading = rule.leading;
    a.tracking = rule.tracking;
    for (var i = 0; i < f.characters.length; i++) {
        var style = pilotStyle(target, i), attrs = f.characters[i].characterAttributes;
        attrs.textFont = app.textFonts.getByName(style.font);
        attrs.size = style.size;
        attrs.horizontalScale = rule.scale;
        if (style.tracking !== rule.tracking) attrs.tracking = style.tracking;
        attrs.verticalScale = 100;
    }
}

function checkPilot(targets) {
    var errors = [];
    for (var j = 0; j < targets.length; j++) {
        var target = targets[j], f = target.frame, actual = [], rule = target.rule;
        if (!f.layer.locked || f.contents !== target.run.text) throw Error("Text or lock changed");
        for (var i = 0; i < f.lines.length; i++) actual.push(f.lines[i].contents.replace(/\r$/, ""));
        if (actual.join("\r") !== target.run.text)
            errors.push(rule.field + " wraps or overflows: " + actual.join("|"));
        for (var k = 0; k < f.characters.length; k++) {
            if (f.contents.charAt(k) === "\r") continue;
            var a = f.characters[k].characterAttributes, style = pilotStyle(target, k);
            if (a.textFont.name !== style.font || Math.abs(a.size-style.size) > 0.01 ||
                Math.abs(a.horizontalScale-rule.scale) > 0.01 || a.tracking !== style.tracking ||
                Math.abs(a.leading-rule.leading) > 0.01)
                throw Error("Unexpected style: " + rule.field + " at " + k);
        }
    }
    if (errors.length) throw Error(errors.join("\n"));
}

function englishPilot(job) {
    var source = File(job.source), output = File(job.output);
    if (!job.verify && (source.name !== "Working.ai" || output.exists)) throw Error("Unsafe destination");
    for (var i = 0; i < app.documents.length; i++)
        if (app.documents[i].name === source.name) throw Error("Source already open");
    var doc = app.open(source);
    try {
        if (doc.artboards.length !== 110 || doc.documentColorSpace !== DocumentColorSpace.RGB ||
            doc.placedItems.length) throw Error("Unexpected base document, mode or links");
        var targets = pilotTargets(pilotFrames(doc), job.rules, job.verify);
        for (var t = 0; t < targets.length; t++) {
            var rule = targets[t].rule, bounds = targets[t].frame.geometricBounds;
            var board = doc.artboards[rule.page - 1].artboardRect;
            var relative = [bounds[0]-board[0], board[1]-bounds[1], bounds[2]-board[0], board[1]-bounds[3]];
            // top and left position the old text before reflow. Compare geometricBounds
            // against the measured approved layout after reflow, in artboard coordinates.
            var expected = job.verify ? rule.approvedBounds : rule.bounds;
            for (var axis = 0; axis < 4; axis++)
                if (Math.abs(relative[axis]-expected[axis]) > 0.01)
                    throw Error("Frame moved: " + rule.page + " " + rule.field);
        }
        if (!job.verify) {
            var layer = targets[0].frame.layer;
            if (!layer.locked || layer.name !== "Текст") throw Error("Unexpected text layer");
            try {
                layer.locked = false;
                for (var j = 0; j < targets.length; j++) applyPilot(targets[j]);
            } finally { layer.locked = true; }
        }
        doc.artboards.setActiveArtboardIndex(21);
        app.redraw();
        checkPilot(targets);
        if (!job.verify && job.save) {
            var options = new IllustratorSaveOptions();
            options.pdfCompatible = true;
            options.embedICCProfile = false; // The pinned RGB base is untagged.
            doc.saveAs(output, options);
        }
        return "OK";
    } finally { doc.close(SaveOptions.DONOTSAVECHANGES); }
}
