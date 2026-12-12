# Paints the goblin with procedural materials and bakes them into PBR textures
# (color / normal / roughness / metalness) for Roblox SurfaceAppearance and other apps.
# blender -b <dir>/goblin.blend -P tools/blender/goblin_texture.py -- <dir> [size]
#   Skin: high-res sculpt (SkinHigh) -> low-poly Goblin_Skin (selected-to-active), incl. AO and crevice shading
#   Gear: every prop/cloth mesh joined into Goblin_Gear and baked onto one texture atlas
import bpy, sys, os, math
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
OUT = argv[0]
SIZE = int(argv[1]) if len(argv) > 1 else 2048
TEX = os.path.join(OUT, "textures"); os.makedirs(TEX, exist_ok=True)
sc = bpy.context.scene
sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 16
sc.render.bake.margin = 8
objs = bpy.data.objects
A4 = lambda x, y, z: Vector((-x, z, y))  # roblox stud space -> blender space

def lin(c): return tuple((v / 255) ** 2.2 for v in c) + (1,)

class Tree:
    def __init__(self, mat):
        mat.use_nodes = True
        self.nt = mat.node_tree; self.nt.nodes.clear()
        self.out = self.n("ShaderNodeOutputMaterial")
        self.pos = self.n("ShaderNodeTexCoord").outputs["Object"]
    def n(self, t, **kw):
        node = self.nt.nodes.new(t)
        for k, v in kw.items(): setattr(node, k, v)
        return node
    def L(self, a, b): self.nt.links.new(a, b)
    def put(self, sock, v):
        if hasattr(v, "is_output"): self.L(v, sock)
        else: sock.default_value = v
    def noise(self, scale, detail=4, rough=0.5, dist=0.0, vec=None, stretch=None):
        t = self.n("ShaderNodeTexNoise")
        t.inputs["Scale"].default_value = scale; t.inputs["Detail"].default_value = detail
        t.inputs["Roughness"].default_value = rough; t.inputs["Distortion"].default_value = dist
        v = vec or self.pos
        if stretch:
            m = self.n("ShaderNodeMapping"); m.inputs["Scale"].default_value = stretch; self.L(v, m.inputs["Vector"]); v = m.outputs[0]
        self.L(v, t.inputs["Vector"])
        return t.outputs["Fac"]
    def voronoi(self, scale, feature="F1", rand=1.0):
        t = self.n("ShaderNodeTexVoronoi", feature=feature)
        t.inputs["Scale"].default_value = scale; t.inputs["Randomness"].default_value = rand
        self.L(self.pos, t.inputs["Vector"])
        return t.outputs["Distance"]
    def wave(self, scale, direction="X", dist=0.0, detail=2.0, wtype="BANDS"):
        t = self.n("ShaderNodeTexWave", wave_type=wtype, bands_direction=direction)
        t.inputs["Scale"].default_value = scale; t.inputs["Distortion"].default_value = dist; t.inputs["Detail"].default_value = detail
        self.L(self.pos, t.inputs["Vector"])
        return t.outputs["Fac"]
    def ramp(self, fac, stops):
        r = self.n("ShaderNodeValToRGB"); el = r.color_ramp.elements
        el[0].position, el[0].color = stops[0][0], lin(stops[0][1])
        el[1].position, el[1].color = stops[-1][0], lin(stops[-1][1])
        for p, c in stops[1:-1]:
            e = el.new(p); e.color = lin(c)
        self.L(fac, r.inputs["Fac"])
        return r.outputs["Color"]
    def mr(self, v, a, b, c, d):
        m = self.n("ShaderNodeMapRange", clamp=True)
        self.put(m.inputs["Value"], v)
        m.inputs["From Min"].default_value, m.inputs["From Max"].default_value = a, b
        m.inputs["To Min"].default_value, m.inputs["To Max"].default_value = c, d
        return m.outputs["Result"]
    def math(self, op, a, b=0.0):
        m = self.n("ShaderNodeMath", operation=op); self.put(m.inputs[0], a); self.put(m.inputs[1], b)
        return m.outputs[0]
    def mix(self, fac, a, b, blend="MIX"):
        m = self.n("ShaderNodeMix", data_type="RGBA", blend_type=blend)
        self.put(m.inputs[0], fac)
        self.put(m.inputs[6], lin(a) if isinstance(a, tuple) and len(a) == 3 else a)
        self.put(m.inputs[7], lin(b) if isinstance(b, tuple) and len(b) == 3 else b)
        return m.outputs[2]
    def dist(self, point):
        d = self.n("ShaderNodeVectorMath", operation="DISTANCE"); self.L(self.pos, d.inputs[0]); d.inputs[1].default_value = point
        return d.outputs["Value"]
    def bump(self, height, strength, distance, normal=None):
        b = self.n("ShaderNodeBump"); self.put(b.inputs["Height"], height)
        b.inputs["Strength"].default_value = strength; b.inputs["Distance"].default_value = distance
        if normal is not None: self.L(normal, b.inputs["Normal"])
        return b.outputs["Normal"]
    def finish(self, color, rough, metal, normal):
        """Principled for viewing/normal bake, emission node for value bakes."""
        self.bsdf = self.n("ShaderNodeBsdfPrincipled")
        self.put(self.bsdf.inputs["Base Color"], color); self.put(self.bsdf.inputs["Roughness"], rough)
        self.put(self.bsdf.inputs["Metallic"], metal)
        if normal is not None: self.L(normal, self.bsdf.inputs["Normal"])
        self.emit = self.n("ShaderNodeEmission")
        self.sockets = {"color": color, "rough": rough, "metal": metal}
        self.L(self.bsdf.outputs[0], self.out.inputs["Surface"])
    def show(self, what):
        if what == "normal":
            self.L(self.bsdf.outputs[0], self.out.inputs["Surface"])
        else:
            v = self.sockets[what]
            if isinstance(v, (int, float)): v = (v, v, v, 1)
            self.put(self.emit.inputs["Color"], v)
            self.L(self.emit.outputs[0], self.out.inputs["Surface"])

