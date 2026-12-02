"""Offline Pillow + pytesseract + pypdf round-trip verification."""

from __future__ import annotations

from io import BytesIO

import pytesseract
from PIL import Image, ImageDraw
from pypdf import PdfReader, PdfWriter


def render_and_ocr_token(token: str) -> str:
    """Render token onto an in-memory grayscale image and extract text with OCR."""
    image = Image.new("L", (260, 80), color=255)
    drawer = ImageDraw.Draw(image)
    drawer.text((20, 25), token, fill=0)
    raw = str(pytesseract.image_to_string(image, config="--psm 7"))
    return raw.strip()


def pdf_roundtrip_pages(count: int) -> int:
    """Create an in-memory PDF with `count` blank pages and read back its page count."""
    if count <= 0:
        raise ValueError("count must be positive")
    writer = PdfWriter()
    for _ in range(count):
        writer.add_blank_page(width=200, height=200)
    buf = BytesIO()
    writer.write(buf)
    buf.seek(0)
    reader = PdfReader(buf)
    return len(reader.pages)
