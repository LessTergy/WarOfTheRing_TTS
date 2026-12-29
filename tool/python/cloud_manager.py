"""Windows adapter for the English TTS Assets / Cloud tree and the native Open dialog."""
import asyncio
import re
import time
from dataclasses import dataclass

from PIL import ImageGrab


@dataclass(frozen=True)
class Label:
    text: str
    x: int
    y: int
    width: int


async def labels(image):
    from winrt.windows.globalization import Language
    from winrt.windows.graphics.imaging import BitmapPixelFormat, SoftwareBitmap
    from winrt.windows.media.ocr import OcrEngine
    from winrt.windows.storage.streams import DataWriter

    engine = OcrEngine.try_create_from_language(Language("en-US"))
    if not engine:
        raise RuntimeError("Install English OCR in Windows language settings")
    writer = DataWriter()
    writer.write_bytes(image.convert("RGBA").tobytes("raw", "BGRA"))
    bitmap = SoftwareBitmap.create_copy_from_buffer(writer.detach_buffer(), BitmapPixelFormat.BGRA8, *image.size)
    result = await engine.recognize_async(bitmap)
    rows = []
    for line in result.lines:
        first, last = line.words[0].bounding_rect, line.words[-1].bounding_rect
        rows.append(Label("".join(w.text for w in line.words), round(first.x),
                          round(first.y + first.height / 2), round(last.x + last.width - first.x)))
    return sorted(rows, key=lambda r: r.y)


def unique(items, name):
    if len(items) != 1:
        raise RuntimeError(f"Expected exactly one {name}, found {len(items)}")
    return items[0]


def orange(image, x, y):
    if not (0 <= x < image.width and 0 <= y < image.height):
        return False
    r, g, b = image.getpixel((x, y))[:3]
    return r > 150 and r > g > b and b < 80


def selected(image, x, y, scale):
    # Check both horizontal edges of the selected row, with the pointer off the tree.
    return all(any(orange(image, x, y + round(sign * offset * scale)) for offset in range(24, 42))
               for sign in (-1, 1))


