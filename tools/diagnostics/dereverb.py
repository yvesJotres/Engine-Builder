"""Reduces reverb and echo in a speech WAV: single-channel weighted prediction error (WPE) dereverberation, then a gentle downward expander on the pauses.

  python tools/diagnostics/dereverb.py IN.wav OUT.wav [taps=24] [delay=2] [gate_db=12] [nfft=1024] [hop=256]
  (the prediction reaches taps x hop samples back: a tail of 3 s at 24 kHz needs about nfft=2048, hop=512, taps=140)

WPE predicts the late reverberation of each frequency band from the frame delays before it and subtracts it (Nakatani 2010; Yoshioka and Nakatani 2012, the
algorithm behind nara_wpe), so the direct voice is kept and the tail is taken away. The expander lowers frames more than 40 dB under the peak by up to gate_db, which
removes what is left in the pauses. No model download: numpy and scipy only. One channel only, so it removes less than a multi-microphone setup would.
"""
import sys

import numpy as np
import soundfile as sf
from scipy.signal import istft, stft



def wpe(y: np.ndarray, taps: int, delay: int, iterations: int = 4) -> np.ndarray:
    """y: complex STFT, shape (bins, frames). Returns the dereverberated STFT."""
    bins, frames = y.shape
    out = y.copy()
    for f in range(bins):
        yf = y[f]
        # the delayed frames: row k of x holds yf shifted by delay + k, so a frame sees only what came at least `delay` frames before
        x = np.zeros((taps, frames), dtype=complex)
        for k in range(taps):
            s = delay + k
            x[k, s:] = yf[:frames - s]
        d = yf.copy()
        for _ in range(iterations):
            lam = np.maximum(np.abs(d) ** 2, 1e-10)
            xw = x / lam
            r = xw @ x.conj().T + 1e-8 * np.eye(taps)
            p = xw @ yf.conj()
            g = np.linalg.solve(r, p)
            d = yf - g.conj() @ x
        out[f] = d
    return out


def expand(x: np.ndarray, sr: int, depth_db: float) -> np.ndarray:
    n = int(0.01 * sr)
    k = len(x) // n
    rms = np.sqrt((x[:k * n].reshape(k, n) ** 2).mean(1)) + 1e-9
    level = 20 * np.log10(rms / rms.max())
    gain_db = -np.clip((-40.0 - level) * 0.5, 0.0, depth_db)  # 1 dB lower for every 2 dB under -40 dB, up to depth_db
    smooth = np.convolve(gain_db, np.ones(5) / 5, mode="same")  # about 50 ms: no zipper noise
    g = np.repeat(10 ** (smooth / 20), n)
    g = np.pad(g, (0, len(x) - len(g)), constant_values=g[-1])
    return x * g


def main() -> None:
    src, dst = sys.argv[1], sys.argv[2]
    opts = dict(a.split("=") for a in sys.argv[3:])
    taps, delay, gate = int(opts.get("taps", 24)), int(opts.get("delay", 2)), float(opts.get("gate_db", 12))
    nfft, hop = int(opts.get("nfft", 1024)), int(opts.get("hop", 256))
    x, sr = sf.read(src)
    x = x if x.ndim == 1 else x.mean(1)
    peak = np.abs(x).max()
    _, _, z = stft(x, sr, nperseg=nfft, noverlap=nfft - hop)
    clean = wpe(z, taps, delay)
    _, y = istft(clean, sr, nperseg=nfft, noverlap=nfft - hop)
    y = y[:len(x)]
    if len(y) < len(x):
        y = np.pad(y, (0, len(x) - len(y)))
    if gate > 0:
        y = expand(y, sr, gate)
    y = y / max(np.abs(y).max(), 1e-9) * peak
    sf.write(dst, y.astype(np.float32), sr)
    print("wrote", dst)


main()
