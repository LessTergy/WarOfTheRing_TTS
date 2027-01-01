"""Compare predictions to the approved inventory only after scoring."""
import hashlib
import json
from collections import Counter
from pathlib import Path

import numpy as np
from PIL import Image

from event_match import divider, layout, reference
from event_presets import PX, PRESETS, write


def report(folder, review, exports):
    def read(name):
        return json.loads((folder/name).read_text("utf8"))

    inputs, results, approved = read("input.json"), read("ranking.json"), read("approved.json")
    sheets = read("sheets.json")
    coords = {v["id"]: (s["name"], v["x"], v["y"], round(v["width"]/PX), round(v["height"]/PX))
              for s in sheets for v in s["items"]}
    cards, counts = {}, Counter()
    dest = folder/"report"
    dest.mkdir(exist_ok=True)
    for sheet in sheets:
        path, = (folder/"300ppi").glob(sheet["name"]+"-*.png")
        (dest/(sheet["name"]+".png")).write_bytes(path.read_bytes())
    for n, result in results.items():
        card = inputs[n]
        with Image.open(exports/f"{n}.png") as im:
            if im.size != (card["w"], card["h"]):
                raise ValueError(f"PNG size {n}")
            boundary = divider(np.asarray(im.convert("L")))
            (dest/f"a{n}.png").write_bytes((exports/f"{n}.png").read_bytes())
        Image.fromarray(reference(card, review/"tts"/f"{n}.png")).save(dest/f"t{n}.png")
        # Only the background divider is measured here. Never rescore from the approved PNG.
        grid = layout(card, result, boundary)
        blocks = []
        for b in result["blocks"]:
            i = b["index"]
            truth, target = approved[n][i], grid["frames"][i]
            if truth["role"] != b["role"] or truth["lines"] != card["blocks"][i]["lines"]:
                raise ValueError(f"Inventory mismatch {n}-{i}")
            names = [c["preset"] for c in b["options"]]
            place = names.index(truth["preset"])+1 if truth["preset"] in names else 0
            counts[place] += 1
            issues = []
            if not target.get("unresolved"):
                if max(abs(x-y) for x,y in zip(target["indents"], truth["indents"], strict=True)) > 3:
                    issues.append("обтекание")
                if abs(target["y"]-truth["box"][1]) > 2:
                    issues.append("высота")
            options = [dict(**c, crop=coords[f"{n}-{i}-{c['preset']}"]) for c in b["options"]]
            blocks.append(dict(index=i, role=b["role"], place=place, issues=issues,
                               approved=truth["preset"], box=truth["box"], proposed=target,
                               indents=truth["indents"], options=options))
        cards[n] = dict(title=" ".join(card["blocks"][0]["lines"]), blocks=blocks, divider=boundary,
                        warnings=grid["warnings"], changed=any(b["place"] != 1 for b in blocks))
    summary = dict(pages=len(cards), blocks=sum(counts.values()), places=dict(counts),
                   different=[n for n, c in cards.items() if c["changed"]],
                   geometry=[n for n, c in cards.items() if any(b["issues"] for b in c["blocks"])],
                   uncertain=[n for n, c in cards.items() if c["warnings"]])
    print(summary)
    write(folder/"evaluation.json", dict(summary=summary, cards=cards))
    template = Path(__file__).with_name("event_report.html").read_text("utf8")
    payload = json.dumps(dict(cards=cards, presets=PRESETS, summary=summary)).replace("<", "\\u003c")
    html = template.replace("/*DATA*/", payload)
    (dest/"index.html").write_text(html, "utf8")
    print(hashlib.sha256(html.encode()).hexdigest()[:12])
