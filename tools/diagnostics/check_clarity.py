"""Checks how clear each tutorial voice clip is, against the words it should say.

  "C:/Users/Yves Caesario/AppData/Local/Programs/Python/Python312/python.exe" tools/diagnostics/check_clarity.py [DIR] [names...]

DIR is assets/tutorial/vo_draft unless given. For every clip whose words are in VOICE_TEXT (scripts/tutorial/tutorial.gd) it runs Whisper small (faster-whisper, CPU, the
copy already in the Hugging Face cache: nothing is downloaded) and compares what it hears with what the clip should say, then measures the clip itself:
  wer      word error rate of the transcript against the expected words (contractions and punctuation ignored); 0 is perfect
  pitch    median pitch of the voiced frames; the voice sits at 95-160 Hz, outside it the take has drifted to another speaker
  tail     seconds the level takes to fall 40 dB after the last loud moment (echo); the dry takes fall in under 0.1 s
  decay    dB the level falls from the end of a word into the pause after it (median over the pauses); 35 or more is dry, under 22 is ringing
  floor    median level of the quiet frames below the peak, in dB (echo or noise raises it)
  rate     words a second; far above or below the others means rushed or dragged speech
  gap      the longest silence inside the clip (a stumble or a dropped word leaves a long one)
Words are compared with the accent in mind: the narrator has a thick Scottish accent, so "now" heard as "no" or "brake" as "break" is not an error (ACCENT table). The verdict is PASS when every word matches, the pitch is in range, the take is dry and no pause runs long; REVIEW lists what failed (words: the differing words are shown). The last word is the ear's.
"""
import difflib
import re
import sys
from pathlib import Path

import numpy as np
import soundfile as sf

GAME = Path("D:/Projects/Engine Builder")
MODEL = Path("C:/Users/Yves Caesario/.cache/huggingface/hub/models--Systran--faster-whisper-small/snapshots/536b0662742c02347bc0e980a01041f333bce120")
PITCH_HZ = (95.0, 160.0)
WER_MAX = 0.15
WET_TAIL_S, WET_FLOOR_DB = 0.2, -50.0


def expected_words():
    source = (GAME / "scripts/tutorial/tutorial.gd").read_text(encoding="utf-8")
    block = source[source.index("const VOICE_TEXT := {"):]
    block = block[:block.index("\n}\n")]
    return dict(re.findall(r'^\t"([a-z0-9_]+)": "(.*?)",', block, re.M))


# The narrator (Ballas) has a thick Scottish accent, so the speech model hears some of his words as their neighbours ("now" as "no", "down" as "doon"). Both the wanted and the
# heard words are mapped through this table before they are compared, so an accent is not counted as a mistake. Anything else it cannot decide is left to the ear.
ACCENT = {"no": "now", "noo": "now", "break": "brake", "doon": "down", "roond": "round", "oot": "out", "aboot": "about", "hoose": "house", "center": "centre", "color": "colour"}


def words_of(text):
    text = text.lower().replace("let's", "let us").replace("'", "")
    return [ACCENT.get(w, w) for w in re.sub(r"[^a-z0-9 ]", " ", text).split()]


def wer(want, heard):
    a, b = words_of(want), words_of(heard)
    if not a:
        return 1.0
    sm = difflib.SequenceMatcher(None, a, b)
    matched = sum(block.size for block in sm.get_matching_blocks())
    return 1.0 - matched / max(len(a), len(b))


def differences(want, heard):
    """the words that differ, as 'wanted>heard' ('-' for a missing or added word)"""
    a, b = words_of(want), words_of(heard)
    out = []
    for op, i1, i2, j1, j2 in difflib.SequenceMatcher(None, a, b).get_opcodes():
        if op != "equal":
            out.append("%s>%s" % (" ".join(a[i1:i2]) or "-", " ".join(b[j1:j2]) or "-"))
    return out


def median_pitch(x, sr):
    n, hop = int(0.04 * sr), int(0.01 * sr)
    lo, hi = int(sr / 400), int(sr / 70)
    found = []
    for i in range(0, len(x) - n, hop):
        seg = x[i:i + n] - x[i:i + n].mean()
        if np.sqrt((seg ** 2).mean()) < 0.02 * np.abs(x).max():
            continue
        ac = np.correlate(seg, seg, "full")[n - 1:]
        if ac[0] <= 0:
            continue
        k = lo + int(np.argmax(ac[lo:hi]))
        if ac[k] / ac[0] > 0.45:
            found.append(sr / k)
    return float(np.median(found)) if found else 0.0


