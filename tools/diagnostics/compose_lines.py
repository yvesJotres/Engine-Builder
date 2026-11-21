"""Builds narration lines out of pieces of recordings that already exist, so they need no new generation.

  "C:/Users/Yves Caesario/AppData/Local/Programs/Python/Python312/python.exe" tools/diagnostics/compose_lines.py [--write] [names...]

Each line is a recipe: a list of pieces, and each piece is ("recording", "first words", "last words", pause after in seconds) or ("recording", None, None, pause) for a whole file. The
words are found in the recording with Whisper small's word times (CPU; the narrator's accent is allowed for, as in check_clarity.py), and the cut falls at the quietest moment just
before the first word and just after the last, so it lies in the pause between words and not through one. The pieces are joined with the pauses, each with a 10 ms fade, and written
as assets/tutorial/vo_draft/NAME.wav. A recording is read from vo_draft/_before_polish/ when that copy exists (the unpolished original the cuts were planned on), else from vo_draft/.
After composing, run polish_clips.py on the new names (delete their _before_polish copy first) and trim_tails.py. Sources are never changed. Without --write it only prints.

The earlier lines made this way (nudge_first_2, nudge_bigger_2, nudge_save_1, nudge_climb_2, and the cut clips of cut_clips.py) were planned with second ranges and are not repeated here.
"""
import sys
from pathlib import Path

import numpy as np
import soundfile as sf

sys.path.insert(0, str(Path(__file__).parent))
import check_clarity as cc  # noqa: E402

DIR = Path("D:/Projects/Engine Builder/assets/tutorial/vo_draft")
RECIPES = {
    # the riding lesson, one thing at a time: the move-off, then the shift up
    "pull_info": ("To move off, open the throttle, and let the clutch out slowly.", [("climb_info", "to move off", "slowly", 0.0)]),
    "climb_up": ("When the engine runs out of breath, pull the clutch in, shift up, and let it out again. Climb to third gear.",
                 [("climb_info", "when the engine", "again", 0.50), ("climb_info", "climb to third", "gear", 0.0)]),
    "nudge_pull_2": ("Open the throttle, and let the clutch out slowly.", [("climb_info", "open the throttle", "slowly", 0.0)]),
    # the stop: the clutch in, which is what the task asks for
    "stop_info": ("Now, stopping. Let go of the throttle, and brake. As you slow down, pull the clutch in, so she does not stall.",
                  [("stop_info", "now", "stopping", 0.45), ("stop_info", "let go", "brake", 0.45), ("stop_info", "as you slow down", "down", 0.30), ("stop_info", "pull the clutch in", "in", 0.25),
                   ("stop_info", "so she", "stall", 0.0)]),
    "stop_slow": ("Slowing nicely. Pull the clutch in.", [("stop_slow", "slowing nicely", "nicely", 0.30), ("stop_info", "pull the clutch in", "in", 0.0)]),
    "nudge_stop_2": ("Pull the clutch in, so she does not stall.", [("stop_info", "pull the clutch in", "in", 0.25), ("stop_info", "so she", "stall", 0.0)]),
    # the review's fixes: no claim about pitch, and no second "wake"
    "cylinders_info": ("Every cylinder is a small explosion, again and again. Add one, rev her, and listen.",
                       [("cylinders_info", "every cylinder", "and again", 0.45), ("cylinders_info", "add one", "listen", 0.0)]),
    "ignition_info": ("First, the ignition. Click the red button, and it turns green.", [("ignition_info", "first", "green", 0.0)]),
    # the throttle lesson: the second half of the recording echoed ("Hold W ..."), so the first sentence is kept and the instruction comes from the dry nudges
    "throttle_info": ("The throttle feeds the engine: the more you open it, the faster it spins. Hold W, take it up to the red zone.",
                      [("throttle_info", "the throttle", "spins", 0.45), ("nudge_throttle_1", "hold w", "w", 0.2), ("nudge_throttle_2", "take it", "it", 0.1), ("nudge_throttle_2", "up to the red zone", "zone", 0.0)]),
    # the rest
    # short nudges (the owner asked for them): one instruction each, cut from the longer ones they replace
    "nudge_orbit_1": ("Hold the left button on the bike, and drag.", [("nudge_orbit_1", "hold the left button", "drag", 0.0)]),
    "nudge_orbit_2": ("Drag across the bike, not the panel.", [("nudge_orbit_2", "drag across", "panel", 0.0)]),
    "nudge_zoom_1": ("Roll the wheel over the bike.", [("nudge_zoom_1", "roll the wheel", "bike", 0.0)]),
    "nudge_zoom_2": ("Come in close.", [("nudge_zoom_2", "come in close", "close", 0.0)]),
    "nudge_zoom_out_2": ("Keep going, until the whole bike fits.", [("nudge_zoom_out_2", "keep going", "fits", 0.0)]),
    "nudge_pan_2": ("Pull the wheel to the centre of the screen.", [("nudge_pan_2", "pull the wheel", "screen", 0.0)]),
    "nudge_ignition_1": ("The red button is the ignition. Click it.", [("nudge_ignition_1", "the red button", "button", 0.12), ("nudge_ignition_1", "is the ignition", "ignition", 0.3), ("nudge_ignition_1", "click it", "it", 0.0)]),
    "nudge_ignition_2": ("Or press K.", [("nudge_ignition_2", "or press", "k", 0.0)]),
    "nudge_start_1": ("Hold the start button until it fires.", [("nudge_start_1", "hold the start button", "button", 0.12), ("nudge_start_1", "until it fires", "fires", 0.0)]),
    "nudge_start_2": ("Or hold J.", [("nudge_start_2", "or hold", "j", 0.0)]),
    "nudge_throttle_1": ("Hold W, and keep it held.", [("nudge_throttle_1", "hold w", "held", 0.0)]),
    "nudge_throttle_2": ("Take it up to the red zone, then let go.", [("nudge_throttle_2", "take it", "it", 0.1), ("nudge_throttle_2", "up to the red zone", "go", 0.0)]),
    "nudge_cylinders_1": ("Click plus, then hold W to rev her.", [("nudge_cylinders_1", "click plus", "plus", 0.2), ("nudge_cylinders_1", "then hold w", "her", 0.0)]),
    "nudge_cylinders_2": ("Try one more count, and rev her again.", [("nudge_cylinders_2", "try one more count", "again", 0.0)]),
    "nudge_bigger_1": ("Make her bigger.", [("nudge_bigger_1", "make her bigger", "bigger", 0.0)]),
    "nudge_save_2": ("A build is yours to keep.", [("nudge_save_2", "a build", "keep", 0.0)]),
    "nudge_first_1": ("Pull it in, and shift down once.", [("nudge_first_1", "pull it in", "once", 0.0)]),
    "nudge_first_2": ("Neutral sits between first and second.", [("nudge_first_2", "neutral", "second", 0.0)]),
    "nudge_pull_1": ("To move off, open the throttle.", [("nudge_pull_1", "to move off", "throttle", 0.0)]),
    "nudge_climb_1": ("Pull the clutch in, shift up.", [("nudge_climb_1", "pull the clutch in", "in", 0.2), ("nudge_climb_1", "shift up", "up", 0.0)]),
    "nudge_stop_1": ("Let go of the throttle, and brake.", [("nudge_stop_1", "let go", "brake", 0.0)]),
    "orbit_info": ("Let us look at the machine. Hold the left button on the bike, and drag, a full turn around it.",
                   [("orbit_info", "let us look", "machine", 0.45), ("orbit_info", "hold the left button", "around it", 0.0)]),
    "closing_line": ("Change a part. Listen. Make it sound like the real bike.", [("change_part", None, None, 0.35), ("listen", None, None, 0.35), ("real_bike", None, None, 0.0)]),
}