# ------------------------------------------------------------------ recipes
def paint_skin(t):
    n1 = t.noise(2.5, 6)
    base = t.ramp(n1, [(0.35, (66, 90, 36)), (0.5, (86, 112, 48)), (0.68, (110, 128, 56))])
    n2 = t.noise(9, 3)
    base = t.mix(0.3, base, t.ramp(n2, [(0.3, (78, 98, 42)), (0.7, (104, 122, 54))]))
    belly = t.mr(t.dist(A4(0, 2.25, -0.55)), 0.25, 0.85, 0.75, 0.0)
    base = t.mix(belly, base, (132, 140, 84))
    flush = None
    for p, r, k in [((0, 3.99, -2.48), 0.32, 0.9), ((-3.1, 5.6, 0.1), 0.9, 0.8), ((3.1, 5.6, 0.1), 0.9, 0.8),
                    ((-0.56, 4.05, -1.5), 0.32, 0.45), ((0.56, 4.05, -1.5), 0.32, 0.45),
                    ((1.3, 1.95, -1.7), 0.35, 0.6), ((-1.4, 0.85, -0.95), 0.4, 0.6),
                    ((-1.3, 2.3, -0.3), 0.3, 0.5), ((1.3, 2.3, -0.4), 0.3, 0.5),
                    ((-0.68, 1.1, -0.5), 0.32, 0.5), ((0.68, 1.1, -0.5), 0.32, 0.5),
                    ((-0.62, 0.12, -0.85), 0.4, 0.5), ((0.62, 0.12, -0.85), 0.4, 0.5)]:
        m = t.mr(t.dist(A4(*p)), 0.0, r, k, 0.0)
        flush = m if flush is None else t.math("MAXIMUM", flush, m)
    base = t.mix(flush, base, (146, 98, 68))
    geo = t.n("ShaderNodeNewGeometry")
    crev = t.mr(geo.outputs["Pointiness"], 0.44, 0.5, 0.75, 0.0)
    ridge = t.mr(geo.outputs["Pointiness"], 0.51, 0.58, 0.0, 0.45)
    base = t.mix(crev, base, (44, 62, 26))
    base = t.mix(ridge, base, (136, 150, 90))
    spots = t.math("MULTIPLY", t.mr(t.voronoi(16), 0.0, 0.1, 1.0, 0.0), t.mr(t.noise(3.5), 0.55, 0.62, 0.0, 0.55))
    base = t.mix(spots, base, (66, 88, 38))
    ao = t.n("ShaderNodeAmbientOcclusion", samples=16, only_local=True); ao.inputs["Distance"].default_value = 0.4
    base = t.mix(1.0, base, t.mr(ao.outputs["AO"], 0.0, 1.0, 0.4, 1.0), "MULTIPLY")
    rough = t.mr(t.math("ADD", n2, crev), 0.0, 1.5, 0.42, 0.7)
    nrm = t.bump(t.noise(70, 2), 0.18, 0.015)
    nrm = t.bump(t.voronoi(24, "SMOOTH_F1"), 0.25, 0.03, nrm)
    nrm = t.bump(n1, 0.12, 0.06, nrm)
    t.finish(base, rough, 0.0, nrm)

