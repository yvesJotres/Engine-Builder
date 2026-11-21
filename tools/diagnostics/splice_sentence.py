"""Replaces the first sentence of a voice line with a better take and keeps the rest of the line as it is.

  python tools/diagnostics/splice_sentence.py LINE.wav NEW_TAKE.wav KEEP_FROM_S [gap_s]

KEEP_FROM_S is the second in LINE.wav where the sentence to keep begins (the end of the pause after the sentence being replaced). The new take is trimmed to its speech with 60 ms
of quiet at both ends, a gap of gap_s (default 0.30) is put after it, and the kept part follows from 40 ms before its first word. The original goes to _before_splice/ beside the line first.
"""
import shutil
import sys
from pathlib import Path

import numpy as np
import soundfile as sf


def trim(x, sr, edge=0.06, threshold_db=-42.0):
    hop = int(0.01 * sr)
    n = len(x) // hop
    level = 20 * np.log10(np.sqrt((x[:n * hop].reshape(n, hop) ** 2).mean(1)) + 1e-9)
    loud = np.flatnonzero(level > level.max() + threshold_db)
    return x[max(loud[0] * hop - int(edge * sr), 0):min((loud[-1] + 1) * hop + int(edge * sr), len(x))]


def main() -> None:
    line, take = Path(sys.argv[1]), Path(sys.argv[2])
    keep_from = float(sys.argv[3])
    gap = float(sys.argv[4]) if len(sys.argv) > 4 else 0.30
    base, sr = sf.read(str(line), dtype="float32")
    new, sr2 = sf.read(str(take), dtype="float32")
    assert sr == sr2, "sample rates differ"
    kept = base[max(int((keep_from - 0.04) * sr), 0):]
    out = np.concatenate([trim(new, sr), np.zeros(int(gap * sr), dtype="float32"), kept])
    backup = line.parent / "_before_splice"
    backup.mkdir(exist_ok=True)
    if not (backup / line.name).exists():
        shutil.copy2(line, backup / line.name)
    sf.write(str(line), out, sr)
    print("%s: %.1f s -> %.1f s (new sentence %.1f s)" % (line.name, len(base) / sr, len(out) / sr, len(trim(new, sr)) / sr))


main()
