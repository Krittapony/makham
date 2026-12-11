class_name UI
extends CanvasLayer
## หน้าจอทั้งหมดของเกม (เมนู, HUD, ป้าย, ป๊อปอัป, ร้านค้า, จดหมาย) สร้างด้วยโค้ด
## สี/ขนาดอยู่ด้านบนไฟล์ แก้ได้ง่าย

signal start_pressed
signal shop_pressed
signal serve_pressed
signal sound_pressed
signal shop_closed
signal shop_tab(tab: String)
signal letter_closed
signal level_pressed(i: int)

## ธีมส้ม-ขาว แบบสติกเกอร์: การ์ดขาวทึบ ขอบสีโกโก้ เงาแข็งไม่เบลอ
const INK := Color("3a2418")        # ตัวหนังสือ + ขอบ + เงา
const ORANGE := Color("f26b1d")     # สีหลัก (ปุ่มสำคัญ)
const ORANGE_DK := Color("b84a0c")  # ส้มเข้ม (ตัวเลขคะแนน)
const PEACH := Color("ffe3cc")      # ปุ่มรอง / แท็บที่ไม่ได้เลือก
const CREAM := Color("fff8f0")      # พื้นแถวในร้าน
const GOOD := Color("2f9e57")
const OVER := Color("e5484d")
const UNDER := Color("f2a33a")

var font: Font
var font_bold: Font
var root: Control

var hud: PanelContainer
var bottom: VBoxContainer
var intro: Control
var _intro_box: VBoxContainer
var _intro_scroll: ScrollContainer
var _levels: GridContainer
var _start: Button

var _lvl: Label
var _coins: Label
var _sound: Button
var _combo: Label
var _hint: PanelContainer
var serve: Button

var _banner: PanelContainer
var _b_title: Label
var _b_sub: Label
var _bubble: PanelContainer
var _bubble_label: Label
var _say_id := 0
var _banner_id := 0

var _result: Control
var _r_title: Label
var _r_stars: HBoxContainer
var _r_say: Label
var _r_stat: RichTextLabel
var _r_pts: Label
var _r_btns: HFlowContainer

var _shop: Control
var _shop_coins: Label
var _tab_up: Button
var _tab_cos: Button
var _shop_list: VBoxContainer

var _letter: Control
var _letter_text: Label
var _letter_tween: Tween

var _fx: Control   # ชั้นสำหรับป๊อปอัป/คอนเฟตติ/รอยข่วน


func _ready() -> void:
	layer = 1
	font = load("res://assets/fonts/Mali-SemiBold.ttf")
	font_bold = load("res://assets/fonts/Mali-Bold.ttf")
	var emoji := EmojiFont.build()
	for f in [font, font_bold]:
		(f as FontFile).fallbacks = [emoji]
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _make_theme()
	add_child(root)
	_fx = _full(root)
	_build_hud()
	_build_bottom()
	_build_banner()
	_build_bubble()
	_fx.move_to_front()
	_build_intro()
	_build_result()
	_build_letter()
	_build_shop()
	get_viewport().size_changed.connect(_layout)
	_layout()


# ------------------------------------------------------------------ helpers
func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = font
	t.default_font_size = 16
	t.set_color("font_color", "Label", INK)
	t.set_color("default_color", "RichTextLabel", INK)
	t.set_font("bold_font", "RichTextLabel", font_bold)
	t.set_font("normal_font", "RichTextLabel", font)
	for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(st, "Button", INK)
	t.set_color("font_disabled_color", "Button", Color(INK, 0.45))
	var b := _pad(_card(PEACH, 14), 18, 10)
	for st in ["normal", "hover", "pressed", "disabled"]:
		t.set_stylebox(st, "Button", b)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_stylebox("panel", "PanelContainer", _panel(18))
	# สกรอลบาร์บางๆ สีส้ม แทนแท่งเทาของ Godot
	var grab := _box(Color(ORANGE, 0.7), 4)
	grab.content_margin_left = 3
	grab.content_margin_right = 3
	var grab_hi := grab.duplicate() as StyleBoxFlat
	grab_hi.bg_color = ORANGE
	var track := _box(Color(INK, 0.06), 4)
	track.content_margin_left = 3
	track.content_margin_right = 3
	t.set_stylebox("scroll", "VScrollBar", track)
	t.set_stylebox("grabber", "VScrollBar", grab)
	t.set_stylebox("grabber_highlight", "VScrollBar", grab_hi)
	t.set_stylebox("grabber_pressed", "VScrollBar", grab_hi)
	return t


