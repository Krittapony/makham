class_name Cat
extends Node3D
## มะขาม: แมวลายเสือเทาน้ำตาล + แต้มส้ม + อก/ท้อง/เท้าขาว
## ทั้งตัวสร้างจากรูปทรงง่ายๆ ปรับสี/ขนาดได้ในฟังก์ชัน _build_*

# ---- สถานะการเคลื่อนไหว (ตั้งค่าจาก main.gd)
var swipe_t := 0.0
var rear := false
var rear_a := 0.0
var zoom := false
var eating := false
var petting := false
var jump := -1.0
var flat_ears := 0.0
var face_target: Variant = null   # Vector3 หรือ null
var look_target := Vector3.ZERO   # มองตรงไหน (ตัก/กล้อง)

var target: Variant = null        # Vector3 หรือ null
var _stop := 0.06
var _walk_tok := 0
var speed := 0.0
var _phase := 0.0
var _eat := 0.0
var _blink_t := 0.0
var _next_blink := 2.0
var _ear_t := 0.0
var _ear_idx := 0
var _next_ear := 3.0
var excite := 0.0
var impatience := 0.0          # 0..1 ยิ่งรอนาน หูยิ่งลู่ หางยิ่งฟาด ตายิ่งหรี่ (แทนแถบ "รอได้อีก")

# ---- ชิ้นส่วน
var rig: Node3D
var body_vis: Node3D
var legs: Array[Node3D] = []
var neck: Node3D
var head: Node3D
var eyes: Array[Node3D] = []
var ears: Array[Node3D] = []
var tail_root: Node3D
var tail_segs: Array[Node3D] = []
var collar: Node3D
var bow: Node3D
var crown: Node3D

# ---- ร่างจากโมเดล Blender (null = มะขามแบบเดิมที่สร้างจากรูปทรง)
var cat_name := "มะขาม"
var skin: Node3D
var _skel: Skeleton3D
var _bones := {}                 # ชื่อกระดูก -> [index, rest rotation, rest global basis]

# ---- ตอนไม่ได้เป็นตัวที่กิน: เดินเล่นในห้อง
const SPOTS := [Vector3(3.6, 0, -2.6), Vector3(1.5, 0, -3.0), Vector3(-3.5, 0, -2.6), Vector3(-2.2, 0, -3.0),
	Vector3(-3.6, 0, 0.6), Vector3(3.8, 0, 1.8), Vector3(-3.0, 0, 2.4), Vector3(-1.2, 0, -2.4)]
var roaming := false
var others: Array = []           # แมวตัวอื่น (ไม่ไปจุดเดียวกัน)
var spot := -1
var _route: Array[Vector3] = []
var _rest := 0.0

# ---- ฟิสิกส์ (ตัว + หัว ให้เม็ดอาหารเด้งออก)
var body_phys: AnimatableBody3D
var head_phys: AnimatableBody3D
var _head_shape: CollisionShape3D


func _ready() -> void:
	rotation_order = EULER_ORDER_XYZ
	_build()


func _fur(color_or_tex: Variant, sheen := Color(1, 0.953, 0.902)) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.roughness = 0.85
	m.rim_enabled = true
	m.rim = 0.6
	m.rim_tint = 0.35
	if color_or_tex is Texture2D:
		m.albedo_texture = color_or_tex
	else:
		m.albedo_color = MK.c(color_or_tex)
		m.normal_enabled = true
		m.normal_texture = MK.tex("res://assets/textures/fur_normal.png")
		m.normal_scale = 0.8
		m.uv1_scale = Vector3(4, 2, 1)
	return m


