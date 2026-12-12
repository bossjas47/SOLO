# Builds the sly goblin as a skinned mesh with an R15-style armature and exports FBX.
# Run: blender -b -P tools/blender/goblin_build.py -- <out_dir> [render]
#
# Shapes are laid out in Roblox space (Y up, -Z forward, 1 unit = 1 stud) and converted to
# Blender space (Z up, -Y forward). Skin parts are fused into one watertight mesh with a voxel
# remesh, then the mouth is carved, the mesh is decimated for Roblox (< 20k tris) and weighted
# to the armature. Clothes copy weights from the nearest skin vertex; rigid props get one bone.
import bpy, bmesh, sys, math, os, random
from mathutils import Matrix, Vector, noise
from mathutils.bvhtree import BVHTree
random.seed(7)
from mathutils.kdtree import KDTree

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp/goblin"
RENDER = len(argv) > 1 and argv[1] == "render"
os.makedirs(OUT, exist_ok=True)

rad = math.radians
S = 1.0  # 1 Blender unit = 1 stud
A4 = Matrix(((-1, 0, 0, 0), (0, 0, 1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))  # roblox -> blender (proper rotation)
A4S = Matrix.Scale(S, 4) @ A4

def V(x, y, z): return Vector((x, y, z))
def CF(x, y=None, z=None):
    if y is None: return Matrix.Translation(x)
    return Matrix.Translation((x, y, z))
def Ang(rx, ry, rz): return Matrix.Rotation(rx, 4, 'X') @ Matrix.Rotation(ry, 4, 'Y') @ Matrix.Rotation(rz, 4, 'Z')
def Diag(v): return Matrix.Diagonal((v[0], v[1], v[2], 1))
def pos(M): return M.translation.copy()
def lookAt(p, t, up=V(0, 1, 0)):
    back = (p - t).normalized()
    if abs(back.dot(up)) > 0.95: up = V(0, 0, -1)
    x = up.cross(back).normalized()
    y = back.cross(x)
    M = Matrix.Identity(4)
    for i in range(3):
        M[i][0], M[i][1], M[i][2], M[i][3] = x[i], y[i], back[i], p[i]
    return M
def segCF(a, b): return lookAt((a + b) / 2, b) @ Ang(rad(-90), 0, 0)
def P(v): return A4S @ Vector(v)  # point to blender

# ------------------------------------------------------------------ scene reset
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

def mat(name, rgb, metal=0.0, rough=0.6, emit=0.0):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    c = (rgb[0] / 255) ** 2.2, (rgb[1] / 255) ** 2.2, (rgb[2] / 255) ** 2.2, 1
    b.inputs["Base Color"].default_value = c
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    if emit:
        b.inputs["Emission Color"].default_value = c
        b.inputs["Emission Strength"].default_value = emit
    m.diffuse_color = c
    return m

MATS = {
    "Skin": mat("Skin", (104, 136, 60), rough=0.55),
    "Eye": mat("Eye", (240, 200, 50), rough=0.2, emit=1.5),
    "Pupil": mat("Pupil", (8, 8, 8), rough=0.2),
    "Mouth": mat("Mouth", (38, 20, 16), rough=0.8),
    "Tooth": mat("Tooth", (234, 224, 190), rough=0.35),
    "Claw": mat("Claw", (70, 58, 40), rough=0.5),
    "EarInner": mat("EarInner", (150, 104, 84), rough=0.6),
    "Leather": mat("Leather", (92, 62, 40), rough=0.75),
    "LeatherDark": mat("LeatherDark", (56, 38, 26), rough=0.75),
    "Cloth": mat("Cloth", (116, 100, 72), rough=0.95),
    "Fur": mat("Fur", (88, 74, 58), rough=1.0),
    "Iron": mat("Iron", (150, 146, 140), metal=0.9, rough=0.4),
    "IronDark": mat("IronDark", (92, 88, 84), metal=0.8, rough=0.5),
    "Rust": mat("Rust", (122, 72, 44), metal=0.3, rough=0.9),
    "Gold": mat("Gold", (212, 170, 60), metal=1.0, rough=0.3),
    "Hair": mat("Hair", (36, 32, 26), rough=0.8),
}

groups = {}   # name -> (bmesh, material, rigid bone or None)
def G(name, material, bone=None):
    if name not in groups:
        groups[name] = [bmesh.new(), material, bone]
    return groups[name][0]

def ell(g, M, size, seg=(14, 9)):
    bmesh.ops.create_uvsphere(G(*g), u_segments=seg[0], v_segments=seg[1], radius=1.0, matrix=A4S @ M @ Diag(Vector(size) / 2))
def ball(g, p, d): ell(g, CF(p), (d, d, d), (12, 7))
def cyl(g, a, b, d, seg=12):
    L = (b - a).length
    bmesh.ops.create_cone(G(*g), cap_ends=True, cap_tris=False, segments=seg, radius1=1, radius2=1, depth=2,
                          matrix=A4S @ lookAt((a + b) / 2, b) @ Diag((d / 2, d / 2, L / 2)))
def box(g, M, size):
    bmesh.ops.create_cube(G(*g), size=1.0, matrix=A4S @ M @ Diag(size))

SKIN = ("SkinUnion", "Skin")

# ------------------------------------------------------------------ skeleton layout (roblox space)
waistJ = CF(0, 2.35, 0)
upperCF = waistJ @ Ang(rad(-22), 0, 0) @ CF(0, 0.7, 0)
def U(x, y, z): return upperCF @ CF(x, y, z)
neckP = pos(U(0, 0.65, -0.1))
headCF = CF(neckP + V(0, 0.72, -0.3)) @ Ang(rad(-5), 0, 0)
def H(x, y, z): return headCF @ CF(x, y, z)
headC = pos(headCF)

J = {"root": V(0, 2.1, 0), "waist": V(0, 2.35, 0), "neck": neckP}
arm = {}
for side, sx in (("Left", -1), ("Right", 1)):
    sh = pos(U(sx * 1.0, 0.42, 0.05))
    if side == "Right":
        el = sh + V(0.3, -1.0, -0.05); wr = el + V(0.0, -0.35, -0.9)
    else:
        el = sh + V(-0.3, -1.0, 0.0); wr = el + V(-0.05, -0.95, -0.3)
    fd = (wr - el).normalized()
    arm[side] = dict(sh=sh, el=el, wr=wr, fd=fd, hand=wr + fd * 0.3, handEnd=wr + fd * 0.65)
leg = {}
for side, sx in (("Left", -1), ("Right", 1)):
    leg[side] = dict(hip=V(sx * 0.45, 1.95, 0), knee=V(sx * 0.68, 1.1, -0.35), ankle=V(sx * 0.6, 0.32, 0.05),
                     toe=V(sx * 0.66, 0.15, -0.85))

# ------------------------------------------------------------------ body: skin-modifier skeleton
sv, se, sr = [], [], []
tips = []  # (position, direction, radius) for claws
def sk(p, r, parent=None):
    sv.append(p); sr.append(r)
    i = len(sv) - 1
    if parent is not None: se.append((parent, i))
    return i
pel = sk(V(0, 1.98, 0.05), 0.74)
bel = sk(V(0, 2.35, -0.1), 0.8, pel)
ch = sk(pos(U(0, 0.0, 0.05)), 0.74, bel)
uch = sk(pos(U(0, 0.35, 0.0)), 0.68, ch)
nk = sk(neckP + V(0, 0.15, -0.05), 0.36, uch)
hd = sk(headC + V(0, -0.35, 0.1), 0.45, nk)
for side, sx in (("Left", -1), ("Right", 1)):
    a = arm[side]
    s0 = sk(a["sh"] + V(-sx * 0.15, 0.0, 0), 0.34, uch)
    s1 = sk(a["sh"], 0.31, s0)
    b1 = sk(a["sh"].lerp(a["el"], 0.45), 0.25, s1)
    e1 = sk(a["el"], 0.2, b1)
    f1 = sk(a["el"].lerp(a["wr"], 0.3), 0.21, e1)
    w1 = sk(a["wr"], 0.14, f1)
    if side == "Right":
        sk(a["hand"], 0.27, w1)
    else:
        hc = segCF(a["wr"], a["wr"] + a["fd"] * 0.6)
        h1 = sk(pos(hc), 0.2, w1)
        for i, xo in enumerate((-0.17, -0.06, 0.06, 0.17)):
            p1 = pos(hc @ CF(xo, 0.24, 0))
            p2 = p1 + (hc.to_3x3() @ V(xo * 0.6, 0.3 + (0.06 if i == 1 else 0), -0.08))
            p3 = p2 + (hc.to_3x3() @ V(xo * 0.3, 0.22, -0.18))
            k1 = sk(p1, 0.075, h1); k2 = sk(p2, 0.062, k1); sk(p3, 0.048, k2)
            tips.append((p3, (p3 - p2).normalized(), 0.05))
        t1 = pos(hc @ CF(0.26, -0.05, -0.05))
        t2 = t1 + hc.to_3x3() @ V(0.15, 0.25, -0.12)
        k = sk(t1, 0.08, h1); sk(t2, 0.055, k)
        tips.append((t2, (t2 - t1).normalized(), 0.055))
    l = leg[side]
    hp = sk(l["hip"], 0.36, pel)
    th = sk(l["hip"].lerp(l["knee"], 0.5), 0.31, hp)
    kn = sk(l["knee"], 0.22, th)
    cf_ = sk(l["knee"].lerp(l["ankle"], 0.35), 0.22, kn)
    an = sk(l["ankle"], 0.15, cf_)
    sk(V(l["ankle"].x, 0.18, 0.28), 0.17, an)
    bl = sk(V(l["ankle"].x + sx * 0.02, 0.17, -0.45), 0.21, an)
    for t in (-0.17, 0, 0.17):
        tp = V(l["ankle"].x + sx * 0.04 + t, 0.11, -0.86)
        sk(tp, 0.085, bl)
        tips.append((tp + V(0, 0.02, -0.04), V(0, -0.35, -1).normalized(), 0.08))

me = bpy.data.meshes.new("SkinBody")
me.from_pydata([P(p) for p in sv], se, [])
body = bpy.data.objects.new("SkinBody", me)
scene.collection.objects.link(body)
body.modifiers.new("Skin", "SKIN")
for i, r in enumerate(sr):
    d = me.skin_vertices[0].data[i]
    d.radius = (r * S, r * S)
    d.use_root = (i == pel)
body.modifiers.new("Sub", "SUBSURF").levels = 2

# ------------------------------------------------------------------ skin details (fused later)
ell(SKIN, headCF, (2.1, 1.75, 1.85), (40, 24))
ell(SKIN, U(0, 0.5, 0.15), (1.75, 0.65, 1.05))
ell(SKIN, CF(0, 2.32, -0.12), (1.65, 1.3, 1.45), (32, 20))  # pot belly
ell(SKIN, H(-0.42, 0.24, -0.72) @ Ang(0, rad(15), rad(-16)), (0.75, 0.26, 0.45))
ell(SKIN, H(0.42, 0.38, -0.7) @ Ang(0, rad(-15), rad(10)), (0.75, 0.24, 0.42))
eyes = []
for sx in (-1, 1):
    e = H(sx * 0.4, 0.04, -0.84) @ Ang(0, rad(-sx * 20), rad(sx * 12))
    eyes.append(e)
    ell(SKIN, e @ CF(0, 0.12, -0.03) @ Ang(0, 0, rad(-sx * 6)), (0.62, 0.2, 0.26))   # heavy upper lid
    ell(SKIN, e @ CF(0, -0.15, -0.02), (0.52, 0.12, 0.2))                         # eye bag
    ell(SKIN, H(sx * 0.56, -0.24, -0.62), (0.62, 0.5, 0.5))                       # cheek
for c, s in ((V(0, 0.02, -0.98), (0.36, 0.44, 0.5)), (V(0, -0.06, -1.22), (0.3, 0.34, 0.45)),
             (V(0, -0.16, -1.42), (0.26, 0.28, 0.36)), (V(0, -0.3, -1.54), (0.27, 0.3, 0.28))):
    ell(SKIN, H(*c), s)
ball(SKIN, pos(H(0.13, -0.08, -1.3)), 0.1)
ell(SKIN, H(0, -0.78, -0.48), (0.75, 0.55, 0.6))
ell(SKIN, H(0, -0.98, -0.62), (0.3, 0.26, 0.3))
for p, d in ((H(-0.62, -0.05, -0.7), 0.13), (H(0.68, 0.55, -0.42), 0.09), (H(0.2, 0.84, -0.2), 0.1)):
    ball(SKIN, pos(p), d)
ears = {}
for side, sx in (("Left", -1), ("Right", 1)):
    base = pos(H(sx * 0.98, 0.12, 0.05))
    d = V(sx, 0.3, 0.45).normalized()
    Lr, n = 2.5, 24
    tipP = None
    for i in range(1, n + 1):
        t = (i - 0.5) / n
        w = 1.02 * (1 - t) ** 0.8 + 0.08
        p = base + d * Lr * t + V(0, t * t * 0.45, 0)
        cf = lookAt(p, p + d + V(0, t * 0.5, 0))
        ell(SKIN, cf, (0.16, w, Lr / n * 3.2))
        tipP = p
        if i < n - 2:
            nrm = cf.col[0].xyz
            if nrm.z > 0: nrm = -nrm
            ell(("EarInner", "EarInner"), CF(nrm * 0.055 + V(0, -0.04, 0)) @ cf, (0.05, w * 0.55, Lr / n * 3.0))
        if i == 6 and side == "Right":
            ball(("Earring", "Gold", "RightEar"), pos(cf @ CF(0, -w * 0.45, 0)), 0.16)
    ears[side] = (base, tipP + d * 0.15)
for side in ("Left", "Right"):
    a, l = arm[side], leg[side]
    ball(SKIN, a["el"], 0.42)
    ball(SKIN, l["knee"], 0.48)
    ell(SKIN, segCF(a["sh"], a["el"]), (0.52, 0.75, 0.52))
    ell(SKIN, segCF(a["el"], a["wr"]) @ CF(0, -0.15, 0), (0.44, 0.55, 0.44))
    ell(SKIN, segCF(l["hip"], l["knee"]), (0.62, 0.8, 0.64))
    ell(SKIN, segCF(l["knee"], l["ankle"]) @ CF(0, -0.15, 0.06), (0.44, 0.5, 0.5))
ball(SKIN, neckP + V(0, 0.12, -0.33), 0.2)  # adam's apple
for side, sx in (("Left", -1), ("Right", 1)):
    l = leg[side]
    ell(SKIN, CF(l["knee"] + V(0, 0.02, -0.17)), (0.3, 0.34, 0.2))  # kneecap
    for dx in (-0.1, 0.1):
        ball(SKIN, l["ankle"] + V(dx, 0.0, 0.0), 0.15)              # ankle bones
# right fist knuckles + thumb
rh = segCF(arm["Right"]["wr"], arm["Right"]["wr"] + arm["Right"]["fd"] * 0.6)
for x in (-0.18, -0.06, 0.06, 0.18):
    ball(SKIN, pos(rh @ CF(x, 0.16, -0.2)), 0.17)
ell(SKIN, rh @ CF(-0.26, 0.05, -0.12) @ Ang(0, 0, rad(-30)), (0.17, 0.36, 0.17))

# ------------------------------------------------------------------ face props (rigid on Head)
FACE = lambda n, m: (n, m, "Head")
for sx, e in zip((-1, 1), eyes):
    ell(FACE("Eyes", "Eye"), e @ CF(0, 0, -0.02), (0.5, 0.26, 0.17))
    ell(FACE("Pupils", "Pupil"), e @ CF(0.1, -0.01, -0.08), (0.08, 0.17, 0.05))
mouthCF = H(0.05, -0.5, -0.72) @ Ang(0, 0, rad(7))
curlCF = H(0.58, -0.38, -0.66) @ Ang(0, rad(-30), rad(35))
ell(FACE("MouthInside", "Mouth"), mouthCF @ CF(0, 0, 0.05), (1.0, 0.13, 0.3))
ell(FACE("MouthInside", "Mouth"), curlCF @ CF(0, 0, 0.04), (0.3, 0.1, 0.2))
for i, x in enumerate((-0.28, -0.13, 0.02, 0.17, 0.3)):
    ell(FACE("Teeth", "Tooth"), mouthCF @ CF(x, 0.045, -0.09), (0.09, 0.07 + (i % 2) * 0.03, 0.07))
ell(FACE("Teeth", "Tooth"), mouthCF @ CF(-0.33, 0.08, -0.1) @ Ang(0, 0, rad(8)), (0.1, 0.3, 0.1))
ell(FACE("Teeth", "Tooth"), mouthCF @ CF(0.34, 0.09, -0.08) @ Ang(0, 0, rad(-6)), (0.11, 0.34, 0.11))
for h in ((-0.1, 0.1, -0.12, 0.28), (0.08, 0.2, 0.1, 0.32), (0.22, 0.05, 0.2, 0.22)):
    a = pos(H(h[0], 0.82, h[1]))
    cyl(FACE("Hair", "Hair"), a, a + V(h[2], h[3], 0.12), 0.04, 6)

for p, d, r in tips:
    base = p + d * (r * 0.4)
    bmesh.ops.create_cone(G("Claws", "Claw"), cap_ends=True, segments=8, radius1=0.0, radius2=r * S, depth=r * 3.2 * S,
                          matrix=A4S @ lookAt(base + d * r * 1.6, base + d * 3) @ Matrix.Identity(4))

# ------------------------------------------------------------------ clothes (weights copied from skin)
CL = lambda n, m: (n, m, None)
vest_bm = bmesh.new()
bmesh.ops.create_uvsphere(vest_bm, u_segments=32, v_segments=18, radius=1.0)
kill = [f for f in vest_bm.faces if (abs(f.calc_center_median().x) < 0.22 and f.calc_center_median().z < 0)
        or f.calc_center_median().y > 0.82 or f.calc_center_median().y < -0.88]
bmesh.ops.delete(vest_bm, geom=kill, context="FACES")
for v in vest_bm.verts:
    if v.is_boundary and v.co.y < -0.6:
        v.co.y += random.uniform(0.0, 0.1)
    v.co += v.co.normalized() * noise.noise(v.co * 2.5) * 0.035
bmesh.ops.transform(vest_bm, matrix=A4S @ U(0, 0.0, 0.08) @ Diag((2.05 / 2, 1.5 / 2, 1.72 / 2)), verts=vest_bm.verts)
belt_bm = bmesh.new()
bmesh.ops.create_cone(belt_bm, cap_ends=False, segments=40, radius1=1, radius2=1, depth=2,
                      matrix=A4S @ CF(0, 2.0, 0.02) @ Ang(rad(90), 0, 0) @ Diag((1.72 / 2, 1.66 / 2, 0.3 / 2)))
shell = {}
for name, bm_, mname, thick in (("Vest", vest_bm, "Leather", 0.06), ("Belt", belt_bm, "LeatherDark", 0.07)):
    m_ = bpy.data.meshes.new(name); bm_.to_mesh(m_); bm_.free()
    o = bpy.data.objects.new(name, m_); scene.collection.objects.link(o)
    o.data.materials.append(MATS[mname])
    sm = o.modifiers.new("Solid", "SOLIDIFY"); sm.thickness = thick * S; sm.offset = 1
    o.modifiers.new("Sub", "SUBSURF").levels = 1
    shell[name] = o
for i in range(11):
    a = rad(-125 + i * 25)
    d_ = 0.5 + (i % 3) * 0.06
    ell(CL("Fur", "Fur"), CF(pos(U(math.sin(a) * 0.92, 0.66 + (i % 2) * 0.05, math.cos(a) * 0.62 + 0.05))) @ Ang(0, a, rad(random.uniform(-20, 20))), (d_ * 1.1, d_, d_ * 0.95), (20, 12))
ell(CL("Shorts", "Cloth"), CF(0, 1.9, 0.05), (1.62, 0.85, 1.62))
for side in ("Left", "Right"):
    l, a = leg[side], arm[side]
    cyl(CL("Shorts", "Cloth"), l["hip"], l["hip"].lerp(l["knee"], 0.5), 0.78, 20)
    cyl(CL("Wraps", "Cloth"), a["wr"] - a["fd"] * 0.42, a["wr"] - a["fd"] * 0.02, 0.4, 16)
    cyl(CL("WrapBands", "LeatherDark"), a["wr"] - a["fd"] * 0.3, a["wr"] - a["fd"] * 0.22, 0.44, 16)
lk = leg["Left"]
cyl(CL("Wraps", "Cloth"), lk["knee"].lerp(lk["ankle"], 0.2), lk["knee"].lerp(lk["ankle"], 0.4), 0.5, 16)
def strip(M, w, h, seed):
    bm_ = bmesh.new()
    nx, ny = 5, 10
    rows = []
    for j in range(ny + 1):
        row = []
        for i in range(nx + 1):
            u, t = i / nx - 0.5, j / ny  # t = 0 at the belt, 1 at the hem
            z = noise.noise(V(u * 2 + seed, t * 2.5, seed)) * 0.07 * t + math.sin(u * 9 + seed) * 0.02 * t
            y = -t * h
            if j == ny: y += random.uniform(0, 0.16)  # tattered hem
            row.append(bm_.verts.new(V(u * w * (1 + 0.12 * t), y, z)))
        rows.append(row)
    for j in range(ny):
        for i in range(nx):
            bm_.faces.new((rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i]))
    bmesh.ops.transform(bm_, matrix=A4S @ M, verts=bm_.verts)
    m_ = bpy.data.meshes.new("strip"); bm_.to_mesh(m_); bm_.free()
    G("Loincloth", "Cloth").from_mesh(m_); bpy.data.meshes.remove(m_)