# --sentences: one clip per sentence, cut from the current (levelled, de-reverbed) files, with a short pause baked in after every sentence but the last of its line
GAP = 0.3
_LINES = {
    "line_1": ["welcome to engine builder", "let's wake the engine"],
    "orbit_info": ["let us look at the machine", "hold the left button on the bike, and drag, a full turn around it"],
    "orbit_half": ["halfway round", "keep going"],
    "zoom_info": ["the wheel brings you closer, or takes you further away", "zoom in, until the engine fills the screen"],
    "pan_info": ["the right button slides the view", "hold it, and drag the rear wheel to the middle of the screen"],
    "ignition_info": ["first, the ignition", "click the red button, and it turns green"],
    "throttle_info": ["the throttle feeds the engine: the more you open it, the faster it spins", "hold w, take it up to the red zone"],
    "throttle_limit": ["that is the limiter", "now let go"],
    "cylinders_info": ["every cylinder is a small explosion, again and again", "add one, rev her, and listen"],
    "bigger": ["now make her bigger", "a wider bore, or a longer stroke, gives the engine more room to breathe", "raise them, and watch the size grow"],
    "save": ["give your engine a name, and save it", "a build is yours to keep, and to load back whenever you like"],
    "ride": ["now, let us ride", "the clutch joins the engine to the wheel: pull it in, and shift down once", "neutral sits between first and second, so that finds first gear"],
    "climb_up": ["when the engine runs out of breath, pull the clutch in, shift up, and let it out again", "climb to third gear"],
    "climb_second": ["second gear", "when she screams again, shift up once more"],
    "stop_info": ["now, stopping", "let go of the throttle, and brake", "as you slow down, pull the clutch in, so she does not stall"],
    "stop_slow": ["slowing nicely", "pull the clutch in"],
    "closing_line": ["change a part", "listen", "make it sound like the real bike"],
}
SENTENCES = {}
for _name, _texts in _LINES.items():
    for _i, _t in enumerate(_texts):
        _w = cc.words_of(_t.replace("let's", "let")) # the transcript keeps "Let's" as one word
        SENTENCES["%s_%d" % (_name, _i + 1)] = (_t, [(_name, " ".join(_w[:2]) if len(_w) > 2 else _w[0], "and again" if _t.endswith("again and again") else _w[-1], GAP if _i < len(_texts) - 1 else 0.0)])
