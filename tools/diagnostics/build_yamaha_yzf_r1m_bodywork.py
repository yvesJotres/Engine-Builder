"""Author assets/models/yamaha_yzf_r1m/bodywork.glb: the 2015 YZF-R1M fairing, screen, seat, tail and front mudguard.

    blender -b --factory-startup -P tools/diagnostics/build_yamaha_yzf_r1m_bodywork.py

Coordinates while modelling are the game's own for this preset: X across (+X is the rider's left), Y up, Z forward, one
unit = 10 cm, ground at y = -2. On export the origin moves to the front axle, which is where the game places the scene.

Outlines are pixels of docs/reference_images/frame/r1m_2015_left_side_2015x1343.jpg, turned into (z, y) by at(), which
is scaled on the published 1405 mm wheelbase and allows for the photo's perspective. Widths come from a front and a top
photo. The tank is not here: fuel_tank_model.gd draws the R1M's. Sources, estimates and gaps: docs/r1m_bodywork_references.md
"""
import math
from pathlib import Path

import bpy  # first: run as a plain Python module, bpy is what provides bmesh and mathutils
import bmesh
import numpy as np
from mathutils import Vector
from mathutils.geometry import delaunay_2d_cdt

OUT = Path(__file__).resolve().parents[2] / "assets" / "models" / "yamaha_yzf_r1m" / "bodywork.glb"
FRONT_AXLE = (0.0, 0.999, 5.8937)
REAR_AXLE = (0.0, 1.259, -8.1563)
GRID = 0.17  # spacing of the points inside a panel
SKIN = 0.045  # panel thickness: 4.5 mm, thicker than the real 2 to 3 mm so the edges read on screen


# ---------------------------------------------------------------- tracing

# The photo: axle centres from circles fitted to the tyres, the point the camera looks at squarely, and its distance.
# The same calibration as "front" in overlay_r1m_photo.gd.
PHOTO_FRONT, PHOTO_REAR = np.array([338.8, 938.8]), np.array([1631.7, 916.4])
EYE, AWAY = np.array([1113.0, 181.0]), 107.0


def at(u, v, x=None):
    """A pixel of the photo as (z, y), for a point x out from the middle; without x, on the fairing's side."""
    if x is None:
        z, y = at(u, v, 2.4)
        for _ in range(4):
            z, y = at(u, v, width(z, y))
        return z, y
    game = np.array([FRONT_AXLE[2] - REAR_AXLE[2], FRONT_AXLE[1] - REAR_AXLE[1]])
    seen = PHOTO_FRONT - PHOTO_REAR
    scale = np.linalg.norm(seen) / np.linalg.norm(game)
    e, f = game / np.linalg.norm(game), seen / np.linalg.norm(seen)
    d = (EYE + (np.array([u, v], float) - EYE) * (AWAY - x) / AWAY - PHOTO_REAR) / scale
    along, up = d @ f, d @ np.array([-f[1], f[0]])
    z, y = along * e + up * np.array([-e[1], e[0]]) + (REAR_AXLE[2], REAR_AXLE[1])
    return float(z), float(y)


def spot(u, v, x):
    z, y = at(u, v, x)
    return np.array((x, y, z))


def table(rows, at):
    keys = [r[0] for r in rows]
    return float(np.interp(at, keys, [r[1] for r in rows]))


# Half width of the fairing by z. Front photo ahead of the forks, top photo behind them.
WIDTH = [(-3.0, 2.50), (0.0, 2.53), (3.0, 2.53), (4.0, 2.47), (5.0, 2.32), (5.5, 2.20), (6.0, 2.03), (6.3, 1.75), (6.5, 1.38), (6.6, 1.12), (6.7, 0.9)]
TUCK = [(-0.6, 1.12), (0.8, 0.85), (2.1, 0.35), (3.2, 0.04), (4.5, 0.0)]  # how far the belly pulls in: front photo, below y 0.8 an estimate
FULLER = [(0.8, 0.18), (2.2, 1.0)]  # by z: less of that beside the engine, where the lower panel goes round the alternator cover
BELOW = [(0.3, 1.0), (0.75, 0.62), (1.05, 0.60), (1.4, 0.0)]  # by y: but in again under it, round the oil filter cup and the water pump hose
# Extra on the right side only: this game's right frame arm reaches 261 mm, where the real panel stands 253 mm out.
RIGHT = [(-0.6, 0.0), (0.2, 0.16), (2.4, 0.16), (3.0, 0.0)]


def width(z, y):
    lean = 0.30 * max(y - 5.2, 0.0) ** 2
    return table(WIDTH, z) - table(TUCK, y) * max(table(FULLER, z), table(BELOW, y)) - lean


def on_side(zy, off=0.0):
    return (width(*zy) + off, zy[1], zy[0])


# ---------------------------------------------------------------- geometry helpers

def spline(points, per=8):
    """Catmull-Rom through the points, `per` steps a span."""
    p = [np.array(q, float) for q in points]
    p = [2 * p[0] - p[1]] + p + [2 * p[-1] - p[-2]]
    out = []
    for i in range(1, len(p) - 2):
        for k in range(per):
            t = k / per
            a, b, c, d = p[i - 1:i + 3]
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    out.append(p[-2])
    return out


def resample(points, n):
    """n points evenly spaced along a polyline."""
    p = np.array(points, float)
    d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    at = np.linspace(0, d[-1], n)
    return [np.array([np.interp(a, d, p[:, k]) for k in range(p.shape[1])]) for a in at]


