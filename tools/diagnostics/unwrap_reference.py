#!/usr/bin/env python3
"""Straighten a curved or circular reference into a flat strip.

This is the 'curve it after' half of the reference workflow: a curved pipe or a
ring is first unrolled into a straight, griddable pattern; the modelling then
bends that pattern back into the reference shape.  It is a measurement aid, not
an automatic reconstruction.

Examples:
    # Unroll a circular/annular feature about cx,cy.
    python unwrap_reference.py --mode cylinder --center 400,300 \
        --outer 180 --inner 120 --out ring_strip.png image.jpg

    # Straighten a pipe about a centre-line; points are x,y;x,y;...
    python unwrap_reference.py --mode curve --points "10,20;30,40;60,35" \
        --half-width 14 --out pipe_strip.png image.jpg
"""
import argparse
import numpy as np
import cv2
from PIL import Image


def parse_points(value):
    pts = []
    for pair in value.split(";"):
        if not pair.strip():
            continue
        x, y = pair.split(",")
        pts.append((float(x), float(y)))
    if len(pts) < 2:
        raise ValueError("curve mode needs at least two x,y points")
    return np.asarray(pts, dtype=np.float32)


def unwrap_cylinder(image, center, outer, inner, width, height):
    cx, cy = center
    thetas = np.linspace(0.0, 2.0 * np.pi, width, endpoint=False)
    radii = np.linspace(inner, outer, height)
    theta, radius = np.meshgrid(thetas, radii)
    map_x = (cx + radius * np.cos(theta)).astype(np.float32)
    map_y = (cy + radius * np.sin(theta)).astype(np.float32)
    return cv2.remap(image, map_x, map_y, cv2.INTER_LINEAR)


def unwrap_curve(image, points, half_width, out_height=200):
    # Resample the centreline at approximately one source pixel per step.
    segment = np.linalg.norm(np.diff(points, axis=0), axis=1)
    total = float(segment.sum())
    if total < 2.0:
        raise ValueError("curve is too short")
    steps = max(2, int(round(total)))
    cumulative = np.concatenate([[0.0], np.cumsum(segment)])
    t = np.linspace(0.0, total, steps)
    xs = np.interp(t, cumulative, points[:, 0])
    ys = np.interp(t, cumulative, points[:, 1])
    centers = np.column_stack([xs, ys])
    tangent = np.gradient(centers, axis=0)
    tangent /= np.maximum(np.linalg.norm(tangent, axis=1, keepdims=True), 1e-6)
    normal = np.column_stack([-tangent[:, 1], tangent[:, 0]])
    across = np.linspace(-half_width, half_width, out_height).astype(np.float32)
    map_x = (centers[:, 0][None, :] + normal[:, 0][None, :] * across[:, None]).astype(np.float32)
    map_y = (centers[:, 1][None, :] + normal[:, 1][None, :] * across[:, None]).astype(np.float32)
    return cv2.remap(image, map_x, map_y, cv2.INTER_LINEAR)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("source")
    ap.add_argument("--out", required=True)
    ap.add_argument("--mode", choices=["cylinder", "curve"], required=True)
    ap.add_argument("--center", default="", help="cylinder mode: cx,cy")
    ap.add_argument("--outer", type=float, default=0.0)
    ap.add_argument("--inner", type=float, default=0.0)
    ap.add_argument("--points", default="", help="curve mode: x,y;x,y;... in source pixels")
    ap.add_argument("--half-width", type=float, default=12.0)
    ap.add_argument("--width", type=int, default=1024)
    ap.add_argument("--height", type=int, default=256)
    args = ap.parse_args()

    image = cv2.imread(args.source, cv2.IMREAD_COLOR)
    if image is None:
        raise SystemExit(f"cannot read {args.source}")
    if args.mode == "cylinder":
        cx, cy = [float(v) for v in args.center.split(",")]
        out = unwrap_cylinder(image, (cx, cy), args.outer, args.inner, args.width, args.height)
    else:
        out = unwrap_curve(image, parse_points(args.points), args.half_width, args.height)
    Image.fromarray(cv2.cvtColor(out, cv2.COLOR_BGR2RGB)).save(args.out)


if __name__ == "__main__":
    main()
