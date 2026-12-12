# Adds Walk (loop) and Slash animations to goblin.blend and exports FBX files.
# blender -b <dir>/goblin.blend -P tools/blender/goblin_anim.py -- <dir> [gif]
#   <dir>/goblin.fbx        mesh + rig + both animations (takes "Walk" and "Slash")
#   <dir>/goblin_walk.fbx   mesh + rig + Walk only
#   <dir>/goblin_slash.fbx  mesh + rig + Slash only
# Poses are written as world-axis rotations about each joint (Blender space: X = goblin's left,
# -Y = forward, Z = up); 30 fps; the walk is in place (the Humanoid moves the character).
import bpy, sys, os, math
from mathutils import Matrix, Vector

argv = sys.argv[sys.argv.index("--") + 1:]
OUT = argv[0]
GIF = len(argv) > 1 and argv[1] == "gif"
sc = bpy.context.scene
sc.render.fps = 30
rig = bpy.data.objects["GoblinRig"]
pb = rig.pose.bones
ORDER = ["HumanoidRootPart", "LowerTorso", "UpperTorso", "Head", "LeftEar", "RightEar",
         "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand", "Sword",
         "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot"]
for b in pb: b.rotation_mode = "QUATERNION"
for a in list(bpy.data.actions): bpy.data.actions.remove(a)  # re-runnable

def reset():
    for b in pb:
        b.location = (0, 0, 0); b.rotation_quaternion = (1, 0, 0, 0); b.scale = (1, 1, 1)
    bpy.context.view_layer.update()

def pose(spec):
    """spec: {bone: [("X"|"Y"|"Z", deg), ...] or ("move", (x, y, z))} applied parents first"""
    reset()
    for n in ORDER:
        for op in spec.get(n, []):
            b = pb[n]; M = b.matrix.copy(); h = M.translation.copy()
            if op[0] == "move":
                b.matrix = Matrix.Translation(Vector(op[1])) @ M
            else:
                b.matrix = Matrix.Translation(h) @ Matrix.Rotation(math.radians(op[1]), 4, op[0]) @ Matrix.Translation(-h) @ M
            bpy.context.view_layer.update()

def key(frame):
    for n in ORDER:
        b = pb[n]
        b.keyframe_insert("rotation_quaternion", frame=frame)
        b.keyframe_insert("location", frame=frame)

def make_action(name, keys, cyclic=False):
    act = bpy.data.actions.new(name); act.use_fake_user = True
    rig.animation_data_create(); rig.animation_data.action = act
    for f, spec in keys:
        pose(spec); key(f)
    for fc in act.fcurves:
        for kp in fc.keyframe_points:
            kp.interpolation = "BEZIER"
        if cyclic: fc.modifiers.new("CYCLES")
    act.frame_range = (keys[0][0], keys[-1][0])
    reset()
    return act

# ------------------------------------------------------------------ Walk: 24 frames, sneaky hunched waddle
def walk_contact(s):  # s = 1: left foot forward, -1: right foot forward
    L, R = ("Left", "Right") if s == 1 else ("Right", "Left")
    return {
        "LowerTorso": [("move", (0, 0, -0.06)), ("Z", 6 * s), ("Y", 3 * s)],
        "UpperTorso": [("Z", -10 * s), ("X", 4)],
        "Head": [("Z", 7 * s), ("X", -3)],
        "LeftEar": [("Y", -4)], "RightEar": [("Y", 4)],
        L + "UpperLeg": [("X", -30)], L + "LowerLeg": [("X", 12)], L + "Foot": [("X", -14)],
        R + "UpperLeg": [("X", 24)], R + "LowerLeg": [("X", 28)], R + "Foot": [("X", 20)],
        L + "UpperArm": [("X", 28)], L + "LowerArm": [("X", -12)],
        R + "UpperArm": [("X", -30)], R + "LowerArm": [("X", -10)],
    } if True else None

