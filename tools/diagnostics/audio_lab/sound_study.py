"""Order-tracking study of a rendered engine sound: what a recording of a real engine is checked against.

  python tools/diagnostics/audio_lab/sound_study.py <name>        # reads out/audio/<name>.wav and <name>_rpm.csv

The renders come from `audio_lab.py render --profile sweep --log` (rpm imposed, wide open) or `--profile hold --log`.
Writes <name>_study.png and prints a table:
  - the full band, 0-20 kHz (the lab's own plot stops at 4 kHz), with the engine orders drawn over it
  - the level of each engine order against rpm, in dB re the strongest one, so the harmonic shape is visible
  - tonal share: the energy within +-4% of a whole or half order against everything else. A real exhaust and intake carry a
    continuous (flow-noise) floor as well as orders; a render that is nearly all orders sounds like a synthesizer.
  - A-weighted level against rpm, and the slope in dB per doubling of rpm
Engine order e is e times the crank speed: for a four-stroke the firing order is cylinders / 2 (2 for a four-cylinder).
No measured recording of the engine is assumed; the orders are exact, the level and the noise ratio are what to compare
with a real recording's structure when one is supplied.
"""
import sys
from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402
import numpy as np  # noqa: E402
from scipy.signal import stft  # noqa: E402

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / "tools" / "diagnostics" / "out" / "audio"
RATE = 44100


