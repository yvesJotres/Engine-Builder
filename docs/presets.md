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

- Quickshifter: `has_quickshifter`, `quickshifter`, `quickshifter_cut_time`, `quickshifter_min_rpm`, `quickshifter_down` (false = upshifts only).
- Launch control: `has_launch_control`, `launch_control`, `launch_rpm`, `launch_throttle`, `launch_speed_kmh`, `launch_cut_rpm`, `launch_resume_rpm`, `launch_cut_time`. The cut/resume RPMs are 0 by default, which keeps the 1% cut/resume band around the launch target. `launch_cut_time` is seconds (the panel shows ms): a minimum hold for the fuel cut, 0 = cut only while the rpm is above the resume point.
- ABS and traction control: `has_abs`, `has_traction_control`.

`has_*` says the bike is fitted with the hardware. The rider switch (`quickshifter`, etc.) only works when `has_*` is true. The control panel shows a switch only for fitted hardware.

ABS/traction-control availability is recorded even while their switches are hidden: independent wheel-slip intervention is not implemented yet. `ControlPanel.WHEEL_AIDS_AVAILABLE` keeps those inert switches unavailable.

### Quickshifter minimum revs (upshift)

| Preset | rpm | Source |
|---|---|---|
| yamaha_yzf_r1m | 2,000, upshift only | R1/R1M owner's manual 2CR-28199-E1, QSS (also needs 20 km/h, not modelled) |
| honda_cbr1000rrr_sp | 1,900 | Honda online manual MKR241 (names the bike CBR1000SP): 1,900 from 1st, 1,800 above; the sim has one limit, so the higher is used. Later edition than the 2020 preset |
| kawasaki_zx25r, kawasaki_zx25r_se | 2,500 | Otomotifnet articles; Kawasaki states the same for the ZX-4R kit |
| ducati_panigale_v4 | 2,500 | Owner's manual text as quoted by a search engine; page not opened |
| honda_cbr250rr_sp_qs | 1,500 | Gridoto and Detik articles |
| kawasaki_h2r, yamaha_mt07 | unchanged | No figure found: ESTIMATE |

Looked up 2026-12-22.

## Rear layout: `swingarm_style` and `chain_side`

Two visual keys in `drivetrain` say how the back of the bike is drawn. Neither changes a number the simulator uses.

- `swingarm_style`: `"double_sided"` (default) puts an arm either side of the rear wheel; `"single_sided"` puts one casting on the chain side and leaves the other side an open hub. `"double_sided_window"` is the Yamaha R1 layout: the chain runs inside the frame's rear legs and through an opening in the left arm.
- `engine_rise_mm`, `pivot_rise_mm`, `pivot_back_mm`, `frame_leg_tilt_deg` (in `geometry`, drawing only, default 0): move the engine and gearbox up, move the swingarm pivot up and back from its place behind the gearbox, and turn an outboard frame leg about the pivot. They are also sliders on the panel's Running gear tab, with the fork angle (`rake_deg`).
- `frame_style`: which main frame is drawn: `"standard"` (default, plain rails), `"twin_spar"`, `"deltabox"`, `"deltabox_r1"`, `"beam"`, `"trellis"`, `"trellis_plate"`, `"truss"`, `"diamond"`, `"backbone"`, `"double_cradle"`, `"backbone_cradle"`, `"perimeter_cradle"`, `"monocoque"` or `"front_frame"`. `frame_color` (`"#rrggbb"`) overrides the type's own colour. Sources and gaps are in [frame_references.md](frame_references.md).
- `rear_suspension`: `"link"` (default), `"frame_rocker"`, `"horizontal_back_link"` or `"twin_shock"`: which shock linkage is drawn. Sources and gaps are in [rear_suspension_references.md](rear_suspension_references.md).
- `fork_model`: `"standard_fork"` (conventional, default), `"inverted_fork"`, `"conventional_37"` or `"inverted_37"`. `fork_tube_mm`, `fork_travel_mm`, `rake_deg` and `trail_mm` set its size and angle; these go in `geometry` and only affect the drawing. Sources and gaps are in [front_suspension_references.md](front_suspension_references.md).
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

## Factory part data

Put factory part dimensions, placement, and profile selections in the vehicle's
`oe_parts` object in `assets/engines/<preset_id>.json`. Shared builders read
those fields and use generic defaults when a part has no factory data.
Part models can use the same profile when the existing references support
that fitment. Use stable part names for profiles and keep the preset ID for
asset paths, lookup, and save identity.

The migrated seat heights, cooling hose routes, ignition parts, and valvetrain
dimensions retain their original source or estimate status. See
[frame and seat references](frame_references.md),
[engine block and cooling references](engine_block_references.md),
[ignition references](ignition_references.md), and
[valvetrain references](valvetrain_references.md).