class Part:
    """Vertices and faces collected per material, in game coordinates."""

    def __init__(self, name):
        self.name, self.meshes = name, []

    def add(self, verts, faces, mat, skin=SKIN, both=True, outward=None, sharp=35.0):
        verts = [tuple(float(c) for c in v) for v in verts]
        self.meshes.append((verts, faces, mat, skin, outward, sharp))
        if both:
            self.meshes.append(([(-x - table(RIGHT, z) * min(max((x - 2.0) / 0.4, 0.0), 1.0), y, z) for x, y, z in verts], [tuple(reversed(f)) for f in faces], mat, skin,
                None if outward is None else (-outward[0], outward[1], outward[2]), sharp))

    def grid(self, rows, mat, **kw):
        n = len(rows[0])
        verts = [p for r in rows for p in r]
        faces = [(i * n + j, i * n + j + 1, (i + 1) * n + j + 1, (i + 1) * n + j) for i in range(len(rows) - 1) for j in range(n - 1)]
        self.add(verts, faces, mat, **kw)

    def whole(self, rows, mat, **kw):
        """A grid whose rows start on the centre line, mirrored into one seamless piece."""
        self.grid([[(-p[0], p[1], p[2]) for p in r[:0:-1]] + [tuple(p) for p in r] for r in rows], mat, both=False, **kw)

    def ruled(self, a, b, mat, steps=5, bulge=(0, 0, 0), n=None, **kw):
        """A surface between two curves, bowed by `bulge` half way."""
        n = n or max(len(a), len(b))
        a, b = resample(a, n), resample(b, n)
        bow = np.array(bulge, float)
        self.grid([[p + (q - p) * t + bow * 4 * t * (1 - t) for p, q in zip(a, b)] for t in np.linspace(0, 1, steps + 1)], mat, **kw)

    def tube(self, rings, mat, caps=True, **kw):
        """Closed rings joined into a solid."""
        n = len(rings[0])
        verts = [p for r in rings for p in r]
        faces = [(i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j) for i in range(len(rings) - 1) for j in range(n)]
        if caps:
            faces += [tuple(range(n - 1, -1, -1)), tuple(range((len(rings) - 1) * n, len(rings) * n))]
        self.add(verts, faces, mat, skin=0.0, **kw)

    def panel(self, outline, mat, off=0.0, roll=0.05, surface=None, both=True, skin=SKIN, grid=GRID):
        """A side panel: the (z, y) outline filled with points and laid on the width surface, its rim rolled inward."""
        surface = surface or on_side
        rim = []
        for i, p in enumerate(outline):
            q = outline[(i + 1) % len(outline)]
            n = max(1, round(math.dist(p, q) / grid))
            rim += [(p[0] + (q[0] - p[0]) * k / n, p[1] + (q[1] - p[1]) * k / n) for k in range(n)]
        r = np.array(rim)
        nxt = np.roll(r, -1, axis=0)
        inside = []
        lo, hi = r.min(axis=0), r.max(axis=0)

        def distance(p):
            seg = nxt - r
            t = np.clip(((p - r) * seg).sum(1) / np.maximum((seg ** 2).sum(1), 1e-9), 0, 1)
            return float(np.linalg.norm(r + seg * t[:, None] - p, axis=1).min())

        def contains(p):
            a, b = r[:, 1] > p[1], nxt[:, 1] > p[1]
            with np.errstate(divide="ignore", invalid="ignore"):
                x = r[:, 0] + (p[1] - r[:, 1]) * (nxt[:, 0] - r[:, 0]) / (nxt[:, 1] - r[:, 1])
            return bool(np.count_nonzero((a != b) & (p[0] < x)) % 2)

        for i, u in enumerate(np.arange(lo[0], hi[0], grid * 0.87)):
            for v in np.arange(lo[1] + (grid * 0.5 if i % 2 else 0.0), hi[1], grid):
                p = np.array((u, v))
                if contains(p) and distance(p) > grid * (1.35 if roll else 0.42):
                    inside.append((u, v))
        if roll:  # two even lines of points just inside the rim hold the rolled edge
            along = nxt - np.roll(r, 1, axis=0)
            along /= np.maximum(np.linalg.norm(along, axis=1), 1e-9)[:, None]
            for depth in (0.4, 0.9):
                for q, t in zip(r, along):
                    for sign in (1, -1):
                        p = q + sign * depth * grid * np.array((-t[1], t[0]))
                        if contains(p) and distance(p) > depth * grid * 0.93 and all(math.dist(p, o) > grid * 0.35 for o in inside[-60:]):
                            inside.append(tuple(p))
        flat = [Vector(p) for p in rim + inside]
        co, _, tris, *_ = delaunay_2d_cdt(flat, [], [list(range(len(rim)))], 1, 1e-6)
        verts = []
        for p in co:
            d = distance(np.array(p))
            x, y, z = surface((p[0], p[1]), off)
            verts.append((x - roll * max(0.0, 1.0 - d / (grid * 0.9)) ** 2, y, z))
        self.add(verts, [tuple(t) for t in tris], mat, skin=skin, both=both, outward=(1, 0, 0), sharp=50.0)

    def ball(self, centre, radii, mat, both=True, seg=16, rot=0.0):
        rings = []
        for i in range(1, 9):
            a = math.pi * i / 9
            ring = []
            for j in range(seg):
                b = 2 * math.pi * j / seg
                x, y, z = radii[0] * math.sin(a) * math.cos(b), radii[1] * math.sin(a) * math.sin(b), radii[2] * math.cos(a)
                ring.append((centre[0] + x, centre[1] + y * math.cos(rot) - z * math.sin(rot), centre[2] + z * math.cos(rot) + y * math.sin(rot)))
            rings.append(ring)
        self.tube(rings, mat, both=both)

    def rod(self, a, b, r0, r1, mat, both=True, seg=12):
        a, b = np.array(a, float), np.array(b, float)
        axis = (b - a) / np.linalg.norm(b - a)
        u = np.cross(axis, (0, 1, 0) if abs(axis[1]) < 0.9 else (1, 0, 0))
        u /= np.linalg.norm(u)
        v = np.cross(axis, u)
        circle = [math.cos(t) * u + math.sin(t) * v for t in np.linspace(0, 2 * math.pi, seg, endpoint=False)]
        self.tube([[a + c * r0 for c in circle], [b + c * r1 for c in circle]], mat, both=both)

    def build(self, mats, parent):
        """One Blender object per part: skins given thickness, normals fixed, box-mapped UVs for the carbon weave."""
        objects = []
        for verts, faces, mat, skin, outward, sharp in self.meshes:
            mesh = bpy.data.meshes.new(self.name)
            origin = Vector(FRONT_AXLE)
            mesh.from_pydata([bp(Vector(v) - origin) for v in verts], [], faces)
            bm = bmesh.new()
            bm.from_mesh(mesh)
            bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
            bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-4)
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            if outward is not None:
                want = bp(Vector(outward))
                if sharp == 0.0:  # separate flat pieces (lettering): each is turned on its own
                    bmesh.ops.reverse_faces(bm, faces=[f for f in bm.faces if f.normal.dot(want) < 0])
                if sum((f.normal.dot(want) * f.calc_area() for f in bm.faces)) < 0:
                    bmesh.ops.reverse_faces(bm, faces=bm.faces)
            bm.to_mesh(mesh)
            bm.free()
            mesh.materials.append(mats[mat])
            obj = bpy.data.objects.new(self.name, mesh)
            bpy.context.collection.objects.link(obj)
            bpy.context.view_layer.objects.active = obj
            if skin > 0.0:
                mod = obj.modifiers.new("Skin", "SOLIDIFY")
                mod.thickness, mod.offset = skin, -1.0
                bpy.ops.object.modifier_apply(modifier=mod.name)
            obj.data.shade_smooth()
            obj.data.set_sharp_from_angle(angle=math.radians(sharp))
            objects.append(obj)
        bpy.ops.object.select_all(action="DESELECT")
        for obj in objects:
            obj.select_set(True)
        bpy.context.view_layer.objects.active = objects[0]
        bpy.ops.object.join()
        obj = bpy.context.active_object
        obj.name = obj.data.name = self.name
        obj.parent = parent
        uv = obj.data.uv_layers.new(name="UVMap")
        for poly in obj.data.polygons:
            n = [abs(c) for c in poly.normal]
            axis = n.index(max(n))
            for loop in poly.loop_indices:
                co = obj.data.vertices[obj.data.loops[loop].vertex_index].co
                a, b = [co[k] for k in range(3) if k != axis]
                uv.data[loop].uv = (a / 0.30, b / 0.30)
        return obj


