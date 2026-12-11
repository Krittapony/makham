extends Node3D
## ป้อนข้าวมะขาม — ตัวควบคุมเกมหลัก
## ด่าน/ร้านค้า/ข้อความจดหมาย อยู่ใน game_data.gd · หน้าตามะขามอยู่ใน cat.gd · หน้าจอเมนูอยู่ใน ui.gd

const BOWL0 := Bowl.HOME
const MOUSE_MAX := 10       # หนูขโมยได้สูงสุดกี่เม็ดต่อรอบ (เดิม 4)
const MOUSE_EVERY := 0.45   # ขโมยทุกกี่วินาที (เดิม 0.85)

var save := SaveData.new()
var sfx: Sfx
var ui: UI
var room: Room
var bowl: Bowl
var cat: Cat
var cats: Array[Cat] = []        # มะขาม + ส้มโอ (ส้มขาว) + ขี้เถ้า (ลายสลิด) สุ่มตัวที่มากินทุกด่าน ตัวอื่นเดินเล่น
var food: Food
var scoop: Props.Scoop
var fans: Array = []
var mouse: Node3D
var mouse_kib: Node3D
var camera: Camera3D
var gauge: Props.Gauge
var wind_dust: CPUParticles3D
var sun: DirectionalLight3D

# ---- สถานะเกม (เหมือนตัวแปร G ในเวอร์ชันเว็บ)
var state := "menu"          # menu / ready / pour / settle / eat / result
var level := 0
var patience := 1.0
var bowl_t := 0.0
var pour_acc := 0.0
var pour_hold := 0.0       # กดค้างนานแค่ไหนแล้ว: แตะ = ทีละเม็ด, ค้างนาน = ไหลพรวด
var press_poured := 0       # เทไปกี่เม็ดในการกดครั้งนี้ (แตะสั้นๆ ต้องได้อย่างน้อย 1)
var imp_step := 0          # มะขามขยับเข้าหาชามไปกี่ก้าวแล้ว (ใจร้อน)
var poured := 0
var idle_t := 0.0
var live := {"in_bowl": 0, "spill": 0, "fish": 0}
var hud_t := 0.0
var final := {}
var fish_eaten := 0
var combo := 0
var max_combo := 0
var combo_pts := 0
var bonus := 0
var mouse_t := 0.0
var scratch_t := 0.0
var event := false
var ev_id := 0
var shake := 0.0
var shop_tab := "up"
var _level_token := 0

var aim := Vector3(0, 0.3, 0.5)
var held := false
var pour_delay := 0.0
var last_bonk := -10.0
var last_pet := -10.0
var _ptr := Vector2.ZERO
var _ptr_mouse := false

# ---- หนู
var mz_state := "off"        # off / in / steal / out / flee
var mz_t := 0.0
var mz_stolen := 0
var mz_dir := Vector3.ZERO
var mz_exit := Vector3.ZERO

# ---- กล้อง
var portrait := false
var cam_look := Vector3(0.6, 0.8, 0.4)
var cam_focus := Vector3(0.6, 0, 0.4)
var cam_offset := Vector3.ZERO
var _t := 0.0


static func damp(a: float, b: float, k: float, dt: float) -> float:
	return a + (b - a) * (1.0 - exp(-k * dt))


func now() -> float:
	return Time.get_ticks_msec() / 1000.0


func wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func L() -> Dictionary:
	return GameData.LEVELS[level]


# ================================================================== setup
func _ready() -> void:
	randomize()
	save.load_file()
	_setup_screen()
	_setup_world()
	sfx = Sfx.new()
	add_child(sfx)
	room = Room.new()
	add_child(room)
	bowl = Bowl.new()
	add_child(bowl)
	bowl.build(1.0, save.tier("rim"), save.tier("mat"))
	food = Food.new()
	add_child(food)
	for c in [["", "มะขาม"], ["res://assets/models/cat_orange.glb", "ส้มโอ"], ["res://assets/models/cat_tabby.glb", "ขี้เถ้า"]]:
		var k := Cat.new()
		add_child(k)
		if c[0] != "":
			k.set_skin(c[0], c[1])
		cats.append(k)
	for k in cats:
		k.others = cats.filter(func(o): return o != k)
	cat = cats[0]
	cat.position = wait_spot()
	cat.rotation.y = -0.3
	cats[1].position = Cat.SPOTS[0]
	cats[1].spot = 0
	cats[2].position = Cat.SPOTS[2]
	cats[2].spot = 2
	cats[1].set_roaming(true)
	cats[2].set_roaming(true)
	scoop = Props.make_scoop(self, food.kib_mesh)
	fans = [Props.make_fan(self, 1), Props.make_fan(self, -1)]
	var m := Props.make_mouse(self, food.kib_mesh)
	mouse = m[0]
	mouse_kib = m[1]
	gauge = Props.make_gauge(self, load("res://assets/fonts/Mali-Bold.ttf"))
	wind_dust = Props.make_wind_dust(self)
	apply_cosmetics()
	ui = UI.new()
	add_child(ui)
	ui.start_pressed.connect(func(): begin_game(save.unlocked))
	ui.level_pressed.connect(begin_game)
	ui.shop_pressed.connect(open_shop)
	ui.shop_closed.connect(render_levels)
	ui.shop_tab.connect(func(t: String):
		shop_tab = t
		render_shop())
	ui.serve_pressed.connect(func(): serve(false))
	ui.sound_pressed.connect(func():
		sfx.on = not sfx.on
		ui.set_sound_icon(sfx.on))
	ui.letter_closed.connect(_after_letter)
	render_levels()
	set_camera()
	get_viewport().size_changed.connect(set_camera)


## ให้ UI มีขนาดเท่า "พิกเซล CSS" เหมือนเวอร์ชันเว็บ ไม่ว่าจอจะละเอียดแค่ไหน
func _setup_screen() -> void:
	get_viewport().size_changed.connect(_fit_ui_scale)
	_fit_ui_scale()


