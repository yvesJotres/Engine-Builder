#!/bin/bash
# Renders the three Ninja 300 reference conditions with the given spec overrides and prints the match report.
#   tools/diagnostics/audio_lab/eval_match.sh NAME "key:value,key:value"
# The mic geometry of each clip: exhaust side (outlet 0.5 m, engine 0.95 m) for the idle and the light rev, engine side (mic=engine_side) for the engine clip.
G="D:/Program Files (x86)/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe"; O=tools/diagnostics/out/audio; N=$1; S=$2
T="track=0:1450,1.0:1500,1.8:1600,2.3:1500,3.0:1500,3.7:1720,4.4:1650,4.6:1420,7:1410"
R="-s res://tools/diagnostics/audio_lab/render_sound.gd -- preset=kawasaki_ninja_300 panel=1"
timeout 300 "$G" --headless --path . $R seconds=6 profile=idle solver=live mic_exhaust=0.5 mic_engine=0.95 "spec=$S" out=$O/e_${N}_idle_ex.wav 2>&1 | grep -E "LAB_ERROR|SCRIPT ERROR"
timeout 400 "$G" --headless --path . $R seconds=7 profile=follow "$T" mic_exhaust=0.5 mic_engine=0.95 "spec=$S" out=$O/e_${N}_rev.wav 2>&1 | grep -E "LAB_ERROR|SCRIPT ERROR"
timeout 300 "$G" --headless --path . $R seconds=6 profile=idle solver=live mic=engine_side "spec=$S" out=$O/e_${N}_idle_eng.wav 2>&1 | grep -E "LAB_ERROR|SCRIPT ERROR"
python tools/diagnostics/audio_lab/match_report.py --idle-ex $O/e_${N}_idle_ex.wav --rev $O/e_${N}_rev.wav --idle-eng $O/e_${N}_idle_eng.wav --label "$N: $S"