_current = False
_transcripts = {}


def source_path(name):
    if _current:
        return DIR / (name + ".wav")
    for folder, suffix in (("_before_polish", ""), ("_before_compose", "_long_orig"), ("_before_compose", "")):  # the unpolished original, or the one a composed line replaced
        backup = DIR / folder / (name + suffix + ".wav")
        if backup.exists():
            return backup
    return DIR / (name + ".wav")


def transcript(name, model):
    if name not in _transcripts:
        x, sr = sf.read(str(source_path(name)), dtype="float32")
        if x.ndim > 1:
            x = x.mean(1)
        y = np.interp(np.linspace(0, len(x) - 1, int(len(x) * 16000 / sr)), np.arange(len(x)), x).astype("float32")
        segments, _ = model.transcribe(y, language="en", beam_size=5, condition_on_previous_text=False, word_timestamps=True)
        _transcripts[name] = [(cc.words_of(w.word)[0] if cc.words_of(w.word) else "", w.start, w.end) for s in segments for w in s.words]
    return _transcripts[name]


def find(words, phrase, after=0):
    """index of the first word of `phrase` in the transcript (from index `after`), by the normalised words"""
    want = cc.words_of(phrase)
    for i in range(after, len(words) - len(want) + 1):
        if [w[0] for w in words[i:i + len(want)]] == want:
            return i, i + len(want) - 1
    raise ValueError("'%s' not found in %s" % (phrase, [w[0] for w in words]))


def quietest(x, sr, lo, hi):
    hop = int(0.01 * sr)
    lo_i, hi_i = max(int(lo * sr) // hop, 0), min(int(hi * sr) // hop, len(x) // hop - 1)
    levels = [float(np.sqrt((x[i * hop:(i + 1) * hop] ** 2).mean())) for i in range(lo_i, hi_i + 1)]
    return (lo_i + int(np.argmin(levels))) * hop / sr


def piece(source, first, last, model):
    x, sr = sf.read(str(source_path(source)), dtype="float32")
    if x.ndim > 1:
        x = x.mean(1)
    if first is None:
        return x.copy(), sr
    words = transcript(source, model)
    i, _ = find(words, first)
    _, j = find(words, last, i)
    start, end = words[i][1], words[j][2]
    a = quietest(x, sr, max(start - 0.15, 0.0), start + 0.02) if start > 0.05 else 0.0
    b = quietest(x, sr, end - 0.02, min(end + 0.25, len(x) / sr)) if end < len(x) / sr - 0.3 else len(x) / sr
    clip = x[int(a * sr):int(b * sr)].copy()
    fade = int(0.01 * sr)
    clip[:fade] *= np.linspace(0, 1, fade)
    clip[-fade:] *= np.linspace(1, 0, fade)
    return clip, sr


def main() -> None:
    global _current
    write = "--write" in sys.argv
    recipes = RECIPES
    if "--sentences" in sys.argv:
        _current, recipes = True, SENTENCES
    only = [a for a in sys.argv[1:] if not a.startswith("--")]
    from faster_whisper import WhisperModel
    model = WhisperModel(str(cc.MODEL), device="cpu", compute_type="int8", local_files_only=True)
    built = {}
    for name, (words, parts) in recipes.items():
        if only and name not in only:
            continue
        out, rate = [], 24000
        for source, first, last, pause in parts:
            clip, rate = piece(source, first, last, model)
            out.append(clip)
            if pause > 0:
                out.append(np.zeros(int(pause * rate), dtype="float32"))
        built[name] = (np.concatenate(out), rate)
        print("%-16s %.1f s  %s" % (name, len(built[name][0]) / rate, words))
    if write:  # written after all are read, so a line that uses another's old recording still sees the old one
        for name, (line, rate) in built.items():
            sf.write(str(DIR / (name + ".wav")), line, rate)


if __name__ == "__main__":
    main()
