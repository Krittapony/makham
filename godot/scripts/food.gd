class_name Food
extends Node3D
## เม็ดอาหาร ปลาทอง และของแปลกในถุง (ลูกบอลยาง/แคทนิป) แต่ละชิ้นเป็น RigidBody3D
## ภาพของเม็ดวาดรวดเดียวด่วย MultiMesh (เร็วบนเว็บ)

const MAXK := 240
const MAX_FISH := 60
const KS := Props.KS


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


class Item:
	var type := "ball"
	var body: RigidBody3D
	var gone := false
	var last := 2.0


var kibs: Array[Kib] = []
var items: Array[Item] = []
var kib_mesh: ArrayMesh
var spread := 1.0          # ที่ตักรุ่นโปร = เม็ดกระจายน้อยลง
var mat_tier := 0

var _kib_mm: MultiMeshInstance3D
var _fish_mm: MultiMeshInstance3D
var _kib_shape: CylinderShape3D
var _fish_shape: BoxShape3D
var _ball_mat: StandardMaterial3D
var _nip_mat: StandardMaterial3D
var _nip_dark: StandardMaterial3D
var _white: StandardMaterial3D


func _ready() -> void:
	kib_mesh = Props.kibble_mesh()
	_kib_mm = _make_mm(kib_mesh, Props.kibble_material(), MAXK, true)
	_fish_mm = _make_mm(Props.fish_mesh(), Props.fish_material(), MAX_FISH, false)
	_kib_shape = CylinderShape3D.new()
	_kib_shape.radius = 0.052 * KS
	_kib_shape.height = 0.048 * KS
	_fish_shape = BoxShape3D.new()
	_fish_shape.size = Vector3(0.144, 0.046, 0.08) * KS
	_ball_mat = MK.mat(0xff3b5c, 0.35, {"clearcoat_enabled": true, "clearcoat": 0.8})
	_nip_mat = MK.mat(0x5cbf4a, 0.7)
	_nip_dark = MK.mat(0x3e8f33)
	_white = MK.mat(0xffffff, 0.4)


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
	var b := _body(p, _fish_shape if fish else _kib_shape, 0.015 if fish else 0.012, 0.3 - 0.06 * mat_tier, 0.7, 0.5)
	b.rotation = Vector3(randf() * 6.3, randf() * 6.3, randf() * 6.3)
	b.linear_velocity = Vector3(randf_range(-0.3, 0.3) * spread, randf_range(-1.5, -0.5), randf_range(-0.3, 0.3) * spread)
	b.angular_velocity = Vector3(randf_range(-12, 12), randf_range(-12, 12), randf_range(-12, 12))
	var k := Kib.new()
	k.body = b
	k.fish = fish
	k.color = _hsl(0.068 + randf_range(-0.012, 0.012), 0.62 + randf_range(-0.1, 0.1), 0.2 + randf_range(-0.05, 0.06))
	k.scale = randf_range(0.93, 1.07)
	kibs.append(k)
	return true


func remove_kib(k: Kib) -> void:
	kibs.erase(k)
	k.body.queue_free()


func clear_kibs() -> void:
	for k in kibs:
		k.body.queue_free()
	kibs.clear()


func spawn_item(type: String, p: Vector3) -> void:
	var it := Item.new()
	it.type = type
	var shape: Shape3D
	if type == "ball":
		var sp := SphereShape3D.new()
		sp.radius = 0.075
		shape = sp
		it.body = _body(p, shape, 0.009, 0.88, 0.5, 0.15)
		MK.add(it.body, MK.sphere(0.075, 24, 16), _ball_mat)
		MK.add(it.body, MK.torus(0.075, 0.009, 6, 32), _white, {"rx": PI / 2})
	else:
		var bx := BoxShape3D.new()
		bx.size = Vector3(0.156, 0.032, 0.156)
		shape = bx
		it.body = _body(p, shape, 0.003, 0.05, 0.95, 0.6)
		for i in 6:
			var a := i / 6.0 * TAU
			MK.add(it.body, MK.sphere(0.05, 12, 8), _nip_mat, {"x": cos(a) * 0.045, "z": sin(a) * 0.045, "sx": 1.25, "sy": 0.28, "sz": 0.6, "ry": -a})
		MK.add(it.body, MK.sphere(0.025, 10, 8), _nip_dark, {"y": 0.012})
	it.body.linear_velocity = Vector3(randf_range(-0.3, 0.3), -1, randf_range(-0.3, 0.3))
	it.body.angular_velocity = Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))
	items.append(it)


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
	var kmm := _kib_mm.multimesh
	var fmm := _fish_mm.multimesh
	for k in kibs:
		var xf := k.body.global_transform
		xf.basis = xf.basis.orthonormalized().scaled_local(Vector3.ONE * k.scale)
		if k.fish:
			fmm.set_instance_transform(fi, xf)
			fi += 1
		else:
			kmm.set_instance_transform(ki, xf)
			kmm.set_instance_color(ki, k.color)
			ki += 1
	kmm.visible_instance_count = ki
	fmm.visible_instance_count = fi