strip(CF(-0.18, 1.98, -0.84) @ Ang(rad(-5), 0, rad(3)), 0.52, 0.95, 1.3)
strip(CF(0.25, 1.98, -0.82) @ Ang(rad(-4), 0, rad(-5)), 0.44, 1.08, 4.1)
strip(CF(0, 1.98, 0.86) @ Ang(0, rad(180), 0) @ Ang(rad(-6), 0, 0), 0.92, 0.95, 7.7)
for i in range(-2, 3):
    ell(CL("Necklace", "Tooth"), U(i * 0.16, 0.36 - abs(i) * 0.06, -0.9 + abs(i) * 0.06) @ Ang(0, 0, rad(i * 12)), (0.1, 0.25, 0.1))
# rigid belt props
LT = lambda n, m: (n, m, "LowerTorso")
ell(LT("Pouch", "Leather"), CF(-0.86, 1.86, -0.32), (0.42, 0.5, 0.36))
ell(LT("PouchFlap", "LeatherDark"), CF(-0.86, 2.04, -0.32), (0.44, 0.2, 0.38))
box(LT("Buckle", "Iron"), CF(0.12, 2.0, -0.86), (0.32, 0.26, 0.08))
cyl(LT("Cord", "LeatherDark"), V(0.68, 2.0, -0.85), V(0.72, 1.86, -0.72), 0.04, 6)
ball(LT("Skull", "Tooth"), V(0.72, 1.72, -0.72), 0.34)
for x in (0.66, 0.79):
    ball(LT("SkullEyes", "Mouth"), V(x, 1.75, -0.88), 0.09)
