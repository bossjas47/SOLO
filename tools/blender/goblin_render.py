# Renders preview images of goblin.blend (Cycles CPU).
# blender -b <dir>/goblin.blend -P tools/blender/goblin_render.py -- <out_dir>
import bpy, sys, math, os
from mathutils import Vector, Euler, Matrix
argv = sys.argv[sys.argv.index("--") + 1:]
OUT = argv[0]
sc = bpy.context.scene
sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
sc.cycles.samples = 48
sc.cycles.use_denoising = True
sc.render.resolution_x = sc.render.resolution_y = 900
sc.render.film_transparent = False
w = bpy.data.worlds.new("W"); sc.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.62, 0.7, 1)
w.node_tree.nodes["Background"].inputs[1].default_value = 0.6
def light(name, rot, energy):
    l = bpy.data.lights.new(name, "SUN"); l.energy = energy; l.angle = math.radians(8)
    o = bpy.data.objects.new(name, l); sc.collection.objects.link(o); o.rotation_euler = Euler([math.radians(a) for a in rot])
light("Key", (50, 0, -35), 3.5)
light("Rim", (60, 0, 160), 2.0)
# ground
bpy.ops.mesh.primitive_plane_add(size=400)
g = bpy.context.object
gm = bpy.data.materials.new("Ground"); gm.use_nodes = True
gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.09, 0.16, 0.06, 1)
g.data.materials.append(gm)
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")); sc.collection.objects.link(cam); sc.camera = cam; cam.data.clip_end = 2000
def shoot(name, eye, target, lens=50):
    cam.location = Vector(eye); cam.data.lens = lens
    cam.rotation_euler = (Vector(target) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = os.path.join(OUT, name); bpy.ops.render.render(write_still=True)
# blender space: front is -Y, up Z, goblin ~5.3 tall
shoot("r_front.png", (0, -13, 3.0), (0, 0, 2.6))
shoot("r_34.png", (-8.5, -9.5, 3.2), (0, 0, 2.6))
shoot("r_face.png", (-1.6, -5.2, 4.6), (0, -0.9, 4.2), 60)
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
