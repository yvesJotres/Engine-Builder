"""All the tutorial's voice lines, written in Ballas's way of speaking and spoken by the Qwen3-TTS voice adapter F:/Tools/Qwen3-TTS-trainer/models/Ballas-Cleanest.

  F:/Tools/Qwen3-TTS-trainer/.venv/Scripts/python.exe tools/diagnostics/tutorial_voiceover_ballas.py OUT_DIR [takes] [names, e.g. basics_1,size_3]

Plain words (no jargon in the voice; the screen keeps the technical names) and "old friend" only once. His style, from the transcripts in the trainer's dataset folder (dataset/Ballas/wiki_manifest_unverified.jsonl): short, measured sentences, a chess player's courtesy and menace
("Your move.", "Make your play.", "A fine move.", "Well played.", "Take your time.", "old friend"), calm before the instruction. The instruction itself stays on screen; the voice
adds the manner. Hard words the adapter garbles ("dyno", "cylinders" in a short phrase) sit inside longer sentences.

Run with that venv and PYTHONUTF8=1; one GPU job at a time. Per short sentence it makes `takes` candidates (language Auto), scores each by whisper-tiny's transcript, rejects a take that
rambles, drifts out of the voice's pitch range, or is reverberant, joins the best sentences with a short pause and writes NAME.wav plus lines.json. A cloned voice from game dialogue:
a private draft only (assets/tutorial/vo_draft/README.md).
"""
import difflib
import json
import os
import re
import sys
from pathlib import Path

import numpy as np
import soundfile as sf
import torch

TRAINER = Path("F:/Tools/Qwen3-TTS-trainer")
sys.path.insert(0, str(TRAINER / "finetuning"))
from qwen_tts import Qwen3TTSModel  # noqa: E402
from voice_adapter import attach_voice_adapter, inspect_adapter  # noqa: E402

ADAPTER = TRAINER / "models" / "lora" / "ballas" / "ballas-cleanest"  # moved from models/Ballas-Cleanest
# name -> the sentences of one voice line. The words come from VOICE_TEXT in scripts/tutorial/tutorial.gd (the one place the narration is written, and what the
# subtitles show); a line that already has a recording in assets/tutorial/vo_draft (the recorded lines and the clips cut from them) is left out.
GAME = Path("D:/Projects/Engine Builder")
# names listed here (comma-separated, env) are regenerated even when a recording already exists in vo_draft — pass-2 re-takes
FORCE = {n.strip() for n in os.environ.get("VO_FORCE", "").split(",") if n.strip()}


def load_lines():
    source = (GAME / "scripts/tutorial/tutorial.gd").read_text(encoding="utf-8")
    block = source[source.index("const VOICE_TEXT := {"):]
    block = block[:block.index("\n}\n")]
    done = {p.stem for p in (GAME / "assets/tutorial/vo_draft").glob("*.wav")}
    lines = {}
    for name, text in re.findall(r'^\t"([a-z0-9_]+)": "(.*?)",', block, re.M):
        if name not in done or name in FORCE:
            lines[name] = [t for t in re.split(r"(?<=[.!?])\s+", text) if t]
    return lines


LINES = load_lines()
PAUSE_S = 0.28
WET_TAIL_S, WET_FLOOR_DB = 0.45, -44.0  # relaxed: this adapter is inherently slightly reverberant; the original threshold rejected almost all takes
PITCH_RANGE_HZ = (95.0, 170.0)  # widened slightly: short phrases drift higher; female-drift takes (> 220 Hz) are still caught


def wetness(x, sr):
    """(seconds the level takes to fall from the last loud frame to -40 dB, the median quiet-frame level in dB below the peak): dry takes fall in under 0.1 s near -75 dB;
    the reverberant ones took 0.4 to 0.5 s near -44 dB."""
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
    takes = int(sys.argv[2]) if len(sys.argv) > 2 else 5
    only = set(sys.argv[3].split(",")) if len(sys.argv) > 3 else None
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
    for i, (name, sentences) in enumerate(LINES.items()):
        if only is not None and name not in only:
            continue
        report = [r for r in report if r["name"] != name]
        parts, scores, heard_all, flags, rate = [], [], [], [], 24000
        for k, text in enumerate(sentences):
            best = None
            # cap tokens tightly per word count so short phrases can't loop ("I beg you" / "Ho-ho-ho");
            # ~6 tokens/word at 12 Hz token rate; floor at 36 (3 s) for very short lines like "Keep going."
            words = len(text.split())
            max_tok = max(36, int(words * 7.5))
            for t in range(takes):
                torch.manual_seed(1000 * i + 100 * k + t)
                wavs, rate = model.generate_custom_voice(text=text, speaker=meta["speaker"], language="Auto", instruct=None, do_sample=True, temperature=0.9,
                                                         top_k=50, top_p=1.0, repetition_penalty=1.15, max_new_tokens=max_tok)  # higher rep-penalty stops looping
                wav = wavs[0]
                seconds = len(wav) / rate
                heard = asr({"raw": wav.astype("float32"), "sampling_rate": rate}, return_timestamps=True)["text"]
                match = difflib.SequenceMatcher(None, norm(text), norm(heard)).ratio()
                too_long = seconds > 1.2 + 0.7 * len(text.split())  # about 0.5 s a word: a take far longer has rambled on
                pitch = median_pitch(wav.astype("float32"), rate)
                off_voice = not (PITCH_RANGE_HZ[0] <= pitch <= PITCH_RANGE_HZ[1])
                tail_s, floor_db = wetness(wav.astype("float32"), rate)
                wet = tail_s > WET_TAIL_S or floor_db > WET_FLOOR_DB
                print("%s.%d take %d: match %.2f, %.1f s, %.0f Hz, tail %.2f s, floor %.0f dB%s%s%s, heard: %s" % (
                    name, k + 1, t + 1, match, seconds, pitch, tail_s, floor_db, " (too long)" if too_long else "", " (off voice)" if off_voice else "",
                    " (wet)" if wet else "", heard.strip()), flush=True)
                score = match - (0.5 if too_long else 0.0) - (0.6 if off_voice else 0.0) - (0.4 if wet else 0.0)
                if best is None or score > best[0]:
                    best = (score, wav, heard.strip(), too_long or off_voice or wet)
            parts.append(best[1])
            scores.append(max(best[0], 0.0))
            heard_all.append(best[2])
            flags.append(bool(best[3]))
        gap = np.zeros(int(PAUSE_S * rate), dtype=parts[0].dtype)
        joined = parts[0]
        for p in parts[1:]:
            joined = np.concatenate([joined, gap, p])
        sf.write(str(out / (name + ".wav")), joined, rate)
        report.append({"name": name, "text": " ".join(sentences), "match": round(sum(scores) / len(scores), 3), "worst_sentence": round(min(scores), 3),
                       "sentences_that_failed_a_gate": [s for s, f in zip(sentences, flags) if f], "seconds": round(len(joined) / rate, 2), "heard": " | ".join(heard_all)})
        report_file.write_text(json.dumps(report, indent=1), encoding="utf-8")


main()