def read_wav(path: Path) -> np.ndarray:
    raw = path.read_bytes()[44:]
    x = np.frombuffer(raw[: len(raw) // 4 * 4], dtype="<i2").astype(np.float64).reshape(-1, 2).mean(axis=1)
    return x / 32767.0


def a_weight_db(f: np.ndarray) -> np.ndarray:
    """IEC 61672 A-weighting, dB."""
    f2 = f ** 2
    ra = (12194.0 ** 2 * f2 ** 2) / ((f2 + 20.6 ** 2) * np.sqrt((f2 + 107.7 ** 2) * (f2 + 737.9 ** 2)) * (f2 + 12194.0 ** 2))
    return 20 * np.log10(np.maximum(ra, 1e-12)) + 2.0


def study(name: str, cylinders: int = 4) -> None:
    wav = OUT / f"{name}.wav"
    log = OUT / f"{name}_rpm.csv"
    x = read_wav(wav)
    t_log, rpm_log = np.loadtxt(log, delimiter=",", skiprows=1, unpack=True)
    nper = 8192
    f, t, Z = stft(x, RATE, nperseg=nper, noverlap=nper * 3 // 4)
    S = np.abs(Z) ** 2
    rpm = np.interp(t, t_log, rpm_log)
    firing = cylinders / 2.0
    orders = [firing * k for k in range(1, 9)]
    half_orders = [0.5, 1.0, 1.5]
    df = f[1] - f[0]

    def order_level(order: float) -> np.ndarray:
        out = np.zeros(len(t))
        for i, r in enumerate(rpm):
            fc = order * r / 60.0
            lo, hi = fc * 0.96, fc * 1.04
            band = (f >= lo) & (f <= hi) & (f < RATE / 2 - 100)
            out[i] = S[band, i].sum() if band.any() else 0.0
        return out

    levels = {o: order_level(o) for o in orders + [h for h in half_orders if h not in orders]}
    ref = max(v.max() for v in levels.values()) + 1e-20

    # tonal share: energy near any whole or half order (up to 40 x crank speed) against the total above 60 Hz
    tonal = np.zeros(len(t))
    total = np.zeros(len(t))
    for i, r in enumerate(rpm):
        mask = np.zeros(len(f), bool)
        for e in np.arange(0.5, 40.0, 0.5):
            fc = e * r / 60.0
            if fc < RATE / 2 - 100:
                mask |= (f >= fc * 0.96) & (f <= fc * 1.04)
        s = S[:, i]
        total[i] = s[f > 60].sum()
        tonal[i] = s[mask & (f > 60)].sum()
    share = tonal / (total + 1e-20)

    w = 10 ** (a_weight_db(np.maximum(f, 1.0)) / 10.0)
    la = 10 * np.log10((S * w[:, None]).sum(axis=0) * df + 1e-20)

    fig, ax = plt.subplots(3, 1, figsize=(12, 13), gridspec_kw={"height_ratios": [1.3, 1, 0.8]})
    ax[0].pcolormesh(t, f / 1000.0, 10 * np.log10(S + 1e-16), shading="auto", vmin=-130, vmax=-40, cmap="magma")
    ax[0].set_ylim(0, 20)
    for o in orders[:4]:
        ax[0].plot(t, o * rpm / 60.0 / 1000.0, color="cyan", lw=0.5, alpha=0.6)
    ax[0].set_ylabel("kHz")
    ax[0].set_title(f"{name}: full band, firing orders in cyan (x{firing:g} .. x{orders[3]:g} crank speed)")
    for o, v in levels.items():
        ax[1].plot(rpm, 10 * np.log10(v / ref + 1e-12), label=f"order {o:g}", lw=1.0 if o in orders else 0.6, ls="-" if o in orders else "--")
    ax[1].set_xlabel("rpm")
    ax[1].set_ylabel("dB re the strongest order")
    ax[1].set_ylim(-70, 3)
    ax[1].legend(ncol=4, fontsize=7)
    ax[1].grid(alpha=0.3)
    ax[2].plot(rpm, share, label="tonal share (orders)")
    ax[2].plot(rpm, (la - la.max()) / 60.0 + 1.0, label="A-weighted level (right-hand scale as dB re max / 60 + 1)")
    ax[2].set_xlabel("rpm")
    ax[2].set_ylim(0, 1.05)
    ax[2].legend(fontsize=7)
    ax[2].grid(alpha=0.3)
    plt.tight_layout()
    png = OUT / f"{name}_study.png"
    plt.savefig(png, dpi=105)
    plt.close(fig)

    print(f"plotted {png}")
    print(f"{'rpm':>7s} {'firing Hz':>9s} {'tonal':>6s} {'LA dB':>7s}   order levels (dB re strongest): " + " ".join(f"{o:>6g}" for o in levels))
    for target in np.linspace(rpm.min(), rpm.max(), 9):
        i = int(np.argmin(np.abs(rpm - target)))
        print(f"{rpm[i]:7.0f} {firing * rpm[i] / 60:9.0f} {share[i]:6.2f} {la[i]:7.1f}   " +
              " ".join(f"{10 * np.log10(levels[o][i] / ref + 1e-12):6.1f}" for o in levels))
    lo, hi = rpm.min(), rpm.max()
    if hi > lo * 1.5:
        i0, i1 = int(np.argmin(np.abs(rpm - lo * 1.15))), int(np.argmin(np.abs(rpm - hi * 0.9)))
        slope = (la[i1] - la[i0]) / np.log2(rpm[i1] / rpm[i0])
        print(f"A-weighted level slope: {slope:+.1f} dB per doubling of rpm (from {rpm[i0]:.0f} to {rpm[i1]:.0f})")
    print(f"tonal share: mean {share.mean():.2f}, at the top {share[-max(len(share) // 10, 1):].mean():.2f}")
    # energy by band, as the Honda R&D radiation study reports it for an inline-four motorcycle engine (engine structure only,
    # intake and exhaust excluded): below 1 kHz 22 %, 1-2 kHz 31 %, above 2 kHz 47 % (Technical Review Vol.18 No.1, 2006, Fig. 1).
    # Read it on the layers-only stem: that is the part of the sound that stands for the engine's own radiation.
    sums = S[f > 60].sum(axis=1)
    freqs = f[f > 60]
    all_e = sums.sum() + 1e-30
    print("energy by band: <1 kHz %.0f %%, 1-2 kHz %.0f %%, >2 kHz %.0f %%   (Honda, engine structure: 22 / 31 / 47)" % (
        100 * sums[freqs < 1000].sum() / all_e, 100 * sums[(freqs >= 1000) & (freqs < 2000)].sum() / all_e, 100 * sums[freqs >= 2000].sum() / all_e))
    # spectral tilt of the continuous part: level at 1 kHz band against 4 kHz band, from the time-averaged spectrum
    mean_spec = S.mean(axis=1)
    def band(lo, hi):
        return 10 * np.log10(mean_spec[(f >= lo) & (f < hi)].sum() + 1e-30)
    print("band levels, time-averaged (dB, arbitrary ref): 100-500 Hz %.1f, 0.5-1 kHz %.1f, 1-2 kHz %.1f, 2-4 kHz %.1f, 4-8 kHz %.1f, 8-16 kHz %.1f" % (
        band(100, 500), band(500, 1000), band(1000, 2000), band(2000, 4000), band(4000, 8000), band(8000, 16000)))


if __name__ == "__main__":
    study(sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 4)