static func _box(c: Color, r: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(r)
	s.anti_aliasing = true
	return s


## กล่องแบบสติกเกอร์: ขอบโกโก้ + เงาทึบเลื่อนลงล่าง (lift = ความสูงเงา)
static func _card(bg: Color, r: int, border := 2, lift := 4) -> StyleBoxFlat:
	var s := _box(bg, r)
	s.border_color = INK
	s.set_border_width_all(border)
	if lift > 0:
		s.shadow_color = INK
		s.shadow_size = 1
		s.shadow_offset = Vector2(0, lift)
	return s


static func _panel(r: int) -> StyleBoxFlat:
	return _pad(_card(Color.WHITE, r), 14, 10)


func _full(parent: Control, filter := Control.MOUSE_FILTER_IGNORE) -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = filter
	parent.add_child(c)
	return c


func _label(parent: Node, text := "", size := 16, color := INK, bold := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if bold:
		l.add_theme_font_override("font", font_bold)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


## รูปวาดเอง (แทนอีโมจิ): star / coin / dot
class Icon:
	extends Control
	var kind := "star"
	var fill := Color.WHITE
	var line := Color.BLACK

	func _init(k: String, px: float, f: Color, l: Color) -> void:
		kind = k
		fill = f
		line = l
		custom_minimum_size = Vector2(px, px)
		size = custom_minimum_size
		pivot_offset = size / 2
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size / 2
		var r := minf(size.x, size.y) / 2.0 - 1.0
		match kind:
			"star":
				var pts := PackedVector2Array()
				for i in 10:
					var a := -PI / 2 + i * PI / 5
					pts.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.48))
				draw_colored_polygon(pts, fill)
				pts.append(pts[0])
				draw_polyline(pts, line, maxf(1.5, r * 0.12), true)
			"coin":
				draw_circle(c, r, line)
				draw_circle(c, r * 0.8, fill)
				draw_arc(c, r * 0.45, 0, TAU, 20, Color(line, 0.45), maxf(1.0, r * 0.15), true)
			_:
				draw_circle(c, r, fill)


func _icon(parent: Node, kind: String, px: float, on := true) -> Icon:
	var i := Icon.new(kind, px, ORANGE if on else Color(INK, 0.08), INK if on else Color(INK, 0.22))
	if kind == "coin":
		i.fill = Color("ffc14d")
	i.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(i)
	return i


func _button(parent: Node, text: String, size := 15, bg := PEACH, fg := INK, pad := Vector2(18, 10), radius := 14) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(st, fg)
	_set_button_bg(b, bg, pad, radius)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	parent.add_child(b)
	return b


## ปุ่มกดแล้ว "จม" ลงไปบนเงา เหมือนกดสติกเกอร์
func _set_button_bg(b: Button, bg: Color, pad := Vector2(18, 10), radius := 14) -> void:
	var lift := 4
	var s := _pad(_card(bg, radius, 2, lift), int(pad.x), int(pad.y))
	var h := s.duplicate() as StyleBoxFlat
	h.bg_color = bg.lightened(0.12)
	var p := s.duplicate() as StyleBoxFlat
	var sink := lift - 1
	p.shadow_offset = Vector2(0, 1)
	p.expand_margin_top = -sink
	p.expand_margin_bottom = sink
	p.content_margin_top += sink
	p.content_margin_bottom -= sink
	var d := s.duplicate() as StyleBoxFlat
	d.bg_color = bg.lerp(Color.WHITE, 0.45)
	d.border_color = Color(INK, 0.3)
	d.shadow_color = Color(INK, 0.15)
	b.add_theme_stylebox_override("normal", s)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("hover_pressed", p)
	b.add_theme_stylebox_override("disabled", d)


func _layout() -> void:
	var w := root.size.x
	var h := root.size.y
	var pw := minf(540.0, w * 0.94)
	hud.size = Vector2(pw, 0)
	hud.position = Vector2((w - pw) / 2, 10)
	bottom.size = Vector2(pw, 0)
	bottom.custom_minimum_size.x = pw
	bottom.reset_size()
	bottom.position = Vector2((w - pw) / 2, h - bottom.size.y - 14)
	_intro_box.custom_minimum_size = Vector2(w, maxf(h, _intro_box.get_combined_minimum_size().y))
	for card in [_result, _letter, _shop]:
		var c: PanelContainer = card.get_meta("card")
		c.custom_minimum_size.x = minf(380.0, w - 40.0)
	(_shop.get_meta("card") as PanelContainer).custom_minimum_size.y = 0
	_shop_list.get_parent().custom_minimum_size.y = clampf(h * 0.88 - 220.0, 160.0, 520.0)
	_levels.custom_minimum_size.x = minf(340.0, w * 0.9)


