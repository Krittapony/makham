class_name Bowl
extends AnimatableBody3D
## ชามอาหาร: รูปทรงเดียวกันทั้งภาพและฟิสิกส์ สร้างใหม่ทุกด่านตามขนาดชาม/อัปเกรด
## ฟิสิกส์ = ก้นทรงกระบอกตัน + ผนังแผ่นหนา 24 ชิ้นเอียงตามขอบ (เม็ดทะลุไม่ได้แม้ชามเลื่อน/เอียง)

const HOME := Vector3(0, 0, 0.5)

var s := 1.0
var r0 := 0.42
var y0 := 0.05
var r1 := 0.62
var y1 := 0.30
var t := 0.06

var bowl_mat: StandardMaterial3D
var _vis: MeshInstance3D
var _paws: Node3D
var _shapes: Array[CollisionShape3D] = []
var _pm := PhysicsMaterial.new()


func _ready() -> void:
	sync_to_physics = true
	position = HOME
	physics_material_override = _pm
	bowl_mat = MK.mat(0x3fc1f0, 0.2, {"clearcoat_enabled": true, "clearcoat": 1.0, "clearcoat_roughness": 0.08,
		"cull_mode": BaseMaterial3D.CULL_DISABLED})
	_paws = MK.group(self)
	var paw := MK.mat(0xffffff, 0.4)
	MK.add(_paws, MK.disc(0.16, 32), paw, {"z": 0.04, "rx": -PI / 2, "cast": false})
	for p in [[-0.13, 0.15], [-0.05, 0.2], [0.05, 0.2], [0.13, 0.15]]:
		MK.add(_paws, MK.disc(0.05, 20), paw, {"x": p[0], "z": -p[1], "rx": -PI / 2, "cast": false})


## รัศมีด้านในของชามที่ความสูง y (พิกัดของชาม)
func inner_r(y: float) -> float:
	return r0 + (clampf(y, y0, y1) - y0) / (y1 - y0) * (r1 - r0)


func build(sc: float, rim_tier: int, mat_tier: int) -> void:
	s = sc
	r0 = 0.42 * sc
	y0 = 0.05 * sc
	r1 = (0.62 + 0.04 * rim_tier) * sc
	y1 = (0.30 + 0.06 * rim_tier) * sc
	t = 0.06 * sc
	# ---- ภาพ
	if _vis:
		_vis.queue_free()
	var dr := r1 - r0
	var dy := y1 - y0
	var L := Vector2(dr, dy).length()
	var nr := dy / L * t
	var ny := -dr / L * t
	var pts := PackedVector2Array([Vector2(0.001, y0), Vector2(r0 - 0.02 * s, y0), Vector2(r0 + 0.005 * s, y0 + 0.006 * s), Vector2(r1, y1),
		Vector2(r1 + 0.015 * s, y1 + 0.022 * s), Vector2(r1 + 0.035 * s, y1 + 0.028 * s), Vector2(r1 + 0.052 * s, y1 + 0.015 * s),
		Vector2(r1 + nr, y1 + ny), Vector2(r0 + nr, maxf(0.004, y0 + ny)), Vector2(r0 + nr - 0.012 * s, 0), Vector2(0.001, 0)])
	_vis = MK.add(self, MK.lathe(pts, 56), bowl_mat)
	_paws.scale = Vector3(sc, sc, sc)
	_paws.position.y = y0 + 0.002
	# ---- ฟิสิกส์
	for c in _shapes:
		c.queue_free()
	_shapes.clear()
	_pm.friction = 0.8
	_pm.bounce = 0.3 - 0.08 * mat_tier
	var base := CylinderShape3D.new()
	base.height = y0
	base.radius = r0 + 0.03 * sc
	_add_shape(base, Transform3D(Basis(), Vector3(0, y0 / 2.0, 0)))
	var N := 24
	var d := Vector2(dr / L, dy / L)      # ทิศตามผนัง (r, y)
	var n := Vector2(dy / L, -dr / L)     # ทิศตั้งฉากผนัง (ออกด้านนอก/ล่าง)
	var mid_r := (r0 + r1) / 2.0 + n.x * t / 2.0
	var mid_y := (y0 + y1) / 2.0 + n.y * t / 2.0
	var half_w := TAU * mid_r / N / 2.0 + 0.012 * sc
	for i in N:
		var a := float(i) / N * TAU
		var ex := sin(a)
		var ez := cos(a)
		var X := Vector3(cos(a), 0, -sin(a))
		var Y := Vector3(ex * d.x, d.y, ez * d.x)
		var Z := Vector3(ex * n.x, n.y, ez * n.x)
		var bs := BoxShape3D.new()
		bs.size = Vector3(half_w, L / 2.0 + 0.03 * sc, t / 2.0) * 2.0
		_add_shape(bs, Transform3D(Basis(X, Y, Z), Vector3(ex * mid_r, mid_y, ez * mid_r)))


func _add_shape(shape: Shape3D, xf: Transform3D) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = xf
	add_child(cs)
	_shapes.append(cs)


func set_gold(g: bool) -> void:
	bowl_mat.albedo_color = MK.c(0xffc93c) if g else MK.c(0x3fc1f0)
	bowl_mat.metallic = 0.65 if g else 0.0
	bowl_mat.roughness = 0.22 if g else 0.2


## จุด p (พิกัดโลก) อยู่ในชามไหม
func contains(p: Vector3) -> bool:
	var v := global_transform.affine_inverse() * p
	if v.y < y0 + 0.015 or v.y > 0.7:
		return false     # ต่ำกว่าก้นชาม = อยู่บนพื้น
	return Vector2(v.x, v.z).length() < inner_r(v.y) + 0.01
