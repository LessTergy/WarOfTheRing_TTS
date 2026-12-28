// Called through COM by illustrator_export.py. Never save or close user documents.
function exportCardPngs(job) {
    var source = new File(job.source);
    for (var i = 0; i < app.documents.length; i++) {
        if (app.documents[i].name === decodeURI(source.name)) {
            throw Error("Close the open source before exporting: " + source.fsName);
        }
    }

    var doc = app.open(source);
    try {
        if (doc.artboards.length !== job.count) throw Error("Unexpected artboard count");
        var options = new ExportForScreensOptionsPNG24();
        options.scaleType = ExportForScreensScaleType.SCALEBYRESOLUTION;
        options.scaleTypeValue = 300;
        options.antiAliasing = AntiAliasingMethod.TYPEOPTIMIZED;
        options.transparency = false;
        for (var j = 0; j < job.pages.length; j++) {
            var number = job.pages[j];
            // Isolate each artboard, regardless of its translated or duplicate name.
            var folder = new Folder(job.output + "/" + number);
            if (!folder.create()) throw Error("Cannot create " + folder.fsName);
            var selection = new ExportForScreensItemToExport();
            selection.document = false;
            selection.artboards = String(number);
            doc.exportForScreens(folder, ExportForScreensType.SE_PNG24, options, selection, "card-");
        }
    } finally {
        doc.close(SaveOptions.DONOTSAVECHANGES);
    }
    return "OK";
}
