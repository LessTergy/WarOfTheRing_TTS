"""Shared Steamworks FileShare transport and durable local receipts."""
import ctypes as c
import json
import os
import time

import check_steam_cloud as steam
import plan_atlases as planner

DIRECTORY = planner.ROOT / "dist/atlas-publication"
CALL_COMPLETED = 703
FILE_SHARED = 1307


class Callback(c.Structure):
    _fields_ = [("user", c.c_int32), ("kind", c.c_int32), ("data", c.c_void_p), ("size", c.c_int32)]


class Completed(c.Structure):
    _fields_ = [("call", c.c_uint64), ("kind", c.c_int32), ("size", c.c_uint32)]


class Shared(c.Structure):
    _fields_ = [("result", c.c_int32), ("ugc", c.c_uint64), ("filename", c.c_char * 260)]


class Publisher(steam.Reader):
    def __init__(self, dll):
        super().__init__(dll)

        def bind(name, result, *args):
            return steam.bind_api(dll, name, result, *args)

        ptr, pipe = c.c_void_p, c.c_int32
        prefix = "ISteamRemoteStorage_"
        self.exists = bind(prefix + "FileExists", c.c_bool, ptr, c.c_char_p)
        self.write = bind(prefix + "FileWrite", c.c_bool, ptr, c.c_char_p, ptr, c.c_int32)
        self.share = bind(prefix + "FileShare", c.c_uint64, ptr, c.c_char_p)
        self.dispatch = bind("ManualDispatch_Init", None)
        self.get_pipe = bind("GetHSteamPipe", pipe)
        self.frame = bind("ManualDispatch_RunFrame", None, pipe)
        self.next_event = bind("ManualDispatch_GetNextCallback", c.c_bool, pipe, c.POINTER(Callback))
        self.release = bind("ManualDispatch_FreeLastCallback", None, pipe)
        self.result = bind("ManualDispatch_GetAPICallResult", c.c_bool, pipe, c.c_uint64,
                           ptr, c.c_int32, c.c_int32, c.POINTER(c.c_bool))

    def init(self):
        super().init()
        self.dispatch()

    def wait_share(self, pipe, call, filename):
        deadline = time.monotonic() + 180
        event = Callback()
        while time.monotonic() < deadline:
            self.frame(pipe)
            while self.next_event(pipe, c.byref(event)):
                try:
                    if event.kind != CALL_COMPLETED:
                        continue
                    if not event.data or event.size != c.sizeof(Completed):
                        raise RuntimeError("Unexpected Steam completion layout")
                    done = Completed.from_address(event.data)
                    if done.call != call:
                        continue
                    if done.kind != FILE_SHARED or done.size != c.sizeof(Shared):
                        raise RuntimeError(f"Unexpected FileShare callback {done.kind}/{done.size}")
                    shared, failed = Shared(), c.c_bool()
                    ok = self.result(pipe, call, c.byref(shared), done.size, FILE_SHARED, c.byref(failed))
                    if not ok or failed.value:
                        raise RuntimeError("Steam FileShare I/O failure")
                    if (shared.result != 1 or shared.ugc in (0, 2**64 - 1)
                            or shared.filename != filename):
                        raise RuntimeError(f"Invalid FileShare response (EResult {shared.result})")
                    return shared.ugc
                finally:
                    self.release(pipe)
            time.sleep(0.1)
        raise TimeoutError("FileShare result unknown. Automatic retry blocked")


def save(path, record):
    pending = path.with_suffix(".tmp")
    with pending.open("w", encoding="utf8") as stream:
        json.dump(record, stream, indent=2)
        stream.flush()
        os.fsync(stream.fileno())
    pending.replace(path)


def send(client, pipe, journal, expected, data):
    encoded = expected["storage"].encode()
    # Persist intent before the first side effect, even if the process dies inside Steam.
    record = dict(expected, status="pending")
    save(journal, record)
    if not client.write(client.handle, encoded, data, len(data)):
        raise RuntimeError("Steam FileWrite failed")
    call = client.share(client.handle, encoded)
    if not call:
        raise RuntimeError("Steam FileShare failed to start")
    record.update(status="sharing", call=str(call))
    save(journal, record)
    ugc = client.wait_share(pipe, call, encoded)
    record.update(status="shared", ugc=str(ugc))
    save(journal, record)
    return record
