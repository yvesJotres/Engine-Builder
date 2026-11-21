"""Diagnostic only: peak power and torque of a preset's dyno run with key=value overrides, one run per group of overrides.
A swept value never goes into the code or a preset (calibrate rules). Usage:
  python tools/diagnostics/dyno_sensitivity.py <preset> "runner_bore_mm=35" "runner_bore_mm=40,header_primary_mm=44" ..."""
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(Path(__file__).resolve().parent))
import dyno_all_presets as p  # noqa: E402

preset = sys.argv[1]
for group in sys.argv[2:]:
    overrides = [kv for kv in group.split(",") if kv]
    proc = subprocess.run([p.GODOT_DEFAULT, "--headless", "--path", str(ROOT), "-s", "tools/diagnostics/dyno_attempt.gd", "--", preset, "native"] + overrides,
                          capture_output=True, text=True, timeout=1800)
    rows = []
    for line in proc.stdout.splitlines():
        parts = line.strip().split(",")
        if len(parts) == 8 and parts[0].replace(".", "").isdigit():
            rows.append((float(parts[0]), float(parts[1]), float(parts[2])))
    if not rows:
        print(group, "-> no curve")
        continue
    hp = max(rows, key=lambda r: r[2])
    tq = max(rows, key=lambda r: r[1])
    print("%-40s peak crank power %.1f hp at %.0f rpm (x0.93 = %.1f rear wheel); peak torque %.1f N.m at %.0f rpm" % (group, hp[2], hp[0], hp[2] * p.EFFICIENCY, tq[1], tq[0]))