# pauldron (rigid on right upper arm)
RU = lambda n, m: (n, m, "RightUpperArm")
sh = arm["Right"]["sh"]
ell(RU("Pauldron", "Iron"), CF(sh + V(0.1, 0.24, 0)) @ Ang(0, 0, rad(-20)), (0.9, 0.52, 0.9))
bmesh.ops.create_cone(G(*RU("Spike", "IronDark")), cap_ends=True, segments=10, radius1=0.09 * S, radius2=0.0, depth=0.5 * S,
                      matrix=A4S @ CF(sh + V(0.33, 0.62, 0.02)) @ Ang(0, 0, rad(-28)) @ Ang(rad(-90), 0, 0))

# ------------------------------------------------------------------ sword (rigid on Sword bone)
fistP = arm["Right"]["hand"]
sdir = V(0.1, 0.45, -1).normalized()
bf = lookAt(fistP, fistP + sdir)
def SW(x, y, z): return bf @ CF(x, y, z)
SWG = lambda n, m: (n, m, "Sword")
cyl(SWG("Grip", "LeatherDark"), pos(SW(0, 0, 0.42)), pos(SW(0, 0, -0.42)), 0.17)
for z in (0.3, 0.05, -0.25):
    cyl(SWG("GripWrap", "Cloth"), pos(SW(0, 0, z + 0.04)), pos(SW(0, 0, z - 0.04)), 0.2)