def bp(v):
    return Vector((v[0], -v[2], v[1]))  # game -> Blender; the glTF exporter's Y-up turns it back


# ---------------------------------------------------------------- materials

def carbon_image():
    """A 2x2 twill tile, 8 tows across."""
    size, tow = 64, 8
    px = np.zeros((size, size, 4), np.float32)
    for y in range(size):
        for x in range(size):
            i, j = x // tow, y // tow
            warp = (i + j) % 4 < 2
            across = ((x if warp else y) % tow + 0.5) / tow
            shade = (0.060 if warp else 0.014) * (0.55 + 0.9 * math.sin(math.pi * across))
            px[y, x] = (shade, shade, shade * 1.06, 1.0)
    image = bpy.data.images.new("CarbonTwill", size, size)
    image.pixels.foreach_set((np.clip(px, 0, 1) ** np.array([1 / 2.2] * 3 + [1.0], np.float32)).ravel())
    image.update()
    image.pack()
    return image


def materials():
    spec = {  # colour, roughness, metallic, emission, alpha
        "Silver": ((0.60, 0.61, 0.63), 0.34, 0.55, 0, 1), "Blue": ((0.012, 0.022, 0.36), 0.30, 0.35, 0, 1),
        "Black": ((0.018, 0.018, 0.020), 0.55, 0, 0, 1),
        "Duct": ((0.004, 0.004, 0.005), 0.9, 0, 0, 1), "Gloss": ((0.010, 0.010, 0.012), 0.16, 0, 0, 1),
        "SeatCover": ((0.022, 0.022, 0.024), 0.82, 0, 0, 1), "Carbon": ((1, 1, 1), 0.27, 0.1, 0, 1),
        "Screen": ((0.16, 0.18, 0.21), 0.05, 0, 0, 0.38), "Lens": ((0.80, 0.84, 0.88), 0.06, 0.2, 0.25, 1),
        "TailLens": ((0.50, 0.006, 0.008), 0.14, 0, 0.30, 1), "Glass": ((0.55, 0.58, 0.62), 0.04, 1.0, 0, 1),
        "Marker": ((0.80, 0.78, 0.74), 0.10, 0.2, 0.12, 1), "White": ((0.85, 0.85, 0.85), 0.4, 0, 0, 1), "Steel": ((0.55, 0.55, 0.57), 0.35, 0.9, 0, 1)}
    out = {}
    for name, (colour, rough, metal, glow, alpha) in spec.items():
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        node = mat.node_tree.nodes["Principled BSDF"]
        node.inputs["Base Color"].default_value = (*colour, 1)
        node.inputs["Roughness"].default_value = rough
        node.inputs["Metallic"].default_value = metal
        node.inputs["Alpha"].default_value = alpha
        if glow:
            node.inputs["Emission Color"].default_value = (*colour, 1)
            node.inputs["Emission Strength"].default_value = glow
        if name == "Carbon":
            tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
            tex.image = carbon_image()
            mat.node_tree.links.new(tex.outputs["Color"], node.inputs["Base Color"])
        if alpha < 1:
            mat.surface_render_method = "BLENDED"
        mat.use_backface_culling = alpha == 1
        out[name] = mat
    return out