def paint_leather(t, c, dark=1.0):
    c = tuple(v * dark for v in c)
    n = t.noise(6, 8, 0.6)
    base = t.ramp(n, [(0.3, tuple(v * 0.7 for v in c)), (0.7, tuple(min(255, v * 1.18) for v in c))])
    scratch = t.mr(t.noise(5, 3, stretch=(1, 1, 14)), 0.62, 0.66, 0.0, 0.45)
    base = t.mix(scratch, base, tuple(min(255, v * 1.5) for v in c))
    grime = t.mr(t.noise(2.2, 4), 0.5, 0.7, 0.0, 0.5)
    base = t.mix(grime, base, tuple(v * 0.5 for v in c))
    nrm = t.bump(t.voronoi(14, "SMOOTH_F1"), 0.35, 0.02)
    nrm = t.bump(t.noise(40, 6), 0.25, 0.01, nrm)
    nrm = t.bump(scratch, 0.3, 0.01, nrm)
    t.finish(base, t.mr(n, 0, 1, 0.55, 0.85), 0.0, nrm)

def paint_cloth(t, c):
    weave = t.math("MULTIPLY", t.wave(90, "X"), t.wave(90, "Y"))
    n = t.noise(3, 6)
    base = t.ramp(n, [(0.3, tuple(v * 0.72 for v in c)), (0.7, tuple(min(255, v * 1.12) for v in c))])
    stain = t.mr(t.noise(1.6, 5), 0.55, 0.68, 0.0, 0.6)
    base = t.mix(stain, base, (64, 50, 34))
    base = t.mix(t.mr(weave, 0, 1, 0.25, 0.0), base, tuple(v * 0.6 for v in c))
    nrm = t.bump(weave, 0.3, 0.008)
    nrm = t.bump(t.noise(18, 4), 0.2, 0.02, nrm)
    t.finish(base, 0.95, 0.0, nrm)

def paint_fur(t):
    fib = t.wave(30, "Z", dist=10, detail=8)
    n = t.noise(4, 5)
    base = t.ramp(t.math("ADD", t.math("MULTIPLY", fib, 0.6), t.math("MULTIPLY", n, 0.5)),
                  [(0.25, (46, 36, 26)), (0.55, (92, 76, 58)), (0.85, (150, 128, 100))])
    nrm = t.bump(fib, 0.7, 0.03)
    nrm = t.bump(t.noise(60, 3), 0.3, 0.01, nrm)
    t.finish(base, 1.0, 0.0, nrm)

