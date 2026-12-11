class_name MK
extends RefCounted
## ตัวช่วยสร้างรูปทรง/วัสดุด้วยโค้ด (แทน THREE.*Geometry ของเวอร์ชันเว็บเดิม)
## หน่วยและแกนเหมือน three.js: Y ขึ้น, กล้องมองไปทาง -Z


static func c(hex: int) -> Color:
	return Color.hex((hex << 8) | 0xff)


## วัสดุมาตรฐาน: opts ใช้ชื่อ property ของ StandardMaterial3D ได้เลย เช่น {"metallic": 0.8}
static func mat(color: Variant, rough := 0.85, opts := {}) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color if color is Color else c(color)
	m.roughness = rough
	for k in opts:
		m.set(k, opts[k])
	return m


static func tex(path: String) -> Texture2D:
	return load(path) as Texture2D


## วาง mesh ลงใน parent พร้อมตำแหน่ง/หมุน/สเกล (มุมแบบ XYZ เหมือน three.js)
static func add(parent: Node3D, mesh: Mesh, material: Material, o := {}) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.rotation_order = EULER_ORDER_XYZ
	mi.position = Vector3(o.get("x", 0.0), o.get("y", 0.0), o.get("z", 0.0))
	mi.rotation = Vector3(o.get("rx", 0.0), o.get("ry", 0.0), o.get("rz", 0.0))
	mi.scale = Vector3(o.get("sx", 1.0), o.get("sy", 1.0), o.get("sz", 1.0))
	if not o.get("cast", true):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func group(parent: Node3D, o := {}) -> Node3D:
	var g := Node3D.new()
	g.rotation_order = EULER_ORDER_XYZ
	g.position = Vector3(o.get("x", 0.0), o.get("y", 0.0), o.get("z", 0.0))
	g.rotation = Vector3(o.get("rx", 0.0), o.get("ry", 0.0), o.get("rz", 0.0))
	var s: float = o.get("s", 1.0)
	g.scale = Vector3(s, s, s)
	parent.add_child(g)
	return g


# ------------------------------------------------------------------ primitives
static func sphere(r: float, seg := 32, rings := 16) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = seg
	m.rings = rings
	return m


## เหมือน THREE.CylinderGeometry(rTop, rBottom, height)
static func cyl(r_top: float, r_bottom: float, h: float, seg := 32) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = r_top
	m.bottom_radius = r_bottom
	m.height = h
	m.radial_segments = seg
	m.rings = 1
	return m


static func cone(r: float, h: float, seg := 24) -> CylinderMesh:
	return cyl(0.0, r, h, seg)


static func box(x: float, y: float, z: float) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = Vector3(x, y, z)
	return m


## เหมือน THREE.CapsuleGeometry(radius, length): length = ช่วงตรงกลาง
static func capsule(r: float, length: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = length + r * 2.0
	m.radial_segments = 16
	m.rings = 6
	return m


## แผ่นสี่เหลี่ยมบนระนาบ XY หันไปทาง +Z (เหมือน THREE.PlaneGeometry)
static func plane(w: float, h: float) -> QuadMesh:
	var m := QuadMesh.new()
	m.size = Vector2(w, h)
	return m


# ------------------------------------------------------------------ custom meshes
static func _finish(st: SurfaceTool, xf := Transform3D.IDENTITY) -> ArrayMesh:
	st.generate_normals()
	var arrays := st.commit_to_arrays()
	if xf != Transform3D.IDENTITY:
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i in v.size():
			v[i] = xf * v[i]
			n[i] = (xf.basis * n[i]).normalized()
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = n
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return am


## หมุนเส้นโปรไฟล์ (x = รัศมี, y = ความสูง) รอบแกน Y  (THREE.LatheGeometry)
## ใช้กับวัสดุสองหน้า (cull disabled)
static func lathe(pts: PackedVector2Array, segs := 48, xf := Transform3D.IDENTITY) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := pts.size()
	for i in segs:
		var a := float(i) / segs * TAU
		for j in n:
			st.set_uv(Vector2(float(i) / segs, float(j) / (n - 1)))
			st.add_vertex(Vector3(pts[j].x * sin(a), pts[j].y, pts[j].x * cos(a)))
	for i in segs:
		var i2 := (i + 1) % segs
		for j in n - 1:
			var a0 := i * n + j
			var b0 := i2 * n + j
			st.add_index(a0); st.add_index(b0); st.add_index(a0 + 1)
			st.add_index(b0); st.add_index(b0 + 1); st.add_index(a0 + 1)
	return _finish(st, xf)


## ห่วงโดนัทบนระนาบ XY (แกนหมุน Z) เหมือน THREE.TorusGeometry
static func torus(R: float, r: float, radial := 12, tubular := 48, arc := TAU) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in radial + 1:
		for i in tubular + 1:
			var u := float(i) / tubular * arc
			var v := float(j) / radial * TAU
			st.set_uv(Vector2(float(i) / tubular, float(j) / radial))
			st.add_vertex(Vector3((R + r * cos(v)) * cos(u), (R + r * cos(v)) * sin(u), r * sin(v)))
	for j in radial:
		for i in tubular:
			var a := j * (tubular + 1) + i
			var b := (j + 1) * (tubular + 1) + i
			st.add_index(a); st.add_index(b); st.add_index(a + 1)
			st.add_index(b); st.add_index(b + 1); st.add_index(a + 1)
	return _finish(st)


## วงกลมแบน/วงแหวนบนระนาบ XY (THREE.CircleGeometry / RingGeometry)
static func ring(r0: float, r1: float, segs := 40) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in segs:
		var a0 := float(i) / segs * TAU
		var a1 := float(i + 1) / segs * TAU
		var p0 := Vector3(cos(a0), sin(a0), 0)
		var p1 := Vector3(cos(a1), sin(a1), 0)
		if r0 <= 0.0:
			_tri(st, Vector3.ZERO, p1 * r1, p0 * r1, Vector3.BACK)
		else:
			_tri(st, p0 * r0, p1 * r1, p0 * r1, Vector3.BACK)
			_tri(st, p0 * r0, p1 * r0, p1 * r1, Vector3.BACK)
	return _finish(st)


static func disc(r: float, segs := 32) -> ArrayMesh:
	return ring(0.0, r, segs)


## สามเหลี่ยมที่หันหน้าไปทาง n (Godot ใช้หน้าตามเข็มนาฬิกา)
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, cc: Vector3, n: Vector3) -> void:
	if (b - a).cross(cc - a).dot(n) > 0.0:
		var t := b
		b = cc
		cc = t
	st.add_vertex(a); st.add_vertex(b); st.add_vertex(cc)