def walk_pass(s):  # s = 1: left leg planted, right leg swinging through
    L, R = ("Left", "Right") if s == 1 else ("Right", "Left")
    return {
        "LowerTorso": [("move", (0, 0, 0.1)), ("Y", -4 * s)],
        "UpperTorso": [("X", 8)],
        "Head": [("X", 4)],
        "LeftEar": [("Y", 9)], "RightEar": [("Y", -9)],
        L + "UpperLeg": [("X", 2)], L + "LowerLeg": [("X", 4)],
        R + "UpperLeg": [("X", -18)], R + "LowerLeg": [("X", 55)], R + "Foot": [("X", -10)],
        "LeftHand": [("X", -10)], "RightHand": [("X", 6)],
    }

def fix_arms(spec, s):
    # the sword arm swings less than the empty claw arm
    for side, k in (("Right", 0.45), ("Left", 1.0)):
        for part in ("UpperArm", "LowerArm"):
            ops = spec.get(side + part)
            if ops: spec[side + part] = [(a, d * k) for a, d in ops]
    return spec

walk = make_action("Walk", [
    (0, fix_arms(walk_contact(1), 1)),
    (6, walk_pass(1)),
    (12, fix_arms(walk_contact(-1), -1)),
    (18, walk_pass(-1)),
    (24, fix_arms(walk_contact(1), 1)),
], cyclic=True)

# ------------------------------------------------------------------ Slash: 34 frames, wind-up -> diagonal cut -> recover
slash = make_action("Slash", [
    (0, {}),
    (9, {  # wind-up: crouch, twist away, sword cocked high behind the head
        "LowerTorso": [("move", (0, 0.12, -0.25)), ("Z", -8)],
        "UpperTorso": [("Z", -30), ("X", -6)],
        "Head": [("Z", 22), ("X", -4)],
        "LeftEar": [("Y", -18)], "RightEar": [("Y", 18)],
        "RightUpperArm": [("X", -118), ("Y", -20)], "RightLowerArm": [("X", -25)], "RightHand": [("X", -15)],
        "LeftUpperArm": [("X", -55), ("Y", 15)], "LeftLowerArm": [("X", -25)],
        "LeftUpperLeg": [("X", -28)], "LeftLowerLeg": [("X", 38)], "LeftFoot": [("X", -8)],
        "RightUpperLeg": [("X", 18)], "RightLowerLeg": [("X", 30)], "RightFoot": [("X", 10)],
    }),
    (12, {  # strike: lunge, whip the torso round, blade cuts down across the body
        "LowerTorso": [("move", (0, -0.35, -0.38)), ("Z", 12)],
        "UpperTorso": [("Z", 32), ("X", 20)],
        "Head": [("Z", -18), ("X", -12)],
        "LeftEar": [("Y", 14)], "RightEar": [("Y", -14)],
        "RightUpperArm": [("X", -70), ("Y", 35)], "RightLowerArm": [("X", -10)], "RightHand": [("X", 25)],
        "LeftUpperArm": [("X", 40), ("Y", -10)], "LeftLowerArm": [("X", -20)],
        "LeftUpperLeg": [("X", -45)], "LeftLowerLeg": [("X", 45)], "LeftFoot": [("X", 0)],
        "RightUpperLeg": [("X", 32)], "RightLowerLeg": [("X", 22)], "RightFoot": [("X", 22)],
    }),
    (15, {  # follow-through: blade low past the left hip
        "LowerTorso": [("move", (0, -0.4, -0.4)), ("Z", 16)],
        "UpperTorso": [("Z", 42), ("X", 24)],
        "Head": [("Z", -22), ("X", -10)],
        "LeftEar": [("Y", 8)], "RightEar": [("Y", -8)],
        "RightUpperArm": [("X", -25), ("Y", 50)], "RightLowerArm": [("X", -5)], "RightHand": [("X", 35)],
        "LeftUpperArm": [("X", 45), ("Y", -15)], "LeftLowerArm": [("X", -25)],
        "LeftUpperLeg": [("X", -45)], "LeftLowerLeg": [("X", 45)],
        "RightUpperLeg": [("X", 32)], "RightLowerLeg": [("X", 22)], "RightFoot": [("X", 22)],
    }),
    (22, {  # hold, sly grin moment
        "LowerTorso": [("move", (0, -0.3, -0.3)), ("Z", 10)],
        "UpperTorso": [("Z", 30), ("X", 16)],
        "Head": [("Z", -10), ("X", -6)],
        "RightUpperArm": [("X", -30), ("Y", 40)], "RightHand": [("X", 25)],
        "LeftUpperArm": [("X", 30)],
        "LeftUpperLeg": [("X", -38)], "LeftLowerLeg": [("X", 40)],
        "RightUpperLeg": [("X", 26)], "RightLowerLeg": [("X", 20)], "RightFoot": [("X", 15)],
    }),
    (34, {}),
])
# snappy strike: linear into the cut
for fc in slash.fcurves:
    for kp in fc.keyframe_points:
        if 9 <= kp.co.x < 15: kp.interpolation = "LINEAR"

