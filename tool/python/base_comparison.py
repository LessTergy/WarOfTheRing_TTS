"""Build the offline EN base review from the native export and B4.1 TTS snapshot."""
import json
import shutil
from pathlib import Path
from PIL import Image, ImageChops

from atlas_cache import digest

ROOT = Path(__file__).resolve().parents[2]


def build(folder):
    out = folder / "review"
    source_hash = (out / "new/source.sha256").read_text().strip()
    if digest(folder / "BaseCandidate.ai") != source_hash:
        raise ValueError("Re-export the changed Illustrator file")
    markers = json.loads((folder / "issues.json").read_text())
    catalog = json.loads((ROOT / "mod/locales/cards/catalog.json").read_text("utf8"))
    snapshot = ROOT / "dist/card-sources" / catalog["snapshot"]
    index = json.loads((snapshot / "index.json").read_text("utf8"))
    work = ROOT / "dist/card-work" / catalog["snapshot"]
    cuts = {r["key"]: r for r in json.loads((work / "catalog/catalog.json").read_text("utf8"))["cards"]}
    (out / "tts").mkdir(exist_ok=True)
    records, groups = {}, {}
    for key, card in catalog["cards"].items():
        if card["file"] != "War of the Ring Second Edition.ai":
            continue
        n = card["page"]
        old = index["cards"][key]
        face = old["en"]
        if n in records or (old["file"], old["page"]) != (card["file"], n):
            raise ValueError(key)
        with Image.open(out / "new" / f"{n}.png") as image:
            w,h = image.size
            if w not in (792,793) or h not in (1418,1419) or any(abs(v-300) > .1 for v in image.info.get("dpi", (0,0))):
                raise ValueError(f"Incorrect export on {n}")
            image.verify()
        fields = {f["field"]: f.get("text",f.get("draft")) for f in card["fields"]}
        records[n] = dict(page=n, w=w, h=h, card=key.split("/")[-1], title=card["enName"],
                          combat=fields.get("combatTitle",""), ru=card["ru"]["title"],
                          ruCombat=card["ru"].get("combatTitle",""), slot=face["slot"],
                          deck=face["path"].split(".")[-2], marks=markers.get(str(n),[]))
        groups.setdefault(face["path"],[]).append((key,n,face["box"]))
    if sorted(records) != list(range(1,111)) or set(map(int,markers)) - records.keys():
        raise ValueError("Incomplete review")
    for path, group in groups.items():
        if digest(snapshot / path) != index["files"][path]["sha256"]:
            raise ValueError(path)
        with Image.open(snapshot / path) as atlas:
            for key, n, box in group:
                png = work / "en" / cuts[key]["path"]
                if digest(png) != catalog["cards"][key]["sha256"]:
                    raise ValueError(key)
                with Image.open(png) as old:
                    if old.size != (box[2]-box[0],box[3]-box[1]) or ImageChops.difference(
                            atlas.crop(box).convert("RGB"), old.convert("RGB")).getbbox():
                        raise ValueError(f"Wrong TTS crop: {key}")
                shutil.copyfile(png, out / "tts" / f"{n}.png")
    data = json.dumps([records[n] for n in sorted(records)], ensure_ascii=False).replace("<", "\\u003c")
    html = Path(__file__).with_suffix(".html").read_text("utf8").replace("/*DATA*/[]",data)
    (out / "index.html").write_text(html,"utf8")
    print(len(records), "verified pairs,",len(markers),"flagged cards")


if __name__ == "__main__":
    build(ROOT / "dist/b48")
