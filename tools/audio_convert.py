"""Turn any recording (m4a, mp4, mpeg, mp3, ogg, flac, wav ...) into an analysis-ready WAV: mono, PCM, fixed sample rate.

  python tools/audio_convert.py reference_sounds/my_recordings            # a folder: every audio/video file in it
  python tools/audio_convert.py clip.m4a.mpeg other.mp4 --rate 48000 --bits 24

Writes <name>_mono<rate>.wav next to each original (the original is never touched) and prints the format it found, the
length, the peak and RMS level in dBFS, and a clipping warning. Lossy sources (AAC, MP3) are decoded as they are; nothing
can be put back above their cut-off, so the report says so. Levels are not normalised: dB comparisons stay valid.
The decoder is the ffmpeg bundled with `pip install imageio-ffmpeg` (or an ffmpeg on PATH).
"""
import argparse
import shutil
import subprocess
import sys
from pathlib import Path

import numpy as np
import soundfile as sf

MEDIA = {".wav", ".mp3", ".m4a", ".mp4", ".mpeg", ".mpg", ".ogg", ".flac", ".aac", ".mov", ".webm", ".opus"}
LOSSY = {".mp3", ".m4a", ".mp4", ".mpeg", ".mpg", ".aac", ".ogg", ".opus", ".mov", ".webm"}


def ffmpeg_exe() -> str:
    found = shutil.which("ffmpeg")
    if found:
        return found
    try:
        import imageio_ffmpeg
        return imageio_ffmpeg.get_ffmpeg_exe()
    except ImportError:
        sys.exit("No ffmpeg found. Run: python -m pip install imageio-ffmpeg")


def files_from(paths: list[str]) -> list[Path]:
    out = []
    for p in map(Path, paths):
        if p.is_dir():
            out += sorted(f for f in p.iterdir() if f.is_file() and ".mono" not in f.name and "_mono" not in f.name
                          and any(s.lower() in MEDIA for s in f.suffixes))
        elif p.is_file():
            out.append(p)
        else:
            print(f"skip (not found): {p}")
    return out


def db(x: float) -> float:
    return 20.0 * np.log10(max(x, 1e-12))


def convert(src: Path, rate: int, bits: int, ff: str) -> None:
    # the original extension stays in the name, so a clip and its already-extracted .wav do not overwrite each other
    dst = src.with_name(f"{src.stem}_{src.suffix[1:].lower()}_mono{rate}.wav")
    codec = {16: "pcm_s16le", 24: "pcm_s24le", 32: "pcm_f32le"}[bits]
    cmd = [ff, "-y", "-v", "error", "-i", str(src), "-vn", "-ac", "1", "-ar", str(rate), "-c:a", codec, str(dst)]
    result = subprocess.run(cmd, capture_output=True, text=True)
    if result.returncode != 0 or not dst.exists():
        print(f"FAILED {src.name}: {result.stderr.strip()[:200]}")
        return
    x, sr = sf.read(dst, dtype="float64")
    peak = float(np.max(np.abs(x))) if len(x) else 0.0
    rms = float(np.sqrt(np.mean(x * x))) if len(x) else 0.0
    try:
        info = sf.info(src)
        source = f"{info.samplerate} Hz, {info.channels} ch"
    except Exception:  # container soundfile cannot open (mp4, m4a): the decoder read it, the details are not worth a second probe
        source = "decoded by ffmpeg"
    print(f"{src.name}\n  -> {dst.name}  ({source}; now {sr} Hz mono {bits}-bit)")
    print(f"     {len(x) / sr:.2f} s   peak {db(peak):.1f} dBFS   rms {db(rms):.1f} dBFS")
    clipped = int(np.sum(np.abs(x) >= 0.999))
    if clipped >= 3:
        print(f"     WARNING: {clipped} samples sit at full scale, so this clip is clipped; levels near the peaks are not true")
    if src.suffix.lower() in LOSSY:
        print("     note: lossy source; content above its cut-off (about 16 kHz for AAC/MP3) was never there")


def main() -> None:
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")  # file names carry emoji; a Windows console would crash on them
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("paths", nargs="+", help="files and/or folders")
    ap.add_argument("--rate", type=int, default=44100, help="output sample rate (default 44100)")
    ap.add_argument("--bits", type=int, choices=(16, 24, 32), default=16, help="16/24-bit PCM, or 32-bit float")
    a = ap.parse_args()
    ff = ffmpeg_exe()
    todo = files_from(a.paths)
    if not todo:
        sys.exit("nothing to convert")
    for f in todo:
        convert(f, a.rate, a.bits, ff)


if __name__ == "__main__":
    main()