def next_action(image, rows, folder):
    """Derive one action from a fresh frame. Never select a global match for 'Cards'."""
    parts = folder.strip("/").split("/")
    if parts[:2] != ["WarOfTheRing_RU", "Cards"] or parts[2:] not in ([], ["Warriors DLC"]):
        raise ValueError(f"Unsupported RU destination: {folder}")
    ru = unique([r for r in rows if r.text == parts[0]], parts[0])
    scale = ru.width / 298
    node = ru
    for label in parts[1:]:
        # A child must be indented and belong to this parent. A sibling ends its subtree.
        children = []
        for r in rows:
            dx = (r.x - node.x) / scale
            if r.y <= node.y + 35 * scale or dx > 160 or dx < -140:
                continue
            if dx < 15:
                break
            if dx < 52:
                children.append(r)
        if not children:
            x = node.x - round(97 * scale)
            if not any(orange(image, x + i, node.y + j)
                       for i in range(-8, 9) for j in range(-5, 6)):
                raise RuntimeError(f"No expand control for {node.text}")
            return "expand", (x, node.y)
        node = unique([r for r in children if r.text == label.replace(" ", "")], label)

    if not selected(image, ru.x - round(130 * scale), node.y, scale):
        return "select", (node.x + node.width // 2, node.y)
    button = unique([r for r in rows if re.fullmatch(r"UploadFile[.…]*", r.text)], "Upload File")
    cloud = unique([r for r in rows if r.text == "Cloud" and r.y < ru.y], "Cloud")
    if not selected(image, cloud.x, cloud.y, scale) or not button.y < cloud.y:
        raise RuntimeError("Cloud view is not selected")
    return "upload", (button.x + button.width // 2, button.y)


class CloudManager:
    def __init__(self):
        import ctypes
        import win32gui as gui
        import win32process
        import win32api

        ctypes.windll.user32.SetProcessDPIAware()
        self.gui, self.api = gui, win32api
        self.pid = lambda hwnd: win32process.GetWindowThreadProcessId(hwnd)[1]
        windows = []

        def collect(hwnd, _):
            if (gui.IsWindowVisible(hwnd) and gui.GetClassName(hwnd) == "UnityWndClass"
                    and gui.GetWindowText(hwnd) == "Tabletop Simulator"):
                windows.append(hwnd)
            return True

        gui.EnumWindows(collect, None)
        self.window = unique(windows, "Tabletop Simulator window")
        self.process = self.pid(self.window)

    def foreground(self):
        if self.gui.GetForegroundWindow() != self.window or self.pid(self.window) != self.process:
            raise RuntimeError("TTS lost focus")
        x, y = self.gui.ClientToScreen(self.window, (0, 0))
        _, _, w, h = self.gui.GetClientRect(self.window)
        return x, y, x + w, y + h

    def open_dialog(self, folder):
        print(f"Switch to TTS → Assets → Cloud within 30 seconds: {folder}", flush=True)
        deadline = time.monotonic() + 30
        while self.gui.GetForegroundWindow() != self.window and time.monotonic() < deadline:
            time.sleep(.2)
        seen = set()
        for _ in range(5):
            rect = self.foreground()
            self.api.SetCursorPos((rect[0] + 8, rect[1] + 8))
            time.sleep(.6)
            image = ImageGrab.grab(rect, all_screens=True)
            rows = asyncio.run(labels(image))
            unique([r for r in rows if r.text == "Assets"], "Assets")
            cloud = unique([r for r in rows if r.text == "Cloud"], "Cloud")
            if not selected(image, cloud.x, cloud.y, cloud.width / 89):
                raise RuntimeError("Select Cloud in Assets")
            action, point = next_action(image, rows, folder)
            if (action, point) in seen or rect != self.foreground():
                raise RuntimeError("Cloud Manager did not reach the requested folder")
            seen.add((action, point))
            pos = rect[0] + point[0], rect[1] + point[1]
            self.api.SetCursorPos(pos)
            time.sleep(.15)
            if (self.gui.WindowFromPoint(pos) != self.window or rect != self.foreground()
                    or self.api.GetCursorPos() != pos):
                raise RuntimeError("Unexpected window over Cloud Manager")
            self.api.mouse_event(2, 0, 0)
            self.api.mouse_event(4, 0, 0)
            if action == "upload":
                return
        raise RuntimeError("Could not verify Cloud folder")

    def submit(self, folder, path, before_send):
        self.open_dialog(folder)
        gui = self.gui
        deadline = time.monotonic() + 10
        while time.monotonic() < deadline:
            dialog = gui.GetForegroundWindow()
            if dialog and dialog != self.window:
                break
            time.sleep(.1)
        if not dialog or self.pid(dialog) != self.process or gui.GetClassName(dialog) != "#32770":
            raise RuntimeError("Expected a native TTS file picker")
        edits = []

        def collect(hwnd, _):
            if gui.GetClassName(hwnd) == "Edit" and gui.IsWindowVisible(hwnd):
                # Explorer can nest the file name combo (cmb13) inside a DirectUI host.
                parent = gui.GetParent(hwnd)
                while parent and parent != dialog:
                    if gui.GetDlgCtrlID(parent) == 1148:
                        edits.append(hwnd)
                        break
                    parent = gui.GetParent(parent)
            return True

        gui.EnumChildWindows(dialog, collect, None)
        edit = unique(edits, "file name field")
        button = gui.GetDlgItem(dialog, 1)
        if gui.GetDlgItemText(dialog, 1).replace("&", "") not in ("Open", "Открыть"):
            raise RuntimeError("Cannot identify the Open dialog controls")
        gui.SendMessage(edit, 12, 0, str(path))  # WM_SETTEXT

        def check_dialog():
            text = gui.GetDlgItemText(gui.GetParent(edit), gui.GetDlgCtrlID(edit))
            if gui.GetForegroundWindow() != dialog or text != str(path) or not gui.IsWindowEnabled(button):
                raise RuntimeError("Could not verify the exact file path")

        check_dialog()
        before_send()
        check_dialog()
        gui.PostMessage(button, 245, 0, 0)  # BM_CLICK only on the verified Open button
