# /// script
# requires-python = ">=3.11"
# dependencies = ["pymongo==4.20.3"]
# ///
"""Interactive RU card publication from BuildCards.bat."""
import argparse
import http.client
import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

import bson

import publish_atlases as steam
from apply_atlases import ROOT, apply, compile_save


def build(edition):
    with TemporaryDirectory() as temp:
        save = compile_save(ROOT / "mod", Path(temp), "ru")
        command = ["uv", "run", "--script", "tool/python/build_atlases.py", "all", "--save", str(save)]
        if edition == "with-promos":
            command.append("--promos")
        subprocess.run(command, cwd=ROOT, check=True)


def review(edition):
    print(f"RU / {edition}. Закройте TTS и оставьте Steam запущенным.", flush=True)
    build(edition)
    preview = steam.run_batch(edition, False)
    remote, rows = preview
    changes = [r for r in rows if r["status"] == "changed"]
    if not changes:
        print("Все текстуры актуальны. Облако, профиль и реестр не изменены.")
        return
    print(f"RU / {edition}. Замен ссылок: {len(changes)}. Старые файлы останутся в Steam.")
    print("После проверки загрузки будут обновлены mod/locales/ru.json и mod/legacy-textures.json.")
    if input("Введите 1 и нажмите Enter для публикации. Любой другой ответ отменяет её: ").strip() != "1":
        print("Публикация отменена. Сохранена только локальная сборка карт.")
        return
    steam.run_batch(edition, True, preview=preview)
    print("Steam проверен. Применяю ссылки. При ошибке повторите тот же пункт меню.", flush=True)
    apply(edition, remote, True)
    print("Профиль RU и legacy обновлены. Проверьте git diff и зафиксируйте оба файла вместе.")
    print("Сохранение TTS не заменялось. Для обновления стола сохраните правки и выполните npm run compile -- --lang ru.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--edition", required=True, choices=["standard", "with-promos"])
    args = parser.parse_args()
    try:
        with steam.publication_lock():
            review(args.edition)
    except subprocess.CalledProcessError as error:
        sys.exit(error.returncode)
    except (OSError, EOFError, ValueError, RuntimeError, KeyError, bson.errors.BSONError,
            http.client.HTTPException) as error:
        sys.exit(str(error))