print("ACTIONS", [(a.name, tuple(a.frame_range)) for a in bpy.data.actions])
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "goblin.blend"))

def export(path, action=None):
    if action:
        rig.animation_data.action = action
        sc.frame_start, sc.frame_end = int(action.frame_range[0]), int(action.frame_range[1])
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.fbx(filepath=path, use_selection=False, object_types={"ARMATURE", "MESH"},
                             add_leaf_bones=False, axis_forward="-Z", axis_up="Y", apply_unit_scale=True,
                             mesh_smooth_type="FACE", use_armature_deform_only=False,
                             path_mode="COPY" if action is None else "AUTO", embed_textures=action is None,
                             bake_anim=True, bake_anim_use_all_actions=(action is None),
                             bake_anim_use_nla_strips=False, bake_anim_force_startend_keying=True,
                             bake_anim_simplify_factor=0.0)
rig.animation_data.action = walk
export(os.path.join(OUT, "goblin.fbx"))
export(os.path.join(OUT, "goblin_walk.fbx"), walk)
export(os.path.join(OUT, "goblin_slash.fbx"), slash)
print("EXPORTED")

if GIF:
    sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 12; sc.cycles.use_denoising = True
    sc.render.resolution_x = sc.render.resolution_y = 420
    w = bpy.data.worlds.new("W"); sc.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.62, 0.7, 1)
    for nm, rot, e in (("Key", (50, 0, -35), 3.5), ("Rim", (60, 0, 160), 2.0)):
        l = bpy.data.lights.new(nm, "SUN"); l.energy = e
        o = bpy.data.objects.new(nm, l); sc.collection.objects.link(o); o.rotation_euler = [math.radians(a) for a in rot]
    bpy.ops.mesh.primitive_plane_add(size=400)
    gm = bpy.data.materials.new("Ground"); gm.use_nodes = True
    gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.09, 0.16, 0.06, 1)
    bpy.context.object.data.materials.append(gm)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")); sc.collection.objects.link(cam); sc.camera = cam
    cam.data.clip_end = 2000
    eye, tgt = Vector((-10, -10, 3.6)), Vector((0, 0, 2.5))
    cam.location = eye; cam.rotation_euler = (tgt - eye).to_track_quat("-Z", "Y").to_euler()
    for act, frames in ((walk, range(0, 24, 2)), (slash, [0, 3, 6, 9, 10, 11, 12, 13, 15, 18, 22, 26, 30, 34])):
        rig.animation_data.action = act
        for f in frames:
            sc.frame_set(f)
            sc.render.filepath = os.path.join(OUT, "frames", f"{act.name}_{f:03d}.png")
            bpy.ops.render.render(write_still=True)
