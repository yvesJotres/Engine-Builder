"""Doppler fly-by: a recorded or rendered engine sound, as a stationary microphone hears it from a bike driving past.

The source is treated as a point monopole moving along a straight road (position x(tau) = x0 + v0 tau + a tau^2 / 2) past a microphone at a lateral
distance d and a height difference dz from the exhaust. The sound the microphone hears at time t was emitted at the retarded time tau_e, the root of
    t = tau_e + r(tau_e) / c,            r = sqrt(x^2 + d^2 + dz^2)
so the heard signal is the source resampled at tau_e, and:
  * frequency: dt_heard / dtau = 1 - M_r, so every component is multiplied by 1 / (1 - M_r), with M_r = (v . unit vector from source to microphone) / c;
  * level: a moving point monopole radiates p = p_static(tau_e) / (1 - M_r)^2 (the convective amplification of the source strength), and falls as 1 / r.
    The source's level is its level at the reference distance r_ref (default 1 m, the SPL meter's distance behind the pipe).
References: Dowling and Ffowcs Williams, Sound and Sources of Sound (1983), ch. 4 (the moving point source); Goldstein, Aeroacoustics (1976), eq. 1.2.
Left out: the ground reflection, air absorption, wind, the engine's directivity and the vehicle's own tyre noise. A source that is a cruise recording
is only right for a constant speed; for a pass that accelerates, render the engine on a sweep of rpm (render_sound.gd profile=sweep) over the same
speed range, so the engine order follows the speed. Frequencies the shift lifts past 22 kHz fold back; engine sound has almost nothing there.

Usage:  python doppler.py source.wav out.wav [--v0 17] [--accel 3] [--seconds 6] [--distance 6] [--height 1.2] [--pan]
        python doppler.py --selftest
"""
import argparse
import sys
import wave

import numpy as np
from scipy.interpolate import CubicSpline
from scipy.signal import resample_poly

C = 343.0  # m/s, speed of sound at 20 C
UP = 4  # the source is upsampled this much before it is read at fractional times


def read_wav(path):
    with wave.open(path, "rb") as w:
        n, ch, width, sr = w.getnframes(), w.getnchannels(), w.getsampwidth(), w.getframerate()
        raw = w.readframes(n)
    if width == 2:
        data = np.frombuffer(raw, "<i2").astype(np.float64) / 32768.0
    elif width == 4:
        data = np.frombuffer(raw, "<i4").astype(np.float64) / 2147483648.0
    else:
        raise SystemExit("only 16 and 32 bit WAV files are read")
    return sr, data.reshape(-1, ch).mean(axis=1)  # mono: the pass is one source


def write_wav(path, sr, stereo):
    peak = max(1e-9, float(np.max(np.abs(stereo))))
    scale = 0.89 / peak if peak > 0.89 else 1.0  # normalise only if it would clip
    pcm = np.clip(stereo * scale, -1, 1)
    with wave.open(path, "wb") as w:
        w.setnchannels(stereo.shape[1])
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes((pcm * 32767).astype("<i2").tobytes())
    return scale


def trajectory(seconds, v0, accel, distance, height, centre=0.5):
    """Position along the road of the source as a function of emission time; closest approach at `centre` of the pass."""
    tc = seconds * centre
    x0 = -(v0 * tc + 0.5 * accel * tc * tc)

    def x(tau):
        return x0 + v0 * tau + 0.5 * accel * tau * tau

    def v(tau):
        return v0 + accel * tau

    return x, v, distance, height


