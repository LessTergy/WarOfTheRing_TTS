"""Publish the selected build to a mounted community folder, without pruning old files."""
import shutil
import unicodedata
from pathlib import Path
from tempfile import NamedTemporaryFile

from atlas_cache import digest
from card_png import community_path

DRIVE_ROOT = Path(r"G:\Мой диск\Война Кольца Карты")
CURRENT = "Актуальные"


def destination(root):
    if not root.is_dir():
        raise FileNotFoundError(f"Community folder unavailable, check the mounted drive: {root}")
    return root.resolve() / CURRENT


def name_key(name):
    return unicodedata.normalize("NFC", name).casefold()


def checksum(path):
    if path.is_symlink() or (path.exists() and not path.is_file()):
        raise FileExistsError(f"Expected a regular PNG: {path}")
    return digest(path) if path.is_file() else None


def existing_names(folder, root):
    if folder.resolve() != folder:
        raise ValueError(f"Redirected community directory: {folder}")
    for parent in (folder, *folder.parents):
        if parent == root:
            break
        if parent.is_symlink() or (parent.exists() and not parent.is_dir()):
            raise FileExistsError(f"Expected a community directory: {parent}")
    names = {}
    if folder.is_dir():
        for item in folder.iterdir():
            key = name_key(item.name)
            if key in names:
                raise FileExistsError(f"Ambiguous community filenames in {folder}: {item.name}")
            names[key] = item.name
    return names


def install(source, target, expected, previous):
    target.parent.mkdir(parents=True, exist_ok=True)
    with NamedTemporaryFile(dir=target.parent, suffix=".tmp", delete=False) as stream:
        temp = Path(stream.name)
    try:
        shutil.copyfile(source, temp)
        if digest(temp) != expected:
            raise OSError(f"Copy verification failed: {target}")
        if checksum(target) != previous:
            raise FileExistsError(f"Destination changed during sync: {target}")
        temp.replace(target)
        if digest(target) != expected:
            raise OSError(f"PNG verification failed: {target}")
    finally:
        temp.unlink(missing_ok=True)


def sync_community(cards, paths, root, dry_run=False):
    """Preflight the whole selection before replacing any individual PNG."""
    dest = destination(root)
    folders = {}
    seen = set()
    changes = []
    for path in sorted(paths):
        relative = community_path(path)
        if relative.is_absolute() or ".." in relative.parts or relative.suffix != ".png":
            raise ValueError(f"Invalid community path: {relative}")
        key = name_key(relative.as_posix())
        if key in seen:
            raise FileExistsError(f"Duplicate community PNG: {relative}")
        seen.add(key)
        folder = dest / relative.parent
        if folder not in folders:
            folders[folder] = existing_names(folder, dest.parent)
        existing = folders[folder].get(name_key(relative.name))
        if existing and existing != relative.name:
            raise FileExistsError(f"Conflicting PNG names: {existing} / {relative.name}")
        source, target = cards / path, dest / relative
        expected, previous = digest(source), checksum(target)
        if expected != previous:
            changes.append((source, target, expected, previous))

    for source, target, expected, previous in changes:
        if dry_run:
            print("ADD" if previous is None else "UPDATE", target.relative_to(dest))
        else:
            install(source, target, expected, previous)
    added = sum(previous is None for *_, previous in changes)
    print(f"{'Preview' if dry_run else 'Verified'} {dest}: {added} new, "
          f"{len(changes) - added} updated, {len(seen) - len(changes)} unchanged")
