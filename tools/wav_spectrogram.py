#!/usr/bin/env python3
"""WAV gate evidence: peak / DC / duration check + STFT spectrogram PNG, stdlib + numpy only.

No matplotlib (not installed here). PNG is encoded with zlib/struct. Deterministic: same WAV -> same PNG bytes.
Usage: python tools/wav_spectrogram.py <wav> [<wav> ...]
Writes <wav_basename>_spectrogram.png next to each WAV and prints a gate line.
"""
import sys, os, struct, zlib, wave
import numpy as np

SR_DEFAULT = 44100
NFFT = 1024
HOP = 256
FLOOR_DB = -80.0


def read_wav(path):
    with wave.open(path, "rb") as w:
        nch = w.getnchannels()
        sw = w.getsampwidth()
        sr = w.getframerate()
        n = w.getnframes()
        raw = w.readframes(n)
    if sw != 2:
        raise ValueError("expected 16-bit PCM, got sampwidth=%d" % sw)
    a = np.frombuffer(raw, dtype="<i2").astype(np.float64) / 32768.0
    if nch == 2:
        a = a.reshape(-1, 2).mean(axis=1)  # mono mix for the spectrogram
    return a, sr, nch


def stft_db(x, sr):
    win = np.hanning(NFFT)
    frames = []
    for start in range(0, max(1, len(x) - NFFT + 1), HOP):
        seg = x[start:start + NFFT]
        if len(seg) < NFFT:
            seg = np.pad(seg, (0, NFFT - len(seg)))
        mag = np.abs(np.fft.rfft(seg * win))
        frames.append(mag)
    if not frames:
        frames = [np.abs(np.fft.rfft(np.pad(x, (0, max(0, NFFT - len(x)))) * win))]
    mag = np.stack(frames, axis=1)  # (freq, time)
    db = 20.0 * np.log10(mag + 1e-9)
    peak = db.max()
    lo = max(FLOOR_DB, peak - 60.0)
    norm = np.clip((db - lo) / (peak - lo + 1e-9), 0.0, 1.0)
    return norm, sr


def hot(v):
    # black -> red -> yellow -> white colormap, v in [0,1], returns (H,W,3) uint8
    r = np.clip(v * 3.0, 0, 1)
    g = np.clip(v * 3.0 - 1.0, 0, 1)
    b = np.clip(v * 3.0 - 2.0, 0, 1)
    return (np.stack([r, g, b], axis=-1) * 255).astype(np.uint8)


def write_png(path, rgb):
    h, w, _ = rgb.shape
    def chunk(tag, data):
        return (struct.pack(">I", len(data)) + tag + data
                + struct.pack(">I", zlib.crc32(tag + data) & 0xffffffff))
    raw = b"".join(b"\x00" + rgb[y].tobytes() for y in range(h))
    png = (b"\x89PNG\r\n\x1a\n"
           + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
           + chunk(b"IDAT", zlib.compress(raw, 9))
           + chunk(b"IEND", b""))
    with open(path, "wb") as f:
        f.write(png)


def main():
    rc = 0
    for path in sys.argv[1:]:
        x, sr, nch = read_wav(path)
        peak = float(np.abs(x).max()) if len(x) else 0.0
        dc = float(x.mean()) if len(x) else 0.0
        dur = len(x) / sr
        norm, _ = stft_db(x, sr)
        # freq low at bottom: flip vertically; scale freq axis to ~320 px
        img = norm[::-1, :]
        rgb = hot(img)
        out = os.path.splitext(path)[0] + "_spectrogram.png"
        write_png(out, rgb)
        ok = peak < 1.0 and abs(dc) < 1e-4
        rc = rc if ok else 1
        print("%-22s sr=%d ch=%d dur=%.3fs peak=%.4f dc=%+.2e -> %s  [%s]"
              % (os.path.basename(path), sr, nch, dur, peak, dc,
                 os.path.basename(out), "PASS" if ok else "FAIL"))
    sys.exit(rc)


if __name__ == "__main__":
    main()