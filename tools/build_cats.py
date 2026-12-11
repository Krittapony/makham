"""ปั้นแมว 2 ตัวจากรูปถ่าย (ส้มขาว + ลายสลิดเทาหน้าขาว) แล้ว export เป็น .glb ให้ Godot

รัน:  /Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup \
        --python tools/build_cats.py -- [โฟลเดอร์ภาพตัวอย่าง]

ได้:  godot/assets/models/cat_orange.glb, cat_tabby.glb  (+ art/cats.blend ไว้แก้ต่อใน Blender)

แกนใน Blender: หน้าแมวหันไป -Y, ขึ้น = +Z, 1 หน่วย = 1 เมตร, จุดกำเนิดที่พื้นใต้ลำตัว
สีขน = Color Attribute "Col" (วาดด้วยโค้ดตามตำแหน่ง) ทั้งตัวใช้วัสดุเดียว
กระดูก: root spine neck head ear.L/R eye.L/R leg.FL/FR/BL/BR tail.1-6
ท่า: idle, walk
"""
import bpy
import bmesh
import math
import os
import sys
from mathutils import Vector, Quaternion, noise
from mathutils.bvhtree import BVHTree

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
OUT = os.path.join(ROOT, 'godot', 'assets', 'models')
ART = os.path.join(ROOT, 'art')
argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
PREVIEW = argv[0] if argv else ''


def C(h):
    h = h.lstrip('#')
    return Vector([((int(h[i:i + 2], 16) / 255.0) ** 2.2) for i in (0, 2, 4)])  # sRGB → linear


def mix(a, b, t):
    t = max(0.0, min(1.0, t))
    return a * (1 - t) + b * t


def smooth(e0, e1, x):
    t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


# ------------------------------------------------------------------ รูปร่าง (ใช้ร่วมกันทั้ง 2 ตัว)
# สัดส่วนแบบตัวการ์ตูน: หัวโต ขาสั้น ตัวกลม (ให้เข้ากับมะขามตัวเดิมในเกม)
HEAD = Vector((0, -0.62, 1.0))
NECK = Vector((0, -0.45, 0.78))
TAIL = [Vector(p) for p in [(0, 0.55, 0.66), (0, 0.74, 0.62), (0, 0.92, 0.68), (0, 1.06, 0.84), (0, 1.14, 1.02), (0, 1.16, 1.2), (0, 1.12, 1.34)]]
LEGS = {'FL': (Vector((0.17, -0.34, 0.5)), Vector((0.17, -0.38, 0.05))),
        'FR': (Vector((-0.17, -0.34, 0.5)), Vector((-0.17, -0.38, 0.05))),
        'BL': (Vector((0.18, 0.34, 0.5)), Vector((0.18, 0.4, 0.05))),
        'BR': (Vector((-0.18, 0.34, 0.5)), Vector((-0.18, 0.4, 0.05)))}


def ball(mb, p, r, stiff=2.0):
    e = mb.elements.new(type='BALL')
    e.co = p
    e.radius = r
    e.stiffness = stiff
    return e


def capsule(mb, a, b, r, stiff=2.0):
    e = mb.elements.new(type='CAPSULE')
    d = b - a
    e.co = (a + b) / 2
    e.size_x = d.length / 2
    e.rotation = Vector((1, 0, 0)).rotation_difference(d.normalized())
    e.radius = r
    e.stiffness = stiff
    return e


def ellip(mb, p, r, sx, sy, sz, stiff=2.0):
    e = mb.elements.new(type='ELLIPSOID')
    e.co = p
    e.radius = r
    e.size_x, e.size_y, e.size_z = sx, sy, sz
    e.stiffness = stiff
    return e


