class_name Food
extends Node3D
## เม็ดอาหาร ปลาทอง และของที่ไม่ใช่อาหาร (ก้างปลา/ปลาเน่า) แต่ละชิ้นเป็น RigidBody3D
## ภาพของเม็ดวาดรวดเดียวด่วย MultiMesh (เร็วบนเว็บ)

const MAXK := 240
const MAX_FISH := 60
const KS := Props.KS

## ชนิดอาหารของแต่ละด่าน (ตั้งใน game_data.gd ด้วย key "food")
## s = ขนาด, rate = ไหลเร็วแค่ไหนเทียบเม็ดปกติ, bounce/fric = เด้ง/ฝืด, hue/l = สี
const TYPES := {
	"kib": {"name": "", "s": 1.0, "rate": 1.0, "bounce": 0.3, "fric": 0.7, "hue": 0.068, "l": 0.2},
	"mini": {"name": "เม็ดจิ๋ว", "s": 0.62, "rate": 1.5, "bounce": 0.3, "fric": 0.6, "hue": 0.085, "l": 0.34},
	"chunk": {"name": "เม็ดใหญ่", "s": 1.5, "rate": 0.55, "bounce": 0.1, "fric": 0.9, "hue": 0.055, "l": 0.15},
	"round": {"name": "เม็ดกลม", "s": 1.0, "rate": 1.0, "bounce": 0.35, "fric": 0.3, "hue": 0.035, "l": 0.27, "round": true},
}


class Kib:
	var body: RigidBody3D
	var fish := false
	var last := 2.0
	var hit_cat := false
	var landed := false
	var spilled := false
	var swatted := false
	var color := Color.WHITE
	var scale := 1.0
	var is_round := false


class Item:
	var type := "bone"
	var flies: Node3D
	var body: RigidBody3D
	var gone := false
	var last := 2.0


var kibs: Array[Kib] = []
var items: Array[Item] = []
var kib_mesh: ArrayMesh
var spread := 1.0          # ที่ตักรุ่นโปร = เม็ดกระจายน้อยลง
var mat_tier := 0
var kind := "kib"
var _shapes := {}

var _kib_mm: MultiMeshInstance3D
var _fish_mm: MultiMeshInstance3D
var _round_mm: MultiMeshInstance3D
var _kib_shape: CylinderShape3D
var _fish_shape: BoxShape3D
var _bone_mat: StandardMaterial3D
var _rot_mat: StandardMaterial3D
var _rot_spot: StandardMaterial3D
var _fly_mat: StandardMaterial3D


func _ready() -> void:
	kib_mesh = Props.kibble_mesh()
	_kib_mm = _make_mm(kib_mesh, Props.kibble_material(), MAXK, true)
	_fish_mm = _make_mm(Props.fish_mesh(), Props.fish_material(), MAX_FISH, false)
	_round_mm = _make_mm(MK.sphere(0.046 * KS, 14, 10), Props.kibble_material(), MAXK, true)
	_kib_shape = CylinderShape3D.new()
	_kib_shape.radius = 0.052 * KS
	_kib_shape.height = 0.048 * KS
	for k in TYPES:
		var t: Dictionary = TYPES[k]
		if t.get("round", false):
			var sp := SphereShape3D.new()
			sp.radius = 0.046 * KS * t.s
			_shapes[k] = sp
		else:
			var cy := CylinderShape3D.new()
			cy.radius = 0.052 * KS * t.s
			cy.height = 0.048 * KS * t.s
			_shapes[k] = cy
	_fish_shape = BoxShape3D.new()
	_fish_shape.size = Vector3(0.144, 0.046, 0.08) * KS
	_bone_mat = MK.mat(0xf1ead8, 0.6)
	_rot_mat = MK.mat(0x8a9a6a, 0.9)
	_rot_spot = MK.mat(0x4f5a34, 1.0)
	_fly_mat = MK.mat(0x1a1a1a, 0.4)


