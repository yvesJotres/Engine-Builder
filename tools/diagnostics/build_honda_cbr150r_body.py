"""Author the honda_cbr150r tank, body and headlight GLBs. Run in isolated Blender background:

    blender -b --factory-startup -P tools/diagnostics/build_honda_cbr150r_body.py

Coordinates are the game's: X across the bike, Y up, Z forward, one unit = 10 cm.
Blender is Z-up, so each point is converted with bp() and glTF export (Y-up) maps it back unchanged.
Outputs go to assets/models/honda_cbr150r/: tank.glb (origin at the shell centre, 2.3 x 1.45 x 3.6 bounds),
body.glb (seat and tail, origin at the tank outlet anchor) and headlight.glb (origin at the headstock).
"""
import math
from pathlib import Path

import bpy
from mathutils import Vector

OUT = Path(__file__).resolve().parents[2] / "assets" / "models" / "honda_cbr150r"


def bp(x: float, y: float, z: float) -> Vector:
    # game (X across, Y up, Z forward) -> Blender (X, Y forward-negative, Z up)
    return Vector((x, -z, y))


def material(name: str, colour: tuple, roughness: float, metallic: float = 0.0, emission: float = 0.0) -> bpy.types.Material:
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*colour, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emission > 0.0:
        bsdf.inputs["Emission Color"].default_value = (*colour, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission
    return mat


def ellipsoid(name: str, centre: tuple, semi: tuple, mat: bpy.types.Material, taper_rear: float = 0.0) -> bpy.types.Object:
    """UV sphere deformed to an ellipsoid. taper_rear narrows the X width toward the rear (-Z) end."""
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=1.0)
    obj = bpy.context.active_object
    obj.name = name
    mesh = obj.data
    cx, cy, cz = centre
    ax, ay, az = semi
    for v in mesh.vertices:
        # unit sphere in game axes: X = x, Y = blender z, Z = -blender y
        X, Y, Z = v.co.x, v.co.z, -v.co.y
        taper = 1.0 - taper_rear * min(max(-Z, 0.0), 1.0)
        v.co = bp(cx + X * ax * taper, cy + Y * ay, cz + Z * az)
    obj.data.materials.append(mat)
    bpy.ops.object.shade_smooth()
    return obj


def export(path: Path, builders) -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for build in builders:
        build()
    bpy.ops.object.select_all(action="SELECT")
    path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True)
    print("wrote", path)


def tank() -> None:
    # shell 2.3 x 1.45 x 3.6, narrower at the rear, centred on the origin
    red = material("TankRed", (0.52, 0.10, 0.11), roughness=0.35, metallic=0.3)
    ellipsoid("TankShell", (0.0, 0.0, 0.0), (1.15, 0.725, 1.8), red, taper_rear=0.35)


def seat() -> None:
    # flat seat, wider at the front, long and low
    dark = material("SeatDark", (0.03, 0.03, 0.035), roughness=0.6)
    ellipsoid("Seat", (0.0, 0.42, -2.6), (0.55, 0.33, 1.6), dark, taper_rear=0.3)


def tail() -> None:
    # tail unit rising behind the seat
    dark = material("TailDark", (0.03, 0.03, 0.035), roughness=0.6)
    ellipsoid("Tail", (0.0, 0.62, -4.5), (0.4, 0.2, 0.75), dark, taper_rear=0.2)


def headlight() -> None:
    lens = material("HeadlightLens", (0.95, 0.95, 0.9), roughness=0.1, emission=0.8)
    ellipsoid("Headlight", (0.0, 0.0, 1.0), (0.45, 0.42, 0.25), lens)


export(OUT / "tank.glb", [tank])
export(OUT / "body.glb", [seat, tail])
export(OUT / "headlight.glb", [headlight])
