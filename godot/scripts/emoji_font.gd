class_name EmojiFont
extends RefCounted
## ฟอนต์อีโมจิสีแบบบิตแมป สร้างจากแผ่นรวมรูป assets/emoji/emoji_atlas.png
## (Godot ยังวาดอีโมจิสีจากฟอนต์ Noto แบบใหม่ไม่ได้ เลยเรนเดอร์เป็นรูปไว้ก่อนด้วย tools/gen_emoji.py)
## ใส่อีโมจิใหม่ในข้อความ → รัน python3 tools/gen_emoji.py อีกครั้ง

const CELL := 72      # ขนาดช่องในแผ่นรวม
const GLYPH := 64     # ขนาดรูปอีโมจิในช่อง
const COLS := 16
const ASCENT := 56
const DESCENT := 14


static func build() -> FontFile:
	var f := FontFile.new()
	var tex: Texture2D = load("res://assets/emoji/emoji_atlas.png")
	if tex == null:
		return f
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var sz := Vector2i(GLYPH, 0)
	f.fixed_size = GLYPH
	f.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_ENABLED
	f.set_cache_ascent(0, GLYPH, ASCENT)
	f.set_cache_descent(0, GLYPH, DESCENT)
	f.set_texture_image(0, sz, 0, img)
	var pad := (CELL - GLYPH) / 2
	for i in EmojiCodes.CODES.size():
		var cp: int = EmojiCodes.CODES[i]
		var cell := Vector2((i % COLS) * CELL + pad, (i / COLS) * CELL + pad)
		f.set_glyph_advance(0, GLYPH, cp, Vector2(GLYPH + 6, 0))
		f.set_glyph_offset(0, sz, cp, Vector2(3, -ASCENT + 1))
		f.set_glyph_size(0, sz, cp, Vector2(GLYPH, GLYPH))
		f.set_glyph_uv_rect(0, sz, cp, Rect2(cell, Vector2(GLYPH, GLYPH)))
		f.set_glyph_texture_idx(0, sz, cp, 0)
	# ตัวเชื่อมอีโมจิ/ตัวเลือกแบบ (มองไม่เห็น ไม่กินที่)
	for cp in [0xFE0F, 0x200D]:
		f.set_glyph_advance(0, GLYPH, cp, Vector2.ZERO)
		f.set_glyph_size(0, sz, cp, Vector2.ZERO)
		f.set_glyph_texture_idx(0, sz, cp, -1)
	return f
