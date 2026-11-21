"""Compare a real engine recording with a render of the sim, side by side: firing pattern, order levels, band balance, spectrograms.

  python tools/diagnostics/audio_lab/compare_real.py REAL.wav SIM.wav --real-span 2 6 --sim-span 5 8 --cylinders 2 --name ninja300_idle

Both clips are mixed to mono and compared on shape only: a phone recording has automatic gain and an unknown distance, so levels
are normalised (each clip's own total energy) and no absolute dB is compared. Writes tools/diagnostics/out/audio/<name>_compare.png
and prints the table. The real clip should come from tools/audio_convert.py (mono WAV).
"""
import argparse
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402
import numpy as np  # noqa: E402
import soundfile as sf  # noqa: E402
from scipy.signal import butter, find_peaks, hilbert, sosfiltfilt, spectrogram, welch  # noqa: E402

OUT = Path(__file__).resolve().parents[1] / "out" / "audio"
BANDS = [(20, 100), (100, 300), (300, 1000), (1000, 3000), (3000, 9000)]


def load(path, span):
    x, sr = sf.read(path)
    if x.ndim > 1:
        x = x.mean(axis=1)
    return x[int(span[0] * sr):int(span[1] * sr)], sr


def firing(x, sr):
    """Cycle rate from the low-band envelope, and the gaps between its peaks (the firing pattern)."""
    env = np.abs(hilbert(sosfiltfilt(butter(4, [40, 300], btype="band", fs=sr, output="sos"), x)))
    env = np.convolve(env, np.ones(int(0.0025 * sr)) / int(0.0025 * sr), "same")
    e = env[::50] - env[::50].mean()
    r = sr / 50
    ac = np.correlate(e, e, "full")[len(e) - 1:]
    lo, hi = int(r / 60), int(r / 4)
    cyc = r / (lo + int(np.argmax(ac[lo:hi])))  # strongest repetition: one four-stroke cycle for an uneven twin
    pk, _ = find_peaks(env, height=0.5 * env.max(), distance=int(0.008 * sr))
    gaps = np.diff(pk) / sr * 1000
    return cyc, gaps


def band_shares(x, sr):
    f, p = welch(x, sr, nperseg=8192)
    tot = p[(f >= 20) & (f < 9000)].sum()
    return [100 * p[(f >= a) & (f < b)].sum() / tot for a, b in BANDS], float((f * p)[(f >= 20) & (f < 9000)].sum() / tot)