def flyby(src, sr, v0=17.0, accel=3.0, distance=6.0, height=1.2, r_ref=1.0, c=C, pan=False):
    """src: mono source, one sample per 1/sr s of emission time. Returns the heard signal (mono, or stereo when pan) and a dict of the geometry."""
    seconds = len(src) / sr
    x, v, d, dz = trajectory(seconds, v0, accel, distance, height)
    tau = np.linspace(0.0, seconds, int(seconds * sr * 8) + 1)
    xs, vs = x(tau), v(tau)
    r = np.sqrt(xs * xs + d * d + dz * dz)
    mach_r = vs * (-xs / r) / c  # speed of the source towards the microphone, over c
    if np.any(mach_r >= 0.95):
        raise SystemExit("the source is too close to the speed of sound for this model")
    t_heard = tau + r / c
    t_out = np.arange(int(np.floor((t_heard[0]) * sr)) + 1, int(np.floor(t_heard[-1] * sr))) / sr
    tau_e = np.interp(t_out, t_heard, tau)
    up = resample_poly(src, UP, 1)
    spline = CubicSpline(np.arange(len(up)) / (sr * UP), up)
    r_e = np.interp(tau_e, tau, r)
    m_e = np.interp(tau_e, tau, mach_r)
    out = spline(tau_e) * (r_ref / r_e) / (1.0 - m_e) ** 2
    info = {"t_out": t_out, "tau_e": tau_e, "r": r_e, "mach_r": m_e, "x": np.interp(tau_e, tau, xs), "closest_s": float(t_out[np.argmin(r_e)])}
    if not pan:
        return out, info
    azimuth = np.arctan2(-info["x"], d)  # 0 straight ahead, towards the road; positive to the listener's left for a source moving right to left
    p = np.clip(np.sin(azimuth), -1.0, 1.0)  # -1 right, +1 left
    angle = (1.0 - p) * np.pi / 4.0
    left, right = out * np.sin(np.pi / 2 - angle), out * np.sin(angle)  # equal power
    return np.stack([left, right], axis=1), info


def air_absorption_db_per_m(f, temp_c=20.0, rh=50.0, pressure_kpa=101.325):
    """Pure-tone atmospheric absorption, dB per metre, ISO 9613-1:1993 (oxygen and nitrogen relaxation plus classical absorption)."""
    f = np.asarray(f, dtype=float)
    t = temp_c + 273.15
    t0, t01, pr = 293.15, 273.16, 101.325
    c_sat = -6.8346 * (t01 / t) ** 1.261 + 4.6151
    h = rh * 10.0 ** c_sat * (pr / pressure_kpa)  # molar concentration of water vapour, percent
    fro = (pressure_kpa / pr) * (24.0 + 4.04e4 * h * (0.02 + h) / (0.391 + h))
    frn = (pressure_kpa / pr) * (t / t0) ** -0.5 * (9.0 + 280.0 * h * np.exp(-4.170 * ((t / t0) ** (-1.0 / 3.0) - 1.0)))
    return 8.686 * f * f * (1.84e-11 * (pr / pressure_kpa) * (t / t0) ** 0.5 + (t / t0) ** -2.5 * (
        0.01275 * np.exp(-2239.1 / t) / (fro + f * f / fro) + 0.1068 * np.exp(-3352.0 / t) / (frn + f * f / frn)))


def apply_air_absorption(sig, sr, dist, temp_c=20.0, rh=50.0):
    """Frame by frame (STFT): each frame loses the absorption of the path length at that moment. dist: path length per sample, m."""
    from scipy.signal import stft, istft
    n, hop = 2048, 512
    f, tt, z = stft(sig, sr, nperseg=n, noverlap=n - hop, boundary="zeros", padded=True)
    alpha = air_absorption_db_per_m(f, temp_c, rh)
    centres = np.clip((tt * sr).astype(int), 0, len(dist) - 1)
    gain = 10.0 ** (-alpha[:, None] * dist[centres][None, :] / 20.0)
    _, back = istft(z * gain, sr, nperseg=n, noverlap=n - hop)
    return back[:len(sig)]


def _path(src_spline, tau, xs, vs, lateral, dz, t_out, r_ref, c, directivity):
    """One propagation path: the source heard at t_out through a path of height difference dz (direct: mic - source; reflected: mic + source)."""
    r = np.sqrt(xs * xs + lateral * lateral + dz * dz)
    mach_r = vs * (-xs / r) / c
    if np.any(mach_r >= 0.95):
        raise SystemExit("the source is too close to the speed of sound for this model")
    t_heard = tau + r / c
    tau_e = np.interp(t_out, t_heard, tau)
    r_e, m_e, x_e = np.interp(tau_e, tau, r), np.interp(tau_e, tau, mach_r), np.interp(tau_e, tau, xs)
    out = src_spline(tau_e) * (r_ref / r_e) / (1.0 - m_e) ** 2
    if directivity > 0.0:
        out = out * (1.0 - directivity + directivity * x_e / r_e)  # exhaust axis points backwards: x_e / r_e is cos of the angle from it
    return out, r_e, m_e, x_e