# ------------------------------------------------------------------ intro / เลือกด่าน
func _build_intro() -> void:
	intro = ColorRect.new()
	(intro as ColorRect).color = Color(1, 0.972, 0.94, 0.88)
	intro.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(intro)
	_intro_scroll = ScrollContainer.new()
	_intro_scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	_intro_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	intro.add_child(_intro_scroll)
	_intro_box = VBoxContainer.new()
	_intro_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_intro_box.add_theme_constant_override("separation", 12)
	_intro_scroll.add_child(_intro_box)
	var pad := Control.new()
	pad.custom_minimum_size.y = 12
	_intro_box.add_child(pad)
	var t := _label(_intro_box, "ป้อนข้าวมะขาม", 34, INK, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var gap := Control.new()
	gap.custom_minimum_size.y = 8
	_intro_box.add_child(gap)
	_levels = GridContainer.new()
	_levels.columns = 5
	_levels.add_theme_constant_override("h_separation", 6)
	_levels.add_theme_constant_override("v_separation", 6)
	_levels.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_intro_box.add_child(_levels)
	var btns := HFlowContainer.new()
	btns.alignment = FlowContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("h_separation", 10)
	btns.add_theme_constant_override("v_separation", 10)
	_intro_box.add_child(btns)
	_start = _button(btns, "เริ่มเกม", 19, ORANGE, Color.WHITE, Vector2(34, 12))
	_start.pressed.connect(func(): start_pressed.emit())
	var shop := _button(btns, "ร้านค้า", 16, Color.WHITE, INK, Vector2(22, 12))
	shop.pressed.connect(func(): shop_pressed.emit())
	var pad2 := Control.new()
	pad2.custom_minimum_size.y = 12
	_intro_box.add_child(pad2)


static func _pad(s: StyleBoxFlat, x: int, y: int) -> StyleBoxFlat:
	s.content_margin_left = x
	s.content_margin_right = x
	s.content_margin_top = y
	s.content_margin_bottom = y
	return s


## entries: [{label, stars, locked}]
func render_levels(entries: Array, start_text: String) -> void:
	for c in _levels.get_children():
		c.queue_free()
	var w := minf(340.0, root.size.x * 0.9)
	for i in entries.size():
		var e: Dictionary = entries[i]
		var b := _button(_levels, "", 14, Color.WHITE if e.locked or e.stars == 0 else PEACH, INK, Vector2(0, 6), 12)
		b.custom_minimum_size = Vector2((w - 24) / 5.0, 44)
		var v := VBoxContainer.new()
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", -2)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(v)
		var top := _label(v, str(i + 1), 15, INK, true)
		top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var st := HBoxContainer.new()
		st.alignment = BoxContainer.ALIGNMENT_CENTER
		st.add_theme_constant_override("separation", 1)
		st.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(st)
		if not e.locked:
			for k in 3:
				_icon(st, "star", 11, k < e.stars)
		b.disabled = e.locked
		if e.locked:
			b.modulate.a = 0.45
		b.pressed.connect(func(): level_pressed.emit(i))
	_start.text = start_text


func show_intro(v: bool) -> void:
	if v:
		intro.visible = true
		intro.mouse_filter = Control.MOUSE_FILTER_STOP
		_intro_scroll.mouse_filter = Control.MOUSE_FILTER_STOP
		create_tween().tween_property(intro, "modulate:a", 1.0, 0.7)
	else:
		intro.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tw := create_tween()
		tw.tween_property(intro, "modulate:a", 0.0, 0.7)
		tw.tween_callback(_hide_intro_if_faded)


func _hide_intro_if_faded() -> void:
	if intro.modulate.a < 0.01:
		intro.visible = false


# ------------------------------------------------------------------ HUD
func _build_hud() -> void:
	# HUD เหลือแถวเดียว: ด่าน + เหรียญ + เสียง
	# จำนวนเม็ด/ความอดทน/ลม ย้ายไปอยู่ในฉาก (วงรอบชาม, ท่าทางมะขาม, ฝุ่นจากพัดลม)
	hud = PanelContainer.new()
	hud.add_theme_stylebox_override("panel", _pad(_card(Color.WHITE, 14, 2, 3), 14, 6))
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.visible = false
	root.add_child(hud)
	var r1 := HBoxContainer.new()
	hud.add_child(r1)
	_lvl = _label(r1, "ด่าน 1", 13, INK, true)
	_lvl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lvl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_lvl.clip_text = true
	var cr := HBoxContainer.new()
	cr.alignment = BoxContainer.ALIGNMENT_END
	cr.add_theme_constant_override("separation", 5)
	r1.add_child(cr)
	_icon(cr, "coin", 15)
	_coins = _label(cr, "0", 13, INK, true)
	_sound = Button.new()
	_sound.flat = true
	_sound.text = "เสียง เปิด"
	_sound.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_sound.add_theme_font_size_override("font_size", 12)
	_sound.add_theme_color_override("font_color", Color(INK, 0.6))
	_sound.add_theme_color_override("font_hover_color", ORANGE)
	for st in ["normal", "hover", "pressed", "focus"]:
		_sound.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	_sound.pressed.connect(func(): sound_pressed.emit())
	cr.add_child(_sound)


## d: {level, total, name, coins}
func update_hud(d: Dictionary) -> void:
	_lvl.text = "ด่าน %d/%d · %s" % [d.level + 1, d.total, d.name]
	_coins.text = str(d.coins)


func set_sound_icon(on: bool) -> void:
	_sound.text = "เสียง เปิด" if on else "เสียง ปิด"


func set_coins(n: int) -> void:
	_coins.text = str(n)


# ------------------------------------------------------------------ ด้านล่าง: คอมโบ คำใบ้ ปุ่มเสิร์ฟ
func _build_bottom() -> void:
	bottom = VBoxContainer.new()
	bottom.visible = false
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_theme_constant_override("separation", 6)
	root.add_child(bottom)
	_combo = _label(bottom, "", 22, ORANGE, true)
	_combo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_combo.add_theme_color_override("font_outline_color", Color.WHITE)
	_combo.add_theme_constant_override("outline_size", 6)
	_combo.custom_minimum_size.y = 32
	_combo.modulate.a = 0.0
	# คำใบ้โผล่แค่ด่านแรก และหายทันทีที่เริ่มเท ที่เหลือให้วงเล็งในฉากบอกเอง
	_hint = PanelContainer.new()
	_hint.add_theme_stylebox_override("panel", _pad(_box(Color(INK, 0.82), 12), 12, 5))
	_hint.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.modulate.a = 0.0
	bottom.add_child(_hint)
	_label(_hint, "กดค้างเพื่อเท", 12, Color.WHITE)
	serve = _button(bottom, "เสิร์ฟ", 18, ORANGE, Color.WHITE, Vector2(13, 12))
	serve.disabled = true
	serve.pressed.connect(func(): serve_pressed.emit())


func show_game_ui(v: bool) -> void:
	hud.visible = v
	bottom.visible = v
	_layout()


func show_hint(v: bool) -> void:
	create_tween().tween_property(_hint, "modulate:a", 1.0 if v else 0.0, 0.3)


func set_serve_enabled(v: bool) -> void:
	serve.disabled = not v
	serve.modulate.a = 1.0


func set_combo(n: int, m: int, bump: bool) -> void:
	var show := n >= 3
	_combo.text = "คอมโบ %d  ×%d" % [n, m] if show else ""
	_combo.pivot_offset = _combo.size / 2
	var tw := create_tween()
	tw.tween_property(_combo, "modulate:a", 1.0 if show else 0.0, 0.2)
	if show and bump:
		var tb := create_tween()
		tb.tween_property(_combo, "scale", Vector2.ONE * 1.3, 0.125)
		tb.tween_property(_combo, "scale", Vector2.ONE, 0.125)


# ------------------------------------------------------------------ ป้าย + บับเบิลคำพูด
func _build_banner() -> void:
	_banner = PanelContainer.new()
	_banner.add_theme_stylebox_override("panel", _pad(_card(Color.WHITE, 20, 3, 6), 28, 16))
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.modulate.a = 0.0
	root.add_child(_banner)
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 240
	_banner.add_child(v)
	_b_title = _label(v, "", 24, ORANGE, true)
	_b_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_b_sub = _label(v, "", 16)
	_b_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func banner(title: String, sub: String, ms := 1800) -> void:
	_b_title.text = title
	_b_sub.text = sub
	_banner.reset_size()
	var sz := _banner.get_combined_minimum_size()
	_banner.size = sz
	_banner.pivot_offset = sz / 2
	_banner.position = Vector2(root.size.x / 2, root.size.y * 0.52) - sz / 2
	_banner.move_to_front()
	_banner_id += 1
	var id := _banner_id
	_banner.scale = Vector2.ONE * 0.8
	var tw := create_tween().set_parallel()
	tw.tween_property(_banner, "modulate:a", 1.0, 0.35)
	tw.tween_property(_banner, "scale", Vector2.ONE, 0.35)
	await get_tree().create_timer(ms / 1000.0).timeout
	if id != _banner_id:
		return
	var tw2 := create_tween().set_parallel()
	tw2.tween_property(_banner, "modulate:a", 0.0, 0.35)
	tw2.tween_property(_banner, "scale", Vector2.ONE * 0.8, 0.35)


func _build_bubble() -> void:
	_bubble = PanelContainer.new()
	_bubble.add_theme_stylebox_override("panel", _pad(_card(Color.WHITE, 14, 2, 3), 12, 6))
	_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bubble.modulate.a = 0.0
	root.add_child(_bubble)
	_bubble_label = _label(_bubble, "เมี้ยว~", 15)


func say(text: String, ms := 1800) -> void:
	_bubble_label.text = text
	_bubble.reset_size()
	_say_id += 1
	var id := _say_id
	create_tween().tween_property(_bubble, "modulate:a", 1.0, 0.25)
	await get_tree().create_timer(ms / 1000.0).timeout
	if id == _say_id:
		create_tween().tween_property(_bubble, "modulate:a", 0.0, 0.25)


func bubble_visible() -> bool:
	return _bubble.modulate.a > 0.0


func place_bubble(p: Vector2) -> void:
	_bubble.position = p - Vector2(_bubble.size.x / 2, _bubble.size.y + 10)


# ------------------------------------------------------------------ ป๊อปอัป / คอนเฟตติ / PERFECT
## ประกายส้ม-ขาวลอยขึ้น (kind ไม่ใช้แล้ว เก็บไว้ให้โค้ดเดิมเรียกได้)
func burst(_kind: String, n: int, at: Vector2) -> void:
	for i in n:
		var star := i % 2 == 0
		var l := Icon.new("star" if star else "dot", randf_range(12, 20), ORANGE if star else Color("ffc14d"), INK)
		_fx.add_child(l)
		l.position = at + Vector2(randf_range(-40, 40), randf_range(-10, 20)) - l.size / 2
		l.modulate.a = 0.0
		l.scale = Vector2.ONE * 0.6
		var dx := randf_range(-30, 30)
		var tw := l.create_tween()
		tw.tween_interval(i * 0.12)
		tw.tween_property(l, "modulate:a", 1.0, 0.24)
		tw.parallel().tween_property(l, "scale", Vector2.ONE * 0.8, 0.24)
		tw.tween_property(l, "position", l.position + Vector2(dx, -110), 1.36).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.parallel().tween_property(l, "scale", Vector2.ONE * 1.25, 1.36)
		tw.parallel().tween_property(l, "modulate:a", 0.0, 1.36).set_ease(Tween.EASE_IN)
		tw.tween_callback(l.queue_free)


func pop_at(at: Vector2, text: String, color := ORANGE, size := 18) -> void:
	var l := _label(_fx, text, size, color, true)
	l.add_theme_color_override("font_outline_color", Color.WHITE)
	l.add_theme_constant_override("outline_size", 6)
	l.reset_size()
	l.pivot_offset = l.size / 2
	l.position = at - l.size / 2 + Vector2(0, l.size.y * 0.2)
	l.scale = Vector2.ONE * 0.5
	l.modulate.a = 0.0
	var tw := l.create_tween()
	tw.tween_property(l, "modulate:a", 1.0, 0.22)
	tw.parallel().tween_property(l, "scale", Vector2.ONE * 1.15, 0.22)
	tw.parallel().tween_property(l, "position:y", at.y - l.size.y / 2, 0.22)
	tw.tween_property(l, "scale", Vector2.ONE, 0.88)
	tw.parallel().tween_property(l, "position:y", at.y - l.size.y * 1.5, 0.88).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.88).set_ease(Tween.EASE_IN)
	tw.tween_callback(l.queue_free)


