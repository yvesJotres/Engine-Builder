"""Run the sim dyno for one preset and write its graph in the reference chart format.
Usage: python tools/diagnostics/mt07_dyno.py <preset_id> <out_name>"""
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import dyno_all_presets as p  # noqa: E402
import plot_reference_curve as plot  # noqa: E402

preset, name = sys.argv[1], sys.argv[2]
rows = p.run_dump(p.GODOT_DEFAULT, preset)
print("rows", len(rows))
data = p.build(preset, rows)
p.OUT.mkdir(parents=True, exist_ok=True)
(p.OUT / f"{name}.json").write_text(json.dumps(data, indent=1))
plot.plot(data, p.OUT / f"{name}.png")
print({k: data[k] for k in data if k.startswith("peak")})
