# Adding an engine preset

Each engine is one JSON file in `assets/engines/`. `scripts/presets/presets.gd` loads every `.json` in that folder at startup, so a new file is enough to register a new engine. The file name without `.json` becomes the preset's ID.

## Required sections

Every file needs these six top-level keys. `presets.gd` rejects the file without them.

| Section | Holds |
|---|---|
| `display_name` | Name shown in the launcher and panel |
| `geometry` | Cylinders, bore, stroke, rod ratio, layout, firing angles, masses |
| `valvetrain` | Cam timing, lift, duration, valve sizes |
| `drivetrain` | Redline, gears, final drive, idle target, fuel and header |
| `ecu` | `binary_path` (see [ECU binaries](ecu_binaries.md)) |
| `metadata` | `source`, `year`, `region`, `notes` |

Sections are flattened into one dictionary, so keys must be unique across sections.

## Checks the loader makes

- `geometry` must have `cylinders` and `displacement_cc`.
- `geometry.fire_deg` must have one entry per cylinder.
- `drivetrain.gear_ratios` must be an array.
- `ecu.binary_path` must be present. It can be an empty string.

## Optional features

Fitted hardware is set in `drivetrain`:

- Quickshifter: `has_quickshifter`, `quickshifter`, `quickshifter_cut_time`, `quickshifter_min_rpm`.
- Launch control: `has_launch_control`, `launch_control`, `launch_rpm`, `launch_throttle`, `launch_speed_kmh`.
- ABS and traction control: `has_abs`, `has_traction_control`.

`has_*` says the bike is fitted with the hardware. The rider switch (`quickshifter`, etc.) only works when `has_*` is true. The control panel shows a switch only for fitted hardware.

ABS/traction-control availability is recorded even while their switches are hidden: independent wheel-slip intervention is not implemented yet. `ControlPanel.WHEEL_AIDS_AVAILABLE` keeps those inert switches unavailable.

## Rear layout: `swingarm_style` and `chain_side`

Two visual keys in `drivetrain` say how the back of the bike is drawn. Neither changes a number the simulator uses.

- `swingarm_style`: `"double_sided"` (default) puts an arm either side of the rear wheel; `"single_sided"` puts one casting on the chain side and leaves the other side an open hub.
- `chain_side`: `"left"` (default) or `"right"` — the RIDER's side that the chain plane, the swingarm and, on a single-sided bike, the rear disc and caliper sit on. The model faces +Z, so `"left"` is world +X, which is the plane every preset has always been drawn with; `"right"` mirrors it.

The single-sided rule: the brake belongs to the ARM side, not the open side — the disc and caliper are tucked behind the casting, and the open face carries the hub nut and nothing else. `Drivetrain._rear_brake_side` is derived from the chain plane whenever `swingarm_style` is `single_sided`, so mirroring `chain_side` moves the brake with the arm; nothing about it is hardcoded to a side. Double-sided presets keep their single rear disc on the rider's right, as before. `tests/unit/drivetrain/single_sided_test.gd` checks the rule for every preset and rebuilds the Panigale with the chain on both sides to prove the derivation.

The rider's feet are NOT part of that rule: the rear brake pedal and its master cylinder are always the rider's right foot, the gear lever always the left, on every bike — `BikeChassis.REAR_BRAKE_PEDAL_SIDE`, deliberately a separate constant from `_rear_brake_side`. On a single-sided bike the disc therefore sits opposite the pedal and the rear brake hose crosses over to the caliper, which is how the real machine is plumbed.

The Ducati Panigale V4 (2018-2024) is the reference build: one arm, chain, rear sprocket, rear disc and caliper on the rider's left; clean wheel face and hub nut on the rider's right, where the clutch cover and the exhaust also are.

Side words in the engine's own code (`engine_model.gd`, `crankshaft.gd`: "left stub", "the flywheel is on the right") are still world axes, which read backwards in rider words. That sweep is open work, not this layout's.

## Online dyno references

`assets/dyno/<preset_id>.json` can supply an independently measured rear-wheel benchmark for the dyno screen. The 2020 European CBR1000RR-R SP uses BSD/BikeSocial's UK stock base RR-R powertrain measurement; the tester states that the SP has the same engine.

The view can switch between original crank results and an explicitly estimated rear-wheel comparison using the simulator's existing drivetrain efficiency. References never feed the engine solver. The benchmark stores its measurement basis, correction convention, source URL, exact reported peaks and approximate chart samples. Both peak and curve errors remain visible; a close power peak alone does not count as a match. Export presets explicitly include these JSON files.

The DIN overlay normalizes the model's actual fixed dry-air conditions (300 K, 101325 Pa) to 20 C / 1013 mbar. It does not use editable weather labels as though they changed the cylinder physics. This display correction leaves crank measurements unchanged. The automatic multi-gear road sweep is not a reproduction of the reference's fourth-gear roller protocol.

## Example

Start from an existing file with the same layout, such as `assets/engines/honda_cbr250rr.json`, and change the values. For a variant of an existing bike, copy its file and change only what differs. `honda_cbr250rr_sp_qs.json` is an example: it changes the compression ratio and turns the quickshifter on.

## Checking a new preset

1. Boot the game headless: `godot --headless --path . --quit-after 120`. Any `Preset validation failed` line means the file was rejected.
2. Run `tests/unit/controls/panel_defaults_test.gd`. It checks that the control panel's values match each preset and that every preset validates.
3. Run `tests/unit/test_engine.gd` (see [CONTRIBUTING.md](../CONTRIBUTING.md)).