def orders(x, sr, crank_hz, n=12):
    """Level of each multiple of the crank speed (0.5, 1, 1.5 ... n) in dB re the strongest, from a long FFT."""
    f, p = welch(x, sr, nperseg=1 << 16)
    out = {}
    for k in np.arange(0.5, n + 0.01, 0.5):
        c = k * crank_hz
        m = (f > c * 0.97) & (f < c * 1.03)
        out[k] = 10 * np.log10(p[m].max() + 1e-18)
    top = max(out.values())
    return {k: v - top for k, v in out.items()}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("real")
    ap.add_argument("sim")
    ap.add_argument("--real-span", nargs=2, type=float, default=[2, 6])
    ap.add_argument("--sim-span", nargs=2, type=float, default=[4, 8])
    ap.add_argument("--cylinders", type=int, default=2)
    ap.add_argument("--name", default="compare")
    a = ap.parse_args()
    clips = {"REAL": load(a.real, a.real_span), "SIM": load(a.sim, a.sim_span)}
    res = {}
    for k, (x, sr) in clips.items():
        cyc, gaps = firing(x, sr)
        rpm = cyc * 120.0  # one cycle = two crank turns
        sh, cen = band_shares(x, sr)
        res[k] = dict(x=x, sr=sr, cyc=cyc, rpm=rpm, gaps=gaps, shares=sh, centroid=cen, orders=orders(x, sr, rpm / 60.0))
    print(f"{'':28s}{'REAL':>10s}{'SIM':>10s}")
    print(f"{'cycle rate (per s)':28s}{res['REAL']['cyc']:10.2f}{res['SIM']['cyc']:10.2f}")
    print(f"{'idle rpm (cycle x 120)':28s}{res['REAL']['rpm']:10.0f}{res['SIM']['rpm']:10.0f}")
    for k in res:
        g = res[k]["gaps"]
        short, long_ = g[g < 0.4 * (1000 / res[k]["cyc"])], g[g >= 0.4 * (1000 / res[k]["cyc"])]
        res[k]["short"] = float(np.median(short)) if len(short) else float("nan")
        res[k]["long"] = float(np.median(long_)) if len(long_) else float("nan")
        res[k]["per_cycle"] = len(g) / max(res[k]["cyc"] * len(res[k]["x"]) / res[k]["sr"], 1) + 1
    print(f"{'short gap within a burst ms':28s}{res['REAL']['short']:10.1f}{res['SIM']['short']:10.1f}")
    print(f"{'long gap between bursts ms':28s}{res['REAL']['long']:10.1f}{res['SIM']['long']:10.1f}")
    print(f"{'peaks per cycle':28s}{res['REAL']['per_cycle']:10.1f}{res['SIM']['per_cycle']:10.1f}")
    print("\nenergy share by band (% of 20 Hz to 9 kHz)")
    for i, (lo, hi) in enumerate(BANDS):
        print(f"{lo:>5d}-{hi:<5d} Hz{'':14s}{res['REAL']['shares'][i]:10.1f}{res['SIM']['shares'][i]:10.1f}")
    print(f"{'spectral centroid Hz':28s}{res['REAL']['centroid']:10.0f}{res['SIM']['centroid']:10.0f}")
    print("\ncrank-order level, dB re the strongest order")
    for k in res["REAL"]["orders"]:
        print(f"order {k:4.1f}{'':20s}{res['REAL']['orders'][k]:10.1f}{res['SIM']['orders'][k]:10.1f}")

    fig, ax = plt.subplots(3, 2, figsize=(15, 11), gridspec_kw={"height_ratios": [2.2, 1, 1.2]})
    for j, k in enumerate(("REAL", "SIM")):
        x, sr = res[k]["x"], res[k]["sr"]
        f, t, S = spectrogram(x, sr, nperseg=2048, noverlap=1792)
        db = 10 * np.log10(S + 1e-14)
        ax[0, j].pcolormesh(t, f, db, vmin=db.max() - 80, vmax=db.max(), cmap="magma", shading="auto")
        ax[0, j].set_yscale("symlog", linthresh=200)
        ax[0, j].set_ylim(20, 10000)
        ax[0, j].set_title(f"{k}  (~{res[k]['rpm']:.0f} rpm)")
        ax[0, j].set_ylabel("Hz")
        w = x[: int(0.5 * sr)]
        ax[1, j].plot(np.arange(len(w)) / sr, w / np.abs(x).max(), lw=0.6)
        ax[1, j].set_xlim(0, 0.5)
        ax[1, j].set_ylim(-1, 1)
        ax[1, j].set_title("first 0.5 s of the span: the firing pattern")
        f2, p2 = welch(x, sr, nperseg=1 << 14)
        ax[2, j].semilogx(f2, 10 * np.log10(p2 / p2[(f2 > 20) & (f2 < 9000)].sum() + 1e-18))
        ax[2, j].set_xlim(20, 10000)
        ax[2, j].set_title("spectrum, shape only (normalised to its own energy)")
        ax[2, j].set_xlabel("Hz")
        ax[2, j].grid(alpha=0.3, which="both")
    ymin = min(a_.get_ylim()[0] for a_ in ax[2])
    ymax = max(a_.get_ylim()[1] for a_ in ax[2])
    for a_ in ax[2]:
        a_.set_ylim(ymin, ymax)
    fig.tight_layout()
    OUT.mkdir(parents=True, exist_ok=True)
    path = OUT / f"{a.name}_compare.png"
    fig.savefig(path, dpi=110)
    print("\nwrote", path)


if __name__ == "__main__":
    main()