def body_mesh(name, chunk):
    """ลำตัว+หัว+ขา+หาง จาก metaball แล้วแปลงเป็น mesh เรียบๆ (chunk = ความอ้วน)"""
    mb = bpy.data.metaballs.new(name + '_mb')
    mb.resolution = 0.035
    mb.threshold = 0.6
    w = chunk
    ellip(mb, Vector((0, 0.0, 0.62)), 0.5, 0.82 * w, 1.35, 0.8 * w)         # ลำตัว
    ball(mb, Vector((0, -0.32, 0.66)), 0.42 * w)                             # อก
    ball(mb, Vector((0, 0.32, 0.62)), 0.43 * w)                              # สะโพก
    capsule(mb, NECK, HEAD + Vector((0, 0.08, -0.1)), 0.27)                  # คอ
    ellip(mb, HEAD, 0.5, 1.12, 0.95, 0.9)                                    # หัว
    for s in (1, -1):
        ball(mb, HEAD + Vector((s * 0.17, -0.16, -0.1)), 0.21)               # แก้ม
    ellip(mb, HEAD + Vector((0, -0.3, -0.1)), 0.16, 1.15, 0.8, 0.75)         # ปาก/จมูก
    for k, (a, b) in LEGS.items():
        back = k[0] == 'B'
        if back:
            ellip(mb, a + Vector((0, 0.0, -0.02)), 0.32 * w, 0.75, 1.1, 1.15)  # ต้นขาหลัง
        capsule(mb, a, b + Vector((0, 0, 0.07)), 0.16 if back else 0.15)
        ellip(mb, b + Vector((0, -0.05, 0.05)), 0.15, 0.95, 1.3, 0.62)       # อุ้งเท้า
    for i in range(len(TAIL) - 1):
        capsule(mb, TAIL[i], TAIL[i + 1], 0.1 - i * 0.005, 2.0)
    ob = bpy.data.objects.new(name + '_mb', mb)
    bpy.context.collection.objects.link(ob)
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(ob)
    body = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(body)
    # ทำผิวให้เรียบและจำนวนหน้าพอดีสำหรับเว็บ
    select_only(body)
    m = body.modifiers.new('remesh', 'REMESH')
    m.mode = 'VOXEL'
    m.voxel_size = 0.018
    bpy.ops.object.modifier_apply(modifier='remesh')
    m = body.modifiers.new('smooth', 'CORRECTIVE_SMOOTH')
    m.iterations = 6
    m.use_only_smooth = True
    bpy.ops.object.modifier_apply(modifier='smooth')
    m = body.modifiers.new('dec', 'DECIMATE')
    m.ratio = min(1.0, 7000 / max(1, len(body.data.polygons)))
    bpy.ops.object.modifier_apply(modifier='dec')
    bpy.ops.object.shade_smooth()
    return body


def select_only(ob):
    for o in bpy.context.selected_objects:
        o.select_set(False)
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob


def ear_mesh(side):
    """หูทรงกรวยแบน เอียงออกด้านข้างนิดหน่อย"""
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=12, radius1=0.17, radius2=0.025, depth=0.21)
    for v in bm.verts:
        v.co.y *= 0.42                      # แบนหน้า-หลัง
        v.co.z += 0.105
        v.co.x *= 1.0 - 0.25 * max(0.0, v.co.z / 0.21)   # ปลายหูมนลง
    me = bpy.data.meshes.new('ear')
    bm.to_mesh(me)
    for f in me.polygons:
        f.use_smooth = True
    ob = bpy.data.objects.new('ear', me)
    bpy.context.collection.objects.link(ob)
    return ob


def uv_sphere(name, p, r, sx=1.0, sy=1.0, sz=1.0, seg=16, rings=10):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=r)
    for v in bm.verts:
        v.co = Vector((v.co.x * sx, v.co.y * sy, v.co.z * sz))
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    for f in me.polygons:
        f.use_smooth = True
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    ob.location = p
    return ob


def torus(name, p, major, minor, tilt):
    bm = bmesh.new()
    seg, rs = 32, 8
    verts = []
    for i in range(seg):
        a = i / seg * math.tau
        row = []
        for j in range(rs):
            b = j / rs * math.tau
            r = major + minor * math.cos(b)
            row.append(bm.verts.new((r * math.cos(a), r * math.sin(a), minor * math.sin(b))))
        verts.append(row)
    for i in range(seg):
        for j in range(rs):
            bm.faces.new([verts[i][j], verts[(i + 1) % seg][j], verts[(i + 1) % seg][(j + 1) % rs], verts[i][(j + 1) % rs]])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    for f in me.polygons:
        f.use_smooth = True
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    ob.location = p
    ob.rotation_euler = (tilt, 0, 0)
    return ob