def flyby_profile(src, sr, speed, distance=6.0, src_height=0.45, mic_height=1.2, r_ref=1.0, ground=0.97, directivity=0.25,
                  temp_c=20.0, rh=50.0, closest_at=0.5, c=C, pan=True):
    """A realistic pass. speed: speed along the road at each source sample (m/s, same length as src). Closest approach at `closest_at` of the pass.
    ground: the road's pressure reflection coefficient (asphalt is acoustically hard: 0.95 to 1); the reflected path is the mirror image below the road
    and carries its own delay and Doppler shift, so the two paths beat as the bike passes (the comb filter every roadside recording has).
    directivity: 0 for a source that radiates equally in all directions; k gives the factor 1 - k + k cos(angle from the tailpipe axis), 1 straight behind
    and 1 - 2k straight ahead (an assumption, not a measurement). Air absorption follows ISO 9613-1 at temp_c and rh percent."""
    seconds = len(src) / sr
    tau = np.linspace(0.0, seconds, int(seconds * sr * 8) + 1)
    v = np.interp(tau, np.arange(len(src)) / sr, speed)
    xs = np.concatenate([[0.0], np.cumsum((v[1:] + v[:-1]) * 0.5 * np.diff(tau))])
    xs = xs - np.interp(closest_at * seconds, tau, xs)  # x = 0 at closest approach
    up = resample_poly(src, UP, 1)
    spline = CubicSpline(np.arange(len(up)) / (sr * UP), up)
    dz_direct, dz_image = mic_height - src_height, mic_height + src_height
    r1 = np.sqrt(xs * xs + distance * distance + dz_direct * dz_direct)
    r2 = np.sqrt(xs * xs + distance * distance + dz_image * dz_image)
    lo = max((tau + r1 / c)[0], (tau + r2 / c)[0])
    hi = min((tau + r1 / c)[-1], (tau + r2 / c)[-1])
    t_out = np.arange(int(np.ceil(lo * sr)), int(np.floor(hi * sr))) / sr
    direct, r_d, m_d, x_d = _path(spline, tau, xs, v, distance, dz_direct, t_out, r_ref, c, directivity)
    reflected, r_r, _, _ = _path(spline, tau, xs, v, distance, dz_image, t_out, r_ref, c, directivity)
    out = direct + ground * reflected
    out = apply_air_absorption(out, sr, r_d, temp_c, rh) if rh > 0 else out
    info = {"t_out": t_out, "r": r_d, "mach_r": m_d, "x": x_d, "closest_s": float(t_out[np.argmin(r_d)]), "speed_kmh": np.interp(np.interp(t_out, tau + r1 / c, tau), tau, v) * 3.6}
    if not pan:
        return out, info
    p = np.clip(np.sin(np.arctan2(-x_d, distance)), -1.0, 1.0)  # -1 right, +1 left (road ahead of the listener, the bike driving left to right)
    angle = (1.0 - p) * np.pi / 4.0
    return np.stack([out * np.sin(np.pi / 2 - angle), out * np.sin(angle)], axis=1), info


def _image_count(m):
    """Reflections off the lower and the upper boundary for image index m of a pair of parallel walls (m = 0 is the real source)."""
    a = abs(m)
    first, second = (a + 1) // 2, a // 2  # the wall the image lies beyond is hit first, so it is hit one more time when the count is odd
    return (second, first) if m > 0 else (first, second)  # (lower, upper)


def _image_position(q, length, m):
    """Position of image m of a point q between walls at 0 and length."""
    return m * length + q if m % 2 == 0 else (m + 1) * length - q


def _image_index(q_image, length, q):
    """The image index m of an image position (the inverse of _image_position)."""
    for m in range(-12, 13):
        if abs(_image_position(q, length, m) - q_image) < 1e-9:
            return m
    return 99


def tunnel_images(width, height, y_src, z_src, order, r_side, r_floor, r_ceil):
    """The images of a source in a rectangular tunnel cross-section (side walls at y = 0 and width, floor z = 0, ceiling z = height), up to `order`
    reflections in each direction. Returns (y, z, gain, my, mz) for each, the gain being the product of the wall reflection coefficients along its path."""
    out = []
    for my in range(-order, order + 1):
        lo_y, hi_y = _image_count(my)
        for mz in range(-order, order + 1):
            lo_z, hi_z = _image_count(mz)
            gain = r_side ** (lo_y + hi_y) * r_floor ** lo_z * r_ceil ** hi_z
            out.append((_image_position(y_src, width, my), _image_position(z_src, height, mz), gain, my, mz))
    return out