# ---------------------------------------------------------------- fairing

# Upper cowl curves, front to back. SPINE runs up the centre, CREASE parts the carbon middle from the silver flank, FOOT is
# the side of the screen, BROW the flank's lower edge.
SPINE = [spot(256, 518, 0), spot(280, 474, 0), spot(310, 428, 0), spot(335, 393, 0), spot(355, 366, 0)]  # ends where the front photo has the foot of the screen
CREASE = [spot(276, 500, 0.88), spot(300, 455, 1.0), spot(330, 405, 1.15), spot(367, 362, 1.30), spot(410, 334, 1.42), spot(440, 318, 1.45)]
FOOT = [CREASE[-1], spot(476, 283, 1.42), spot(520, 260, 1.40), spot(580, 231, 1.38), spot(640, 200, 1.30)]
BROW = [spot(355, 457, 2.20), spot(380, 418, 2.20), spot(405, 380, 2.17), spot(440, 343, 2.14), spot(480, 320, 2.10), spot(540, 301, 2.10), spot(590, 294, 2.10), spot(622, 290, 2.08)]


def trace(*pixels):
    return [at(*p) for p in pixels]


STRIP = trace((274, 532), (300, 524), (370, 518), (460, 513), (560, 511), (650, 511), (668, 517), (690, 530), (640, 537), (560, 547), (480, 559), (410, 569), (340, 557), (275, 544))
SIDE = trace((275, 544), (340, 557), (410, 569), (480, 559), (560, 547), (640, 537), (692, 529), (700, 534), (690, 541), (640, 551), (603, 558), (596, 575), (590, 600), (589, 625),
    (594, 640), (612, 668), (640, 705), (660, 735), (612, 746), (566, 758), (545, 742), (510, 710), (475, 680), (440, 650), (400, 625), (360, 607), (320, 596), (292, 588), (283, 570))
LOWER = trace((566, 758), (612, 746), (660, 735), (672, 752), (700, 775), (740, 792), (790, 812), (823, 824), (826, 850), (828, 880), (838, 905), (860, 923), (890, 931), (925, 928),
    (955, 912), (975, 885), (985, 868), (1010, 880), (1035, 902), (1030, 925), (985, 948), (975, 970), (850, 981), (801, 962), (798, 932), (706, 932), (699, 980), (697, 1010),
    (703, 1040), (725, 1062), (757, 1076), (745, 1089), (630, 1087), (636, 1000), (641, 900), (636, 870), (615, 830), (590, 795))
BELLY = trace((801, 963), (850, 982), (975, 971), (992, 990), (1014, 1012), (994, 1036), (975, 1041), (880, 1055), (860, 1068), (820, 1071), (765, 1068), (775, 1030), (795, 985))
WING = trace((640, 557), (682, 542), (738, 573), (822, 589), (935, 609), (937, 617), (915, 645), (880, 668), (840, 700), (795, 729), (782, 729), (748, 715), (735, 695), (710, 650), (690, 610), (668, 580))
SHELF = trace((280, 514), (355, 459), (390, 463), (470, 483), (560, 500), (660, 490), (668, 505), (650, 511), (560, 511), (460, 513), (370, 518), (300, 524))
INNER_X = 1.45  # ESTIMATE: the photo shows it inboard of the lever and the fork leg, and ending at the leg's front edge
INNER = [at(*p, INNER_X) for p in [(356, 457), (385, 418), (405, 400), (480, 397), (533, 411), (531, 450), (518, 477), (512, 492), (470, 486), (390, 466)]]
DUCT = trace((598, 565), (640, 555), (668, 580), (690, 610), (710, 650), (737, 698), (752, 718), (724, 742), (704, 776), (672, 752), (645, 712), (612, 668), (592, 640), (587, 610))
STRIPE = trace((367, 571), (480, 612), (590, 597), (589, 621), (482, 640), (470, 635), (410, 595))
STRIPE_REAR = trace((672, 585), (745, 575), (822, 589), (690, 607), (684, 600))
PINLINE = trace((482, 640), (589, 621), (590, 627), (480, 646))


