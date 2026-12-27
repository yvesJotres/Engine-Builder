"""Blender scene for matching the 2017 R6 exhaust to the BN6 KFM reference.

Run:
    "D:\\Tools\\Blender\\blender-4.3.2-windows-x64\\blender.exe" -b --factory-startup \
        -P tools/blender/build_r6_exhaust_scene.py

This opens the current Godot-authored exhaust GLB, hides the can/EXUP parts so the bare BN6
header/cat is visible, and overlays the KFM 820x550 product view through a camera built from
the 7-point perspective fit. The KFM fit has no trustworthy out-of-plane anchor yet, so this is
a working scene, not a verified overlay. The `k1` distortion term of the fit is not applied.
"""
import json
import math
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

ROOT_DIR = Path(__file__).resolve().parents[2]
GLB = ROOT_DIR / "tools" / "blender" / "out" / "r6_exhaust_current.glb"
CAM_JSON = ROOT_DIR / "tools" / "diagnostics" / "out" / "r6_kfm_bn6_fit_036.json"
KFM_IMG = ROOT_DIR / "tools" / "blender" / "refs" / "kfm_bn6_main.png"
OUT_BLEND = ROOT_DIR / "tools" / "blender" / "r6_exhaust_kfm.blend"
OUT_RENDER = ROOT_DIR / "tools" / "blender" / "out" / "r6_kfm_blender_overlay.png"


def rodrigues(rvec):
    x, y, z = rvec
    th = math.sqrt(x * x + y * y + z * z)
    if th < 1e-12:
        return Matrix.Identity(3)
    k = Matrix(((0, -z, y), (z, 0, -x), (-y, x, 0))) * (1.0 / th)
    return Matrix.Identity(3) + k * math.sin(th) + (k @ k) * (1.0 - math.cos(th))


def clear_objects():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)


def bg(v: Vector) -> Vector:
    # Godot/game (X across, Y up, Z forward) -> Blender (X, -Z, Y), the glTF importer's frame.
    return Vector((v.x, -v.z, v.y))


def world_camera(cam_data, rvec, tvec, f_px, width, height):
    r = rodrigues(rvec)
    rt = r.transposed()
    t = Vector(tvec)
    c = -(rt @ t)
    xc = rt @ Vector((1, 0, 0))
    yc = rt @ Vector((0, 1, 0))
    zc = rt @ Vector((0, 0, 1))
    cam_data.sensor_fit = "HORIZONTAL"
    cam_data.sensor_width = 36.0
    cam_data.lens = f_px * 36.0 / width
    cam_data.clip_start = 0.01
    cam_data.clip_end = 1_000_000.0
    xb, yb, zb = bg(xc), bg(-yc), bg(-zc)
    cb = bg(c)
    m = Matrix(((xb.x, yb.x, zb.x, cb.x),
                (xb.y, yb.y, zb.y, cb.y),
                (xb.z, yb.z, zb.z, cb.z),
                (0.0, 0.0, 0.0, 1.0)))
    return m


def main():
    clear_objects()
    bpy.ops.import_scene.gltf(filepath=str(GLB))
    imported = list(bpy.context.scene.objects)
    root = next((o for o in imported if o.parent is None), None)

    can_terms = ["Pipe_collector", "Pipe_muffler", "Pipe_tailpipe", "Muffler", "CollectorSpring",
                 "R6Silencer", "R6Valve", "R6Exup", "R6BoxMount", "LambdaBoss", "SensorLead2"]
    can = [o for o in imported if any(t in o.name for t in can_terms)]
    for o in can:
        o.hide_render = True
        o.hide_set(True)

    # KFM reference: the bare BN6 header/cat with its two outlet stubs and no can.
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE_NEXT"
    scene.render.resolution_x = 820
    scene.render.resolution_y = 550
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    world = bpy.data.worlds.new("R6_World")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.8, 0.8, 0.8, 1.0)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.7
    scene.world = world
    sun_data = bpy.data.lights.new("Key", "SUN")
    sun_data.energy = 2.5
    sun = bpy.data.objects.new("Key", sun_data)
    scene.collection.objects.link(sun)
    sun.rotation_euler = (math.radians(35), math.radians(-20), math.radians(35))

    cam_data = bpy.data.cameras.new("Camera_KFM")
    cam = bpy.data.objects.new("Camera_KFM", cam_data)
    scene.collection.objects.link(cam)
    fit = json.loads(CAM_JSON.read_text(encoding="utf-8"))["camera"]
    cam.matrix_world = world_camera(cam_data, fit["rvec"], fit["tvec"], fit["f"], 820, 550)
    scene.camera = cam

    if KFM_IMG.exists():
        img = bpy.data.images.load(str(KFM_IMG), check_existing=True)
        cam_data.show_background_images = True
        bg = cam_data.background_images.new()
        bg.image = img
        bg.alpha = 0.45
        bg.display_depth = "BACK"
        scene.use_nodes = True
        nt = scene.node_tree
        nt.nodes.clear()
        rl = nt.nodes.new("CompositorNodeRLayers")
        ref = nt.nodes.new("CompositorNodeImage")
        ref.image = img
        over = nt.nodes.new("CompositorNodeAlphaOver")
        comp = nt.nodes.new("CompositorNodeComposite")
        nt.links.new(ref.outputs["Image"], over.inputs[1])
        nt.links.new(rl.outputs["Image"], over.inputs[2])
        nt.links.new(over.outputs["Image"], comp.inputs[0])

    # The reference fit's k1 (-0.35) is deliberately not baked into the Blender camera.
    text = bpy.data.texts.new("R6_README")
    text.write(
        "R6 exhaust Blender work scene\n"
        "Source: tools/blender/out/r6_exhaust_current.glb (exported from the Godot procedural R6 model).\n"
        "Reference: KFM BN6-14610 main_820.webp, 820x550.\n"
        "Camera: 7-point fit from tools/diagnostics/out/r6_kfm_bn6_fit_036.json; focal 24599.999 px; k1 not applied.\n"
        "The can/EXUP/O2 parts are hidden so the header/cat is visible.\n"
        "This is a working scene; the KFM box-top anchor is still an estimate.\n"
    )
    Path(OUT_BLEND).parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT_BLEND))
    print("saved", OUT_BLEND)
    if KFM_IMG.exists():
        scene.render.filepath = str(OUT_RENDER)
        bpy.ops.render.render(write_still=True)
        print("rendered", OUT_RENDER)


if __name__ == "__main__":
    main()
