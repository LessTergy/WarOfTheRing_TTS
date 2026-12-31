// Content and coordinates come from the pinned working copy and catalog.
function baseFrames(doc, pages) {
    var frames = {}, rects = [], list = doc.textFrames;
    for (var j = 0; j < pages.length; j++) {
        var n = pages[j].page;
        rects.push(doc.artboards[n-1].artboardRect);
        frames[n] = [];
    }
    for (var i = 0; i < list.length; i++) {
        var frame = list[i];
        if (frame.kind !== TextType.AREATEXT) continue;
        var b = frame.geometricBounds, x = (b[0]+b[2])/2, y = (b[1]+b[3])/2;
        for (var k = 0; k < rects.length; k++) {
            var r = rects[k];
            if (x < r[0] || x > r[2] || y > r[1] || y < r[3]) continue;
            frames[pages[k].page].push({f:frame, b:[b[0]-r[0],r[1]-b[1],b[2]-r[0],r[1]-b[3]]});
            break;
        }
    }
    return frames;
}

function baseMatch(items, expected, page) {
    if (items.length !== expected.length) throw Error("Frame count on " + page);
    var result = [];
    for (var i = 0; i < expected.length; i++) {
        var e = expected[i], found = null;
        var box = e.b || [e.x,e.y,e.x+e.w,e.y+e.h];
        for (var j = 0; j < items.length; j++) {
            var entry = items[j], same = true;
            for (var a = 0; a < 4; a++)
                if (Math.abs(entry.b[a]-box[a]) > 0.01) same = false;
            if (!same || entry.f.contents !== e.text) continue;
            if (found || entry.used) throw Error("Ambiguous frame on " + page);
            found = entry;
        }
        if (!found || found.f.story.textFrames.length !== 1 || found.f.layer.name !== "Текст")
            throw Error("Missing or linked frame on " + page + ": " + e.text.slice(0,20));
        found.used = true;
        result.push(found.f);
    }
    return result;
}

function baseWrite(layer, rect, b, ink, fonts) {
    var path = layer.pathItems.rectangle(rect[1]-b.y,rect[0]+b.x,b.w,b.h);
    path.stroked = false;
    path.filled = false;
    var f = app.activeDocument.textFrames.areaText(path);
    f.contents = b.text;
    var range = f.textRange, a = range.characterAttributes;
    range.paragraphAttributes.justification = b.align === "right" ? Justification.RIGHT :
        (b.align === "center" ? Justification.CENTER : Justification.LEFT);
    range.paragraphAttributes.hyphenation = false;
    a.fillColor = ink;
    a.autoLeading = false;
    a.leading = b.leading;
    a.tracking = b.tracking;
    a.horizontalScale = b.scale;
    a.verticalScale = 100;
    a.textFont = fonts[b.runs[0][1]];
    a.size = b.runs[0][2];
    for (var i = 1; i < b.runs.length; i++) {
        var run = b.runs[i], end = i+1 < b.runs.length ? b.runs[i+1][0] : b.text.length;
        var sub = f.textRange;
        sub.start = run[0];
        sub.end = end;
        sub.characterAttributes.textFont = fonts[run[1]];
        sub.characterAttributes.size = run[2];
    }
    var pos = b.text.indexOf("Strider/Aragorn");
    if (pos >= 0 && b.runs[0][1] === "BookAntiqua-Bold") {
        f.characters[pos+6].characterAttributes.tracking = 175;
        f.characters[pos+7].characterAttributes.tracking = 100;
    }
    return f;
}

function baseCheck(f, b, page, errors) {
    var actual = [];
    for (var i = 0; i < f.lines.length; i++) actual.push(f.lines[i].contents.replace(/\r$/, ""));
    if (actual.join("\r") !== b.text || f.contents !== b.text || /[А-Яа-яЁё]/.test(f.contents))
        errors.push(page+" "+b.field+" "+actual.join("|"));
    for (var j = 0; j < b.runs.length; j++) {
        var run = b.runs[j], a = f.characters[run[0]].characterAttributes;
        if (a.textFont.name !== run[1] || Math.abs(a.size-run[2]) > 0.01 ||
            Math.abs(a.horizontalScale-b.scale) > 0.01 || Math.abs(a.leading-b.leading) > 0.01)
            throw Error("Style mismatch on " + page + " " + b.field + " " + run.join("/") +
                        " got " + [a.textFont.name,a.size,a.horizontalScale,a.leading].join("/"));
    }
}

function englishBase(job) {
    var source = File(job.source), output = File(job.output);
    if (!job.verify && (source.name !== "BaseWorking.ai" || output.exists)) throw Error("Unsafe destination");
    for (var i = 0; i < app.documents.length; i++)
        if (app.documents[i].name === source.name) throw Error("Already open: " + source.name);
    var doc = app.open(source);
    try {
        if (doc.artboards.length !== 110 || doc.documentColorSpace !== DocumentColorSpace.RGB ||
            doc.placedItems.length) throw Error("Unexpected document, mode or links");
        var pages = job.pages, frames = baseFrames(doc,pages), targets = {}, errors = [], fonts = {};
        var layer = doc.layers.getByName("Текст");
        if (!layer.locked) throw Error("Unexpected layer state");
        for (var k = 0; k < job.fonts.length; k++)
            fonts[job.fonts[k]] = app.textFonts.getByName(job.fonts[k]);
        for (var p = 0; p < pages.length; p++) {
            var row = pages[p];
            targets[row.page] = baseMatch(frames[row.page],job.verify ? row.blocks : row.old,row.page);
        }
        if (!job.verify) {
            var ink = new RGBColor();
            ink.red = ink.green = ink.blue = 0;
            try {
                layer.locked = false;
                for (var j = 0; j < pages.length; j++) {
                    var item = pages[j], n = item.page, rect = doc.artboards[n-1].artboardRect;
                    var old = targets[n], fresh = [];
                    for (var m = 0; m < old.length; m++) old[m].remove();
                    for (var q = 0; q < item.blocks.length; q++)
                        fresh.push(baseWrite(layer, rect, item.blocks[q], ink, fonts));
                    targets[n] = fresh;
                }
            } finally { layer.locked = true; }
        }
        app.redraw();
        for (var t = 0; t < pages.length; t++) {
            var card = pages[t];
            for (var u = 0; u < card.blocks.length; u++)
                baseCheck(targets[card.page][u],card.blocks[u],card.page,errors);
        }
        if (errors.length) {
            var report = File(job.report);
            report.encoding = "UTF-8"; report.open("w");
            report.write(errors.join("\n")); report.close();
            throw Error(errors.length+" wrapping issues");
        }
        if (job.save && !job.verify) {
            var options = new IllustratorSaveOptions();
            options.pdfCompatible = true;
            options.embedICCProfile = false;
            doc.saveAs(output, options);
        }
        return "OK";
    } finally { doc.close(SaveOptions.DONOTSAVECHANGES); }
}
