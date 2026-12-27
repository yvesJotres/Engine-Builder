"""Blender work scene for the BN6 flange-plane perspective (Upgarage 06 close-up).

The camera comes from fitting the four port centres plus the four visible flange bolt holes;
that is a known planar target, unlike the earlier KFM box-top anchor. The current 0.85-forward
exhaust is imported as separate editable objects; the can/EXUP are hidden so the header, O2
sensors and box can be compared with the reference. This is a working scene, not a final overlay.

Run:
    "D:\\Tools\\Blender\\blender-4.3.2-windows-x64\\blender.exe" -b --factory-startup \
        -P tools/blender/build_r6_flange_scene.py
"""
import json
import math
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[2]
GLB = ROOT / "tools" / "blender" / "out" / "r6_exhaust_current.glb"
CAM_JSON = ROOT / "tools" / "diagnostics" / "out" / "r6_bn6_flange_fit_085.json"
REF_IMG = ROOT / "docs" / "reference_images" / "exhaust" / "yamaha_yzf_r6" / "upgarage_bn6_2023" / "upgarage_bn6_2023_06_full.jpg"
OUT_BLEND = ROOT / "tools" / "blender" / "r6_exhaust_flange.blend"
OUT_RENDER = ROOT / "tools" / "blender" / "out" / "r6_flange_blender_overlay.png"


def rodrigues(rvec):
    x, y, z = rvec
    th = math.sqrt(x * x + y * y + z * z)
    if th < 1e-12:
        return Matrix.Identity(3)
    k = Matrix(((0, -z, y), (z, 0, -x), (-y, x, 0))) * (1.0 / th)
    return Matrix.Identity(3) + k * math.sin(th) + (k @ k) * (1.0 - math.cos(th))


def bg(v: Vector) -> Vector:
    # Godot (X across, Y up, Z forward) -> Blender (X, -Z, Y), the glTF import frame.
    return Vector((v.x, -v.z, v.y))


def world_camera(cam_data, fit, width, height):
    r = rodrigues(fit["rvec"])
    rt = r.transposed()
    c = -(rt @ Vector(fit["tvec"]))
    xc = rt @ Vector((1, 0, 0))
    yc = rt @ Vector((0, 1, 0))
    zc = rt @ Vector((0, 0, 1))
    cam_data.sensor_fit = "HORIZONTAL"
    cam_data.sensor_width = 36.0
    cam_data.lens = fit["f"] * 36.0 / width
    cam_data.clip_start = 0.01
    cam_data.clip_end = 1_000_000.0
    xb, yb, zb, cb = bg(xc), bg(-yc), bg(-zc), bg(c)
    return Matrix(((xb.x, yb.x, zb.x, cb.x),
                   (xb.y, yb.y, zb.y, cb.y),
                   (xb.z, yb.z, zb.z, cb.z),
                   (0.0, 0.0, 0.0, 1.0)))


def main():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    bpy.ops.import_scene.gltf(filepath=str(GLB))
    imported = list(bpy.context.scene.objects)
    hide_terms = ["Pipe_collector", "Pipe_muffler", "Pipe_tailpipe", "Muffler", "CollectorSpring",
                  "R6Silencer", "R6Valve", "R6Exup", "R6BoxMount"]
    for o in imported:
        if any(t in o.name for t in hide_terms):
            o.hide_render = True
            o.hide_set(True)

    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE_NEXT"
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 960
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

    cam_data = bpy.data.cameras.new("Camera_BN6_Flange")
    cam = bpy.data.objects.new("Camera_BN6_Flange", cam_data)
    scene.collection.objects.link(cam)
    fit = json.loads(CAM_JSON.read_text(encoding="utf-8"))["camera"]
    cam.matrix_world = world_camera(cam_data, fit, 1280, 960)
    scene.camera = cam

    img = bpy.data.images.load(str(REF_IMG), check_existing=True)
    cam_data.show_background_images = True
    bgimg = cam_data.background_images.new()
    bgimg.image = img
    bgimg.alpha = 0.45
    bgimg.display_depth = "BACK"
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

    text = bpy.data.texts.new("R6_README")
    text.write(
        "R6 exhaust BN6 flange-plane work scene\n"
        "Reference: Upgarage 2023 BN6 header close-up, 1280x960.\n"
        "Camera: 4 port centres + 4 visible flange bolt holes; RMS 8.9 px; focal 5303 px.\n"
        "Current geometry: r6_exhaust_current.glb, 0.85 forward; can/EXUP hidden for the header comparison.\n"
        "The flange-plane camera is a better perspective target than the KFM box-top fit.\n"
    )
    Path(OUT_BLEND).parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT_BLEND))
    scene.render.filepath = str(OUT_RENDER)
    bpy.ops.render.render(write_still=True)
    print("saved", OUT_BLEND)
    print("rendered", OUT_RENDER)


if __name__ == "__main__":
    main()
