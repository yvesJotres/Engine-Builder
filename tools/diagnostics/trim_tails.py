"""Cuts the ringing tail off the end of narration clips: the clip ends 0.2 s after its last word, with a 120 ms fade.

  "C:/Users/Yves Caesario/AppData/Local/Programs/Python/Python312/python.exe" tools/diagnostics/trim_tails.py [--write] name [name...]

The last word's end comes from Whisper small's word times (CPU). A clip whose tail after the last loud moment is long (tools/diagnostics/check_clarity.py's `tail`) rings on after the
words; this cuts it. The original goes to vo_draft/_before_tail/ the first time. Without --write it only prints the new lengths and tails.
"""
import shutil
import sys
from pathlib import Path

import numpy as np
import soundfile as sf

sys.path.insert(0, str(Path(__file__).parent))
import check_clarity as cc  # noqa: E402

DIR = Path("D:/Projects/Engine Builder/assets/tutorial/vo_draft")


def main() -> None:
    write = "--write" in sys.argv
    names = [a for a in sys.argv[1:] if not a.startswith("--")]
    from faster_whisper import WhisperModel
    model = WhisperModel(str(cc.MODEL), device="cpu", compute_type="int8", local_files_only=True)
    for name in names:
        path = DIR / (name + ".wav")
        x, sr = sf.read(str(path), dtype="float32")
        y = np.interp(np.linspace(0, len(x) - 1, int(len(x) * 16000 / sr)), np.arange(len(x)), x).astype("float32")
        segments, _ = model.transcribe(y, language="en", beam_size=5, condition_on_previous_text=False, word_timestamps=True)
        words = [w for s in segments for w in s.words]
        if not words:
            print(name, "heard nothing")
            continue
        end = min(int((words[-1].end + 0.20) * sr), len(x))
        clip = x[:end].copy()
        fade = int(0.12 * sr)
        clip[-fade:] *= np.linspace(1, 0, fade)
        tail_before = cc.tail_and_floor(cc.levels(x, sr))[0]
        tail_after = cc.tail_and_floor(cc.levels(clip, sr))[0]
        print("%-16s %.1f s -> %.1f s, tail %.2f -> %.2f s (last word '%s')" % (name, len(x) / sr, len(clip) / sr, tail_before, tail_after, words[-1].word.strip()))
        if write:
            backup = DIR / "_before_tail"
            backup.mkdir(exist_ok=True)
            if not (backup / path.name).exists():
                shutil.copy2(path, backup / path.name)
            sf.write(str(path), clip, sr)


if __name__ == "__main__":
    main()
