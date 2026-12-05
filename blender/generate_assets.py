"""
Pocket Putt Islands — Procedural High-Craft Diorama Asset Generator (Blender 5.3+)
Generates beveled, smooth-shaded, stylized PBR .glb models for Godot 4.7
and saves a master .blend library so you can customize or add new models later.
"""

import math
import os
from pathlib import Path

import bpy
import bmesh
from mathutils import Vector, Matrix, Euler


PROJECT_ROOT = Path(__file__).resolve().parent.parent
MODELS_DIR = PROJECT_ROOT / "assets" / "models"
BLEND_OUT = PROJECT_ROOT / "blender" / "pocket_putt_kit.blend"
MODELS_DIR.mkdir(parents=True, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    # Create a clean collection
    col = bpy.data.collections.new("Assets")
    bpy.context.scene.collection.children.link(col)


def srgb_to_linear(c):
    if c <= 0.04045:
        return c / 12.92
    return ((c + 0.055) / 1.055) ** 2.4


def hex_rgba(hex_str, alpha=1.0):
    hex_str = hex_str.lstrip("#")
    r = srgb_to_linear(int(hex_str[0:2], 16) / 255.0)
    g = srgb_to_linear(int(hex_str[2:4], 16) / 255.0)
    b = srgb_to_linear(int(hex_str[4:6], 16) / 255.0)
    return (r, g, b, alpha)


MAT_CACHE = {}


def make_mat(name, color_hex, roughness=0.45, metallic=0.0, coat=0.0, coat_rough=0.1,
             emission_hex=None, emission_strength=0.0):
    if name in MAT_CACHE and MAT_CACHE[name].name in bpy.data.materials:
        return MAT_CACHE[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = hex_rgba(color_hex)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Coat Weight"].default_value = coat
    bsdf.inputs["Coat Roughness"].default_value = coat_rough
    if emission_hex and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = hex_rgba(emission_hex)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    MAT_CACHE[name] = mat
    return mat


def link_obj(obj):
    bpy.context.scene.collection.objects.link(obj)
    return obj


def set_smooth(obj, smooth=True):
    mesh = obj.data
    if hasattr(mesh, "polygons") and len(mesh.polygons) > 0:
        mesh.polygons.foreach_set("use_smooth", [smooth] * len(mesh.polygons))
        mesh.update()


def assign_mat(obj, mat):
    if len(obj.data.materials) == 0:
        obj.data.materials.append(mat)
    else:
        obj.data.materials[0] = mat


def make_mesh_obj(name, bm, mat, location=(0, 0, 0), rotation=(0, 0, 0), scale=(1, 1, 1), smooth=True):
    mesh = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(location)
    obj.rotation_euler = Euler(rotation, "XYZ")
    obj.scale = Vector(scale)
    link_obj(obj)
    assign_mat(obj, mat)
    set_smooth(obj, smooth)
    return obj


def prim_sphere(name, radius, mat, segs=24, rings=16, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=radius)
    return make_mesh_obj(name, bm, mat, loc, rot, scale, smooth=True)


def prim_icosphere(name, radius, mat, subdiv=2, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1), smooth=True, jitter=0.0, seed=1):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=radius)
    if jitter > 0.0:
        import random
        rng = random.Random(seed)
        for v in bm.verts:
            f = 1.0 + rng.uniform(-jitter, jitter)
            v.co *= f
    return make_mesh_obj(name, bm, mat, loc, rot, scale, smooth=smooth)


def prim_cyl(name, r1, r2, depth, mat, segs=24, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1), bevel=0.0, smooth=True):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2, depth=depth)
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=2, affect="EDGES", clamp_overlap=True)
    return make_mesh_obj(name, bm, mat, loc, rot, scale, smooth=smooth)


def prim_box(name, size, mat, loc=(0, 0, 0), rot=(0, 0, 0), bevel=0.03, smooth=True):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=3, affect="EDGES", clamp_overlap=True)
    return make_mesh_obj(name, bm, mat, loc, rot, smooth=smooth)


