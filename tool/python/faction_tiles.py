"""Stable RU profile keys for the two faces of each WoME tile."""

TILES = {
    "Мертвецы Дунхарга": "theDeadMenOfDunharrow",
    "Орлы Мглистых гор": "theEaglesOfTheMistyMountains",
    "Энты Фангорна": "theEntsOfFangorn",
    "Пираты Умбара": "theCorsairsOfUmbar",
    "Горцы Дунланда": "theHillmenOfDunland",
    "Выводок Шелоб": "theBroodsOfShelob",
}
FIELDS = {"Верх": "ImageURL", "Низ": "ImageSecondaryURL"}
TILE_KEYS = {f"{tile}.{field}" for tile in TILES.values() for field in FIELDS.values()}


def tile_sources(paths):
    sources = {}
    for path in paths:
        _, _, title_side = path.stem.split("_", 2)
        title, side = title_side.rsplit("_", 1)
        key = TILES[title.replace("_", " ")] + "." + FIELDS[side]
        if key in sources:
            raise ValueError(f"Duplicate tile face: {key}")
        sources[key] = path
    if sources.keys() != TILE_KEYS:
        raise ValueError("Incomplete faction tiles")
    return sources
