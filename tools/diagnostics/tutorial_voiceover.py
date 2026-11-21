"""Voice-over lines for the tutorial video, spoken by the Qwen3-TTS voice adapter F:/Tools/Qwen3-TTS-trainer/models/Ballas-Cleanest.

  F:/Tools/Qwen3-TTS-trainer/.venv/Scripts/python.exe tools/diagnostics/tutorial_voiceover.py OUT_DIR [takes] [lines, e.g. 7,8]

Run with that venv (the system Python has no torch) and PYTHONUTF8=1; one GPU job at a time. Generates `takes` candidates per line (language Auto, as the
trainer's notes require) per short sentence, transcribes each with whisper-tiny, keeps the closest (a take that rambles past its text, whose pitch is outside the voice's range, or that is reverberant, is penalised), joins the sentences,
and writes line_N.wav plus lines.json (text, match, worst sentence, seconds).
A cloned voice from game dialogue: a private draft only, see docs/tutorial.md.
"""
import difflib
import json
import sys
from pathlib import Path

import numpy as np
import soundfile as sf
import torch

TRAINER = Path("F:/Tools/Qwen3-TTS-trainer")
sys.path.insert(0, str(TRAINER / "finetuning"))
from qwen_tts import Qwen3TTSModel  # noqa: E402
from voice_adapter import attach_voice_adapter, inspect_adapter  # noqa: E402

ADAPTER = TRAINER / "models" / "Ballas-Cleanest"
# Each line is a list of short sentences, generated one by one and joined: the adapter was trained on clips of about three seconds, and a long
# sentence makes it ramble on past the text ("thank you for watching") or garble the middle.
LINES = [
    ["Welcome to Engine Builder.", "Let's wake the engine."],
    ["Hold the starter.", "Let it fire, and settle at idle."],
    ["Now blip the throttle, and let go.", "Listen to it climb, and fall."],
    ["Open the engine page.", "Raise the cylinders from two to four.", "The engine keeps running.", "No reload."],
    ["Now set the cylinders back to two.", "Hear the difference."],
    ["Raise the compression ratio by one point."],
    ["Press dyno, and wait.", "The power curve shows what your change did."],
    ["That is the loop.", "Change a part. Listen. Measure.", "Make it sound like the real bike."],
]
PAUSE_S = 0.28
WET_TAIL_S, WET_FLOOR_DB = 0.2, -55.0  # a take with a longer tail or a higher pause floor than this is reverberant
PITCH_RANGE_HZ = (95.0, 160.0)  # the voice's median pitch in the takes the owner accepted (103 to 152 Hz); a take outside it has drifted to another speaker (a female line sat at 176 Hz)


def wetness(x, sr):
    """(seconds the level takes to fall from the last loud frame to -40 dB, the median level of the quiet frames in dB below the peak): a dry take falls in under
    0.1 s and sits near -75 dB; the "spooky reverb" takes (lines 7 and 8 of the first run) took 0.4 to 0.5 s and sat near -44 dB."""
    n = int(0.01 * sr)
    k = len(x) // n
    e = 20 * np.log10(np.sqrt((x[:k * n].reshape(k, n) ** 2).mean(1)) + 1e-9)
    e = e - e.max()
    loud = np.flatnonzero(e > -20)
    if len(loud) == 0:
        return 9.9, 0.0
    tail = e[loud[-1]:]
    below = np.flatnonzero(tail < -40)
    quiet = e[e < -30]
    return (below[0] * 0.01 if len(below) else len(tail) * 0.01), (float(np.median(quiet)) if len(quiet) else 0.0)


def median_pitch(x, sr):
    """median pitch of the voiced frames, by autocorrelation between 70 and 400 Hz; 0 when nothing is voiced"""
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


