"""Typeset the approved English base cards in points, with the original icons fixed."""
from functools import lru_cache
from itertools import combinations
from pathlib import Path
import re

from PIL import ImageFont

REGULAR = "BookAntiqua"
BOLD = "BookAntiqua-Bold"
ITALIC = "BookAntiqua-Italic"
TITLE = "TrajanPro3Bold"
LIGHT = "TrajanPro3Light"
FONTS = {REGULAR: "BKANT.TTF", BOLD: "bookantiqua_bold.ttf", ITALIC: "ANTQUAI.TTF",
         TITLE: "TrajanPro3Bold.ttf", LIGHT: "TrajanPro3Light.ttf"}


@lru_cache(None)
def font(name):
    folder = Path.home() / "AppData/Local/Microsoft/Windows/Fonts"
    return ImageFont.truetype(str(folder / FONTS[name]), 1000)


@lru_cache(None)
def advance(name, ch):
    return font(name).getlength(ch) / 1000


def styled(value, size):
    face = REGULAR
    for part in re.split(r"(\*\*?)", value):
        if part in ("*", "**"):
            face = (BOLD if part == "**" else ITALIC) if face == REGULAR else REGULAR
        else:
            for ch in part:
                yield ch, face, size
    if face != REGULAR:
        raise ValueError(value)


def width(chars, tracking=0):
    return sum((advance(name, ch) + tracking / 1000) * size for ch, name, size in chars)


def block(field, lines, x, y, w, leading, scale, tracking, align):
    chars = []
    for line in lines:
        if chars:
            chars.append(("\r", *chars[-1][1:]))
        chars.extend(line)
    runs = []
    for i, (_, name, size) in enumerate(chars):
        if not runs or runs[-1][1:] != [name, size]:
            runs.append([i, name, size])
    height = leading * (len(lines)-1) + max(c[2] for c in chars) * 1.4
    return dict(field=field, text="".join(c[0] for c in chars), runs=runs,
                x=x, y=round(y, 3), w=w, h=round(height, 3), leading=leading,
                scale=scale, tracking=tracking, align=align)


def heading(field, value, x, y, w, size, small, leading, align, max_lines, scale):
    face = LIGHT if field == "subtitle" else TITLE
    words = [[(c, face, size if i == 0 and c.isupper() else small)
              for i, c in enumerate(word)] for word in value.split()]
    space = (" ", face, small)
    lines = []
    for word in words:
        if not lines or width(lines[-1]+[space]+word)*scale/100 > w-2:
            lines.append(word.copy())
        else:
            lines[-1].extend([space]+word)
    if len(lines) > 1:
        # Keep whole words, choosing the narrowest balanced split.
        def join(group):
            return [c for word in group for c in word+[space]][:-1]
        def candidate(cuts):
            limits = (0, *cuts, len(words))
            return [join(words[i:j]) for i,j in zip(limits,limits[1:])]
        for count in range(1, min(max_lines,len(lines))+1):
            lines = min((candidate(cuts) for cuts in combinations(
                range(1,len(words)), count-1)), key=lambda group: max(map(width,group)))
            if max(map(width, lines)) * .81 <= w-1.6:
                break
    scale = min(scale, int(100*(w-1.6)/max(map(width, lines))))
    return block(field, lines, x, y, w, leading, scale, 0, align)


def margins(page, y, battle, character):
    if battle:
        return 0, 0
    if not character:
        return 0, 0
    # Guide ring, portrait and the column of character statistics.
    left = 0
    if 100 <= page <= 103 and 74 <= y <= 116:
        left = 28
    if page >= 108 and y < 72:
        left = 24
    right = 0
    if page != 107 and y < (191 if page in (104,105,108,109,110) else 142):
        right = 25
    if y > 271 and page not in (106,107):
        right = 34
    return left, right


