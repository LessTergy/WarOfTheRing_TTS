"""Compile each edition in isolation and run the scenarios with Lua 5.2."""
import json
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory

from lupa.lua52 import LuaRuntime


def run(language, output):
    print(f"[{language}] compiling", flush=True)
    subprocess.run([
        "node", "-r", "ts-node/register", "tool/main.ts", "compile",
        "mod/src/WarOfTheRing.json", str(output), "--lang", language,
    ], check=True)
    save = json.loads((output.parent / language / output.name).read_text(encoding="utf-8-sig"))
    lua = LuaRuntime()
    suite = Path(__file__).with_suffix(".lua").read_text(encoding="utf-8")
    return lua.execute(suite, name="@tests/rules.lua")(lua.table_from(save, recursive=True), language)


if __name__ == "__main__":
    with TemporaryDirectory(prefix="wotr-rules-") as directory:
        output = Path(directory) / "WarOfTheRing.json"
        failures = sum(run(language, output) for language in ("en", "ru"))
        if failures:
            raise SystemExit(f"{failures} failed scenarios")