def fairing():
    part = Part("Panels")
    spine, crease = spline(SPINE), spline(CREASE)
    # the carbon middle: a crowned panel from the centre line to the crease
    rows = []
    for a, b in zip(spine, crease):
        rows.append([a + (b - a) * t + np.array((0, 0.05, 0.10)) * math.sin(math.pi * t) for t in np.linspace(0, 1, 9)])
    part.whole(rows, "Carbon", outward=(0, 0.5, 1))
    # the silver flank, wrapping from the crease round to the brow and back under the screen
    inner, outer = resample(crease + spline(FOOT)[1:], 49), resample(spline(BROW), 49)
    lines = [[p + (q - p) * t + np.array((0.12, 0.06, 0.04)) * math.sin(math.pi * t) for p, q in zip(inner, outer)] for t in np.linspace(0, 1, 11)]
    part.grid(lines, "Silver", outward=(1, 0.5, 1))
    lift = np.array((0.010, 0.012, 0.014))
    flank = np.array(lines)  # [across from the crease, along from the nose]

    def on_flank(st, off=0.0):  # st: shares of the flank, along from the nose and across from the crease
        i, j = np.clip(st[1], 0, 1) * 10, np.clip(st[0], 0, 1) * 48
        i0, j0 = min(int(i), 9), min(int(j), 47)
        fi, fj = i - i0, j - j0
        p = (flank[i0, j0] * (1 - fj) + flank[i0, j0 + 1] * fj) * (1 - fi) + (flank[i0 + 1, j0] * (1 - fj) + flank[i0 + 1, j0 + 1] * fj) * fi
        return p + lift * (1 + off)
    # a stripe up beside the crease that hooks outward at the bottom, on a black shadow line
    part.panel([(0.42, 0.10), (0.03, 0.06), (0.05, 0.70), (0.09, 0.34), (0.16, 0.24)], "Blue", off=1.0, roll=0.0, surface=on_flank, skin=0.0, grid=0.02)
    part.panel([(0.44, 0.05), (0.01, 0.01), (0.01, 0.06), (0.42, 0.10)], "Gloss", off=0.0, roll=0.0, surface=on_flank, skin=0.0, grid=0.02)

    # the shelf between the cowl and the strip, and the dark inner panel behind it beside the forks
    part.panel(SHELF, "Black", off=-0.02, roll=0.02, grid=0.11)
    part.panel(INNER, "Duct", surface=lambda zy, off: (INNER_X, zy[1], zy[0]), roll=0.0)

    part.panel(STRIP, "Carbon", off=0.0, roll=0.02, grid=0.11)
    part.panel(SIDE, "Silver", off=0.02, grid=0.13)
    part.panel(LOWER, "Carbon", off=0.0, grid=0.13)
    part.panel(BELLY, "Silver", off=0.01, grid=0.13)
    part.panel(WING, "Silver", off=0.0, grid=0.13)
    for shape, colour, off in [(STRIPE, "Blue", 0.032), (PINLINE, "Gloss", 0.034), (STRIPE_REAR, "Blue", 0.012)]:
        part.panel(shape, colour, off=off, roll=0.0, skin=0.0, grid=0.09)
    # the cross-layered opening: a dark wall set inside, seen between the side panel and the wing, and the lips that turn in to it
    part.panel(DUCT, "Duct", off=-0.16, roll=0.0)
    for edge in [((603, 558), (596, 575), (590, 600), (589, 625), (594, 640), (612, 668), (640, 705), (660, 735)), ((640, 557), (668, 580), (690, 610), (710, 650), (735, 695), (748, 715))]:
        a = [np.array(on_side(p)) for p in trace(*edge)]
        part.ruled(a, [p - (0.20, 0, 0) for p in a], "Black", steps=2, n=16)
    for bolt in [(773, 830), (1004, 907), (840, 1026), (958, 1021)]:  # fasteners seen in the side photo
        x, y, z = on_side(at(*bolt), 0.0)
        part.rod((x - 0.03, y, z), (x + 0.035, y, z), 0.075, 0.065, "Steel")
    for stay in [(712, 575), (880, 625)]:  # what carries the wing: spacers off the frame's spar
        x, y, z = on_side(at(*stay), -0.03)
        part.rod((1.90, y, z), (x, y, z), 0.07, 0.07, "Black")
    # the headlight carrier's arm, bolted to the spar outside the fork leg (gallery-10), and the strip on the same bolt
    x, y, z = on_side(at(673, 506), 0.0)
    part.rod((1.45, y, z), (x, y, z), 0.07, 0.07, "Black")
    arm = [np.array((1.62, y, z)), spot(600, 505, 1.74), spot(530, 494, 1.76), spot(440, 480, 1.76)]
    for a, b in zip(arm, arm[1:]):
        part.rod(a, b, 0.09, 0.09, "Black")
    cross = spot(400, 478, 1.76)
    part.rod(arm[-1], cross, 0.09, 0.09, "Black")
    part.rod(cross, (0.55, 5.45, cross[2]), 0.08, 0.08, "Black")  # across to the back of the intake
    part.ruled([spot(*p, INNER_X) for p in [(390, 466), (470, 486), (512, 492)]], [np.array(on_side(q, -0.03)) for q in trace((390, 463), (470, 483), (535, 496))], "Duct", steps=2, n=12, outward=(0, 1, 0))
    x, y, z = on_side(at(773, 830), 0.0)  # lower panel to the crankcase
    part.rod((1.65, y, z), (x, y, z), 0.06, 0.06, "Black")
    for bolt in [(840, 1026), (958, 1021)]:  # belly panel to the oil pan
        x, y, z = on_side(at(*bolt), 0.0)
        part.rod((0.97, 0.52, z), (x, y, z), 0.05, 0.05, "Black")

    # the centre air intake: a six sided mouth with a gloss rim and a dark throat
    mouth = [(0.0, 5.60), (0.83, 5.80), (0.86, 5.55), (0.66, 5.12), (0.0, 4.99), (-0.66, 5.12), (-0.86, 5.55), (-0.83, 5.80)]

    def ring(scale, z):
        pts = []
        for i, p in enumerate(mouth):
            q = mouth[(i + 1) % 8]
            for k in range(4):
                x, y = p[0] + (q[0] - p[0]) * k / 4, p[1] + (q[1] - p[1]) * k / 4
                pts.append((x * scale, 5.42 + (y - 5.42) * scale, z - abs(x) * 0.16 - (5.8 - y) * 0.10))
        return pts
    part.tube([ring(1.0, 5.3), ring(1.0, 6.2), ring(1.0, 6.62), ring(0.97, 6.67), ring(0.90, 6.64)], "Gloss", caps=False, both=False)
    part.tube([ring(0.90, 6.64), ring(0.82, 6.3), ring(0.72, 5.7), ring(0.62, 5.2)], "Duct", both=False)
    # the undersides either side of it, carrying the headlights
    inner = [(0.80, 5.30, 6.42), (0.76, 5.06, 6.15), (0.74, 4.98, 5.7), (0.80, 4.90, 5.3)]
    outer = [np.array(on_side(p, -0.02)) for p in trace((278, 556), (286, 578), (300, 591), (330, 598), (360, 607), (385, 618))]
    part.ruled(spline(inner), outer, "Black", steps=6, n=20, bulge=(0, 0.10, -0.04), outward=(0, -1, 0.3))
    part.rod((1.33, 4.98, 5.75), (1.33, 4.95, 6.02), 0.33, 0.31, "Gloss", seg=20)
    part.ball((1.33, 4.95, 6.00), (0.27, 0.27, 0.17), "Lens")
    # position lights: a thin line under each brow
    part.ruled([np.array(on_side(p, 0.02)) for p in trace((282, 526), (345, 517))], [np.array(on_side(p, 0.02)) for p in trace((282, 521), (345, 512))], "Lens", steps=1, n=6, skin=0.0, outward=(0.5, 0, 1))

    # mirrors: arm off the cowl, six sided pod, glass to the rear and the marker let into the front. Widths: front and top photo.
    foot, elbow = spot(385, 345, 1.45), spot(392, 330, 2.0)
    part.tube([[tuple(c + np.array((0, dy, dz)) * s) for dy, dz in [(.10, 0), (.05, .22), (-.06, .22), (-.10, 0), (-.06, -.22), (.05, -.22)]]
        for c, s in [(foot, 1.3), (elbow, 0.95), (spot(396, 312, 2.5), 0.9), (spot(396, 302, 2.85), 1.1)]], "Black", sharp=30)
    pod = [(*spot(396, 300, 2.7), 0.6), (*spot(394, 294, 3.0), 1.05), (*spot(390, 290, 3.5), 1.35), (*spot(392, 288, 3.95), 1.15), (*spot(396, 288, 4.18), 0.55)]
    shape = [(.36, -.22), (.33, .08), (.10, .38), (-.14, .34), (-.34, .04), (-.36, -.22)]
    part.tube([[(x, y + dy * s, z + dz * s) for dy, dz in shape] for x, y, z, s in pod], "Black", sharp=30)
    part.tube([[(x, y + dy * s * 0.85, z - 0.22 * s + dz) for dy, dz in [(.36, -.012), (.36, .01), (-.36, .01), (-.36, -.012)]] for x, y, z, s in pod[1:4]], "Glass")
    part.tube([[(x, y + dy * s, z + dz * s) for dy, dz in [(.06, .36), (.02, .40), (-.10, .385), (-.13, .34)]] for x, y, z, s in pod[1:4]], "Lens")

    # model name on the side panel and maker's name on the carbon strip, one a side so both read the right way round
    for side in (1, -1):
        lettering(part, r1m_logo(), at(470, 668), 0.24, side, "Gloss", 0.036, 0.17)
        lettering(part, text_shape("YAMAHA"), at(410, 560), 0.29, side, "White", 0.015, 0.10)
    return part