## รีดรูป 2D (บนระนาบ XY) ให้หนา depth ตามแกน Z, จัดกึ่งกลางที่ 0 (THREE.ExtrudeGeometry แบบง่าย)
static func extrude(poly: PackedVector2Array, depth: float, xf := Transform3D.IDENTITY) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cx := Vector2.ZERO
	for p in poly:
		cx += p
	cx /= poly.size()
	var tris := Geometry2D.triangulate_polygon(poly)
	var hz := depth / 2.0
	for k in range(0, tris.size(), 3):
		var a := poly[tris[k]] - cx
		var b := poly[tris[k + 1]] - cx
		var d := poly[tris[k + 2]] - cx
		_tri(st, Vector3(a.x, a.y, hz), Vector3(b.x, b.y, hz), Vector3(d.x, d.y, hz), Vector3.BACK)
		_tri(st, Vector3(a.x, a.y, -hz), Vector3(b.x, b.y, -hz), Vector3(d.x, d.y, -hz), Vector3.FORWARD)
	var ccw := 0.0
	for i in poly.size():
		var p0 := poly[i]
		var p1 := poly[(i + 1) % poly.size()]
		ccw += (p1.x - p0.x) * (p1.y + p0.y)
	for i in poly.size():
		var p0 := poly[i] - cx
		var p1 := poly[(i + 1) % poly.size()] - cx
		var e := p1 - p0
		var out := Vector3(e.y, -e.x, 0) if ccw < 0.0 else Vector3(-e.y, e.x, 0)
		var A := Vector3(p0.x, p0.y, hz)
		var B := Vector3(p1.x, p1.y, hz)
		var Cc := Vector3(p1.x, p1.y, -hz)
		var D := Vector3(p0.x, p0.y, -hz)
		_tri(st, A, B, Cc, out)
		_tri(st, A, Cc, D, out)
	return _finish(st, xf)


## ท่อกลมตามเส้นโค้ง (THREE.TubeGeometry แบบง่าย)
static func tube(path: PackedVector3Array, r: float, radial := 6) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := path.size()
	for i in n:
		var t := (path[mini(i + 1, n - 1)] - path[maxi(i - 1, 0)]).normalized()
		var side := t.cross(Vector3.UP)
		if side.length() < 0.01:
			side = t.cross(Vector3.RIGHT)
		side = side.normalized()
		var up := side.cross(t).normalized()
		for j in radial:
			var a := float(j) / radial * TAU
			st.add_vertex(path[i] + (side * cos(a) + up * sin(a)) * r)
	for i in n - 1:
		for j in radial:
			var j2 := (j + 1) % radial
			var a := i * radial + j
			var b := (i + 1) * radial + j
			var a2 := i * radial + j2
			var b2 := (i + 1) * radial + j2
			st.add_index(a); st.add_index(b); st.add_index(a2)
			st.add_index(b); st.add_index(b2); st.add_index(a2)
	return _finish(st)


static func catmull_rom(ctrl: Array, samples := 20) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n := ctrl.size()
	for s in samples + 1:
		var f := float(s) / samples * (n - 1)
		var i := mini(int(f), n - 2)
		var t := f - i
		var p0: Vector3 = ctrl[maxi(i - 1, 0)]
		var p1: Vector3 = ctrl[i]
		var p2: Vector3 = ctrl[i + 1]
		var p3: Vector3 = ctrl[mini(i + 2, n - 1)]
		out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t))
	return out


static func bezier2(out: PackedVector2Array, p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, n := 12) -> void:
	for i in range(1, n + 1):
		var t := float(i) / n
		out.append(p0.bezier_interpolate(p1, p2, p3, t))


static func quad2(out: PackedVector2Array, p0: Vector2, p1: Vector2, p2: Vector2, n := 8) -> void:
	for i in range(1, n + 1):
		var t := float(i) / n
		out.append(p0.lerp(p1, t).lerp(p1.lerp(p2, t), t))


## แท่งบางๆ จากจุด a ไป b (ใช้ทำหนวดแมว)
static func segment(parent: Node3D, a: Vector3, b: Vector3, r: float, material: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = cyl(r, r, a.distance_to(b), 6)
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.transform = Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())), (a + b) / 2.0)
	parent.add_child(mi)
	return mi
