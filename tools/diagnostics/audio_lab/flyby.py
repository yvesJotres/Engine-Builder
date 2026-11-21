"""A realistic fly-by of a preset: the engine sound of a full-throttle pull through several gears, heard by a roadside microphone in the open or in a tunnel.

What it builds:
  1. the source: one render of the simulator per stretch (render_sound.gd, profile=sweep, the rpm imposed): each gear wide open, and between gears a
     short closed-throttle gap (the shift) with the rpm falling to the next gear's. The rpm follows the road speed through the gear ratios, so the engine
     orders track the bike as on a road. The stretches are joined with short crossfades.
  2. the pass, in doppler.py: Doppler shift, 1/r and the moving-monopole level, ISO 9613-1 air absorption, a mild tailpipe directivity, the stereo bearing and
     either the road's ground reflection (open road) or a rectangular tunnel (image sources of the cross-section plus a diffuse tail with a set RT60).
Run: python flyby.py --preset honda_cbr250rr_2020 --tunnel --out reports/flyby/cbr250rr_tunnel.wav [--reuse]
     --sequence "2:8000:13500:3.2,3:auto:13500:2.6,4:auto:13600:2.0"   gear:from_rpm:to_rpm:acceleration (m/s^2); "auto" starts where the shift left the rpm
"""
import argparse
import json
import subprocess
import sys
import wave
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path.insert(0, str(HERE))
import doppler  # noqa: E402

GODOT = r"D:\Program Files (x86)\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe"
COAST_DECEL = 0.6  # m/s^2 at the shift: drag and engine braking with the throttle shut; an estimate


def find(d, key):
    """The first value for `key` anywhere in a nested preset."""
    if isinstance(d, dict):
        if key in d:
            return d[key]
        for v in d.values():
            r = find(v, key)
            if r is not None:
                return r
    return None


def render_segment(preset, name, seconds, rpm_from, rpm_to, throttle, out_dir, reuse):
    out = out_dir / f"{preset}_{name}_{rpm_from:.0f}_{rpm_to:.0f}_{seconds:.2f}s.wav"  # the parameters are in the name, so --reuse never picks up another stretch
    if not (reuse and out.exists()):
        cmd = [GODOT, "--headless", "--path", str(ROOT), "-s", "res://tools/diagnostics/audio_lab/render_sound.gd", "--",
               f"preset={preset}", f"seconds={seconds:.4f}", "profile=sweep", f"rpm_from={rpm_from:.1f}", f"rpm_to={rpm_to:.1f}", f"throttle={throttle}", f"out={out}"]
        subprocess.run(cmd, capture_output=True, text=True, timeout=900, check=True)
    return out


