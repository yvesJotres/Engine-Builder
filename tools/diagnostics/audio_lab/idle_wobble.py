"""What oscillates in an idle render: the engine rpm (ECU idle hunting), the level (leveler pumping or beating), or a tone's pitch.

Reads <name>.wav and <name>_rpm.csv (render with --log), prints the rpm range and its dominant oscillation frequency, the level
envelope's dominant modulation frequency and depth, and the pitch wander of the strongest tone between 600 Hz and 1.2 kHz.
Run: python tools/diagnostics/audio_lab/idle_wobble.py <name>
"""
import sys
from pathlib import Path

import numpy as np
from scipy.signal import stft

OUT = Path(__file__).resolve().parents[1] / "out" / "audio"


def dominant(x, rate, lo=0.3, hi=20.0):
    x = x - x.mean()
    spec = np.abs(np.fft.rfft(x * np.hanning(len(x))))
    f = np.fft.rfftfreq(len(x), 1.0 / rate)
    sel = (f >= lo) & (f <= hi)
    i = np.argmax(spec[sel])
    return f[sel][i], spec[sel][i] / max(spec[sel].mean(), 1e-12)


def main():
    name = sys.argv[1]
    raw = (OUT / f"{name}.wav").read_bytes()[44:]
    x = np.frombuffer(raw[: len(raw) // 4 * 4], dtype="<i2").astype(np.float64).reshape(-1, 2).mean(axis=1) / 32767.0
    sr = 44100
    csv = np.loadtxt(OUT / f"{name}_rpm.csv", delimiter=",", skiprows=1)
    t, rpm = csv[:, 0], csv[:, 1]
    keep = t > 2.0
    t, rpm = t[keep], rpm[keep]
    dt = np.median(np.diff(t))
    print("rpm after 2 s: min %.0f, mean %.0f, max %.0f, std %.0f" % (rpm.min(), rpm.mean(), rpm.max(), rpm.std()))
    f, ratio = dominant(rpm, 1.0 / dt)
    print("rpm oscillates mostly at %.2f Hz (%.1f times the average spectrum level), period %.2f s" % (f, ratio, 1.0 / f if f else 0))
    # level envelope: rms in 20 ms windows
    win = int(0.02 * sr)
    n = len(x) // win
    env = np.sqrt((x[: n * win].reshape(n, win) ** 2).mean(axis=1))
    env = env[int(2.0 / 0.02):]
    fe, re = dominant(env, 1.0 / 0.02)
    depth = (np.percentile(env, 95) - np.percentile(env, 5)) / np.mean(env)
    print("level envelope modulates mostly at %.2f Hz (%.1f times average), depth (95th-5th)/mean %.2f" % (fe, re, depth))
    # pitch wander of the strongest line in 600-1200 Hz (the mechanical whine region)
    fr, tt, Z = stft(x, sr, nperseg=8192, noverlap=6144)
    P = np.abs(Z)
    sel = (fr > 600) & (fr < 1200)
    peak = fr[sel][np.argmax(P[sel], axis=0)]
    k = tt > 2.0
    print("strongest line in 600-1200 Hz: median %.0f Hz, range %.0f..%.0f Hz" % (np.median(peak[k]), peak[k].min(), peak[k].max()))
    fig_path = OUT / f"{name}_wobble.png"
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    fig, ax = plt.subplots(3, 1, figsize=(11, 8), sharex=True)
    ax[0].plot(csv[:, 0], csv[:, 1])
    ax[0].set_ylabel("rpm")
    ax[1].plot(np.arange(len(env)) * 0.02 + 2.0, 20 * np.log10(env + 1e-9))
    ax[1].set_ylabel("level dBFS (20 ms)")
    ax[2].plot(tt, peak, ".", ms=2)
    ax[2].set_ylabel("strongest line 600-1200 Hz")
    ax[2].set_xlabel("s")
    fig.tight_layout()
    fig.savefig(fig_path, dpi=90)
    print("wrote", fig_path)


main()
