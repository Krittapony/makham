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

const INK := Color("6b3f4f")
const PINK := Color("ff86ab")
const PINK_SOFT := Color("ffe3ec")
const GLASS := Color(1, 1, 1, 0.74)

var font: Font
var font_bold: Font
var root: Control

var hud: PanelContainer
var bottom: VBoxContainer
var intro: Control
var _intro_box: VBoxContainer
var _intro_scroll: ScrollContainer
var _fish_big: Label
var _levels: GridContainer
var _start: Button

var _lvl: Label
var _wind: Label
var _coins: Label
var _sound: Button
var _cnt: Label
var _tgt: Label
var _meter: Control
var _zone: ColorRect
var _fill: Panel
var _fill_box: StyleBoxFlat
var _spill: Label
var _fish: Label
var _pat_box: StyleBoxFlat
var _pat: Panel
var _combo: Label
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
	var b := _box(PINK_SOFT, 18)
	b.content_margin_left = 18
	b.content_margin_right = 18
	b.content_margin_top = 10
	b.content_margin_bottom = 10
	for st in ["normal", "hover", "pressed", "disabled"]:
		t.set_stylebox(st, "Button", b)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_stylebox("panel", "PanelContainer", _glass(22))
	return t


static func _box(c: Color, r: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(r)
	s.anti_aliasing = true
	return s


static func _glass(r: int) -> StyleBoxFlat:
	var s := _box(GLASS, r)
	s.border_color = Color(1, 1, 1, 0.85)
	s.set_border_width_all(1)
	s.shadow_color = Color(214 / 255.0, 120 / 255.0, 150 / 255.0, 0.18)
	s.shadow_size = 14
	s.shadow_offset = Vector2(0, 6)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 9
	s.content_margin_bottom = 10
	return s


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


func _button(parent: Node, text: String, size := 15, bg := PINK_SOFT, fg := INK, pad := Vector2(18, 10), radius := 18) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(st, fg)
	var s := _box(bg, radius)
	s.content_margin_left = pad.x
	s.content_margin_right = pad.x
	s.content_margin_top = pad.y
	s.content_margin_bottom = pad.y
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, s)
	var d := s.duplicate() as StyleBoxFlat
	d.bg_color = Color(bg, bg.a * 0.5)
	b.add_theme_stylebox_override("disabled", d)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.button_down.connect(func(): _press(b, true))
	b.button_up.connect(func(): _press(b, false))
	parent.add_child(b)
	return b


