"""Verified text fixes for the PDF export of the Russian base game."""
from hashlib import sha256
from io import BytesIO

import pypdfium2 as pdf

BASE = "War of the Ring Second Edition.ai"
# The embedded CID font and relative text positions are specific to these streams.
CHECKS = {
    27: ("ef5cb4d34ff20916ff6c9bb524e656a26af2e109648a1f89ce7c8c94c477b68e",
         "или атаковать их.", "как в полевом сражении"),
    22: ("d07f85b65e10978b7ec96deab7d0d05e7a93e42a90c90ed0e19b1322bc57dec9",
         "или спутник участвует в битве.", "спутник в битве."),
    83: ("0e4b6d8a65190d1b0a27336a42f70cf6679b7e358aab814907effa235cf9218e",
         "приносит хотя бы 1 попадание", "прин осит"),
}


def line(text):
    def cid(c):
        return ord(c) - ord("а") + 526 if "а" <= c <= "я" else ord(c) - 29

    return ("<" + "".join(f"{cid(c):04X}" for c in text) + ">Tj").encode("ascii")


def patch_stream(number, data):
    if sha256(data).hexdigest() != CHECKS[number][0]:
        raise ValueError(f"Artboard {number} changed. Check its text in Illustrator before export.")
    if number == 27:
        old = line("или атаковать их (как в полевом") + b"\n0 -1 Td\n" + line("сражении, так и штурмовать).")
        new = line("или атаковать их.")
        # Lift the following italic paragraph by the one line removed.
        data = data.replace(b"0 -6.651 Td", b"0 -5.651 Td").replace(b"0 10.313 Td", b"0 9.313 Td")
    elif number == 22:
        # Keep the right edge. Undo the offset before the next relative move.
        old = line("спутник в битве.")
        new = b"-4.893 0 Td\n" + line("спутник участвует в битве.") + b"\n4.893 0 Td"
    else:
        old = line("прин осит хотя бы 1 попадание,")
        new = b"0.24 0 Td\n" + line("приносит хотя бы 1 попадание,") + b"\n-0.24 0 Td"
    if data.count(old) != 1:
        raise ValueError(f"Expected exactly one text match on artboard {number}")
    return data.replace(old, new)


def verified(doc, index, number):
    page = doc[index]
    try:
        text = page.get_textpage()
        try:
            content = " ".join(text.get_text_bounded().split())
        finally:
            text.close()
    finally:
        page.close()
    _, required, rejected = CHECKS[number]
    return required in content and rejected not in content


def export(source, original, number):
    """Use the native text when fixed. Never modify Illustrator's private data."""
    from pypdf import PdfReader, PdfWriter
    from pypdf.generic import DecodedStreamObject

    index = number - 1
    writer = PdfWriter()
    with source.open("rb") as stream:
        page = PdfReader(stream).pages[index]
        output = writer.add_page(page, excluded_keys=["/PieceInfo"])
        if not verified(original, index, number):
            replacement = DecodedStreamObject()
            replacement.set_data(patch_stream(number, page["/Contents"].get_data()))
            output.replace_contents(replacement)
        buffer = BytesIO()
        writer.write(buffer)
    data = buffer.getvalue()
    check = pdf.PdfDocument(data)
    try:
        if not verified(check, 0, number):
            raise ValueError(f"Text check failed on corrected artboard {number}")
    finally:
        check.close()
    return data