def text_shape(text):
    curve = bpy.data.curves.new("Text", "FONT")
    curve.body, curve.resolution_u = text, 3
    curve.font = bpy.data.fonts.load(str(OUT.parents[2] / "fonts" / "BarlowCondensed-Bold.ttf"), check_existing=True)
    obj = bpy.data.objects.new("Text", curve)
    bpy.context.collection.objects.link(obj)
    mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    mesh.calc_loop_triangles()  # letters are concave
    out = [tuple(v.co[:2]) for v in mesh.vertices], [tuple(t.vertices) for t in mesh.loop_triangles]
    bpy.data.objects.remove(obj)
    return out


def r1m_logo():
    """The R1M mark drawn from strokes: a square shouldered R, a 1 with a flag and a foot, and a smaller M."""
    strokes = [[(0, 1), (0.95, 1), (0.95, 0.82), (0, 0.82)], [(0.77, 0.82), (0.95, 0.82), (0.95, 0.45), (0.77, 0.45)], [(0.12, 0.45), (0.95, 0.45), (0.95, 0.62), (0.12, 0.62)],
        [(0.12, 0), (0.32, 0), (0.32, 0.45), (0.12, 0.45)], [(0.48, 0.45), (0.72, 0.45), (1.08, 0), (0.82, 0)],
        [(1.12, 1), (1.62, 1), (1.62, 0.82), (1.12, 0.82)], [(1.42, 0.82), (1.62, 0.82), (1.62, 0.17), (1.42, 0.17)], [(1.20, 0), (1.92, 0), (1.92, 0.17), (1.20, 0.17)],
        [(2.10, 0), (2.26, 0), (2.26, 0.66), (2.10, 0.66)], [(2.10, 0.66), (2.30, 0.66), (2.52, 0.24), (2.42, 0.10)], [(2.42, 0.10), (2.52, 0.24), (2.74, 0.66), (2.94, 0.66), (2.62, 0.10)],
        [(2.78, 0), (2.94, 0), (2.94, 0.66), (2.78, 0.66)]]
    verts, faces = [], []
    for s in strokes:
        if sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(s, s[1:] + s[:1])) < 0:
            s = s[::-1]  # all wound the same way
        faces.append(tuple(range(len(verts), len(verts) + len(s))))
        verts += [(x + 0.28 * y, y) for x, y in s]
    return verts, faces


