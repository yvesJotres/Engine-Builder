"""Local ZX-25R SE audio regression check against two untrimmed stock phone recordings."""
import argparse
import subprocess
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy.signal import resample_poly, stft

from audio_lab import GODOT, OUT, RATE, ROOT
import matplotlib.pyplot as plt

STABS = ("2.37:2.81:0.09:0.1408:0.0968,3.22:3.73:0.126:0.1632:0.1122,"
         "4.15:4.79:0.173:0.2048:0.1408")
# Start, end, maximum absolute errors in high-band share and strongest-bin share
# (percentage points). These regression limits allow the documented misses.
WINDOWS = {
    "Idle": (1.40, 2.25, 1.5, 3),
    "Blip 1": (2.57, 2.86, 3, 5),
    "Blip 2": (3.54, 3.80, 4, 9),
    "Blip 3": (4.46, 4.79, 2, 4),
    "Crest": (4.66, 4.80, 8, 6),
    "Coast": (5.25, 5.67, 8, 11),
}


def read(path, offset, seconds):
    x, rate = sf.read(path, always_2d=True)
    start = round(offset * RATE)
    clip = x[start:start + seconds * RATE].mean(axis=1)
    if rate != RATE or len(clip) != seconds * RATE or not np.isfinite(clip).all():
        raise ValueError(f"Expected full-length finite 44.1 kHz audio in {path}")
    return clip


def render(folder, name, seconds, *options):
    path = folder / f"{name}.wav"
    cmd = [GODOT, "--headless", "--path", str(ROOT), "-s",
           "res://tools/diagnostics/audio_lab/render_sound.gd", "--",
           "preset=kawasaki_zx25r_se", "panel=game", "solver=live", "physics_hz=2400",
           f"seconds={seconds}", f"out={path}", *options]
    run = subprocess.run(cmd, capture_output=True, text=True, timeout=180)
    if run.returncode or "LAB_DONE" not in run.stdout or "SCRIPT ERROR" in run.stderr:
        raise RuntimeError(run.stdout + run.stderr)
    return read(path, 0, seconds)


def live_capture(folder):
    """Use the main scene and the Windows mixer, including real playback deadlines."""
    path = folder / "live.wav"
    cmd = [GODOT, "--display-driver", "headless", "--audio-driver", "WASAPI", "--max-fps", "60",
           "--path", str(ROOT), "-s", "res://tools/diagnostics/audio_lab/live_capture.gd",
           "--", str(path), "kawasaki_zx25r_se", STABS]
    run = subprocess.run(cmd, capture_output=True, text=True, timeout=90)
    if run.returncode or "LIVE driver WASAPI" not in run.stdout or "SCRIPT ERROR" in run.stderr:
        raise RuntimeError(run.stdout + run.stderr)
    for line in run.stdout.splitlines():
        if line.startswith("LIVE "):
            print(line)
    x, rate = sf.read(path, always_2d=True)
    if np.max(abs(x)) >= 0.999:
        raise ValueError("Clipping in live playback")
    x = x.mean(axis=1)
    # Remove backend priming silence. Align the relay onset with 5.56 s
    # on the phone, retaining any subsequent frame jitter or latency.
    onset = np.flatnonzero(abs(x) > 1e-4)
    if not onset.size or not np.isfinite(x).all():
        raise ValueError("Missing live starter onset or invalid capture")
    audio = resample_poly(x[onset[0]:], RATE, rate)
    start = round((14 - 5.56) * RATE)
    if len(audio) < start + 8 * RATE:
        raise ValueError("Short live capture")
    return audio[start:start + 8 * RATE], audio[:3 * RATE]


def measure(x, start, end, motor=False):
    segment = x[round(start * RATE):round(end * RATE)]
    n, hop = (1024, 106) if motor else (2048, 248)
    f, _, z = stft(segment, RATE, nperseg=n, noverlap=n-hop, nfft=2*n)
    e = abs(z)**2
    selected = e[(f > 200) & (f < 10000)]
    if segment.std() < 1e-6 or np.any(selected.sum(axis=0) == 0):
        raise ValueError(f"Silent audio in {start} to {end} seconds")
    if motor:
        return np.array([100 * e[(f >= a) & (f < b)].sum() / e.sum()
                         for a, b in [(800, 1800), (1800, 3700)]])
    bands = np.histogram(f, [0, 120, 300, 650, 1250, 2500, 5000, 10000, RATE/2],
                         weights=e.sum(axis=1))[0] * 100 / e.sum()
    tone = 100 * np.median(selected.max(axis=0) / selected.sum(axis=0))
    return bands, tone