func _fit_ui_scale() -> void:
	var win := get_window()
	var s := maxf(1.0, DisplayServer.screen_get_scale())
	win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	var target := Vector2i(maxi(1, roundi(win.size.x / s)), maxi(1, roundi(win.size.y / s)))
	if win.content_scale_size != target:
		win.content_scale_size = target


func _setup_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = MK.c(0xfff0e2)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.9, 0.86)
	env.ambient_light_energy = 0.62
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 0.95
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = MK.c(0xfff0e2)
	env.fog_density = 1.0
	env.fog_depth_begin = 14.0
	env.fog_depth_end = 26.0
	env.fog_sky_affect = 0.0
	env.glow_enabled = true
	env.glow_intensity = 0.3
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.2
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.light_color = MK.c(0xffe6c4)
	sun.light_energy = 0.85
	sun.shadow_enabled = true
	sun.shadow_normal_bias = 1.0
	sun.shadow_bias = 0.03
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 16.0
	sun.shadow_blur = 1.5
	add_child(sun)
	sun.look_at_from_position(Vector3(-3, 7, 5), Vector3.ZERO)
	var fill := DirectionalLight3D.new()
	fill.light_color = MK.c(0xffe4cc)
	fill.light_energy = 0.15
	add_child(fill)
	fill.look_at_from_position(Vector3(5, 3, 6), Vector3.ZERO)
	var win_light := OmniLight3D.new()
	win_light.light_color = MK.c(0xbfe6ff)
	win_light.light_energy = 1.6
	win_light.omni_range = 8.0
	win_light.omni_attenuation = 2.0
	win_light.position = Vector3(1.6, 2.8, -3.2)
	add_child(win_light)

	camera = Camera3D.new()
	camera.near = 0.1
	camera.far = 100.0
	add_child(camera)
	camera.make_current()


func wait_spot() -> Vector3:
	return Vector3(0.9, 0, -1.3) if portrait else Vector3(2.6, 0, 0)


func set_camera() -> void:
	var vs := get_viewport().get_visible_rect().size
	portrait = vs.x / maxf(vs.y, 1.0) < 0.8
	camera.fov = 50.0 if portrait else 42.0
	cam_offset = Vector3(0, 3.3 if portrait else 3.0, 4.6 if portrait else 4.0)
	cam_look.y = 0.7 if portrait else 0.9


func apply_cosmetics() -> void:
	cats[0].apply_cosmetics(save.wear)   # ของแต่งตัวในร้านเป็นของมะขาม
	bowl.set_gold(bool(save.wear.get("gold", false)))


# ================================================================== ตำแหน่งบนจอ
func screen_of(p: Vector3) -> Vector2:
	return camera.unproject_position(p)


func head_screen() -> Vector2:
	return screen_of(cat.head_world() + Vector3(0, 0.5, 0))


func say(text: String, ms := 1800) -> void:
	ui.say(text, ms)


func burst(kind: String, n := 5) -> void:
	ui.burst(kind, n, head_screen())


func pop_at(p: Vector3, text: String, color := Color("f26b1d"), size := 18) -> void:
	ui.pop_at(screen_of(p), text, color, size)


# ================================================================== เม็ด/ชาม
func kib_in_bowl(p: Vector3) -> bool:
	return bowl.contains(p)


func bowl_state() -> Dictionary:
	var in_bowl := 0
	var spill := 0
	var fish := 0
	for k in food.kibs:
		var p := k.body.global_position
		if kib_in_bowl(p):
			in_bowl += 1
			if k.fish:
				fish += 1
		elif p.y < 0.15:
			spill += 1     # ตกพื้นแล้ว
	return {"in_bowl": in_bowl, "spill": spill, "fish": fish}


func inside_kibs() -> Array:
	var out := []
	for k in food.kibs:
		if kib_in_bowl(k.body.global_position):
			out.append(k)
	return out


func wind_now() -> float:
	var lv := L()
	var w: float = lv.get("wind", 0.0)
	if w == 0.0:
		return 0.0
	var alt: float = lv.get("wind_alt", 0.0)
	return w * sin(bowl_t / alt * TAU) if alt > 0.0 else w


## ลม + แม่เหล็ก: มีผลเฉพาะเม็ดที่ลอยอยู่กลางอากาศ
func apply_forces(ts: float) -> void:
	var w := wind_now()
	var mg := save.tier("magnet") * 7.0
	if w == 0.0 and mg == 0.0:
		return
	var bp := bowl.global_position
	for k in food.kibs:
		var p := k.body.global_position
		if p.y < bowl.y1 + 0.06:
			continue
		var v := k.body.linear_velocity
		v.x += w * ts
		if mg > 0.0:
			var dx := bp.x - p.x
			var dz := bp.z - p.z
			var dd := sqrt(dx * dx + dz * dz)
			if dd > bowl.r1 * 0.5 and dd < bowl.r1 + 0.45:
				v.x += dx / dd * mg * ts
				v.z += dz / dd * mg * ts
		k.body.linear_velocity = v


func bowl_motion(tm: float) -> Dictionary:
	var lv := L()
	var period: float = lv.get("period", 1.0)
	var amp: float = lv.get("amp", 0.0)
	match lv.move:
		"slide":
			return {"x": BOWL0.x + sin(tm / period * TAU) * amp, "z": BOWL0.z}
		"circle":
			var a := tm / period * TAU
			return {"x": BOWL0.x + sin(a) * amp, "z": BOWL0.z + sin(a * 2.0) * 0.4}
		"rock":
			var a := tm / period * TAU
			var tilt: float = lv.tilt
			return {"x": BOWL0.x, "z": BOWL0.z, "rx": sin(a) * tilt, "rz": sin(a * 0.73 + 1.0) * tilt * 0.7}
	return {"x": BOWL0.x, "z": BOWL0.z}


