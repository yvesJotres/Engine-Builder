"""Builds assets/engines/honda_cbr250rr_mc14.json (and its crank-basis reference) from the Honda CBR250R/RR (MC14) service manual in docs/manuals/.
Every value is tagged in the notes as MANUAL (page) or ESTIMATE. Run once; the JSON is the product."""
import copy
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
base = json.loads((ROOT / "assets" / "engines" / "kawasaki_zx25r.json").read_text(encoding="utf-8"))  # same layout class: 250 cc inline four, for the field list
d = copy.deepcopy(base)
d["display_name"] = "Honda CBR250RR (MC14)"

g = d["geometry"]
g.update({
    "wheelbase_mm": 1370,                                   # MANUAL p.4: wheel-base 1.370 m
    "front_tire_width_mm": 100, "front_tire_aspect": 0.8, "front_rim_in": 17,   # MANUAL p.4: front 100/80-17
    "rear_tire_width_mm": 130, "rear_tire_aspect": 0.7, "rear_rim_in": 17,      # MANUAL p.4: rear 130/70-17
    "cylinders": 4, "layout": "inline",                      # MANUAL p.4: inline 4 cylinder
    "displacement_cc": 249.1,                                # MANUAL p.4: 0.2491 litres
    "bore_mm": 48.5, "stroke_mm": 33.8,                      # MANUAL p.4: 48.5 x 33.8 mm
    "compression_ratio": 11.0,                               # MANUAL p.4
    "vehicle_kg": 153.0,                                     # MANUAL p.4: vehicle empty weight 153 kg (77 front, 76 rear)
    "slant_deg": 35.0,                                       # MANUAL p.6: engine inclined forward 35 degrees
    "wheel_radius_m": round((17 * 25.4 / 2 + 130 * 0.7) / 1000.0, 4),  # DERIVED from the rear tyre 130/70-17
    "front_wheel_radius_m": round((17 * 25.4 / 2 + 100 * 0.8) / 1000.0, 4),
    "rod_ratio": 1.8,                                        # ESTIMATE: connecting rod length is not in the pages read
    "flywheel_kg": 2.0, "flywheel_radius_mm": 80.0,          # ESTIMATE: copied from the ZX-25R preset; not in the manual pages read
    "slipper_clutch": False, "slipper_ramp": 0.5,            # no slipper clutch is described for this bike
})
v = d["valvetrain"]
v.update({
    # MANUAL p.4: intake opens 10 deg BTDC and closes 40 deg ABDC, exhaust opens 30 deg BBDC and closes 10 deg (the scan reads "BTDC"; read as ATDC,
    # the usual overlap side), all at 1 mm lift. Intake centre 465 = (350 + 580) / 2, duration 230; exhaust centre 260 = (150 + 370) / 2, duration 220.
    "intake_centre_deg": 465.0, "intake_duration_deg": 230.0,
    "exhaust_centre_deg": 260.0, "exhaust_duration_deg": 220.0,
    "intake_valve_mm": 20.0, "exhaust_valve_mm": 17.0,       # ESTIMATE: head sizes are not in the pages read (the stems are 4 mm, p.115)
    "intake_lift_mm": 6.0, "exhaust_lift_mm": 5.0,           # ESTIMATE: valve lift is not in the manual; cam LOBE height is 29.3 / 29.0 mm (p.115), base circle unknown
    "runner_length_m": 0.10,                                 # ESTIMATE: carburetted straight intake; length not in the pages read
    "header_primary_mm": 24.0,                               # DERIVED from two 17 mm exhaust valves: 17 x sqrt(2)
})
dt = d["drivetrain"]
dt.update({
    "redline_rpm": 15000.0,                                  # ESTIMATE: peak power is at 14,500 rpm (p.4); the limiter is not in the manual
    "primary_ratio": 2.966,                                  # MANUAL p.5
    "final_drive": 3.071,                                    # MANUAL p.5: reduction ratio (final)
    "gear_ratios": [2.733, 2.0, 1.59, 1.333, 1.153, 1.035],  # MANUAL p.5
    "idle_target_rpm": 1500.0,                               # MANUAL p.4: idle speed 1,500 rpm
    "header": "stock", "fuel": "ron95",
    "clutch_capacity_nm": 0,                                 # not in the manual: default capacity rule applies
    "has_quickshifter": False, "quickshifter": False, "has_launch_control": False, "launch_control": False,
})
for key in ("primary_crank_teeth", "gearbox_main_tooth_counts", "gearbox_counter_tooth_counts", "idle_air_scale"):
    dt.pop(key, None)
