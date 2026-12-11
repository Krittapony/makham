class_name Props
extends RefCounted
## ของประกอบฉาก: เม็ดอาหาร/ปลาทอง (รูปทรง), ที่ตัก + เป้าเล็ง, พัดลม, หนู

const KS := 1.3  # ขนาดเม็ด


## เม็ดอาหาร: ทรงกลมแบนขอบมน
static func kibble_mesh() -> ArrayMesh:
	var kp := PackedVector2Array([Vector2(0.001, -0.024)])
	for i in 7:
		var a := -PI / 2 + i / 6.0 * PI / 2
		kp.append(Vector2(0.04 + 0.012 * cos(a), -0.012 + 0.012 * sin(a)))
	for i in 7:
		var a := i / 6.0 * PI / 2
		kp.append(Vector2(0.04 + 0.012 * cos(a), 0.012 + 0.012 * sin(a)))
	kp.append(Vector2(0.02, 0.026))
	kp.append(Vector2(0.001, 0.027))
	return MK.lathe(kp, 16, Transform3D(Basis().scaled(Vector3.ONE * KS), Vector3.ZERO))


static func kibble_material() -> StandardMaterial3D:
	return MK.mat(0xffffff, 0.55, {"vertex_color_use_as_albedo": true, "vertex_color_is_srgb": true,
		"normal_enabled": true, "normal_texture": MK.tex("res://assets/textures/kibble_normal.png"), "normal_scale": 1.0,
		"uv1_scale": Vector3(3, 1, 1), "clearcoat_enabled": true, "clearcoat": 0.35, "clearcoat_roughness": 0.45,
		"cull_mode": BaseMaterial3D.CULL_DISABLED})


## ปลาทอง (โบนัส)
static func fish_mesh() -> ArrayMesh:
	var p := PackedVector2Array([Vector2(-0.06, 0)])
	MK.quad2(p, Vector2(-0.06, 0), Vector2(-0.02, 0.04), Vector2(0.035, 0.012))
	p.append(Vector2(0.07, 0.035))
	p.append(Vector2(0.06, 0))
	p.append(Vector2(0.07, -0.035))
	p.append(Vector2(0.035, -0.012))
	MK.quad2(p, Vector2(0.035, -0.012), Vector2(-0.02, -0.04), Vector2(-0.06, 0))
	p.remove_at(p.size() - 1)
	var xf := Transform3D(Basis(Vector3.RIGHT, -PI / 2).scaled(Vector3.ONE * KS), Vector3.ZERO)
	return MK.extrude(p, 0.042, xf)


static func fish_material() -> StandardMaterial3D:
	return MK.mat(0xffc23d, 0.3, {"metallic": 0.35, "clearcoat_enabled": true, "clearcoat": 1.0,
		"emission_enabled": true, "emission": MK.c(0x6b3a00), "emission_energy_multiplier": 0.25})


# ------------------------------------------------------------------ พัดลม
class Fan:
	var node: Node3D
	var blades: Node3D
	var side := 1


static func make_fan(parent: Node3D, side: int) -> Fan:
	var fan := Fan.new()
	fan.side = side
	var f := MK.group(parent)
	var fm := MK.mat(0xffffff, 0.4)
	var am := MK.mat(0x7fd3ff, 0.3)
	MK.add(f, MK.cyl(0.28, 0.32, 0.06), fm, {"y": 0.03})
	MK.add(f, MK.cyl(0.035, 0.035, 0.75, 12), fm, {"y": 0.4})
	var hd := MK.group(f, {"y": 0.85, "ry": -PI / 2 if side > 0 else PI / 2})
	MK.add(hd, MK.sphere(0.1, 20, 16), fm, {"z": -0.08, "sz": 1.3})
	fan.blades = MK.group(hd)
	for i in 3:
		var g := MK.group(fan.blades, {"rz": i * TAU / 3})
		MK.add(g, MK.sphere(0.15, 16, 12), am, {"y": 0.15, "sx": 0.55, "sz": 0.12})
	var ring := MK.torus(0.33, 0.012, 8, 48)
	MK.add(hd, ring, fm, {"z": 0.04})
	MK.add(hd, ring, fm, {"z": -0.06})
	var bar := MK.box(0.008, 0.66, 0.008)
	for i in 8:
		MK.add(hd, bar, fm, {"z": 0.045, "rz": i * PI / 8})
	f.position = Vector3(Bowl.HOME.x + side * 2.3, 0, Bowl.HOME.z + 0.4)
	f.visible = false
	fan.node = f
	return fan


