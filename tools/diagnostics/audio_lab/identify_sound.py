"""Labels what happens in an engine recording, and guesses what engine it is.

  python tools/diagnostics/audio_lab/identify_sound.py REC.wav [--json OUT.json] [--cut DIR] [--refs]
  python tools/diagnostics/audio_lab/identify_sound.py --add-ref NAME REC.wav T0 T1     (stores an idle spectrum in identify_refs.json)

Actions: key-on whine (a narrow tone near 2 to 4.5 kHz, no engine pulses), clicks (short broadband transients; a run of them is a throttle slam series),
start (the first second of an engine run), idle, rev (pulse rate well above the run's idle), shut-off (the last stretch of a run), quiet/noise.
Engine: the idle repeat rate in Hz and the cylinder counts it allows for a four-stroke idling at 700 to 1,800 rpm (the rate is cylinders x rpm / 120 for a
multi, so it cannot give the count alone; counting pulses per cycle was tried and failed), and with --refs the closest stored idle spectra (the distance is shown beside the distance between two takes of the same bike
where known). The thresholds were set on three of the owner's phone recordings (Cbr, Cbr2, Vario); other mics and rooms may need them moved (the constants below).
"""
import argparse
import json
import os

import numpy as np
import soundfile as sf
from scipy.ndimage import median_filter
from scipy.signal import butter, hilbert, sosfiltfilt, stft

SR = 44100
WIN_S, HOP_S = 0.5, 0.25
PULSE_MIN = float(os.environ.get("ID_PULSE_MIN", 0.30))  # autocorrelation peak / zero lag of the 50-400 Hz envelope: above this the window has an engine
PERIOD_RANGE_S = (0.012, 0.16)  # firing period: 750 to 10,000 firings per minute
WHINE_DB = float(os.environ.get("ID_WHINE_DB", 18.0))  # tone peak over the 1.5 to 6 kHz median
CLICK_DB = float(os.environ.get("ID_CLICK_DB", 14.0))  # transient over the local 0.5 s median of the 5 to 9.5 kHz envelope
REV_FACTOR = 1.35
LOUD_BELOW_DB = float(os.environ.get("ID_LOUD_BELOW_DB", 14.0))  # an engine window is within this of the recording's 95th-percentile level: in these takes the running engine is the loudest thing
LOW_OVER_HIGH_DB = float(os.environ.get("ID_LOW_OVER_HIGH_DB", 10.0))  # an engine run has its 50 to 400 Hz band this far over its 1 to 6 kHz band; slams, clicks and handling mostly do not
REFS_FILE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "identify_refs.json")
BAND_EDGES = 63.0 * 2.0 ** (np.arange(0, 22) / 3.0)  # 1/3 octave, 63 Hz to 8 kHz


def load(path):
    x, sr = sf.read(path)
    x = x if x.ndim == 1 else x.mean(1)
    assert sr == SR, "expects 44.1 kHz (convert first)"
    return x


def band_env(x, lo, hi, smooth_hz):
    sos = butter(4, [lo, hi], "bandpass", fs=SR, output="sos")
    e = np.abs(hilbert(sosfiltfilt(sos, x)))
    return sosfiltfilt(butter(2, smooth_hz, fs=SR, output="sos"), e)


def pulse(env_seg):
    """strength and period (s) of the strongest repeat in the envelope within PERIOD_RANGE_S"""
    e = env_seg - env_seg.mean()
    if e.std() < 1e-9:
        return 0.0, 0.0
    n = 1 << (2 * len(e) - 1).bit_length()
    ac = np.fft.irfft(np.abs(np.fft.rfft(e, n)) ** 2)[:len(e)]
    ac = ac / ac[0]
    lo, hi = int(PERIOD_RANGE_S[0] * SR), min(int(PERIOD_RANGE_S[1] * SR), len(ac) - 1)
    seg = ac[lo:hi]
    top = float(seg.max())
    # the shortest repeat that is nearly as strong as the strongest: the autocorrelation peaks again at 2, 3 ... periods, and a noisy one can win
    peaks = [i for i in range(1, len(seg) - 1) if seg[i] >= seg[i - 1] and seg[i] > seg[i + 1] and seg[i] >= 0.8 * top]
    k = lo + (peaks[0] if peaks else int(np.argmax(seg)))
    return float(ac[k]), k / SR


def click_times(x):
    env = band_env(x, 5000, 9500, 400)
    step = int(0.005 * SR)
    e = 20 * np.log10(np.maximum(env[::step], 1e-9))
    med = median_filter(e, size=101, mode="nearest")
    hit = (e - med) > CLICK_DB
    times = []
    for i in np.flatnonzero(hit):
        t = i * step / SR
        if not times or t - times[-1] > 0.08:
            times.append(t)
    return times