func confetti(n := 70) -> void:
	var cols := ["f26b1d", "ffb36b", "ffffff", "ffd34d", "3a2418", "ff8a3d"]
	var w := root.size.x
	var h := root.size.y
	for i in n:
		var c := ColorRect.new()
		c.color = Color(cols[i % cols.size()])
		c.size = Vector2(9, 14)
		c.pivot_offset = c.size / 2
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.position = Vector2(randf() * w, -20)
		_fx.add_child(c)
		var dur := randf_range(1.8, 3.2)
		var tw := c.create_tween()
		tw.tween_interval(randf() * 0.5)
		tw.tween_property(c, "position", c.position + Vector2(randf_range(-80, 80), h * 1.1), dur)
		tw.parallel().tween_property(c, "rotation", deg_to_rad(randf_range(-900, 900)), dur)
		tw.tween_callback(c.queue_free)


func perfect() -> void:
	var l := _label(_fx, "PERFECT!", 51, ORANGE, true)
	l.add_theme_color_override("font_outline_color", Color.WHITE)
	l.add_theme_constant_override("outline_size", 10)
	l.reset_size()
	l.pivot_offset = l.size / 2
	var c := Vector2(root.size.x / 2, root.size.y * 0.36) - l.size / 2
	l.position = c
	l.scale = Vector2.ZERO
	l.rotation = deg_to_rad(-20)
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector2.ONE * 1.3, 0.5)
	tw.parallel().tween_property(l, "rotation", deg_to_rad(5), 0.5)
	tw.tween_property(l, "scale", Vector2.ONE, 0.3)
	tw.parallel().tween_property(l, "rotation", 0.0, 0.3)
	tw.tween_interval(0.9)
	tw.tween_property(l, "modulate:a", 0.0, 0.3)
	tw.parallel().tween_property(l, "position:y", c.y - root.size.y * 0.05, 0.3)
	tw.tween_callback(l.queue_free)