func _press(b: Control, down: bool) -> void:
	b.pivot_offset = b.size / 2
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector2.ONE * (0.95 if down else 1.0), 0.12)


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
	(intro as ColorRect).color = Color(1, 236 / 255.0, 242 / 255.0, 0.78)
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
	_fish_big = _label(_intro_box, "🐟", 51)
	_fish_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fish_big.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var tw := _fish_big.create_tween().set_loops()
	tw.tween_property(_fish_big, "rotation", -0.14, 0.7).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(_fish_big, "position:y", -10.0, 0.7).as_relative().set_trans(Tween.TRANS_SINE)
	tw.tween_property(_fish_big, "rotation", 0.0, 0.7).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(_fish_big, "position:y", 10.0, 0.7).as_relative().set_trans(Tween.TRANS_SINE)
	_fish_big.resized.connect(func(): _fish_big.pivot_offset = _fish_big.size / 2)
	var t := _label(_intro_box, "ป้อนข้าวมะขาม", 27, INK, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var p := _label(_intro_box, "มะขามหิวแล้ว! เทอาหารเม็ดให้ได้พอดีกับที่มะขามขอ", 16)
	p.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p.custom_minimum_size.x = 300
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var how := PanelContainer.new()
	how.add_theme_stylebox_override("panel", _pad(_glass(18), 18, 14))
	how.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_intro_box.add_child(how)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 2)
	how.add_child(hv)
	for line in ["👆 [b]กดค้าง[/b] = เท • ↔ [b]ลาก[/b] = เล็งชาม",
			"🎯 พอดีเป๊ะ + ไม่หก = ⭐⭐⭐ ได้ 🪙 ไปอัปเกรด",
			"🐟 ปลาทองได้โบนัส • 🤚 แตะมะขามให้รอได้นานขึ้น",
			"🔥 เทลงกลางชามติดๆ กันได้คอมโบ",
			"🐭 แตะไล่หนู • 🔴🌿 แตะเก็บของแปลก • 😼 มะขามชอบข่วน!"]:
		var r := RichTextLabel.new()
		r.bbcode_enabled = true
		r.fit_content = true
		r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		r.scroll_active = false
		r.text = line
		r.custom_minimum_size.x = 320
		r.add_theme_font_size_override("normal_font_size", 15)
		r.add_theme_font_size_override("bold_font_size", 15)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.add_theme_constant_override("line_separation", 8)
		hv.add_child(r)
	how.set_meta("rows", hv)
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
	_start = _button(btns, "เริ่มเกม 🐾", 18, PINK, Color.WHITE, Vector2(34, 13))
	_start.pressed.connect(func(): start_pressed.emit())
	var shop := _button(btns, "🛒 ร้านค้า", 16, Color.WHITE, INK, Vector2(22, 12))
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
		var b := _button(_levels, "", 14, Color.WHITE, INK, Vector2(0, 6), 12)
		b.custom_minimum_size = Vector2((w - 24) / 5.0, 44)
		var v := VBoxContainer.new()
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", -2)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(v)
		var top := _label(v, "🔒" if e.locked else str(i + 1), 14)
		top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var st := _label(v, "" if e.locked else ("⭐".repeat(e.stars) if e.stars > 0 else "·"), 9)
		st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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
	hud = PanelContainer.new()
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.visible = false
	root.add_child(hud)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	hud.add_child(v)
	var r1 := HBoxContainer.new()
	v.add_child(r1)
	_lvl = _label(r1, "ด่าน 1", 12)
	_lvl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lvl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_lvl.clip_text = true
	_wind = _label(r1, "", 12, Color("3fa0d8"), true)
	_wind.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wind.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var cr := HBoxContainer.new()
	cr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cr.alignment = BoxContainer.ALIGNMENT_END
	r1.add_child(cr)
	_label(cr, "🪙", 12)
	_coins = _label(cr, "0", 12, INK, true)
	_sound = Button.new()
	_sound.flat = true
	_sound.text = "🔊"
	_sound.add_theme_font_size_override("font_size", 17)
	for st in ["normal", "hover", "pressed", "focus"]:
		_sound.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	_sound.pressed.connect(func(): sound_pressed.emit())
	cr.add_child(_sound)
	var cnt := HBoxContainer.new()
	cnt.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(cnt)
	_label(cnt, "🥣", 16).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_cnt = _label(cnt, "0", 30, INK, true)
	_tgt = _label(cnt, "/ 15 เม็ด", 16)
	_tgt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_meter = Panel.new()
	_meter.custom_minimum_size.y = 12
	_meter.add_theme_stylebox_override("panel", _box(Color("fbe0e8"), 8))
	_meter.clip_contents = true
	_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_meter)
	_zone = ColorRect.new()
	_zone.color = Color(120 / 255.0, 200 / 255.0, 120 / 255.0, 0.3)
	_meter.add_child(_zone)
	for sx in [0, 1]:
		var e := ColorRect.new()
		e.color = Color("6cbf6c")
		e.custom_minimum_size = Vector2(2, 0)
		e.set_anchors_preset(Control.PRESET_LEFT_WIDE if sx == 0 else Control.PRESET_RIGHT_WIDE)
		e.offset_left = 0 if sx == 0 else -2
		e.offset_right = 2 if sx == 0 else 0
		_zone.add_child(e)
	_fill = Panel.new()
	_fill_box = _box(Color("f6b26b"), 8)
	_fill.add_theme_stylebox_override("panel", _fill_box)
	_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_meter.add_child(_fill)
	var r3 := HBoxContainer.new()
	v.add_child(r3)
	var sp := HBoxContainer.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r3.add_child(sp)
	_label(sp, "💦 หก", 12)
	_spill = _label(sp, "0", 12, INK, true)
	var fh := HBoxContainer.new()
	fh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fh.alignment = BoxContainer.ALIGNMENT_CENTER
	r3.add_child(fh)
	_label(fh, "🐟 ปลาทอง", 12)
	_fish = _label(fh, "0", 12, INK, true)
	var ph := HBoxContainer.new()
	ph.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ph.alignment = BoxContainer.ALIGNMENT_END
	r3.add_child(ph)
	_label(ph, "😺 รอได้อีก", 12)
	var mini := Panel.new()
	mini.custom_minimum_size = Vector2(52, 7)
	mini.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mini.add_theme_stylebox_override("panel", _box(Color("fbe0e8"), 4))
	mini.clip_contents = true
	ph.add_child(mini)
	_pat = Panel.new()
	_pat_box = _box(Color("ff8fb1"), 4)
	_pat.add_theme_stylebox_override("panel", _pat_box)
	_pat.size = Vector2(52, 7)
	mini.add_child(_pat)


