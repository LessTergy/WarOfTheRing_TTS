# /// script
# requires-python = ">=3.11"
# dependencies = ["pymongo==4.20.3"]
# ///
"""Read TTS Steam Cloud through Valve's Windows x64 client and compare against B2.1."""
import argparse
import ctypes as c
import hashlib
import os
import subprocess
import sys
from contextlib import chdir, contextmanager
from pathlib import Path
from tempfile import TemporaryDirectory

import bson

import plan_atlases as planner

APP_ID = 286160
PLUGIN = "Tabletop Simulator_Data/Plugins/x86_64/steam_api64.dll"


def load_client(game):
    if sys.platform != "win32" or c.sizeof(c.c_void_p) != 8:
        raise RuntimeError("Requires 64-bit Windows Python")
    dll = (game / PLUGIN).resolve(strict=True)
    check = """
    $ErrorActionPreference = 'Stop'
    if (Get-Process -Name 'Tabletop Simulator' -ErrorAction SilentlyContinue) { throw 'Close TTS first' }
    if (!(Get-Process -Name steam -ErrorAction SilentlyContinue)) { throw 'Start Steam first' }
    Import-Module "$PSHOME/Modules/Microsoft.PowerShell.Security/Microsoft.PowerShell.Security.psd1"
    $sig = Get-AuthenticodeSignature -LiteralPath $env:WOTR_STEAM_DLL
    if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notlike 'CN=Valve Corp.,*') {
        throw 'Expected a valid Valve Corp. signature'
    }
    """
    shell = Path(os.environ["SystemRoot"]) / "System32/WindowsPowerShell/v1.0/powershell.exe"
    result = subprocess.run([shell, "-NoProfile", "-NonInteractive", "-Command", check],
                            env={**os.environ, "WOTR_STEAM_DLL": str(dll)})
    if result.returncode:
        raise RuntimeError("Steamworks prerequisites failed")
    return c.CDLL(str(dll))


def bind_api(dll, name, result, *args):
    fn = getattr(dll, "SteamAPI_" + name)
    fn.restype, fn.argtypes = result, args
    return fn


class Reader:
    """Flat API declarations for the interfaces shipped with the current TTS build."""

    def __init__(self, dll):
        def bind(name, result, *args):
            return bind_api(dll, name, result, *args)

        ptr = c.c_void_p
        self.init_flat = bind("InitFlat", c.c_int, c.c_char_p)
        self.shutdown = bind("Shutdown", None)
        self.utils = bind("SteamUtils_v010", ptr)
        self.app_id = bind("ISteamUtils_GetAppID", c.c_uint32, ptr)
        self.user = bind("SteamUser_v023", ptr)
        self.logged_on = bind("ISteamUser_BLoggedOn", c.c_bool, ptr)
        self.steam_id = bind("ISteamUser_GetSteamID", c.c_uint64, ptr)
        self.storage = bind("SteamRemoteStorage_v016", ptr)

        def storage(name, result, *args):
            return bind("ISteamRemoteStorage_" + name, result, ptr, *args)

        self.account_enabled = storage("IsCloudEnabledForAccount", c.c_bool)
        self.app_enabled = storage("IsCloudEnabledForApp", c.c_bool)
        self.quota = storage("GetQuota", c.c_bool, c.POINTER(c.c_uint64), c.POINTER(c.c_uint64))
        self.count = storage("GetFileCount", c.c_int32)
        self.entry = storage("GetFileNameAndSize", c.c_char_p, c.c_int32, c.POINTER(c.c_int32))
        self.persisted = storage("FilePersisted", c.c_bool, c.c_char_p)
        self.file_read = storage("FileRead", c.c_int32, c.c_char_p, ptr, c.c_int32)

    def init(self):
        error = c.create_string_buffer(1024)  # SteamErrMsg
        code = self.init_flat(error)
        if code:
            raise RuntimeError(f"SteamAPI_InitFlat ({code}): {error.value.decode('utf8', 'replace')}")

    def connect(self):
        utils = self.utils()
        if not utils or self.app_id(utils) != APP_ID:
            raise RuntimeError("Unexpected Steam AppID")
        user = self.user()
        if not user or not self.logged_on(user):
            raise RuntimeError("Steam account is offline")
        account = self.steam_id(user) & 0xFFFFFFFF
        self.handle = self.storage()
        if not account or not self.handle:
            raise RuntimeError("Missing Steam account or Remote Storage interface")
        if not self.account_enabled(self.handle) or not self.app_enabled(self.handle):
            raise RuntimeError("Steam Cloud disabled for account or TTS")
        return account

    def show_quota(self):
        total, free = c.c_uint64(), c.c_uint64()
        if not self.quota(self.handle, c.byref(total), c.byref(free)) or free.value > total.value:
            raise RuntimeError("Invalid Steam Cloud quota")
        print(f"AppID {APP_ID}, Steam Cloud enabled, {free.value:,} / {total.value:,} bytes available")
        return free.value

    def inventory(self):
        files = {}
        count = self.count(self.handle)
        if count <= 0:
            raise RuntimeError("No Steam Cloud files")
        for index in range(count):
            size = c.c_int32()
            name = self.entry(self.handle, index, c.byref(size))
            if not name or size.value < 0 or name in files:
                raise RuntimeError("Invalid or duplicate Steam Cloud entry")
            files[name] = size.value
        return files

    def read_hash(self, name, size):
        if not 0 < size <= 100 * 1024 * 1024:
            raise ValueError(f"Unexpected size for {name}")
        encoded = name.encode("utf8")
        if not self.persisted(self.handle, encoded):
            raise RuntimeError(f"Not persisted in Steam Cloud: {name}")
        data = c.create_string_buffer(size)
        if self.file_read(self.handle, encoded, data, size) != size:
            raise RuntimeError(f"Incomplete Steam read: {name}")
        return hashlib.sha256(data).hexdigest()


