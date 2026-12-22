"""Similarity of a sim render to a real recording, in percent, with a ceiling and a floor to read it against.

  python tools/diagnostics/audio_lab/similarity.py

Every number is 0 to 100. Loudness never counts (the phone gain is unknown); each signal is high-passed at 45 Hz and low-passed at 9.5 kHz like the recordings.
  overlap   share of the spectral energy that sits in the same place: sum of min(p, q) over 1/6-octave bands (63 Hz to 8 kHz) of the energy normalised to 1 (1 minus the
            total-variation distance of the two distributions).
  within3   share of the 1/3-octave bands (63 Hz to 8 kHz) whose level, against the loudest band, is within 3 dB of the real one: how much of the spectrum is right.
  profile   correlation of the two band-level curves in dB, kept for reference only: it saturates (a different bike scores 76 to 89), so it is not in core.
  texture   how alike the pulse sharpness is: min/max of the raw kurtosis, once for 40 Hz to 1 kHz and once for 1 to 6 kHz.
  pitch     firing-cycle period, min/max (idle clips only: the rev speed is a path, not a level).
  cycle     correlation of the cycle-averaged pulse envelope (40 to 500 Hz) at its best circular shift (idle clips only).
core is the mean of overlap, within3 and the two textures; it is defined for every row. with timing adds pitch and cycle where they exist.
Ceiling: the real clip first half against its second half, and against a different real take at the same mic. Floor: a different bike sim through the same chain.
"""
import numpy as np
import soundfile as sf
from scipy.signal import butter, hilbert, sosfiltfilt, welch
from scipy.stats import kurtosis

SR = 44100
REF = "tools/diagnostics/out/ninja_ref/"
AUD = "tools/diagnostics/out/audio/"
EDGES = 63.0 * 2.0 ** (np.arange(0, 43) / 6.0)  # 1/6 octave, 63 Hz to about 8 kHz
EDGES3 = 63.0 * 2.0 ** (np.arange(0, 22) / 3.0)  # 1/3 octave
COLS = ["overlap", "within3", "profile", "texture low", "texture high", "pitch", "cycle", "core", "with timing"]


def load(path, a, b):
    x, sr = sf.read(path)
    x = x if x.ndim == 1 else x.mean(1)
    assert sr == SR
    x = x[int(a * sr):int(b * sr)]
    return sosfiltfilt(butter(4, 9500, "lowpass", fs=SR, output="sos"), sosfiltfilt(butter(4, 45, "highpass", fs=SR, output="sos"), x))


def bands(x):
    f, p = welch(x, SR, nperseg=16384, noverlap=12288)
    return np.array([p[(f >= lo) & (f < hi)].sum() for lo, hi in zip(EDGES[:-1], EDGES[1:])]) + 1e-20


def bands3(x):
    f, p = welch(x, SR, nperseg=16384, noverlap=12288)
    return np.array([p[(f >= lo) & (f < hi)].sum() for lo, hi in zip(EDGES3[:-1], EDGES3[1:])]) + 1e-20


def cycle(x):
    env = np.abs(hilbert(sosfiltfilt(butter(4, [40, 500], "bandpass", fs=SR, output="sos"), x)))
    env = sosfiltfilt(butter(2, 80, fs=SR, output="sos"), env)
    e = env - env.mean()
    ac = np.correlate(e, e, "full")[len(e) - 1:]
    lo, hi = int(0.05 * SR), int(0.14 * SR)
    period = lo + int(np.argmax(ac[lo:hi]))
    segs, i = [], 0
    while i + period <= len(env):
        segs.append(np.interp(np.linspace(0, period - 1, 360), np.arange(period), env[i:i + period]))
        i += period
    avg = np.mean(segs, axis=0)
    return period / SR, avg / avg.max()


