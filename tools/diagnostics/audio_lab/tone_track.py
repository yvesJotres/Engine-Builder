"""Finds a narrow tone in a render and tracks its frequency against time and rpm.
Usage: python tone_track.py <wav> [<rpm csv>] [fmin fmax]
Per frame it takes the strongest peak between fmin and fmax (default 1 kHz to the Nyquist) and its prominence: peak level over the median level of the band
around it (+-300 Hz). A prominence above about 15 dB is a tone, not noise. Prints frames where a tone is present, grouped by time."""
import sys, wave
import numpy as np

def read(path):
    with wave.open(path, "rb") as w:
        n, ch, sw, sr = w.getnframes(), w.getnchannels(), w.getsampwidth(), w.getframerate()
        raw = w.readframes(n)
    a = np.frombuffer(raw, dtype=np.int16 if sw == 2 else np.int32).astype(np.float64)
    if ch > 1:
        a = a.reshape(-1, ch).mean(axis=1)
    return a / (32768.0 if sw == 2 else 2147483648.0), sr

def main():
    path = sys.argv[1]
    rpm_csv = sys.argv[2] if len(sys.argv) > 2 and sys.argv[2].endswith(".csv") else None
    rest = [x for x in sys.argv[2:] if not x.endswith(".csv")]
    x, sr = read(path)
    fmin = float(rest[0]) if rest else 1000.0
    fmax = float(rest[1]) if len(rest) > 1 else sr / 2 - 100
    win, hop = 4096, 2048
    w = np.hanning(win)
    freqs = np.fft.rfftfreq(win, 1.0 / sr)
    band = (freqs >= fmin) & (freqs <= fmax)
    rpm_t = rpm = None
    if rpm_csv:
        d = np.loadtxt(rpm_csv, delimiter=",", skiprows=1)
        rpm_t, rpm = d[:, 0], d[:, 1]
    rows = []
    for i in range(0, len(x) - win, hop):
        s = np.abs(np.fft.rfft(x[i:i + win] * w))
        db = 20 * np.log10(s + 1e-12)
        idx = np.where(band)[0]
        k = idx[np.argmax(db[idx])]
        lo, hi = max(k - int(300 / (freqs[1])), 0), k + int(300 / freqs[1])
        prom = db[k] - np.median(db[lo:hi])
        t = i / sr
        r = float(np.interp(t, rpm_t, rpm)) if rpm is not None else float("nan")
        rows.append((t, freqs[k], db[k], prom, r))
    print("sample rate %d, %d frames; tone frames have prominence > 15 dB" % (sr, len(rows)))
    last = None
    for t, f, lvl, prom, r in rows:
        if prom > 15.0:
            print("t %5.2f s  %7.0f Hz  level %6.1f dB  prominence %5.1f dB  rpm %7.0f" % (t, f, lvl, prom, r))

main()