ball(SWG("Pommel", "IronDark"), pos(SW(0, 0, 0.5)), 0.28)
box(SWG("Guard", "IronDark"), SW(0, -0.05, -0.47), (0.16, 0.85, 0.16))
for y in (0.38, -0.48):
    ball(SWG("Guard", "IronDark"), pos(SW(0, y, -0.47)), 0.2)
top = 0.15
prof = [(top, -0.52), (top, -2.5), (-0.33, -2.84), (-0.31, -2.3), (-0.22, -1.3), (-0.15, -0.52)]
bm_ = G(*SWG("Blade", "Iron"))
def th(y): return 0.006 + 0.03 * max(0.0, min(1.0, (y + 0.33) / 0.48))
prof = [(top, -0.52), (top, -1.5), (top, -2.5), (-0.33, -2.84), (-0.31, -2.3), (-0.27, -1.75), (-0.2, -1.7), (-0.25, -1.62),
        (-0.22, -1.2), (-0.17, -1.12), (-0.2, -1.05), (-0.18, -0.8), (-0.15, -0.52)]
vf = [bm_.verts.new(A4S @ SW(-th(y), y, z).translation) for y, z in prof]
vb = [bm_.verts.new(A4S @ SW(th(y), y, z).translation) for y, z in prof]
bm_.faces.new(vf); bm_.faces.new(list(reversed(vb)))
for i in range(len(prof)):
    j = (i + 1) % len(prof)
    bm_.faces.new((vf[i], vf[j], vb[j], vb[i]))