def read_mono(path):
    with wave.open(str(path), "rb") as w:
        sr, ch = w.getframerate(), w.getnchannels()
        data = np.frombuffer(w.readframes(w.getnframes()), "<i2").astype(float) / 32768.0
    return sr, data.reshape(-1, ch).mean(axis=1)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--preset", default="kawasaki_zx25r")
    ap.add_argument("--out", default=str(ROOT / "reports/flyby/flyby.wav"))
    ap.add_argument("--reuse", action="store_true", help="reuse segments already rendered")
    ap.add_argument("--sequence", default="2:9000:15500:4.0,3:auto:15000:3.0", help="gear:from_rpm:to_rpm:accel, comma separated")
    ap.add_argument("--shift-gap", type=float, default=0.25, help="s of closed throttle at each shift")
    ap.add_argument("--closest-at", type=float, default=0.45, help="the bike is level with the microphone at this fraction of the pass")
    ap.add_argument("--tunnel", action="store_true", help="a road tunnel instead of open road")
    ap.add_argument("--rt60", type=float, default=3.0, help="tunnel RT60 at mid frequencies, s")
    ap.add_argument("--tail-gain", type=float, default=1.0)
    ap.add_argument("--distance", type=float, default=6.0, help="open road: lateral distance to the microphone, m")
    ap.add_argument("--mic-height", type=float, default=1.2)
    ap.add_argument("--src-height", type=float, default=0.45)
    ap.add_argument("--title", default="")
    ap.add_argument("--qs", action="store_true", help="one continuous render with the quickshifter cutting the spark at each shift and the pipe solver burning the unlit charge (the bang); needs a preset with a quickshifter")
    ap.add_argument("--headroom", type=float, default=0.25, help="--qs: the exhaust leveller is held from the first cut, at its gain times this, so the bang keeps its loudness over the note")
    ap.add_argument("--min-db", type=float, default=-40.0, help="the quietest 100 ms may be no further than this below the loudest")
    ap.add_argument("--length", type=float, default=0.0, help="cut the result to this many seconds (the last 0.4 s fades), 0 keeps it all")
    a = ap.parse_args()

    spec = json.load(open(ROOT / "assets/engines" / f"{a.preset}.json"))
    ratios = find(spec, "gear_ratios")
    overall = lambda g: find(spec, "primary_ratio") * ratios[g - 1] * find(spec, "final_drive")
    radius = (find(spec, "rear_rim_in") * 25.4 * 0.5 + find(spec, "rear_tire_width_mm") * find(spec, "rear_tire_aspect")) / 1000.0
    to_speed = lambda rpm, g: rpm * 2 * np.pi / 60.0 / overall(g) * radius  # m/s
    to_rpm = lambda v, g: v / radius * overall(g) * 60.0 / (2 * np.pi)

    out_dir = ROOT / "reports/flyby"
    out_dir.mkdir(parents=True, exist_ok=True)
    # the plan: (name, seconds, rpm_from, rpm_to, throttle, speed_from, speed_to)
    plan, v_now = [], None
    for i, item in enumerate(a.sequence.split(",")):
        g_s, r0_s, r1_s, acc_s = item.split(":")
        g, r1, acc = int(g_s), float(r1_s), float(acc_s)
        if i > 0:  # the shift: throttle shut, the rpm falls to the new gear's at the speed the bike coasts to
            v_after = v_now - COAST_DECEL * a.shift_gap
            r0 = to_rpm(v_after, g) if r0_s == "auto" else float(r0_s)
            plan.append(("seg_shift%d" % i, a.shift_gap, to_rpm(v_now, prev_gear), r0, 0.0, v_now, v_after))
            v_now = v_after
        else:
            r0 = float(r0_s)
            v_now = to_speed(r0, g)
        v_to = to_speed(r1, g)
        plan.append(("seg_gear%d_%d" % (g, i), (v_to - v_now) / acc, r0, r1, 1.0, v_now, v_to))
        v_now, prev_gear = v_to, g
    total = sum(p[1] for p in plan)
    print("plan: %.2f s of emission; %s" % (total, "; ".join("%s %.2f s %.0f to %.0f rpm" % (p[0], p[1], p[2], p[3]) for p in plan)))
    parts, sr = [], 44100
    if a.qs:
        # one continuous run: the pipe has to be hot and the unlit charge has to be in it when the spark comes back, so the shift cannot be a separate render
        lead = 0.6  # s rendered and thrown away first: the leveller and the pipe need a moment to settle before the recording is the engine
        t, track, qs_times = lead, [], []
        for name, seconds, r0, r1, thr, v0, v1 in plan:
            if not track:
                track.extend([(0.0, r0), (lead, r0)])
            if thr == 0.0:
                qs_times.append(t)  # a shift: the spark is cut, the throttle shut, the rpm falls to the next gear's
            t += seconds
            track.append((t, r1))
        out = out_dir / ("%s_qs_%s.wav" % (a.preset, abs(hash(a.sequence + str(a.shift_gap) + str(a.headroom) + "lead")) % 10 ** 8))
        if not (a.reuse and out.exists()):
            cmd = [GODOT, "--headless", "--path", str(ROOT), "-s", "res://tools/diagnostics/audio_lab/render_sound.gd", "--", f"preset={a.preset}", f"seconds={t:.4f}",
                   "profile=sweep", "track=" + ",".join("%.4f:%.1f" % p for p in track), "qs=" + ",".join("%.4f" % x for x in qs_times), f"freeze={a.headroom}", "freeze_at=0.45", "solver=offline", "throttle=1", f"out={out}"]
            proc = subprocess.run(cmd, capture_output=True, text=True, timeout=1800, check=True)
            print(chr(10).join(l for l in proc.stdout.splitlines() if l.startswith("LAB_BURN") or l.startswith("LAB_RADIATED") or l.startswith("LAB_FLOW")))
        sr, src = read_mono(out)
        src = src[int(lead * sr):]
    else:
        for name, seconds, r0, r1, thr, v0, v1 in plan:
            path = render_segment(a.preset, name, seconds, r0, r1, thr, out_dir, a.reuse)
            sr, x = read_mono(path)
            parts.append(x[: int(seconds * sr)])
        fade = int(0.008 * sr)  # 8 ms crossfades between the segments
        src = parts[0]
        for nxt in parts[1:]:
            ramp = np.linspace(0, 1, fade)
            src = np.concatenate([src[:-fade], src[-fade:] * (1 - ramp) + nxt[:fade] * ramp, nxt[fade:]])
    # speed along the road for every source sample (each stretch accelerates or coasts linearly between its two speeds)
    speed = np.concatenate([np.linspace(p[5], p[6], int(p[1] * sr)) for p in plan])
    speed = np.interp(np.arange(len(src)), np.arange(len(speed)), speed)
    if a.tunnel:
        heard, info = doppler.tunnel_flyby(src, sr, speed, rt60=a.rt60, tail_gain=a.tail_gain, closest_at=a.closest_at, src_height=a.src_height, mic_height=a.mic_height)
    else:
        heard, info = doppler.flyby_profile(src, sr, speed, distance=a.distance, src_height=a.src_height, mic_height=a.mic_height, closest_at=a.closest_at)
    if a.length > 0 and len(heard) > a.length * sr:
        heard = heard[: int(a.length * sr)].copy()
        heard[-int(0.4 * sr):] *= np.linspace(1, 0, int(0.4 * sr))[:, None] if heard.ndim == 2 else np.linspace(1, 0, int(0.4 * sr))
    heard = heard * (0.89 / float(np.max(np.abs(heard))))  # the whole pass scaled together to a comfortable level: the loudness change is kept, the absolute level is not a measurement
    mono = heard.mean(axis=1) if heard.ndim == 2 else heard
    win = int(0.1 * sr)  # silence check: the level of every 100 ms against the loudest, over the whole file
    levels = np.array([np.sqrt(np.mean(mono[i:i + win] ** 2)) for i in range(0, len(mono) - win, win)])
    levels_db = 20 * np.log10(np.maximum(levels, 1e-9) / levels.max())
    quiet = int(np.argmin(levels_db))
    print("quietest 100 ms: %.1f dB below the loudest, at %.1f s (limit %.0f dB)" % (-levels_db[quiet], quiet * 0.1, a.min_db))
    if levels_db[quiet] < a.min_db:
        print("SILENCE: part of the file is quieter than the limit; change the pass (a shorter approach, less reverb fade) and render again")
        sys.exit(1)
    doppler.write_wav(a.out, sr, heard)
    print("wrote %s: %.2f s, closest approach %.2f s at %.1f m, %.0f km/h" % (a.out, len(heard) / sr, info["closest_s"], info["r"].min(), float(np.interp(info["closest_s"], info["t_out"], info["speed_kmh"]))))
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    from scipy.signal import spectrogram
    f, t, S = spectrogram(heard.mean(axis=1), sr, nperseg=4096, noverlap=3584)
    fig, ax = plt.subplots(figsize=(13, 5))
    ax.pcolormesh(t, f, 10 * np.log10(S + 1e-14), vmin=-105, vmax=-35, shading="auto", cmap="magma")
    ax.set_ylim(0, 8000)
    ax.set_xlabel("time, s")
    ax.set_ylabel("Hz")
    ax.set_title(a.title or "%s fly-by%s, closest approach at %.1f s" % (a.preset, " in a tunnel (RT60 %.1f s)" % a.rt60 if a.tunnel else "", info["closest_s"]))
    fig.tight_layout()
    fig.savefig(Path(a.out).with_suffix(".png"), dpi=110)


if __name__ == "__main__":
    main()
