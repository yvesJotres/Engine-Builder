"""Lay the model's side view over a real side photo, matched on two points (needs Pillow).

  python tools/diagnostics/overlay_reference.py PHOTO PRESET X1 Y1 X2 Y2 [--pivot] [--swingarm] [--top] [--frame [--axles]] [--view front|rear] [--out FILE]

X1 Y1 is the REAR AXLE in the photo's pixels. X2 Y2 is the FRONT AXLE, or with --pivot the SWINGARM PIVOT.
--swingarm draws only the swingarm and axle parts (for a photo of a loose arm); combine it with --pivot for a loose arm.
--frame draws the frame alone, for a bare-frame photo: X1 Y1 is the SWINGARM PIVOT, X2 Y2 the STEERING HEAD.
--axles (with --frame) matches on the two axles instead, for a photo of the whole bike.
--view front|rear (with --frame) looks along the bike instead of from the side; the same two points apply.
--top is a view from above (single-sided arm): X1 Y1 is the arm's HUB CENTRE instead of the rear axle.
The match is only as good as the photo: a perspective or three-quarter shot cannot line up everywhere.
Godot comes from the GODOT environment variable.
"""
import argparse, math, os, subprocess, sys, tempfile
from PIL import Image

ap = argparse.ArgumentParser()
ap.add_argument("photo")
ap.add_argument("preset")
ap.add_argument("points", type=float, nargs=4)
ap.add_argument("--pivot", action="store_true")
ap.add_argument("--swingarm", action="store_true")
ap.add_argument("--top", action="store_true")
ap.add_argument("--frame", action="store_true")
ap.add_argument("--axles", action="store_true")
ap.add_argument("--view", choices=["front", "rear"])
ap.add_argument("--out")
a = ap.parse_args()
far = "front" if a.axles else "head" if a.frame else "pivot" if a.pivot else "front"
x1, y1, x2, y2 = a.points
if (x1, y1) == (x2, y2):
    sys.exit("the two points must differ")
godot = os.environ.get("GODOT", r"D:\Program Files (x86)\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe")
project = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
render = os.path.join(tempfile.gettempdir(), "overlay_render.png")
cmd = [godot, "--path", project, "-s", "res://tools/diagnostics/overlay_reference.gd", "--", a.preset, render,
       a.view or ("right" if x2 > x1 else "left"), far] + [f for f in ("swingarm", "top", "frame") if getattr(a, f)]
log = subprocess.run(cmd, capture_output=True, text=True, timeout=300, stdin=subprocess.DEVNULL).stdout
anchors = {l.split()[1]: complex(float(l.split()[2]), float(l.split()[3])) for l in log.splitlines() if l.startswith("ANCHOR")}
if len(anchors) < 3 or (a.top and "hub" not in anchors):
    sys.exit("the render failed:\n" + log)
m1, m2 = anchors["hub" if a.top else "pivot" if a.frame and not a.axles else "rear"], anchors[far]
p1, p2 = complex(x1, y1), complex(x2, y2)
# photo = k * render + c, as complex numbers: scale and rotation in k, shift in c (the inverse map PIL wants)
k = (p2 - p1) / (m2 - m1)
c = p1 - k * m1
model = Image.open(render).convert("RGB")
photo = Image.open(a.photo).convert("RGB").transform(
    model.size, Image.AFFINE, (k.real, -k.imag, c.real, k.imag, k.real, c.imag), Image.BICUBIC, fillcolor=(255, 255, 255))
out = a.out or os.path.splitext(a.photo)[0] + "_overlay_" + a.preset + ".png"
Image.blend(photo, model, 0.5).save(out)
print("%s  (photo tilt against the model: %.1f deg)" % (out, math.degrees(math.atan2(k.imag, k.real))))