# ================================================================== คอมโบ
func combo_mult() -> int:
	return 1 + mini(4, combo / 6)


func set_combo(n: int) -> void:
	var before := combo_mult()
	combo = n
	max_combo = maxi(max_combo, n)
	var m := combo_mult()
	ui.set_combo(n, m, n >= 3)
	if m > before:
		pop_at(Vector3(bowl.global_position.x, 0.9, bowl.global_position.z), "COMBO ×%d!" % m, Color("ff7a2f"), 26)
		sfx.combo(m)


# ================================================================== HUD
func update_hud() -> void:
	var lv := L()
	ui.update_hud({"level": level, "total": GameData.LEVELS.size(), "name": lv.name, "coins": save.coins})
	ui.set_serve_enabled(state == "pour" and live.in_bowl > 0)


# ================================================================== ด่าน
func start_level(i: int) -> void:
	level = i
	var lv := L()
	_level_token += 1
	var tok := _level_token
	state = "ready"
	patience = 1.0
	bowl_t = 0.0
	poured = 0
	pour_acc = 0.0
	pour_hold = 0.0
	imp_step = 0
	gauge.shown = 0.0
	idle_t = 0.0
	fish_eaten = 0
	live = {"in_bowl": 0, "spill": 0, "fish": 0}
	ui.hide_result()
	food.clear_kibs()
	food.clear_items()
	ui.clear_scratches()
	cancel_events()
	mz_state = "off"
	mouse.visible = false
	max_combo = 0
	combo_pts = 0
	bonus = 0
	set_combo(0)
	mouse_t = randf_range(4, 7)
	scratch_t = randf_range(7, 12)
	bowl.global_transform = Transform3D(Basis(), BOWL0)
	bowl.build(lv.get("scale", 1.0), save.tier("rim"), save.tier("mat"))
	food.spread = 1.0 - 0.28 * save.tier("scoop")
	food.mat_tier = save.tier("mat")
	food.kind = lv.get("food", "kib")
	var w: float = lv.get("wind", 0.0)
	for f in fans:
		f.node.visible = w != 0.0 and (lv.has("wind_alt") or signf(w) == -f.side)
	_pick_eater()
	cat.eating = false
	cat.set_head_collider(true)
	var ws := wait_spot()
	_walk_then_face(ws, Vector3(ws.x - 0.8, 0, 4), tok)
	scoop.kib.visible = true
	update_hud()
	# ไม่บอกเรื่องลม/ชามโยก/ชามเล็ก ให้เห็นเองในฉาก บอกแค่ชนิดเม็ดถ้าไม่ใช่เม็ดปกติ
	var sub := "%sขอ %d เม็ด" % [cat.cat_name, lv.target]
	var fname: String = Food.TYPES[food.kind].name
	if fname != "":
		sub += " · " + fname
	ui.banner("ด่าน %d: %s" % [i + 1, lv.name], sub, 2000)
	await wait(2.1)
	if tok != _level_token or state != "ready":
		return
	state = "pour"
	ui.show_hint(i == 0)
	scoop.set_visible(true)
	sfx.meow()
	say("ขอ %d เม็ดนะ" % lv.target, 2200)
	update_hud()


## ใจร้อนขึ้น → เดินเข้าหาชามทีละก้าว (แทนแถบ "รอได้อีก")
func _impatient_steps() -> void:
	var want := 2 if patience < 0.25 else (1 if patience < 0.5 else 0)
	if want <= imp_step or event or cat.is_walking() or cat.petting:
		return
	imp_step = want
	var ws := wait_spot()
	var bp := bowl.global_position
	var dir := Vector3(ws.x - bp.x, 0, ws.z - bp.z).normalized()
	var near := Vector3(bp.x, 0, bp.z) + dir * (bowl.r1 + 0.9)
	var p := ws.lerp(near, 0.35 if want == 1 else 0.7)
	_walk_then_face(p, Vector3(bp.x, 0, bp.z), _level_token)
	sfx.meow(0.95 if want == 1 else 0.85)
	if want == 2:
		say("เร็วๆ", 1400)


func _walk_then_face(p: Vector3, face: Vector3, tok: int) -> void:
	if await cat.walk(p.x, p.z) and tok == _level_token:
		cat.face_target = face


func serve(auto: bool) -> void:
	if state != "pour":
		return
	state = "settle"
	held = false
	scoop.set_visible(false)
	cancel_events()
	if mz_state == "in" or mz_state == "steal":
		mz_state = "out"
	update_hud()
	if auto:
		say("ไม่รอแล้วว!", 1600)
		sfx.meow(0.85)
	var tok := _level_token
	await wait(1.3)
	if tok != _level_token:
		return
	final = bowl_state()
	var bad := []
	for it in food.items:
		if not it.gone and kib_in_bowl(it.body.global_position):
			bad.append(it.type)
	final.items = bad
	state = "eat"
	_go_eat(bowl.global_position, tok)