box(SWG("Fuller", "IronDark"), SW(0, top - 0.09, -1.45), (0.075, 0.06, 1.6))

# ------------------------------------------------------------------ build objects
def obj_from_bm(name, bm_, material):
    m_ = bpy.data.meshes.new(name)
    bmesh.ops.remove_doubles(bm_, verts=bm_.verts, dist=1e-6)
    bm_.to_mesh(m_); bm_.free()
    o = bpy.data.objects.new(name, m_); scene.collection.objects.link(o)
    o.data.materials.append(MATS[material])
    return o
def bake(o):
    dg = bpy.context.evaluated_depsgraph_get()
    m_ = bpy.data.meshes.new_from_object(o.evaluated_get(dg))
    o.modifiers.clear()
    old = o.data; o.data = m_; bpy.data.meshes.remove(old)
    print("bake", o.name, len(m_.vertices), "verts")
    return o

objs = {}
for name, (bm_, material, bone) in groups.items():
    objs[name] = (obj_from_bm(name, bm_, material), bone)

# fuse the skin: body skeleton + details -> voxel remesh -> smooth -> carve mouth -> decimate
bake(body)
union = objs.pop("SkinUnion")[0]
bm_ = bmesh.new(); bm_.from_mesh(union.data); bm_.from_mesh(body.data); bm_.to_mesh(union.data); bm_.free()
bpy.data.objects.remove(body)
rm = union.modifiers.new("Remesh", "REMESH"); rm.mode = "VOXEL"; rm.voxel_size = 0.014 * S
sm = union.modifiers.new("Smooth", "SMOOTH"); sm.factor = 0.6; sm.iterations = 3
bake(union)
# clean, groove-free copy of the skin used only to solve the bone weights
proxy = bpy.data.objects.new("WeightProxy", union.data.copy()); scene.collection.objects.link(proxy)
pd = proxy.modifiers.new("Dec", "DECIMATE"); pd.ratio = 14000 / max(1, len(proxy.data.polygons))
bake(proxy)
cut_bm = bmesh.new()
bmesh.ops.create_uvsphere(cut_bm, u_segments=32, v_segments=16, radius=1.0, matrix=A4S @ mouthCF @ CF(0, 0, -0.05) @ Diag((1.02 / 2, 0.15 / 2, 0.5 / 2)))
bmesh.ops.create_uvsphere(cut_bm, u_segments=16, v_segments=10, radius=1.0, matrix=A4S @ curlCF @ CF(0, 0, -0.04) @ Diag((0.34 / 2, 0.12 / 2, 0.36 / 2)))
bvh = BVHTree.FromObject(union, bpy.context.evaluated_depsgraph_get())
def hit(x, y):
    o = A4S @ V(x, y, -6); d = (A4S.to_3x3() @ V(0, 0, 1)).normalized()
    loc, nrm, _, _ = bvh.ray_cast(o, d)
    return loc