## d: {level, total, name, coins, in_bowl, target, spill, fish, patience}
func update_hud(d: Dictionary) -> void:
	_lvl.text = "ด่าน %d/%d · %s" % [d.level + 1, d.total, d.name]
	_coins.text = str(d.coins)
	_cnt.text = " %d " % d.in_bowl
	_tgt.text = "/ %d เม็ด" % d.target
	_spill.text = " %d" % d.spill
	_fish.text = " %d" % d.fish
	var diff: int = d.in_bowl - d.target
	var col := Color("5fbf6a") if absi(diff) <= 1 else (Color("ff6b6b") if diff > 1 else Color("f6a54b"))
	_cnt.add_theme_color_override("font_color", col)
	_fill_box.bg_color = col
	var mw := _meter.size.x
	var mx: float = d.target * 1.5
	var fw := minf(1.0, d.in_bowl / mx) * mw
	create_tween().tween_property(_fill, "size", Vector2(fw, 12), 0.15)
	_fill.position = Vector2.ZERO
	_zone.position = Vector2((d.target - 1) / mx * mw, 0)
	_zone.size = Vector2(2.0 / mx * mw, 12)
	var pw: float = clampf(d.patience, 0.0, 1.0) * 52.0
	create_tween().tween_property(_pat, "size", Vector2(pw, 7), 0.3)
	_pat_box.bg_color = Color("ff6b6b") if d.patience < 0.3 else Color("ff8fb1")


func set_wind_tag(s: String) -> void:
	if _wind.text != s:
		_wind.text = s


func set_sound_icon(on: bool) -> void:
	_sound.text = "🔊" if on else "🔇"


func set_coins(n: int) -> void:
	_coins.text = str(n)


# ------------------------------------------------------------------ ด้านล่าง: คอมโบ คำใบ้ ปุ่มเสิร์ฟ
func _build_bottom() -> void:
	bottom = VBoxContainer.new()
	bottom.visible = false
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_theme_constant_override("separation", 6)
	root.add_child(bottom)
	_combo = _label(bottom, "", 20, Color("ff7a2f"), true)
	_combo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_combo.add_theme_color_override("font_outline_color", Color.WHITE)
	_combo.add_theme_constant_override("outline_size", 6)
	_combo.custom_minimum_size.y = 32
	_combo.modulate.a = 0.0
	var hint := PanelContainer.new()
	hint.add_theme_stylebox_override("panel", _pad(_glass(12), 10, 5))
	hint.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(hint)
	_label(hint, "กดค้างเพื่อเท • ลากเพื่อเล็งชาม", 12)
	serve = _button(bottom, "🍽 เสิร์ฟให้มะขาม", 17, Color("ff8aaf"), Color.WHITE, Vector2(13, 13))
	var sb := serve.get_theme_stylebox("normal") as StyleBoxFlat
	sb.shadow_color = Color(1, 110 / 255.0, 150 / 255.0, 0.4)
	sb.shadow_size = 12
	sb.shadow_offset = Vector2(0, 6)
	serve.disabled = true
	serve.pressed.connect(func(): serve_pressed.emit())


func show_game_ui(v: bool) -> void:
	hud.visible = v
	bottom.visible = v
	_layout()


func set_serve_enabled(v: bool) -> void:
	serve.disabled = not v
	serve.modulate.a = 1.0 if v else 0.45


func set_combo(n: int, m: int, bump: bool) -> void:
	var show := n >= 3
	_combo.text = "🔥 %d คอมโบ ×%d" % [n, m] if show else ""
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
	_banner.add_theme_stylebox_override("panel", _pad(_glass(24), 26, 16))
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.modulate.a = 0.0
	root.add_child(_banner)
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 240
	_banner.add_child(v)
	_b_title = _label(v, "", 23, INK, true)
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
	_banner.position = Vector2(root.size.x / 2, root.size.y * 0.4) - sz / 2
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
	_bubble.add_theme_stylebox_override("panel", _pad(_glass(14), 12, 6))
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
func burst(emoji: String, n: int, at: Vector2) -> void:
	for i in n:
		var l := _label(_fx, emoji, 24)
		l.position = at + Vector2(randf_range(-40, 40), randf_range(-10, 20)) - Vector2(12, 0)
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