def check_full_throttle(x):
    """Guard against gear buzz and a pure intake whistle at the ZX limiter.

    These are mix limits. The stock videos contain no sustained limiter run.
    Around 16,500 rpm the four fires near 550 Hz and the 30-tooth mesh
    runs near 8.25 kHz. Measure the entire bands to include speed changes.
    """
    f, _, z = stft(x, RATE, nperseg=2048, noverlap=1800, nfft=4096)
    power = (abs(z[:, 2:-2])**2).sum(axis=1)
    if power.sum() <= 0 or not np.isfinite(power).all():
        return False
    power *= 100 / power.sum()
    body = power[(f >= 300) & (f < 650)].sum()
    mesh = power[(f >= 7500) & (f < 9000)].sum()
    peak = f[power.argmax()]
    print(f"Full throttle: peak {peak:.0f} Hz, 300-650 Hz {body:.1f}%, 7.5-9 kHz {mesh:.1f}%")
    return 475 < peak < 600 and 25 < body < 80 and mesh < 5


def levels(start, blips):
    """Raw mono RMS, before any peak matching. Keep one gain across the whole take."""
    def db(x, a, b):
        return 20 * np.log10(max(x[round(a*RATE):round(b*RATE)].std(), 1e-9))

    return np.array([db(start, .15, .32)] + [
        db(blips, *WINDOWS[name][:2]) for name in ("Idle", "Blip 1", "Blip 2", "Blip 3", "Coast")
    ])


def check_levels(label, phone, start, blips):
    actual = levels(start, blips)
    print(label, actual.round(1), "relative to starter", (actual[1:] - actual[0]).round(1))
    # Phone AGC and distance affect absolute levels. Compare the change
    # from cranking, plus digital floors so turning everything down fails.
    delta = (actual[1:] - actual[0]) - (phone[1:] - phone[0])
    return (np.all(np.abs(delta) <= [5, 6, 6, 6, 8])
            and actual[1] >= -27 and actual[4] >= -21
            and min(actual[2:5]) >= actual[0] + 3
            and actual[4] >= actual[5] + 6)


def balance_clip(start, blips):
    """Join the short start to the three blips without changing gain."""
    a, b = start[:2*RATE].copy(), blips[2*RATE:].copy()
    fade = np.linspace(0, 1, 441)
    a[-441:] *= fade[::-1]
    b[:441] *= fade
    return np.concatenate([a, b])