# ------------------------------------------------------------------ ลายขน
def paint(ob, fn):
    """fn(ตำแหน่งในโลก, normal) -> สี (linear)"""
    me = ob.data
    ca = me.color_attributes.get('Col') or me.color_attributes.new('Col', 'BYTE_COLOR', 'POINT')
    mw = ob.matrix_world
    nw = mw.to_3x3()
    for v in me.vertices:
        c = fn(mw @ v.co, (nw @ v.normal).normalized())
        ca.data[v.index].color = (c.x, c.y, c.z, 1.0)
    me.color_attributes.active_color = ca


def n3(p, s):
    return noise.noise(p * s)


def white_zones(p, n, blaze):
    """ส่วนที่เป็นสีขาว: ปาก คาง อก ท้อง เท้า (+แถบกลางหน้าผาก)"""
    head_local = p - HEAD
    w = 0.0
    # ปาก/คาง/แก้มล่าง (ด้านหน้าหัว ต่ำกว่าตา)
    w = max(w, smooth(-0.13, -0.24, head_local.y) * smooth(0.05, -0.03, head_local.z))
    w = max(w, smooth(0.0, -0.12, head_local.z) * smooth(0.6, 0.35, head_local.length))
    # อกและท้อง
    w = max(w, smooth(-0.55, -0.85, n.z) * smooth(0.75, 0.55, p.z))
    w = max(w, smooth(0.62, 0.45, p.z) * smooth(0.5, 0.2, abs(p.x)) * smooth(0.2, -0.5, p.y) * (p.y > -0.9))
    w = max(w, smooth(0.0, -0.4, p.y + 0.42) * smooth(0.95, 0.7, p.z) * smooth(0.4, 0.55, p.z) * smooth(0.0, -0.4, n.y))
    # เท้า
    w = max(w, smooth(0.2, 0.12, p.z))
    if blaze:   # แถบขาวกลางหน้าผากลงมาที่จมูก
        w = max(w, smooth(0.045, 0.02, abs(head_local.x)) * smooth(-0.08, -0.2, head_local.y) * smooth(0.2, 0.0, head_local.z))
    return w + n3(p, 9.0) * 0.18


def orange_cat(p, n):
    white = C('#f7f3ec')
    orange = C('#d9893f')
    deep = C('#c06f2b')
    # จุดส้มใหญ่บนหลัง/สีข้าง หัวด้านบน หู และหาง (เหมือนในรูป)
    m = smooth(0.62, 0.8, p.z) * smooth(-0.6, -0.2, -abs(p.x) - 0.15 + p.z * 0.3)
    m = max(m, smooth(0.05, 0.3, n3(p + Vector((3, 1, 0)), 2.2) + 0.25) * smooth(0.55, 0.75, p.z) * (p.y > -0.55))
    hl = p - HEAD
    m = max(m, smooth(0.04, 0.16, hl.z) * smooth(-0.05, 0.08, hl.y + 0.18))       # หมวกส้มบนหัว
    m = max(m, smooth(0.62, 0.7, p.y))                                            # หาง
    m *= 1.0 - smooth(0.35, 0.6, white_zones(p, n, False))
    m = smooth(0.4, 0.6, m + n3(p, 7.0) * 0.12)
    base = mix(orange, deep, smooth(0.0, 0.5, n3(p, 14.0)))
    return mix(white, base, m)


def tabby_cat(p, n):
    white = C('#f4f1ec')
    grey = C('#8c8378')
    dark = C('#3e3731')
    hl = p - HEAD
    if hl.length < 0.5:     # หัว: ลายตัว M บนหน้าผาก + ขีดข้างแก้ม
        s = math.sin(hl.x * 70 + n3(p, 6) * 3) * smooth(0.0, 0.15, hl.z) + math.sin(hl.z * 60 + hl.x * 20) * smooth(0.1, 0.25, abs(hl.x)) * 0.8
    elif p.y > 0.6:          # หาง: เป็นวงๆ
        s = math.sin(p.z * 40 + p.y * 30)
    elif p.z < 0.5:          # ขา: บั้ง
        s = math.sin(p.z * 45 + n3(p, 5) * 2)
    else:                    # ลำตัว: ลายสลิดพาดขวางตัว
        s = math.sin(p.y * 26 + n3(p, 3.0) * 2.5 + abs(p.x) * 4)
    stripe = smooth(0.35, 0.75, s) * 0.85
    fur = mix(grey, dark, stripe) * (0.9 + 0.2 * n3(p, 25.0))
    w = smooth(0.35, 0.6, white_zones(p, n, True))
    return mix(fur, white, w)


