# Renders preview images of goblin.blend (Cycles CPU).
# blender -b <dir>/goblin.blend -P tools/blender/goblin_render.py -- <out_dir>
import bpy, sys, math, os
from mathutils import Vector, Euler, Matrix
argv = sys.argv[sys.argv.index("--") + 1:]
OUT = argv[0]
sc = bpy.context.scene
rig0 = bpy.data.objects["GoblinRig"]
if rig0.animation_data: rig0.animation_data.action = None  # rest pose for stills
sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
sc.cycles.samples = 64
sc.cycles.use_denoising = True
sc.render.resolution_x = sc.render.resolution_y = 900
sc.render.film_transparent = False
w = bpy.data.worlds.new("W"); sc.world = w; w.use_nodes = True
wn = w.node_tree
sky = wn.nodes.new("ShaderNodeTexSky"); sky.sky_type = "NISHITA"; sky.sun_elevation = math.radians(35); sky.sun_rotation = math.radians(200)
wn.links.new(sky.outputs[0], wn.nodes["Background"].inputs[0]); wn.nodes["Background"].inputs[1].default_value = 0.07
sc.view_settings.view_transform = "AgX"; sc.view_settings.look = "AgX - Medium High Contrast"
def light(name, rot, energy, color, kind="SUN", loc=None, size=None):
    l = bpy.data.lights.new(name, kind); l.energy = energy; l.color = color
    if kind == "SUN": l.angle = math.radians(6)
    else: l.shape = "DISK"; l.size = size
    o = bpy.data.objects.new(name, l); sc.collection.objects.link(o)
    o.rotation_euler = Euler([math.radians(a) for a in rot])
    if loc: o.location = loc
light("Key", (55, 0, -40), 3.2, (1.0, 0.9, 0.78))
light("Fill", (0, 0, 0), 900, (0.65, 0.78, 1.0), "AREA", (-9, -6, 6), 8)
light("Rim", (0, 0, 0), 2500, (1.0, 0.85, 0.65), "AREA", (5, 9, 7), 4)
bpy.data.objects["Fill"].rotation_euler = (Vector((0, 0, 2.5)) - Vector((-9, -6, 6))).to_track_quat("-Z", "Y").to_euler()
bpy.data.objects["Rim"].rotation_euler = (Vector((0, 0, 3)) - Vector((5, 9, 7))).to_track_quat("-Z", "Y").to_euler()
bpy.ops.mesh.primitive_plane_add(size=400)
g = bpy.context.object
gm = bpy.data.materials.new("Ground"); gm.use_nodes = True
gnt = gm.node_tree; gb = gnt.nodes["Principled BSDF"]
gn = gnt.nodes.new("ShaderNodeTexNoise"); gn.inputs["Scale"].default_value = 0.4; gn.inputs["Detail"].default_value = 8
gr = gnt.nodes.new("ShaderNodeValToRGB")
gr.color_ramp.elements[0].color = (0.035, 0.05, 0.02, 1); gr.color_ramp.elements[1].color = (0.09, 0.12, 0.04, 1)
gnt.links.new(gn.outputs["Fac"], gr.inputs["Fac"]); gnt.links.new(gr.outputs["Color"], gb.inputs["Base Color"])
gb.inputs["Roughness"].default_value = 0.95
g.data.materials.append(gm)
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")); sc.collection.objects.link(cam); sc.camera = cam; cam.data.clip_end = 2000
def shoot(name, eye, target, lens=50, dof=None):
    cam.location = Vector(eye); cam.data.lens = lens
    cam.data.dof.use_dof = dof is not None
    if dof: cam.data.dof.focus_distance = (Vector(target) - Vector(eye)).length; cam.data.dof.aperture_fstop = dof
    cam.rotation_euler = (Vector(target) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = os.path.join(OUT, name); bpy.ops.render.render(write_still=True)
# blender space: front is -Y, up Z, goblin ~5.3 tall
shoot("r_front.png", (0, -13, 3.0), (0, 0, 2.6))
shoot("r_34.png", (-8.5, -9.5, 3.2), (0, 0, 2.6))
shoot("r_face.png", (-1.4, -7.2, 4.9), (0, -1.1, 4.2), 62, 3.5)
shoot("r_back.png", (7, 10, 3.5), (0, 0, 2.4))
# pose test through the bones
rig = bpy.data.objects["GoblinRig"]
pb = rig.pose.bones
def wrot(n, axis, deg):
    b = pb[n]; M = b.matrix.copy(); h = M.translation.copy()
    b.matrix = Matrix.Translation(h) @ Matrix.Rotation(math.radians(deg), 4, axis) @ Matrix.Translation(-h) @ M
    bpy.context.view_layer.update()
wrot("UpperTorso", "Z", -12)
wrot("Head", "Z", 18)
wrot("RightUpperArm", "X", -125)
wrot("RightLowerArm", "X", -35)
wrot("LeftUpperArm", "X", -55)
wrot("LeftUpperLeg", "X", -32)
wrot("LeftLowerLeg", "X", 45)
wrot("RightUpperLeg", "X", 22)
wrot("LeftEar", "Y", -20)
wrot("RightEar", "Y", 25)
shoot("r_pose.png", (-9, -9, 3.6), (0, 0, 2.6))
