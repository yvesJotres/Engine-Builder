"""Author assets/models/yamaha_yzf_r1m/bodywork.glb: the 2015 YZF-R1M tank, fairing, seat, tail and front mudguard.

    blender -b --factory-startup -P tools/diagnostics/build_yamaha_yzf_r1m_bodywork.py

Coordinates while modelling are the game's own for this preset: X across (+X is the rider's left), Y up, Z forward, one
unit = 10 cm, ground at y = -2. On export the origin moves to the front axle, which is where the game places the scene.

Side outlines are traced from Yamaha's side photo of an R1M, scaled by the published 1405 mm wheelbase; c1() and c2() turn
pixels of two 2.5x crops of it into (z, y). Widths come from the front photo, widened from the forks back to clear this
game's frame, which is wider than the real one. Sources, estimates and gaps: docs/r1m_bodywork_references.md
"""
import math
from pathlib import Path

import bpy  # first: run as a plain Python module, bpy is what provides bmesh and mathutils
import bmesh
import numpy as np
from mathutils import Vector
from mathutils.geometry import delaunay_2d_cdt

OUT = Path(__file__).resolve().parents[2] / "assets" / "models" / "yamaha_yzf_r1m" / "bodywork.glb"
FRONT_AXLE = (0.0, 0.999, 5.952)
GRID = 0.17  # spacing of the points inside a panel
SKIN = 0.045  # panel thickness: 4.5 mm, thicker than the real 2 to 3 mm so the edges read on screen


# ---------------------------------------------------------------- tracing

def c1(x, y):  # crop at (180, 170) of the side photo
    return (7.566 - x / 125.5, 9.85 - y / 129.4)


def c2(x, y):  # crop at (660, 220)
    return (-1.996 - x / 125.5, 8.88 - y / 129.4)


def table(rows, at):
    keys = [r[0] for r in rows]
    return float(np.interp(at, keys, [r[1] for r in rows]))


# Half width of the fairing. Front photo ahead of the forks; from there back the frame spars (2.79) and mount bolts (2.81) set it.
WIDTH = [(-3.0, 2.86), (-1.0, 2.90), (1.0, 2.93), (2.0, 2.93), (2.5, 2.87), (3.0, 2.74), (3.5, 2.58), (4.0, 2.44), (4.5, 2.32), (5.0, 2.2),
    (5.5, 2.07), (6.0, 1.88), (6.5, 1.6), (6.8, 1.38), (7.0, 1.18), (7.15, 1.0), (7.3, 0.82)]
TUCK = [(-0.8, 0.95), (0.0, 0.62), (1.0, 0.42), (1.75, 0.22), (2.5, 0.0), (9.0, 0.0)]  # how far the belly pulls in


