#!/usr/bin/env python3
"""Put a labelled pixel grid on a reference image.

The grid is for reading coordinates off a reference while modelling.  It is not
a geometry check by itself; the measured dimensions still need a scale anchor.

Usage:
    python grid_reference.py IN OUT [--step 100] [--crop x0,y0,x1,y1]
                               [--grid red,cyan] [--label-step 100]
"""
import argparse
from PIL import Image, ImageDraw


def parse_int_list(value):
    return [int(v) for v in value.split(",")]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("source")
    ap.add_argument("destination")
    ap.add_argument("--step", type=int, default=100)
    ap.add_argument("--label-step", type=int, default=100)
    ap.add_argument("--crop", default="", help="x0,y0,x1,y1 in source pixels")
    ap.add_argument("--grid", default="red,cyan")
    ap.add_argument("--labels", action="store_true", help="label every grid line")
    args = ap.parse_args()

    image = Image.open(args.source).convert("RGB")
    x0 = y0 = 0
    if args.crop:
        x0, y0, x1, y1 = parse_int_list(args.crop)
        image = image.crop((x0, y0, x1, y1))
    draw = ImageDraw.Draw(image)
    colors = args.grid.split(",")
    vertical, horizontal = colors[0], colors[-1]

    for x in range(0, image.width + 1, args.step):
        draw.line([(x, 0), (x, image.height)], fill=vertical, width=1)
        if args.labels or (x % args.label_step == 0):
            draw.text((x + 2, 2), str(x0 + x), fill=vertical)
    for y in range(0, image.height + 1, args.step):
        draw.line([(0, y), (image.width, y)], fill=horizontal, width=1)
        if args.labels or (y % args.label_step == 0):
            draw.text((2, y + 2), str(y0 + y), fill=horizontal)
    image.save(args.destination)


if __name__ == "__main__":
    main()
