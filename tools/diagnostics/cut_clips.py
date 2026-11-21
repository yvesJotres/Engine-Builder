"""Cuts the recorded tutorial lines (assets/tutorial/vo_draft/line_N.wav) into smaller clips at their clean pauses, so a short phrase can be reused on its own
without generating the sentence again.

  F:/Tools/Qwen3-TTS-trainer/.venv/Scripts/python.exe tools/diagnostics/cut_clips.py [--write] [--check]

Without --write it only prints where it would cut (start, end, length of every piece). With --write it writes line_N_a.wav, line_N_b.wav ... next to the
recording, each piece trimmed to its speech with 40 ms of silence on both sides and a 6 ms fade, so there is no click. With --check it also runs the
speech-to-text model on each piece (CPU) and prints what it heard, to compare with the words the piece should hold.
A pause is a stretch of at least MIN_PAUSE_S below THRESHOLD_DB under the line's loudest moment.
"""
import sys
from pathlib import Path

import numpy as np
import soundfile as sf

DIR = Path("D:/Projects/Engine Builder/assets/tutorial/vo_draft")
THRESHOLD_DB = -42.0
MIN_PAUSE_S = 0.18
EDGE_S = 0.04
FADE_S = 0.006
# The clips: name -> (recording, first piece, last piece, the words). A clip from several pieces keeps the pause inside it, so a phrase the speaker paused in
# ("Now blip the throttle, | and let go.") stays one clip. Piece numbers come from the pauses found (run without --write to see them).
CLIPS = {
    "welcome_a": (1, 0, 0, "Welcome to Engine Builder."),
    "wake": (1, 1, 1, "Let's wake the engine."),
    "hold_starter": (2, 0, 0, "Hold the starter until it fires."),
    "fire_idle": (2, 1, 1, "and settles at idle."),
    "blip": (3, 0, 1, "Now blip the throttle, and let go."),
    "climb_fall": (3, 2, 3, "Listen to it climb, and fall."),
    "engine_page": (4, 0, 0, "Open the engine page."),
    "raise_cyl": (4, 1, 1, "Raise the cylinders from two to four."),
    "keeps_running": (4, 2, 2, "The engine keeps running."),
    "no_reload": (4, 3, 4, "No reload."),
    "set_back_two": (5, 0, 0, "Now set the cylinders back to two."),
    "hear_difference": (5, 1, 1, "Hear the difference."),
    "compression": (6, 0, 0, "Raise the compression ratio by one point."),
    "dyno_wait": (7, 0, 1, "Press dyno, and wait."),
    "power_curve": (7, 2, 2, "The power curve shows what your change did."),
    "loop": (8, 0, 0, "That is the loop."),
    "change_part": (8, 1, 1, "Change a part."),
    "listen": (8, 2, 2, "Listen."),
    "measure": (8, 3, 3, "Measure."),
    "real_bike": (8, 4, 4, "Make it sound like the real bike."),
}
PIECES = {1: 2, 2: 2, 3: 4, 4: 5, 5: 2, 6: 1, 7: 3, 8: 5} # how many pieces each recording should come apart into


def pieces(x, sr):
    """(start, end) sample ranges of the speech between the pauses"""
    hop = int(0.01 * sr)
    n = len(x) // hop
    level = 20 * np.log10(np.sqrt((x[:n * hop].reshape(n, hop) ** 2).mean(1)) + 1e-9)
    loud = level > level.max() + THRESHOLD_DB
    found, start, quiet = [], None, 0
    for i in range(n):
        if loud[i]:
            if start is None:
                start = i
            quiet = 0
        elif start is not None:
            quiet += 1
            if quiet * 0.01 >= MIN_PAUSE_S:
                found.append((start, i - quiet + 1))
                start = None
    if start is not None:
        found.append((start, n))
    return [(a * hop, b * hop) for a, b in found]


def main() -> None:
    write = "--write" in sys.argv
    check = "--check" in sys.argv
    asr = None
    if check:
        from transformers import pipeline
        asr = pipeline("automatic-speech-recognition", model="F:/Tools/whisper-tiny", device="cpu")
    for number, expected in PIECES.items():
        path = DIR / ("line_%d.wav" % number)
        if not path.exists():
            continue
        x, sr = sf.read(str(path), dtype="float32")
        if x.ndim > 1:
            x = x.mean(1)
        cuts = pieces(x, sr)
        ok = len(cuts) == expected
        print("line_%d (%.1f s): %d pieces%s" % (number, len(x) / sr, len(cuts), "" if ok else " (expected %d: not cut)" % expected))
        for k, (a, b) in enumerate(cuts):
            print("  piece %d  %5.2f-%5.2f s (%.2f s)" % (k, a / sr, b / sr, (b - a) / sr))
        if not ok:
            continue
        for name, (line, first, last, words) in CLIPS.items():
            if line != number:
                continue
            a, b = cuts[first][0], cuts[last][1]
            clip = x[max(0, a - int(EDGE_S * sr)):min(len(x), b + int(EDGE_S * sr))].copy()
            fade = int(FADE_S * sr)
            clip[:fade] *= np.linspace(0, 1, fade)
            clip[-fade:] *= np.linspace(1, 0, fade)
            heard = ""
            if asr is not None:
                heard = "  heard: " + asr({"raw": clip, "sampling_rate": sr}, return_timestamps=True)["text"].strip()[:60]
            print("    %-16s %.2f s  %s%s" % (name, len(clip) / sr, words, heard))
            if write:
                sf.write(str(DIR / (name + ".wav")), clip, sr)


main()