# RT60 of a road tunnel relative to its mid-frequency value, by octave band (hard walls absorb more at high frequencies, and the long tunnel
# keeps its low frequencies longest). The shape is typical of measured tunnels, the mid value is the input; neither is a measurement of one tunnel.
TUNNEL_BANDS = {125.0: 1.30, 250.0: 1.15, 500.0: 1.05, 1000.0: 1.0, 2000.0: 0.95, 4000.0: 0.85, 8000.0: 0.70}


def tunnel_tail(sr, seconds, eps_b, t_b, rt60_mid, temp_c=20.0, rh=50.0, seed=1):
    """The diffuse late field as a stereo impulse response: band-limited noise per octave band decaying at the tunnel RT60 (walls) plus the air
    absorption, starting at t_b with a mean square that continues the early reflections (eps_b: their energy per second just before t_b, per unit
    source energy at the reference distance). Two independent noises give the two ears decorrelated tails."""
    from scipy.signal import butter, sosfilt
    rng = np.random.default_rng(seed)
    n = int(seconds * sr)
    t = np.arange(n) / sr
    ir = np.zeros((n, 2))
    bands = []
    for fc, rel in TUNNEL_BANDS.items():
        sigma = 6.91 / (rt60_mid * rel) + air_absorption_db_per_m(fc, temp_c, rh) / 8.686 * C  # amplitude decay rate, 1/s
        bands.append((fc, sigma))
    for ch in range(2):
        for fc, sigma in bands:
            lo, hi = fc / 2 ** 0.5, min(fc * 2 ** 0.5, 0.45 * sr)
            sos = butter(2, [lo, hi], btype="band", fs=sr, output="sos")
            noise = sosfilt(sos, rng.standard_normal(n))
            noise /= max(float(np.sqrt(np.mean(noise ** 2))), 1e-12)
            ir[:, ch] += noise * np.exp(-sigma * t) / np.sqrt(len(bands))
    ir *= np.sqrt(eps_b / sr)  # the bands are independent, so the sum has mean square 1 at t = 0: scale it to eps_b per second
    out = np.zeros((int(t_b * sr) + n, 2))
    out[int(t_b * sr):] = ir
    return out