func _go_eat(bp: Vector3, tok: int) -> void:
	var dir := Vector3(cat.position.x - bp.x, 0, cat.position.z - bp.z)
	if dir.length_squared() < 1e-4:
		dir = Vector3(1, 0, 0)
	dir = dir.normalized()
	if not await cat.walk(bp.x + dir.x * 1.02, bp.z + dir.z * 1.02) or tok != _level_token:
		return
	cat.face_target = Vector3(bp.x, 0, bp.z)
	cat.zoom = false
	# ก้างปลา/ปลาเน่าในชาม → มะขามดม ทำหน้าเหม็น แล้วปัดทิ้งก่อนกิน
	for it in food.items:
		if not it.gone and kib_in_bowl(it.body.global_position):
			cat.swipe_t = 0.32
			it.gone = true
			_flick_item_later(it, dir)
			if it.type == "rotten":
				cat.flat_ears = 1.6
				sfx.meow(0.72)
				say("แหวะ! ปลาเน่า", 1800)
				await wait(0.9)
				if tok != _level_token:
					return
			else:
				say("ก้างปลา! ไม่เอา", 1600)
	if final.in_bowl == 0:
		say("ชามว่างเปล่า...", 2000)
		sfx.meow(0.8)
		await wait(1.8)
		if tok == _level_token:
			show_result()
		return
	cat.eating = true
	cat.set_head_collider(false)
	say("ง่ำ ง่ำ ง่ำ", 2400)
	await wait(0.65)
	while tok == _level_token:
		var inside := inside_kibs()
		if inside.is_empty():
			cat.eating = false
			cat.set_head_collider(true)
			await wait(0.6)
			if tok == _level_token:
				show_result()
			return
		inside.sort_custom(func(a, b): return a.body.global_position.y > b.body.global_position.y)
		var k: Food.Kib = inside[0]
		if k.fish:
			fish_eaten += 1
			burst("", 2)
		food.remove_kib(k)
		sfx.crunch()
		await wait(clampf(2.6 / final.in_bowl, 0.045, 0.16))


func _flick_item_later(it: Food.Item, dir: Vector3) -> void:
	await wait(0.14)
	if is_instance_valid(it.body):
		it.body.linear_velocity = Vector3(-dir.x * 4, 6, -dir.z * 4)


func show_result() -> void:
	state = "result"
	var lv := L()
	var st := final
	var target: int = lv.target
	var diff := absi(st.in_bowl - target)
	var sp: int = st.spill
	var bad: Array = st.get("items", [])
	var stars := 0 if st.in_bowl < target * 0.5 else (3 if diff <= 1 and sp <= 1 else (2 if diff <= 3 and sp <= 4 else 1))
	if stars > 0 and bad.size() > 0:
		# ก้างปลาหัก 1 ดาว ปลาเน่าหัก 2 ดาว (เหลืออย่างน้อย 1)
		stars = maxi(1, stars - bad.size() - bad.count("rotten"))
	var perfect: bool = st.in_bowl == target and bad.is_empty()
	var pts := 0
	if stars > 0:
		pts = stars * 100 + fish_eaten * (30 + 15 * save.tier("lucky")) + maxi(0, 50 - sp * 5) + combo_pts + bonus + (100 if perfect else 0)
	save.coins += pts
	if stars > 0:
		save.unlocked = maxi(save.unlocked, mini(level + 1, GameData.LEVELS.size() - 1))
		save.set_best(level, stars)
	save.persist()
	var line := ""
	if bad.has("rotten"):
		line = "ปลาเน่า! เหม็นมากก"
	elif bad.has("bone"):
		line = "มีก้างปลาในชาม ติดคอนะ"
	elif stars == 3:
		line = "พอดีเป๊ะ! อร่อยมาก"
	elif st.in_bowl == 0:
		line = "ไม่มีข้าวให้%sเลยหรอ" % cat.cat_name
	elif st.in_bowl > target + 1:
		line = "เยอะไปนิด อิ่มจุกเลยย"
	elif st.in_bowl < target - 1:
		line = "ยังไม่อิ่มเลยย ขออีกนิด" if stars > 0 else "แค่นี้เองหรอ หิวอยู่นะ"
	else:
		line = "หกเลอะเต็มห้องเลยย"
	if perfect:
		ui.perfect()
		ui.confetti()
		sfx.chime()
	if stars == 3:
		sfx.meow(1.2)
		sfx.purr()
		burst("", 8)
		cat.jump = 0.0
	elif stars > 0:
		sfx.meow(1.05)
		burst("", 3)
	else:
		sfx.meow(0.8)
		cat.flat_ears = 1.5
	say(line, 2600)

	var stat := "ในชาม [b]%d/%d[/b]   หก [b]%d[/b]   คอมโบ [b]%d[/b]" % [st.in_bowl, target, sp, max_combo]
	if bad.size() > 0:
		stat += "\nมีของไม่ใช่อาหารในชาม หักดาว"
	var btns := []
	btns.append(["เล่นอีกครั้ง", func(): start_level(level), stars == 0])
	if stars > 0 and level < GameData.LEVELS.size() - 1:
		btns.append(["ด่านต่อไป", func(): start_level(level + 1), true])
	if stars > 0 and level == GameData.LEVELS.size() - 1:
		btns.append(["จดหมายจากมะขาม", open_letter, true])
	btns.append(["ร้านค้า", open_shop, false])
	btns.append(["หน้าแรก", go_home, false])
	var title := ("ด่าน %d ผ่านแล้ว" if stars > 0 else "ด่าน %d ยังไม่ผ่าน") % (level + 1)
	ui.show_result(title, stars, line, stat, ("+%d เหรียญ" % pts) if pts > 0 else "", btns)


func open_letter() -> void:
	ui.open_letter(GameData.LETTER)
	sfx.meow(1.15)


func _after_letter() -> void:
	burst("", 12)
	sfx.purr()
	ui.show_result("อิ่มแปล้กันทั้งบ้านแล้ว", 3, "", "", "มี %d เหรียญ" % save.coins,
		[["เลือกด่าน", go_home, true], ["ร้านค้า", open_shop, false]], 1.2)


# ================================================================== ร้านค้า / เมนู
func open_shop() -> void:
	render_shop()
	ui.open_shop()


