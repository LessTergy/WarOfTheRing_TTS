"""Run in the Python environment of tool/python/illustrator_checks.py."""
import sys
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch

from PIL import Image
from pypdf import PdfWriter
from pypdf.generic import DictionaryObject, NameObject

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tool/python"))
import illustrator_checks as checks


class IllustratorChecks(unittest.TestCase):
    def test_font_in_nested_form_on_second_page(self):
        pdf = PdfWriter()
        pdf.add_blank_page(100, 100)
        page = pdf.add_blank_page(100, 100)
        font = DictionaryObject({NameObject("/BaseFont"): NameObject("/ABCDEF+TrajanPro3Light")})
        form = DictionaryObject({
            NameObject("/Subtype"): NameObject("/Form"),
            NameObject("/Resources"): DictionaryObject({
                NameObject("/Font"): DictionaryObject({NameObject("/F1"): font})
            })
        })
        page["/Resources"][NameObject("/XObject")] = DictionaryObject({NameObject("/X1"): form})
        with TemporaryDirectory() as folder:
            path = Path(folder) / "sample.ai"
            pdf.write(path)
            self.assertEqual(checks.required_fonts(path), {"TrajanPro3Light"})
            with patch.object(checks, "illustrator_fonts", return_value={"TrajanPro3Bold"}):
                self.assertFalse(checks.check_fonts([path]))
            with patch.object(checks, "illustrator_fonts", return_value={"TrajanPro3Light"}):
                self.assertTrue(checks.check_fonts([path]))

    def test_empty_inventory_cannot_pass(self):
        with TemporaryDirectory() as folder:
            path = Path(folder) / "empty.ai"
            pdf = PdfWriter()
            pdf.add_blank_page(100, 100)
            pdf.write(path)
            with self.assertRaises(ValueError):
                checks.required_fonts(path)

    def test_single_pixel_outside_allowed_area(self):
        a = Image.new("RGB", (200, 100))
        b = a.copy()
        allowed = checks.regions(["2:10,10,20,20"], 2)
        b.putpixel((39, 19), (1, 0, 0))
        self.assertIsNone(checks.unexpected(a, b, allowed[2]))
        self.assertIsNotNone(checks.unexpected(a, b, allowed[1]))
        b.putpixel((40, 19), (0, 0, 1))
        self.assertEqual(checks.unexpected(a, b, allowed[2]), (40, 19, 41, 20))

    def test_invalid_regions(self):
        for spec in ["0:0,0,20,20", "2:0,0,20,20", "1:30,0,20,20", "1:0,0,101,20"]:
            with self.assertRaises(ValueError):
                checks.regions([spec], 1)


if __name__ == "__main__":
    unittest.main()