def prim_lathe(name, profile_rz, mat, segs=28, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1), smooth=True):
    """Build a smooth revolved mesh from a list of (radius, z) points (bottom to top)."""
    bm = bmesh.new()
    rings = []
    for r, z in profile_rz:
        if r <= 1e-5:
            v = bm.verts.new((0.0, 0.0, z))
            rings.append([v])
        else:
            ring = []
            for i in range(segs):
                a = 2.0 * math.pi * i / segs
                ring.append(bm.verts.new((r * math.cos(a), r * math.sin(a), z)))
            rings.append(ring)

    for idx in range(len(rings) - 1):
        r_a = rings[idx]
        r_b = rings[idx + 1]
        if len(r_a) == 1 and len(r_b) > 1:
            for i in range(segs):
                bm.faces.new((r_a[0], r_b[(i + 1) % segs], r_b[i]))
        elif len(r_a) > 1 and len(r_b) == 1:
            for i in range(segs):
                bm.faces.new((r_a[i], r_a[(i + 1) % segs], r_b[0]))
        elif len(r_a) > 1 and len(r_b) > 1:
            for i in range(segs):
                ni = (i + 1) % segs
                bm.faces.new((r_a[i], r_a[ni], r_b[ni], r_b[i]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return make_mesh_obj(name, bm, mat, loc, rot, scale, smooth=smooth)


def export_group(filename, objs):
    """Export a list of objects to a single .glb file, keeping them cleanly in a named collection."""
    bpy.ops.object.select_all(action="DESELECT")
    col = bpy.data.collections.new(Path(filename).stem)
    bpy.context.scene.collection.children.link(col)
    for o in objs:
        for c in list(o.users_collection):
            c.objects.unlink(o)
        col.objects.link(o)
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    out_path = str(MODELS_DIR / filename)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_materials="EXPORT",
        export_yup=True,
    )
    # Hide exported objects so subsequent exports stay tidy, still saved in .blend!
    col.hide_viewport = True


# -------------------------------------------------------------------------
# 1. CUTE CHARACTERS (sit gyro-stabilized inside the rolling crystal golf ball!)
# -------------------------------------------------------------------------

def build_char_duck():
    m_yellow = make_mat("DuckYellow", "#FFD33B", roughness=0.25, coat=0.75, coat_rough=0.08)
    m_orange = make_mat("DuckBeak", "#FF7A21", roughness=0.3, coat=0.5)
    m_eye = make_mat("GlossBlack", "#161822", roughness=0.08, coat=1.0, coat_rough=0.02)
    m_white = make_mat("PureWhite", "#FFFFFF", roughness=0.15, coat=0.6)
    m_blush = make_mat("SoftBlush", "#FF8FA3", roughness=0.45)

    objs = []
    # Plump body (oriented facing +Y in Blender => -Z forward in Godot Y-up? Wait: Blender +Y -> Godot -Z!)
    # Let's face +Y in Blender so forward is -Z in Godot!
    objs.append(prim_sphere("DuckBody", 0.22, m_yellow, loc=(0, -0.02, -0.05), scale=(1.02, 1.22, 0.85)))
    # Cute upturned tail tuft
    objs.append(prim_cyl("DuckTail", 0.08, 0.015, 0.14, m_yellow, segs=16, loc=(0, -0.24, 0.02), rot=(-0.95, 0, 0)))
    # Round head
    objs.append(prim_sphere("DuckHead", 0.165, m_yellow, loc=(0, 0.07, 0.15), scale=(1.0, 1.0, 0.96)))
    # Little head feather tuft
    objs.append(prim_sphere("DuckTuft", 0.045, m_yellow, loc=(0, 0.04, 0.31), scale=(0.6, 1.3, 0.9), rot=(-0.3, 0, 0)))
    # Upper & lower beak
    objs.append(prim_sphere("DuckBeakTop", 0.08, m_orange, loc=(0, 0.23, 0.135), scale=(1.15, 1.1, 0.45)))
    objs.append(prim_sphere("DuckBeakBot", 0.068, m_orange, loc=(0, 0.22, 0.10), scale=(1.05, 0.95, 0.35)))
    # Glossy eyes + sparkle catchlights
    for side in (-1, 1):
        objs.append(prim_sphere(f"DuckEye_{side}", 0.033, m_eye, loc=(side * 0.085, 0.185, 0.195)))
        objs.append(prim_sphere(f"DuckCatch_{side}", 0.011, m_white, loc=(side * 0.095, 0.212, 0.208)))
        objs.append(prim_sphere(f"DuckBlush_{side}", 0.032, m_blush, loc=(side * 0.12, 0.155, 0.135), scale=(0.8, 0.5, 0.6)))
        # Side wings
        objs.append(prim_sphere(f"DuckWing_{side}", 0.11, m_yellow, loc=(side * 0.19, -0.02, -0.03),
                                rot=(0.15, side * -0.25, side * -0.2), scale=(0.45, 1.2, 0.72)))
    export_group("char_duck.glb", objs)


def build_char_frog():
    m_green = make_mat("FrogGreen", "#49D46E", roughness=0.28, coat=0.75, coat_rough=0.08)
    m_belly = make_mat("FrogBelly", "#EBF9B8", roughness=0.4)
    m_eye = make_mat("GlossBlack", "#161822", roughness=0.08, coat=1.0, coat_rough=0.02)
    m_white = make_mat("PureWhite", "#FFFFFF", roughness=0.15, coat=0.6)
    m_blush = make_mat("SoftBlush", "#FF8FA3", roughness=0.45)

    objs = []
    objs.append(prim_sphere("FrogBody", 0.22, m_green, loc=(0, 0.0, -0.04), scale=(1.1, 1.05, 0.92)))
    objs.append(prim_sphere("FrogBelly", 0.17, m_belly, loc=(0, 0.09, -0.07), scale=(0.95, 0.75, 0.8)))
    # Wide cheerful frog head
    objs.append(prim_sphere("FrogHead", 0.18, m_green, loc=(0, 0.04, 0.11), scale=(1.2, 1.02, 0.78)))
    # Big cute eye domes on top
    for side in (-1, 1):
        objs.append(prim_sphere(f"FrogDome_{side}", 0.075, m_green, loc=(side * 0.115, 0.08, 0.24)))
        objs.append(prim_sphere(f"FrogEyeW_{side}", 0.056, m_white, loc=(side * 0.115, 0.125, 0.25)))
        objs.append(prim_sphere(f"FrogPupil_{side}", 0.036, m_eye, loc=(side * 0.115, 0.16, 0.255)))
        objs.append(prim_sphere(f"FrogCatch_{side}", 0.012, m_white, loc=(side * 0.128, 0.185, 0.27)))
        objs.append(prim_sphere(f"FrogBlush_{side}", 0.036, m_blush, loc=(side * 0.16, 0.14, 0.10), scale=(0.8, 0.5, 0.55)))
        # Cute front paws
        objs.append(prim_sphere(f"FrogPaw_{side}", 0.065, m_green, loc=(side * 0.16, 0.13, -0.17), scale=(1.1, 1.2, 0.55)))
    # Happy little smile
    objs.append(prim_cyl("FrogSmile", 0.012, 0.012, 0.13, m_eye, segs=12, loc=(0, 0.21, 0.095), rot=(0, math.pi / 2, 0)))
    export_group("char_frog.glb", objs)


def build_char_dino():
    m_teal = make_mat("DinoTeal", "#2EC4B6", roughness=0.28, coat=0.65, coat_rough=0.1)
    m_spike = make_mat("DinoSpike", "#FFBF3F", roughness=0.3, coat=0.5)
    m_belly = make_mat("DinoBelly", "#FFF3C4", roughness=0.4)
    m_eye = make_mat("GlossBlack", "#161822", roughness=0.08, coat=1.0, coat_rough=0.02)
    m_white = make_mat("PureWhite", "#FFFFFF", roughness=0.15, coat=0.6)
    m_blush = make_mat("SoftBlush", "#FF8FA3", roughness=0.45)

    objs = []
    objs.append(prim_sphere("DinoBody", 0.20, m_teal, loc=(0, -0.02, -0.06), scale=(0.98, 1.15, 0.95)))
    objs.append(prim_sphere("DinoBelly", 0.15, m_belly, loc=(0, 0.07, -0.08), scale=(0.85, 0.72, 0.85)))
    # Cute chubby tail
    objs.append(prim_cyl("DinoTail", 0.10, 0.02, 0.24, m_teal, segs=16, loc=(0, -0.24, -0.08), rot=(-1.25, 0, 0)))
    # Head + snout
    objs.append(prim_sphere("DinoHead", 0.155, m_teal, loc=(0, 0.06, 0.15), scale=(1.0, 1.05, 0.95)))
    objs.append(prim_sphere("DinoSnout", 0.115, m_teal, loc=(0, 0.18, 0.13), scale=(0.95, 1.05, 0.78)))
    # Cute yellow dorsal spikes along crest and back
    spike_coords = [
        (0, 0.06, 0.30, 0.048, 0.15),
        (0, -0.04, 0.25, 0.052, -0.45),
        (0, -0.11, 0.15, 0.052, -0.95),
        (0, -0.17, 0.03, 0.048, -1.25),
        (0, -0.24, -0.04, 0.040, -1.4),
    ]
    for i, (x, y, z, r, rx) in enumerate(spike_coords):
        objs.append(prim_cyl(f"DinoSpike_{i}", r, 0.008, r * 2.1, m_spike, segs=14, loc=(x, y, z), rot=(rx, 0, 0)))
    for side in (-1, 1):
        objs.append(prim_sphere(f"DinoEye_{side}", 0.033, m_eye, loc=(side * 0.09, 0.165, 0.20)))
        objs.append(prim_sphere(f"DinoCatch_{side}", 0.011, m_white, loc=(side * 0.10, 0.192, 0.212)))
        objs.append(prim_sphere(f"DinoBlush_{side}", 0.03, m_blush, loc=(side * 0.12, 0.17, 0.13), scale=(0.75, 0.5, 0.55)))
        objs.append(prim_sphere(f"DinoArm_{side}", 0.055, m_teal, loc=(side * 0.16, 0.10, -0.06), scale=(0.7, 1.3, 0.7)))
    export_group("char_dino.glb", objs)


# -------------------------------------------------------------------------
# 2. INTERACTIVE TOYS (Mushrooms, Bowling Pins, Stars, Flag)
# -------------------------------------------------------------------------

def build_bumper_mushroom():
    m_red = make_mat("ToadRed", "#F03E47", roughness=0.18, coat=0.9, coat_rough=0.06)
    m_cream = make_mat("ToadCream", "#FFF5DF", roughness=0.35, coat=0.35)
    m_gill = make_mat("ToadGill", "#EAD4AA", roughness=0.55)
    m_moss = make_mat("MossGreen", "#52B75B", roughness=0.65)

    objs = []
    # Smooth curved stem
    stem_prof = [
        (0.0, 0.0), (0.34, 0.0), (0.36, 0.07), (0.28, 0.22),
        (0.24, 0.45), (0.27, 0.62), (0.0, 0.62)
    ]
    objs.append(prim_lathe("MushStem", stem_prof, m_cream, segs=28))

    # Glossy plump umbrella cap
    cap_prof = [
        (0.0, 0.56), (0.45, 0.55), (0.64, 0.58), (0.72, 0.66),
        (0.71, 0.78), (0.62, 0.94), (0.44, 1.07), (0.22, 1.14), (0.0, 1.16)
    ]
    objs.append(prim_lathe("MushCap", cap_prof, m_red, segs=32))

    # Underside gill rim
    objs.append(prim_cyl("MushGill", 0.58, 0.30, 0.06, m_gill, segs=24, loc=(0, 0, 0.56)))

    # Cute cream polka dots hugging the cap dome
    spot_specs = [
        (0.0, 0.0, 1.145, 0.17, (0, 0, 0)),
    ]
    for i in range(6):
        a = i * (2.0 * math.pi / 6.0) + 0.2
        r = 0.52
        x = r * math.cos(a)
        y = r * math.sin(a)
        z = 0.87
        tilt = 0.82
        rot = (-math.sin(a) * tilt, math.cos(a) * tilt, 0.0)
        spot_specs.append((x, y, z, 0.14, rot))

    for idx, (x, y, z, rad, rot) in enumerate(spot_specs):
        objs.append(prim_sphere(f"MushSpot_{idx}", rad, m_cream, segs=18, rings=12,
                                loc=(x, y, z), rot=rot, scale=(1.0, 1.0, 0.38)))

    # Soft moss tufts around base
    for i in range(5):
        a = i * (2.0 * math.pi / 5.0)
        objs.append(prim_sphere(f"MushMoss_{i}", 0.12, m_moss, segs=12, rings=8,
                                loc=(0.33 * math.cos(a), 0.33 * math.sin(a), 0.05), scale=(1.2, 1.0, 0.65)))

    export_group("bumper_mushroom.glb", objs)


def build_bowling_pin():
    m_white = make_mat("PinWhite", "#FFFDF7", roughness=0.14, coat=0.95, coat_rough=0.05)
    m_red = make_mat("PinRed", "#E83546", roughness=0.16, coat=0.95, coat_rough=0.05)

    # Classic authentic pin silhouette (height = 0.92m)
    pin_prof = [
        (0.0, 0.0), (0.11, 0.0), (0.13, 0.04), (0.175, 0.18),
        (0.195, 0.31), (0.18, 0.43), (0.125, 0.54), (0.088, 0.63),
        (0.085, 0.70), (0.115, 0.78), (0.118, 0.84), (0.09, 0.895),
        (0.045, 0.92), (0.0, 0.925)
    ]
    objs = [prim_lathe("PinBody", pin_prof, m_white, segs=28)]
    # Two crisp glossy red neck rings
    objs.append(prim_cyl("PinStripe1", 0.095, 0.090, 0.042, m_red, segs=28, loc=(0, 0, 0.615)))
    objs.append(prim_cyl("PinStripe2", 0.090, 0.096, 0.042, m_red, segs=28, loc=(0, 0, 0.685)))
    export_group("bowling_pin.glb", objs)


def build_star_coin():
    m_gold = make_mat("StarGold", "#FFD026", roughness=0.18, metallic=0.82, coat=0.8,
                      emission_hex="#FFB81C", emission_strength=0.35)
    bm = bmesh.new()
    # Inflated chunky 5-point star facing +Y/-Y, centered at origin
    outer_r = 0.44
    inner_r = 0.21
    depth = 0.16

    v_front = bm.verts.new((0.0, depth, 0.0))
    v_back = bm.verts.new((0.0, -depth, 0.0))
    ring_verts = []
    for i in range(10):
        angle = math.pi / 2.0 + i * (2.0 * math.pi / 10.0)
        r = outer_r if i % 2 == 0 else inner_r
        ring_verts.append(bm.verts.new((r * math.cos(angle), 0.0, r * math.sin(angle))))

    for i in range(10):
        ni = (i + 1) % 10
        bm.faces.new((v_front, ring_verts[i], ring_verts[ni]))
        bm.faces.new((v_back, ring_verts[ni], ring_verts[i]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=0.032, segments=3, affect="EDGES", clamp_overlap=True)
    obj = make_mesh_obj("StarMesh", bm, m_gold, smooth=True)
    export_group("star_coin.glb", [obj])


def build_flag_pole():
    m_pole = make_mat("FlagPoleWhite", "#F8FAFC", roughness=0.25, coat=0.6)
    m_brass = make_mat("BrassGold", "#F5BE32", roughness=0.2, metallic=0.85, coat=0.5)
    m_flag = make_mat("FlagCoral", "#FF4F5E", roughness=0.45)
    m_cup = make_mat("CupInner", "#19202B", roughness=0.85)

    objs = []
    # Cup rim collar sitting at z=0
    objs.append(prim_cyl("CupDark", 0.36, 0.36, 0.04, m_cup, segs=32, loc=(0, 0, -0.01)))
    # Raised shiny brass ring
    bm_ring = bmesh.new()
    segs = 32
    r_in, r_out, h = 0.35, 0.42, 0.045
    verts_lo_in, verts_lo_out, verts_hi_in, verts_hi_out = [], [], [], []
    for i in range(segs):
        a = 2.0 * math.pi * i / segs
        ca, sa = math.cos(a), math.sin(a)
        verts_lo_in.append(bm_ring.verts.new((r_in * ca, r_in * sa, 0.0)))
        verts_lo_out.append(bm_ring.verts.new((r_out * ca, r_out * sa, 0.0)))
        verts_hi_in.append(bm_ring.verts.new((r_in * ca, r_in * sa, h)))
        verts_hi_out.append(bm_ring.verts.new((r_out * ca, r_out * sa, h)))
    for i in range(segs):
        ni = (i + 1) % segs
        bm_ring.faces.new((verts_hi_in[i], verts_hi_out[i], verts_hi_out[ni], verts_hi_in[ni]))
        bm_ring.faces.new((verts_lo_out[i], verts_lo_out[ni], verts_hi_out[ni], verts_hi_out[i]))
        bm_ring.faces.new((verts_hi_in[i], verts_hi_in[ni], verts_lo_in[ni], verts_lo_in[i]))
    bmesh.ops.recalc_face_normals(bm_ring, faces=bm_ring.faces)
    bmesh.ops.bevel(bm_ring, geom=bm_ring.edges[:], offset=0.008, segments=2, affect="EDGES", clamp_overlap=True)
    objs.append(make_mesh_obj("CupRim", bm_ring, m_brass, smooth=True))

    # Tapered flagpole + finial sphere
    objs.append(prim_cyl("Pole", 0.042, 0.028, 2.35, m_pole, segs=16, loc=(0, 0, 1.18)))
    objs.append(prim_sphere("Finial", 0.075, m_brass, segs=16, rings=12, loc=(0, 0, 2.38)))

    # Gently waving 3D pennant flag
    bm_f = bmesh.new()
    nx, nz = 10, 4
    w, fh, thick = 0.95, 0.52, 0.025
    grid_f, grid_b = [], []
    for ix in range(nx + 1):
        u = ix / nx
        x = 0.03 + u * w
        wave = 0.075 * math.sin(u * math.pi * 1.7) * u
        taper = 1.0 - 0.85 * u
        col_f, col_b = [], []
        for iz in range(nz + 1):
            v = iz / nz
            z = 2.02 + (v - 0.5) * fh * taper
            col_f.append(bm_f.verts.new((x, wave + thick * 0.5, z)))
            col_b.append(bm_f.verts.new((x, wave - thick * 0.5, z)))
        grid_f.append(col_f)
        grid_b.append(col_b)
    for ix in range(nx):
        for iz in range(nz):
            bm_f.faces.new((grid_f[ix][iz], grid_f[ix + 1][iz], grid_f[ix + 1][iz + 1], grid_f[ix][iz + 1]))
            bm_f.faces.new((grid_b[ix][iz], grid_b[ix][iz + 1], grid_b[ix + 1][iz + 1], grid_b[ix + 1][iz]))
    # Stitch edges
    for ix in range(nx):
        bm_f.faces.new((grid_f[ix][0], grid_b[ix][0], grid_b[ix + 1][0], grid_f[ix + 1][0]))
        bm_f.faces.new((grid_f[ix][nz], grid_f[ix + 1][nz], grid_b[ix + 1][nz], grid_b[ix][nz]))
    for iz in range(nz):
        bm_f.faces.new((grid_f[0][iz], grid_f[0][iz + 1], grid_b[0][iz + 1], grid_b[0][iz]))
        bm_f.faces.new((grid_f[nx][iz], grid_b[nx][iz], grid_b[nx][iz + 1], grid_f[nx][iz + 1]))
    bmesh.ops.recalc_face_normals(bm_f, faces=bm_f.faces)
    objs.append(make_mesh_obj("PennantFlag", bm_f, m_flag, smooth=True))

    export_group("flag_pole.glb", objs)


# -------------------------------------------------------------------------
# 3. DIORAMA SCENERY (Trees, Bushes, Windmill, Lighthouse, Clouds, Boat, Rocks)
# -------------------------------------------------------------------------

def build_pine_tree():
    m_trunk = make_mat("WoodWarm", "#8A5638", roughness=0.72)
    m_pine1 = make_mat("PineDeep", "#268A54", roughness=0.58)
    m_pine2 = make_mat("PineMid", "#35A85F", roughness=0.55)
    m_pine3 = make_mat("PineLight", "#56C76B", roughness=0.52)

    objs = []
    objs.append(prim_cyl("PineTrunk", 0.24, 0.14, 1.0, m_trunk, segs=14, loc=(0, 0, 0.5), bevel=0.02))

    # 3 lush scalloped tiers
    tiers = [
        (0.95, 1.05, 0.85, m_pine1, 0.0),
        (1.62, 0.85, 0.80, m_pine2, 0.35),
        (2.18, 0.60, 0.75, m_pine3, 0.7),
    ]
    for idx, (z0, rad, h, mat, rotz) in enumerate(tiers):
        bm = bmesh.new()
        segs = 18
        # Build fluted cone with soft rounded overhang
        bot = []
        mid = []
        for i in range(segs):
            a = 2.0 * math.pi * i / segs + rotz
            flute = 1.0 + 0.11 * math.sin(i * 3.0)
            bot.append(bm.verts.new((rad * flute * math.cos(a), rad * flute * math.sin(a), z0)))
            mid.append(bm.verts.new((rad * 0.55 * flute * math.cos(a), rad * 0.55 * flute * math.sin(a), z0 + h * 0.52)))
        tip = bm.verts.new((0.0, 0.0, z0 + h))
        ctr = bm.verts.new((0.0, 0.0, z0 - 0.08))
        for i in range(segs):
            ni = (i + 1) % segs
            bm.faces.new((bot[i], bot[ni], mid[ni], mid[i]))
            bm.faces.new((mid[i], mid[ni], tip))
            bm.faces.new((ctr, bot[ni], bot[i]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        objs.append(make_mesh_obj(f"PineTier_{idx}", bm, mat, smooth=True))

    export_group("pine_tree.glb", objs)


def build_round_tree():
    m_trunk = make_mat("WoodWarm", "#8A5638", roughness=0.72)
    m_leaf1 = make_mat("LeafLush", "#3EB85B", roughness=0.52)
    m_leaf2 = make_mat("LeafSun", "#6AD465", roughness=0.48)
    m_blossom = make_mat("BlossomPink", "#FF8FB8", roughness=0.4, coat=0.3)

    objs = []
    objs.append(prim_cyl("RoundTrunk", 0.23, 0.15, 1.35, m_trunk, segs=14, loc=(0, 0, 0.67), rot=(0.05, 0.04, 0), bevel=0.02))
    # Fluffy layered canopy puffs
    puffs = [
        ((0.0, 0.0, 1.85), 0.72, m_leaf1),
        ((0.52, 0.22, 1.65), 0.52, m_leaf2),
        ((-0.48, 0.30, 1.72), 0.50, m_leaf1),
        ((0.15, -0.50, 1.68), 0.54, m_leaf2),
        ((-0.32, -0.35, 1.98), 0.46, m_leaf2),
        ((0.22, 0.12, 2.25), 0.48, m_leaf2),
    ]
    for i, (loc, rad, mat) in enumerate(puffs):
        objs.append(prim_icosphere(f"CanopyPuff_{i}", rad, mat, subdiv=3, loc=loc, jitter=0.04, seed=10 + i))

    # Tiny joyful blossoms tucked into the canopy
    blossoms = [(0.62, 0.35, 1.85), (-0.52, 0.45, 1.88), (0.25, -0.55, 1.92), (0.05, 0.35, 2.42)]
    for i, loc in enumerate(blossoms):
        objs.append(prim_sphere(f"TreeBlossom_{i}", 0.11, m_blossom, segs=12, rings=8, loc=loc))

    export_group("round_tree.glb", objs)


def build_bush_flowers():
    m_bush1 = make_mat("BushDeep", "#35A85F", roughness=0.55)
    m_bush2 = make_mat("BushBright", "#59CE6B", roughness=0.5)
    m_flw_p = make_mat("BlossomPink", "#FF8FB8", roughness=0.35, coat=0.4)
    m_flw_y = make_mat("FlowerSun", "#FFE14D", roughness=0.35, coat=0.4)
    m_flw_w = make_mat("PureWhite", "#FFFFFF", roughness=0.3)

    objs = []
    objs.append(prim_icosphere("BushA", 0.42, m_bush1, subdiv=3, loc=(0, 0, 0.28), scale=(1.15, 1.0, 0.85), jitter=0.04, seed=21))
    objs.append(prim_icosphere("BushB", 0.32, m_bush2, subdiv=3, loc=(0.34, 0.14, 0.22), jitter=0.04, seed=22))
    objs.append(prim_icosphere("BushC", 0.30, m_bush2, subdiv=3, loc=(-0.30, -0.15, 0.20), jitter=0.04, seed=23))
    flowers = [
        ((0.15, 0.26, 0.56), m_flw_p),
        ((-0.24, 0.18, 0.48), m_flw_w),
        ((0.40, -0.05, 0.44), m_flw_p),
        ((-0.12, -0.28, 0.46), m_flw_w),
    ]
    for i, (loc, mat) in enumerate(flowers):
        objs.append(prim_sphere(f"FlowerP_{i}", 0.085, mat, segs=12, rings=8, loc=loc, scale=(1.1, 1.1, 0.5)))
        objs.append(prim_sphere(f"FlowerC_{i}", 0.042, m_flw_y, segs=10, rings=8, loc=(loc[0], loc[1], loc[2] + 0.03)))
    export_group("bush_flowers.glb", objs)


def build_windmill():
    m_stucco = make_mat("MillStucco", "#FFF6E3", roughness=0.62)
    m_stone = make_mat("MillStone", "#A6A39B", roughness=0.75)
    m_roof = make_mat("Terracotta", "#DE5B49", roughness=0.42, coat=0.3)
    m_wood = make_mat("WoodDark", "#6E442A", roughness=0.62)
    m_win = make_mat("WindowGlow", "#FFE27A", roughness=0.2, emission_hex="#FFD152", emission_strength=0.65)
    m_trim = make_mat("WoodTrim", "#A86E44", roughness=0.55)
    m_sail = make_mat("SailCream", "#FFF9EC", roughness=0.55)
    m_stripe = make_mat("SailCoral", "#FF6B5B", roughness=0.5)

    objs = []
    # Cobblestone foundation ring
    objs.append(prim_cyl("MillBase", 1.18, 1.12, 0.55, m_stone, segs=24, loc=(0, 0, 0.275), bevel=0.04))
    # Tapered stucco tower
    objs.append(prim_cyl("MillTower", 1.06, 0.78, 2.75, m_stucco, segs=24, loc=(0, 0, 1.90), bevel=0.03))
    # Decorative timber cornice collar
    objs.append(prim_cyl("MillCollar", 0.86, 0.86, 0.14, m_trim, segs=24, loc=(0, 0, 3.25), bevel=0.02))
    # Conical terracotta roof + finial
    objs.append(prim_cyl("MillRoof", 1.02, 0.05, 1.25, m_roof, segs=24, loc=(0, 0, 3.92)))
    objs.append(prim_sphere("MillFinial", 0.12, m_trim, loc=(0, 0, 4.56)))
    # Cute doorway on +Y side
    objs.append(prim_box("MillDoorFrame", (0.64, 0.22, 0.96), m_wood, loc=(0, 0.95, 0.65), bevel=0.04))
    objs.append(prim_box("MillDoor", (0.48, 0.24, 0.84), m_trim, loc=(0, 0.98, 0.60), bevel=0.03))
    # Warm glowing upstairs window on side
    objs.append(prim_box("MillWinFrame", (0.46, 0.22, 0.52), m_wood, loc=(0.86, 0.0, 2.1), rot=(0, 0, math.pi / 2), bevel=0.03))
    objs.append(prim_box("MillWinGlass", (0.34, 0.24, 0.38), m_win, loc=(0.88, 0.0, 2.1), rot=(0, 0, math.pi / 2), bevel=0.01))
    # Axle shaft protruding on +Y at z = 2.90
    objs.append(prim_cyl("MillAxle", 0.16, 0.14, 0.65, m_wood, segs=16, loc=(0, 0.95, 2.90), rot=(math.pi / 2, 0, 0), bevel=0.02))

    export_group("windmill.glb", objs)

    # Separate spinning blades centered at (0, 0, 0) in XZ plane, axle along Y (Godot Z!)
    blade_objs = []
    blade_objs.append(prim_sphere("BladeHub", 0.24, m_roof, segs=18, rings=12, loc=(0, 0, 0)))
    for i in range(4):
        ang = i * (math.pi / 2.0)
        ca, sa = math.cos(ang), math.sin(ang)
        # Main spar
        spar_len = 2.55
        cx = ca * (spar_len * 0.5)
        cz = sa * (spar_len * 0.5)
        blade_objs.append(prim_box(f"BladeSpar_{i}", (spar_len, 0.10, 0.10), m_wood,
                                   loc=(cx, 0, cz), rot=(0, -ang, 0), bevel=0.02))
        # Sail panel offset slightly along tangent
        sail_len = 1.85
        sail_w = 0.58
        scx = ca * 1.48 - sa * 0.26
        scz = sa * 1.48 + ca * 0.26
        mat_s = m_sail if i % 2 == 0 else m_stripe
        blade_objs.append(prim_box(f"BladeSail_{i}", (sail_len, 0.045, sail_w), mat_s,
                                   loc=(scx, 0.02, scz), rot=(0.14, -ang, 0), bevel=0.015))
    export_group("windmill_blades.glb", blade_objs)


def build_lighthouse():
    m_white = make_mat("LHWhite", "#FFFDF8", roughness=0.35, coat=0.4)
    m_red = make_mat("LHRed", "#EB3B46", roughness=0.32, coat=0.5)
    m_stone = make_mat("LHStone", "#8E939D", roughness=0.72)
    m_dark = make_mat("LHIron", "#2B3240", roughness=0.4, metallic=0.65)
    m_glow = make_mat("LHBeacon", "#FFE566", roughness=0.1, emission_hex="#FFD43B", emission_strength=2.5)

    objs = []
    objs.append(prim_cyl("LHBase", 1.15, 1.05, 0.5, m_stone, segs=24, loc=(0, 0, 0.25), bevel=0.04))
    # 5 alternating red & white tapered bands
    band_h = 0.72
    for i in range(5):
        z0 = 0.5 + i * band_h
        r1 = 0.96 - i * 0.075
        r2 = 0.96 - (i + 1) * 0.075
        mat = m_red if i % 2 == 0 else m_white
        objs.append(prim_cyl(f"LHBand_{i}", r1, r2, band_h + 0.01, mat, segs=24, loc=(0, 0, z0 + band_h * 0.5)))

    # Observation gallery deck + rail
    objs.append(prim_cyl("LHDeck", 0.80, 0.84, 0.16, m_dark, segs=24, loc=(0, 0, 4.16), bevel=0.02))
    # Glowing lantern room
    objs.append(prim_cyl("LHLantern", 0.52, 0.52, 0.72, m_glow, segs=20, loc=(0, 0, 4.60)))
    # 6 thin lantern mullions
    for i in range(6):
        a = i * (2.0 * math.pi / 6.0)
        objs.append(prim_cyl(f"LHMullion_{i}", 0.035, 0.035, 0.76, m_dark, segs=8,
                             loc=(0.54 * math.cos(a), 0.54 * math.sin(a), 4.60)))
    # Domed crimson roof + spire
    objs.append(prim_cyl("LHRoof", 0.72, 0.14, 0.62, m_red, segs=24, loc=(0, 0, 5.26), bevel=0.03))
    objs.append(prim_sphere("LHBall", 0.14, m_red, loc=(0, 0, 5.62)))
    objs.append(prim_cyl("LHSpire", 0.04, 0.01, 0.45, m_dark, segs=10, loc=(0, 0, 5.90)))
    export_group("lighthouse.glb", objs)


def build_cloud_puff():
    m_cloud = make_mat("CloudCream", "#FFFFFF", roughness=0.82)
    objs = [
        prim_icosphere("CloudC", 0.95, m_cloud, subdiv=3, loc=(0.0, 0.0, 0.15), scale=(1.1, 0.9, 0.82), jitter=0.03, seed=41),
        prim_icosphere("CloudL", 0.72, m_cloud, subdiv=3, loc=(-0.95, 0.08, -0.05), scale=(1.05, 0.9, 0.78), jitter=0.03, seed=42),
        prim_icosphere("CloudR", 0.78, m_cloud, subdiv=3, loc=(0.92, -0.10, -0.02), scale=(1.05, 0.9, 0.8), jitter=0.03, seed=43),
        prim_icosphere("CloudB", 0.62, m_cloud, subdiv=3, loc=(0.25, 0.55, -0.08), scale=(1.1, 0.9, 0.75), jitter=0.03, seed=44),
    ]
    export_group("cloud_puff.glb", objs)


def build_sailboat():
    m_hull = make_mat("BoatWood", "#FFF5E4", roughness=0.35, coat=0.55)
    m_stripe = make_mat("BoatRed", "#F04A52", roughness=0.3, coat=0.6)
    m_mast = make_mat("BoatMast", "#9C6644", roughness=0.6)
    m_sail1 = make_mat("SailMain", "#FFFFFF", roughness=0.45)
    m_sail2 = make_mat("SailJib", "#FFCA3A", roughness=0.45)

    objs = []
    # Smooth toy boat hull
    objs.append(prim_sphere("BoatHull", 0.65, m_hull, segs=20, rings=12, loc=(0, 0, 0.18), scale=(0.68, 1.65, 0.48)))
    objs.append(prim_cyl("BoatTrim", 0.45, 0.45, 0.12, m_stripe, segs=20, loc=(0, 0, 0.34), scale=(0.98, 2.35, 1.0)))
    # Mast
    objs.append(prim_cyl("BoatMast", 0.055, 0.038, 2.2, m_mast, segs=12, loc=(0, 0.05, 1.35)))
    # Main triangular sail
    bm1 = bmesh.new()
    v0 = bm1.verts.new((0.0, 0.0, 0.55))
    v1 = bm1.verts.new((0.08, -0.95, 0.55))
    v2 = bm1.verts.new((0.0, 0.0, 2.30))
    bm1.faces.new((v0, v1, v2))
    bmesh.ops.solidify(bm1, geom=bm1.faces[:], thickness=0.04)
    bmesh.ops.recalc_face_normals(bm1, faces=bm1.faces)
    objs.append(make_mesh_obj("BoatMainSail", bm1, m_sail1, smooth=True))

    # Front yellow jib sail
    bm2 = bmesh.new()
    u0 = bm2.verts.new((0.0, 0.15, 0.58))
    u1 = bm2.verts.new((-0.06, 0.92, 0.58))
    u2 = bm2.verts.new((0.0, 0.12, 1.95))
    bm2.faces.new((u0, u2, u1))
    bmesh.ops.solidify(bm2, geom=bm2.faces[:], thickness=0.035)
    bmesh.ops.recalc_face_normals(bm2, faces=bm2.faces)
    objs.append(make_mesh_obj("BoatJibSail", bm2, m_sail2, smooth=True))

    export_group("sailboat.glb", objs)


def build_rock_cluster():
    m_rock1 = make_mat("RockWarm", "#8F8B87", roughness=0.78)
    m_rock2 = make_mat("RockLight", "#ACA79E", roughness=0.75)
    m_moss = make_mat("MossGreen", "#52B75B", roughness=0.65)
    objs = [
        prim_icosphere("RockA", 0.55, m_rock1, subdiv=2, loc=(0, 0, 0.25), scale=(1.15, 0.95, 0.78), smooth=False, jitter=0.14, seed=51),
        prim_icosphere("RockB", 0.36, m_rock2, subdiv=2, loc=(0.45, 0.22, 0.16), scale=(1.0, 1.1, 0.75), smooth=False, jitter=0.15, seed=52),
        prim_icosphere("RockC", 0.28, m_rock2, subdiv=2, loc=(-0.38, -0.24, 0.14), scale=(1.1, 0.9, 0.7), smooth=False, jitter=0.15, seed=53),
        prim_sphere("RockMoss", 0.26, m_moss, segs=14, rings=10, loc=(-0.05, 0.05, 0.60), scale=(1.2, 0.9, 0.38)),
    ]
    export_group("rock_cluster.glb", objs)


def build_island_skirt():
    """Chunky stylized floating island cliff rock underside with grassy overhang rim (unit radius ~1.0)."""
    m_cliff = make_mat("IslandCliff", "#9C7B63", roughness=0.82)
    m_cliff_lo = make_mat("IslandCliffDark", "#7A5D4B", roughness=0.85)
    m_grass = make_mat("IslandRimGrass", "#4CC95B", roughness=0.58)

    objs = []
    # Chunky faceted downward-tapering cliff cone
    bm = bmesh.new()
    import random
    rng = random.Random(99)
    segs = 14
    rings_spec = [
        (1.02, 0.0, 0.03),
        (0.95, -0.35, 0.08),
        (0.76, -0.95, 0.12),
        (0.42, -1.60, 0.14),
    ]
    rings = []
    for rad, z, jit in rings_spec:
        ring = []
        for i in range(segs):
            a = 2.0 * math.pi * i / segs
            r = rad * (1.0 + rng.uniform(-jit, jit))
            ring.append(bm.verts.new((r * math.cos(a), r * math.sin(a), z)))
        rings.append(ring)
    tip = bm.verts.new((0.0, 0.0, -2.05))
    top_c = bm.verts.new((0.0, 0.0, 0.0))
    for r_idx in range(len(rings) - 1):
        ra, rb = rings[r_idx], rings[r_idx + 1]
        for i in range(segs):
            ni = (i + 1) % segs
            bm.faces.new((ra[i], rb[i], rb[ni], ra[ni]))
    for i in range(segs):
        ni = (i + 1) % segs
        bm.faces.new((rings[-1][i], tip, rings[-1][ni]))
        bm.faces.new((top_c, rings[0][i], rings[0][ni]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    objs.append(make_mesh_obj("IslandCliff", bm, m_cliff, smooth=False))

    # Secondary lower rocky spire accent
    objs.append(prim_cyl("IslandSpire", 0.35, 0.06, 0.9, m_cliff_lo, segs=8, loc=(0.28, -0.22, -1.55), rot=(0.12, 0.1, 0), smooth=False))
    # Lush overhanging turf rim at z = 0
    objs.append(prim_cyl("IslandGrassRim", 1.07, 1.04, 0.24, m_grass, segs=20, loc=(0, 0, -0.02), bevel=0.07, smooth=True))

    export_group("island_skirt.glb", objs)


def main():
    clear_scene()
    build_char_duck()
    build_char_frog()
    build_char_dino()
    build_bumper_mushroom()
    build_bowling_pin()
    build_star_coin()
    build_flag_pole()
    build_pine_tree()
    build_round_tree()
    build_bush_flowers()
    build_windmill()
    build_lighthouse()
    build_cloud_puff()
    build_sailboat()
    build_rock_cluster()
    build_island_skirt()

    # Save master .blend kit for future editing in Blender
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND_OUT))
    print(f"Exported all diorama assets to {MODELS_DIR} and saved {BLEND_OUT}")


if __name__ == "__main__":
    main()
