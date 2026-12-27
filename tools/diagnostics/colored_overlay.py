#!/usr/bin/env python3
"""Overlay a coloured part render on a reference photo.

The render must have a white background; white pixels are transparent.  The two
camera anchors (for example rear and front axle centres) register the model
render to the photo.  This is the same projection as overlay_reference.py, but
it keeps the flat part colours instead of a grey 50/50 blend.

Usage:
    python colored_overlay.py --reference photo.jpg --model render.png
        --photo-anchors x1,y1,x2,y2 --model-anchors x1,y1,x2,y2
        --out overlay.png [--alpha 0.55]
"""
import argparse
from PIL import Image
import numpy as np


def anchors(value):
    vals = [float(v) for v in value.split(",")]
    if len(vals) != 4:
        raise argparse.ArgumentTypeError("expected four numbers: x1,y1,x2,y2")
    return (complex(vals[0], vals[1]), complex(vals[2], vals[3]))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--reference", required=True)
    ap.add_argument("--model", required=True)
    ap.add_argument("--photo-anchors", type=anchors, required=True)
    ap.add_argument("--model-anchors", type=anchors, required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--alpha", type=float, default=0.55)
    args = ap.parse_args()

    photo = Image.open(args.reference).convert("RGB")
    model = Image.open(args.model).convert("RGB")
    p1, p2 = args.photo_anchors
    m1, m2 = args.model_anchors
    k = (p2 - p1) / (m2 - m1)
    c = p1 - k * m1
    warped = photo.transform(model.size, Image.AFFINE,
                             (k.real, -k.imag, c.real, k.imag, k.real, c.imag),
                             Image.BICUBIC, fillcolor=(255, 255, 255))
    base = np.asarray(warped, dtype=np.float32)
    colour = np.asarray(model, dtype=np.float32)
    # The render has a pure white background. White and near-white anti-aliased
    # pixels are transparent; the coloured model pixels are composited.
    mask = np.any(colour < 250.0, axis=2)
    out = base.copy()
    out[mask] = base[mask] * (1.0 - args.alpha) + colour[mask] * args.alpha
    Image.fromarray(np.clip(out, 0, 255).astype(np.uint8)).save(args.out)


if __name__ == "__main__":
    main()