# ------------------------------------------------------------------ รอยข่วนบนจอ (แตะเพื่อเช็ด)
class ScratchMark:
	extends Control
	signal wiped
	var paths: Array = []
	var widths: Array = []
	var _gone := false

	func _init() -> void:
		size = Vector2(230, 230)
		pivot_offset = size / 2
		for i in 3:
			var x := 50.0 + i * 55.0
			var pts := PackedVector2Array()
			var c := Vector2(x + 30 + randf_range(-8, 8), 115)
			for k in 25:
				var t := k / 24.0
				pts.append(Vector2(x, 18).lerp(c, t).lerp(c.lerp(Vector2(x + 8, 212), t), t))
			paths.append(pts)
			widths.append(randf_range(10, 14))

	func _draw() -> void:
		for i in paths.size():
			draw_polyline(paths[i], Color(80 / 255.0, 30 / 255.0, 50 / 255.0, 0.2), widths[i] + 3, true)
		for i in paths.size():
			draw_polyline(paths[i], Color(1, 1, 1, 0.96), widths[i], true)
			for p in [paths[i][0], paths[i][paths[i].size() - 1]]:
				draw_circle(p, widths[i] / 2.0, Color(1, 1, 1, 0.96))
			draw_polyline(paths[i], Color(150 / 255.0, 70 / 255.0, 95 / 255.0, 0.55), 3, true)

	func _gui_input(e: InputEvent) -> void:
		if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed):
			accept_event()
			wipe(true)

	func wipe(by_hand := false) -> void:
		if _gone:
			return
		_gone = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if by_hand:
			wiped.emit()
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 0.0, 0.6)
		tw.tween_callback(queue_free)


