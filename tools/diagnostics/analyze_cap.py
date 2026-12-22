#!/usr/bin/env python3
# t_18495fab: analyze an A56 screencap for the phone-branch refusal toast + lit STARTER pad.
# Expectations from t_80a0f8c9 @ canvas 1671x771 logical = 2340x1080 physical, scale 1.4004:
#   ignition refusal plate 474x45 logical, clutch refusal 536x45, both y64, font 24, KILL ring #d9433a, KILL_TEXT #ff8d85
import sys, json
from PIL import Image

KILL = (217, 67, 58)
KILL_TEXT = (255, 141, 133)
SCALE = 1.4004
PAD_LOGICAL_CLOSED = (344, 371, 150, 110)  # STARTER, panel closed


def close(px, c, tol):
    return all(abs(px[i] - c[i]) <= tol for i in range(3))


def bbox(img, color, tol, y0=0, y1=None, x0=0, x1=None):
    W, H = img.size
    y1 = H if y1 is None else y1
    x1 = W if x1 is None else x1
    px = img.load()
    minx, miny, maxx, maxy, n = 10**9, 10**9, -1, -1, 0
    for y in range(y0, y1, 1):
        for x in range(x0, x1, 2):
            if close(px[x, y][:3], color, tol):
                n += 1
                minx = min(minx, x); maxx = max(maxx, x)
                miny = min(miny, y); maxy = max(maxy, y)
    if n == 0:
        return None
    return (minx, miny, maxx - minx + 1, maxy - miny + 1, n)


def pad_cyan_frac(img):
    x, y, w, h = PAD_LOGICAL_CLOSED
    x0, y0 = int(x * SCALE), int(y * SCALE)
    x1, y1 = int((x + w) * SCALE), int((y + h) * SCALE)
    px = img.load()
    lit = tot = 0
    for yy in range(y0, y1, 3):
        for xx in range(x0, x1, 3):
            p = px[xx, yy]
            tot += 1
            if p[1] > 140 and p[2] > 140 and p[0] < 140:
                lit += 1
    return lit / max(tot, 1)


def black_blob(img, x0, x1, y1):
    px = img.load()
    minx, miny, maxx, maxy, n = 10**9, 10**9, -1, -1, 0
    for y in range(0, y1):
        for x in range(x0, x1):
            if all(c < 12 for c in px[x, y][:3]):
                n += 1
                minx = min(minx, x); maxx = max(maxx, x)
                miny = min(miny, y); maxy = max(maxy, y)
    if n < 200:
        return None
    return (minx, miny, maxx - minx + 1, maxy - miny + 1, n)


def main(path):
    img = Image.open(path).convert("RGB")
    W, H = img.size
    out = {"cap": path.split("\\")[-1], "size": (W, H)}
    out["kill_ring_top_band"] = bbox(img, KILL, 34, 0, 300)
    out["kill_text_top_band"] = bbox(img, KILL_TEXT, 40, 0, 300)
    out["starter_pad_cyan_frac"] = round(pad_cyan_frac(img), 3)
    out["black_blob_top_centre(cutout?)"] = black_blob(img, 900, 1450, 260)
    for k in ("kill_ring_top_band", "kill_text_top_band"):
        v = out[k]
        if v:
            out[k + "_logical"] = [round(v[0] / SCALE), round(v[1] / SCALE), round(v[2] / SCALE), round(v[3] / SCALE)]
    print(json.dumps(out))


if __name__ == "__main__":
    for p in sys.argv[1:]:
        main(p)