func _make_mm(mesh: Mesh, m: Material, n: int, colors: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors
	mm.mesh = mesh
	mm.instance_count = n
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	mi.custom_aabb = AABB(Vector3(-20, -5, -20), Vector3(40, 20, 40))
	add_child(mi)
	return mi


func _body(p: Vector3, shape: Shape3D, mass: float, bounce: float, friction: float, ang_damp: float) -> RigidBody3D:
	var b := RigidBody3D.new()
	b.mass = mass
	b.continuous_cd = true
	b.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	b.angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	b.linear_damp = 0.05
	b.angular_damp = ang_damp
	var pm := PhysicsMaterial.new()
	pm.bounce = bounce
	pm.friction = friction
	b.physics_material_override = pm
	var cs := CollisionShape3D.new()
	cs.shape = shape
	b.add_child(cs)
	b.position = p
	add_child(b)
	return b


static func _hsl(h: float, s: float, l: float) -> Color:
	var c := (1.0 - absf(2.0 * l - 1.0)) * s
	var hp := fposmod(h, 1.0) * 6.0
	var x := c * (1.0 - absf(fmod(hp, 2.0) - 1.0))
	var rgb := Vector3(c, x, 0) if hp < 1 else Vector3(x, c, 0) if hp < 2 else Vector3(0, c, x) if hp < 3 \
		else Vector3(0, x, c) if hp < 4 else Vector3(x, 0, c) if hp < 5 else Vector3(c, 0, x)
	var m := l - c / 2.0
	return Color(rgb.x + m, rgb.y + m, rgb.z + m)


func fish_count() -> int:
	var n := 0
	for k in kibs:
		if k.fish:
			n += 1
	return n


func spawn_kibble(p: Vector3, fish: bool) -> bool:
	if kibs.size() >= MAXK or (fish and fish_count() >= MAX_FISH):
		return false
	var t: Dictionary = TYPES[kind]
	var rnd: bool = t.get("round", false) and not fish
	var shape: Shape3D = _fish_shape if fish else _shapes[kind]
	var mass := 0.015 if fish else 0.012 * pow(t.s, 3.0)
	var b := _body(p, shape, mass, (0.3 if fish else t.bounce) - 0.06 * mat_tier, 0.7 if fish else t.fric, 0.25 if rnd else 0.5)
	b.rotation = Vector3(randf() * 6.3, randf() * 6.3, randf() * 6.3)
	b.linear_velocity = Vector3(randf_range(-0.3, 0.3) * spread, randf_range(-1.5, -0.5), randf_range(-0.3, 0.3) * spread)
	b.angular_velocity = Vector3(randf_range(-12, 12), randf_range(-12, 12), randf_range(-12, 12))
	var k := Kib.new()
	k.body = b
	k.fish = fish
	k.is_round = rnd
	k.color = _hsl(t.hue + randf_range(-0.012, 0.012), 0.62 + randf_range(-0.1, 0.1), t.l + randf_range(-0.05, 0.06))
	k.scale = randf_range(0.93, 1.07) * (1.0 if fish or rnd else t.s)
	kibs.append(k)
	return true


func remove_kib(k: Kib) -> void:
	kibs.erase(k)
	k.body.queue_free()


func clear_kibs() -> void:
	for k in kibs:
		k.body.queue_free()
	kibs.clear()


## ของที่ไม่ใช่อาหาร หลุดมาจากที่ตัก: "bone" = ก้างปลา, "rotten" = ปลาเน่า (มีแมลงวันบินวน)
func spawn_item(type: String, p: Vector3) -> void:
	var it := Item.new()
	it.type = type
	if type == "bone":
		var bx := BoxShape3D.new()
		bx.size = Vector3(0.26, 0.05, 0.1)
		it.body = _body(p, bx, 0.006, 0.15, 0.8, 0.6)
		MK.add(it.body, MK.cyl(0.008, 0.008, 0.2, 8), _bone_mat, {"rz": PI / 2})              # กระดูกสันหลัง
		for i in 5:
			MK.add(it.body, MK.cyl(0.005, 0.003, 0.09 - i * 0.01, 6), _bone_mat, {"x": -0.06 + i * 0.03, "rx": PI / 2})
		MK.add(it.body, MK.sphere(0.04, 12, 8), _bone_mat, {"x": -0.12, "sy": 0.45, "sz": 0.8})  # หัว
		MK.add(it.body, MK.sphere(0.008, 6, 4), _fly_mat, {"x": -0.13, "y": 0.016, "z": 0.015})   # ตา
		for sd in [-1, 1]:
			MK.add(it.body, MK.box(0.05, 0.008, 0.012), _bone_mat, {"x": 0.12, "z": sd * 0.016, "ry": sd * 0.6})  # หาง
	else:
		var bx := BoxShape3D.new()
		bx.size = Vector3(0.3, 0.08, 0.15)
		it.body = _body(p, bx, 0.02, 0.05, 0.95, 0.8)
		var fish := MeshInstance3D.new()
		fish.mesh = Props.fish_mesh()
		fish.material_override = _rot_mat
		fish.scale = Vector3(2.2, 1.6, 2.2)
		it.body.add_child(fish)
		for sp in [[-0.03, 0.02], [0.03, -0.015], [0.0, 0.0]]:
			MK.add(it.body, MK.sphere(0.022, 8, 6), _rot_spot, {"x": sp[0] * 1.3, "y": 0.042, "z": sp[1], "sy": 0.4})
		it.flies = Node3D.new()
		it.flies.top_level = true      # ไม่หมุนตามตัวปลา
		it.body.add_child(it.flies)
		for i in 3:
			MK.add(it.flies, MK.sphere(0.017, 6, 4), _fly_mat, {"x": cos(i * 2.1) * 0.13, "y": 0.06 * i, "z": sin(i * 2.1) * 0.13})
	it.body.linear_velocity = Vector3(randf_range(-0.3, 0.3), -1, randf_range(-0.3, 0.3))
	it.body.angular_velocity = Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))
	items.append(it)


## แมลงวันบินวนเหนือปลาเน่า
func animate_items(t: float) -> void:
	for it in items:
		if it.flies:
			it.flies.global_position = it.body.global_position + Vector3(0, 0.14 + sin(t * 9.0) * 0.02, 0)
			it.flies.rotation.y = t * 7.0


func remove_item(it: Item) -> void:
	if not items.has(it):
		return
	items.erase(it)
	it.body.queue_free()


func clear_items() -> void:
	for it in items:
		it.body.queue_free()
	items.clear()


func live_items() -> int:
	var n := 0
	for it in items:
		if not it.gone:
			n += 1
	return n


## อัปเดตภาพของเม็ดทั้งหมด
func sync_visuals() -> void:
	var ki := 0
	var fi := 0
	var ri := 0
	var kmm := _kib_mm.multimesh
	var fmm := _fish_mm.multimesh
	var rmm := _round_mm.multimesh
	for k in kibs:
		var xf := k.body.global_transform
		xf.basis = xf.basis.orthonormalized().scaled_local(Vector3.ONE * k.scale)
		if k.fish:
			fmm.set_instance_transform(fi, xf)
			fi += 1
		elif k.is_round:
			rmm.set_instance_transform(ri, xf)
			rmm.set_instance_color(ri, k.color)
			ri += 1
		else:
			kmm.set_instance_transform(ki, xf)
			kmm.set_instance_color(ki, k.color)
			ki += 1
	kmm.visible_instance_count = ki
	fmm.visible_instance_count = fi
	rmm.visible_instance_count = ri
