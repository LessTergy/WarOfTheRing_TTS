// Run from Illustrator > File > Scripts > Other Script. Review the copy before saving.
(function () {
    var fixes = [
        {page: 27, pattern: /атаковать\s+их(\s+\(как\s+в\s+полевом\s+сражении,\s+так\s+и\s+штурмовать\))\./,
            change: "remove", result: /атаковать\s+их\./},
        {page: 22, pattern: /спутник(\s+)в\s+битве\./,
            change: "insert", result: /спутник\s+участвует\s+в\s+битве\./},
        {page: 83, pattern: /прин(\s+)осит\s+хотя\s+бы/,
            change: "remove", result: /приносит\s+хотя\s+бы/}
    ];

    function locate(doc, rule) {
        var box = doc.artboards[rule.page - 1].artboardRect;
        var found = null;
        for (var i = 0; i < doc.textFrames.length; i++) {
            var frame = doc.textFrames[i], b = frame.geometricBounds;
            var x = (b[0] + b[2]) / 2, y = (b[1] + b[3]) / 2;
            if (x < box[0] || x > box[2] || y > box[1] || y < box[3]) continue;
            var value = frame.contents, m = rule.pattern.exec(value);
            if (!m) continue;
            if (found || rule.pattern.test(value.slice(m.index + m[0].length))) {
                throw Error("Проверьте совпадения и блокировку на странице " + rule.page);
            }
            var start = m.index + m[0].indexOf(m[1]);
            if (start < m.index || frame.characters.length !== value.length) {
                throw Error("Проверьте символы на странице " + rule.page);
            }
            found = {frame: frame, start: start, count: m[1].length, rule: rule};
        }
        if (!found) throw Error("Нет исходной фразы на странице " + rule.page);
        return found;
    }

    function applyEdit(edit) {
        var frame = edit.frame;
        if (edit.rule.change === "insert") {
            frame.characters[edit.start].contents = " участвует" + frame.contents.charAt(edit.start);
        } else {
            for (var i = edit.start + edit.count - 1; i >= edit.start; i--) {
                frame.characters[i].remove();
            }
        }
        app.redraw();
        if (!edit.rule.result.test(frame.contents)) {
            throw Error("Проверьте исправление на странице " + edit.rule.page);
        }
    }

    try {
        var src = File.openDialog("Выберите War of the Ring Second Edition.ai", "*.ai");
        if (!src) return;
        if (decodeURI(src.name) !== "War of the Ring Second Edition.ai") throw Error("Нужен файл базовой игры.");
        var copy = new File(src.parent.fsName + "/War of the Ring Second Edition - corrected.ai");
        if (copy.exists || !src.copy(copy.fsName)) throw Error("Копия уже существует или недоступна для записи.");
        var doc = app.open(copy), edits = [];
        for (var i = 0; i < fixes.length; i++) edits.push(locate(doc, fixes[i]));
        var layer = edits[0].frame.layer, locked = layer.locked;
        try {
            if (locked) layer.locked = false;
            for (var j = 0; j < edits.length; j++) {
                if (!edits[j].frame.editable) throw Error("Заблокирован текст на странице " + edits[j].rule.page);
                applyEdit(edits[j]);
            }
        } finally {
            layer.locked = locked;
        }
        doc.artboards.setActiveArtboardIndex(21);
        app.redraw();
        alert("Проверьте области 22, 27, 83 и сохраните исправленную копию с совместимостью PDF.");
    } catch (e) {
        alert(String(e) + "\nИсходник не изменён. Открытую копию закройте без сохранения.");
    }
})();
