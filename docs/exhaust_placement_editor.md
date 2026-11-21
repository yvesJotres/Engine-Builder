# Exhaust placement editor (F7)

Task t_3342ec92. Owner: builder. Status: implemented, round-trip gate green, screenshots under
`tools/diagnostics/out/placement_*.png`.

Yves ruling: *"put the collector and the muffler where I want; the pipework re-routes live."* The schema, the
routing solver and the per-leg routing verdict are physics (t_05f22338, `docs/engine_physics/23_exhaust_anchors.md`
§2/§3/§4/§7). This file is the EDITOR half: `scripts/app/exhaust_placement.gd` (the mode) wired into
`scripts/app/main.gd` (`_reroute_exhaust()` — the scene's own render path, reused, not forked).

## Controls

F7 anywhere toggles the mode. While it is on, the riding keys are dead (throttle, gears, starter, kill): they
edit the part instead. The scene re-routes live on every keypress — no restart needed inside the editor.
Godot never hot-reloads scripts, so the mode itself appears after one game restart.

| key | effect |
|---|---|
| Left / Right | select collector / muffler (selection seeds where the automatic layout has the part) |
| A / D | move x ∓/± 5 mm (outboard / inboard) |
| W / S | move y ±/∓ 5 mm (up / down) |
| Q / E | move z ∓/± 5 mm (rearward / toward the front wheel) |
| Z / X | yaw the flow axis 15° about the vertical |
| C / V | pitch the flow axis 10° about the lateral |
| Shift (held) | coarse: 25 mm, yaw 45°, pitch 30° |
| J | save the placements into the current preset JSON (`assets/engines/<id>.json`, geometry.exhaust_anchors) |
| K | restore default: clears the anchors — the automatic, byte-identical layout |
| ESC | leave placement mode (a second ESC pauses, as before) |

A yellow ball marks the selected part's anchor point: collector = the collector point, muffler = its inlet
(the physics schema's placement points).

## What the HUD line says

After every edit: `COLLECTOR (-0.065, -0.130, -0.060) AXIS (0.00, 0.00, -1.00) · <verdict>`, where
`<verdict>` is exactly what `layout.anchor_report` said:

- `AUTO` — nothing is anchored.
- `ROUTE OK` — every leg passes the bend / ground / rear-tyre checks.
- `UNROUTABLE: mid pipe bend 0.010 m < auto 0.057 m | ...` — the failed legs and numbers, verbatim from the
  physics report. **The editor never silently fixes a placement**: the parts stay exactly where anchored
  (the physics "no teleport" rule) and the message names what failed.
- `CLAMPED TO BIKE VOLUME · ...` — prefixed when the editor's own bound rejected the move (below).

## Bounds (the editor's guard, not the physics')

Placements cannot leave the bike's volume and cannot go under ground clearance, in engine-local metres
(ESTIMATE, tolerance a decimetre; `scripts/app/exhaust_placement.gd` constants, documented there):
x ±0.7 m; y from ground + 0.10 m up 1.0 m; z from rear axle − 0.35 m to crank + 0.2 m. A rejected move says
so — it is never swallowed.

## Persistence

`J` writes `geometry.exhaust_anchors` (doc 23 §2, nothing invented) into the selected preset's JSON in place:
parse → mutate that one key → re-stringify (4-space indent, CRLF, matching the factory files). An empty
placement set deletes the key — absent = automatic, the byte-identity contract. Selecting a different preset
loads that preset's stored placements (deep-copied, so the editor cannot scribble on the shared library).
Exported builds ship presets read-only inside the .pck; the save reports the error rather than pretending.

## Gate

`tests/integration/exhaust/placement_roundtrip_test.gd` — 40 checks:
bounds and clamps, mm-clean storage, seed-from-auto (a first keypress walks from the part's automatic point,
never jumps), place → save → reload → **geometry identical** (SHA-256 over `%.17f` points, the physics
fixture serializer) for the V4 4-2-1 test bed AND the CBR250RR twin, restore-default → the automatic
fixture hash (byte-identical), malformed anchor → named error + automatic geometry kept, an impossible
placement → named legs with the parts un-teleported, and the live app booted from `scenes/main.tscn`:
F7, keys, re-route without restart, preset swap, ESC out.

Evidence shots: `tools/diagnostics/capture_placement.gd` (run windowed),
`placement_<preset>_auto.png` vs `placement_<preset>_placed.png`, identical camera per pair; both bikes'
placed routes report `ROUTE OK` from the physics gate.
