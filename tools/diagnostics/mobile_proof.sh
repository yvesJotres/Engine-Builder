#!/bin/bash
# t_18495fab: A56 device proof of the STARTER-refusal fix (t_80a0f8c9). Run when the handset is attached.
# Fresh-install the built APK, then exercise the five steps, capturing a screencap at each.
# Physical = logical(1671x771) * 1.4004. All output under this workspace's out/ dir.
set -x
ADB="/c/Users/Yves Caesario/AppData/Local/Android/Sdk/platform-tools/adb.exe"
SER=RRGYC02GZQB
WS="/c/Users/Yves Caesario/AppData/Local/hermes/kanban/boards/engine-builder/workspaces/t_18495fab"
APK="/d/Projects/Engine Builder/.worktrees/t_18495fab/build/android/EngineBuilder-t_18495fab.apk"
PKG=com.enginebuilder.app
OUT="$WS/out"; mkdir -p "$OUT"; cd "$OUT" || exit 9
a() { "$ADB" -s $SER "$@"; }
cap() { "$ADB" -s $SER exec-out screencap -p > "$1"; }
tap() { a shell input tap "$1" "$2"; sleep 0.6; }
# logical centers * 1.4004:
SETUP_X=139;  SETUP_Y=71          # (99,51) top row, panel closed
START_X=587;  START_Y=597         # (419,426) STARTER, panel closed
IGN_X=190;    IGN_Y=188           # (136,134) IGNITION button in open panel
UP_X=363;     UP_Y=397            # (259,283) SHIFT +
DOWN_X=363;   DOWN_Y=586          # (259,418) SHIFT -
hold_starter() { # $1 = outfile tag; holds 2s, caps during hold and ~1s after release
  a shell input touchscreen swipe $START_X $START_Y $START_X $START_Y 2000 &
  sleep 1.1; cap "${1}_hold.png"; wait; sleep 1.0; cap "${1}_tail.png"
}

echo "== device state"
a devices -l | tee state.txt
a shell wm size
a shell wm density
a shell getprop ro.product.model
a shell dumpsys battery | grep -E "level|status" | tee -a state.txt

echo "== step 1/2: fresh install"
a uninstall $PKG | tee uninstall.txt
a install "$APK" | tee install.txt || exit 8
a shell pm clear $PKG | tee clear.txt
sleep 1
a shell dumpsys package $PKG | grep -E "versionCode|versionName" | head -4 | tee pkgver.txt

echo "== cutout / insets (hypothesis 4)"
a shell dumpsys window displays | grep -i -A6 "cutout" | head -30 | tee cutout.txt
a shell dumpsys SurfaceFlinger --display-id 2>/dev/null | head -3
a shell settings get secure masked_frame_for_display 2>/dev/null | tee -a cutout.txt

echo "== launch and wait for focus"
ACT=$(a shell cmd package resolve-activity --brief $PKG | tail -1 | tr -d '\r')
echo "activity=$ACT"
a shell am start -n "$ACT" >/dev/null
for i in $(seq 1 60); do
  F=$(a shell dumpsys window | grep -m1 mCurrentFocus)
  echo "$F" | grep -q "$PKG" && break
  sleep 2
done
echo "focus after boot: $F"
sleep 8   # let the first-run tutorial settle
cap 00_fresh_boot.png

echo "== step 3: ignition OFF refusal (fresh install: tutorial cut the ignition)"
hold_starter 01_ign_off

echo "== step 4 prep: open panel, tap IGNITION to RUN"
tap $SETUP_X $SETUP_Y; cap 02_panel_open.png
tap $IGN_X $IGN_Y;     cap 03_after_ignition_tap.png
# close the panel: SETUP moved right by PHONE_PANEL_CLEARANCE (pads shift +516 logical = +723 physical)
tap $((SETUP_X+723)) $SETUP_Y; cap 04_panel_closed.png
echo "== step 4: in gear, clutch not pulled -> press STARTER"
tap $UP_X $UP_Y;   sleep 1.5; cap 05_shifted_1.png
hold_starter 06_clutch_refusal

echo "== step 5: shift back to neutral, ignition RUN, hold STARTER -> engine fires"
tap $DOWN_X $DOWN_Y; sleep 2.0; cap 07_back_to_neutral.png
a shell screenrecord --time-limit 8 /sdcard/t_18495fab_start.mp4 &
sleep 0.8
a shell input touchscreen swipe $START_X $START_Y $START_X $START_Y 3000 &
HOLDPID=$!
sleep 1.2; cap 08_cranking_hold.png
wait $HOLDPID
sleep 1.2; cap 09_after_start.png
wait
a pull /sdcard/t_18495fab_start.mp4 start_recording.mp4

echo "== godot logcat (errors / proof)"
a logcat -d -t 800 | grep -iE "godot|enginebuilder|script error|fatal" | tail -60 > logcat.txt

echo "== analysis"
python "$WS/analyze_cap.py" 00_fresh_boot.png 01_ign_off_hold.png 01_ign_off_tail.png 02_panel_open.png 03_after_ignition_tap.png 05_shifted_1.png 06_clutch_refusal_hold.png 06_clutch_refusal_tail.png 07_back_to_neutral.png 08_cranking_hold.png 09_after_start.png > analysis.json 2>&1
cat analysis.json
echo PROOF_SEQUENCE_DONE