func pop_at(at: Vector2, text: String, color := Color("ff6f98"), size := 18) -> void:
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
	var cols := ["ff6f98", "ffd34d", "6fd3ff", "9be27a", "c49bff", "ff9a5c"]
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
	var l := _label(_fx, "PERFECT! 💯", 51, Color("ff5c93"), true)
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
	s.wiped.connect(func(): burst("✨", 1, s.position + s.size / 2))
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
	m.color = Color(107 / 255.0, 63 / 255.0, 79 / 255.0, 0.4)
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.visible = false
	root.add_child(m)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.add_child(cc)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _pad(_box(Color.WHITE, 26), 22, 24))
	cc.add_child(card)
	m.set_meta("card", card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)
	m.set_meta("box", v)
	return m


func _open(m: Control) -> void:
	m.visible = true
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
	_r_title = _label(v, "", 24, INK, true)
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
	_r_pts = _label(v, "", 19, Color("ff6f98"), true)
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
			var s := _label(_r_stars, "⭐", 42)
			if i >= stars:
				s.modulate = Color(1, 1, 1, 0.22)
			s.set_meta("i", i)
	else:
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
		var btn := _button(_r_btns, b[0], 15, PINK if primary else PINK_SOFT, Color.WHITE if primary else INK)
		btn.pressed.connect(b[1])
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	_open(_result)
	for s in _r_stars.get_children():
		if s.has_meta("i"):
			var i: int = s.get_meta("i")
			s.pivot_offset = Vector2(21, 28)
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
	var t := _label(v, "💌 จากมะขาม (และคนข้างๆ)", 22, INK, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_letter_text = _label(v, "", 16)
	_letter_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_letter_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_letter_text.custom_minimum_size.y = 200
	_letter_text.add_theme_constant_override("line_spacing", 8)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(h)
	var b := _button(h, "เมี้ยวว 💗", 15, PINK, Color.WHITE)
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
	var t := _label(v, "🛒 ร้านของมะขาม", 24, INK, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var ch := HBoxContainer.new()
	ch.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(ch)
	_label(ch, "🪙 ", 18)
	_shop_coins = _label(ch, "0", 18, INK, true)
	_label(ch, " เหรียญ", 18)
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 8)
	v.add_child(tabs)
	_tab_up = _button(tabs, "⚙ อัปเกรด", 14, PINK, Color.WHITE, Vector2(14, 7))
	_tab_cos = _button(tabs, "🎀 แต่งตัว", 14, PINK_SOFT, INK, Vector2(14, 7))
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
	var done := _button(h, "เสร็จแล้ว", 15, PINK, Color.WHITE)
	done.pressed.connect(func():
		_close(_shop)
		shop_closed.emit())


func open_shop() -> void:
	_open(_shop)


func _tab_style(b: Button, on: bool) -> void:
	var s := (b.get_theme_stylebox("normal") as StyleBoxFlat)
	s.bg_color = PINK if on else PINK_SOFT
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
		row.add_theme_stylebox_override("panel", _pad(_box(Color("fff4f8"), 16), 10, 9))
		_shop_list.add_child(row)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		row.add_child(h)
		var ic := _label(h, e.ic, 27)
		ic.custom_minimum_size.x = 38
		ic.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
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
		tx.text = "[b]%s[/b] [font_size=11]%s[/font_size]\n%s" % [e.name, e.dots, e.desc]
		h.add_child(tx)
		var worn: bool = e.get("worn", false)
		var bg := Color("6cc47c") if worn else (Color("eddde3") if e.disabled else PINK)
		var fg := Color("a58a95") if e.disabled and not worn else Color.WHITE
		var b := _button(h, e.label, 12, bg, fg, Vector2(10, 8), 18)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.disabled = e.disabled
		var d := b.get_theme_stylebox("disabled") as StyleBoxFlat
		d.bg_color = bg
		b.pressed.connect(e.fn)