def headHit(x, y):  # x, y in head space (roughly; the head is only tilted 5 degrees)
    hp = headCF @ V(x, y, 0)
    return hit(hp.x, hp.y)
def groove(pts, width, depth):
    hs = [headHit(*p) for p in pts]
    for a, b in zip(hs, hs[1:]):
        if a is None or b is None: continue
        q = (b - a).to_track_quat("Y", "Z").to_matrix().to_4x4()
        L = (b - a).length
        bmesh.ops.create_uvsphere(cut_bm, u_segments=10, v_segments=6, radius=1.0,
                                  matrix=Matrix.Translation((a + b) / 2) @ q @ Diag((width / 2 * S, L * 0.62, depth / 2 * S)))
groove([(-0.42, 0.5), (-0.15, 0.56), (0.12, 0.55), (0.4, 0.5)], 0.045, 0.07)       # forehead wrinkles
groove([(-0.32, 0.63), (0.0, 0.67), (0.3, 0.63)], 0.04, 0.06)
for sx in (-1, 1):
    groove([(sx * 0.2, -0.14), (sx * 0.33, -0.3), (sx * 0.46, -0.44), (sx * 0.52, -0.52)], 0.045, 0.06)  # smile lines
    for dy in (-0.06, 0.04, 0.14):                                                                     # crow's feet
        groove([(sx * 0.68, 0.06 + dy * 0.4), (sx * 0.84, 0.06 + dy)], 0.03, 0.05)
    bmesh.ops.create_uvsphere(cut_bm, u_segments=10, v_segments=6, radius=1.0,   # nostrils under the drooping tip
                              matrix=A4S @ H(sx * 0.08, -0.47, -1.49) @ Diag((0.06, 0.07, 0.07)))
