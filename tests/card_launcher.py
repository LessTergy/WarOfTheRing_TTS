"""Exercise the actual Windows menu without running npm or accessing a drive."""
import os
import shutil
import subprocess
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory


@unittest.skipUnless(os.name == "nt", "Windows batch launcher")
class LauncherTests(unittest.TestCase):
    def setUp(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.cwd = Path(temp.name) / "Other folder"
        self.cwd.mkdir()
        project = Path(temp.name) / "Сборка карт"
        project.mkdir()
        self.launcher = project / "BuildCards.bat"
        shutil.copyfile(Path(__file__).resolve().parents[1] / self.launcher.name, self.launcher)
        self.log = project / "calls.txt"
        (project / "npm.cmd").write_text(
            "@echo off\necho %*>>calls.txt\nexit /b %TEST_STATUS%\n", encoding="ascii")

    def launch(self, keys, status=0):
        proc = subprocess.run(
            ["cmd.exe", "/d", "/c", "call", str(self.launcher)], cwd=self.cwd,
            input=keys.encode("ascii"), stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
            env={**os.environ, "TEST_STATUS": str(status), "PATH": os.environ["SystemRoot"] + r"\System32"},
            timeout=15)
        output = proc.stdout.decode("utf8", errors="replace")
        self.assertEqual(proc.returncode, status, output)
        return output

    def test_menu(self):
        for keys, args in [("1", "run atlases -- all"), ("2", "run atlases -- all --promos"),
                           ("3", "run cards:sync -- --dry-run"), ("41", "run cards:sync"),
                           ("5", "run cards:publish -- --edition with-promos"),
                           ("6", "run cards:publish -- --edition standard")]:
            with self.subTest(keys=keys):
                self.assertIn("Готово", self.launch(keys))
                self.assertEqual(self.log.read_text().splitlines(), [args])
                self.log.unlink()

    def test_cancel(self):
        for keys in ("0", "40"):
            self.launch(keys)
            self.assertFalse(self.log.exists())

    def test_exit_code(self):
        for keys in ("1", "2", "3", "41", "5", "6"):
            with self.subTest(keys=keys):
                self.assertIn("Код ошибки 17", self.launch(keys, 17))


if __name__ == "__main__":
    unittest.main()
