"""Create the static R6 exhaust geometry in Blender.

Run:
    "D:\\Tools\\Blender\\blender-4.3.2-windows-x64\\blender.exe" -b --factory-startup \
        -P tools/blender/make_r6_exhaust_static.py

Input: tools/blender/out/r6_exhaust_current.glb (the current Godot R6 exhaust export).
Output: assets/models/yamaha_yzf_r6/exhaust_static.glb and tools/blender/r6_exhaust_static.blend.

The mesh is static: all exhaust pieces are joined into R6ExhaustStatic, with the source materials
preserved and the origin at game zero. No physics or exhaust routing is changed by this asset.
"""
from pathlib import Path

import bpy

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "tools" / "blender" / "out" / "r6_exhaust_current.glb"
OUT_GLB = ROOT / "assets" / "models" / "yamaha_yzf_r6" / "exhaust_static.glb"
OUT_BLEND = ROOT / "tools" / "blender" / "r6_exhaust_static.blend"


def main():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    bpy.ops.import_scene.gltf(filepath=str(SRC))
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    if not meshes:
        raise SystemExit("no meshes imported")
    bpy.ops.object.select_all(action="DESELECT")
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    obj.name = "R6ExhaustStatic"
    obj.data.name = "R6ExhaustStaticMesh"
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    for o in list(bpy.context.scene.objects):
        if o is not obj:
            bpy.data.objects.remove(o, do_unlink=True)
    bpy.context.scene.cursor.location = (0.0, 0.0, 0.0)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    obj.data.update()
    obj.data.calc_loop_triangles()
    print("static:", obj.name, "verts", len(obj.data.vertices), "tris", len(obj.data.loop_triangles),
          "materials", len(obj.data.materials), "dims", tuple(round(v, 3) for v in obj.dimensions))
    OUT_GLB.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.gltf(
        filepath=str(OUT_GLB), export_format="GLB", use_selection=True,
        export_apply=True, export_yup=True, export_materials="EXPORT")
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT_BLEND))
    print("wrote", OUT_GLB)
    print("saved", OUT_BLEND)


if __name__ == "__main__":
    main()