func add_scratch() -> void:
	var s := ScratchMark.new()
	s.mouse_filter = Control.MOUSE_FILTER_STOP
	s.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	s.position = Vector2(randf_range(0.25, 0.75) * root.size.x, randf_range(0.3, 0.65) * root.size.y) - s.size / 2
	s.rotation = deg_to_rad(randf_range(-35, 35))
	s.scale = Vector2.ONE * 0.6
	s.modulate.a = 0.0
	s.wiped.connect(func(): burst("", 2, s.position + s.size / 2))
	root.add_child(s)
	s.move_to_front()
	hud.move_to_front()
	bottom.move_to_front()
	var tw := s.create_tween().set_parallel()
	tw.tween_property(s, "modulate:a", 1.0, 0.25)
	tw.tween_property(s, "scale", Vector2.ONE, 0.25)
	await get_tree().create_timer(5.0).timeout
	if is_instance_valid(s):
		s.wipe()


func clear_scratches() -> void:
	for c in root.get_children():
		if c is ScratchMark:
			c.queue_free()


# ------------------------------------------------------------------ หน้าต่างลอย (ผลด่าน ร้านค้า จดหมาย)
func _modal() -> Control:
	var m := ColorRect.new()
	m.color = Color(INK, 0.45)
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.visible = false
	root.add_child(m)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.add_child(cc)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _pad(_card(Color.WHITE, 22, 3, 7), 22, 22))
	cc.add_child(card)
	m.set_meta("card", card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)
	m.set_meta("box", v)
	return m


