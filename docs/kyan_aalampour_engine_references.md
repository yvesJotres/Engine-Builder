# Kyan Motors DI-10 and Aalampour Flat-Plane V8: simulator reference notes

Gathered 2026-11-15 from the public sites. These are the owner's own published numbers, not measured data. Nothing here is a calibration target: per project rules, sim physics must come from real sources, never from fitting a published figure.

## Sources

| Page | What it gives |
|---|---|
| https://kyanmotors.com/ | DI-10 Dies Irae V10 spec block, valvetrain and intake description, claims |
| https://kyanmotors.com/privacy.html | No engineering content |
| https://aalampour.com/engineering/flat-plane-v8 | Full NA Flat-Plane DOHC V8 geometry, valvetrain, kinematic checks |
| https://aalampour.com/engineering | Index only; one project, dated June 2026 |
| https://aalampour.com/works | Index of four works; only the V8 is engine data |

Not covered yet: the Kyan site has no separate engineering subpages (its "About" and "Invest" are anchors on the home page). The V8 page does not list power, torque, cam timing, runners or mass.

## 1. Kyan DI-10 Dies Irae V10 (kyanmotors.com)

| Parameter | Value as published | Status |
|---|---|---|
| Layout | V10, 90° bank | stated |
| Bore x stroke | 97 mm x 40.57 mm | stated |
| Displacement | 2,998 cc | stated; checks out (97² · π/4 · 40.57 · 10 = 2,998 cc) |
| Redline | 19,000 rpm | stated in body text (the header reads "19,00019k", a rendering error) |
| Power | 868 hp | claim, no dyno or source |
| Dry weight | 100.7 kg | claim |
| Valve units | 40 pneumatic (nitrogen-spring) units, 4 per cylinder | stated |
| Camshafts | 4, gear-driven | stated |
| Intake valve head | 41.2 mm | stated |
| Intake valve lift | 15.5 mm | stated |
| Intake trumpets | 5 per bank, 44 mm max travel | stated |
| Piston acceleration at TDC, 19,000 rpm | "9,700 g (calculated)" | see check below |
| Intake cam peak acceleration, 19,000 rpm | "above 8,000 g" | not checkable without the cam profile |

Not published: compression ratio, rod length, torque, cam timing, exhaust valve size, runner lengths, mass breakdown, nitrogen pressure.

**Check on the 9,700 g figure.** From the stated bore/stroke and 19,000 rpm, the crank radius is 20.285 mm and ω²r ≈ 8,190 g. Piston acceleration at TDC is ω²r · (1 + 1/λ), where λ = rod length / crank radius. Reaching 9,700 g needs λ ≈ 5.4, a rod of about 110 mm (rod/stroke ≈ 2.7). That is possible but unusual. The page does not give a rod length, so ask the owner for it before using this number.

## 2. NA Flat-Plane DOHC V8 (aalampour.com/engineering/flat-plane-v8)

| Parameter | Value as published | Basis |
|---|---|---|
| Cylinders | 8, 90° V | designed |
| Bore x stroke | 96 mm x 86 mm | designed; stroke "verified" in CAD |
| Displacement | 4,980 cc | calculated (checked: 4,980 cc) |
| Crank | flat-plane, throws 0/180/180/0, 5 mains | designed |
| Firing order | 1-8-3-6-4-5-2-7 | designed |
| Rod length | 142 mm | designed |
| Rod/stroke | 1.651 | calculated (142/86) |
| Compression height | 29 mm | designed |
| Deck height | 214 mm | calculated (43 + 142 + 29) |
| Compression ratio | 12.5:1 | target |
| Rev target | 9,000 rpm | target, not a redline |
| Valves | 32 (16 intake, 16 exhaust), 4 camshafts, DOHC | stated |
| Intake / exhaust valve | Ø36 / Ø30, written as "in" | units probably mm; the page does not say |
| Valve lift | 12 mm | stated |
| Cam drive | roller timing chains, 14T crank / 28T cam, ratio 2.000 | designed |
| Mean piston speed at 9,000 rpm | 25.8 m/s | calculated (checked) |
| Peak piston acceleration at 9,000 rpm | ~5,100 g | calculated; reproduced with λ = 3.30 (142/43) |