def width(z, y):
    lean = 0.30 * max(y - 5.2, 0.0) ** 2
    return table(WIDTH, z) - table(TUCK, y) - lean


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
            self.meshes.append(([(-x, y, z) for x, y, z in verts], [tuple(reversed(f)) for f in faces], mat, skin,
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
        "Aluminium": ((0.74, 0.75, 0.77), 0.32, 0.5, 0, 1), "Black": ((0.018, 0.018, 0.020), 0.55, 0, 0, 1),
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

# Upper cowl curves, bottom to top. SPINE runs up the centre, CREASE parts the carbon middle from the silver flank and then
# follows the foot of the screen, BROW is the flank's outer edge.
SPINE = [(0, 5.72, 7.12), (0, 6.12, 6.90), (0, 6.62, 6.55), (0, 7.24, 6.02), (0, 7.70, 5.52)]
CREASE = [(0.90, 5.99, 6.99), (0.97, 6.32, 6.72), (1.05, 6.78, 6.33), (1.12, 7.32, 5.78), (1.13, 7.74, 5.26)]
FOOT = [CREASE[-1], (1.20, 7.93, 4.72), (1.24, 8.05, 4.0), (1.24, 8.13, 3.16)]
BROW = [(1.76, 6.02, 6.32), (1.80, 6.45, 6.16), (1.80, 6.90, 5.92), (1.72, 7.42, 5.36), (1.63, 7.70, 4.84), (1.52, 7.90, 4.1), (1.40, 8.04, 3.14)]

SIDE = [c1(*p) for p in [(42, 612), (60, 630), (215, 655), (330, 640), (430, 624), (560, 607), (655, 603), (640, 619), (560, 634), (508, 648), (490, 672),
    (484, 705), (492, 745), (524, 795), (562, 855), (600, 916), (535, 936), (470, 950), (430, 915), (400, 888), (360, 832), (320, 787), (285, 760),
    (250, 740), (200, 718), (150, 702), (100, 688), (62, 674), (46, 648)]]
LOWER = [c1(*p) for p in [(472, 956), (538, 942), (602, 922), (630, 955), (665, 984), (725, 1006), (790, 1024)]] + [(1.20, 1.55), (1.16, 0.9), (1.12, 0.3),
    (0.95, -0.02), (0.3, -0.10), (-0.9, -0.10), (-1.9, -0.06), (-1.6, -0.50), (0.3, -0.62)] + \
    [c1(*p) for p in [(766, 1346), (755, 1358), (690, 1352), (612, 1345), (605, 1270), (600, 1200), (585, 1120), (560, 1070), (535, 1035), (505, 995)]]
STRIP = [c1(*p) for p in [(62, 584), (78, 548), (150, 538), (300, 540), (450, 552), (588, 566), (650, 597), (560, 602), (430, 618), (330, 634), (215, 649),
    (120, 636), (60, 623)]]
WING = [c1(*p) for p in [(556, 642), (600, 630), (642, 622), (690, 646), (740, 668), (870, 693), (960, 712), (1028, 731), (1034, 750), (1000, 778), (962, 814),
    (922, 834), (890, 880), (824, 912), (790, 914), (742, 898), (700, 830), (650, 746), (600, 684)]]
COVER = [c1(*p) for p in [(604, 545), (650, 530), (700, 519), (735, 490), (765, 477), (860, 512), (960, 546), (1080, 600), (1198, 660), (1214, 690), (1112, 672),
    (1104, 704), (1070, 744), (1036, 734), (960, 709), (870, 688), (740, 662), (690, 640), (655, 612), (655, 597), (628, 578)]]
STRIPE = [c1(*p) for p in [(170, 667), (250, 698), (335, 724), (410, 712), (483, 698), (486, 733), (410, 750), (322, 770), (262, 735)]]
STRIPE_REAR = [c1(*p) for p in [(622, 690), (690, 678), (760, 675), (828, 690), (740, 705), (645, 719)]]
PINLINE = [c1(*p) for p in [(322, 773), (410, 753), (486, 737), (487, 744), (410, 760), (328, 781)]]


def inner_wing(zy, off=0.0):
    x, y, z = on_side(zy, off)
    return (x - 0.10, y, z)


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
    lines = [[p + (q - p) * t + np.array((0.10, 0.06, 0.06)) * math.sin(math.pi * t) for p, q in zip(inner, outer)] for t in np.linspace(0, 1, 11)]
    part.grid(lines, "Silver", outward=(1, 0.5, 1))
    lift = np.array((0.006, 0.010, 0.014))
    flank = np.array(lines)  # [across from the crease, along from the nose]

    def on_flank(st, off=0.0):  # st: distance along from the nose, and across from the crease, in the flank's own rough lengths
        i, j = np.clip(st[1] / 0.8, 0, 1) * 10, np.clip(st[0] / 4.6, 0, 1) * 48
        i0, j0 = min(int(i), 9), min(int(j), 47)
        fi, fj = i - i0, j - j0
        p = (flank[i0, j0] * (1 - fj) + flank[i0, j0 + 1] * fj) * (1 - fi) + (flank[i0 + 1, j0] * (1 - fj) + flank[i0 + 1, j0 + 1] * fj) * fi
        return p + lift * (1 + off)
    # a stripe down beside the crease that hooks outward at the bottom, on a black shadow line
    part.panel([(1.95, 0.07), (0.10, 0.05), (0.13, 0.60), (0.34, 0.34), (0.62, 0.24)], "Blue", off=1.0, roll=0.0, surface=on_flank, skin=0.0, grid=0.07)
    part.panel([(2.05, 0.03), (0.06, 0.00), (0.06, 0.06), (1.95, 0.09)], "Gloss", off=0.0, roll=0.0, surface=on_flank, skin=0.0, grid=0.07)

    # the black inner panel between the brow and the carbon strip, open behind for the bars
    top = spline(BROW[:5])
    bottom = [np.array(on_side(c1(*p), -0.02)) for p in [(150, 540), (220, 540), (300, 541), (400, 548), (500, 557), (585, 566)]]
    part.ruled([np.array((1.70, 5.80, 6.38))] + top, bottom, "Black", steps=6, n=22, outward=(1, 0, 0))

    part.panel(STRIP, "Carbon", off=0.01, roll=0.02, grid=0.11)
    part.panel(SIDE, "Silver", off=0.06, grid=0.13)
    part.panel(LOWER, "Carbon", off=0.02)
    part.panel(WING, "Silver", off=0.0)
    part.panel(COVER, "Black", off=0.03)
    for shape, colour, off in [(STRIPE, "Blue", 0.072), (PINLINE, "Gloss", 0.074), (STRIPE_REAR, "Blue", 0.014)]:
        part.panel(shape, colour, off=off, roll=0.0, skin=0.0)
    # the cross-layered opening: a dark wall set inside, seen between the outer panel and the wing
    wall = [c1(*p) for p in [(470, 640), (560, 632), (640, 625), (670, 760), (720, 850), (760, 925), (690, 985), (600, 930), (540, 860), (470, 760)]]
    part.panel(wall, "Duct", off=-0.04, surface=inner_wing, grid=0.25)
    # and the lips that turn in to it
    for edge, off, mat in [([(655, 603), (560, 634), (508, 648), (490, 672), (484, 705), (492, 745), (524, 795), (562, 855), (600, 916)], 0.02, "Silver"),
            ([(556, 642), (600, 684), (650, 746), (700, 830), (742, 898)], -0.04, "Black")]:
        a = [np.array(on_side(c1(*p), off)) for p in edge]
        part.ruled(a, [p + np.array((-0.34, 0, 0.10 if mat == "Black" else -0.10)) for p in a], mat, steps=2, n=16)
    for spot in [(630, 562), (1026, 682), (780, 1062)]:  # fasteners seen in the side photo
        x, y, z = on_side(c1(*spot), 0.03)
        part.rod((x - 0.03, y, z), (x + 0.025, y, z), 0.075, 0.065, "Steel")

    # the centre air intake: a six sided mouth with a gloss rim and a dark throat
    mouth = [(0.0, 5.70), (0.86, 5.96), (0.88, 5.72), (0.68, 5.22), (0.0, 5.14), (-0.68, 5.22), (-0.88, 5.72), (-0.86, 5.96)]

    def ring(scale, z, drop=0.0):
        pts = []
        for i, p in enumerate(mouth):
            q = mouth[(i + 1) % 8]
            for k in range(4):
                x, y = p[0] + (q[0] - p[0]) * k / 4, p[1] + (q[1] - p[1]) * k / 4
                pts.append((x * scale, 5.56 + (y - 5.56) * scale + drop, z - abs(x) * 0.16 - (5.9 - y) * 0.10))
        return pts
    part.tube([ring(1.0, 5.6), ring(1.0, 6.6), ring(1.0, 7.06), ring(0.97, 7.11), ring(0.90, 7.08)], "Gloss", caps=False, both=False)
    part.tube([ring(0.90, 7.08), ring(0.82, 6.7), ring(0.72, 5.9), ring(0.62, 5.0)], "Duct", both=False)
    # the undersides either side of it, carrying the headlights
    inner = [(0.80, 5.42, 6.92), (0.76, 5.20, 6.60), (0.74, 5.12, 6.0), (0.74, 5.07, 5.5), (0.80, 5.00, 5.1)]
    outer = [np.array(on_side(c1(*p), -0.02)) for p in [(62, 672), (100, 686), (150, 700), (250, 738), (320, 785), (360, 830)]]
    part.ruled(spline(inner), outer, "Black", steps=6, n=20, bulge=(0, 0.14, -0.04), outward=(0, -1, 0.3))
    part.rod((1.17, 4.99, 6.35), (1.17, 4.93, 6.62), 0.33, 0.31, "Gloss", seg=20)
    part.ball((1.17, 4.93, 6.60), (0.27, 0.27, 0.17), "Lens")
    # position lights: a thin line under each brow
    part.ruled([np.array(on_side(c1(*p), 0.03)) for p in [(66, 590), (100, 566)]], [np.array(on_side(c1(*p), 0.03)) for p in [(69, 583), (102, 560)]], "Lens", steps=1, n=6, skin=0.0, outward=(0.5, 0, 1))

    # mirrors: arm off the cowl, six sided pod, glass to the rear and the marker let into the front
    part.tube([[(x + dx * s, y + dy * s, z + dz * s) for dx, dy, dz in [(0, .10, 0), (0, .05, .22), (0, -.06, .22), (0, -.10, 0), (0, -.06, -.22), (0, .05, -.22)]]
        for x, y, z, s in [(1.08, 7.62, 5.50, 1.25), (1.45, 7.74, 5.60, 0.95), (1.95, 7.90, 5.72, 0.75), (2.45, 8.04, 5.80, 0.85)]], "Black", sharp=30)
    pod = [(2.35, 7.98, 5.86, 0.42), (2.60, 8.04, 5.90, 0.85), (2.95, 8.12, 5.86, 1.05), (3.28, 8.14, 5.72, 0.92), (3.44, 8.13, 5.60, 0.45)]
    shape = [(0, .36, -.16), (0, .33, .08), (0, .12, .30), (0, -.14, .28), (0, -.34, .04), (0, -.36, -.16)]
    part.tube([[(x, y + dy * s, z + dz * s) for _, dy, dz in shape] for x, y, z, s in pod], "Black", sharp=30)
    part.tube([[(x, y + dy * s * 0.85, z - 0.16 * s + dz) for dy, dz in [(.36, -.012), (.36, .01), (-.36, .01), (-.36, -.012)]] for x, y, z, s in pod[1:4]], "Glass")
    part.tube([[(x, y + dy, z + dz) for dy, dz in [(.07, .27), (.03, .325), (-.09, .325), (-.13, .27)]] for x, y, z in [(2.72, 8.08, 5.90), (3.0, 8.13, 5.86), (3.2, 8.14, 5.74)]], "Lens")

    # model name on the side panel and maker's name on the carbon strip, one a side so both read the right way round
    for side in (1, -1):
        lettering(part, r1m_logo(), c1(330, 806), 0.30, side, "Gloss", 0.075, 0.10)
        lettering(part, text_shape("YAMAHA"), c1(236, 612), 0.27, side, "White", 0.03, 0.12)
    return part


def text_shape(text):
    curve = bpy.data.curves.new("Text", "FONT")
    curve.body, curve.resolution_u, curve.offset = text, 3, 0.03
    obj = bpy.data.objects.new("Text", curve)
    bpy.context.collection.objects.link(obj)
    mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    out = [tuple(v.co[:2]) for v in mesh.vertices], [tuple(p.vertices) for p in mesh.polygons]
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


def lettering(part, shape, at, height, side, mat, off, climb):
    pts = np.array(shape[0])
    pts = (pts - pts.min(0)) * height / np.ptp(pts[:, 1])
    span = np.ptp(pts[:, 0])
    verts = []
    for u, v in pts:
        along = u if side > 0 else span - u  # read left to right from either side of the bike
        x, y, z = on_side((at[0] - along, at[1] + v + along * climb), off)
        verts.append((side * x, y, z))
    part.add(verts, shape[1], mat, skin=0.0, both=False, outward=(side, 0, 0), sharp=0.0)


def windscreen():
    part = Part("Windscreen")
    foot = resample(spline([(0, 7.70, 5.50), (0.45, 7.72, 5.45), (0.85, 7.74, 5.34), (1.10, 7.77, 5.20)] + FOOT[1:]), 25)
    top = resample(spline([(0, 9.50, 3.52), (0.35, 9.48, 3.46), (0.68, 9.36, 3.28), (0.92, 9.10, 3.06), (1.08, 8.65, 3.04), (1.22, 8.16, 3.14)]), 25)
    bow = np.array((0.05, 0.20, 0.10))
    part.whole([[p + (q - p) * t + bow * (min(1.0, k / 6), 1, 1) * 4 * t * (1 - t) for k, (p, q) in enumerate(zip(foot, top))] for t in np.linspace(0, 1, 13)],
        "Screen", skin=0.0, outward=(0, 0.6, 1), sharp=80)
    # the edge trim, so the clear screen has a visible border
    part.ruled([p + np.array((0, 0.004, 0.008)) for p in top], [p + (q - p) * 0.035 + np.array((0, 0.012, 0.012)) for p, q in zip(top, foot)], "Gloss", steps=1, skin=0.0, outward=(0, 0.6, 1))
    return part


# ---------------------------------------------------------------- tank, seat, tail, mudguard

# z, crown y, shoulder x y, waist x y, lower edge x y. The side photo gives the crown and lower edge; widths are estimates.
TANK = [(2.52, 6.42, 0.80, 6.30, 0.92, 6.16, 1.02, 6.04), (2.30, 6.88, 1.12, 6.62, 1.32, 6.36, 1.42, 6.03), (1.90, 7.20, 1.42, 6.86, 1.66, 6.45, 1.72, 5.98),
    (1.2, 7.50, 1.62, 7.04, 1.86, 6.52, 1.86, 5.88), (0.4, 7.64, 1.70, 7.10, 1.84, 6.50, 1.80, 5.68), (-0.4, 7.58, 1.58, 7.04, 1.46, 6.44, 1.62, 5.68),
    (-1.1, 7.34, 1.34, 6.88, 1.08, 6.36, 1.46, 5.76), (-1.8, 7.00, 1.10, 6.66, 0.92, 6.28, 1.32, 5.86), (-2.5, 6.66, 0.92, 6.46, 0.86, 6.20, 1.14, 5.95), (-2.9, 6.44, 0.78, 6.32, 0.80, 6.16, 0.98, 6.00)]


def tank_rows():
    rows = []
    for z, crown, sx, sy, wx, wy, bx, by in spline(TANK, 5):
        half = [(0, crown), (sx * 0.36, crown - 0.02), (sx * 0.74, crown - (crown - sy) * 0.28), (sx, sy), ((sx + wx) / 2, (sy + wy) / 2), (wx, wy), (bx, by)]
        rows.append([(x, y, z) for x, y in resample(spline(half, 6), 25)])
    return rows


def tank():
    part = Part("TankShell")
    rows = tank_rows()
    part.whole(rows, "Aluminium", outward=(0, 1, 0), sharp=60)
    for row, sign in [(rows[0], 1), (rows[-1], -1)]:  # close the nose and the tail of the shell
        part.ruled(row, [(0, p[1], p[2] + sign * 0.06) for p in row], "Aluminium", steps=3, skin=0.0, outward=(0, 0, sign))
    # knurled cover between the tank and the frame cover
    edge = [r[-1] for r in rows]
    low = [np.array(on_side(c1(*p), 0.0)) for p in [(640, 536), (700, 524), (765, 482), (860, 516), (960, 550), (1080, 603), (1200, 664), (1290, 668)]]
    part.ruled([np.array(p) + np.array((-0.05, 0.03, 0)) for p in edge], low, "Black", steps=6, n=30, bulge=(0.10, 0.10, 0), outward=(1, 0.6, 0))
    # louvres at the front of the shoulder, five a side
    for i in range(5):
        k = min(range(len(rows)), key=lambda j: abs(rows[j][0][2] - 1.55)) + 2 * i
        slot = []
        for m, slant in [(8, 0), (9, 1), (10, 2), (11, 3)]:  # follows the shoulder, leaning forward as it drops
            slot.append(np.array(rows[max(0, k - slant)][m]))
        side = np.array((0.014, 0.022, 0))
        part.grid([[p + side + (0, 0, 0.045) for p in slot], [p + side - (0, 0, 0.045) for p in slot]], "Duct", skin=0.0, outward=(1, 1, 0))
    # filler cap: ring, lid, hinge and six bolts
    y, z = 7.58, 0.62
    tilt = np.array((0, 1.0, 0.12)) / math.hypot(1.0, 0.12)
    base = np.array((0, y, z))
    part.rod(base, base + tilt * 0.10, 0.40, 0.38, "Black", both=False, seg=32)
    part.rod(base + tilt * 0.08, base + tilt * 0.14, 0.27, 0.25, "Steel", both=False, seg=32)
    for i in range(6):
        a = math.tau * i / 6
        p = base + np.array((0.325 * math.cos(a), -0.039 * math.sin(a), 0.325 * math.sin(a)))
        part.rod(p + tilt * 0.09, p + tilt * 0.12, 0.030, 0.026, "Steel", both=False, seg=8)
    return part


def lofted(part, table_rows, mat, per=5, sharp=40):
    """Closed sections from rows of z, top y, bottom y, half width."""
    rings = []
    for z, top, low, half in spline(table_rows, per):
        h = top - low
        side = [(0, top), (half * 0.45, top - h * 0.01), (half * 0.82, top - h * 0.10), (half, top - h * 0.36), (half * 0.93, top - h * 0.72), (half * 0.66, low + h * 0.04), (0, low)]
        s = resample(spline(side, 5), 15)
        rings.append([(x, y, z) for x, y in s] + [(-x, y, z) for x, y in s[-2:0:-1]])
    part.tube(rings, mat, both=False, sharp=sharp)


def seat():
    part = Part("Seat")
    # rider: 860 mm at its lowest, climbing to the pillion step
    lofted(part, [(-2.62, 6.64, 6.10, 0.72), (-3.0, 6.62, 6.08, 0.98), (-3.6, 6.60, 6.08, 1.30), (-4.4, 6.62, 6.12, 1.50), (-5.1, 6.72, 6.22, 1.46), (-5.6, 6.94, 6.38, 1.32),
        (-6.0, 7.24, 6.62, 1.16), (-6.25, 7.38, 6.86, 1.02)], "SeatCover")
    lofted(part, [(-6.55, 7.46, 7.14, 0.62), (-6.8, 7.60, 7.18, 0.80), (-7.6, 7.74, 7.34, 0.82), (-8.5, 7.90, 7.52, 0.72), (-9.2, 7.99, 7.68, 0.52), (-9.4, 7.98, 7.76, 0.36)], "SeatCover")
    return part


def tail():
    part = Part("Tail")
    # black centre body from under the seat to the lamp
    lofted(part, [(-2.7, 6.16, 5.55, 0.95), (-3.6, 6.16, 5.10, 1.12), (-4.8, 6.24, 5.05, 1.12), (-6.0, 6.70, 5.35, 1.02), (-7.2, 7.22, 5.80, 0.90), (-8.4, 7.50, 6.24, 0.76), (-9.2, 7.70, 6.62, 0.62)], "Black")
    # silver wings: a free standing blade each side, open to the air inside
    top = [(1.50, 5.72, -5.20), (1.62, 5.98, -5.9), (1.60, 6.32, -6.7), (1.40, 6.80, -7.4), (1.08, 7.30, -7.85), (0.90, 7.58, -8.8), (0.74, 7.80, -9.6), (0.60, 7.93, -10.15)]
    low = [(1.50, 5.60, -5.18), (1.62, 5.58, -5.9), (1.62, 5.72, -6.7), (1.54, 5.98, -7.5), (1.36, 6.32, -8.25), (1.14, 6.72, -8.85), (0.92, 7.24, -9.25), (0.62, 7.84, -10.10)]
    part.ruled(spline(top), spline(low), "Silver", steps=8, n=44, bulge=(0.26, 0, 0), outward=(1, 0, 0), sharp=60)
    # seat side cover: the black band joining the wing to the seat
    part.ruled(spline([(1.05, 6.20, -3.0), (1.36, 6.26, -4.0), (1.42, 6.32, -5.0), (1.24, 6.62, -5.9), (1.0, 7.10, -6.7), (0.86, 7.34, -7.6)]),
        spline([(1.05, 5.72, -3.0), (1.30, 5.60, -4.0), (1.46, 5.64, -5.2), (1.54, 5.95, -6.0), (1.50, 6.34, -6.8), (1.10, 7.10, -7.7)]), "Black", steps=5, n=30, bulge=(0.06, 0, 0), outward=(1, 0, 0))
    # tail lamp: long six sided lens leaning back, in a black surround
    hexagon = [(0, 0.76), (0.40, 0.56), (0.43, 0.30), (0.33, -0.60), (0, -0.74), (-0.33, -0.60), (-0.43, 0.30), (-0.40, 0.56)]
    lean = math.radians(38)
    centre = np.array((0, 7.20, -9.62))

    def face(scale, out):
        return [tuple(centre + np.array((x * scale, y * scale * math.cos(lean) + out * math.sin(lean) * -1, -y * scale * math.sin(lean) - out * math.cos(lean)))) for x, y in hexagon]
    part.tube([face(1.12, -0.75), face(1.22, -0.2), face(1.20, 0.0), face(1.05, 0.03)], "Black", both=False, sharp=30)
    part.tube([face(1.03, -0.02), face(1.0, 0.06), face(0.86, 0.10)], "TailLens", both=False, sharp=25)
    # plate hanger, plate bracket and rear markers
    part.tube([[(x * w, y + dy * h, z) for x, dy in [(-1, -1), (-1, .4), (-.5, 1), (.5, 1), (1, .4), (1, -1)]] for z, y, w, h in
        [(-8.6, 6.42, .34, .16), (-9.4, 6.36, .32, .15), (-10.2, 6.18, .36, .12), (-10.9, 6.02, .44, .09), (-11.55, 5.92, .46, .07)]], "Black", both=False, sharp=30)
    part.tube([[(x, y, z) for x in (-hw, hw) for y, z in ([(y0, z0), (y1, z1)] if x < 0 else [(y1, z1), (y0, z0)])] for hw, y0, z0, y1, z1 in
        [(.58, 5.92, -11.18, 4.85, -11.55), (.58, 5.90, -11.24, 4.83, -11.61)]], "Black", both=False)
    part.rod((0, 5.70, -11.40), (0, 5.70, -11.52), 0.20, 0.18, "TailLens", both=False, seg=20)
    part.rod((0.30, 6.34, -9.3), (1.02, 6.32, -9.42), 0.10, 0.07, "Black")
    part.ball((1.38, 6.32, -9.45), (0.40, 0.13, 0.15), "Marker")
    return part


def mudguard():
    part = Part("FrontFender")
    ax, ay, az = FRONT_AXLE
    rows = []
    for a in np.linspace(math.radians(62), math.radians(-34), 22):  # from ahead of the tyre's top back to the forks
        f = (math.degrees(a) + 34) / 96
        nose = min(1.0, (1 - f) * 5 + 0.25)
        row = []
        for x, drop in [(0, 0), (.25, .012), (.48, .06), (.64, .16), (.74, .34), (.76, .52)]:
            r = 3.0 + 0.20 - drop * (0.15 + 0.85 * nose)  # the narrow tip has to clear the crown of the tyre
            row.append((x * (0.55 + 0.45 * nose) if f > 0.8 else x, ay + r * math.cos(a), az + r * math.sin(a)))
        rows.append(row)
    part.grid(rows, "Carbon", outward=(0, 1, 0), sharp=60)
    # guard running down ahead of each fork leg
    leg = [(4.02, 5.12), (3.4, 5.42), (2.7, 5.76), (2.0, 6.08), (1.5, 6.30)]
    rows = []
    for y, z in spline(leg, 4):
        taper = 0.75 + 0.25 * min(1.0, (y - 1.3) / 1.2)
        rows.append([(0.77, y, z - 0.28), (0.79, y + 0.02, z + 0.02), (0.90, y + 0.04, z + 0.20 * taper), (1.14, y + 0.03, z + 0.22 * taper), (1.40, y, z + 0.04), (1.50, y - 0.03, z - 0.28 * taper)])
    part.grid(rows, "Carbon", outward=(0.6, 0, 1), sharp=50)
    for y, z in [(3.3, 5.47), (2.0, 6.08)]:  # bolts through the guard into the fork leg
        part.rod((1.12, y, z - 0.02), (1.51, y, z - 0.10), 0.045, 0.045, "Steel", seg=10)
    return part


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats = materials()
    cowls = bpy.data.objects.new("Fairing", None)  # what the game's Fairing switch hides
    bpy.context.collection.objects.link(cowls)
    total = 0
    for part, parent in [(fairing(), cowls), (windscreen(), cowls), (tank(), None), (seat(), None), (tail(), None), (mudguard(), None)]:
        obj = part.build(mats, parent)
        tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
        total += tris
        print("%-12s %6d triangles" % (obj.name, tris))
    print("total %d triangles" % total)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(OUT), export_format="GLB", export_yup=True, export_apply=True)
    print("wrote", OUT)


main()