func _build() -> void:
	var fur := _fur(MK.tex("res://assets/textures/fur_body.png"))
	var head_m := _fur(MK.tex("res://assets/textures/fur_head.png"))
	var leg_m := _fur(MK.tex("res://assets/textures/fur_leg.png"))
	var orange := _fur(0xdc8f4a)
	var grey := _fur(0x8a7c6c)
	var dark_fur := _fur(0x3f342c)
	var cream := _fur(0xf8f4ee)
	var pink := MK.mat(0xf2a3ad, 0.6)
	var dark := MK.mat(0x5a3530)
	var shine := MK.mat(0xffffff, 1.0, {"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED})

	rig = MK.group(self)
	# ลำตัว: ทรงกลมหมุนให้ขั้วชี้หน้า-หลัง แล้วยืดตามแกนโลก
	body_vis = MK.group(rig, {"y": 0.62})
	body_vis.scale = Vector3(0.78, 0.72, 1.25)
	MK.add(body_vis, MK.sphere(0.5, 48, 32), fur, {"rx": PI / 2})
	MK.add(rig, MK.sphere(0.3, 32, 24), cream, {"y": 0.66, "z": 0.42, "sx": 0.95, "sy": 1.05, "sz": 0.75})
	for s in [-1, 1]:
		MK.add(rig, MK.sphere(0.24, 32, 24), orange if s > 0 else grey, {"x": s * 0.22, "y": 0.55, "z": -0.38, "sx": 0.8, "sz": 1.1})
	for p in [[0.2, 0.5, 0.4], [-0.2, 0.5, 0.4], [0.2, 0.5, -0.4], [-0.2, 0.5, -0.4]]:
		var pivot := MK.group(rig, {"x": p[0], "y": p[1], "z": p[2]})
		MK.add(pivot, MK.capsule(0.095, 0.32), leg_m, {"y": -0.24})
		MK.add(pivot, MK.sphere(0.11, 20, 16), cream, {"y": -0.44, "z": 0.04, "sy": 0.65, "sz": 1.25})
		legs.append(pivot)

	# หัว
	neck = MK.group(rig, {"y": 0.95, "z": 0.5})
	head = MK.group(neck, {"y": 0.08, "z": 0.12, "s": 1.08})
	MK.add(head, MK.sphere(0.36, 48, 32), head_m, {"sx": 1.08, "sy": 0.95, "sz": 0.95})
	for s in [-1, 1]:
		MK.add(head, MK.sphere(0.2, 32, 24), orange if s < 0 else grey, {"x": s * 0.17, "y": -0.1, "z": 0.12, "sx": 1.1, "sy": 0.85, "sz": 0.9})
		MK.add(head, MK.sphere(0.1, 24, 16), cream, {"x": s * 0.075, "y": -0.1, "z": 0.3, "sy": 0.85, "sz": 0.8})
	MK.add(head, MK.sphere(0.08, 20, 16), cream, {"y": -0.19, "z": 0.26, "sy": 0.7})
	MK.add(head, MK.sphere(0.032, 16, 12), pink, {"y": -0.045, "z": 0.352, "sx": 1.3, "sy": 0.8, "sz": 0.8})
	MK.add(head, MK.sphere(0.012, 10, 8), dark, {"x": 0.03, "y": -0.045, "z": 0.378, "cast": false})
	var mouth := MK.torus(0.03, 0.007, 6, 16, PI)
	for s in [-1, 1]:
		MK.add(head, mouth, dark, {"x": s * 0.03, "y": -0.105, "z": 0.372, "rz": PI, "cast": false})

	# ตา (โตๆ น่ารัก)
	var iris := MK.mat(0xffffff, 0.35, {"albedo_texture": MK.tex("res://assets/textures/iris.png")})
	var pupil := MK.mat(0x0d0a0a, 1.0, {"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED})
	var cornea := MK.mat(0xffffff, 0.0, {"transparency": BaseMaterial3D.TRANSPARENCY_ALPHA, "albedo_color": Color(1, 1, 1, 0.14),
		"metallic_specular": 1.0, "clearcoat_enabled": true, "clearcoat": 1.0})
	for s in [-1, 1]:
		var eg := MK.group(head, {"x": s * 0.145, "y": 0.03, "z": 0.283, "ry": s * 0.22})
		var ei := MK.group(eg, {"s": 1.22})
		MK.add(ei, MK.sphere(0.075, 32, 24), MK.mat(0x3a3416, 0.4), {"sz": 0.6, "cast": false})
		MK.add(ei, MK.disc(0.07, 40), iris, {"z": 0.046, "cast": false})
		MK.add(ei, MK.disc(0.03, 32), pupil, {"z": 0.047, "sx": 0.78, "sy": 1.18, "cast": false})
		MK.add(ei, MK.sphere(0.077, 32, 24), cornea, {"sz": 0.7, "cast": false})
		MK.add(ei, MK.sphere(0.017, 12, 8), shine, {"x": 0.022, "y": 0.027, "z": 0.052, "cast": false})
		MK.add(ei, MK.sphere(0.008, 10, 8), shine, {"x": -0.02, "y": -0.022, "z": 0.051, "cast": false})
		eyes.append(eg)
	var blush := MK.mat(0xff7f9f, 1.0, {"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED,
		"transparency": BaseMaterial3D.TRANSPARENCY_ALPHA, "albedo_color": Color(1, 0.5, 0.62, 0.45)})
	for s in [-1, 1]:
		MK.add(head, MK.disc(0.05, 24), blush, {"x": s * 0.2, "y": -0.08, "z": 0.302, "ry": s * 0.45, "sy": 0.62, "cast": false})
	# หู
	for s in [-1, 1]:
		var ear := MK.group(head, {"x": s * 0.2, "y": 0.25, "z": -0.02, "rx": -0.15, "rz": -s * 0.35})
		MK.add(ear, MK.cone(0.13, 0.28), orange if s < 0 else grey, {"y": 0.1, "sz": 0.55})
		MK.add(ear, MK.cone(0.085, 0.2), pink, {"y": 0.08, "z": 0.035, "sz": 0.4})
		ears.append(ear)
	# หนวด
	var wh := MK.mat(0xffffff, 1.0, {"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED})
	for s in [-1, 1]:
		for dy in [-0.03, 0.0, 0.03]:
			MK.segment(head, Vector3(s * 0.13, -0.1 + dy, 0.33), Vector3(s * 0.5, -0.06 + dy * 2.2, 0.26), 0.0025, wh)
	# หาง
	tail_root = MK.group(rig, {"y": 0.72, "z": -0.6, "rx": -1.2})
	var tp: Node3D = tail_root
	for i in 10:
		var g := MK.group(tp, {"y": 0.0 if i == 0 else 0.11})
		var m: Material = orange if i < 2 else (dark_fur if (i == 9 or i % 2 == 1) else grey)
		MK.add(g, MK.sphere(0.085 - i * 0.0035, 16, 12), m, {"sy": 1.4})
		tail_segs.append(g)
		tp = g
	_build_cosmetics()
	_build_physics()


func _build_cosmetics() -> void:
	collar = MK.group(rig, {"y": 0.8, "z": 0.56, "rx": 0.9})
	MK.add(collar, MK.torus(0.27, 0.035, 12, 48), MK.mat(0xe53950, 0.5), {"rx": PI / 2})
	MK.add(collar, MK.sphere(0.065, 20, 16), MK.mat(0xffcc33, 0.2, {"metallic": 0.9, "clearcoat_enabled": true}), {"y": -0.05, "z": 0.29})
	MK.add(collar, MK.torus(0.03, 0.008, 6, 16), MK.mat(0x6b4a10), {"y": -0.05, "z": 0.355, "cast": false})
	bow = MK.group(ears[1], {"x": 0.02, "y": 0.05, "z": 0.05})
	var bow_m := MK.mat(0xf26b1d, 0.45)
	for s in [-1, 1]:
		MK.add(bow, MK.sphere(0.06, 16, 12), bow_m, {"x": s * 0.06, "sx": 1.2, "sy": 0.75, "sz": 0.45, "rz": s * 0.3})
	MK.add(bow, MK.sphere(0.03, 12, 10), bow_m)
	crown = MK.group(head, {"x": -0.03, "y": 0.31, "z": -0.03, "rz": 0.18, "s": 1.35})
	var gold := MK.mat(0xffd34d, 0.22, {"metallic": 0.85, "clearcoat_enabled": true, "cull_mode": BaseMaterial3D.CULL_DISABLED})
	var band := MK.cyl(0.12, 0.11, 0.07, 24)
	band.cap_top = false
	band.cap_bottom = false
	MK.add(crown, band, gold)
	for i in 5:
		var a := float(i) / 5.0 * TAU
		MK.add(crown, MK.cone(0.03, 0.07, 8), gold, {"x": sin(a) * 0.115, "y": 0.065, "z": cos(a) * 0.115})
		MK.add(crown, MK.sphere(0.016, 8, 6), MK.mat(0xff4f86 if i % 2 == 1 else 0x58c7ff, 0.2), {"x": sin(a) * 0.122, "z": cos(a) * 0.122, "cast": false})


func apply_cosmetics(wear: Dictionary) -> void:
	collar.visible = bool(wear.get("collar", false))
	bow.visible = bool(wear.get("bow", false))
	crown.visible = bool(wear.get("crown", false))


func _build_physics() -> void:
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.45
	body_phys = AnimatableBody3D.new()
	body_phys.sync_to_physics = false
	body_phys.top_level = true
	body_phys.physics_material_override = pm
	for z in [0.28, -0.28]:
		var cs := CollisionShape3D.new()
		var sp := SphereShape3D.new()
		sp.radius = 0.34
		cs.shape = sp
		cs.position = Vector3(0, 0.62, z)
		body_phys.add_child(cs)
	add_child(body_phys)
	head_phys = AnimatableBody3D.new()
	head_phys.sync_to_physics = false
	head_phys.top_level = true
	head_phys.physics_material_override = pm
	_head_shape = CollisionShape3D.new()
	var hs := SphereShape3D.new()
	hs.radius = 0.3
	_head_shape.shape = hs
	head_phys.add_child(_head_shape)
	add_child(head_phys)


## เปลี่ยนร่างเป็นโมเดล .glb (ซ่อนชิ้นส่วนของมะขาม แต่ใช้โครง/ท่าทางเดิมทั้งหมด)
func set_skin(glb: String, nm: String) -> void:
	cat_name = nm
	for g in rig.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).visible = false
	skin = (load(glb) as PackedScene).instantiate()
	rig.add_child(skin)
	for mi in skin.find_children("*", "MeshInstance3D", true, false):
		_fix_colors(mi)
		var m := (mi as MeshInstance3D).get_active_material(0)
		if m is BaseMaterial3D:
			m = m.duplicate()
			m.vertex_color_use_as_albedo = true
			m.albedo_color = Color.WHITE
			m.roughness = 0.85
			m.rim_enabled = true
			m.rim = 0.25
			(mi as MeshInstance3D).material_override = m
	var ap := skin.find_children("*", "AnimationPlayer", true, false)
	if not ap.is_empty():
		(ap[0] as AnimationPlayer).stop()      # ขยับกระดูกเองจากสถานะเดียวกับมะขาม
	_skel = skin.find_children("*", "Skeleton3D", true, false)[0]
	for i in _skel.get_bone_count():
		_bones[_skel.get_bone_name(i)] = [i, _skel.get_bone_rest(i).basis.get_rotation_quaternion(), _skel.get_bone_global_rest(i).basis.orthonormalized()]


## สีใน glb เป็นค่า linear แต่ renderer แบบ Compatibility ใช้ตรงๆ เหมือน sRGB (ส้มเป็นแดง เทาเป็นดำ) แปลงครั้งเดียวตอนโหลด
static func _fix_colors(mi: MeshInstance3D) -> void:
	var src := mi.mesh as ArrayMesh
	var dst := ArrayMesh.new()
	for i in src.get_surface_count():
		var arr := src.surface_get_arrays(i)
		var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
		for j in cols.size():
			cols[j] = cols[j].linear_to_srgb()
		arr[Mesh.ARRAY_COLOR] = cols
		dst.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		dst.surface_set_material(i, src.surface_get_material(i))
	mi.mesh = dst


## หมุนกระดูกรอบแกนของตัวแมว (x = ก้ม/เงย/เหวี่ยงขา, y = หันซ้ายขวา, z = เอียง) ทับท่ายืนปกติ
func _bone(n: String, rx: float, ry := 0.0, rz := 0.0) -> void:
	var b: Array = _bones.get(n, [])
	if b.is_empty():
		return
	var inv: Basis = b[2].inverse()
	var q := Quaternion(inv * Vector3.RIGHT, rx) * Quaternion(inv * Vector3.UP, ry) * Quaternion(inv * Vector3.BACK, rz)
	_skel.set_bone_pose_rotation(b[0], b[1] * q)


func _pose_skin(t: float) -> void:
	var names := ["leg.FL", "leg.FR", "leg.BL", "leg.BR"]
	for i in 4:
		_bone(names[i], legs[i].rotation.x, 0.0, legs[i].rotation.z)
	_bone("neck", (neck.rotation.x) * 0.55, neck.rotation.y * 0.6)
	_bone("head", (neck.rotation.x) * 0.45 + (0.95 - neck.position.y) * 0.6, neck.rotation.y * 0.4, head.rotation.z)
	_bone("ear.L", ears[0].rotation.x + 0.15)
	_bone("ear.R", ears[1].rotation.x + 0.15)
	var lift := tail_root.rotation.x + 1.2
	for i in 6:
		var seg: Node3D = tail_segs[mini(i + 2, tail_segs.size() - 1)]
		_bone("tail.%d" % (i + 1), -lift * 0.25, seg.rotation.z * 1.4)
	var br := 1.0 + sin(t * 2.6) * 0.012
	skin.scale = Vector3(1.0, br, 1.0)


# ------------------------------------------------------------------ เดินเล่น (ตอนไม่ได้เป็นตัวที่กิน)
func set_roaming(on: bool) -> void:
	roaming = on
	_route.clear()
	cancel_walk()
	eating = false
	excite = 0.0
	impatience = 0.0
	_rest = randf_range(0.5, 3.0) if on else 0.0


func roam(dt: float, bowl: Vector3) -> void:
	if target != null or petting:
		return
	if not _route.is_empty():
		var p: Vector3 = _route.pop_front()
		walk_to(p.x, p.z, 0.1 if _route.is_empty() else 0.3)
		return
	_rest -= dt
	if _rest > 0.0:
		return
	_rest = randf_range(5.0, 12.0)
	var taken := others.map(func(o): return o.spot)
	var free := range(SPOTS.size()).filter(func(k): return k != spot and not taken.has(k))
	if free.is_empty():
		return
	spot = free.pick_random()
	var goal: Vector3 = SPOTS[spot] + Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.2, 0.2))
	if _near_line(position, goal, bowl, 2.0):       # อ้อมหลังห้อง ไม่เดินผ่านชาม
		var sa := signf(position.x) if absf(position.x) > 0.01 else 1.0
		var sb := signf(goal.x) if absf(goal.x) > 0.01 else sa
		_route.append(Vector3(sa * 3.4, 0, -2.3))
		if sa != sb:
			_route.append(Vector3(sb * 3.4, 0, -2.3))
	_route.append(goal)


static func _near_line(a: Vector3, b: Vector3, c: Vector3, r: float) -> bool:
	var ab := Vector2(b.x - a.x, b.z - a.z)
	var l2 := ab.length_squared()
	if l2 < 1e-4:
		return false
	var tt := clampf(Vector2(c.x - a.x, c.z - a.z).dot(ab) / l2, 0.0, 1.0)
	return (Vector2(a.x, a.z) + ab * tt).distance_to(Vector2(c.x, c.z)) < r


func set_head_collider(on: bool) -> void:
	_head_shape.set_deferred("disabled", not on)


## เรียกจาก _physics_process ของ main: ให้ตัวชนตามท่าทางแมว
func sync_physics() -> void:
	body_phys.global_transform = Transform3D(Basis(Vector3.UP, rotation.y), Vector3(position.x, position.y + rig.position.y, position.z))
	head_phys.global_position = head.global_position


func head_world() -> Vector3:
	return head.global_position


# ------------------------------------------------------------------ เดิน
func walk_to(x: float, z: float, stop := 0.06) -> int:
	target = Vector3(clampf(x, -4.3, 4.3), 0, clampf(z, -3.3, 3.4))
	_stop = stop
	face_target = null
	_walk_tok += 1
	return _walk_tok


## เดินไปแล้วรอจนถึง: คืน false ถ้าโดนสั่งเดินไปที่อื่นก่อน
func walk(x: float, z: float, stop := 0.06) -> bool:
	var tok := walk_to(x, z, stop)
	while target != null and _walk_tok == tok:
		await get_tree().process_frame
	return _walk_tok == tok


func walk_path(pts: Array, stop := 0.06) -> bool:
	for i in pts.size():
		var p: Vector2 = pts[i]
		if not await walk(p.x, p.y, stop if i == pts.size() - 1 else 0.25):
			return false
	return true


func cancel_walk() -> void:
	target = null
	_walk_tok += 1


func is_walking() -> bool:
	return target != null


static func damp(a: float, b: float, k: float, dt: float) -> float:
	return a + (b - a) * (1.0 - exp(-k * dt))


func animate(dt: float, t: float) -> void:
	var moving := false
	if target != null:
		var tg: Vector3 = target
		var dx := tg.x - position.x
		var dz := tg.z - position.z
		var d := sqrt(dx * dx + dz * dz)
		if d > _stop:
			rotation.y = lerp_angle(rotation.y, atan2(dx, dz), 1.0 - exp(-7.0 * dt))
			speed = damp(speed, minf(1.7, d * 2.5 + 0.3) * (2.3 if zoom else 1.0), 6.0, dt)
			position.x += dx / d * speed * dt
			position.z += dz / d * speed * dt
			moving = true
		else:
			target = null
	if not moving:
		speed = damp(speed, 0.0, 10.0, dt)
	if face_target != null and not moving:
		var ft: Vector3 = face_target
		rotation.y = lerp_angle(rotation.y, atan2(ft.x - position.x, ft.z - position.z), 1.0 - exp(-6.0 * dt))

	var amt := clampf(speed / 1.2, 0.0, 1.0)
	_phase += dt * (4.0 + speed * 7.0)
	_eat = damp(_eat, 1.0 if eating else 0.0, 6.0, dt)
	var e := _eat

	var sw := sin(_phase) * 0.55 * amt
	legs[0].rotation.x = sw
	legs[3].rotation.x = sw
	rear_a = damp(rear_a, 1.0 if rear else 0.0, 6.0, dt)
	legs[0].rotation.z = 0.0
	if swipe_t > 0.0:      # ตะปบ/ข่วน ด้วยขาหน้าขวา
		swipe_t -= dt
		var k := sin(clampf(1.0 - swipe_t / 0.32, 0.0, 1.0) * PI)
		legs[0].rotation.x = -1.8 * k - 0.6 * rear_a
		legs[0].rotation.z = 0.3 * k
	elif rear_a > 0.05:
		legs[0].rotation.x = -0.9 * rear_a
	legs[1].rotation.x = -sw
	legs[2].rotation.x = -sw

	var jy := 0.0
	if jump >= 0.0:
		jump += dt / 0.55
		if jump >= 1.0:
			jump = -1.0
		else:
			var k := sin(jump * PI)
			jy = k * 0.55
			for i in 4:
				legs[i].rotation.x += (-0.6 if i < 2 else 0.6) * k
			rig.rotation.x = -0.15 * cos(jump * PI)
	if jump < 0.0:
		rig.rotation.x = damp(rig.rotation.x, 0.12 * e - 0.5 * rear_a, 8.0, dt)
	rig.position.y = absf(sin(_phase)) * 0.045 * amt + jy + 0.2 * rear_a
	rig.position.x = sin(t * 90.0) * 0.004 if petting else 0.0
	var br := 1.0 + sin(t * 2.6) * 0.012
	body_vis.scale = Vector3(0.78, 0.72 * br, 1.25)

	var yaw := 0.0
	var pitch := 0.0
	if not eating and amt < 0.3:
		var p := to_local(look_target)
		yaw = clampf(atan2(p.x, p.z), -0.9, 0.9)
		pitch = clampf(-atan2(p.y - 1.0, Vector2(p.x, p.z).length()) * 0.6, -0.5, 0.25)
	neck.rotation.x = damp(neck.rotation.x, pitch * (1.0 - e) + (0.75 + sin(t * 14.0) * 0.12) * e, 8.0, dt)
	neck.rotation.y = damp(neck.rotation.y, yaw, 5.0, dt)
	neck.position.y = damp(neck.position.y, 0.95 - 0.32 * e, 8.0, dt)
	head.rotation.z = damp(head.rotation.z, sin(t * 3.0) * 0.22 if petting else 0.0, 6.0, dt)

	_next_blink -= dt
	if _next_blink < 0.0:
		_blink_t = 0.15
		_next_blink = randf_range(2.0, 5.0)
	var open := 1.0
	if _blink_t > 0.0:
		_blink_t -= dt
		open = 0.1
	if petting:
		open = 0.22
	if flat_ears > 0.0:
		open = 0.15
	open = minf(open, 1.0 - 0.4 * impatience * (1.0 - e))
	for eg in eyes:
		eg.scale.y = damp(eg.scale.y, open, 25.0, dt)

	_next_ear -= dt
	if _next_ear < 0.0:
		_ear_t = 0.35
		_ear_idx = randi_range(0, 1)
		_next_ear = randf_range(2.5, 6.0)
	if _ear_t > 0.0:
		_ear_t -= dt
	if flat_ears > 0.0:
		flat_ears -= dt
	for i in 2:
		var tw := sin(_ear_t * 40.0) * 0.35 if (_ear_t > 0.0 and i == _ear_idx) else 0.0
		var ear_down := 0.9 if flat_ears > 0.0 else 0.65 * impatience
		ears[i].rotation.x = damp(ears[i].rotation.x, -0.15 + tw - ear_down, 20.0, dt)

	# ใจร้อน = หางฟาดเร็วและกว้าง
	var wag_speed := 7.0 if petting else (5.0 if amt > 0.3 else 2.2 + excite * 4.0 + impatience * 7.0)
	var wag_amp := 0.18 if petting else 0.1 + excite * 0.06 + impatience * 0.22
	tail_root.rotation.x = damp(tail_root.rotation.x, -1.2 + 0.45 * maxf(amt, excite), 4.0, dt)
	for i in tail_segs.size():
		tail_segs[i].rotation.x = 0.13 - 0.06 * amt
		tail_segs[i].rotation.z = sin(t * wag_speed - i * 0.45) * wag_amp
	if skin:
		_pose_skin(t)


## ตรวจว่ารังสีจากจอ (origin, dir) โดนตัวมะขามไหม (กล่องล่องหน 1.1×1.5×1.9)
func ray_hits(origin: Vector3, dir: Vector3) -> bool:
	var inv := global_transform.affine_inverse()
	var o := inv * origin - Vector3(0, 0.7, 0)
	var d := inv.basis * dir
	var half := Vector3(0.55, 0.75, 0.95)
	var tmin := -INF
	var tmax := INF
	for i in 3:
		if absf(d[i]) < 1e-6:
			if absf(o[i]) > half[i]:
				return false
		else:
			var t1 := (-half[i] - o[i]) / d[i]
			var t2 := (half[i] - o[i]) / d[i]
			tmin = maxf(tmin, minf(t1, t2))
			tmax = minf(tmax, maxf(t1, t2))
	return tmax >= maxf(tmin, 0.0)