def paragraph(page, field, chars, y, size, lead, scale, tracking, divider):
    battle = field == "combatEffect"
    char = page > 96
    lines, line = [], []
    words = []
    for c in chars:
        if c[0] == " ":
            words.append([])
        else:
            if not words:
                words.append([])
            words[-1].append(c)
    words = [word for word in words if word]
    for word in words:
        if line:
            space = (" ", *line[-1][1:])
            trial = line+[space]+word
            slash = any(c == "/" and face == BOLD for c,face,_ in trial)
            if width(trial,tracking)*scale/100 + (2.5 if slash else 0) > limit:
                lines.append(line)
                line = []
        if not line:
            top = y+len(lines)*lead
            left, right = margins(page, top, battle, char)
            if battle and top < divider+(32 if page>48 else 23):
                left = 27
            if battle and page in (83,84):
                left = max(left, 12)
            if not char and not battle and top > divider-24:
                left, right = 25, 16
            pad = (" ", *word[0][1:])
            if left and not battle:
                line = [pad]*int(left/(width([pad],tracking)*scale/100)+1)
            limit = 131 - right - (left if battle else 0)
        else:
            line.append(space)
        line.extend(word)
    if lines and len("".join(c[0] for c in line).strip().split()) == 1 and line[0][0] != " ":
        # Keep a short final word with the preceding word on the same line.
        prev = lines[-1]
        split = next((i for i in range(len(prev)-1, -1, -1) if prev[i][0] == " "), -1)
        if split > 0 and prev[split-1][0] != " ":
            tail = prev[split+1:] + [prev[split]] + line
            if width(tail,tracking)*scale/100 <= limit:
                lines[-1], line = prev[:split], tail
    lines.append(line)
    return block(field,lines,28.2,y,133.7,lead,scale,tracking,"right" if battle else "left")


def flow(page, fields, start, end, size, lead, scale, gap, divider=0):
    battle = fields[0][0] == "combatEffect"
    char = page > 96
    paragraphs = []
    for key, value in fields:
        part = []
        for c in styled(value+"\n",size):
            if c[0] == "\n":
                if part:
                    paragraphs.append((key,part))
                part = []
            else:
                part.append(c)
    for spacing, squeeze, distance in [(lead,scale,gap),(lead-.3,scale-2,gap*.75),
                                      (lead-.6,scale-4,gap*.55),(lead-.9,scale-6,gap*.4),
                                      (lead-1,scale-9,1.3),(lead-1,scale-12,1.2)]:
        y = start
        result = []
        for key, chars in paragraphs:
            if 100 <= page <= 103 and key != "body1":
                y = max(y,149)
            if page in (97,99) and key == "ability2":
                y = max(y,144.3)
            tracking = -5 if char else (-10 if battle else -14)
            item = paragraph(page,key,chars,y,size,round(spacing,2),squeeze,tracking,divider)
            result.append(item)
            y += item["text"].count("\r")*spacing+size+distance
        if y-distance <= end:
            break
    return result, round(y-distance-end,2)


def layout(page, values, divider):
    blocks, errors = [], []
    def add_flow(*args):
        items, extra = flow(page,*args)
        if extra > 0:
            errors.append((items[0]["field"],extra))
        blocks.extend(items)
    if page <= 96:
        title = heading("title",values["title"],55,28,80,11.8,9.5,11.8,"center",3,93)
        lines = title["text"].count("\r")+1
        title["y"] = {1:35,2:29.2,3:28.5}[lines]
        blocks.append(title)
        start = max(title["y"]+lines*11.8+6, 65 if page>48 else 55)
        end = 140 if page <= 4 else divider-7
        add_flow([("effect",values["effect"])],start,end,8.1,9.5,98,4,divider)
        combat = heading("combatTitle",values["combatTitle"],56,divider,106,11.6,9.5,
                         11.6,"right",2,84)
        blocks.append(combat)
        y = divider+14.6+combat["text"].count("\r")*11.6
        if page in (83,84):
            # Two printed diamonds mark the alternatives on Black Breath.
            intro, choices = values["combatEffect"].split(" one Free Peoples Leader ")
            first, second = choices.split(" Alternatively, ")
            add_flow([("combatEffect",intro)],y,divider+62,8.15,9.1,97,4,divider)
            add_flow([("combatEffect","one Free Peoples Leader "+first)],divider+64.63,
                     divider+83,8.15,9,97,3,divider)
            add_flow([("combatEffect","Alternatively, "+second)],divider+83.34,
                     divider+126,8.15,9,97,3,divider)
        else:
            add_flow([("combatEffect",values["combatEffect"])],y,304,8.15,9.1,97,4,divider)
    else:
        blocks.append(heading("title",values["title"],59.6,29,102,12.1,9.8,11,"left",1,86))
        subtitle_width = 92 if page >= 108 else 102
        blocks.append(heading("subtitle",values["subtitle"],59.6,41.5,subtitle_width,8.5,8.5,9,"left",1,85))
        size = {100:8.6,104:8.0,108:8.3,110:8.8}.get(page,9.3)
        add_flow(list(values.items())[2:],58.8,300,size,size+.95,96,7)
    for key,text in values.items():
        printed = " ".join(b["text"] for b in blocks if b["field"] == key)
        if printed.split() != text.replace("*","").split():
            raise ValueError((page,key))
    return blocks,errors
