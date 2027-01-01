"""Rank 300 ppi Illustrator samples against aligned TTS scans."""
import json
from collections import defaultdict


import cv2
import numpy as np
from PIL import Image

from event_presets import PX, PRESETS, sheets, write


def reference(card, file):
    left, top, right, bottom, w, h = card["edges"]
    with Image.open(file) as im:
        if im.size != (w, h):
            raise ValueError(f"TTS dimensions: {file}")
        im = im.convert("L").crop((left, top, w-right, h-bottom))
        canvas = Image.new("L", (card["w"], card["h"]), 255)
        canvas.paste(im.resize((card["w"]-59, card["h"]-59)), (29, 29))
        return np.asarray(canvas)


def divider(image):
    # A thin horizontal rule spans the card, unlike letters and shield edges.
    profile = image[640:980, 220:660].astype("float32")
    contrast = np.percentile((profile[:-12]+profile[12:])/2-profile[6:-6], 25, axis=1)
    if contrast.max() < 15:
        raise ValueError("No clear divider")
    return int(646+contrast.argmax())


def samples(folder):
    rejected = set((folder/"overflow.txt").read_text().split())
    result = defaultdict(list)
    for sheet in json.loads((folder/"sheets.json").read_text("utf8")):
        path, = (folder/"300ppi").glob(sheet["name"]+"-*.png")
        with Image.open(path) as im:
            if im.size != (sheet["width"], sheet["height"]):
                raise ValueError(path)
            gray = np.asarray(im.convert("L"))
        for item in sheet["items"]:
            if item["id"] in rejected:
                continue
            n, idx, name = item["id"].split("-")
            x, y = item["x"], item["y"]
            width = round(item["width"]/PX)
            lines = []
            for j in range(len(item["lines"])):
                top = y+round(j*item["lead"]/PX)
                bottom = y+round((j+1)*item["lead"]/PX)
                ink = 255-gray[top:bottom, x:x+width]
                bx, by, bw, bh = cv2.boundingRect((ink>100).astype("uint8"))
                if not bw:
                    raise ValueError("Empty sample "+item["id"])
                lines.append((bx, top-y+by, ink[by:by+bh, bx:bx+bw].copy()))
            result[n, int(idx)].append((name, lines))
    return result


def score(ink, lines, right, expected, boundary, radius):
    # Locate the first line freely, then penalize drift from the tested baseline grid.
    offsets, indents, scores = [], [], []
    for dx, dy, pattern in lines:
        h, w = pattern.shape
        y = round((expected if not offsets else offsets[0])+dy)
        delta = radius if not offsets else 8
        x = (122 if right else 117)+dx
        shield = not right and y+h > boundary-110
        x0, y0 = max(90, x-16), max(0, y-delta)
        region = ink[y0:y+h+delta, x0:min(694, x+w+(125 if shield else 16))]
        if region.shape[0] < h or region.shape[1] < w:
            return None
        values = cv2.matchTemplate(region, pattern, cv2.TM_CCORR_NORMED)
        _, match, _, (u, v) = cv2.minMaxLoc(values)
        shift = u+x0-x
        indent = shift if shield and shift > 20 else 0
        if indent+dx+w > 558 and not right:
            return None
        indents.append(round(indent*PX, 2))
        offsets.append(y0+v-dy)
        scores.append(match)
    origin = float(np.median(offsets))
    baseline_error = float(np.mean(np.abs(np.array(offsets)-origin)))
    quality = np.mean(scores)-.012*baseline_error
    return dict(score=round(float(quality), 5), y=round(origin*PX, 3), indents=indents,
                weakest=round(min(scores), 4), drift=round(baseline_error, 2))


def rank(inputs, rendered, review):
    proposals = {}
    for n, card in inputs.items():
        gray = reference(card, review/"tts"/f"{n}.png")
        boundary = divider(gray)
        ink = np.clip((115-gray.astype("int16"))*3, 0, 255).astype("uint8")
        blocks = []
        for i, block in enumerate(card["blocks"]):
            role = block["role"]
            if role in ("title", "battleTitle"):
                right = role == "battleTitle"
                expected = boundary+86+50*(len(block["lines"])-1) if right else 281
                radius = 65 if not right and len(block["lines"]) == 3 else 24
                continue
            choices = []
            for name, lines in rendered[n, i]:
                fit = score(ink, lines, right, expected, boundary, radius)
                if fit:
                    choices.append(dict(preset=name, **fit))
            # The 7.5 pt fallback may only win if every larger preset failed.
            choices.sort(key=lambda c: (c["preset"] == "last", -c["score"]))
            blocks.append(dict(index=i, role=role, options=choices))
            if choices:
                best = choices[0]
                lead = PRESETS[best["preset"]][1]
                expected = (best["y"]+len(block["lines"])*lead+3)/PX
                radius = 18
            else:
                expected += len(block["lines"])*40+12
                radius = 32
        proposals[n] = dict(divider=boundary, blocks=blocks)
    return proposals


def layout(card, page, boundary):
    """Snap estimates to the base edition grid. Never move a shield or a title."""
    frames, warnings = [], []
    ranked = {b["index"]: b["options"] for b in page["blocks"]}
    y = 0
    for i, block in enumerate(card["blocks"]):
        role, count = block["role"], len(block["lines"])
        if role in ("title", "battleTitle"):
            frames.append(dict(index=i, fixed=True))
            if role == "battleTitle":
                title_top = (boundary+20)*PX
                y = title_top + (count-1)*12
            continue
        options = ranked[i]
        if not options:
            warnings.append(f"{i}: нет подходящих вариантов")
            frames.append(dict(index=i, unresolved=True))
            continue
        best = options[0]
        size, lead, word, letter = PRESETS[best["preset"]]
        battle = role.startswith("battle")
        if i == 1:
            y = 67.2 if lead < 9.9 else 67.44
            if len(card["blocks"][0]["lines"]) == 3 and best["y"] > 73:
                y += 12
        elif card["blocks"][i-1]["role"] == "battleTitle":
            y += 14.16 if lead < 10 else 15.785
        if best["score"] < .6 or best["weakest"] < .35 or (
                len(options) > 1 and best["score"]-options[1]["score"] < .05):
            warnings.append(f"{i}: проверить сходство")
        if not battle and y+count*lead > boundary*PX:
            warnings.append(f"{i}: пересечение разделителя")
        # Deck numbering begins below the 315 pt safe edge. The shield is at left.
        if battle and y+count*lead > 315:
            warnings.append(f"{i}: проверить нижнее поле")
        if any(best["indents"]) and abs(best["y"]-y) > 1:
            warnings.append(f"{i}: проверить обтекание на фактической высоте")
        frames.append(dict(index=i, preset=best["preset"], size=size, leading=lead, word=word,
                           letter=letter, x=29.28 if battle else 28.08, width=132 if battle else 133.92,
                           y=round(y, 4), indents=best["indents"]))
        y += count*lead + (2.88 if lead < 9.9 else 2.8532 if battle else 3)
    return dict(frames=frames, warnings=warnings)


def predict(folder, review):
    inputs = json.loads((folder/"input.json").read_text("utf8"))
    if sheets(inputs) != json.loads((folder/"sheets.json").read_text("utf8")):
        raise ValueError("Inputs or presets changed. Render again.")
    results = rank(inputs, samples(folder), review)
    for n, result in results.items():
        result.update(layout(inputs[n], result, inputs[n].get("divider", result["divider"])))
    write(folder/"ranking.json", results)
    print(len(results), "cards ranked")