def windows(x):
    env = band_env(x, 50, 400, 150)
    hf = click_times(x)
    f, t, Z = stft(x, SR, nperseg=8192, noverlap=6144)
    P = 20 * np.log10(np.abs(Z) + 1e-12)
    band = (f > 2000) & (f < 4500)
    ref = (f > 1500) & (f < 6000)
    rows = []
    n = int((len(x) / SR - WIN_S) / HOP_S) + 1
    for i in range(n):
        a, b = i * HOP_S, i * HOP_S + WIN_S
        seg = env[int(a * SR):int(b * SR)]
        strength, period = pulse(seg)
        cols = (t >= a) & (t < b)
        spec = P[:, cols].mean(1) if cols.any() else np.full(len(f), -120.0)
        whine = float(spec[band].max() - np.median(spec[ref]))
        clicks = sum(1 for c in hf if a <= c < b)
        rows.append({"t0": a + (0.0 if i == 0 else WIN_S / 2 - HOP_S / 2), "t1": b - (0.0 if i == n - 1 else WIN_S / 2 - HOP_S / 2), "strength": strength, "period": period, "whine_db": whine, "clicks": clicks, "low_over_high_db": float(spec[(f > 50) & (f < 400)].mean() - spec[(f > 1000) & (f < 6000)].mean()),
                     "rms_db": float(20 * np.log10(np.sqrt(np.mean(x[int(a * SR):int(b * SR)] ** 2)) + 1e-9))})
    return rows


def classify(rows):
    loud = float(np.percentile([r["rms_db"] for r in rows], 95)) - LOUD_BELOW_DB
    for r in rows:
        engine = r["strength"] >= PULSE_MIN and r["rms_db"] >= loud and r["low_over_high_db"] >= LOW_OVER_HIGH_DB and r["whine_db"] < WHINE_DB
        r["label"] = "engine" if engine else ("key-on whine" if r["whine_db"] >= WHINE_DB else ("click" if r["clicks"] else "quiet/noise"))
    # a single odd window inside a run takes the labels around it
    for i in range(1, len(rows) - 1):
        if rows[i - 1]["label"] == rows[i + 1]["label"] != rows[i]["label"]:
            rows[i]["label"] = rows[i - 1]["label"]
    # a gap of up to three windows inside a run (a blip's peak, a loud click) is still the same run, so it does not restart a "start"
    i = 0
    while i < len(rows):
        if rows[i]["label"] == "engine":
            j = i + 1
            while j < len(rows) and rows[j]["label"] != "engine" and j - i <= 3:
                j += 1
            before = 0
            while i - before >= 0 and rows[i - before]["label"] == "engine":
                before += 1
            after = 0
            while j + after < len(rows) and rows[j + after]["label"] == "engine":
                after += 1
            if j < len(rows) and rows[j]["label"] == "engine" and j > i + 1 and before >= 4 and after >= 4:
                for k in range(i + 1, j):
                    rows[k]["label"] = "engine"
                    rows[k]["period"] = rows[i]["period"]
            i = max(j, i + 1)
        else:
            i += 1
    return rows


def segments(rows):
    segs = []
    for r in rows:
        if segs and segs[-1]["label"] == r["label"]:
            segs[-1]["t1"] = r["t1"]
            segs[-1]["periods"].append(r["period"] if r["label"] == "engine" else 0.0)
            segs[-1]["clicks"] += r["clicks"]
        else:
            segs.append({"label": r["label"], "t0": r["t0"], "t1": r["t1"], "periods": [r["period"] if r["label"] == "engine" else 0.0], "clicks": r["clicks"]})
    return segs


