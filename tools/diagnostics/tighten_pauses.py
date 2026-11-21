"""Shortens the long silences inside the newly generated tutorial clips, and trims their ends, so the narrator does not leave dead air between sentences.

  "C:/Users/Yves Caesario/AppData/Local/Programs/Python/Python312/python.exe" tools/diagnostics/tighten_pauses.py [--write] [names...]

The generator joins each sentence with its own quiet at both ends, which makes a 1.2 to 1.8 s gap between sentences; a speaker's pause is about 0.45 s. A silence inside a
clip longer than MAX_PAUSE_S is cut down to KEEP_PAUSE_S (the middle is removed; both sides are near silence, so there is no click), and the clip's start and end are trimmed
to EDGE_S of quiet. Without --write it only prints the new lengths. With --write the original goes to vo_draft/_before_tighten/ first. The recorded lines (line_N)
and the clips cut from them are never touched: only clips from the generation runs.
"""
import shutil
import sys
from pathlib import Path

import numpy as np
import soundfile as sf

DIR = Path("D:/Projects/Engine Builder/assets/tutorial/vo_draft")
SKIP = {"line_%d" % i for i in range(1, 9)} | {"welcome_a", "wake", "hold_starter", "fire_idle", "blip", "climb_fall", "engine_page", "raise_cyl", "keeps_running", "no_reload",
                                              "set_back_two", "hear_difference", "compression", "dyno_wait", "power_curve", "loop", "change_part", "listen", "measure", "real_bike"}
THRESHOLD_DB = -42.0
MAX_PAUSE_S = 0.65
KEEP_PAUSE_S = 0.45
EDGE_S = 0.06


def tighten(x, sr):
    hop = int(0.01 * sr)
    n = len(x) // hop
    level = 20 * np.log10(np.sqrt((x[:n * hop].reshape(n, hop) ** 2).mean(1)) + 1e-9)
    loud = np.flatnonzero(level > level.max() + THRESHOLD_DB)
    if len(loud) == 0:
        return x
    start, end = max(loud[0] - int(EDGE_S / 0.01), 0), min(loud[-1] + int(EDGE_S / 0.01), n - 1)
    pieces, frame = [], start
    gaps = np.flatnonzero(np.diff(loud) > int(MAX_PAUSE_S / 0.01))
    for g in gaps:
        quiet_from, quiet_to = loud[g] + 1, loud[g + 1]
        keep = int(KEEP_PAUSE_S / 0.01 / 2)
        pieces.append(x[frame * hop:(quiet_from + keep) * hop])
        frame = quiet_to - keep
    pieces.append(x[frame * hop:(end + 1) * hop])
    return np.concatenate(pieces)


def main() -> None:
    write = "--write" in sys.argv
    only = [a for a in sys.argv[1:] if not a.startswith("--")]
    for path in sorted(DIR.glob("*.wav")):
        if path.stem in SKIP or (only and path.stem not in only):
            continue
        x, sr = sf.read(str(path), dtype="float32")
        if x.ndim > 1:
            x = x.mean(1)
        y = tighten(x, sr)
        if len(y) >= len(x) - int(0.1 * sr):
            continue
        print("%-16s %.1f s -> %.1f s" % (path.stem, len(x) / sr, len(y) / sr))
        if write:
            backup = DIR / "_before_tighten"
            backup.mkdir(exist_ok=True)
            if not (backup / path.name).exists():
                shutil.copy2(path, backup / path.name)
            sf.write(str(path), y, sr)


main()