def comparison(path, title, clips, peak_match=True):
    """Use peak matching for timbre comparisons only."""
    fig, axes = plt.subplots(len(clips), 1, figsize=(12, 2.45*len(clips)+1), layout="constrained")
    fig.suptitle(f"ZX-25R SE   /   {title}", weight="bold", fontsize=16)
    playback = []
    offset = 0
    for ax, (label, raw) in zip(axes, clips):
        x = raw - raw.mean()
        # Fade the lab's first block before matching peaks. A startup
        # transient on a warmed engine must not set the gain for all 8 s.
        fade = np.linspace(0, 1, 132)
        x[:132] *= fade
        x[-132:] *= fade[::-1]
        if peak_match:
            x *= 0.85 / np.max(np.abs(x))
        if playback:
            playback.append(np.zeros(RATE//2))
            offset += 0.5
        playback.append(x)
        f, t, z = stft(x, RATE, nperseg=2048, noverlap=1916)
        keep = f <= 12000
        im = ax.imshow(20*np.log10(abs(z[keep])+1e-9), extent=(0, t[-1], 0, f[keep][-1]/1000),
                       origin="lower", aspect="auto", cmap="magma", vmin=-78, vmax=-15)
        ax.set_title(f"{label}    /    WAV at {offset:g} s", loc="left", fontsize=11)
        ax.set_ylabel("kHz")
        ax.set_xlabel("Seconds into clip")
        offset += len(x) / RATE
    fig.colorbar(im, ax=axes, label="dBFS after peak matching" if peak_match else "dBFS", shrink=0.86)
    fig.savefig(path.with_suffix(".png"), dpi=140)
    plt.close(fig)
    sf.write(path.with_suffix(".wav"), np.concatenate(playback), RATE)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--refs", type=Path, default=OUT / "zx25r_se_physics")
    parser.add_argument("--out", type=Path, default=OUT / "zx25r_live_check")
    parser.add_argument("--before", type=Path, help="Optional earlier 8-second blip WAV")
    parser.add_argument("--live", action="store_true", help="Also capture the running game on Windows")
    args = parser.parse_args()
    folder = args.out.resolve()
    folder.mkdir(parents=True, exist_ok=True)
    ref_a, ref_b = [args.refs / name for name in ("stockA.wav", "stockB.wav")]
    stock = read(ref_b, 14, 8)
    starts = [("Short start", read(ref_b, 5.56, 3), .15, .32, [8, 8]),
              ("Long start", read(ref_a, 4.99, 2), .25, .92, [8, 21])]
    clips = [("Stock B", stock)]
    if args.before:
        clips.append(("Before", read(args.before, 0, 8)))
    game = render(folder, "blips", 8, "profile=stabs", "warmup=7", f"stabs={STABS}")
    clips.append(("Audio Lab", game))
    lab_index = len(clips) - 1
    if args.live:
        live, live_start = live_capture(folder)
        clips.append(("Live WASAPI", live))
    failed = []
    print("Each pair is 5-10 kHz % / strongest bin %. Band distance is in percentage points.")
    print("Window    " + "".join(f"{label:>20}" for label, _ in clips) + "   Band distance")
    distances = []
    for name, (a, b, high_limit, tone_limit) in WINDOWS.items():
        values = [measure(x, a, b) for _, x in clips]
        bands, tone = values[0]
        current, peak = values[lab_index]
        distances.append([np.abs(v-bands).sum()/2 for v, _ in values[1:]])
        print(f"{name:10}" + "".join(f"{v[6]:13.1f}/{t:5.1f} " for v, t in values),
              "  ", np.round(distances[-1], 1))
        if abs(current[6]-bands[6]) > high_limit or abs(peak-tone) > tone_limit:
            failed.append(name)
    mean = np.mean(distances, axis=0)
    print("Mean band distance", np.round(mean, 1))
    # The lab is deterministic. Report the frame-paced mix separately,
    # and let the capture probe enforce the playback deadlines.
    if mean[lab_index-1] > 32:
        failed.append("spectral balance")
    comparison(folder / "revs", "Three neutral throttle blips", clips)
    cycle = render(folder, "cycle", 7, "profile=cycle")
    if not check_full_throttle(cycle[round(5.49*RATE):round(6.22*RATE)]):
        failed.append("full throttle buzz")
    crank = [cycle[:3*RATE],
             render(folder, "delayed", 2, "profile=crank", "ignition_at=0.96", "release_at=1.35")]
    print("Raw RMS dBFS for starter, idle, blips 1-3 and coast")
    phone = levels(starts[0][1], stock)
    print("Stock B", phone.round(1), "relative to starter", (phone[1:] - phone[0]).round(1))
    if not check_levels("Audio Lab", phone, crank[0], game):
        failed.append("engine/starter levels")
    if args.live and not check_levels("Live WASAPI", phone, live_start, live):
        failed.append("live engine/starter levels")
    balance = [("Stock B", balance_clip(starts[0][1], stock)),
               ("Audio Lab", balance_clip(crank[0], game))]
    if args.live:
        balance.append(("Live WASAPI", balance_clip(live_start, live)))
    comparison(folder / "balance", "Starter and revs at original levels", balance, peak_match=False)
    motor_clips = []
    print("Crank energy in 800-1800 and 1800-3700 Hz (%)")
    for (name, phone, a, b, limit), simulated in zip(starts, crank):
        ref, result = [measure(x, a, b, motor=True) for x in (phone, simulated)]
        print(name, "phone", ref.round(1), "game", result.round(1))
        if np.any(abs(ref-result) > limit):
            failed.append(name)
        motor_clips.extend([(name + " / stock", phone), (name + " / simulation", simulated)])
        if args.live and name == "Short start":
            print("Live short start", measure(live_start, a, b, motor=True).round(1))
            motor_clips.append(("Short start / live WASAPI", live_start))
    comparison(folder / "starts", "Starter and catch", motor_clips)
    if failed:
        raise SystemExit("FAIL " + ", ".join(failed))
    print("PASS stock audio regression limits")


if __name__ == "__main__":
    main()
