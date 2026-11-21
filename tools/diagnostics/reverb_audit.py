"""Flags reverb in a folder of voice clips and cuts the wet parts out, read-only on the source.

  "C:/Users/Yves Caesario/AppData/Local/Programs/Python/Python312/python.exe" tools/diagnostics/reverb_audit.py SRC_DIR OUT_DIR

Per clip it measures how far the level falls from the end of each word into the pause after it (a dry voice falls 35 dB or more; under 22 is ringing), and the tail after the last word.
  middle  one or more pauses inside the clip ring: the span from that word's end to the next word is cut out (OUT/middle/NAME_t12.3.wav, with 0.25 s of context each side)
  end     the tail after the last word takes longer than 0.35 s to fall 40 dB: the last word and its tail are cut out (OUT/end/NAME_end.wav)
  whole   most of the clip's pauses ring, or it has no true silence at all (the quiet frames never fall below -50 dB): the whole clip is copied (OUT/whole/NAME.wav)
The source is only read; everything written goes under OUT_DIR. A report (report.md) lists every flagged clip with its numbers, and the clean ones are counted.
"""
import sys
from pathlib import Path

import numpy as np
import soundfile as sf

sys.path.insert(0, str(Path(__file__).parent))
import check_clarity as cc  # noqa: E402

RING_DB, TAIL_S, FLOOR_DB = 12.0, 0.8, -42.0 # calibrated on the Ballas set: its median pause drop is 17 dB, so only the clearly wet are flagged


def pauses(x, sr):
    """(word end s, next word start s, drop dB) for each pause of 0.15 s or more"""
    n = int(0.01 * sr)
    k = len(x) // n
    e = 20 * np.log10(np.sqrt((x[:k * n].reshape(k, n) ** 2).mean(1)) + 1e-9)
    e = e - e.max()
    loud = np.flatnonzero(e > -30)
    out = []
    for i in np.flatnonzero(np.diff(loud) > 15):
        end, nxt = loud[i], loud[i + 1]
        out.append((end * 0.01, nxt * 0.01, float(e[max(end - 2, 0):end + 1].mean() - e[end + 3:nxt].min())))
    return out, e


def cut(x, sr, a, b):
    return x[max(int((a - 0.25) * sr), 0):min(int((b + 0.25) * sr), len(x))]


def main() -> None:
    src, out = Path(sys.argv[1]), Path(sys.argv[2])
    for sub in ("middle", "end", "whole"):
        (out / sub).mkdir(parents=True, exist_ok=True)
    files = sorted(p for p in src.iterdir() if p.suffix.lower() in (".ogg", ".wav", ".flac", ".mp3"))
    lines, clean = [], 0
    for path in files:
        x, sr = sf.read(str(path), dtype="float32")
        if x.ndim > 1:
            x = x.mean(1)
        gaps, e = pauses(x, sr)
        tail, floor = cc.tail_and_floor(e)
        wet = [g for g in gaps if g[2] < RING_DB]
        why = []
        if gaps and len(wet) * 2 > len(gaps) or (not gaps and floor > FLOOR_DB):
            why.append("whole")
            sf.write(str(out / "whole" / (path.stem + ".wav")), x, sr)
        elif wet:
            why.append("middle")
            for a, b, d in wet:
                sf.write(str(out / "middle" / ("%s_t%.1f.wav" % (path.stem, a))), cut(x, sr, a, b), sr)
        if tail > TAIL_S and "whole" not in why:
            why.append("end")
            loud = np.flatnonzero(e > -20)
            sf.write(str(out / "end" / (path.stem + "_end.wav")), x[max(int((loud[-1] * 0.01 - 0.6) * sr), 0):], sr)
        if why:
            lines.append("| %s | %s | %.1f s | %d of %d pauses ring (%s) | tail %.2f s | floor %.0f dB |" % (
                path.name, ", ".join(why), len(x) / sr, len(wet), len(gaps), ", ".join("%.1fs:%.0fdB" % (a, d) for a, b, d in wet[:6]), tail, floor))
        else:
            clean += 1
    report = "# Reverb audit of %s\n\n%d clips, %d clean, %d flagged.\n\n| clip | where | length | pauses | tail | floor |\n|---|---|---|---|---|---|\n%s\n" % (
        src, len(files), clean, len(lines), "\n".join(lines))
    (out / "report.md").write_text(report, encoding="utf-8")
    print(report[:3000])


if __name__ == "__main__":
    main()