# ------------------------------------------------------------------ ที่ตัก
class Scoop:
	var node: Node3D
	var tilt: Node3D
	var kib: Node3D
	var ring: MeshInstance3D
	var line: MeshInstance3D
	var _im := ImmediateMesh.new()
	var _line_mat: StandardMaterial3D

	func set_visible(v: bool) -> void:
		node.visible = v
		ring.visible = v
		line.visible = v

	## เส้นประจากที่ตักลงพื้น
	func update_line(x: float, top: float, z: float) -> void:
		_im.clear_surfaces()
		_im.surface_begin(Mesh.PRIMITIVE_LINES, _line_mat)
		var y := top
		while y > 0.02:
			_im.surface_add_vertex(Vector3(x, y, z))
			_im.surface_add_vertex(Vector3(x, maxf(0.02, y - 0.08), z))
			y -= 0.14
		_im.surface_end()


static func make_scoop(parent: Node3D, kib_mesh: Mesh) -> Scoop:
	var s := Scoop.new()
	s.node = MK.group(parent)
	s.tilt = MK.group(s.node)
	var m := MK.mat(0xff8a3d, 0.35, {"clearcoat_enabled": true, "clearcoat": 0.8, "cull_mode": BaseMaterial3D.CULL_DISABLED})
	var prof := PackedVector2Array()
	for i in 17:
		var a := i / 16.0 * PI / 2
		prof.append(Vector2(maxf(0.001, 0.22 * sin(a)), -0.22 * cos(a)))
	MK.add(s.tilt, MK.lathe(prof, 32), m)
	MK.add(s.tilt, MK.torus(0.22, 0.015, 8, 40), m, {"rx": PI / 2})
	MK.add(s.tilt, MK.cyl(0.035, 0.03, 0.5, 12), m, {"x": -0.44, "y": 0.03, "rz": PI / 2 + 0.15})
	s.kib = MK.group(s.tilt)
	var km := MK.mat(0x9a5a2a, 0.75)
	for i in 12:
		var a := randf() * TAU
		var r := randf() * 0.13
		MK.add(s.kib, kib_mesh, km, {"x": cos(a) * r, "y": randf_range(-0.06, -0.02), "z": sin(a) * r,
			"rx": randf_range(-0.4, 0.4), "rz": randf_range(-0.4, 0.4), "cast": false})
	var unshaded := {"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "transparency": BaseMaterial3D.TRANSPARENCY_ALPHA,
		"cull_mode": BaseMaterial3D.CULL_DISABLED}
	var rm := MK.mat(Color(0.949, 0.42, 0.114, 0.8), 1.0, unshaded)
	s.ring = MK.add(parent, MK.ring(0.09, 0.13, 40), rm, {"rx": -PI / 2, "cast": false})
	s._line_mat = MK.mat(Color(0.949, 0.42, 0.114, 0.7), 1.0, unshaded)
	s.line = MeshInstance3D.new()
	s.line.mesh = s._im
	s.line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(s.line)
	s.set_visible(false)
	return s


