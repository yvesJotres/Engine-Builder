"""Polishes the tutorial voice clips so they sound like one narrator in one room: dry, evenly loud, no dead air.

  "C:/Users/Yves Caesario/AppData/Local/Programs/Python/Python312/python.exe" tools/diagnostics/polish_clips.py [--report] [names...]

For each clip of assets/tutorial/vo_draft that VOICE_TEXT names (and that is not being written right now):
  1. reads the ORIGINAL (the copy in _before_polish/ if there is one, else the file, which is then saved there first), so running it again gives the same result;
  2. trims the quiet at both ends to 50 ms, and (generated clips only) shortens a silence longer than MAX_PAUSE_S to KEEP_PAUSE_S;
  3. takes the echo out of a clip whose tail or noise floor is wet, with tools/diagnostics/dereverb.py (WPE dereverberation, then a gentle expander on the pauses);
  4. sets the speech level (the RMS of the frames within 35 dB of the peak) to TARGET_DB, then a look-ahead limiter keeps the peaks under CEILING_DB;
  5. fades both ends over 10 ms.
It prints, per clip, the speech level, peak, echo tail, noise floor, pitch and brightness (spectral centroid) before and after, and at the end the spread of each across the clips:
the narrator's tone is consistent when pitch and brightness stay close together (clips that stand out are named), and the volume when every clip lands on the same level.
--report only measures. The recorded lines (line_N) and the cuts from them are levelled and de-echoed but their pauses are left as they were recorded.
"""
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

import numpy as np
import soundfile as sf

GAME = Path("D:/Projects/Engine Builder")
DIR = GAME / "assets/tutorial/vo_draft"
TARGET_DB = -23.0
CEILING_DB = -1.5
MAX_PAUSE_S, KEEP_PAUSE_S, EDGE_S = 0.65, 0.45, 0.05
WET_TAIL_S, WET_FLOOR_DB = 0.2, -50.0
THRESHOLD_DB = -42.0
RECORDED = {"line_%d" % i for i in range(1, 9)} | {"welcome_a", "wake", "hold_starter", "fire_idle", "blip", "climb_fall", "engine_page", "raise_cyl", "keeps_running", "no_reload",
                                                    "set_back_two", "hear_difference", "compression", "dyno_wait", "power_curve", "loop", "change_part", "listen", "measure", "real_bike"}


def names_in_script():
    import re
    source = (GAME / "scripts/tutorial/tutorial.gd").read_text(encoding="utf-8")
    block = source[source.index("const VOICE_TEXT := {"):]
    block = block[:block.index("\n}\n")]
    return re.findall(r'^\t"([a-z0-9_]+)":', block, re.M)


def frame_levels(x, sr, ms=10):
    n = int(ms / 1000 * sr)
    k = len(x) // n
    e = 20 * np.log10(np.sqrt((x[:k * n].reshape(k, n) ** 2).mean(1)) + 1e-9)
    return e


def active_db(x, sr):
    n = int(0.02 * sr)
    k = len(x) // n
    frames = x[:k * n].reshape(k, n)
    level = 20 * np.log10(np.sqrt((frames ** 2).mean(1)) + 1e-9)
    active = frames[level > level.max() - 35.0]
    return float(10 * np.log10((active ** 2).mean() + 1e-12))


def peak_db(x):
    return float(20 * np.log10(np.abs(x).max() + 1e-9))


def tail_floor(x, sr):
    e = frame_levels(x, sr)
    e = e - e.max()
    loud = np.flatnonzero(e > -20)
    after = e[loud[-1]:]
    below = np.flatnonzero(after < -40)
    quiet = e[e < -30]
    return (below[0] * 0.01 if len(below) else len(after) * 0.01), (float(np.median(quiet)) if len(quiet) else -90.0)


def pitch(x, sr):
    n, hop = int(0.04 * sr), int(0.01 * sr)
    lo, hi = int(sr / 400), int(sr / 70)
    found = []
    for i in range(0, len(x) - n, hop):
        seg = x[i:i + n] - x[i:i + n].mean()
        if np.sqrt((seg ** 2).mean()) < 0.02 * np.abs(x).max():
            continue
        ac = np.correlate(seg, seg, "full")[n - 1:]
        if ac[0] <= 0:
            continue
        k = lo + int(np.argmax(ac[lo:hi]))
        if ac[k] / ac[0] > 0.45:
            found.append(sr / k)
    return float(np.median(found)) if found else 0.0