def lettering(part, shape, start, height, side, mat, off, climb):
    pts = np.array(shape[0])
    pts = (pts - pts.min(0)) * height / np.ptp(pts[:, 1])
    span = np.ptp(pts[:, 0])
    verts = []
    for u, v in pts:
        along = u if side > 0 else span - u  # read left to right from either side of the bike
        x, y, z = on_side((start[0] - along, start[1] + v + along * climb), off)
        verts.append((side * x, y, z))
    part.add(verts, shape[1], mat, skin=0.0, both=False, outward=(side, 0, 0), sharp=0.0)


def windscreen():
    part = Part("Windscreen")
    foot = resample([SPINE[-1] + (CREASE[-1] - SPINE[-1]) * t + np.array((0, 0.05, 0.10)) * math.sin(math.pi * t) for t in np.linspace(0, 1, 8)][:-1] + spline(FOOT), 25)
    top = resample(spline([spot(561, 148, 0), spot(567, 152, 0.45), spot(588, 165, 0.88), spot(614, 183, 1.15), spot(640, 200, 1.30)]), 25)
    bow = np.array((0.05, 0.06, 0.04))
    part.whole([[p + (q - p) * t + bow * (min(1.0, k / 6), 1, 1) * 4 * t * (1 - t) for k, (p, q) in enumerate(zip(foot, top))] for t in np.linspace(0, 1, 13)],
        "Screen", skin=0.0, outward=(0, 0.6, 1), sharp=80)
    # the edge trim, so the clear screen has a visible border
    part.ruled([p + np.array((0, 0.004, 0.008)) for p in top], [p + (q - p) * 0.035 + np.array((0, 0.012, 0.012)) for p, q in zip(top, foot)], "Gloss", steps=1, skin=0.0, outward=(0, 0.6, 1))
    return part


# ---------------------------------------------------------------- seat, tail, mudguard

def lofted(part, table_rows, mat, per=5, sharp=40):
    """Closed sections from rows of z, top y, bottom y, half width."""
    rings = []
    for z, top, low, half in spline(table_rows, per):
        h = top - low
        side = [(0, top), (half * 0.45, top - h * 0.01), (half * 0.82, top - h * 0.10), (half, top - h * 0.36), (half * 0.93, top - h * 0.72), (half * 0.66, low + h * 0.04), (0, low)]
        s = resample(spline(side, 5), 15)
        rings.append([(x, y, z) for x, y in s] + [(-x, y, z) for x, y in s[-2:0:-1]])
    part.tube(rings, mat, both=False, sharp=sharp)


def sections(rows):
    """Rows of photo u, top v, bottom v, half width as lofted() wants them. Top and bottom are the middle's, so x = 0."""
    out = []
    for u, top, low, half in rows:
        z, y = at(u, top, 0.0)
        out.append((z, y, at(u, low, 0.0)[1], half))
    return out


def seat():
    part = Part("Seat")  # the dip is raised 19 mm over the photo, to the published 860 mm
    lofted(part, sections([(1188, 474, 482, 0.9), (1222, 431, 510, 1.18), (1260, 426, 514, 1.22), (1320, 422, 500, 1.25), (1400, 411, 478, 1.60), (1450, 405, 455, 1.85), (1490, 386, 430, 1.55), (1508, 382, 412, 1.1)]), "SeatCover")
    lofted(part, sections([(1527, 335, 352, 0.55), (1545, 300, 345, 0.80), (1585, 280, 315, 0.95), (1650, 273, 305, 0.85), (1720, 271, 294, 0.70), (1783, 273, 282, 0.50)]), "SeatCover")
    return part