# ------------------------------------------------------------------ หนู
static func make_mouse(parent: Node3D, kib_mesh: Mesh) -> Array:
	var mouse := MK.group(parent, {"s": 1.45})
	mouse.visible = false
	var grey := MK.mat(0x9d9aa8, 0.8, {"rim_enabled": true, "rim": 0.5})
	var pink := MK.mat(0xffb0c0, 0.6)
	var eye := MK.mat(0x111111, 1.0, {"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED})
	MK.add(mouse, MK.sphere(0.12, 24, 16), grey, {"y": 0.09, "sx": 0.85, "sy": 0.75, "sz": 1.35})
	MK.add(mouse, MK.sphere(0.075, 20, 16), grey, {"y": 0.12, "z": 0.17, "sz": 1.2})
	for s in [-1, 1]:
		MK.add(mouse, MK.sphere(0.048, 16, 12), grey, {"x": s * 0.058, "y": 0.195, "z": 0.14, "sz": 0.35})
		MK.add(mouse, MK.sphere(0.032, 12, 10), pink, {"x": s * 0.058, "y": 0.195, "z": 0.155, "sz": 0.3, "cast": false})
		MK.add(mouse, MK.sphere(0.013, 8, 6), eye, {"x": s * 0.03, "y": 0.145, "z": 0.237, "cast": false})
	MK.add(mouse, MK.sphere(0.015, 8, 6), pink, {"y": 0.118, "z": 0.262, "cast": false})
	var tail := MK.catmull_rom([Vector3(0, 0.08, -0.15), Vector3(0, 0.05, -0.3), Vector3(0.08, 0.04, -0.42), Vector3(0.02, 0.07, -0.53)], 20)
	MK.add(mouse, MK.tube(tail, 0.009, 6), pink)
	var held := MK.add(mouse, kib_mesh, MK.mat(0x7a4a24, 0.6), {"y": 0.1, "z": 0.275, "cast": false})
	return [mouse, held]


# ------------------------------------------------------------------ วงรอบชาม (แทนแถบนับเม็ดบน HUD)
## วงรอบขอบชาม (ลอยเท่าขอบ ไม่โดนชามบัง): เต็มวง = ได้จำนวนที่มะขามขอพอดี, เกินแล้วมีวงแดงซ้อนด้านนอก
## ตัวเลขใหญ่ตั้งบนพื้นข้างชาม
class Gauge:
	var node: MeshInstance3D
	var label: Label3D
	var shown := 0.0
	var _im := ImmediateMesh.new()

	func set_visible(v: bool) -> void:
		node.visible = v
		label.visible = v

	func _arc(c: Vector3, r_in: float, r_out: float, a0: float, a1: float, col: Color, y: float) -> void:
		var n := maxi(2, int(ceil((a1 - a0) / TAU * 96.0)))
		for i in n:
			var p := a0 + (a1 - a0) * i / n
			var q := a0 + (a1 - a0) * (i + 1) / n
			var dp := Vector3(sin(p), 0, -cos(p))
			var dq := Vector3(sin(q), 0, -cos(q))
			var v := [c + dp * r_in, c + dp * r_out, c + dq * r_out, c + dq * r_in]
			for k in [0, 1, 2, 0, 2, 3]:
				_im.surface_set_color(col)
				_im.surface_add_vertex(v[k] + Vector3(0, y, 0))

	## f = เม็ดในชาม / เป้าหมาย
	func update(c: Vector3, r: float, f: float, col: Color, ink: Color, dt: float) -> void:
		shown += (f - shown) * (1.0 - exp(-10.0 * dt))
		var ri := r + 0.09
		var ro := r + 0.17
		_im.clear_surfaces()
		_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		_arc(c, ri - 0.012, ro + 0.012, 0.0, TAU, Color(ink, 0.22), 0.012)
		var fill := clampf(shown, 0.0, 1.0)
		if fill > 0.002:
			_arc(c, ri, ro, 0.0, fill * TAU, col, 0.014)
		if shown > 1.0:
			_arc(c, ro + 0.03, ro + 0.08, 0.0, clampf(shown - 1.0, 0.0, 1.0) * TAU, col, 0.014)
		# ขีดเป้าหมายที่จุดเริ่ม/จบวง
		_arc(c, ri - 0.03, ro + 0.03, -0.02, 0.02, ink, 0.016)
		_im.surface_end()


static func make_gauge(parent: Node3D, font: Font) -> Gauge:
	var g := Gauge.new()
	g.node = MeshInstance3D.new()
	g.node.mesh = g._im
	g.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.node.material_override = MK.mat(0xffffff, 1.0, {"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED,
		"vertex_color_use_as_albedo": true, "vertex_color_is_srgb": true, "transparency": BaseMaterial3D.TRANSPARENCY_ALPHA, "cull_mode": BaseMaterial3D.CULL_DISABLED})
	parent.add_child(g.node)
	g.label = Label3D.new()
	g.label.font = font
	g.label.font_size = 120
	g.label.outline_size = 28
	g.label.outline_modulate = Color.WHITE
	g.label.pixel_size = 0.0032
	g.label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.label.rotation.x = -1.0      # เอนไปข้างหลัง เหมือนป้ายตั้งบนพื้น
	parent.add_child(g.label)
	g.set_visible(false)
	return g


# ------------------------------------------------------------------ ฝุ่นลม (แทนป้าย "ลมพัด...")
static func make_wind_dust(parent: Node3D) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 70
	p.lifetime = 1.4
	p.local_coords = false
	p.emitting = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.1, 0.55, 1.0)
	p.direction = Vector3(1, 0, 0)
	p.spread = 3.0
	p.gravity = Vector3.ZERO
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var bm := BoxMesh.new()
	bm.size = Vector3(0.26, 0.014, 0.014)
	p.mesh = bm
	p.material_override = MK.mat(0xffffff, 1.0, {"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED,
		"transparency": BaseMaterial3D.TRANSPARENCY_ALPHA, "albedo_color": Color(0.23, 0.14, 0.09, 0.3)})
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	return p