bb = hit(0, 2.2)
if bb: bmesh.ops.create_uvsphere(cut_bm, u_segments=10, v_segments=6, radius=0.07 * S, matrix=Matrix.Translation(bb))
cutter = obj_from_bm("MouthCut", cut_bm, "Mouth")
bm2 = bmesh.new(); bm2.from_mesh(cutter.data)
bmesh.ops.remove_doubles(bm2, verts=bm2.verts, dist=1e-6); bm2.to_mesh(cutter.data); bm2.free()
bo = union.modifiers.new("Mouth", "BOOLEAN"); bo.operation = "DIFFERENCE"; bo.object = cutter; bo.solver = "EXACT"; bo.use_self = True
bake(union)
bpy.data.objects.remove(cutter)
high = bpy.data.objects.new("SkinHigh", union.data.copy()); scene.collection.objects.link(high)
tris = sum(len(p.vertices) - 2 for p in union.data.polygons)
dc = union.modifiers.new("Dec", "DECIMATE"); dc.ratio = min(1.0, 18000 / max(1, tris))
bake(union)
for p in union.data.polygons: p.use_smooth = True
union.name = "GoblinBody"; union.data.name = "GoblinBody"
def post(name, *mods):
    if name not in objs: return
    o = objs[name][0]
    for kind, cfg in mods:
        m_ = o.modifiers.new(kind, kind)
        for k, v in cfg.items(): setattr(m_, k, v)
    bake(o)
furtex = bpy.data.textures.new("FurClumps", "VORONOI"); furtex.noise_scale = 0.12
post("Loincloth", ("SOLIDIFY", {"thickness": 0.035 * S}), ("SUBSURF", {"levels": 1}))
post("Fur", ("SUBSURF", {"levels": 1}), ("DISPLACE", {"texture": furtex, "strength": -0.09 * S, "mid_level": 0.5}))
for n in ("Buckle", "Guard", "Blade", "Fuller", "Pommel"):
    post(n, ("BEVEL", {"width": 0.012 * S, "segments": 2, "limit_method": "ANGLE"}))
for name in ("Vest", "Belt"):
    bake(shell[name]); objs[name] = (shell[name], None)
for o, _ in objs.values():
    for p in o.data.polygons: p.use_smooth = True

# ------------------------------------------------------------------ armature (R15 bone names)
arm_data = bpy.data.armatures.new("GoblinRig")
rig = bpy.data.objects.new("GoblinRig", arm_data)
scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode="EDIT")
eb = arm_data.edit_bones
def addb(name, head, tail, parent=None):
    b = eb.new(name); b.head = P(head); b.tail = P(tail)
    if parent: b.parent = eb[parent]
    return b
addb("HumanoidRootPart", V(0, 2.3, 0), V(0, 2.3, 0.6))
addb("LowerTorso", J["root"], J["waist"], "HumanoidRootPart")
addb("UpperTorso", J["waist"], neckP, "LowerTorso")
addb("Head", neckP, headC + V(0, 1.0, -0.2), "UpperTorso")
for side in ("Left", "Right"):
    a, l = arm[side], leg[side]
    addb(side + "UpperArm", a["sh"], a["el"], "UpperTorso")
    addb(side + "LowerArm", a["el"], a["wr"], side + "UpperArm")
    addb(side + "Hand", a["wr"], a["handEnd"], side + "LowerArm")
    addb(side + "UpperLeg", l["hip"], l["knee"], "LowerTorso")
    addb(side + "LowerLeg", l["knee"], l["ankle"], side + "UpperLeg")
    addb(side + "Foot", l["ankle"], l["toe"], side + "LowerLeg")
    addb(side + "Ear", ears[side][0], ears[side][1], "Head")