Not published: power and torque, cam timing (duration, lobe centres, overlap), runner length and diameter, port geometry, combustion chamber, fuel system, mass. The interference analysis says zero interference at every pair's closest crank angle, but gives no clearances or angles.

## 3. Mapping to the simulator (scripts/sim/engine_spec.gd)

Reference values only. No preset has been written.

**DI-10 (V10):**

| Sim field | Value | Note |
|---|---|---|
| `cylinders` | 10 | |
| `layout` / `bank_angle` | "V" / 90 | |
| `bore_mm` / `stroke_mm` | 97 / 40.57 | |
| `displacement_cc` | 2998 | |
| `redline_rpm` | 19000 | |
| `valves_per_cylinder` | 4 | matches 40 valve units |
| `intake_valve_mm` | 41.2 | |
| `intake_lift_mm` | 15.5 | **out of range**: the validator caps lift at 15 mm (engine_spec.gd:519). The limit must change before this preset can load. |
| `exhaust_valve_mm`, `exhaust_lift_mm` | not published | |
| `rod_ratio` | not published | needs rod length (sim uses rod/stroke) |
| `compression_ratio` | not published | |
| Cam timing | not published | keeps the sim default unless a source appears |
| `runner_length_m` | not published | the sim has one fixed runner; the trumpets are variable (44 mm travel), which the sim does not model |

**Flat-plane V8:**

| Sim field | Value | Note |
|---|---|---|
| `cylinders` | 8 | |
| `layout` / `bank_angle` | "V" / 90 | |
| `bore_mm` / `stroke_mm` | 96 / 86 | |
| `displacement_cc` | 4980 | |
| `rod_ratio` | 1.651 | the page uses rod/stroke, the same convention as the sim |
| `compression_ratio` | 12.5 | target value |
| `redline_rpm` | not set | 9,000 is a design target, not a redline |
| `intake_valve_mm` / `exhaust_valve_mm` | 36 / 30 | assumes the "in" in the page means mm |
| `intake_lift_mm` / `exhaust_lift_mm` | 12 / 12 | page gives one lift value; assumed for both |
| `valves_per_cylinder` | 4 | 32 valves / 8 cylinders |
| `shared_v_crankpins` | true | flat-plane pins are shared across banks; confirm against the sim's convention |
| `fire_deg` | from the firing order | generic 90° spacing; the mapping needs checking against the sim's cylinder order |
| Cam timing, runners, mass, power | not published | |

## 4. Gaps to ask for

1. DI-10 rod length, compression ratio, cam timing (duration, lobe centres), exhaust valve size and runner length.
2. Whether the DI-10 power figure comes from a dyno or a model. It is a claim until then.
3. V8: confirm whether "in" means mm, cam timing, runner lengths and mass.
4. Whether the 8,000 g and 9,700 g figures are model outputs, and with what rod length.

## 5. Presets

- **V8 created:** `assets/engines/aalampour_flatplane_v8.json`, with test `tests/unit/engine/flatplane_v8_preset_test.gd`. Published geometry, valve sizes, lift, rod ratio, compression target and firing are set. Cam timing, runners, mass, gears and fuel are left at simulator defaults, and the file's notes say so.
- **Headless dyno smoke run** (one-off, not kept): the V8 runs to its 9,000 rpm limiter without errors. Its power peak sits near 4,400 rpm (about 185 hp, 298 N·m, uncorrected), and power falls off above 5,000 rpm. That shape comes from the default cam timing and intake, not from the published geometry. Fixing it needs the owner's cam timing. It must not be fixed with a power multiplier.
- **DI-10 not created.** Its intake lift (15.5 mm) is above the validator's 15 mm cap (engine_spec.gd:519), and the rod length and compression ratio are missing.