def eye_color(iris, face):
    """ตา: ม่านตาสีตามแมว + รูม่านตารีแนวตั้ง + ขอบตาเข้ม (face = ทิศที่ตามองออกไป)"""
    face = face.normalized()
    tang = face.cross(Vector((0, 0, 1))).normalized()
    up = tang.cross(face).normalized()

    def fn(p, n):
        f = n.dot(face)
        x, y = n.dot(tang), n.dot(up)
        if f > 0.35:
            return mix(iris * 0.55, iris * 1.15, smooth(0.35, 0.9, f + y * 0.3))
        return C('#2b2420')
    return fn


# ------------------------------------------------------------------ โครงกระดูก + น้ำหนัก
def build_armature(name):
    arm = bpy.data.armatures.new(name + '_rig')
    rig = bpy.data.objects.new(name + '_rig', arm)
    bpy.context.collection.objects.link(rig)
    select_only(rig)
    bpy.ops.object.mode_set(mode='EDIT')
    eb = arm.edit_bones

    def bone(n, h, t, parent=None, deform=True):
        b = eb.new(n)
        b.head, b.tail = h, t
        b.use_deform = deform
        if parent:
            b.parent = eb[parent]
        return b

    bone('root', Vector((0, 0, 0)), Vector((0, 0, 0.3)), deform=False)
    bone('spine', Vector((0, 0.4, 0.62)), NECK, 'root')
    bone('neck', NECK, HEAD + Vector((0, 0.1, -0.14)), 'spine')
    bone('head', HEAD + Vector((0, 0.1, -0.14)), HEAD + Vector((0, -0.1, 0.3)), 'neck')
    for s, sd in ((1, 'L'), (-1, 'R')):
        bone('ear.' + sd, HEAD + Vector((s * 0.22, 0.04, 0.3)), HEAD + Vector((s * 0.3, 0.04, 0.55)), 'head')
        bone('eye.' + sd, HEAD + Vector((s * 0.15, -0.34, 0.05)), HEAD + Vector((s * 0.15, -0.42, 0.05)), 'head', deform=False)
    for k, (a, b) in LEGS.items():
        bone('leg.' + k, a + Vector((0, 0, 0.08)), b, 'spine')
    prev = 'spine'
    for i in range(6):
        a = TAIL[i]
        b = TAIL[i + 1]
        bone('tail.%d' % (i + 1), a, b, prev)
        prev = 'tail.%d' % (i + 1)
    bpy.ops.object.mode_set(mode='OBJECT')
    return rig


def add_group(ob, bone_name):
    vg = ob.vertex_groups.new(name=bone_name)
    vg.add([v.index for v in ob.data.vertices], 1.0, 'REPLACE')


# ------------------------------------------------------------------ ท่าทาง
def pose_action(rig, name, frames, fn, prefix=''):
    """fn(frame_index_0..1) -> {bone: (rx, ry, rz) หรือ ('loc', x, y, z)}"""
    rig.animation_data_create()
    act = bpy.data.actions.new(prefix + name)
    act.use_fake_user = True
    rig.animation_data.action = act
    for pb in rig.pose.bones:
        pb.rotation_mode = 'XYZ'
    for f in range(frames + 1):
        u = f / frames
        for pb in rig.pose.bones:
            pb.rotation_euler = (0, 0, 0)
            pb.location = (0, 0, 0)
        for bn, val in fn(u).items():
            pb = rig.pose.bones[bn]
            if val[0] == 'loc':
                pb.location = val[1:]
            else:
                pb.rotation_euler = val
        for pb in rig.pose.bones:
            pb.keyframe_insert('rotation_euler', frame=f + 1)
            pb.keyframe_insert('location', frame=f + 1)
    return act


def idle(u):
    a = u * math.tau
    out = {'spine': ('loc', 0, 0.006 * math.sin(a * 2), 0)}      # หายใจ
    for i in range(6):
        out['tail.%d' % (i + 1)] = (0, 0, 0.18 * math.sin(a - i * 0.5))
    out['ear.L'] = (0.25 * max(0, math.sin(a * 3)) ** 8, 0, 0)    # หูกระดิก
    return out


