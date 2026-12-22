"""Real recording against sim render, the same way every time: octave profile, energy shares, pulse sharpness, fixed resonance.

  python tools/diagnostics/audio_lab/match_report.py --idle-ex SIM.wav --rev SIM.wav --idle-eng SIM.wav --cbr-idle K45R.wav [--label NAME]

Use the original Ninja recordings when available and the converted WAVs otherwise.
The two CBR recordings share one sim comparison window. 'dist' uses five octave
bands from 125 Hz to 4 kHz relative to the loudest band. Kurtosis is excess
kurtosis. The 1–6 kHz swing is the 95th minus 20th percentile of 2 ms levels.
"""
import argparse
from pathlib import Path

import numpy as np
from scipy.signal import butter, find_peaks, savgol_filter, sosfiltfilt, welch
from scipy.stats import kurtosis

from similarity import SR, load

REF = Path("reference_sounds/my_recordings")


def ninja(name):
    original = REF / f"ninja-300-{name}.ogg"
    if original.exists():
        return original
    return Path("tools/diagnostics/out/ninja_ref") / original.with_suffix(".wav").name


PAIRS = {
    "idle exhaust mic": (ninja("idle-exhaust"), 0.3, 5.9, 1.0, 5.9),
    "light rev": (ninja("light-rev"), 0.2, 4.4, 0.2, 4.4),
    "idle engine mic": (ninja("idle-engine"), 0.1, 1.85, 1.0, 2.75),
    "CBR idle": (REF / "Cbr.m4a_mpeg_mono44100.wav", 16.9, 22.2, 0.5, 5.5),
    "CBR idle take 2": (REF / "Cbr2.m4a_mpeg_mono44100.wav", 41.8, 47.0, 0.5, 5.5),
}
OCT = [(63, 125), (125, 250), (250, 500), (500, 1000), (1000, 2000), (2000, 4000), (4000, 8000)]


def metrics(x):
    f, p = welch(x, SR, nperseg=16384, noverlap=12288)
    e = np.array([p[(f >= lo) & (f < hi)].sum() for lo, hi in OCT])
    tot = p[f > 45].sum()
    share = [p[(f >= a) & (f < b)].sum() / tot for a, b in ((45, 100), (100, 300), (300, 1000), (1000, 9500))]
    low = sosfiltfilt(butter(4, [40, 1000], "bandpass", fs=SR, output="sos"), x)
    high = sosfiltfilt(butter(4, [1000, 6000], "bandpass", fs=SR, output="sos"), x)
    width = round(0.002 * SR)
    frames = high[:len(high) // width * width].reshape(-1, width)
    levels = 10 * np.log10(np.mean(frames ** 2, axis=1) + 1e-20)
    quiet, loud = np.percentile(levels, [20, 95])
    sel = (f > 100) & (f < 220)
    ls = savgol_filter(10 * np.log10(p[sel] + 1e-14), 5, 2)
    pk, pr = find_peaks(ls, prominence=1)
    res = float(pr["prominences"].max()) if len(pk) else 0.0
    return {"oct": 10 * np.log10(e / e.max() + 1e-12), "share": share, "crest": float(abs(low).max() / np.sqrt((low ** 2).mean())),
            "klow": float(kurtosis(low)), "khigh": float(kurtosis(high)), "swing": loud - quiet, "rms": float(np.sqrt((x ** 2).mean())),
            "cent": float((f[f > 45] * p[f > 45]).sum() / tot), "res": res}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--idle-ex")
    ap.add_argument("--rev")
    ap.add_argument("--idle-eng")
    ap.add_argument("--cbr-idle")
    ap.add_argument("--label", default="sim")
    a = ap.parse_args()
    sims = {"idle exhaust mic": a.idle_ex, "light rev": a.rev, "idle engine mic": a.idle_eng,
            "CBR idle": a.cbr_idle, "CBR idle take 2": a.cbr_idle}
    total = []
    for name, (real, r0, r1, s0, s1) in PAIRS.items():
        if not sims[name]:
            continue
        m_r = metrics(load(real, r0, r1))
        m_s = metrics(load(sims[name], s0, s1))
        dist = float(np.sqrt(np.mean((m_r["oct"][1:6] - m_s["oct"][1:6]) ** 2)))
        total.append(dist)
        print("== %s   (%s)" % (name, a.label))
        print("   1-6 kHz swing %.1f/%.1f dB (real/sim)" % (m_r["swing"], m_s["swing"]))
        print("   octave dB re loudest   %s" % "  ".join("%5d" % lo for lo, hi in OCT))
        print("   real                   %s" % "  ".join("%5.1f" % v for v in m_r["oct"]))
        print("   sim                    %s     dist %.1f dB" % ("  ".join("%5.1f" % v for v in m_s["oct"]), dist))
        for k, lab in (("share", "energy 45-100/100-300/300-1k/1k+"),):
            print("   %-34s real %s   sim %s" % (lab, " ".join("%.2f" % v for v in m_r[k]), " ".join("%.2f" % v for v in m_s[k])))
        print("   crest %.1f/%.1f   kurt low %.2f/%.2f   kurt high %.1f/%.1f   centroid %.0f/%.0f Hz   resonance prominence (150 Hz) %.1f/%.1f dB   (real/sim)" % (
            m_r["crest"], m_s["crest"], m_r["klow"], m_s["klow"], m_r["khigh"], m_s["khigh"], m_r["cent"], m_s["cent"], m_r["res"], m_s["res"]))
    if total:
        print("== mean octave distance %.1f dB over %d clips" % (np.mean(total), len(total)))


if __name__ == "__main__":
    main()
