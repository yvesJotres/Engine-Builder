"""Graph a header sweep: peak power for every length and bore, and the power curves of the best and stock headers.

Run: python tools/diagnostics/header_sweep.py <title> <out.png> <sweep.csv> [more.csv ...]
The CSVs come from tools/diagnostics/header_sweep.gd; several shards of one grid may be given.
"""
import csv
import sys
from collections import defaultdict

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.colors import LinearSegmentedColormap

INK, MUTED, GRID = "#191919", "#666666", "#e7e7e7"
RAMP = LinearSegmentedColormap.from_list("blue", ["#cce3fd", "#6aabf1", "#257de0", "#0e3d7e"])


def load(paths):
    curves, size = defaultdict(list), {}
    for path in paths:
        with open(path, newline="") as f:
            for r in csv.DictReader(f):
                key = (float(r["length_x"]), float(r["bore_x"]))
                curves[key].append((float(r["rpm"]), float(r["torque_nm"]), float(r["hp"])))
                size[key] = (float(r["length_mm"]), float(r["bore_mm"]))
    return {k: sorted(v) for k, v in curves.items()}, size


def summary(curve):
    peak = max(curve, key=lambda p: p[2])
    torque = max(curve, key=lambda p: p[1])
    area = sum((b[0] - a[0]) * (a[2] + b[2]) / 2 for a, b in zip(curve, curve[1:]))
    return {"hp": peak[2], "hp_rpm": peak[0], "nm": torque[1], "nm_rpm": torque[0], "mean_hp": area / (curve[-1][0] - curve[0][0])}


def main(title, out, paths):
    curves, size = load(paths)
    stats = {k: summary(c) for k, c in curves.items()}
    lengths, bores = sorted({k[0] for k in curves}), sorted({k[1] for k in curves})
    stock, best, broad = (1.0, 1.0), max(stats, key=lambda k: stats[k]["hp"]), max(stats, key=lambda k: stats[k]["mean_hp"])
    for k in sorted(stats):
        s = stats[k]
        print("length x%.2f %4.0f mm  bore x%.2f %4.1f mm  %6.1f hp @ %5.0f  %6.1f Nm @ %5.0f  mean %6.1f hp" % (
            k[0], size[k][0], k[1], size[k][1], s["hp"], s["hp_rpm"], s["nm"], s["nm_rpm"], s["mean_hp"]))
    print("stock", stock, "| best peak", best, "| best mean", broad)

    plt.rcParams.update({"font.family": "Segoe UI", "text.color": INK, "axes.labelcolor": MUTED, "xtick.color": MUTED, "ytick.color": MUTED})
    fig, (grid, lines) = plt.subplots(1, 2, figsize=(14, 6), gridspec_kw={"width_ratios": [1.05, 1]})
    values = [[stats.get((l, b), {}).get("hp", float("nan")) for l in lengths] for b in bores]
    known = [s["hp"] for s in stats.values()]
    low, high = min(known), max(known)
    grid.imshow(values, origin="lower", aspect="auto", cmap=RAMP)
    for y, b in enumerate(bores):
        for x, l in enumerate(lengths):
            if (l, b) in stats:
                hp = stats[(l, b)]["hp"]
                grid.text(x, y, "%.1f" % hp, ha="center", va="center", color="white" if (hp - low) > 0.45 * (high - low) else INK, fontsize=11)
    for key, name in ((stock, "stock"), (best, "best")):
        if key in stats:
            x, y = lengths.index(key[0]), bores.index(key[1])
            grid.add_patch(plt.Rectangle((x - 0.47, y - 0.47), 0.94, 0.94, fill=False, lw=2.5, ec=INK))
            grid.text(x, y - 0.33, name, ha="center", va="center", fontsize=9, color="white" if (stats[key]["hp"] - low) > 0.45 * (high - low) else INK)
    grid.set_xticks(range(len(lengths)), ["%.0f" % size[(l, bores[0])][0] for l in lengths])
    grid.set_yticks(range(len(bores)), ["%.0f" % size[(lengths[0], b)][1] for b in bores])
    grid.set_xlabel("Average header length, mm")
    grid.set_ylabel("Header bore, mm")
    grid.set_title("Peak power, hp", loc="left", fontsize=12)
    grid.set_xticks([i + 0.5 for i in range(len(lengths) - 1)], minor=True)
    grid.set_yticks([i + 0.5 for i in range(len(bores) - 1)], minor=True)
    grid.grid(which="minor", color="white", lw=2)
    grid.tick_params(which="both", length=0)
    for spine in grid.spines.values():
        spine.set_visible(False)

    shown = [(stock, "stock", "#257de0"), (best, "best peak", "#f47230")]
    if broad not in (stock, best):
        shown.append((broad, "best average", "#00b894"))
    for key, name, colour in shown:
        if key in curves:
            lines.plot([p[0] for p in curves[key]], [p[2] for p in curves[key]], color=colour, lw=2,
                       label="%s: %.0f mm x %.0f mm, %.1f hp" % (name, *size[key], stats[key]["hp"]))
    lines.set_title("Power across the rev range, hp", loc="left", fontsize=12)
    lines.set_xlabel("rpm")
    lines.set_ylim(bottom=0)
    lines.grid(color=GRID, lw=0.8)
    lines.set_axisbelow(True)
    lines.legend(frameon=False, loc="upper left")
    for side in ("top", "right", "left"):
        lines.spines[side].set_visible(False)
    lines.tick_params(length=0)
    fig.suptitle(title, x=0.01, ha="left", fontsize=15, fontweight="bold")
    fig.tight_layout()
    fig.savefig(out, dpi=130)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], sys.argv[3:])