def paint_iron(t, c, rust_amt=0.55):
    rustn = t.noise(3.2, 10, 0.65)
    rust = t.mr(rustn, rust_amt, rust_amt + 0.06, 0.0, 1.0)
    rustc = t.ramp(t.noise(14, 6), [(0.3, (96, 46, 22)), (0.7, (164, 92, 46))])
    n = t.noise(8, 6)
    metal = t.ramp(n, [(0.3, tuple(v * 0.75 for v in c)), (0.7, tuple(min(255, v * 1.1) for v in c))])
    scratch = t.mr(t.noise(6, 2, stretch=(1, 22, 1)), 0.64, 0.68, 0.0, 0.6)
    metal = t.mix(scratch, metal, tuple(min(255, v * 1.4) for v in c))
    grime = t.mr(t.noise(2.5, 4), 0.55, 0.7, 0.0, 0.5)
    metal = t.mix(grime, metal, (40, 36, 32))
    base = t.mix(rust, metal, rustc)
    rough = t.mr(rust, 0, 1, 0.32, 0.92)
    metal_v = t.mr(rust, 0, 1, 0.95, 0.0)
    nrm = t.bump(t.math("MULTIPLY", t.noise(40, 6), rust), 0.6, 0.02)
    nrm = t.bump(scratch, 0.25, 0.005, nrm)
    nrm = t.bump(rust, 0.2, 0.02, nrm)
    t.finish(base, rough, metal_v, nrm)

def paint_simple(t, stops, scale, rough, metal=0.0, bump=0.2, stretch=None):
    n = t.noise(scale, 6, stretch=stretch)
    t.finish(t.ramp(n, stops), rough, metal, t.bump(t.noise(scale * 6, 4), bump, 0.01))

def paint_gear(t, name):
    if name == "Leather": paint_leather(t, (98, 66, 42))
    elif name == "LeatherDark": paint_leather(t, (62, 42, 28))
    elif name == "Cloth": paint_cloth(t, (124, 106, 76))
    elif name == "Fur": paint_fur(t)
    elif name == "Iron": paint_iron(t, (160, 156, 150), 0.56)
    elif name == "IronDark": paint_iron(t, (96, 92, 88), 0.5)
    elif name == "Rust": paint_iron(t, (120, 70, 40), 0.0)
    elif name == "Tooth": paint_simple(t, [(0.3, (168, 136, 84)), (0.6, (222, 208, 166)), (0.8, (238, 230, 200))], 5, 0.4)
    elif name == "Claw": paint_simple(t, [(0.3, (44, 36, 26)), (0.7, (112, 96, 70))], 4, 0.35, stretch=(1, 1, 8))
    elif name == "Mouth": paint_simple(t, [(0.3, (40, 10, 12)), (0.7, (92, 30, 30))], 6, 0.45)
    elif name == "EarInner": paint_simple(t, [(0.3, (120, 76, 62)), (0.7, (168, 112, 92))], 7, 0.5, bump=0.3)
    elif name == "Hair": paint_simple(t, [(0.3, (22, 18, 14)), (0.7, (48, 40, 32))], 10, 0.6)
    elif name == "Gold": paint_simple(t, [(0.3, (150, 110, 36)), (0.7, (226, 186, 80))], 8, 0.3, metal=1.0)
    else: paint_simple(t, [(0.3, (90, 90, 90)), (0.7, (120, 120, 120))], 5, 0.6)

# ------------------------------------------------------------------ helpers
def select_only(*os_, active=None):
    bpy.ops.object.select_all(action="DESELECT")
    for o in os_: o.select_set(True)
    bpy.context.view_layer.objects.active = active or os_[0]

def unwrap(o, margin=0.003):
    select_only(o)
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(62), island_margin=margin)
    bpy.ops.object.mode_set(mode="OBJECT")

def new_img(name, color=True):
    img = bpy.data.images.new(name, SIZE, SIZE, alpha=False)
    if not color: img.colorspace_settings.name = "Non-Color"
    img.filepath_raw = os.path.join(TEX, name + ".png"); img.file_format = "PNG"
    return img

def target(materials, img):
    for m in materials:
        nodes = m.node_tree.nodes
        node = nodes.get("BakeTarget") or nodes.new("ShaderNodeTexImage")
        node.name = "BakeTarget"; node.image = img
        nodes.active = node

def bake(kind, imgs, trees, materials, **kw):
    for what, img in imgs.items():
        for t in trees: t.show(what)
        target(materials, img)
        bpy.ops.object.bake(type="NORMAL" if what == "normal" else "EMIT", normal_space="TANGENT", **kw)
        img.save()
        print("baked", kind, what)