def brightness(x, sr):
    """spectral centroid of the loud frames, in Hz"""
    n = 1024
    window = np.hanning(n)
    mags, weights = [], []
    for i in range(0, len(x) - n, n // 2):
        seg = x[i:i + n]
        energy = float((seg ** 2).mean())
        mags.append(np.abs(np.fft.rfft(seg * window)))
        weights.append(energy)
    weights = np.array(weights)
    keep = weights > weights.max() * 10 ** (-35 / 10)
    spectrum = np.array(mags)[keep].mean(0)
    freqs = np.fft.rfftfreq(n, 1.0 / sr)
    return float((freqs * spectrum).sum() / spectrum.sum())


def trim_and_tighten(x, sr, tighten):
    hop = int(0.01 * sr)
    n = len(x) // hop
    level = frame_levels(x, sr)
    loud = np.flatnonzero(level > level.max() + THRESHOLD_DB)
    if len(loud) == 0:
        return x
    edge = int(EDGE_S / 0.01)
    start, end = max(loud[0] - edge, 0), min(loud[-1] + edge, n - 1)
    if not tighten:
        return x[start * hop:(end + 1) * hop]
    pieces, frame = [], start
    for g in np.flatnonzero(np.diff(loud) > int(MAX_PAUSE_S / 0.01)):
        keep = int(KEEP_PAUSE_S / 0.01 / 2)
        pieces.append(x[frame * hop:(loud[g] + 1 + keep) * hop])
        frame = loud[g + 1] - keep
    pieces.append(x[frame * hop:(end + 1) * hop])
    return np.concatenate(pieces)


def dereverb(x, sr, tail):
    with tempfile.TemporaryDirectory() as tmp:
        src, dst = str(Path(tmp) / "in.wav"), str(Path(tmp) / "out.wav")
        sf.write(src, x, sr)
        args = ["nfft=2048", "hop=512", "taps=60", "gate_db=15"] if tail > 0.4 else ["gate_db=12"]
        subprocess.run([sys.executable, str(GAME / "tools/diagnostics/dereverb.py"), src, dst] + args, check=True, capture_output=True)
        y, _ = sf.read(dst, dtype="float32")
    return y


def limit(x, sr, ceiling_db):
    ceiling = 10 ** (ceiling_db / 20)
    need = np.minimum(1.0, ceiling / np.maximum(np.abs(x), 1e-9))
    if need.min() >= 1.0:
        return x
    window = int(0.005 * sr)
    held = np.minimum.reduce([np.roll(need, s) for s in range(-window, window + 1, max(window // 4, 1))])
    smooth = np.convolve(held, np.ones(int(0.01 * sr)) / int(0.01 * sr), mode="same")
    return x * np.minimum(smooth, need)


def measure(x, sr):
    tail, floor = tail_floor(x, sr)
    return dict(level=active_db(x, sr), peak=peak_db(x), tail=tail, floor=floor, pitch=pitch(x, sr), bright=brightness(x, sr), seconds=len(x) / sr)


def main() -> None:
    report_only = "--report" in sys.argv
    only = [a for a in sys.argv[1:] if not a.startswith("--")]
    backup_dir = DIR / "_before_polish"
    before, after = {}, {}
    for name in names_in_script():
        path = DIR / (name + ".wav")
        if not path.exists() or (only and name not in only):
            continue
        original = backup_dir / (name + ".wav")
        if not original.exists():
            if time.time() - path.stat().st_mtime < 45:
                continue  # still being written by a generation run
            if not report_only:
                backup_dir.mkdir(exist_ok=True)
                shutil.copy2(path, original)
        source = original if original.exists() else path
        x, sr = sf.read(str(source), dtype="float32")
        if x.ndim > 1:
            x = x.mean(1)
        before[name] = measure(x, sr)
        y = trim_and_tighten(x, sr, tighten=name not in RECORDED)
        tail, floor = tail_floor(y, sr)
        if tail > WET_TAIL_S or floor > WET_FLOOR_DB:
            y = dereverb(y, sr, tail)
        y = y * 10 ** ((TARGET_DB - active_db(y, sr)) / 20)
        y = limit(y, sr, CEILING_DB)
        y = y * 10 ** ((TARGET_DB - active_db(y, sr)) / 20) if peak_db(y) < CEILING_DB - 0.5 else y
        fade = int(0.01 * sr)
        y[:fade] *= np.linspace(0, 1, fade)
        y[-fade:] *= np.linspace(1, 0, fade)
        after[name] = measure(y, sr)
        if not report_only:
            sf.write(str(path), y.astype(np.float32), sr)
    print("%-16s %23s | %23s | tail floor | pitch bright | sec" % ("clip", "level/peak before", "level/peak after"))
    for name in after:
        b, a = before[name], after[name]
        print("%-16s %6.1f / %5.1f dB       | %6.1f / %5.1f dB       | %.2f %4.0f -> %.2f %4.0f | %3.0f %5.0f | %.1f -> %.1f" % (
            name, b["level"], b["peak"], a["level"], a["peak"], b["tail"], b["floor"], a["tail"], a["floor"], a["pitch"], a["bright"], b["seconds"], a["seconds"]))
    if after:
        for key, unit in (("level", "dB"), ("pitch", "Hz"), ("bright", "Hz")):
            v = np.array([after[n][key] for n in after])
            outliers = [n for n in after if abs(after[n][key] - v.mean()) > 2 * v.std() + 1e-9]
            print("%-7s after: mean %.1f %s, spread (std) %.1f %s%s" % (key, v.mean(), unit, v.std(), unit, "; stand out: " + ", ".join(outliers) if outliers else ""))


main()
