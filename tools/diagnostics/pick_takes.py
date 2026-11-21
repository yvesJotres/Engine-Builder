"""Picks the cleanest take of each regenerated phrase (the folders tools/diagnostics/redo_sentence.py --jobs wrote) and writes it, trimmed, as best.wav next to its takes.

  "C:/Users/Yves Caesario/AppData/Local/Programs/Python/Python312/python.exe" tools/diagnostics/pick_takes.py OUT_DIR name="the words it should say" [name2="..."]

For every take: Whisper small (CPU) must hear exactly the words; the pitch must be in the narrator's range (100-150 Hz); the take is trimmed to its words (from 80 ms before the first
to 250 ms after the last, with a fade, which also removes the noise some takes run on with after the speech) and the trimmed take must be dry (echo tail <= 0.2 s, noise floor under -50 dB). Of the takes that pass,
the best has the lowest echo tail, then the pitch nearest 125 Hz. Prints every take's verdict and the winner; with no winner, nothing is written.
"""
import sys
from pathlib import Path

import numpy as np
import soundfile as sf

sys.path.insert(0, str(Path(__file__).parent))
import check_clarity as cc  # noqa: E402

PITCH_NARROWS = (100.0, 150.0)


def main() -> None:
    folder = Path(sys.argv[1])
    jobs = dict(a.split("=", 1) for a in sys.argv[2:])
    from faster_whisper import WhisperModel
    model = WhisperModel(str(cc.MODEL), device="cpu", compute_type="int8", local_files_only=True)
    for name, words in jobs.items():
        best = None
        print("== %s: %s" % (name, words))
        for take in sorted((folder / name).glob("take_*.wav")):
            x, sr = sf.read(str(take), dtype="float32")
            y = np.interp(np.linspace(0, len(x) - 1, int(len(x) * 16000 / sr)), np.arange(len(x)), x).astype("float32")
            segments, _ = model.transcribe(y, language="en", beam_size=5, condition_on_previous_text=False, word_timestamps=True)
            heard_words = [w for s in segments for w in s.words]
            if not heard_words:
                print("  %s  heard nothing" % take.stem)
                continue
            heard = " ".join(w.word.strip() for w in heard_words)
            diff = cc.differences(words, heard)
            begin = max(int((heard_words[0].start - 0.08) * sr), 0)
            end = min(int((heard_words[-1].end + 0.25) * sr), len(x))
            clip = x[begin:end].copy()
            fade = int(0.08 * sr)
            clip[-fade:] *= np.linspace(1, 0, fade)
            clip[:int(0.01 * sr)] *= np.linspace(0, 1, int(0.01 * sr))
            e = cc.levels(clip, sr)
            tail, floor = cc.tail_and_floor(e)
            p = cc.median_pitch(clip, sr)
            ok = not diff and PITCH_NARROWS[0] <= p <= PITCH_NARROWS[1] and tail <= 0.2 and floor <= -50.0 # a floor above -50 dB is noise or echo between the words
            print("  %s  pitch %3.0f  tail %.2f  floor %4.0f  %s  heard '%s'%s" % (take.stem, p, tail, floor, "OK " if ok else "   ", heard, "" if not diff else "  " + str(diff)))
            if ok:
                key = (tail, abs(p - 125.0))
                if best is None or key < best[0]:
                    best = (key, clip, sr, take.stem)
        if best is None:
            print("  -> no take passes")
            continue
        sf.write(str(folder / name / "best.wav"), best[1], best[2])
        print("  -> best: %s" % best[3])


if __name__ == "__main__":
    main()
