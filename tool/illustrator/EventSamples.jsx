// Isolated sample sheets. No source document is opened or saved.
function eventSamples(job) {
    if (app.userInteractionLevel !== UserInteractionLevel.DISPLAYALERTS) throw Error("Enable alerts");
    var px = 72/300, log = File(job.log);
    if (!log.open("w")) throw Error(log.error);
    try {
        for (var i = 0; i < job.sheets.length; i++) render(job.sheets[i]);
        return "OK";
    } finally { log.close(); }

    function render(sheet) {
        var doc = app.documents.add(DocumentColorSpace.RGB, sheet.width*px, sheet.height*px);
        try {
            var top = doc.artboards[0].artboardRect[1];
            for (var j = 0; j < sheet.items.length; j++) {
                var item = sheet.items[j], lines = item.lines;
                var path = doc.pathItems.rectangle(top-item.y*px, item.x*px, item.width, item.height);
                path.stroked = path.filled = false;
                var t = doc.textFrames.areaText(path);
                t.contents = lines.join("\r");
                var range = t.textRange, c = range.characterAttributes;
                c.textFont = app.textFonts.getByName(item.font);
                c.size = item.size;
                c.autoLeading = false;
                c.leading = item.lead;
                c.tracking = c.baselineShift = 0;
                c.horizontalScale = c.verticalScale = 100;
                var ink = new RGBColor();
                ink.red = ink.green = ink.blue = 0;
                c.fillColor = ink;
                var p = range.paragraphAttributes;
                p.justification = item.right ? Justification.RIGHT : Justification.LEFT;
                p.hyphenation = false;
                p.leftIndent = p.rightIndent = p.firstLineIndent = p.spaceBefore = p.spaceAfter = 0;
                p.minimumWordSpacing = item.condition ? 100 : 80;
                p.maximumWordSpacing = 133;
                p.desiredWordSpacing = item.word;
                p.minimumLetterSpacing = 0;
                p.maximumLetterSpacing = item.right ? (item.condition ? 100 : 10) : 0;
                p.desiredLetterSpacing = item.letter;
                p.desiredGlyphScaling = 100;
                if (c.textFont.name !== item.font || Math.abs(p.desiredWordSpacing-item.word) > .001 ||
                    Math.abs(p.desiredLetterSpacing-item.letter) > .001) throw Error("Style " + item.id);
                var fits = t.lines.length === lines.length;
                for (var k = 0; fits && k < lines.length; k++)
                    fits = t.lines[k].contents.replace(/\r/g,"") === lines[k];
                if (!fits) log.writeln(item.id);
            }
            var options = new ExportForScreensOptionsPNG24();
            options.scaleType = ExportForScreensScaleType.SCALEBYRESOLUTION;
            options.scaleTypeValue = 300;
            options.antiAliasing = AntiAliasingMethod.TYPEOPTIMIZED;
            options.transparency = false;
            var selection = new ExportForScreensItemToExport();
            selection.document = false;
            selection.artboards = "1";
            app.redraw();
            doc.exportForScreens(Folder(job.folder), ExportForScreensType.SE_PNG24,
                options, selection, sheet.name+"-");
        } finally { doc.close(SaveOptions.DONOTSAVECHANGES); }
    }
}