func render_shop() -> void:
	var entries := []
	if shop_tab == "up":
		for u in GameData.UPGRADES:
			var tr := save.tier(u.id)
			var mx: int = u.cost.size()
			var cost: int = u.cost[tr] if tr < mx else 0
			var id: String = u.id
			entries.append({"name": u.name, "desc": u.desc, "dots": "ขั้น %d/%d" % [tr, mx],
				"label": "สูงสุดแล้ว" if tr >= mx else "%d เหรียญ" % cost, "disabled": tr >= mx or save.coins < cost,
				"fn": func():
					save.coins -= cost
					save.up[id] = tr + 1
					save.persist()
					sfx.meow(1.2)
					burst("", 4)
					render_shop()})
	else:
		for c in GameData.COSMETICS:
			var id: String = c.id
			var own := bool(save.own.get(id, false))
			var worn := bool(save.wear.get(id, false))
			var cost: int = c.cost
			entries.append({"name": c.name, "desc": c.desc, "dots": "",
				"label": ("ใส่อยู่" if worn else "ใส่") if own else "%d เหรียญ" % cost,
				"disabled": not own and save.coins < cost, "worn": own and worn,
				"fn": func():
					if not own:
						save.coins -= cost
						save.own[id] = true
						save.wear[id] = true
						sfx.meow(1.25)
						burst("", 5)
					else:
						save.wear[id] = not worn
					save.persist()
					apply_cosmetics()
					render_shop()})
	ui.render_shop(save.coins, shop_tab, entries)


func render_levels() -> void:
	var entries := []
	for i in GameData.LEVELS.size():
		entries.append({"locked": i > save.unlocked, "stars": save.best_of(i)})
	ui.render_levels(entries, "เล่นต่อ ด่าน %d" % (save.unlocked + 1) if save.unlocked > 0 else "เริ่มเกม")


func begin_game(i: int) -> void:
	ui.show_intro(false)
	ui.show_game_ui(true)
	state = "ready"
	set_camera()
	start_level(i)


func go_home() -> void:
	_level_token += 1
	ui.hide_result()
	state = "menu"
	held = false
	food.clear_kibs()
	food.clear_items()
	ui.clear_scratches()
	cancel_events()
	mz_state = "off"
	mouse.visible = false
	set_combo(0)
	scoop.set_visible(false)
	for f in fans:
		f.node.visible = false
	ui.show_game_ui(false)
	render_levels()
	ui.show_intro(true)


# ================================================================== ของแปลก
func flick_item(it: Food.Item) -> void:
	if it.gone:
		return
	it.gone = true
	var t := it.body.global_position
	var bp := bowl.global_position
	var d := Vector2(t.x - bp.x, t.z - bp.z)
	d = d.normalized() if d.length() > 0.0 else Vector2(1, 0)
	it.body.linear_velocity = Vector3(d.x * 3, 8, d.y * 3)
	pop_at(t + Vector3(0, 0.3, 0), "เก็บแล้ว", Color("3fae5a"))
	sfx.collect()
	bonus += 5
	await wait(0.9)
	food.remove_item(it)


# ================================================================== หนูขโมยข้าว
func spawn_mouse() -> void:
	var bp := bowl.global_position
	var side := -1.0 if randf() < 0.5 else 1.0
	mz_exit = Vector3(clampf(bp.x + side * 3.6, -4.8, 4.8), 0, clampf(bp.z + randf_range(-0.4, 0.9), -3, 3.5))
	mz_dir = Vector3(mz_exit.x - bp.x, 0, mz_exit.z - bp.z).normalized()
	mouse.position = mz_exit
	mouse.visible = true
	mouse_kib.visible = false
	mz_state = "in"
	mz_stolen = 0
	mz_t = 0.0
	sfx.squeak()
	cat.jump = 0.0
	sfx.meow(1.4)
	say("หนู!! ไล่มันทีย์!", 2000)


func chase_mouse() -> void:
	if mz_state != "in" and mz_state != "steal":
		return
	mz_state = "flee"
	sfx.squeak()
	bonus += 10
	pop_at(Vector3(mouse.position.x, 0.6, mouse.position.z), "ไปเลยย! +10", Color("ff8a3d"))
	say("ไล่ไปได้แล้ว เก่งมาก", 1600)


func update_mouse(dt: float, t: float) -> void:
	if mz_state == "off":
		return
	var bp := bowl.global_position
	var tgt := mz_exit
	if mz_state == "in" or mz_state == "steal":
		tgt = Vector3(bp.x + mz_dir.x * (bowl.r1 + 0.2), 0, bp.z + mz_dir.z * (bowl.r1 + 0.2))
	var dx := tgt.x - mouse.position.x
	var dz := tgt.z - mouse.position.z
	var d := sqrt(dx * dx + dz * dz)
	var spd := 4.5 if mz_state == "flee" else (3.0 if mz_state == "out" else 2.4)
	if mz_state == "steal":
		mouse.position.x = tgt.x
		mouse.position.z = tgt.z
		mouse.rotation.y = lerp_angle(mouse.rotation.y, atan2(bp.x - mouse.position.x, bp.z - mouse.position.z), 1.0 - exp(-10.0 * dt))
		mouse.position.y = absf(sin(t * 9.0)) * 0.03
		mz_t -= dt
		if mz_t <= 0.0:
			var inside := inside_kibs()
			if inside.is_empty() or mz_stolen >= MOUSE_MAX:
				mz_state = "out"
				return
			inside.sort_custom(func(a, b): return a.body.global_position.y > b.body.global_position.y)
			food.remove_kib(inside[0])
			mz_stolen += 1
			mouse_kib.visible = true
			sfx.squeak()
			pop_at(Vector3(bp.x, 0.6, bp.z), "-1", Color("8a7c9a"))
			mz_t = MOUSE_EVERY
	elif d > 0.06:
		var stp := minf(d, spd * dt)
		mouse.position.x += dx / d * stp
		mouse.position.z += dz / d * stp
		mouse.rotation.y = lerp_angle(mouse.rotation.y, atan2(dx, dz), 1.0 - exp(-14.0 * dt))
		mouse.position.y = absf(sin(t * 28.0)) * 0.025
	elif mz_state == "in":
		mz_state = "steal"
		mz_t = 0.4
	else:
		mz_state = "off"
		mouse.visible = false