def walk(u):
    a = u * math.tau
    s = math.sin(a) * 0.5
    out = {'leg.FL': (s, 0, 0), 'leg.BR': (s, 0, 0), 'leg.FR': (-s, 0, 0), 'leg.BL': (-s, 0, 0),
           'root': ('loc', 0, abs(math.sin(a)) * 0.04, 0),
           'head': (0.05 * math.sin(a * 2), 0, 0)}
    for i in range(6):
        out['tail.%d' % (i + 1)] = (0.05, 0, 0.12 * math.sin(a * 2 - i * 0.4))
    return out


# ------------------------------------------------------------------ ประกอบแมว 1 ตัว
def build_cat(name, fur_fn, chunk, iris, collar_hex, blaze):
    body = body_mesh(name, chunk)
    paint(body, fur_fn)
    rig = build_armature(name)
    select_only(body)
    rig.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.parent_set(type='ARMATURE_AUTO')

    # ติดหู ตา จมูก ปลอกคอ ลงบนผิวจริง (ยิงรังสีจากในหัว/คอออกไปหาผิว ไม่เดาตำแหน่ง)
    bvh = BVHTree.FromObject(body, bpy.context.evaluated_depsgraph_get())

    def surf(origin, d):
        d = d.normalized()
        hit, nrm, _, _ = bvh.ray_cast(origin, d)
        return (hit, nrm) if hit else (origin + d * 0.3, d)

    extras = []
    for s, sd in ((1, 'L'), (-1, 'R')):
        hit, nrm = surf(HEAD, Vector((s * 0.55, 0.1, 0.9)))
        ear = ear_mesh(s)
        ear.location = hit - nrm * 0.05
        ear.rotation_euler = Vector((0, 0, 1)).lerp(nrm, 0.6).to_track_quat('Z', 'Y').to_euler()
        bpy.context.view_layer.update()
        paint(ear, lambda p, n: mix(fur_fn(p, n), C('#e8a3a3'), smooth(-0.3, -0.7, n.y) * 0.8))   # ด้านในหูสีชมพู
        add_group(ear, 'ear.' + sd)
        extras.append(ear)
        hit, nrm = surf(HEAD + Vector((s * 0.05, 0, 0.05)), Vector((s * 0.42, -0.9, 0.12)))
        eye = uv_sphere('eye', hit - nrm * 0.025, 0.085, 1.0, 0.55, 1.12, 48, 32)
        eye.rotation_euler = nrm.to_track_quat('-Y', 'Z').to_euler()
        bpy.context.view_layer.update()
        paint(eye, eye_color(iris, nrm))
        add_group(eye, 'head')
        extras.append(eye)
        # รูม่านตา: ชิ้นแยกสีดำแบนๆ แปะหน้าลูกตา (ขอบคมกว่าระบายสีลงจุด)
        pupil = uv_sphere('pupil', hit - nrm * 0.025 + nrm * 0.044, 0.085, 0.3, 0.12, 0.62, 24, 16)
        pupil.rotation_euler = nrm.to_track_quat('-Y', 'Z').to_euler()
        paint(pupil, lambda p, n: C('#0e0b0a'))
        add_group(pupil, 'head')
        extras.append(pupil)
        hi = uv_sphere('shine', hit + nrm * 0.03 + Vector((s * -0.025, 0, 0.035)), 0.017, seg=8, rings=6)
        paint(hi, lambda p, n: Vector((1, 1, 1)))
        add_group(hi, 'head')
        extras.append(hi)
    hit, nrm = surf(HEAD + Vector((0, 0, -0.08)), Vector((0, -1, -0.05)))
    nose = uv_sphere('nose', hit - nrm * 0.008, 0.04, 1.3, 0.7, 0.8, 12, 8)
    paint(nose, lambda p, n: C('#e79a9e'))
    add_group(nose, 'head')
    extras.append(nose)
    # ปลอกคอ: วัดรัศมีคอจริงรอบจุดกลางคอ
    nc = NECK.lerp(HEAD + Vector((0, 0.08, -0.1)), 0.55)
    ax = (HEAD - NECK).normalized()
    side = ax.cross(Vector((1, 0, 0))).normalized()
    rs = []
    for i in range(16):
        a = i / 16 * math.tau
        h, _ = surf(nc, Vector((1, 0, 0)) * math.cos(a) + side * math.sin(a))
        rs.append((h - nc).length)
    col = torus('collar', nc, sum(rs) / len(rs) + 0.005, 0.026, 0.0)
    col.rotation_euler = ax.to_track_quat('Z', 'Y').to_euler()
    bpy.context.view_layer.update()
    paint(col, lambda p, n: C(collar_hex))
    add_group(col, 'neck')
    extras.append(col)

    for e in extras:
        e.parent = rig
        m = e.modifiers.new('rig', 'ARMATURE')
        m.object = rig
    select_only(body)
    for e in extras:
        e.select_set(True)
    bpy.ops.object.join()
    body.data.validate(clean_customdata=False)   # ล้างหน้า/ขอบเสียที่เกิดจากการรวมชิ้น

    mat = bpy.data.materials.new(name + '_fur')
    nt = mat.node_tree
    bsdf = nt.nodes.get('Principled BSDF')
    attr = nt.nodes.new('ShaderNodeVertexColor')
    attr.layer_name = 'Col'
    nt.links.new(attr.outputs['Color'], bsdf.inputs['Base Color'])
    bsdf.inputs['Roughness'].default_value = 0.75
    body.data.materials.clear()
    body.data.materials.append(mat)

    acts = [pose_action(rig, 'idle', 48, idle, name + '_'), pose_action(rig, 'walk', 24, walk, name + '_')]
    rig.animation_data.action = acts[0]
    for a in acts:      # ใส่ใน NLA เพื่อให้ export ทุกท่า
        tr = rig.animation_data.nla_tracks.new()
        tr.name = a.name.split('_')[-1]      # ชื่อท่าใน Godot = idle / walk
        tr.strips.new(a.name, 1, a)
    rig.animation_data.action = None
    return rig, body


