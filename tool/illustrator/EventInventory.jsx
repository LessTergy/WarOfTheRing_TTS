// Read only. Include editable event text, not initiative and deck numbering.
function eventInventory(job) {
    if (app.userInteractionLevel !== UserInteractionLevel.DISPLAYALERTS) throw Error("Enable alerts");
    var file = File(job.source), out = File(job.output);
    for (var k = 0; k < app.documents.length; k++)
        if (app.documents[k].name === file.name) throw Error("Already open: " + file.name);
    var doc = app.open(file);
    try {
        if (!doc.saved || doc.placedItems.length || doc.documentColorSpace !== DocumentColorSpace.RGB)
            throw Error("Check document, links and color");
        out.encoding = "UTF-8";
        if (!out.open("w")) throw Error(out.error);
        for (var page = 1; page <= job.pages; page++) {
            var rect = doc.artboards[page-1].artboardRect, frames = [];
            doc.artboards.setActiveArtboardIndex(page-1);
            doc.selection = null;
            doc.selectObjectsOnActiveArtboard();
            for (var i = 0; i < doc.selection.length; i++) collect(doc.selection[i]);
            frames.sort(function(a,b) { return b.top-a.top; });
            for (i = 0; i < frames.length; i++) record(frames[i]);
            doc.selection = null;
        }
        return "OK";
    } finally {
        out.close();
        doc.close(SaveOptions.DONOTSAVECHANGES);
    }

    function collect(item) {
        if (item.typename === "GroupItem") {
            for (var j = 0; j < item.pageItems.length; j++) collect(item.pageItems[j]);
        } else if (item.typename === "TextFrame" && item.kind === TextType.AREATEXT &&
                   rect[1]-item.top < 300) frames.push(item);
    }
    function record(t) {
        var path = t.textPath, c = t.textRange.characterAttributes, sizes = [], indents = [];
        var style, text = t.contents;
        if (text.split("\r").length !== t.lines.length || /[\t\n]/.test(text))
            throw Error("Unexpected line breaks on " + page);
        for (var j = 0; j < t.paragraphs.length; j++) {
            var p = t.paragraphs[j].paragraphAttributes;
            indents.push(p.leftIndent);
            var values = [p.justification, p.minimumWordSpacing, p.desiredWordSpacing, p.maximumWordSpacing,
                p.minimumLetterSpacing, p.desiredLetterSpacing, p.maximumLetterSpacing,
                p.minimumGlyphScaling, p.desiredGlyphScaling, p.maximumGlyphScaling,
                p.rightIndent, p.firstLineIndent, p.spaceBefore, p.spaceAfter, p.hyphenation];
            if (j && style.join() !== values.join()) throw Error("Mixed paragraphs on " + page);
            style = values;
        }
        if (c.textFont.name === "AlbertusExtraBold-Regular")
            for (j = 0; j < t.characters.length; j++) sizes.push(t.characters[j].characterAttributes.size);
        out.writeln([page, path.left-rect[0], rect[1]-path.top, path.width, path.height,
            c.textFont.name, c.size, c.leading, c.tracking, c.horizontalScale, c.verticalScale,
            style.join(","), indents.join(","), sizes.join(","), text.replace(/\r/g,"\t")].join("\t"));
    }
}