# ================================================================== มะขามชอบข่วน (สุ่ม)
func back_to_wait(id: int) -> void:
	var ws := wait_spot()
	var bp := bowl.global_position
	var side := 1.0 if ws.x >= bp.x else -1.0
	if not await cat.walk_path([Vector2(bp.x + side * (bowl.r1 + 0.85), bp.z), Vector2(ws.x, ws.z)]):
		return
	if id != ev_id:
		return
	cat.face_target = Vector3(ws.x - 0.8, 0, 4)
	event = false


func scratch_screen() -> void:
	ev_id += 1
	var id := ev_id
	event = true
	var bp := bowl.global_position
	var side := 1.0 if cat.position.x >= bp.x else -1.0
	var front := Vector2(clampf(bp.x, -3.5, 3.5), minf(3.0, bp.z + bowl.r1 + 1.0))
	say("%sอยากข่วน!" % cat.cat_name, 1500)
	if not await cat.walk_path([Vector2(bp.x + side * (bowl.r1 + 0.85), bp.z), front], 0.08) or id != ev_id:
		return
	cat.face_target = Vector3(front.x, 0, front.y + 6)
	cat.rear = true
	await wait(0.35)
	for n in 3:
		if id != ev_id:
			return
		cat.swipe_t = 0.32
		_scratch_hit(id)
		await wait(0.43 if n < 2 else 0.55)
	if id != ev_id:
		return
	cat.rear = false
	sfx.meow(1.15)
	say("ข่วนนน! แตะเช็ดรอยได้นะ", 1800)
	back_to_wait(id)


func _scratch_hit(id: int) -> void:
	await wait(0.15)
	if id != ev_id:
		return
	ui.add_scratch()
	sfx.scratch()
	shake = 0.4


func swat_bowl() -> void:
	ev_id += 1
	var id := ev_id
	event = true
	var bp := bowl.global_position
	var dir := Vector3(cat.position.x - bp.x, 0, cat.position.z - bp.z).normalized()
	say("อุ๊ย %sจะปัดชาม!" % cat.cat_name, 1500)
	if not await cat.walk(bp.x + dir.x * (bowl.r1 + 0.62), bp.z + dir.z * (bowl.r1 + 0.62), 0.08) or id != ev_id:
		return
	cat.face_target = Vector3(bp.x, 0, bp.z)
	await wait(0.3)
	for n in 2:
		if id != ev_id:
			return
		cat.swipe_t = 0.32
		_swat_hit(id, dir)
		await wait(0.46 if n < 1 else 0.65)
	if id != ev_id:
		return
	say("ปัดเล่นนน", 1400)
	back_to_wait(id)


func _swat_hit(id: int, dir: Vector3) -> void:
	await wait(0.14)
	if id != ev_id:
		return
	var b2 := bowl.global_position
	var inside := inside_kibs()
	inside.sort_custom(func(a, b):
		var pa: Vector3 = a.body.global_position
		var pb: Vector3 = b.body.global_position
		return (pa.x - b2.x) * dir.x + (pa.z - b2.z) * dir.z > (pb.x - b2.x) * dir.x + (pb.z - b2.z) * dir.z)
	var n := int(randf_range(3, 7))
	for i in mini(n, inside.size()):
		var k: Food.Kib = inside[i]
		k.swatted = true
		k.body.linear_velocity = Vector3(-dir.x * randf_range(2.5, 4.5) + randf_range(-1.2, 1.2), randf_range(4.5, 7.5),
			-dir.z * randf_range(2.5, 4.5) + randf_range(-1.2, 1.2))
	shake = 0.18
	sfx.click("bowl", 9)


func cancel_events() -> void:
	ev_id += 1
	event = false
	cat.rear = false
	cat.swipe_t = 0.0
	cat.zoom = false


# ================================================================== input
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		_ptr = e.position
		_ptr_mouse = e.device != InputEvent.DEVICE_ID_EMULATION
		if _ptr_mouse or held:
			set_aim(_ptr)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_ptr = e.position
			_ptr_mouse = e.device != InputEvent.DEVICE_ID_EMULATION
			_pointer_down(e.position)
		else:
			if held and state == "pour" and press_poured == 0:
				_spawn_one()       # แตะสั้นๆ = ริน 1 เม็ด
			held = false


func _ray(p: Vector2) -> Array:
	return [camera.project_ray_origin(p), camera.project_ray_normal(p)]


static func _ray_sphere(o: Vector3, d: Vector3, c: Vector3, r: float) -> bool:
	var oc := o - c
	var b := oc.dot(d)
	var cc := oc.dot(oc) - r * r
	var h := b * b - cc
	return h >= 0.0 and (-b + sqrt(h)) >= 0.0


func _pointer_down(p: Vector2) -> void:
	var r := _ray(p)
	for it in food.items:
		if not it.gone and _ray_sphere(r[0], r[1], it.body.global_position, 0.24):
			flick_item(it)
			return
	if mouse.visible and _ray_sphere(r[0], r[1], mouse.global_position + Vector3(0, 0.12 * 1.45, 0), 0.38 * 1.45):
		chase_mouse()
		return
	if cat.ray_hits(r[0], r[1]):
		pet_cat()
		return
	for k in cats:
		if k != cat and k.ray_hits(r[0], r[1]):
			_pet_roamer(k)
			return
	set_aim(p)
	if state != "pour":
		return
	held = true
	ui.show_hint(false)
	pour_delay = 0.05 if _ptr_mouse else 0.15
	pour_hold = 0.0
	press_poured = 0