def compare(reader, remote, urls):
    reader.show_quota()
    sizes = reader.inventory()

    def verify(name, expected):
        size = sizes.get(name.encode("utf8"))
        if size is None or reader.read_hash(name, size) != expected:
            raise RuntimeError(f"Missing file or different SHA-256: {name}")

    metadata = {name: planner.file_hash(remote / name) for name in ("CloudInfo.bson", "CloudFolder.bson")}
    for name, checksum in metadata.items():
        verify(name, checksum)
    folders, items = planner.inventory(remote)
    print(f"Both BSON files match: {len(folders)} folders, {len(items)} assets")
    listed = {name.encode("utf8") for name in items}
    extra = sizes.keys() - listed - {name.encode("utf8") for name in metadata}
    print(f"{len(sizes)} Steam files: {len(listed & sizes.keys())} indexed, {len(metadata)} metadata, "
          f"{len(extra)} other. Missing indexed files: {len(listed - sizes.keys())}")
    for key, url in urls.items():
        row = dict(url=url, folder=None)
        expected, _ = planner.current_hash(remote, items, folders, row, [])
        name = next(n for n, item in items.items() if item["URL"] == url)
        verify(name, expected)
        print(key, row["folder"], "SHA-256 OK")
    for name, checksum in metadata.items():
        if planner.file_hash(remote / name) != checksum:
            raise RuntimeError(f"Metadata changed during check: {name}")
        verify(name, checksum)
    if reader.inventory() != sizes:
        raise RuntimeError("Steam file list changed during check")
    print(f"Verified {len(urls)} RU atlases via ISteamRemoteStorage")
    return sizes, metadata


@contextmanager
def session(reader, steam):
    # A standalone development process needs an AppID hint in its working directory.
    with TemporaryDirectory() as temp, chdir(temp):
        Path("steam_appid.txt").write_text(str(APP_ID), encoding="ascii")
        reader.init()
        try:
            account = reader.connect()
            remote = steam / "userdata" / str(account) / str(APP_ID) / "remote"
            yield remote
        finally:
            reader.shutdown()


def probe(reader, steam, urls):
    with session(reader, steam) as remote:
        return remote, *compare(reader, remote, urls)


def installation(game_dir=None):
    import winreg
    with winreg.OpenKey(winreg.HKEY_CURRENT_USER, r"Software\Valve\Steam") as key:
        steam = Path(winreg.QueryValueEx(key, "SteamPath")[0])
    game = game_dir or steam / "steamapps/common/Tabletop Simulator"
    return steam, game


def snapshot(game_dir=None):
    steam, game = installation(game_dir)
    urls = planner.select(planner.read(planner.ROOT / "mod/locales/ru.json"), ["all"])
    return probe(Reader(load_client(game)), steam, urls)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--game-dir", type=Path, help="TTS installation in another Steam library")
    try:
        snapshot(parser.parse_args().game_dir)
    except (OSError, ValueError, RuntimeError, AttributeError, bson.errors.InvalidBSON) as error:
        sys.exit(str(error))
