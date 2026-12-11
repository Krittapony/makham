#!/usr/bin/env python3
"""สร้างแผ่นรวมอีโมจิ (godot/assets/emoji/emoji_atlas.png) + รายชื่อรหัส (godot/scripts/emoji_codes.gd)

Godot 4 ยังวาดฟอนต์อีโมจิสีแบบ COLRv1 (Noto Color Emoji รุ่นใหม่) ไม่ได้
เลยเรนเดอร์เฉพาะอีโมจิที่เกมใช้จริงเป็นรูปไว้ แล้วให้ emoji_font.gd ทำเป็นฟอนต์บิตแมป

ใช้: pip install skia-python fonttools
     python3 tools/gen_emoji.py path/to/NotoColorEmoji.ttf
(สแกนทุกไฟล์ .gd ใน godot/ หาอักขระที่ฟอนต์ Mali ไม่มี แล้วเรนเดอร์เฉพาะตัวนั้น)
"""
import glob
import os
import sys

import skia
from fontTools.ttLib import TTFont

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot")
CELL, GLYPH, COLS = 72, 64, 16


def main():
    emoji_ttf = sys.argv[1] if len(sys.argv) > 1 else "NotoColorEmoji.ttf"
    mali = set(TTFont(os.path.join(ROOT, "assets/fonts/Mali-SemiBold.ttf")).getBestCmap())
    noto = set(TTFont(emoji_ttf).getBestCmap())
    chars = set()
    for path in glob.glob(os.path.join(ROOT, "**/*.gd"), recursive=True):
        if path.endswith("emoji_codes.gd"):
            continue
        for ch in open(path, encoding="utf-8").read():
            cp = ord(ch)
            if cp < 0x80 or 0x0E00 <= cp <= 0x0E7F or cp in (0xFE0F, 0x200D):
                continue
            if cp in mali:
                continue
            chars.add(cp)
    missing = sorted(c for c in chars if c not in noto)
    if missing:
        print("ไม่มีในทั้ง Mali และ Noto Emoji:", " ".join("%s U+%04X" % (chr(c), c) for c in missing))
    codes = sorted(c for c in chars if c in noto)

    tf = skia.Typeface.MakeFromFile(emoji_ttf)
    font = skia.Font(tf, GLYPH * 0.86)
    rows = (len(codes) + COLS - 1) // COLS
    surf = skia.Surface(COLS * CELL, max(1, rows) * CELL)
    can = surf.getCanvas()
    can.clear(skia.ColorTRANSPARENT)
    paint = skia.Paint(AntiAlias=True)
    pad = (CELL - GLYPH) // 2
    for i, cp in enumerate(codes):
        x0 = (i % COLS) * CELL + pad
        y0 = (i // COLS) * CELL + pad
        blob = skia.TextBlob.MakeFromString(chr(cp), font)
        b = blob.bounds()
        # จัดให้อยู่กลางช่อง 64x64
        dx = x0 + (GLYPH - b.width()) / 2 - b.left()
        dy = y0 + (GLYPH - b.height()) / 2 - b.top()
        can.save()
        can.clipRect(skia.Rect.MakeXYWH(x0, y0, GLYPH, GLYPH))
        can.drawTextBlob(blob, dx, dy, paint)
        can.restore()
    os.makedirs(os.path.join(ROOT, "assets/emoji"), exist_ok=True)
    surf.makeImageSnapshot().save(os.path.join(ROOT, "assets/emoji/emoji_atlas.png"), skia.kPNG)
    with open(os.path.join(ROOT, "scripts/emoji_codes.gd"), "w", encoding="utf-8") as f:
        f.write("class_name EmojiCodes\n## สร้างอัตโนมัติด้วย tools/gen_emoji.py — อย่าแก้เอง\n\n")
        f.write("const CODES := [\n")
        for i in range(0, len(codes), 8):
            f.write("\t" + ", ".join("0x%X" % c for c in codes[i:i + 8]) + ",\n")
        f.write("]\n")
    print("อีโมจิ %d ตัว:" % len(codes), "".join(chr(c) for c in codes))


if __name__ == "__main__":
    main()
