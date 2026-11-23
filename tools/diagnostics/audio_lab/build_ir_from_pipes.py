"""Exhaust impulse response from the pipe geometry alone: a plane-wave transfer-matrix model of the layout the sim builds, no recording involved.

  godot --headless -s tools/diagnostics/dump_pipe_dims.gd -- <preset> pipes.json [key:value ...]
  python tools/diagnostics/audio_lab/build_ir_from_pipes.py pipes.json OUT.wav [--plot out.png]

Every pipe is cut into constant-area slices (its radius profile), each a lossy duct; the valve end is a volume-velocity source into pipe 0, the other
primaries are rigid-ended side branches on the collector (their valves are closed most of the cycle), and the outlet is loaded with the radiation impedance
of an unflanged open pipe (Levine and Schwinger, low-frequency form). H(f) = j w U_out / U_source (the outlet radiates as a monopole, p ~ dU/dt), so length, diameter, the catalyst and the muffler chamber
set the resonances: a longer pipe rings lower, a bigger can moves the chamber modes. Gas temperature per kind follows ExhaustIr.GAS_C; the amplitude loss
per metre is the layout's own. Assumptions: plane waves (valid below about 1.7 kHz for a 55 mm can), linear (no flow, no amplitude dependence), perforations
and packing are only the loss figure. Muffler end corrections at area steps are neglected.
"""
import json
import sys

import numpy as np
import soundfile as sf

SR = 44100
GAMMA, RGAS = 1.3, 287.0
GAS_C = {"primary": 700.0, "secondary": 650.0, "collector": 600.0, "catalyst": 600.0, "mid": 500.0, "muffler": 400.0, "tail": 300.0}
NFFT = 1 << 16


def duct(k, L, S, rho_c):
    z0 = rho_c / S
    c, s = np.cos(k * L), np.sin(k * L)
    return np.array([[c, 1j * z0 * s], [1j * s / z0, c]], dtype=complex)


def pipe_matrix(p, w):
    T_c = GAS_C.get(p["kind"], 500.0) + 273.15
    c = np.sqrt(GAMMA * RGAS * T_c)
    rho = 101325.0 / (RGAS * T_c)
    k = w / c - 1j * p["loss"]  # amplitude loss per metre
    radii = p["radii_m"] or [0.02]
    n = max(len(radii) - 1, 1)
    L = p["length_m"] / n
    M = np.eye(2, dtype=complex)
    for i in range(n):
        r = 0.5 * (radii[i] + radii[min(i + 1, len(radii) - 1)])
        M = M @ duct(k, L, np.pi * r * r, rho * c)
    return M, c, rho


def transfer(pipes, f):
    w = 2 * np.pi * f
    src = pipes[0]
    # main path: every pipe after the first primary that is not another primary
    main = [p for p in pipes[1:] if p["kind"] != "primary"]
    branches = [p for p in pipes[1:] if p["kind"] == "primary"]
    Tm = np.eye(2, dtype=complex)
    for p in main:
        Tm = Tm @ pipe_matrix(p, w)[0]
    tail = main[-1]
    _, c_t, rho_t = pipe_matrix(tail, w)
    a = tail["radii_m"][-1] if tail["radii_m"] else 0.028
    z0 = rho_t * c_t / (np.pi * a * a)
    ka = w / c_t * a
    z_rad = z0 * (0.25 * ka ** 2 + 1j * 0.6133 * ka)
    p_c = Tm[0, 0] * z_rad + Tm[0, 1]  # collector pressure per unit outlet volume velocity
    u_c = Tm[1, 0] * z_rad + Tm[1, 1]
    y_b = 0.0
    for b in branches:  # rigid-ended side branch: admittance seen from the collector
        Mb = pipe_matrix(b, w)[0]
        y_b += Mb[1, 0] / Mb[0, 0]
    u_c1 = u_c + y_b * p_c
    Ts = pipe_matrix(src, w)[0]
    u_in = Ts[1, 0] * p_c + Ts[1, 1] * u_c1
    return 1.0 / u_in * (1j * w)  # radiated pressure goes as the rate of change of the outlet volume velocity (a monopole in free field)


def main():
    pipes = json.load(open(sys.argv[1]))["pipes"]
    f = np.fft.rfftfreq(NFFT, 1 / SR)
    H = np.zeros(len(f), dtype=complex)
    H[0] = 1.0
    for i in range(1, len(f)):
        H[i] = transfer(pipes, f[i])
    h = np.fft.irfft(H, NFFT)
    h = h[:16384] * np.hanning(32768)[16384:]  # causal tail, fade the end
    h = h / np.max(np.abs(h)) * 0.9
    sf.write(sys.argv[2], h.astype(np.float32), SR, subtype="PCM_16")
    mag = 20 * np.log10(np.abs(H[1:]) + 1e-30)
    m = (f[1:] > 40) & (f[1:] < 1500)
    from scipy.signal import find_peaks
    pk, _ = find_peaks(mag[m], prominence=3.0)
    print("resonances Hz (dB rel max):", [(int(f[1:][m][i]), round(float(mag[m][i] - mag[m].max()), 1)) for i in pk[:10]])


if __name__ == "__main__":
    main()