# ECU calibration: a light, low-friction four whose idle torque is very sensitive to air hunted at the general ECU's valve gain (1.2); 0.7 steadies it (measured, tools/diagnostics/idle_probe.gd)
d["ecu"] = dict(d.get("ecu", {}), idle_air_ki=0.7)
d["metadata"] = {
    "source": "docs/manuals/Honda-CBR250RR-Service-Manual-EN.pdf (Honda CBR250R/RR, model code MC14, a 4-cylinder; text extracted with tools/pdf_extract.py)",
    "year": 1987, "region": "JP", "revision": 1,
    "notes": ("Built from the Honda CBR250R,RR (MC14) service manual, NOT the 2017+ MC51 twin: inline four, DOHC with gear-driven cams, forward inclination 35 deg, "
              "carburettors (VG01, 28 mm piston, 25 mm venturi, p.5), gear drive cams with shim-under-bucket lifters (p.6). MANUAL values (pages are the PDF's): "
              "specs p.4 (wheelbase 1370, 100/80-17 and 130/70-17, 249.1 cc, 48.5 x 33.8, CR 11.0, 153 kg empty, valve timing at 1 mm lift, idle 1,500 rpm, "
              "45 PS at 14,500 rpm, 2.5 kg-m at 10,500 rpm), p.5 (primary 2.966, gears 2.733 / 2.000 / 1.590 / 1.333 / 1.153 / 1.035, final 3.071, ignition 20 deg BTDC "
              "at idle), p.6 (35 deg inclination), p.115 (cam lobe height 29.3 / 29.0 mm, valve stems 3.97 / 3.95 mm, valve clearance 0.16 / 0.23 mm), p.157 (clutch "
              "disc 2.9 to 3.0 mm, spring resting length 34.79 mm). The year is an assumption (the manual does not state it). ESTIMATES, not in the pages read: valve head "
              "sizes (20 / 17 mm), valve lift (6 / 5 mm), runner length, rod ratio, flywheel, piston and rod masses, redline (15,000), header size (derived), clutch capacity. "
              "The exhaust valve close angle is printed 10 deg BTDC in the scan and was read as ATDC (overlap 20 deg). The model year production claim (45 PS) is the "
              "manufacturer crank figure."),
}
out = ROOT / "assets" / "engines" / "honda_cbr250rr_mc14.json"
out.write_text(json.dumps(d, indent=2) + "\n", encoding="utf-8")

ref = {
    "preset_id": "honda_cbr250rr_mc14",
    "title": "Honda CBR250R/RR (MC14) manufacturer figures, crank basis",
    "source_url": "docs/manuals/Honda-CBR250RR-Service-Manual-EN.pdf p.4 (Honda service manual)",
    "source_note": "Maximum output 45 PS at 14,500 rpm (33.1 kW, 44.4 hp) and maximum torque 2.5 kg-m (24.5 N.m) at 10,500 rpm, as printed in the service manual's specification table (the scan reads the rpm figures slightly garbled; 14,500 and 10,500 were taken). No dyno curve.",
    "year": 1987, "market": "JP", "basis": "crank", "power_unit": "ps", "correction": "manufacturer figure",
    "peak_power_hp": 44.4, "peak_power_rpm": 14500.0, "peak_torque_nm": 24.5, "peak_torque_rpm": 10500.0,
    "curve_method": "none: peaks only", "curve_uncertainty_hp": 0.0, "power_samples": [],
    "notes": "Manufacturer crank figures, not a rear-wheel dyno. 1 PS = 0.98632 hp. No top speeds sourced.",
}
(ROOT / "assets" / "dyno" / "honda_cbr250rr_mc14.json").write_text(json.dumps(ref, indent=2) + "\n", encoding="utf-8")
print("written", out.name, g["wheel_radius_m"], g["front_wheel_radius_m"])