def refine_engine(segs, rows):
    """split each engine run into start, idle, rev and shut-off"""
    out = []
    runs = [s for s in segs if s["label"] == "engine" and s["t1"] - s["t0"] >= 1.0]
    rate = {}
    for s in runs:
        rr = [r for r in rows if s["t0"] <= r["t0"] < s["t1"] and r["label"] == "engine"]
        rate.update({id(r): 1.0 / r["period"] for r in rr if r["period"] > 0})
    all_rates = sorted(rate.values())
    idle_rate = float(np.median(all_rates[:max(len(all_rates) // 2, 1)])) if all_rates else 0.0
    for s in segs:
        if s["label"] != "engine" or s["t1"] - s["t0"] < 1.0:
            out.append(dict(s, label=s["label"] if s["label"] != "engine" else "quiet/noise"))
            continue
        rr = [r for r in rows if s["t0"] <= r["t0"] < s["t1"]]
        start_end = s["t0"] + 1.0
        for k, r in enumerate(rr):
            hz = 1.0 / r["period"] if r["period"] > 0 else 0.0
            if r["t0"] < start_end:
                lab = "start"
            elif k >= len(rr) - 2 and hz < 0.8 * idle_rate:
                lab = "shut-off"
            elif hz > REV_FACTOR * idle_rate:
                lab = "rev"
            else:
                lab = "idle"
            if out and out[-1]["label"] == lab and abs(out[-1]["t1"] - r["t1"] + HOP_S) < 1e-6:
                out[-1]["t1"] = r["t1"]
                out[-1]["periods"].append(r["period"])
            elif out and out[-1]["label"] == lab and out[-1]["t1"] >= r["t0"] - 1e-6:
                out[-1]["t1"] = r["t1"]
                out[-1]["periods"].append(r["period"])
            else:
                out.append({"label": lab, "t0": r["t0"], "t1": r["t1"], "periods": [r["period"]], "clicks": 0})
    return out, idle_rate


def band_profile(x):
    from scipy.signal import welch
    f, p = welch(sosfiltfilt(butter(4, 45, "highpass", fs=SR, output="sos"), x), SR, nperseg=16384, noverlap=12288)
    b = np.array([p[(f >= lo) & (f < hi)].sum() for lo, hi in zip(BAND_EDGES[:-1], BAND_EDGES[1:])]) + 1e-20
    d = 10 * np.log10(b)
    return (d - d.max()).tolist()


def cylinder_candidates(idle_hz):
    out = []
    for n in (1, 2, 3, 4, 5, 6, 8, 10, 12, 16):
        rpm = idle_hz * 120.0 / n
        if 700 <= rpm <= 1800:
            out.append("%d cylinders (idle %.0f rpm)" % (n, rpm))
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("wav", nargs="?")
    ap.add_argument("--json")
    ap.add_argument("--cut")
    ap.add_argument("--refs", action="store_true")
    ap.add_argument("--add-ref", nargs=4, metavar=("NAME", "WAV", "T0", "T1"))
    a = ap.parse_args()
    if a.add_ref:
        name, path, t0, t1 = a.add_ref
        x = load(path)[int(float(t0) * SR):int(float(t1) * SR)]
        refs = json.load(open(REFS_FILE)) if os.path.exists(REFS_FILE) else {}
        refs[name] = band_profile(x)
        json.dump(refs, open(REFS_FILE, "w"))
        print("stored %s (%d refs)" % (name, len(refs)))
        return
    x = load(a.wav)
    rows = classify(windows(x))
    segs, idle_rate = refine_engine(segments(rows), rows)
    print("%-14s %7s %7s  %s" % ("action", "from s", "to s", "detail"))
    manifest = []
    for s in segs:
        det = ""
        pr = [p for p in s["periods"] if p > 0]
        if pr:
            hz = 1.0 / np.median(pr)
            det = "firing %.1f Hz = %.0f rpm if single-cylinder four-stroke" % (hz, hz * 120.0)
        if s["label"] == "click":
            det = "%d clicks" % s["clicks"]
        print("%-14s %7.2f %7.2f  %s" % (s["label"], s["t0"], s["t1"], det))
        manifest.append({"label": s["label"], "start": round(s["t0"], 2), "end": round(s["t1"], 2)})
    print()
    if idle_rate > 0:
        print("idle pattern repeats at %.1f Hz. That is the firing rate for one cylinder, or the full-cycle rate for a multi (cylinders x rpm / 120)." % idle_rate)
        print("  four-stroke candidates idling at 700 to 1,800 rpm: %s" % ("; ".join(cylinder_candidates(idle_rate)) or "none"))
        print("  the cylinder count is NOT reliable from one recording: counting pulses per cycle failed on a single (3 found) and a twin (5 found). Compare with --refs.")
        print("  a two-stroke fires every turn: this rate would be %.0f rpm" % (idle_rate * 60))
        if a.refs and os.path.exists(REFS_FILE):
            idle = [s for s in segs if s["label"] == "idle"]
            if idle:
                s = max(idle, key=lambda q: q["t1"] - q["t0"])
                prof = np.array(band_profile(x[int(s["t0"] * SR):int(s["t1"] * SR)]))
                refs = json.load(open(REFS_FILE))
                dist = sorted((float(np.mean(np.abs(prof - np.array(v)))), k) for k, v in refs.items())
                print("closest stored idle spectra (mean dB distance over 63 Hz to 8 kHz; two takes of one bike are usually within about 5 to 8 dB):")
                for d, k in dist[:3]:
                    print("  %-24s %5.1f dB" % (k, d))
    else:
        print("no engine run found")
    if a.json:
        json.dump(manifest, open(a.json, "w"), indent=1)
    if a.cut:
        os.makedirs(a.cut, exist_ok=True)
        for i, m in enumerate(manifest):
            seg = x[int(m["start"] * SR):int(m["end"] * SR)]
            if len(seg) > 2048:
                fade = np.minimum(np.minimum(np.arange(len(seg)), np.arange(len(seg))[::-1]) / 220.0, 1.0)  # 5 ms fades so a cut does not click
                sf.write(os.path.join(a.cut, "%02d_%s.wav" % (i, m["label"].replace("/", "_").replace(" ", "_"))), seg * fade, SR)


main()
