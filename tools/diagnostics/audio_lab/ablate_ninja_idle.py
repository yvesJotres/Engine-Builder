"""One-stage-at-a-time ablation of the Ninja 300 idle exhaust, against the real clip. Each variant changes ONE thing from the shipped render.

  python tools/diagnostics/audio_lab/ablate_ninja_idle.py            # renders each variant, then prints the table
  python tools/diagnostics/audio_lab/ablate_ninja_idle.py --measure-only

Metrics, same definitions for real and sim: octave levels (dB re loudest, 63 Hz to 4 kHz), octave distance (RMS dB difference, 125 Hz to 4 kHz),
and spikiness = excess kurtosis of the 2 to 6 kHz band after a 2 to 6 kHz band-pass (Gaussian noise gives 0, a click train gives large values).
Window 1.0 to 5.9 s, exhaust mic 0.5 m, panel defaults, 1D solver live, same as the shipped idle render.
"""
import os
import subprocess
import sys

import numpy as np  # noqa: E402
import soundfile as sf
from scipy.signal import butter, sosfiltfilt, welch
from scipy.stats import kurtosis

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
OUT = os.path.join(ROOT, "tools", "diagnostics", "out", "audio", "ablate")
GODOT = "D:/Program Files (x86)/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe"
REAL = os.path.join(ROOT, "reference_sounds", "my_recordings", "ninja-300-idle-exhaust.ogg")
BASE = "preset=kawasaki_ninja_300 panel=1 seconds=6 profile=idle solver=live mic_exhaust=0.5 mic_engine=0.95"
VARIANTS = [
    ("baseline (shipped)", ""),
    ("edge term off (edge=0)", "edge=0"),
    ("edge term half (edge=0.275)", "edge=0.275"),
    ("rasp off", "rasp=off"),
    ("leveller frozen", "frozen=1"),
    ("low-pass 4 kHz", "lp=4000"),
    ("layers off", "layers=off"),
    ("intake off", "intake=off"),
]
BANDS = (63, 125, 250, 500, 1000, 2000, 4000)


def load(path, a=1.0, b=5.9):
    x, sr = sf.read(path)
    x = x if x.ndim == 1 else x.mean(1)
    return x[int(a * sr):int(b * sr)], sr


def measure(path):
    x, sr = load(path)
    x = x - x.mean()
    f, p = welch(x, sr, nperseg=32768, noverlap=24576)
    e = np.array([p[(f >= c / 1.414) & (f < c * 1.414)].sum() for c in BANDS]) + 1e-30
    db = 10 * np.log10(e / e.max())
    band = sosfiltfilt(butter(4, [2000, 6000], "bandpass", fs=sr, output="sos"), x)
    return db, float(kurtosis(band, fisher=True)), float(x.std())


def render(name, extra):
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name.split(" ")[0] + ("_" + extra.replace("=", "").replace(".", "") if extra else "") + ".wav")
    args = [GODOT, "--headless", "--path", ROOT, "-s", "res://tools/diagnostics/audio_lab/render_sound.gd", "--"] + BASE.split() + extra.split() + [f"out={path}"]
    args = [a for a in args if a]
    r = subprocess.run(args, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=600)
    if "LAB_DONE" not in r.stdout:
        print("RENDER FAILED", name, r.stdout[-400:], r.stderr[-400:])
        sys.exit(1)
    return path


def main():
    measure_only = "--measure-only" in sys.argv
    real_db, real_k, real_rms = measure(REAL)
    rows = [("REAL", real_db, real_k, None)]
    for name, extra in VARIANTS:
        path = os.path.join(OUT, name.split(" ")[0] + ("_" + extra.replace("=", "").replace(".", "") if extra else "") + ".wav")
        if not measure_only or not os.path.exists(path):
            path = render(name, extra)
        db, k, rms = measure(path)
        dist = float(np.sqrt(np.mean((db[1:6] - real_db[1:6]) ** 2)))
        rows.append((name, db, k, dist))
    print("%-30s %6s %6s %6s %6s %6s %6s %6s | %8s %10s" % ("variant", "63", "125", "250", "500", "1k", "2k", "4k", "dist125-4k", "spikiness"))
    for name, db, k, dist in rows:
        d = "" if dist is None else "%.2f" % dist
        print("%-30s %6.1f %6.1f %6.1f %6.1f %6.1f %6.1f %6.1f | %8s %10.1f" % (name, *db, d, k))


if __name__ == "__main__":
    main()