## ปล่อยของ 1 ชิ้นจากที่ตัก (ส่วนใหญ่เป็นเม็ด บางทีหลุดลูกบอล/แคทนิปมา)
func _spawn_one() -> void:
	var lv := L()
	var cap: int = lv.target * 2 + 25
	if poured >= cap:
		if scoop.kib.visible:
			scoop.kib.visible = false
			say("อาหารในที่ตักหมดแล้ว")
		return
	var h: float = lv.h
	var fish := randf() < 0.07 + 0.04 * save.tier("lucky")
	var sp := 0.035 * food.spread
	var pos := Vector3(aim.x + randf_range(-sp, sp), h + randf_range(-0.03, 0.03), aim.z + randf_range(-sp, sp))
	var r := randf()
	var n_live := food.live_items()
	press_poured += 1
	if level >= 1 and n_live < 3 and r < 0.03:
		food.spawn_item("bone", pos)
	elif level >= 2 and n_live < 3 and r < 0.055:
		food.spawn_item("rotten", pos)
	elif food.spawn_kibble(pos, fish):
		poured += 1


func set_aim(p: Vector2) -> void:
	var r := _ray(p)
	var o: Vector3 = r[0]
	var d: Vector3 = r[1]
	if absf(d.y) < 1e-5:
		return
	var tt := (0.3 - o.y) / d.y
	if tt < 0.0:
		return
	var hit := o + d * tt
	aim.x = clampf(hit.x, -4.2, 4.2)
	aim.z = clampf(hit.z, -3.2, 3.6)


## สุ่มแมวที่มากินด่านนี้ (ไม่ซ้ำตัวเดิมติดกัน) ตัวเดิมกลับไปเดินเล่น
func _pick_eater() -> void:
	var pick: Cat = cats.filter(func(k): return k != cat).pick_random() if randf() < 0.75 else cat
	if pick == cat:
		return
	cat.set_roaming(true)
	cat.set_head_collider(true)
	cat.petting = false
	cat.rear = false
	cat.swipe_t = 0.0
	cat.flat_ears = 0.0
	cat = pick
	cat.set_roaming(false)
	cat.spot = -1


func _pet_roamer(k: Cat) -> void:
	if k.petting:
		return
	k.cancel_walk()
	k.petting = true
	sfx.purr()
	burst_at(screen_of(k.head_world() + Vector3(0, 0.5, 0)), 4)
	await wait(2.0)
	k.petting = false


func burst_at(p: Vector2, n: int) -> void:
	ui.burst("", n, p)


func pet_cat() -> void:
	var tn := now()
	if tn - last_pet < 2.5 or cat.eating or cat.is_walking() or event:
		sfx.meow(1.1)
		return
	last_pet = tn
	cat.petting = true
	sfx.purr()
	burst("", 5)
	say(GameData.PET_LINES.pick_random(), 2000)
	if state == "pour":
		patience = minf(1.0, patience + 0.18)
	await wait(2.0)
	cat.petting = false


# ================================================================== main loop
func _physics_process(delta: float) -> void:
	if state == "pour":
		var bm := bowl_motion(bowl_t)
		bowl.global_transform = Transform3D(Basis.from_euler(Vector3(bm.get("rx", 0.0), 0, bm.get("rz", 0.0)), EULER_ORDER_XYZ), Vector3(bm.x, 0, bm.z))
	else:
		var q := bowl.global_transform.basis.get_rotation_quaternion().slerp(Quaternion.IDENTITY, 0.03)   # ชามค่อยๆ กลับมาตั้งตรง
		bowl.global_transform = Transform3D(Basis(q), Vector3(bowl.global_position.x, 0, bowl.global_position.z))
	if state == "pour" or state == "settle":
		apply_forces(delta)
	for k in cats:
		k.sync_physics()