def tunnel_flyby(src, sr, speed, width=10.0, height=5.0, lane_y=6.0, mic_y=2.0, src_height=0.45, mic_height=1.2, order=4, r_side=0.92, r_floor=0.97,
                 r_ceil=0.90, rt60=3.0, directivity=0.25, r_ref=1.0, temp_c=20.0, rh=50.0, closest_at=0.5, tail=True, tail_gain=1.0, c=C):
    """A pass through a rectangular road tunnel, heard in stereo by a microphone between the walls.
    Early reflections: the image sources of the cross-section (side walls, floor, ceiling) up to `order` reflections each way. Every image is a
    source moving down the tunnel with its own delay, Doppler shift, level and air absorption (see _path), so the reflections behave as the real ones do.
    Late field: past the last image, a diffuse tail (tunnel_tail) with the tunnel RT60, fed with the source's own sound without the Doppler shift
    (a diffuse field does not know where the source is), at the level that continues the early reflections. The ends and the length of the tunnel are
    not modelled (a long tunnel: the late tail stands in for everything past the images). The reflection coefficients are typical of concrete and tile
    with fittings (0.9 to 0.97), not measurements of a particular tunnel; the road is the most reflective, the ceiling carries the fans and lights."""
    seconds = len(src) / sr
    tau = np.linspace(0.0, seconds, int(seconds * sr * 8) + 1)
    v = np.interp(tau, np.arange(len(src)) / sr, speed)
    xs = np.concatenate([[0.0], np.cumsum((v[1:] + v[:-1]) * 0.5 * np.diff(tau))])
    xs = xs - np.interp(closest_at * seconds, tau, xs)
    up = resample_poly(src, UP, 1)
    spline = CubicSpline(np.arange(len(up)) / (sr * UP), up)
    images = tunnel_images(width, height, lane_y, src_height, order, r_side, r_floor, r_ceil)
    los, his = [], []
    for y, z, g, my, mz in images:
        r = np.sqrt(xs * xs + (y - mic_y) ** 2 + (z - mic_height) ** 2)
        los.append((tau + r / c)[0])
        his.append((tau + r / c)[-1])
    t_out = np.arange(int(np.ceil(max(los) * sr)), int(np.floor(min(his) * sr))) / sr
    mix = np.zeros((len(t_out), 2))
    direct = None
    for y, z, g, my, mz in images:
        lateral, dz = y - mic_y, z - mic_height
        sig, r_e, m_e, x_e = _path(spline, tau, xs, v, lateral, dz, t_out, r_ref, c, directivity)
        if rh > 0:
            sig = apply_air_absorption(sig, sr, r_e, temp_c, rh)
        sig = sig * g
        if my == 0 and mz == 0:
            direct = (r_e, m_e, x_e)
        p = np.clip(np.sin(np.arctan2(-x_e, abs(lateral) + 0.5)), -1.0, 1.0)
        angle = (1.0 - p) * np.pi / 4.0
        mix[:, 0] += sig * np.sin(np.pi / 2 - angle)
        mix[:, 1] += sig * np.sin(angle)
    r_d, m_d, x_d = direct
    r_plain = np.sqrt(xs * xs + (lane_y - mic_y) ** 2 + (src_height - mic_height) ** 2)
    info = {"t_out": t_out, "r": r_d, "mach_r": m_d, "x": x_d, "closest_s": float(t_out[np.argmin(r_d)]),
            "speed_kmh": np.interp(np.interp(t_out, tau + r_plain / c, tau), tau, v) * 3.6}
    if not tail:
        return mix, info
    # where the images end and how much they leave: arrivals of a still source at the closest approach, just before the first missing order
    missing = [np.hypot(y - mic_y, z - mic_height) for y, z, g, my, mz in tunnel_images(width, height, lane_y, src_height, order + 1, r_side, r_floor, r_ceil)
               if max(abs(my), abs(mz)) == order + 1]
    t_b = float(min(missing)) / c
    window = 0.03
    eps = 0.0
    for y, z, g, my, mz in images:
        r_i = np.hypot(y - mic_y, z - mic_height)
        if t_b - window <= r_i / c <= t_b:
            eps += (g * r_ref / r_i) ** 2
    eps_b = max(eps / window, 1e-12)
    ir = tunnel_tail(sr, rt60 * 1.3, eps_b, t_b, rt60, temp_c, rh)
    # what feeds the tail: the source's own sound without the Doppler warp, delayed by the mean path
    tau_plain = np.clip(t_out - float(np.mean(r_d)) / c, 0, seconds)
    from scipy.signal import fftconvolve
    late = np.stack([fftconvolve(spline(tau_plain), ir[:, ch]) for ch in range(2)], axis=1)
    full = np.zeros((len(late), 2))
    full[:len(mix)] += mix
    full += late * tail_gain
    info.update({"rt60": rt60, "t_b": t_b, "eps_b": eps_b})
    return full, info


