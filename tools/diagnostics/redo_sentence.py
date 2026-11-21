"""Generates several takes of ONE sentence with the Ballas voice adapter, to replace a bad sentence inside a line that is otherwise kept.

  F:/Tools/Qwen3-TTS-trainer/.venv/Scripts/python.exe tools/diagnostics/redo_sentence.py OUT_DIR "Now make her bigger." [takes] [first_seed]
  F:/Tools/Qwen3-TTS-trainer/.venv/Scripts/python.exe tools/diagnostics/redo_sentence.py OUT_DIR --jobs TAKES SEED name="words" name2="words"   (several, one model load)

Writes OUT_DIR/take_NN.wav (or OUT_DIR/name/take_NN.wav with --jobs) for every take (the raw voice, nothing joined) and prints each take's length, pitch, echo tail and floor. The judging is done afterwards by
tools/diagnostics/check_clarity.py (Whisper small) and by ear; tools/diagnostics/splice_sentence.py puts the chosen take into the line. One GPU job at a time.
"""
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


def levels(x, sr):
    n = int(0.01 * sr)
    k = len(x) // n
    e = 20 * np.log10(np.sqrt((x[:k * n].reshape(k, n) ** 2).mean(1)) + 1e-9)
    return e - e.max()


def echo(x, sr):
    e = levels(x, sr)
    loud = np.flatnonzero(e > -20)
    after = e[loud[-1]:]
    below = np.flatnonzero(after < -40)
    quiet = e[e < -30]
    return (below[0] * 0.01 if len(below) else len(after) * 0.01), (float(np.median(quiet)) if len(quiet) else -90.0)


def pitch(x, sr):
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


def load_model():
    _, meta = inspect_adapter(ADAPTER)
    model = Qwen3TTSModel.from_pretrained(meta["base_model_path"], device_map="cuda:0", dtype=torch.bfloat16, attn_implementation="sdpa", local_files_only=True)
    attach_voice_adapter(model, ADAPTER, meta)
    cfg = model.model.config.talker_config
    for attr in ("spk_id", "spk_is_dialect"):
        mapping = getattr(cfg, attr, None)
        if mapping:
            setattr(cfg, attr, {k.lower(): v for k, v in mapping.items()})
    model.model.supported_speakers = cfg.spk_id.keys()
    return model, meta


def takes_of(model, meta, text, out, takes, seed0):
    out.mkdir(parents=True, exist_ok=True)
    for t in range(takes):
        torch.manual_seed(seed0 + t)
        wavs, rate = model.generate_custom_voice(text=text, speaker=meta["speaker"], language="Auto", instruct=None, do_sample=True, temperature=0.9,
                                                 top_k=50, top_p=1.0, repetition_penalty=1.05, max_new_tokens=130)
        wav = wavs[0].astype("float32")
        tail, floor = echo(wav, rate)
        sf.write(str(out / ("take_%02d.wav" % (t + 1))), wav, rate)
        print("%s take %02d: %.1f s, %.0f Hz, tail %.2f s, floor %.0f dB" % (out.name, t + 1, len(wav) / rate, pitch(wav, rate), tail, floor), flush=True)


def main() -> None:
    out = Path(sys.argv[1])
    model, meta = load_model()
    if sys.argv[2] == "--jobs":
        takes, seed0 = int(sys.argv[3]), int(sys.argv[4])
        for k, job in enumerate(sys.argv[5:]):
            name, text = job.split("=", 1)
            takes_of(model, meta, text, out / name, takes, seed0 + 100 * k)
        print("JOBS_DONE", flush=True)
        return
    takes = int(sys.argv[3]) if len(sys.argv) > 3 else 10
    seed0 = int(sys.argv[4]) if len(sys.argv) > 4 else 7000
    takes_of(model, meta, sys.argv[2], out, takes, seed0)


main()