func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	_t += dt
	var t := _t
	var lv := L()

	# ----- เท -----
	if state == "pour":
		bowl_t += dt
		patience -= dt / (lv.patience * (1.0 + 0.2 * save.tier("treat")))
		var pouring := held and pour_delay <= 0.0
		if held and pour_delay > 0.0:
			pour_delay -= dt
		pour_hold = pour_hold + dt if pouring else 0.0
		var flow := smoothstep(0.0, 1.4, pour_hold)    # 0 = ริน, 1 = เทเต็มที่
		var h: float = lv.h
		scoop.node.position = Vector3(aim.x - 0.09, h + 0.2, aim.z)
		scoop.tilt.rotation.z = damp(scoop.tilt.rotation.z, -(0.78 + 0.55 * flow) if pouring else 0.0, 16.0, dt)
		scoop.ring.position = Vector3(aim.x, 0.012, aim.z)
		scoop.update_line(aim.x, h, aim.z)
		if pouring and scoop.tilt.rotation.z < -0.6:
			idle_t = 0.0
			pour_acc += dt * lerpf(2.5, 14.0, flow) * float(Food.TYPES[food.kind].rate)
			while pour_acc >= 1.0:
				pour_acc -= 1.0
				_spawn_one()
		else:
			idle_t += dt
			if idle_t > 6.0:
				idle_t = 0.0
				sfx.meow()
				say(GameData.IDLE_LINES.pick_random())
		if patience <= 0.0:
			patience = 0.0
			serve(true)
		_impatient_steps()
		# หนู (ด่าน 3 ขึ้นไป)
		if level >= 2 and mz_state == "off":
			mouse_t -= dt
			if mouse_t <= 0.0 and live.in_bowl >= 3:
				spawn_mouse()
				mouse_t = randf_range(7, 11)
		# มะขามมาข่วน/ปัดชาม (ด่าน 2 ขึ้นไป)
		if level >= 1 and not event and not cat.is_walking() and not cat.petting and mz_state == "off":
			scratch_t -= dt
			if scratch_t <= 0.0:
				if randf() < 0.6 or live.in_bowl < 4:
					scratch_screen()
				else:
					swat_bowl()
				scratch_t = randf_range(13, 20)
	update_mouse(dt, t)

	# ----- มะขาม -----
	cat.excite = clampf(float(live.in_bowl) / lv.target, 0.0, 1.0) if state == "pour" else 0.0
	cat.impatience = damp(cat.impatience, clampf((0.75 - patience) / 0.75, 0.0, 1.0) if state == "pour" else 0.0, 3.0, dt)
	cat.look_target = scoop.node.global_position if scoop.node.visible else camera.global_position
	for k in cats:
		if k == cat:
			k.animate(dt, t)
			continue
		k.roam(dt, bowl.global_position)
		k.face_target = bowl.global_position if state == "eat" and not k.is_walking() else null
		k.look_target = bowl.global_position if state == "eat" else camera.global_position
		k.animate(dt, t)
	var head_w := cat.head_world()

	# ----- พัดลม + ฝุ่นลมปลิวออกจากพัดลมตัวที่เปิด -----
	var bp := bowl.global_position
	var w := wind_now() if state == "pour" else 0.0
	if lv.get("wind", 0.0) != 0.0 and state != "menu":
		for f in fans:
			var on: bool = signf(w) == -f.side
			f.blades.rotation.z += dt * (absf(w) * 3.0 if on else 0.5)
	wind_dust.emitting = absf(w) >= 1.0
	if wind_dust.emitting:
		var dir := signf(w)
		wind_dust.position = Vector3(BOWL0.x - dir * 2.1, 0.85, BOWL0.z + 0.4)
		wind_dust.direction = Vector3(dir, 0, 0)
		wind_dust.initial_velocity_min = absf(w) * 0.35
		wind_dust.initial_velocity_max = absf(w) * 0.55

	# ----- วงรอบชาม + ตัวเลขบนพื้น -----
	var show_g := state == "ready" or state == "pour" or state == "settle" or state == "eat"
	gauge.set_visible(show_g)
	if show_g:
		var tg: int = lv.target
		var diff: int = live.in_bowl - tg
		var col := Color("2f9e57") if absi(diff) <= 1 else (Color("e5484d") if diff > 1 else Color("f26b1d"))
		var c := Vector3(bp.x, bowl.y1 + 0.03, bp.z)
		gauge.update(c, bowl.r1, float(live.in_bowl) / tg, col, Color("3a2418"), dt)
		gauge.label.text = "%d/%d" % [live.in_bowl, tg]
		gauge.label.modulate = col.darkened(0.15)
		gauge.label.position = Vector3(bp.x - bowl.r1 - 0.75, 0.18, bp.z + 0.1)

	# ----- เสียงกระทบ, หัวโดนเม็ด, คอมโบ -----
	for i in range(food.kibs.size() - 1, -1, -1):
		var k: Food.Kib = food.kibs[i]
		var tr := k.body.global_position
		if tr.y < -2.0:
			food.remove_kib(k)
			continue
		var sp := k.body.linear_velocity.length()
		var dv := k.last - sp
		if dv > 2.5:
			var near_bowl := Vector2(tr.x - bp.x, tr.z - bp.z).length() < 0.72 and tr.y < 0.4
			sfx.click(("kib" if tr.y > 0.12 and randf() < 0.5 else "bowl") if near_bowl else "floor", dv)
		if not k.hit_cat and sp > 3.0 and tr.distance_to(head_w) < 0.42:
			k.hit_cat = true
			if now() - last_bonk > 1.3 and state == "pour":
				last_bonk = now()
				cat.flat_ears = 0.7
				sfx.meow(1.35)
				say(GameData.BONK_LINES.pick_random(), 1800)
				patience = maxf(0.0, patience - 0.05)
		k.last = sp
		# คอมโบ: เม็ดลงกลางชามติดๆ กัน / หกพื้น = คอมโบหาย
		if state == "pour" or state == "settle":
			if not k.landed and tr.y - bp.y < bowl.y1 + 0.05 and kib_in_bowl(tr):
				k.landed = true
				if Vector2(tr.x - bp.x, tr.z - bp.z).length() < bowl.r1 * 0.45:
					set_combo(combo + 1)
					combo_pts += combo_mult()
			elif not k.spilled and tr.y < 0.12 and not kib_in_bowl(tr):
				k.spilled = true
				if not k.swatted:
					if combo >= 3:
						pop_at(Vector3(tr.x, 0.4, tr.z), "หก! คอมโบหาย", Color("5aa9e6"))
					if combo > 0:
						set_combo(0)
	for i in range(food.items.size() - 1, -1, -1):
		var it: Food.Item = food.items[i]
		if it.body.global_position.y < -2.0:
			food.remove_item(it)
			continue
		var sp := it.body.linear_velocity.length()
		if it.last - sp > 2.5:
			sfx.click("floor", it.last - sp)
		it.last = sp
	food.animate_items(t)
	food.sync_visuals()

	# ----- HUD -----
	hud_t -= dt
	if hud_t <= 0.0 and (state == "pour" or state == "settle" or state == "eat"):
		hud_t = 0.12
		live = bowl_state()
		update_hud()

	room.wall_heart.scale = Vector3.ONE * 1.1 * (1.0 + 0.08 * pow(maxf(0.0, sin(t * 3.0)), 6.0))

	# ----- กล้องตามชาม/มะขาม -----
	cam_focus.x = damp(cam_focus.x, bp.x * 0.7 + cat.position.x * 0.3, 2.2, dt)
	cam_focus.z = damp(cam_focus.z, bp.z * 0.75 + cat.position.z * 0.25, 2.2, dt)
	cam_look.x = cam_focus.x
	cam_look.z = cam_focus.z
	var cp := cam_look + cam_offset
	if state == "menu":
		cp.x += sin(t * 0.25) * 1.2
	camera.look_at_from_position(cp, cam_look)
	if shake > 0.0:
		camera.position += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 0.12
		shake = maxf(0.0, shake - dt * 1.5)
	if (held or _ptr_mouse) and state == "pour":
		set_aim(_ptr)

	if ui.bubble_visible():
		ui.place_bubble(head_screen())
