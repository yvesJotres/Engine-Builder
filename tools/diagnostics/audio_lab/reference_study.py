"""Structure of a real engine recording, for comparison with the sim's sound_study.py output (a structural check, never a fit target).

Decodes any audio file PyAV can read, writes <out>.wav (mono 16-bit) and <out>_ref.png (spectrogram 0-10 kHz, the loudest low
tone's track, level over time), prints the band split (Honda R&D: 22 / 31 / 47 % below 1 kHz / 1-2 kHz / above 2 kHz), the tonal
share and the strongest steady line in the engine's firing band.
Run: python tools/diagnostics/audio_lab/reference_study.py <file> <out_prefix> [cylinders]
"""
import sys
import wave

import av
import matplotlib
import numpy as np
from scipy.signal import stft

matplotlib.use("Agg")
import matplotlib.pyplot as plt


def load(path):
    c = av.open(path)
    s = c.streams.audio[0]
    res = av.AudioResampler(format="flt", layout="mono", rate=s.rate)
    chunks = []
    for frame in c.decode(s):
        for f in res.resample(frame):
            chunks.append(f.to_ndarray().reshape(-1))
    return np.concatenate(chunks), s.rate


def main():
    path, out = sys.argv[1], sys.argv[2]
    x, sr = load(path)
    x = x - x.mean()
    with wave.open(out + ".wav", "wb") as w:
        w.setnchannels(1), w.setsampwidth(2), w.setframerate(sr)
        w.writeframes((np.clip(x / max(np.abs(x).max(), 1e-9), -1, 1) * 32000).astype(np.int16).tobytes())
    f, t, Z = stft(x, sr, nperseg=4096, noverlap=3072)
    P = np.abs(Z) ** 2
    db = 10 * np.log10(P + 1e-14)
    level = 10 * np.log10(P.sum(axis=0) + 1e-14)
    # loudest tone in 30-1500 Hz per frame: the firing line or a low order of it
    lo = (f > 30) & (f < 1500)
    track = f[lo][np.argmax(P[lo], axis=0)]
    active = level > level.max() - 25
    tot = P[:, active].sum()
    bands = [(0, 1000), (1000, 2000), (2000, 8000)]
    split = [100 * P[(f >= a) & (f < b)][:, active].sum() / tot for a, b in bands]
    # tonal share: the share of each frame's energy in the strongest 3 bins and their neighbours in 30-4000 Hz
    mid = (f > 30) & (f < 4000)
    Pm = P[mid]
    tonal = []
    for j in np.where(active)[0]:
        col = Pm[:, j]
        k = np.argsort(col)[-3:]
        near = set()
        for i in k:
            near.update(range(max(0, i - 2), min(len(col), i + 3)))
        tonal.append(col[list(near)].sum() / col.sum())
    print("file %s: %.1f s at %d Hz, peak %.3f" % (path, len(x) / sr, sr, np.abs(x).max()))
    print("energy by band (active frames): <1 kHz %.0f %%, 1-2 kHz %.0f %%, >2 kHz %.0f %%   (Honda, engine structure: 22 / 31 / 47)" % tuple(split))
    print("tonal share: mean %.2f" % float(np.mean(tonal)))
    q = np.percentile(track[active], [5, 50, 95])
    print("loudest low line: 5th/50th/95th percentile %.0f / %.0f / %.0f Hz" % tuple(q))
    for lo_, hi_ in [(0, 5), (5, 10), (10, 15), (15, 20), (20, 25), (25, 30), (30, 35), (35, 40)]:
        sel = (t >= lo_) & (t < hi_) & active
        if sel.any():
            print("  %2d-%2d s: level %.1f dB, loudest line median %.0f Hz" % (lo_, hi_, level[sel].mean() - level.max(), np.median(track[sel])))
    fig, ax = plt.subplots(3, 1, figsize=(12, 10), gridspec_kw={"height_ratios": [3, 1.2, 1.2]})
    hi = f < 10000
    ax[0].pcolormesh(t, f[hi] / 1000, db[hi] - db.max(), vmin=-90, vmax=0, shading="auto", cmap="magma")
    ax[0].set_ylabel("kHz")
    ax[0].set_title("%s: spectrogram" % path.split("\\")[-1])
    ax[1].plot(t, track, ".", ms=2)
    ax[1].set_ylabel("loudest line 30-1500 Hz")
    ax[2].plot(t, level - level.max())
    ax[2].set_ylabel("level dB")
    ax[2].set_xlabel("s")
    fig.tight_layout()
    fig.savefig(out + "_ref.png", dpi=90)
    print("wrote", out + ".wav", out + "_ref.png")


main()