addb("Sword", fistP, fistP + sdir * 2.8, "RightHand")
bpy.ops.object.mode_set(mode="OBJECT")

# body weights: heat weights solved on the proxy, envelope weights as a fallback
deform = [b for b in arm_data.bones if b.name not in ("HumanoidRootPart", "Sword")]
for n in ("HumanoidRootPart", "Sword"):
    arm_data.bones[n].use_deform = False
bpy.ops.object.select_all(action="DESELECT")
proxy.select_set(True); rig.select_set(True)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.parent_set(type="ARMATURE_AUTO")
for n in ("HumanoidRootPart", "Sword"):
    arm_data.bones[n].use_deform = True
weighted = sum(1 for v in proxy.data.vertices if any(g.weight > 0.01 for g in v.groups))
print("heat-weighted proxy verts:", weighted, "/", len(proxy.data.vertices))

def seg_dist(p, a, b):
    ab = b - a; t = max(0.0, min(1.0, (p - a).dot(ab) / max(1e-9, ab.dot(ab))))
    return (p - (a + ab * t)).length
def envelope(o):
    """distance-to-bone weights: nearest bones only, smooth falloff"""
    segs = [(b.name, b.head_local.copy(), b.tail_local.copy()) for b in deform]
    for g in [b.name for b in deform]:
        if g not in o.vertex_groups: o.vertex_groups.new(name=g)
    for v in o.data.vertices:
        p = o.matrix_world @ v.co
        ds = sorted((seg_dist(p, a, b), n) for n, a, b in segs)
        dmin = ds[0][0]
        ws = [(n, (1.0 / max(d, 0.02)) ** 6) for d, n in ds if d < dmin + 0.25][:3]
        tot = sum(w for _, w in ws)
        for n, w in ws:
            o.vertex_groups[n].add([v.index], w / tot, "REPLACE")
if weighted < 0.9 * len(proxy.data.vertices):
    print("heat weights incomplete -> envelope weights")
    for g in list(proxy.vertex_groups): proxy.vertex_groups.remove(g)
    envelope(proxy)

# skin and clothes copy weights from the nearest proxy vertex
mw = proxy.matrix_world
kd = KDTree(len(proxy.data.vertices))
for v in proxy.data.vertices: kd.insert(mw @ v.co, v.index)
kd.balance()
gname = {g.index: g.name for g in proxy.vertex_groups}
def skin_weights(o):
    for g in proxy.vertex_groups:
        if g.name not in o.vertex_groups: o.vertex_groups.new(name=g.name)
    for v in o.data.vertices:
        _, idx, _ = kd.find(o.matrix_world @ v.co)
        for ge in proxy.data.vertices[idx].groups:
            o.vertex_groups[gname[ge.group]].add([v.index], ge.weight, "REPLACE")
skin_weights(union)
union.parent = rig
union.modifiers.new("Armature", "ARMATURE").object = rig
print("body groups:", len(union.vertex_groups), "verts:", len(union.data.vertices))
def rigid(o, bone):
    o.vertex_groups.new(name=bone).add([v.index for v in o.data.vertices], 1.0, "REPLACE")
for name, (o, bone) in objs.items():
    if name == "EarInner":
        skin_weights(o)
    elif bone: rigid(o, bone)
    else: skin_weights(o)
    o.parent = rig
    o.modifiers.new("Armature", "ARMATURE").object = rig

bpy.data.objects.remove(proxy)

# ------------------------------------------------------------------ merge pieces that share a material
bymat = {}
for o, _ in objs.values():
    bymat.setdefault(o.data.materials[0].name, []).append(o)
for mname, lst in bymat.items():
    if mname == "Skin":
        lst = [union] + lst
    bpy.ops.object.select_all(action="DESELECT")
    for o in lst: o.select_set(True)
    bpy.context.view_layer.objects.active = lst[0]
    if len(lst) > 1: bpy.ops.object.join()
    lst[0].name = "Goblin_" + mname
union.name = "Goblin_Skin"
objs = {o.name: (o, None) for o in bpy.data.objects if o.type == "MESH" and o != union and o.name != "SkinHigh"}

# ------------------------------------------------------------------ stats, export
tot = 0
for o in [union] + [o for o, _ in objs.values()]:
    t = sum(len(p.vertices) - 2 for p in o.data.polygons)
    tot += t
print("GoblinBody tris:", sum(len(p.vertices) - 2 for p in union.data.polygons), "total tris:", tot, "objects:", len(objs) + 1)

bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "goblin.blend"))
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, "goblin.fbx"), use_selection=False, object_types={"ARMATURE", "MESH"},
                         add_leaf_bones=False, bake_anim=False, axis_forward="-Z", axis_up="Y",
                         apply_unit_scale=True, mesh_smooth_type="FACE", use_armature_deform_only=False)
print("exported", OUT)