def export(rig, body, path):
    select_only(rig)
    body.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True,
                              export_animations=True, export_animation_mode='NLA_TRACKS',
                              export_yup=True, export_apply=False, export_vertex_color='ACTIVE')


def preview(objs, path, cam_at, look=Vector((0, -0.1, 0.75)), lens=40):
    scn = bpy.context.scene
    scn.render.engine = 'BLENDER_EEVEE'
    scn.render.resolution_x, scn.render.resolution_y = 900, 700
    world = bpy.data.worlds.new('w')
    world.node_tree.nodes['Background'].inputs['Color'].default_value = (1.0, 0.93, 0.85, 1)
    world.node_tree.nodes['Background'].inputs['Strength'].default_value = 0.8
    scn.world = world
    cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam'))
    scn.collection.objects.link(cam)
    cam.location = cam_at
    cam.rotation_euler = (look - cam.location).to_track_quat('-Z', 'Y').to_euler()
    cam.data.lens = lens
    scn.camera = cam
    sun = bpy.data.objects.new('sun', bpy.data.lights.new('sun', 'SUN'))
    sun.data.energy = 3.5
    sun.rotation_euler = (math.radians(50), 0, math.radians(30))
    scn.collection.objects.link(sun)
    hidden = [o for o in scn.objects if o.type in ('MESH', 'ARMATURE') and o not in objs]
    for o in hidden:
        o.hide_render = True
    scn.render.filepath = path
    bpy.ops.render.render(write_still=True)
    for o in hidden:
        o.hide_render = False
    bpy.data.objects.remove(cam)
    bpy.data.objects.remove(sun)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(ART, exist_ok=True)
    cats = [('cat_orange', orange_cat, 1.08, C('#c9a64a'), '#1d1d1f', False),
            ('cat_tabby', tabby_cat, 0.95, C('#8fae8a'), '#2bb3b1', True)]
    built = []
    for name, fn, chunk, iris, collar, blaze in cats:
        coll = bpy.data.collections.new(name)
        bpy.context.scene.collection.children.link(coll)
        bpy.context.view_layer.active_layer_collection = bpy.context.view_layer.layer_collection.children[name]
        rig, body = build_cat(name, fn, chunk, iris, collar, blaze)
        export(rig, body, os.path.join(OUT, name + '.glb'))
        built.append((name, rig, body))
        print('exported', name, len(body.data.polygons), 'faces')
    if PREVIEW:
        os.makedirs(PREVIEW, exist_ok=True)
        for name, rig, body in built:
            preview([rig, body], os.path.join(PREVIEW, name + '.png'), (2.6, -3.4, 1.9))
            preview([rig, body], os.path.join(PREVIEW, name + '_face.png'), (0.5, -3.0, 1.2), Vector((0, -0.6, 0.95)), 55)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ART, 'cats.blend'))


main()