def levels(x, sr):
    n = int(0.01 * sr)
    k = len(x) // n
    e = 20 * np.log10(np.sqrt((x[:k * n].reshape(k, n) ** 2).mean(1)) + 1e-9)
    return e - e.max()


def tail_and_floor(e):
    loud = np.flatnonzero(e > -20)
    if len(loud) == 0:
        return 9.9, 0.0
    after = e[loud[-1]:]
    below = np.flatnonzero(after < -40)
    quiet = e[e < -30]
    return (below[0] * 0.01 if len(below) else len(after) * 0.01), (float(np.median(quiet)) if len(quiet) else -90.0)


def pause_decay(x, sr):
    """how far the level falls from the end of a word into the pause after it, in dB, taken over every pause of 0.15 s or more (the median): a dry voice drops 35 dB or more,
    a reverberant one keeps ringing and drops far less. None when the clip has no such pause. Unlike the noise floor it does not depend on how much silence the clip holds."""
    n = int(0.01 * sr)
    k = len(x) // n
    e = 20 * np.log10(np.sqrt((x[:k * n].reshape(k, n) ** 2).mean(1)) + 1e-9)
    e = e - e.max()
    loud = np.flatnonzero(e > -30)
    drops = []
    for i in np.flatnonzero(np.diff(loud) > 15):
        end, nxt = loud[i], loud[i + 1]
        drops.append(float(e[max(end - 2, 0):end + 1].mean() - e[end + 3:nxt].min()))
    return float(np.median(drops)) if drops else None


def longest_gap(e):
    loud = np.flatnonzero(e > -35)
    if len(loud) < 2:
        return 0.0
    return float(np.diff(loud).max() - 1) * 0.01


def main() -> None:
    args = [a for a in sys.argv[1:]]
    folder = Path(args[0]) if args and Path(args[0]).is_dir() else GAME / "assets/tutorial/vo_draft"
    names = [a for a in args if not Path(a).is_dir()]
    from faster_whisper import WhisperModel
    model = WhisperModel(str(MODEL), device="cpu", compute_type="int8", local_files_only=True)
    words = expected_words()
    import time
    rows = []
    for path in sorted(folder.glob("*.wav")):
        name = path.stem
        if name not in words or (names and name not in names):
            continue
        if time.time() - path.stat().st_mtime < 45:
            continue  # still being written by a generation run
        x, sr = sf.read(str(path), dtype="float32")
        if x.ndim > 1:
            x = x.mean(1)
        segments, _ = model.transcribe(x if sr == 16000 else np.interp(np.linspace(0, len(x) - 1, int(len(x) * 16000 / sr)), np.arange(len(x)), x).astype("float32"),
                                       language="en", beam_size=5, condition_on_previous_text=False, vad_filter=False)
        heard = " ".join(s.text.strip() for s in segments)
        e = levels(x, sr)
        tail, floor = tail_and_floor(e)
        pitch = median_pitch(x, sr)
        rate = len(words_of(words[name])) / max(len(x) / sr - 0.2, 0.1)
        gap = longest_gap(e)
        decay = pause_decay(x, sr)
        error = wer(words[name], heard)
        problems = []
        diff = differences(words[name], heard)
        if diff:
            problems.append("words")
        if not PITCH_HZ[0] <= pitch <= PITCH_HZ[1]:
            problems.append("pitch")
        if tail > 0.35 or (decay is not None and decay < 22.0):
            problems.append("echo") # the tail after the last word, or too little fall into the pauses: ringing
        if gap > 0.9:
            problems.append("pause") # a silence inside the clip longer than a breath: fixable by tightening, tools/diagnostics/tighten_pauses.py
        rows.append((name, error, pitch, tail, floor, rate, gap, problems, heard, diff, decay))
    for name, error, pitch, tail, floor, rate, gap, problems, heard, diff, decay in rows:
        print("%-16s wer %.2f  pitch %3.0f  tail %.2f  decay %4s  rate %.1f  gap %.2f  %s" % (name, error, pitch, tail, ("%.0f" % decay) if decay is not None else "-", rate, gap, "PASS" if not problems else "REVIEW " + ",".join(problems)))
        if diff:
            print("                 words differ (wanted>heard): %s" % ", ".join(diff))
    print("\n%d clips, %d pass, %d to review" % (len(rows), sum(1 for r in rows if not r[7]), sum(1 for r in rows if r[7])))
    for kind in ["words", "pitch", "echo", "pause"]:
        print("  %-5s %s" % (kind, ", ".join(r[0] for r in rows if kind in r[7]) or "none"))


if __name__ == "__main__":
    main()