def compare(r, s, timing):
    br, bs = bands(r), bands(s)
    out = {"overlap": float(np.minimum(br / br.sum(), bs / bs.sum()).sum())}
    lr, ls = 10 * np.log10(bands3(r)), 10 * np.log10(bands3(s))
    out["within3"] = float(np.mean(np.abs((lr - lr.max()) - (ls - ls.max())) <= 3.0))
    out["profile"] = max(0.0, float(np.corrcoef(10 * np.log10(br), 10 * np.log10(bs))[0, 1]))
    for key, band in (("texture low", (40, 1000)), ("texture high", (1000, 6000))):
        sos = butter(4, band, "bandpass", fs=SR, output="sos")
        kr, ks = kurtosis(sosfiltfilt(sos, r)) + 3.0, kurtosis(sosfiltfilt(sos, s)) + 3.0
        out[key] = float(min(kr, ks) / max(kr, ks))
    out["core"] = float(np.mean([out["overlap"], out["within3"], out["texture low"], out["texture high"]]))
    if timing:
        pr, ar = cycle(r)
        ps, as_ = cycle(s)
        out["pitch"] = float(min(pr, ps) / max(pr, ps))
        out["cycle"] = max(0.0, float(max(np.corrcoef(ar, np.roll(as_, k))[0, 1] for k in range(360))))
        out["with timing"] = float(np.mean([out["overlap"], out["within3"], out["texture low"], out["texture high"], out["pitch"], out["cycle"]]))
    return out


def show(label, m):
    print("  %-46s %s" % (label, " ".join(("%7.0f" % (100 * m[c])) if c in m else "      -" for c in COLS)))


SIM_PAIR = [("SIM shipped", "e_F1_%s.wav"), ("SIM original (panel defaults, no measured IR)", "s_orig_%s.wav")]
FLOORS = [("floor: YZF-R1M sim", "s_yamaha_yzf_r1m_%s.wav"), ("floor: CBR150R sim", "s_honda_cbr150r_%s.wav")]
CLIPS = [
    # name, real file, real window, timing metrics?, sim key, sim window, ceiling windows, other real take
    ("IDLE, mic at the exhaust", "ninja-300-idle-exhaust.wav", (0.3, 5.9), True, "idle_ex", (1.0, 5.9), ((0.3, 3.1), (3.1, 5.9)), ("ninja-300-light-rev.wav", (0.2, 4.4))),
    ("LIGHT REV, mic at the exhaust", "ninja-300-light-rev.wav", (0.2, 4.4), False, "rev", (0.2, 4.4), ((0.2, 2.3), (2.3, 4.4)), ("ninja-300-idle-exhaust.wav", (0.3, 5.9))),
    ("IDLE, mic at the engine", "ninja-300-idle-engine.wav", (0.1, 1.85), True, "idle_eng", (1.0, 2.75), ((0.1, 0.97), (0.97, 1.85)), None),
]


def main():
    print("similarity to the real recording, percent" + " " * 6 + " ".join("%7s" % c.replace("texture ", "tex ") for c in COLS))
    summary = {}
    for name, real_file, win, timing, key, sim_win, halves, other in CLIPS:
        print("\n" + name)
        r = load(REF + real_file, *win)
        row = {}
        for label, pattern in SIM_PAIR:
            m = compare(r, load(AUD + pattern % key, *sim_win), timing)
            show(label, m)
            row[label] = m["core"]
        if key != "rev":
            for label, pattern in FLOORS:
                m = compare(r, load(AUD + pattern % key.replace("idle_ex", "idle_ex"), *sim_win), timing)
                show(label, m)
                row[label] = m["core"]
        m = compare(load(REF + real_file, *halves[0]), load(REF + real_file, *halves[1]), timing)
        show("ceiling: real first half vs second half", m)
        row["ceiling: halves"] = m["core"]
        if other:
            m = compare(r, load(REF + other[0], *other[1]), False)
            show("ceiling: a different real take (%s)" % other[0].replace("ninja-300-", "").replace(".wav", ""), m)
            row["ceiling: other take"] = m["core"]
        summary[name] = row
    print("\ncore score as a share of the way from the floor bike to a different real take of the same bike (0 = other bike, 100 = another real take):")
    for name, row in summary.items():
        floors = [v for k, v in row.items() if k.startswith("floor")]
        if not floors or "ceiling: other take" not in row:
            print("  %-34s not defined (no other-bike render or no second real take at this mic)" % name)
            continue
        lo, hi = float(np.mean(floors)), row["ceiling: other take"]
        for k in ("SIM shipped", "SIM original (panel defaults, no measured IR)"):
            print("  %-34s %-46s %5.0f%%" % (name, k, 100 * (row[k] - lo) / (hi - lo)))


if __name__ == "__main__":
    main()
