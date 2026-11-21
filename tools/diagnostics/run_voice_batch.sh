#!/bin/bash
# Waits until the GPU is free of the trainer, then generates one batch of tutorial voice lines.
#   tools/diagnostics/run_voice_batch.sh OUT_DIR "name1,name2,..." [takes]
# One GPU job at a time (the trainer's notes): it will not start while a sft_12hz training run is alive or more than 8 GB of video memory is in use.
OUT=$1; NAMES=$2; TAKES=${3:-5}
for i in $(seq 1 540); do   # up to 3 hours, checking every 20 s
  busy=$(powershell -NoProfile -Command "(Get-CimInstance Win32_Process -Filter \"Name='python.exe'\" | Where-Object { \$_.CommandLine -match 'sft_12hz' }).Count")
  used=$(nvidia-smi --query-gpu=memory.used --format=csv,noheader,nounits | head -1)
  if [ "${busy:-0}" = "0" ] && [ "${used:-99999}" -lt 8000 ]; then break; fi
  sleep 20
done
echo "GPU free after $i checks (trainer processes: ${busy:-0}, memory used: ${used} MiB)"
PYTHONUTF8=1 "F:/Tools/Qwen3-TTS-trainer/.venv/Scripts/python.exe" tools/diagnostics/tutorial_voiceover_ballas.py "$OUT" "$TAKES" "$NAMES"
echo "exit $?"
