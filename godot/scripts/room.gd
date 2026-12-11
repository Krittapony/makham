class_name Room
extends Node3D
## ห้องของมะขาม: พื้นไม้ ผนังลายหัวใจ หน้าต่าง ม่าน เบาะแมว ต้นไม้ พรม หัวใจบนผนัง

var wall_heart: MeshInstance3D


func _ready() -> void:
	var white := MK.mat(0xffffff, 0.6)

	# พื้นไม้
	var floor_mat := MK.mat(0xffffff, 0.45, {"albedo_texture": MK.tex("res://assets/textures/wood.png"),
		"uv1_scale": Vector3(4, 3.5, 1), "clearcoat_enabled": true, "clearcoat": 0.35, "clearcoat_roughness": 0.25,
		"texture_filter": BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC})
	MK.add(self, MK.plane(16, 14), floor_mat, {"x": 3, "z": 3, "rx": -PI / 2, "cast": false})

	# ผนัง
	var wall_mat := MK.mat(0xffffff, 0.95, {"albedo_texture": MK.tex("res://assets/textures/wall.png"), "uv1_scale": Vector3(5, 2.5, 1)})
	MK.add(self, MK.plane(10, 5), wall_mat, {"y": 2.5, "z": -4, "cast": false})
	var side_mat := MK.mat(0xffffff, 0.95, {"albedo_texture": MK.tex("res://assets/textures/wall.png"), "uv1_scale": Vector3(4, 2.5, 1)})
	MK.add(self, MK.plane(8, 5), side_mat, {"x": -5, "y": 2.5, "ry": PI / 2, "cast": false})
	MK.add(self, MK.box(10, 0.18, 0.06), white, {"y": 0.09, "z": -3.97})
	MK.add(self, MK.box(0.06, 0.18, 8), white, {"x": -4.97, "y": 0.09})

	# หน้าต่าง
	var win := MK.group(self, {"x": 1.6, "y": 2.7, "z": -3.96})
	var sky := MK.mat(0xffffff, 1.0, {"albedo_texture": MK.tex("res://assets/textures/sky.png"), "shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED})
	MK.add(win, MK.plane(2.2, 1.6), sky, {"z": 0.01, "cast": false})
	for f in [[0, 0.85, 2.4, 0.12], [0, -0.85, 2.4, 0.12], [-1.14, 0, 0.12, 1.82], [1.14, 0, 0.12, 1.82], [0, 0, 0.07, 1.6], [0, 0, 2.2, 0.07]]:
		MK.add(win, MK.box(f[2], f[3], 0.1), white, {"x": f[0], "y": f[1], "z": 0.05})
	MK.add(win, MK.box(2.6, 0.08, 0.3), white, {"y": -0.92, "z": 0.13})
	var curtain := MK.mat(0xff9fbe, 1.0)
	for s in [-1, 1]:
		for k in 4:
			MK.add(win, MK.cyl(0.09, 0.12, 2.3, 16), curtain, {"x": s * (1.35 + k * 0.13), "y": -0.05, "z": 0.14})
	MK.add(win, MK.cyl(0.03, 0.03, 3.6, 12), MK.mat(0xd9a0b4), {"y": 1.15, "z": 0.16, "rz": PI / 2})

	# หัวใจบนผนัง (เต้นตุบๆ)
	var hs := PackedVector2Array([Vector2(0, 0.25)])
	MK.bezier2(hs, Vector2(0, 0.25), Vector2(0, 0.3), Vector2(-0.05, 0.45), Vector2(-0.25, 0.45))
	MK.bezier2(hs, Vector2(-0.25, 0.45), Vector2(-0.55, 0.45), Vector2(-0.55, 0.1), Vector2(-0.55, 0.1))
	MK.bezier2(hs, Vector2(-0.55, 0.1), Vector2(-0.55, -0.1), Vector2(-0.35, -0.32), Vector2(0, -0.5))
	MK.bezier2(hs, Vector2(0, -0.5), Vector2(0.35, -0.32), Vector2(0.55, -0.1), Vector2(0.55, 0.1))
	MK.bezier2(hs, Vector2(0.55, 0.1), Vector2(0.55, 0.1), Vector2(0.55, 0.45), Vector2(0.25, 0.45))
	MK.bezier2(hs, Vector2(0.25, 0.45), Vector2(0.1, 0.45), Vector2(0, 0.3), Vector2(0, 0.25))
	hs.remove_at(hs.size() - 1)
	var heart_mat := MK.mat(0xff4f86, 0.3, {"cull_mode": BaseMaterial3D.CULL_DISABLED})
	wall_heart = MK.add(self, MK.extrude(_dedupe(hs), 0.16), heart_mat, {"x": -2.3, "y": 2.9, "z": -3.88})

	# พรมกลม
	MK.add(self, MK.cyl(2.1, 2.1, 0.008, 64), MK.mat(0xff9fc2, 1.0), {"y": 0.004, "z": 0.4, "cast": false})
	MK.add(self, MK.cyl(1.7, 1.7, 0.009, 64), MK.mat(0xffd0e1, 1.0), {"y": 0.0045, "z": 0.4, "cast": false})

	# เบาะนอน
	var bed := MK.group(self, {"x": 3.6, "z": -2.7})
	MK.add(bed, MK.cyl(1, 1.05, 0.14, 48), MK.mat(0xa77bff), {"y": 0.07})
	MK.add(bed, MK.torus(0.88, 0.24, 20, 48), MK.mat(0xc3a1ff, 1.0, {"cull_mode": BaseMaterial3D.CULL_DISABLED}), {"y": 0.28, "rx": PI / 2})
	MK.add(bed, MK.cyl(0.78, 0.78, 0.12, 48), MK.mat(0xf1e6ff, 1.0), {"y": 0.18})

	# ต้นไม้
	var plant := MK.group(self, {"x": -4.2, "z": -3.2})
	MK.add(plant, MK.cyl(0.32, 0.24, 0.5, 32), MK.mat(0xff8a5c), {"y": 0.25})
	var leaf := MK.mat(0x4fbf5f, 0.6)
	for i in 9:
		var a := float(i) / 9.0 * TAU
		MK.add(plant, MK.sphere(0.22, 20, 14), leaf, {"x": cos(a) * 0.2, "y": 0.75 + randf_range(0, 0.45), "z": sin(a) * 0.2,
			"sx": 0.6, "sy": 1.4, "sz": 0.35, "ry": -a, "rz": cos(a) * 0.4, "rx": sin(a) * 0.4})

	_add_walls()


## ผนังล่องหนกันเม็ดอาหารกลิ้งหลุดฉาก
func _add_walls() -> void:
	var body := StaticBody3D.new()
	var pm := PhysicsMaterial.new()
	pm.friction = 0.8
	pm.bounce = 0.25
	body.physics_material_override = pm
	add_child(body)
	for b in [[3, -0.5, 3, 20, 0.5, 20], [0, 2, -4.5, 20, 4, 0.5], [-5.5, 2, 0, 0.5, 4, 20], [5.6, 2, 0, 0.5, 4, 20], [0, 2, 4.6, 20, 4, 0.5]]:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(b[3], b[4], b[5]) * 2.0
		cs.shape = sh
		cs.position = Vector3(b[0], b[1], b[2])
		body.add_child(cs)


func _dedupe(p: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for v in p:
		if out.is_empty() or out[out.size() - 1].distance_to(v) > 0.0005:
			out.append(v)
	if out.size() > 2 and out[0].distance_to(out[out.size() - 1]) < 0.0005:
		out.remove_at(out.size() - 1)
	return out