def tail():
    part = Part("Tail")
    # black centre body from under the seat to the tip
    lofted(part, sections([(1190, 500, 560, 0.95), (1240, 508, 585, 1.22), (1320, 488, 598, 1.28), (1400, 465, 568, 1.20), (1500, 388, 515, 1.10), (1540, 345, 488, 1.02), (1590, 312, 440, 0.95), (1650, 303, 414, 0.85),
        (1720, 292, 378, 0.70), (1790, 280, 312, 0.45), (1833, 278, 284, 0.15)]), "Black")
    # silver wings: a blade each side, standing off the body
    top = [spot(*p) for p in [(1327, 494, 1.42), (1380, 478, 1.58), (1440, 452, 1.80), (1480, 425, 1.80), (1500, 398, 1.68), (1520, 370, 1.52), (1540, 340, 1.35), (1590, 309, 1.12), (1700, 292, 0.85), (1785, 276, 0.52)]]
    low = [spot(*p) for p in [(1335, 499, 1.42), (1385, 501, 1.62), (1440, 485, 1.88), (1500, 460, 2.00), (1560, 442, 2.00), (1600, 415, 1.92), (1625, 385, 1.75), (1655, 345, 1.40), (1720, 318, 0.98), (1785, 283, 0.54)]]
    part.ruled(spline(top), spline(low), "Silver", steps=8, n=44, bulge=(0.10, 0, 0), outward=(1, 0, 0), sharp=60)
    # what joins the blades to the body: a web along each edge
    part.ruled(spline(low), [p * (0, 1, 1) + (min(p[0], 0.45 + 0.35 * p[0]), 0.04, 0) for p in spline(low)], "Black", steps=3, n=44)
    part.ruled(spline(top), [p * (0, 1, 1) + (min(p[0], 0.45 + 0.35 * p[0]), -0.04, 0) for p in spline(top)], "Black", steps=3, n=44)
    # the cover between the tank's lower edge and the frame's spar. The real one is about 1.35 out beside the seat's nose (top photo);
    # this game's seat rail runs 1.71 out there, so the cover goes round it and closes over the top.
    upper = [spot(*p) for p in [(868, 474, 2.00), (930, 480, 1.95), (1000, 478, 1.86), (1080, 470, 1.80), (1150, 462, 1.80), (1200, 462, 1.62), (1250, 468, 1.40), (1290, 480, 1.28)]]
    lower = [spot(*p) for p in [(868, 482, 2.36), (930, 505, 2.44), (985, 535, 2.42), (1045, 572, 2.22), (1100, 582, 1.98), (1190, 566, 1.78), (1245, 560, 1.55), (1295, 545, 1.32)]]
    part.ruled(spline(upper), spline(lower), "Black", steps=6, n=36, bulge=(0.06, 0.03, 0), outward=(1, 0.6, 0))
    part.ruled(spline(upper), [p * (0.72, 1, 1) + (0, 0.03, 0) for p in spline(upper)], "Black", steps=2, n=36, outward=(0, 1, 0))
    # tail lamp: six sided lens leaning back under the tip, in a black surround
    hexagon = [(0, 0.76), (0.40, 0.56), (0.43, 0.30), (0.33, -0.60), (0, -0.74), (-0.33, -0.60), (-0.43, 0.30), (-0.40, 0.56)]
    lean = math.radians(47)
    centre = spot(1762, 340, 0)

    def face(scale, out):
        return [tuple(centre + np.array((x * scale, y * scale * math.cos(lean) - out * math.sin(lean), -y * scale * math.sin(lean) - out * math.cos(lean)))) for x, y in hexagon]
    part.tube([face(0.80, -0.55), face(0.88, -0.12), face(0.86, 0.0), face(0.76, 0.03)], "Black", both=False, sharp=30)
    part.tube([face(0.74, -0.02), face(0.72, 0.05), face(0.62, 0.08)], "TailLens", both=False, sharp=25)
    # plate hanger, plate bracket, reflector and rear markers
    hanger = [(*at(u, v, 0), w, h) for u, v, w, h in [(1640, 408, .34, .16), (1720, 425, .32, .15), (1800, 454, .36, .12), (1880, 467, .44, .10), (1945, 473, .46, .06)]]
    part.tube([[(x * w, y + dy * h, z) for x, dy in [(-1, -1), (-1, .4), (-.5, 1), (.5, 1), (1, .4), (1, -1)]] for z, y, w, h in hanger], "Black", both=False, sharp=30)
    (z0, y0), (z1, y1) = at(1868, 470, 0), at(1935, 645, 0)
    part.tube([[(x, y0, z0 + 0.06), (x, y1, z1 + 0.03), (x, y1, z1 - 0.03), (x, y0, z0 - 0.06)] for x in (-.58, .58)], "Black", both=False)
    red = spot(1893, 545, 0)
    part.rod(red, red - (0, 0, 0.16), 0.20, 0.18, "TailLens", both=False, seg=20)
    end = spot(1700, 437, 1.62)
    part.rod(spot(1690, 420, 0.25), end, 0.10, 0.07, "Black")
    part.ball(tuple(end), (0.38, 0.14, 0.18), "Marker")
    return part


def mudguard():
    part = Part("Mudguard")
    ax, ay, az = FRONT_AXLE
    rows = []
    for a in np.linspace(math.radians(26), math.radians(-50), 22):  # tip and curve: side photo; the real one runs on to -63, where this game's radiator is
        f = (math.degrees(a) + 50) / 76
        nose = min(1.0, (1 - f) * 5 + 0.25)
        row = []
        for x, drop in [(0, 0), (.25, .012), (.46, .06), (.59, .16), (.66, .34), (.67, .52)]:
            r = 3.0 + 0.20 - drop * (0.15 + 0.85 * nose)  # the narrow tip has to clear the crown of the tyre
            row.append((x * (0.55 + 0.45 * nose) if f > 0.8 else x, ay + r * math.cos(a), az + r * math.sin(a)))
        rows.append(row)
    part.whole(rows, "Carbon", outward=(0, 1, 0), sharp=60)
    # guard running down ahead of each fork leg
    leg = [at(u, v, 1.0) for u, v in [(385, 690), (357, 750), (334, 830), (316, 890), (306, 915)]]
    rows = []
    for z, y in spline(leg, 4):
        taper = 0.75 + 0.25 * min(1.0, max(0.0, (y - 1.3) / 1.2))
        rows.append([(0.71, y, z - 0.28), (0.74, y + 0.02, z + 0.02), (0.88, y + 0.04, z + 0.20 * taper), (1.12, y + 0.03, z + 0.22 * taper), (1.34, y, z + 0.04), (1.42, y - 0.03, z - 0.28 * taper)])
    part.grid(rows, "Carbon", outward=(0.6, 0, 1), sharp=50)
    for u, v in [(327, 811), (317, 857)]:  # bolts through the guard into the fork leg
        z, y = at(u, v, 1.45)
        part.rod((1.12, y, z - 0.02), (1.43, y, z - 0.02), 0.075, 0.065, "Steel", seg=10)
    return part


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats = materials()
    cowls = bpy.data.objects.new("Fairing", None)
    bpy.context.collection.objects.link(cowls)
    total = 0
    for part, parent in [(fairing(), cowls), (windscreen(), cowls), (seat(), None), (tail(), None), (mudguard(), None)]:
        obj = part.build(mats, parent)
        tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
        total += tris
        print("%-12s %6d triangles" % (obj.name, tris))
    print("total %d triangles" % total)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(OUT), export_format="GLB", export_yup=True, export_apply=True)
    print("wrote", OUT)


main()
