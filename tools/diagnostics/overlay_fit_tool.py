#!/usr/bin/env python3
"""High-resolution reference / overlay workbench.

This tool exists because a plausible-looking overlay is not a fit.  It reads an
original, high-resolution photograph (never a browser screenshot or an upscaled
thumbnail), lets you click the known 3D points on that photograph, solves the
camera from those 3D-2D pairs, and projects the model's own centre-lines back on
the full-resolution image.

Useful modes:

    # Pick 3D points on a high-resolution reference and save the pairs.
    python overlay_fit_tool.py pick --image R6_2017_04.jpg \
        --model tools/diagnostics/out/r6_reference_model.json \
        --correspondences tools/diagnostics/out/r6_04_pairs.json

    # Re-solve from saved pairs and write a full-resolution overlay.
    python overlay_fit_tool.py fit --image R6_2017_04.jpg \
        --model tools/diagnostics/out/r6_reference_model.json \
        --correspondences tools/diagnostics/out/r6_04_pairs.json \
        --out docs/.../checks/r6_press_fit.png --source-url https://...

Rules enforced by the tool:
* the reference must be at least 1200 x 800 pixels unless --allow-low-res is
  explicitly passed, and an allowed low-res pass is stamped UNVERIFIED;
* no upscaling is performed;
* the output records the image path, pixel size, SHA-256 and source URL, so a
  screenshot can never quietly stand in for the downloaded reference.

A camera fit with fewer than six *non-coplanar* points is not a metric 3D fit;
the report gives the per-point residuals so bad pairs can be fixed.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.optimize import least_squares

MIN_WIDTH = 1200
MIN_HEIGHT = 800


# ----------------------------------------------------------------------------- io
def load_model(path: str) -> dict:
    data = json.loads(Path(path).read_text(encoding="utf-8"))
    points = data.get("points", {})
    if not points:
        raise SystemExit("model JSON has no 'points'")
    data["points"] = {str(k): np.asarray(v, dtype=float) for k, v in points.items()}
    return data


def load_pairs(path: str) -> dict[str, tuple[float, float]]:
    if not path or not Path(path).exists():
        return {}
    data = json.loads(Path(path).read_text(encoding="utf-8"))
    pairs = data.get("correspondences", data)
    out = {}
    for name, uv in pairs.items():
        if isinstance(uv, dict):
            uv = uv.get("uv")
        if uv is not None:
            out[str(name)] = (float(uv[0]), float(uv[1]))
    return out


def save_pairs(path: str, image: str, pairs: dict[str, tuple[float, float]]) -> None:
    Path(path).parent.mkdir(parents=True, exist_ok=True)
    Path(path).write_text(json.dumps({"image": image,
                                     "correspondences": {k: list(v) for k, v in sorted(pairs.items())}},
                                    indent=2), encoding="utf-8")


def check_reference(path: str, allow_low: bool, min_w: int, min_h: int) -> tuple[Image.Image, dict]:
    image = Image.open(path)
    w, h = image.size
    digest = hashlib.sha256(Path(path).read_bytes()).hexdigest()
    quality = "HIGH_RES"
    if w < min_w or h < min_h:
        if not allow_low:
            raise SystemExit(
                f"REJECTED: {path} is {w}x{h}; this tool requires at least {min_w}x{min_h} "
                "pixels. Download the original reference, not a preview/screenshot. "
                "Use --allow-low-res only for a method test (the result is marked UNVERIFIED).")
        quality = "UNVERIFIED_LOW_RES_ALLOWED"
    return image.convert("RGB"), {"path": str(Path(path)), "width": w, "height": h, "sha256": digest,
                                  "quality": quality}


# ----------------------------------------------------------------------- camera
def _normalise_3d(x: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    mean = x.mean(axis=0)
    dist = np.sqrt(((x - mean) ** 2).sum(axis=1)).mean()
    s = math.sqrt(3.0) / max(dist, 1e-12)
    u = np.eye(4)
    u[:3, :3] *= s
    u[:3, 3] = -s * mean
    return u, x


def _normalise_2d(x: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    mean = x.mean(axis=0)
    dist = np.sqrt(((x - mean) ** 2).sum(axis=1)).mean()
    s = math.sqrt(2.0) / max(dist, 1e-12)
    t = np.array([[s, 0.0, -s * mean[0]], [0.0, s, -s * mean[1]], [0.0, 0.0, 1.0]])
    k = np.column_stack([x, np.ones(len(x))])
    return t, k


def _dlt_camera(x: np.ndarray, u: np.ndarray) -> tuple[np.ndarray, np.ndarray] | None:
    """Normalised DLT camera matrix from >=6 3D-2D pairs. Returns (P, depths)."""
    t2, x2 = _normalise_2d(u)
    u3, x3 = _normalise_3d(x)
    rows = []
    for (x0, x1, x2), (u0, v0, _) in zip(x3, x2):
        rows.append([x0, x1, x2, 1, 0, 0, 0, 0, -u0 * x0, -u0 * x1, -u0 * x2, -u0])
        rows.append([0, 0, 0, 0, x0, x1, x2, 1, -v0 * x0, -v0 * x1, -v0 * x2, -v0])
    _, singular, vt = np.linalg.svd(np.asarray(rows, dtype=float))
    pn = vt[-1].reshape(3, 4)
    p = np.linalg.inv(t2) @ pn @ u3
    depth = p[2] @ np.column_stack([x, np.ones(len(x))]).T
    if np.mean(depth) < 0:
        p = -p
        depth = -depth
    if np.any(depth <= 0):
        return None
    return p, depth


def _project(params: np.ndarray, x: np.ndarray, cx: float, cy: float) -> tuple[np.ndarray, np.ndarray]:
    rvec, tvec = params[:3], params[3:6]
    f = math.exp(float(params[6]))
    k1 = float(params[7])
    r, _ = cv2.Rodrigues(rvec)
    p = x @ r.T + tvec
    z = p[:, 2]
    z_safe = np.where(np.abs(z) < 1e-9, 1e-9, z)
    xn, yn = p[:, 0] / z_safe, p[:, 1] / z_safe
    r2 = xn * xn + yn * yn
    scale = 1.0 + k1 * r2
    return np.column_stack([cx + f * xn * scale, cy + f * yn * scale]), z


def _ortho_project(params: np.ndarray, x: np.ndarray) -> np.ndarray:
    rvec = params[:3]
    scale = math.exp(float(params[3]))
    tx, ty = float(params[4]), float(params[5])
    r, _ = cv2.Rodrigues(rvec)
    q = x @ r.T
    return np.column_stack([scale * q[:, 0] + tx, scale * q[:, 1] + ty])


def _ortho_residual(params: np.ndarray, x: np.ndarray, uv: np.ndarray) -> np.ndarray:
    return (_ortho_project(params, x) - uv).reshape(-1)


def _ortho_initial(x: np.ndarray, uv: np.ndarray) -> np.ndarray:
    # Affine DLT seed, then orthonormalise its two linear rows.
    xn = np.column_stack([x, np.ones(len(x))])
    a, *_ = np.linalg.lstsq(xn, uv[:, 0], rcond=None)
    b, *_ = np.linalg.lstsq(xn, uv[:, 1], rcond=None)
    r1 = a[:3] / max(np.linalg.norm(a[:3]), 1e-12)
    b_perp = b[:3] - np.dot(b[:3], r1) * r1
    r2 = b_perp / max(np.linalg.norm(b_perp), 1e-12)
    r3 = np.cross(r1, r2)
    r = np.vstack([r1, r2, r3])
    # OpenCV Rodrigues for the rotation matrix.
    rvec, _ = cv2.Rodrigues(r)
    scale = 0.5 * (np.linalg.norm(a[:3]) + np.linalg.norm(b[:3]))
    if scale <= 1e-9:
        raise SystemExit("orthographic initialisation failed (degenerate 3D/2D pairs)")
    tx = float(np.mean(uv[:, 0] - scale * (x @ r[0])))
    ty = float(np.mean(uv[:, 1] - scale * (x @ r[1])))
    return np.r_[rvec.reshape(3), math.log(scale), tx, ty]


def _residual(params: np.ndarray, x: np.ndarray, uv: np.ndarray, cx: float, cy: float) -> np.ndarray:
    projected, z = _project(params, x, cx, cy)
    err = (projected - uv).reshape(-1)
    # A negative depth is a physically impossible pose; make it prohibitively expensive.
    err = np.where(np.repeat(z > 1e-6, 2), err, 1.0e4)
    return err


def _initial_from_projection(x: np.ndarray, uv: np.ndarray, cx: float, cy: float) -> tuple[np.ndarray, float, str]:
    # Try DLT first. With 6+ well-spread non-coplanar points it gives the focal/pose seed.
    dlt = _dlt_camera(x, uv)
    candidates = []
    if dlt is not None:
        p, _ = dlt
        decomposed = cv2.decomposeProjectionMatrix(p)
        k, r, t = decomposed[0], decomposed[1], decomposed[2]
        f = 0.5 * (abs(k[0, 0]) + abs(k[1, 1]))
        t = t.reshape(-1)
        if t.size == 4:
            t = t[:3] / (t[3] if abs(t[3]) > 1e-9 else 1.0)
        rvec, _ = cv2.Rodrigues(r)
        if f > 1.0:
            candidates.append((rvec.reshape(3), t, f, "DLT"))
    # Multi-focal EPNP fallback: especially useful when the pairs are only just sufficient.
    for factor in (0.45, 0.65, 0.85, 1.0, 1.25, 1.6, 2.0):
        f = factor * max(cx * 2.0, cy * 2.0)
        k = np.array([[f, 0.0, cx], [0.0, f, cy], [0.0, 0.0, 1.0]])
        try:
            ok, rvec, tvec = cv2.solvePnP(x, uv, k, None, flags=cv2.SOLVEPNP_EPNP)
            if ok:
                candidates.append((rvec.reshape(3), tvec.reshape(3), f, "EPNP"))
        except cv2.error:
            pass
    if not candidates:
        raise SystemExit("camera initialisation failed: need at least six good, spread-out 3-D points")
    best = None
    for rvec, tvec, f, method in candidates:
        params = np.r_[rvec, tvec, math.log(f), 0.0]
        err = _residual(params, x, uv, cx, cy)
        if err.size and np.all(np.isfinite(err)):
            score = float(np.sqrt(np.mean(err.reshape(-1, 2) ** 2)))
            if best is None or score < best[0]:
                best = (score, params, method)
    if best is None:
        raise SystemExit("camera initialisation produced no valid candidate")
    return best[1], best[0], best[2]


def solve_camera(model_points: dict[str, np.ndarray], pairs: dict[str, tuple[float, float]],
                 width: int, height: int, projection: str = "perspective") -> dict:
    names = [name for name in pairs if name in model_points]
    missing = sorted(set(pairs) - set(model_points))
    if missing:
        print("ignoring unknown point names: " + ", ".join(missing), file=sys.stderr)
    if len(names) < 6:
        raise SystemExit(f"need at least 6 3D-2D pairs; got {len(names)}")
    x = np.asarray([model_points[n] for n in names], dtype=float)
    uv = np.asarray([pairs[n] for n in names], dtype=float)
    if np.linalg.matrix_rank(x - x.mean(axis=0)) < 2:
        print("warning: the 3-D points are close to a line; the focal/pose fit is weak", file=sys.stderr)
    if np.linalg.matrix_rank(x - x.mean(axis=0)) < 3:
        print("warning: the 3-D points are close to a plane; treat the depth/focal estimate as weak", file=sys.stderr)
    if projection == "orthographic":
        params = _ortho_initial(x, uv)
        init_projection = _ortho_project(params, x)
        init_error = float(np.sqrt(np.mean(np.sum((init_projection - uv) ** 2, axis=1))))
        lower = np.r_[[-np.inf] * 3, math.log(1e-4), -np.inf, -np.inf]
        upper = np.r_[[np.inf] * 3, math.log(1e6), np.inf, np.inf]
        result = least_squares(_ortho_residual, np.clip(params, lower + 1e-9, upper - 1e-9), args=(x, uv),
                               method="trf", loss="soft_l1", f_scale=2.0, bounds=(lower, upper), max_nfev=4000)
        final = result.x
        projected = _ortho_project(final, x)
        errors = np.linalg.norm(projected - uv, axis=1)
        return {
            "projection": "orthographic", "rvec": final[:3].tolist(),
            "scale_px_per_unit": float(math.exp(final[3])), "tx": float(final[4]), "ty": float(final[5]),
            "method": "affine+orthographic", "initial_rms_px": init_error,
            "rms_px": float(np.sqrt(np.mean(errors ** 2))), "max_error_px": float(errors.max()),
            "valid_depths": True,
            "points": [{"name": n, "uv": list(uv[i]), "error_px": float(errors[i]), "depth": 1.0}
                       for i, n in enumerate(names)],
        }
    cx, cy = width * 0.5, height * 0.5
    params, init_error, method = _initial_from_projection(x, uv, cx, cy)
    # Optimise pose, focal and one radial term. Principal point is the image centre.
    lower = np.r_[[-np.inf] * 6, math.log(0.15 * max(width, height)), -0.35]
    upper = np.r_[[np.inf] * 6, math.log(30.0 * max(width, height)), 0.35]
    params = np.clip(params, lower + 1e-9, upper - 1e-9)
    result = least_squares(_residual, params, args=(x, uv, cx, cy), method="trf", loss="soft_l1",
                           f_scale=2.0, bounds=(lower, upper), max_nfev=4000)
    final = result.x
    projected, z = _project(final, x, cx, cy)
    errors = np.linalg.norm(projected - uv, axis=1)
    valid_depth = bool(np.all(z > 0))
    return {
        "projection": "perspective",
        "rvec": final[:3].tolist(), "tvec": final[3:6].tolist(),
        "f": float(math.exp(final[6])), "cx": cx, "cy": cy, "k1": float(final[7]),
        "method": method, "initial_rms_px": float(init_error),
        "rms_px": float(np.sqrt(np.mean(errors ** 2))),
        "max_error_px": float(errors.max()), "valid_depths": valid_depth,
        "points": [{"name": n, "uv": list(uv[i]), "error_px": float(errors[i]),
                    "depth": float(z[i])} for i, n in enumerate(names)],
    }


# ---------------------------------------------------------------------- overlay
def _draw_overlay(image: Image.Image, model: dict, camera: dict, quality: str, source_url: str,
                  labels: bool, grid: bool, width_px: int) -> Image.Image:
    draw = ImageDraw.Draw(image)
    width, height = image.size
    if grid:
        for x in range(0, width, 100):
            draw.line([(x, 0), (x, height)], fill=(255, 60, 60), width=1)
            draw.text((x + 2, 2), str(x), fill=(255, 60, 60))
        for y in range(0, height, 100):
            draw.line([(0, y), (width, y)], fill=(60, 220, 220), width=1)
            draw.text((2, y + 2), str(y), fill=(60, 220, 220))
    orthographic = camera.get("projection", "perspective") == "orthographic"
    r, _ = cv2.Rodrigues(np.asarray(camera["rvec"], dtype=float))
    if orthographic:
        s, tx, ty = camera["scale_px_per_unit"], camera["tx"], camera["ty"]
        def project_points(pts: np.ndarray) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
            q = pts @ r.T
            return (np.column_stack([s * q[:, 0] + tx, s * q[:, 1] + ty]), np.ones(len(q), dtype=bool),
                    q[:, 2])
    else:
        cx, cy = camera["cx"], camera["cy"]
        f, k1 = camera["f"], camera["k1"]
        t = np.asarray(camera["tvec"], dtype=float)
        def project_points(pts: np.ndarray) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
            p = pts @ r.T + t
            z = np.where(np.abs(p[:, 2]) < 1e-9, 1e-9, p[:, 2])
            xn, yn = p[:, 0] / z, p[:, 1] / z
            k = 1.0 + k1 * (xn * xn + yn * yn)
            return (np.column_stack([cx + f * xn * k, cy + f * yn * k]), p[:, 2] > 0, p[:, 2])
    try:
        font = ImageFont.truetype("arial.ttf", max(12, width_px))
    except OSError:
        font = ImageFont.load_default()
    for line in model.get("polylines", []):
        pts = np.asarray(line.get("points", []), dtype=float)
        if len(pts) < 2:
            continue
        projected, visible, depth = project_points(pts)
        u, v = projected[:, 0], projected[:, 1]
        color = tuple(int(c) for c in line.get("color", [220, 60, 50]))
        for i in range(len(u) - 1):
            if visible[i] and visible[i + 1]:
                draw.line([(u[i], v[i]), (u[i + 1], v[i + 1])], fill=color,
                          width=max(2, width_px // 2))
    if labels:
        for item in camera.get("points", []):
            u, v = item["uv"]
            draw.ellipse([(u - 4, v - 4), (u + 4, v + 4)], outline=(255, 255, 255), width=2)
            draw.text((u + 7, v - 7), f"{item['name']} {item['error_px']:.1f}px",
                      fill=(255, 255, 255), font=font, stroke_width=2, stroke_fill=(0, 0, 0))
    if orthographic:
        camera_text = f"orthographic scale {camera['scale_px_per_unit']:.3f} px/unit"
    else:
        camera_text = f"focal {camera['f']:.1f}px"
    banner = (f"{quality} | {width}x{height}px | RMS {camera['rms_px']:.2f}px | {camera_text} "
              f"| {camera['method']} | source: {source_url or 'NOT RECORDED'}")
    if quality != "HIGH_RES":
        banner = "UNVERIFIED - LOW RES ALLOWED | " + banner
    draw.rectangle([(0, 0), (width, max(24, width_px + 14))], fill=(0, 0, 0))
    draw.text((6, 4), banner, fill=(255, 255, 255), font=font)
    return image


def _output(image: Image.Image, path: str) -> None:
    Path(path).parent.mkdir(parents=True, exist_ok=True)
    image.save(path)


# ------------------------------------------------------------------------- CLI
def command_fit(args: argparse.Namespace) -> None:
    image, meta = check_reference(args.image, args.allow_low_res, args.min_width, args.min_height)
    if meta["quality"] != "HIGH_RES":
        print("WARNING: low-resolution reference allowed; this is a method test, not a verified overlay.",
              file=sys.stderr)
    if not args.source_url:
        print("WARNING: --source-url not recorded; the original reference provenance is incomplete.",
              file=sys.stderr)
    model = load_model(args.model)
    pairs = load_pairs(args.correspondences)
    camera = solve_camera(model["points"], pairs, meta["width"], meta["height"], args.projection)
    banner = _draw_overlay(image, model, camera, meta["quality"], args.source_url,
                           not args.no_labels, args.grid, args.label_size)
    _output(banner, args.out)
    report = {"reference": meta, "camera": camera, "source_url": args.source_url,
              "model": args.model, "correspondences": args.correspondences}
    report_path = Path(args.out).with_suffix(".json")
    report_path.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(f"wrote {args.out}")
    print(f"wrote {report_path}")
    if camera["projection"] == "orthographic":
        print(f"RMS {camera['rms_px']:.3f} px  max {camera['max_error_px']:.3f} px  "
              f"orthographic scale {camera['scale_px_per_unit']:.3f} px/unit  method {camera['method']}")
    else:
        print(f"RMS {camera['rms_px']:.3f} px  max {camera['max_error_px']:.3f} px  "
              f"focal {camera['f']:.1f} px  k1 {camera['k1']:.4f}  method {camera['method']}")
    for item in sorted(camera["points"], key=lambda p: -p["error_px"]):
        print(f"  {item['name']:24s} {item['error_px']:7.2f} px")


def _picker(args: argparse.Namespace) -> None:
    import tkinter as tk
    from tkinter import filedialog, messagebox, ttk
    from PIL import ImageTk

    image, meta = check_reference(args.image, args.allow_low_res, args.min_width, args.min_height)
    model = load_model(args.model)
    pairs = load_pairs(args.correspondences)
    names = list(model["points"].keys())
    root = tk.Tk()
    root.title("High-resolution overlay workbench - pick 3D points")
    root.geometry("1200x800")
    top = ttk.Frame(root)
    top.pack(side=tk.TOP, fill=tk.X)
    ttk.Label(top, text=f"{meta['width']}x{meta['height']}  {meta['quality']}").pack(side=tk.LEFT, padx=8)
    ttk.Label(top, text=f"model: {Path(args.model).name}").pack(side=tk.LEFT, padx=8)
    state = {"scale": 1.0, "ox": 0.0, "oy": 0.0, "selected": names[0] if names else None,
             "photo": None, "drag": None, "solve": None}
    canvas = tk.Canvas(root, bg="#222", highlightthickness=0)
    canvas.pack(side=tk.LEFT, fill=tk.BOTH, expand=True)
    side = ttk.Frame(root)
    side.pack(side=tk.RIGHT, fill=tk.Y)
    listbox = tk.Listbox(side, width=34, exportselection=False)
    listbox.pack(side=tk.TOP, fill=tk.BOTH, expand=True, padx=6, pady=6)
    for i, name in enumerate(names):
        listbox.insert(tk.END, name)
        if name in pairs:
            listbox.itemconfig(i, fg="#117733")
    listbox.selection_set(0)
    status = tk.StringVar()
    ttk.Label(side, textvariable=status, wraplength=260).pack(side=tk.BOTTOM, pady=6)
    ttk.Label(side, text="Click: assign selected point\nWheel: zoom  Right-drag: pan\n"
                         "Double-click point list to cycle\nS: solve  Ctrl+S: save pairs").pack(side=tk.BOTTOM, pady=6)

    def render() -> None:
        view_w, view_h = canvas.winfo_width(), canvas.winfo_height()
        if view_w < 10 or view_h < 10:
            return
        scaled = image.resize((max(1, int(image.width * state["scale"])), max(1, int(image.height * state["scale"]))),
                              Image.Resampling.LANCZOS)
        state["photo"] = ImageTk.PhotoImage(scaled)
        canvas.delete("all")
        canvas.create_image(state["ox"], state["oy"], image=state["photo"], anchor="nw")
        for name, (u, v) in pairs.items():
            x = u * state["scale"] + state["ox"]
            y = v * state["scale"] + state["oy"]
            canvas.create_oval(x - 5, y - 5, x + 5, y + 5, outline="#ffff00", width=2)
            canvas.create_text(x + 8, y, text=name, anchor="w", fill="#ffff00")
        canvas.create_text(10, 10, text=f"scale {state['scale']:.2f}", anchor="nw", fill="white")

    def fit_view(_event=None) -> None:
        w, h = canvas.winfo_width(), canvas.winfo_height()
        if w < 10 or h < 10:
            return
        state["scale"] = min(w / image.width, h / image.height)
        state["ox"] = 0.0
        state["oy"] = 0.0
        render()

    def to_image(x: float, y: float) -> tuple[float, float]:
        return (x - state["ox"]) / state["scale"], (y - state["oy"]) / state["scale"]

    def idx_to_name(i: int) -> str:
        return listbox.get(i)

    def on_list(_event=None) -> None:
        selection = listbox.curselection()
        if selection:
            state["selected"] = idx_to_name(selection[0])
            status.set(f"selected {state['selected']}")

    def on_click(event) -> None:
        if state["selected"] is None:
            return
        u, v = to_image(event.x, event.y)
        if not (0 <= u < image.width and 0 <= v < image.height):
            return
        pairs[state["selected"]] = (u, v)
        status.set(f"{state['selected']} = ({u:.1f}, {v:.1f})")
        render()

    def on_pan_start(event) -> None:
        state["drag"] = (event.x, event.y)

    def on_pan(event) -> None:
        if state["drag"] is None:
            return
        dx, dy = event.x - state["drag"][0], event.y - state["drag"][1]
        state["ox"] += dx
        state["oy"] += dy
        state["drag"] = (event.x, event.y)
        render()

    def on_pan_end(_event) -> None:
        state["drag"] = None

    def on_wheel(event) -> None:
        u, v = to_image(event.x, event.y)
        factor = 1.25 if event.delta > 0 else 0.8
        old = state["scale"]
        state["scale"] = max(0.01, min(64.0, old * factor))
        # keep the pixel under the cursor fixed
        state["ox"] = event.x - u * state["scale"]
        state["oy"] = event.y - v * state["scale"]
        render()

    def save() -> None:
        save_pairs(args.correspondences, args.image, pairs)
        status.set(f"saved {len(pairs)} pairs to {args.correspondences}")

    def solve_and_show() -> None:
        try:
            camera = solve_camera(model["points"], pairs, image.width, image.height, args.projection)
        except SystemExit as exc:
            messagebox.showerror("Camera fit", str(exc))
            return
        banner = _draw_overlay(image.copy(), model, camera, meta["quality"], args.source_url,
                               True, False, args.label_size)
        out = filedialog.asksaveasfilename(defaultextension=".png", initialfile="overlay_fit.png",
                                           filetypes=[("PNG", "*.png"), ("JPEG", "*.jpg")])
        if not out:
            return
        _output(banner, out)
        Path(out).with_suffix(".json").write_text(json.dumps({"reference": meta, "camera": camera,
                                                               "source_url": args.source_url}, indent=2),
                                                  encoding="utf-8")
        status.set(f"fit RMS {camera['rms_px']:.2f}px; overlay {out}")
        messagebox.showinfo("Camera fit", f"RMS {camera['rms_px']:.2f} px\nWrote {out}")

    def on_key(event) -> None:
        if event.char.lower() == "s" and not (event.state & 0x4):
            save()
        elif event.char.lower() == "s" and (event.state & 0x4):
            save()
            solve_and_show()

    canvas.bind("<Configure>", lambda e: fit_view())
    canvas.bind("<Button-1>", on_click)
    canvas.bind("<Button-3>", on_pan_start)
    canvas.bind("<B3-Motion>", on_pan)
    canvas.bind("<ButtonRelease-3>", on_pan_end)
    canvas.bind("<MouseWheel>", on_wheel)
    canvas.bind("<Button-4>", on_wheel)  # X11
    canvas.bind("<Button-5>", on_wheel)
    listbox.bind("<<ListboxSelect>>", on_list)
    listbox.bind("<Double-Button-1>", on_list)
    root.bind("<Key>", on_key)
    ttk.Button(side, text="Save pairs", command=save).pack(side=tk.BOTTOM, fill=tk.X, padx=6, pady=2)
    ttk.Button(side, text="Save pairs + solve", command=lambda: (save(), solve_and_show())).pack(
        side=tk.BOTTOM, fill=tk.X, padx=6, pady=2)
    status.set("select a 3D point, then click its image position")
    root.after(100, fit_view)
    root.mainloop()


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="mode", required=True)
    for mode in ("fit", "pick"):
        p = sub.add_parser(mode)
        p.add_argument("--image", required=True, help="original high-resolution reference image")
        p.add_argument("--model", required=True, help="model JSON with 3-D points and polylines")
        p.add_argument("--correspondences", required=True, help="JSON with named 3-D/2-D pairs")
        p.add_argument("--source-url", default="", help="source page/URL for the reference image")
        p.add_argument("--min-width", type=int, default=MIN_WIDTH)
        p.add_argument("--min-height", type=int, default=MIN_HEIGHT)
        p.add_argument("--allow-low-res", action="store_true",
                       help="method test only; output is stamped UNVERIFIED")
        p.add_argument("--projection", choices=["perspective", "orthographic"], default="perspective",
                       help="perspective for photographs; orthographic for isometric service drawings")
        p.add_argument("--label-size", type=int, default=18)
    f = sub.choices["fit"]
    f.add_argument("--out", required=True)
    f.add_argument("--no-labels", action="store_true")
    f.add_argument("--grid", action="store_true")
    args = ap.parse_args()
    if args.mode == "fit":
        command_fit(args)
    else:
        _picker(args)


if __name__ == "__main__":
    main()
