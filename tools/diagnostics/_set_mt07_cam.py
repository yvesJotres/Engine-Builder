"""One-off: write the user's ATG mt07.mr values into the MT-07 preset: cam lift 10 mm, duration 220 deg at 0.050 in, lobe separation 120 deg
(intake centre 480, exhaust centre 240), and the runner cross-section 10 cm2 per cylinder as an equivalent bore of 35.7 mm. All are the ATG file's own
estimates for this bike, not Yamaha figures."""
import json
import math
from pathlib import Path

p = Path(__file__).resolve().parents[2] / "assets" / "engines" / "yamaha_mt07.json"
d = json.loads(p.read_text(encoding="utf-8"))
seat = float(round(220.0 * 1.14))  # the sim derives the 0.050 in duration from the seat duration with the same 1.14 ratio (EngineSpec.seat_ramps)
d["valvetrain"].update({"intake_centre_deg": 480.0, "exhaust_centre_deg": 240.0, "intake_duration_deg": seat, "exhaust_duration_deg": seat,
                        "intake_duration_050_deg": 220.0, "exhaust_duration_050_deg": 220.0, "intake_lift_mm": 10.0, "exhaust_lift_mm": 10.0})
d["geometry"]["runner_bore_mm"] = round(2.0 * math.sqrt(10.0e-4 / math.pi) * 1000.0, 1)
d["notes"] = (d.get("notes", "") + " [2026-11-16] Cam and runner values come from the owner's ATG file yamaha/mt07.mr, NOT from Yamaha: lift 10 mm intake and exhaust, duration "
              "220 deg at 0.050 in (the sim's seat duration 251 = 220 x 1.14 rounded to the panel step), lobe separation 120 deg (intake centre 480, exhaust centre 240), runner 10 cm2 per "
              "cylinder (35.7 mm equivalent bore; the file writes 10 x 2 cm2 for the head, read here as two cylinders). The previous 470/240/6 and 255/230/5 were the "
              "generic placeholders shared with the V3R900. Estimates in the ATG file itself (a generic 10 mm lift template); no Yamaha cam data was found.")
p.write_text(json.dumps(d, indent=2) + "\n", encoding="utf-8")
print("written", d["valvetrain"]["intake_lift_mm"], d["geometry"]["runner_bore_mm"])

