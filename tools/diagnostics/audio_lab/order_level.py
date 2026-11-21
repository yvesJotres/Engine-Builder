"""Level of one engine order over time: python order_level.py <wav> <rpm csv> <order> [step_s]
At each time it reads the spectrum around order x rpm/60 (+-1.5 percent) and prints the peak level and how far it stands above the median of the
surrounding +-400 Hz, so a tone that fades, hides or returns is visible as a number."""
import sys, wave
import numpy as np

def load(p):
    w = wave.open(p, "rb"); sr = w.getframerate(); ch = w.getnchannels()
    a = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(float)
    return (a.reshape(-1, ch).mean(1) if ch > 1 else a) / 32768.0, sr

x, sr = load(sys.argv[1])
d = np.loadtxt(sys.argv[2], delimiter=",", skiprows=1)
order = float(sys.argv[3]); step = float(sys.argv[4]) if len(sys.argv) > 4 else 0.5
win = 8192
f = np.fft.rfftfreq(win, 1 / sr)
for t in np.arange(0.3, len(x) / sr - 0.3, step):
    rpm = float(np.interp(t, d[:, 0], d[:, 1]))
    fo = order * rpm / 60.0
    if fo < 100 or fo > sr / 2 - 600:
        continue
    i = int(t * sr)
    s = 20 * np.log10(np.abs(np.fft.rfft(x[i:i + win] * np.hanning(win))) + 1e-9)
    m = (f > fo * 0.985) & (f < fo * 1.015)
    near = (f > fo - 400) & (f < fo + 400)
    print("t %5.1f s  rpm %6.0f  order %.1f -> %6.0f Hz  peak %5.1f dB  over median %5.1f dB" % (t, rpm, order, fo, s[m].max(), s[m].max() - np.median(s[near])))