func _open(m: Control) -> void:
	m.visible = true
	m.move_to_front()   # add_scratch ดัน HUD ขึ้นหน้า → หน้าต่างต้องอยู่บนสุดเสมอ
	_fx.move_to_front()
	_layout()
	var card: Control = m.get_meta("card")
	card.pivot_offset = card.get_combined_minimum_size() / 2
	card.scale = Vector2.ONE * 0.6
	card.modulate.a = 0.0
	var tw := card.create_tween().set_parallel()
	tw.tween_property(card, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "modulate:a", 1.0, 0.2)


func _close(m: Control) -> void:
	m.visible = false


func _build_result() -> void:
	_result = _modal()
	var v: VBoxContainer = _result.get_meta("box")
	_r_title = _label(v, "", 26, INK, true)
	_r_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_r_stars = HBoxContainer.new()
	_r_stars.alignment = BoxContainer.ALIGNMENT_CENTER
	_r_stars.add_theme_constant_override("separation", 4)
	v.add_child(_r_stars)
	_r_say = _label(v, "", 17)
	_r_say.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_r_say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_r_stat = RichTextLabel.new()
	_r_stat.bbcode_enabled = true
	_r_stat.fit_content = true
	_r_stat.scroll_active = false
	_r_stat.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_r_stat.modulate.a = 0.8
	_r_stat.add_theme_font_size_override("normal_font_size", 14)
	_r_stat.add_theme_font_size_override("bold_font_size", 14)
	_r_stat.add_theme_constant_override("line_separation", 6)
	_r_stat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_r_stat)
	_r_pts = _label(v, "", 19, ORANGE_DK, true)
	_r_pts.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_r_pts.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var gap := Control.new()
	gap.custom_minimum_size.y = 10
	v.add_child(gap)
	_r_btns = HFlowContainer.new()
	_r_btns.alignment = FlowContainer.ALIGNMENT_CENTER
	_r_btns.add_theme_constant_override("h_separation", 10)
	_r_btns.add_theme_constant_override("v_separation", 10)
	v.add_child(_r_btns)


