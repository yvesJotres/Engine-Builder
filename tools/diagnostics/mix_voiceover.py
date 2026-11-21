"""Mixes the tutorial voice-over onto the recorded video.

  python tools/diagnostics/mix_voiceover.py VIDEO.avi RECORD.log VO_DIR OUT.mp4

RECORD.log is the log of record_tutorial.gd (its STEP_START lines give each tutorial step's start time). Line 1 of the voice-over opens step 1, line N+1 speaks at
step N; a line that would run into the next one is delayed until the one before it ends (VO_GAP_S). The game's sound is ducked under the voice. Output: 1280x720 H.264 + AAC.
"""
import re
import subprocess
import sys
from pathlib import Path

import soundfile as sf

FFMPEG = r"C:\Users\Yves Caesario\AppData\Local\Programs\Python\Python312\Lib\site-packages\imageio_ffmpeg\binaries\ffmpeg-win-x86_64-v9.0.2.exe"
LEAD_S = 0.6  # a line starts this long after its step appears
VO_GAP_S = 0.4


def main() -> None:
    video, log, vo, out = sys.argv[1], Path(sys.argv[2]), Path(sys.argv[3]), sys.argv[4]
    starts = {int(m.group(1)): float(m.group(2)) for m in re.finditer(r"STEP_START (\d+) frame \d+ t=([\d.]+)", log.read_text(encoding="utf-8", errors="ignore"))}
    if 1 not in starts:
        raise SystemExit("no STEP_START lines in the log")
    lines = sorted(vo.glob("line_*.wav"), key=lambda p: int(re.search(r"(\d+)", p.stem).group(1)))
    plan, end = [], 0.0
    for path in lines:
        n = int(re.search(r"(\d+)", path.stem).group(1))
        step = max(n - 1, 1)  # line 1 and line 2 both belong to step 1: the intro, then the instruction
        t = max(starts.get(step, 0.0) + LEAD_S, end + VO_GAP_S if n > 1 else 0.0)
        if n == 1:
            t = max(starts[1] - 0.5, 0.2)
        info = sf.info(str(path))
        plan.append((path, t))
        end = t + info.frames / info.samplerate
        print("line %d at %.1f s, %.1f s long (step %d starts %.1f s)" % (n, t, info.frames / info.samplerate, step, starts.get(step, -1)))
    cmd = [FFMPEG, "-hide_banner", "-loglevel", "error", "-y", "-i", video]
    for path, _ in plan:
        cmd += ["-i", str(path)]
    parts, labels = [], []
    for i, (_, t) in enumerate(plan):
        parts.append("[%d:a]aresample=48000,volume=1.6,adelay=%d|%d[v%d]" % (i + 1, int(t * 1000), int(t * 1000), i))
        labels.append("[v%d]" % i)
    parts.append("%samix=inputs=%d:normalize=0,asplit=2[vo][vosc]" % ("".join(labels), len(plan)))
    parts.append("[0:a][vosc]sidechaincompress=threshold=0.02:ratio=8:attack=20:release=400[game]")
    parts.append("[game][vo]amix=inputs=2:normalize=0,alimiter=limit=0.95[a]")
    cmd += ["-filter_complex", ";".join(parts), "-map", "0:v", "-map", "[a]", "-vf", "scale=1280:720", "-c:v", "libx264", "-crf", "27", "-preset", "medium",
            "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "160k", out]
    subprocess.run(cmd, check=True)
    print("wrote", out)


main()