def final_material(name, imgs, sss=False):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes["Principled BSDF"]
    def tex(img):
        n = nt.nodes.new("ShaderNodeTexImage"); n.image = img
        return n
    nt.links.new(tex(imgs["color"]).outputs["Color"], b.inputs["Base Color"])
    nt.links.new(tex(imgs["rough"]).outputs["Color"], b.inputs["Roughness"])
    if "metal" in imgs: nt.links.new(tex(imgs["metal"]).outputs["Color"], b.inputs["Metallic"])
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(tex(imgs["normal"]).outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], b.inputs["Normal"])
    if sss:
        b.inputs["Subsurface Weight"].default_value = 0.12
        b.inputs["Subsurface Radius"].default_value = (1.0, 0.45, 0.25)
        b.inputs["Subsurface Scale"].default_value = 0.08
    return m

# ------------------------------------------------------------------ skin: high -> low
low, high = objs["Goblin_Skin"], objs["SkinHigh"]
unwrap(low, 0.002)
skin_paint = bpy.data.materials.new("SkinPaint")
ts = Tree(skin_paint); paint_skin(ts)
high.data.materials.clear(); high.data.materials.append(skin_paint)
low.data.materials[0].use_nodes = True
skin_imgs = {"color": new_img("goblin_skin_color"), "rough": new_img("goblin_skin_roughness", False),
             "normal": new_img("goblin_skin_normal", False)}
select_only(high, low, active=low)
bake("skin", skin_imgs, [ts], [low.data.materials[0]], use_selected_to_active=True, cage_extrusion=0.04, max_ray_distance=0.1)
low.data.materials.clear(); low.data.materials.append(final_material("Goblin_Skin", skin_imgs, sss=True))
bpy.data.objects.remove(high)

# ------------------------------------------------------------------ gear: join -> atlas
gear = [o for o in objs if o.type == "MESH" and o.name.startswith("Goblin_") and o.name not in ("Goblin_Skin", "Goblin_Eye", "Goblin_Pupil")]
select_only(*gear)
bpy.ops.object.join()
g = bpy.context.view_layer.objects.active; g.name = "Goblin_Gear"; g.data.name = "Goblin_Gear"
tris = sum(len(p.vertices) - 2 for p in g.data.polygons)
if tris > 19000:  # Roblox: max 20k triangles per mesh
    select_only(g)
    d = g.modifiers.new("Dec", "DECIMATE"); d.ratio = 19000 / tris
    bpy.ops.object.modifier_move_to_index(modifier="Dec", index=0)
    bpy.ops.object.modifier_apply(modifier="Dec")
unwrap(g, 0.004)
trees = []
for slot in g.material_slots:
    m = slot.material.copy(); slot.material = m
    t = Tree(m); paint_gear(t, m.name.split(".")[0]); trees.append(t)
gear_imgs = {"color": new_img("goblin_gear_color"), "rough": new_img("goblin_gear_roughness", False),
             "metal": new_img("goblin_gear_metalness", False), "normal": new_img("goblin_gear_normal", False)}
select_only(g)
bake("gear", gear_imgs, trees, [s.material for s in g.material_slots], use_selected_to_active=False)
g.data.materials.clear(); g.data.materials.append(final_material("Goblin_Gear", gear_imgs))

# eyes: glossy with a darker rim (plain colors so they survive any importer)
for name, col in (("Goblin_Eye", (244, 206, 48)), ("Goblin_Pupil", (6, 6, 6))):
    m = objs[name].data.materials[0]; b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = lin(col); b.inputs["Roughness"].default_value = 0.08
    b.inputs["Coat Weight"].default_value = 1.0

for img in list(skin_imgs.values()) + list(gear_imgs.values()):
    img.filepath = "//textures/" + os.path.basename(img.filepath_raw)  # relative, so the .blend can move with its folder
for m in list(bpy.data.materials):
    if m.users == 0: bpy.data.materials.remove(m)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "goblin.blend"))
print("TEXTURED", [o.name for o in objs if o.type == "MESH"])