## stars: จำนวนดาว (-1 = แสดง extra แทนดาว), buttons: [[ข้อความ, Callable, primary]]
func show_result(title: String, stars: int, say_text: String, stat_bbcode: String, pts: String, buttons: Array, delay := 1.4, extra := "") -> void:
	_r_title.text = title
	for c in _r_stars.get_children():
		c.queue_free()
	if stars >= 0:
		for i in 3:
			var s := _icon(_r_stars, "star", 46, i < stars)
			s.set_meta("i", i)
	elif extra != "":
		_label(_r_stars, extra, 42)
	_r_say.text = say_text
	_r_say.visible = say_text != ""
	_r_stat.text = "[center]%s[/center]" % stat_bbcode
	_r_stat.visible = stat_bbcode != ""
	_r_pts.text = pts
	_r_pts.visible = pts != ""
	for c in _r_btns.get_children():
		c.queue_free()
	for b in buttons:
		var primary: bool = b[2]
		var btn := _button(_r_btns, b[0], 15, ORANGE if primary else Color.WHITE, Color.WHITE if primary else INK)
		btn.pressed.connect(b[1])
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	_open(_result)
	for s in _r_stars.get_children():
		if s.has_meta("i"):
			var i: int = s.get_meta("i")
			s.pivot_offset = s.size / 2
			s.scale = Vector2.ZERO
			s.rotation = deg_to_rad(-120)
			var tw := s.create_tween()
			tw.tween_interval(0.25 + i * 0.2)
			tw.tween_property(s, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(s, "rotation", 0.0, 0.5)


func hide_result() -> void:
	_close(_result)


# ------------------------------------------------------------------ จดหมาย
func _build_letter() -> void:
	_letter = _modal()
	var v: VBoxContainer = _letter.get_meta("box")
	var t := _label(v, "จากมะขาม", 22, INK, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_letter_text = _label(v, "", 16)
	_letter_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_letter_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_letter_text.custom_minimum_size = Vector2(300, 110)
	_letter_text.add_theme_constant_override("line_spacing", 8)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(h)
	var b := _button(h, "เมี้ยว", 15, ORANGE, Color.WHITE)
	b.pressed.connect(func():
		_close(_letter)
		letter_closed.emit())


func open_letter(text: String) -> void:
	_close(_result)
	_letter_text.text = text
	_letter_text.visible_characters = 0
	_open(_letter)
	if _letter_tween:
		_letter_tween.kill()
	_letter_tween = create_tween()
	_letter_tween.tween_property(_letter_text, "visible_characters", text.length(), text.length() * 0.055)


# ------------------------------------------------------------------ ร้านค้า
func _build_shop() -> void:
	_shop = _modal()
	var v: VBoxContainer = _shop.get_meta("box")
	var t := _label(v, "ร้านของมะขาม", 24, INK, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var ch := HBoxContainer.new()
	ch.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(ch)
	ch.add_theme_constant_override("separation", 6)
	_icon(ch, "coin", 20)
	_shop_coins = _label(ch, "0", 18, INK, true)
	_label(ch, " เหรียญ", 18)
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 8)
	v.add_child(tabs)
	_tab_up = _button(tabs, "อัปเกรด", 14, ORANGE, Color.WHITE, Vector2(14, 7))
	_tab_cos = _button(tabs, "แต่งตัว", 14, PEACH, INK, Vector2(14, 7))
	_tab_up.pressed.connect(func(): shop_tab.emit("up"))
	_tab_cos.pressed.connect(func(): shop_tab.emit("cos"))
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size.y = 320
	v.add_child(sc)
	_shop_list = VBoxContainer.new()
	_shop_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shop_list.add_theme_constant_override("separation", 8)
	sc.add_child(_shop_list)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(h)
	var done := _button(h, "เสร็จแล้ว", 15, ORANGE, Color.WHITE)
	done.pressed.connect(func():
		_close(_shop)
		shop_closed.emit())


func open_shop() -> void:
	_open(_shop)


func _tab_style(b: Button, on: bool) -> void:
	_set_button_bg(b, ORANGE if on else PEACH, Vector2(14, 7))
	for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(st, Color.WHITE if on else INK)


## entries: [{ic, name, desc, dots, label, disabled, worn, fn}]
func render_shop(coins: int, tab: String, entries: Array) -> void:
	_shop_coins.text = str(coins)
	_coins.text = str(coins)
	_tab_style(_tab_up, tab == "up")
	_tab_style(_tab_cos, tab != "up")
	for c in _shop_list.get_children():
		c.queue_free()
	for e in entries:
		var row := PanelContainer.new()
		var rs := _pad(_box(CREAM, 14), 10, 9)
		rs.border_color = Color(INK, 0.18)
		rs.set_border_width_all(2)
		row.add_theme_stylebox_override("panel", rs)
		_shop_list.add_child(row)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		row.add_child(h)
		var tx := RichTextLabel.new()
		tx.bbcode_enabled = true
		tx.fit_content = true
		tx.scroll_active = false
		tx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tx.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tx.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tx.add_theme_font_size_override("normal_font_size", 12)
		tx.add_theme_font_size_override("bold_font_size", 14)
		tx.text = "[b]%s[/b]  [color=#f26b1d][font_size=11]%s[/font_size][/color]\n%s" % [e.name, e.dots, e.desc]
		h.add_child(tx)
		var worn: bool = e.get("worn", false)
		var bg := GOOD if worn else (Color("efe4da") if e.disabled else ORANGE)
		var fg := Color(INK, 0.45) if e.disabled and not worn else Color.WHITE
		var b := _button(h, e.label, 12, bg, fg, Vector2(10, 7), 12)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.disabled = e.disabled
		var d := b.get_theme_stylebox("disabled") as StyleBoxFlat
		d.bg_color = bg
		b.pressed.connect(e.fn)