def main() -> None:
    out = Path(sys.argv[1])
    takes = int(sys.argv[2]) if len(sys.argv) > 2 else 3
    only = {int(n) for n in sys.argv[3].split(",")} if len(sys.argv) > 3 else None
    out.mkdir(parents=True, exist_ok=True)
    _, meta = inspect_adapter(ADAPTER)
    model = Qwen3TTSModel.from_pretrained(meta["base_model_path"], device_map="cuda:0", dtype=torch.bfloat16, attn_implementation="sdpa", local_files_only=True)
    attach_voice_adapter(model, ADAPTER, meta)
    cfg = model.model.config.talker_config
    for attr in ("spk_id", "spk_is_dialect"):
        mapping = getattr(cfg, attr, None)
        if mapping:
            setattr(cfg, attr, {k.lower(): v for k, v in mapping.items()})
    model.model.supported_speakers = cfg.spk_id.keys()
    from transformers import pipeline
    asr = pipeline("automatic-speech-recognition", model="F:/Tools/whisper-tiny", device="cpu")
    report_file = out / "lines.json"
    report = json.loads(report_file.read_text(encoding="utf-8")) if report_file.exists() else []
    norm = lambda s: "".join(c for c in s.lower() if c.isalnum() or c == " ").split()
    for i, sentences in enumerate(LINES):
        if only is not None and (i + 1) not in only:
            continue
        report = [r for r in report if r["line"] != i + 1]
        parts, scores, heard_all, rate = [], [], [], 24000
        for k, text in enumerate(sentences):
            best = None
            for t in range(takes):
                torch.manual_seed(1000 * i + 100 * k + t)
                wavs, rate = model.generate_custom_voice(text=text, speaker=meta["speaker"], language="Auto", instruct=None, do_sample=True, temperature=0.9,
                                                         top_k=50, top_p=1.0, repetition_penalty=1.05, max_new_tokens=130)  # about 11 s at 12 Hz: a runaway take is cut
                wav = wavs[0]
                seconds = len(wav) / rate
                heard = asr({"raw": wav.astype("float32"), "sampling_rate": rate}, return_timestamps=True)["text"]
                score = difflib.SequenceMatcher(None, norm(text), norm(heard)).ratio()
                # a sentence of n words takes about 0.5 s a word: a take far longer than that has rambled on
                too_long = seconds > 1.2 + 0.7 * len(text.split())
                pitch = median_pitch(wav.astype("float32"), rate)
                off_voice = not (PITCH_RANGE_HZ[0] <= pitch <= PITCH_RANGE_HZ[1])
                tail_s, floor_db = wetness(wav.astype("float32"), rate)
                wet = tail_s > WET_TAIL_S or floor_db > WET_FLOOR_DB
                print("line %d.%d take %d: match %.2f, %.1f s, %.0f Hz, tail %.2f s, floor %.0f dB%s%s%s, heard: %s" % (
                    i + 1, k + 1, t + 1, score, seconds, pitch, tail_s, floor_db, " (too long)" if too_long else "", " (off voice)" if off_voice else "",
                    " (wet)" if wet else "", heard.strip()), flush=True)
                score = score - (0.5 if too_long else 0.0) - (0.6 if off_voice else 0.0) - (0.4 if wet else 0.0)
                if best is None or score > best[0]:
                    best = (score, t + 1, wav, heard.strip())
            parts.append(best[2])
            scores.append(max(best[0], 0.0))
            heard_all.append(best[3])
        gap = np.zeros(int(PAUSE_S * rate), dtype=parts[0].dtype)
        joined = parts[0]
        for p in parts[1:]:
            joined = np.concatenate([joined, gap, p])
        sf.write(str(out / ("line_%d.wav" % (i + 1))), joined, rate)
        report.append({"line": i + 1, "text": " ".join(sentences), "match": round(sum(scores) / len(scores), 3), "worst_sentence": round(min(scores), 3),
                       "seconds": round(len(joined) / rate, 2), "heard": " | ".join(heard_all)})
        report.sort(key=lambda r: r["line"])
        report_file.write_text(json.dumps(report, indent=1), encoding="utf-8")

main()
