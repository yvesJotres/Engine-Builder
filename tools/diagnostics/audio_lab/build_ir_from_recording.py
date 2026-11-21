"""Builds a per-preset exhaust impulse response from a real recording, by matching the sim's rpm-averaged spectral envelope to the recording's.

  python tools/diagnostics/audio_lab/build_ir_from_recording.py REAL.wav REAL_T0 REAL_T1 SIM_SWEEP.wav SIM_T0 SIM_T1 CURRENT_IR.f32 OUT.wav

The real clip and the sim sweep should cover the same rpm range, so each harmonic crosses the same band and the average is the transfer function and not a firing
line. The correction is the ratio of the two smoothed envelopes (45 Hz to 1.5 kHz; left alone below 35 Hz, where a phone microphone cuts the recording, and above
1.5 kHz), made LINEAR phase (a symmetric, Hann-windowed FIR of PHASE_TAPS taps, so a fixed delay of PHASE_TAPS/2 samples: 23 ms at 2048) and convolved with the preset's current IR.
Linear phase keeps the firing pulses' shape: the same magnitude made minimum phase flattened the light-rev low-band kurtosis from 2.65 (recording) to 0.54 and made the sound dull;
the 2048-tap version gives 3.16 (docs/sound_layers.md). A longer filter resolves the narrow resonances better but delays the exhaust more. The result is peak-scaled to 0.9; the loader normalises by sum of
absolute values, so the level is set by the sound chain, not this file. This is measured from ONE aftermarket system through ONE phone, and carries that phone's and room's response.
"""
import os
import sys

import numpy as np
import soundfile as sf
from scipy.signal import savgol_filter, welch

SR = 44100
NFFT = 1 << 16
SMOOTH_PTS = int(os.environ.get("IR_SMOOTH", 9))  # welch bins of 2.7 Hz: about 24 Hz of smoothing, narrower than the measured 153 Hz peak
MAX_GAIN_DB = float(os.environ.get("IR_MAX_GAIN", 25.0))
LOW_HOLD_HZ = 35.0
LOW_FULL_HZ = 55.0
HIGH_START_HZ = float(os.environ.get("IR_HIGH_START", 1200.0))  # the correction is left alone above this: the recordings are phone AAC with a low-pass near 10 kHz
HIGH_END_HZ = float(os.environ.get("IR_HIGH_END", 1800.0))
IR_TAPS = 16384
ANCHOR_LO = float(os.environ.get("IR_ANCHOR_LO", 125.0))
ANCHOR_HI = float(os.environ.get("IR_ANCHOR_HI", 250.0))
CROSS_LO = float(os.environ.get("IR_CROSS_LO", 1200.0))  # where the high-end pair takes over from the memo (IR_HF_REAL and IR_HF_SIM, 'wav:t0:t1')
CROSS_HI = float(os.environ.get("IR_CROSS_HI", 1800.0))
PHASE_TAPS = 2048  # linear-phase correction length: delay of PHASE_TAPS/2 samples


def envelope(path, t0, t1):
    x, sr = sf.read(path)
    x = x if x.ndim == 1 else x.mean(1)
    assert sr == SR
    x = x[int(t0 * sr):int(t1 * sr)]
    f, p = welch(x, sr, nperseg=16384, noverlap=12288)
    return f, savgol_filter(10 * np.log10(p + 1e-14), SMOOTH_PTS, 2)


def main():
    real, r0, r1, sim, s0, s1, cur_path, out = sys.argv[1:9]
    f, lr = envelope(real, float(r0), float(r1))
    _, ls = envelope(sim, float(s0), float(s1))
    ratio_db = lr - ls
    hf_real, hf_sim = os.environ.get("IR_HF_REAL"), os.environ.get("IR_HF_SIM")
    if hf_real and hf_sim:
        # above CROSS_LO the rest of the spectrum comes from a second pair (an exhaust-side clip against a sim body of the same idle): the rpm-averaged memo is a brighter, closer recording
        # and is no target for the exhaust's mids and highs. The two ratios are joined by matching their mean over ANCHOR_LO to ANCHOR_HI, so one level carries across.
        rp, rt0, rt1 = hf_real.rsplit(":", 2)
        sp, st0, st1 = hf_sim.rsplit(":", 2)
        _, hr = envelope(rp, float(rt0), float(rt1))
        _, hs = envelope(sp, float(st0), float(st1))
        hf_ratio = hr - hs
        join = (f >= ANCHOR_LO) & (f <= ANCHOR_HI)  # the strong resonance band both recordings share, where the memo's rpm average and the idle clip agree
        hf_ratio = hf_ratio + (ratio_db[join].mean() - hf_ratio[join].mean())
        blend = np.clip((f - CROSS_LO) / (CROSS_HI - CROSS_LO), 0.0, 1.0)
        ratio_db = ratio_db * (1.0 - blend) + hf_ratio * blend
    ratio_db = np.clip(ratio_db, -MAX_GAIN_DB, MAX_GAIN_DB)
    # taper: untouched below the phone's cut, and above where the recording's own codec cuts
    w = np.ones_like(f)
    w[f < LOW_HOLD_HZ] = 0.0
    m = (f >= LOW_HOLD_HZ) & (f < LOW_FULL_HZ)
    w[m] = (f[m] - LOW_HOLD_HZ) / (LOW_FULL_HZ - LOW_HOLD_HZ)
    m = (f > HIGH_START_HZ) & (f <= HIGH_END_HZ)
    w[m] = 1.0 - (f[m] - HIGH_START_HZ) / (HIGH_END_HZ - HIGH_START_HZ)
    w[f > HIGH_END_HZ] = 0.0
    gain_db = ratio_db * w
    # magnitude on the FFT grid, linear phase: a symmetric impulse response centred on PHASE_TAPS/2, Hann-windowed
    fg = np.fft.rfftfreq(NFFT, 1.0 / SR)
    mag = 10 ** (np.interp(fg, f, gain_db) / 20.0)
    h = np.roll(np.fft.irfft(mag, NFFT), PHASE_TAPS // 2)[:PHASE_TAPS] * np.hanning(PHASE_TAPS)
    cur = np.fromfile(cur_path, dtype="<f4")
    new = np.convolve(cur, h)[:IR_TAPS]
    new = new - new.mean()
    new = new / np.abs(new).max() * 0.9
    sf.write(out, new.astype(np.float32), SR, subtype="PCM_16")
    pk = np.argsort(np.interp(np.arange(60, 700, 2.0), f, gain_db))
    print("wrote %s: %d taps; gain range %.1f to %.1f dB; correction at 150 Hz %.1f dB, 94 Hz %.1f dB, 300 Hz %.1f dB" % (
        out, len(new), gain_db.min(), gain_db.max(), np.interp(150, f, gain_db), np.interp(94, f, gain_db), np.interp(300, f, gain_db)))
    np.save(out.replace(".wav", "_gain_db.npy"), np.c_[f, gain_db])


main()