def selftest():
    sr = 44100
    f0 = 1000.0
    seconds = 4.0
    t = np.arange(int(seconds * sr)) / sr
    src = np.sin(2 * np.pi * f0 * t)
    worst_f, worst_a = 0.0, 0.0
    for v0, accel, distance in [(25.0, 0.0, 30.0), (40.0, 0.0, 5.0), (20.0, 4.0, 8.0)]:
        out, info = flyby(src, sr, v0=v0, accel=accel, distance=distance, height=0.0)
        n = int(0.1 * sr)
        for i0 in range(0, len(out) - n, n * 4):
            seg = out[i0:i0 + n] * np.hanning(n)
            spec = np.abs(np.fft.rfft(seg, n * 8))
            f_meas = np.argmax(spec) * sr / (n * 8)
            mid = i0 + n // 2
            f_exp = f0 / (1.0 - info["mach_r"][mid])
            worst_f = max(worst_f, abs(f_meas - f_exp) / f_exp)
            # amplitude: the envelope against (r_ref / r) / (1 - M)^2, at the same instant
            amp = np.sqrt(2.0) * np.sqrt(np.mean(out[i0:i0 + n] ** 2))
            a_exp = (1.0 / info["r"][mid]) / (1.0 - info["mach_r"][mid]) ** 2
            worst_a = max(worst_a, abs(amp - a_exp) / a_exp)
    ok_f, ok_a = worst_f < 0.01, worst_a < 0.06
    # a still source: no shift, only the 1 / r level and the delay r / c
    out, info = flyby(src, sr, v0=0.0, accel=0.0, distance=10.0, height=0.0)
    seg = out[sr:2 * sr]
    f_still = np.argmax(np.abs(np.fft.rfft(seg * np.hanning(len(seg)), len(seg) * 4))) * sr / (len(seg) * 4)
    ok_still = abs(f_still - f0) < 1.0 and abs(np.sqrt(2) * np.sqrt(np.mean(seg ** 2)) - 0.1) < 0.005
    # the pitch drop through the pass of a known case: 25 m/s at 30 m, f0 / (1 - M) before and f0 / (1 + M) after, far from the pass
    # ground reflection: a fixed source, direct and image paths; the level is |1/r1 + R e^(-jk(r2-r1)) / r2| for each tone
    r1 = float(np.hypot(10.0, 0.75))
    r2 = float(np.hypot(10.0, 1.65))
    worst_g = 0.0
    for f_test in [200.0, 637.0, 900.0, 1500.0]:
        tone = np.sin(2 * np.pi * f_test * t)
        out, info = flyby_profile(tone, sr, np.zeros(len(tone)), distance=10.0, src_height=0.45, mic_height=1.2, ground=0.9, directivity=0.0, rh=0.0, pan=False)
        seg = out[sr:3 * sr]
        meas = np.sqrt(2) * np.sqrt(np.mean(seg ** 2))
        k = 2 * np.pi * f_test / C
        expected = abs(1.0 / r1 + 0.9 * np.exp(-1j * k * (r2 - r1)) / r2)
        worst_g = max(worst_g, abs(meas - expected) / expected)
    ok_g = worst_g < 0.03
    # air absorption: against the formula's own value, 8 kHz over a long path, and the ISO table's order of magnitude (20 C, 50 percent)
    a = air_absorption_db_per_m(np.array([1000.0, 4000.0, 8000.0])) * 1000.0
    ok_table = 3.0 < a[0] < 7.0 and 20.0 < a[1] < 35.0 and 70.0 < a[2] < 130.0
    tone8 = np.sin(2 * np.pi * 8000.0 * t)
    far = flyby_profile(tone8, sr, np.zeros(len(tone8)), distance=100.0, src_height=0.0, mic_height=0.0, ground=0.0, directivity=0.0, rh=50.0, pan=False)[0]
    near = flyby_profile(tone8, sr, np.zeros(len(tone8)), distance=100.0, src_height=0.0, mic_height=0.0, ground=0.0, directivity=0.0, rh=0.0, pan=False)[0]
    loss_db = 20 * np.log10(np.sqrt(np.mean(near[sr:3 * sr] ** 2)) / np.sqrt(np.mean(far[sr:3 * sr] ** 2)))
    ok_air = abs(loss_db - air_absorption_db_per_m(8000.0) * 100.0) < 0.3
    print("ground reflection worst level error %.2f%% (limit 3%%); air absorption 1/4/8 kHz = %.1f/%.1f/%.1f dB/km %s; 8 kHz over 100 m lost %.2f dB (formula %.2f)" % (
        worst_g * 100, a[0], a[1], a[2], "ok" if ok_table else "OUT OF RANGE", loss_db, air_absorption_db_per_m(8000.0) * 100.0))
    # tunnel images: the coherent sum of a still source's images for a tone, against the formula, with the tail off
    okt = True
    width, height, lane_y, mic_y = 10.0, 5.0, 6.0, 2.0
    worst_t = 0.0
    for f_test in [300.0, 733.0, 1250.0]:
        tone = np.sin(2 * np.pi * f_test * t)
        out, info = tunnel_flyby(tone, sr, np.zeros(len(tone)), width, height, lane_y, mic_y, 0.45, 1.2, 2, 0.9, 0.95, 0.85, directivity=0.0, rh=0.0, tail=False)
        seg = out[sr:3 * sr]
        meas = np.sqrt(2) * np.sqrt(np.mean(seg ** 2, axis=0).sum())  # both channels together: a pan gain pair has unit power
        k = 2 * np.pi * f_test / C
        total = 0.0 + 0.0j
        for y, z, g, my, mz in tunnel_images(width, height, lane_y, 0.45, 2, 0.9, 0.95, 0.85):
            r = np.hypot(y - mic_y, z - 1.2)
            total += g * np.exp(-1j * k * r) / r
        worst_t = max(worst_t, abs(meas - abs(total)) / abs(total))
    # the reflection counts: image (1, 0) is one side-wall reflection, (2, 0) two, (0, -1) one floor reflection
    okc = tunnel_images(10.0, 5.0, 6.0, 0.45, 1, 0.5, 0.25, 0.125)
    gains = {(my, mz): g for y, z, g, my, mz in okc}
    ok_counts = abs(gains[(1, 0)] - 0.5) < 1e-12 and abs(gains[(0, -1)] - 0.25) < 1e-12 and abs(gains[(0, 1)] - 0.125) < 1e-12 and abs(gains[(1, 1)] - 0.0625) < 1e-12
    # the late tail: an impulse in, the decay of the 1 kHz band should follow the RT60 (Schroeder backward integration, 5 to 25 dB below the start)
    ir = tunnel_tail(sr, 4.0, 1.0, 0.1, 3.0, rh=0.0)
    from scipy.signal import butter, sosfilt
    band = sosfilt(butter(2, [707.0, 1414.0], btype="band", fs=sr, output="sos"), ir[:, 0])
    edc = np.cumsum((band ** 2)[::-1])[::-1]
    edc_db = 10 * np.log10(edc / edc[0])
    i5, i25 = np.argmax(edc_db < -5), np.argmax(edc_db < -25)
    rt_meas = 3.0 * (i25 - i5) / sr / 1.0  # 20 dB took (i25 - i5)/sr: RT60 = 3x
    ok_rt = abs(rt_meas - 3.0) / 3.0 < 0.15
    print("tunnel images worst level error %.2f%% (limit 3%%), reflection counts %s, tail RT60 measured %.2f s for 3.00 s %s" % (
        worst_t * 100, "ok" if ok_counts else "WRONG", rt_meas, "ok" if ok_rt else "WRONG"))
    okt = worst_t < 0.03 and ok_counts and ok_rt
    print("frequency worst error %.3f%% (limit 1%%), level worst error %.2f%% (limit 6%%), still source %s" % (worst_f * 100, worst_a * 100, "ok" if ok_still else "WRONG"))
    return 0 if (ok_f and ok_a and ok_still and ok_g and ok_table and ok_air and okt) else 1


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("source", nargs="?")
    ap.add_argument("out", nargs="?")
    ap.add_argument("--v0", type=float, default=17.0, help="speed when the source starts, m/s")
    ap.add_argument("--accel", type=float, default=3.0, help="acceleration along the road, m/s^2")
    ap.add_argument("--distance", type=float, default=6.0, help="lateral distance of the road from the microphone, m")
    ap.add_argument("--height", type=float, default=1.2, help="microphone height above the exhaust, m")
    ap.add_argument("--ref", type=float, default=1.0, help="distance at which the source's level is given, m")
    ap.add_argument("--pan", action="store_true", help="stereo: pan by the source's bearing")
    ap.add_argument("--selftest", action="store_true")
    a = ap.parse_args()
    if a.selftest:
        return selftest()
    if not a.source or not a.out:
        ap.error("source and out are required")
    sr, src = read_wav(a.source)
    out, info = flyby(src, sr, a.v0, a.accel, a.distance, a.height, a.ref, pan=a.pan)
    if out.ndim == 1:
        out = out[:, None]
    scale = write_wav(a.out, sr, out)
    mach = info["mach_r"]
    print("pass: %.2f s heard, closest approach at %.2f s, %.1f m; approach shift x%.3f, recede x%.3f%s" % (
        len(out) / sr, info["closest_s"], float(info["r"].min()), 1 / (1 - mach[0]), 1 / (1 - mach[-1]), "" if scale == 1.0 else ", normalised x%.2f" % scale))
    return 0


if __name__ == "__main__":
    sys.exit(main())
