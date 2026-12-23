# 19. Engine envelope — the supported input space (S2)

[Index](README.md) · Physics reference

**Status: APPROVED by Yves 2026-11-22 (see §16 approval record).** Owner: @physics. Written 2026-11-21 for kanban task `t_7aec7509` (S2).
Yves approves this envelope before S4 starts. **No model code was changed to produce this document.**
Rev 2 (2026-11-21, `t_6586d21c`): §13 and §16.3 re-synced to `engine_model.gd` after valvetrain R4
(`t_77ec4bec`) — doc rows only, no model edits; re-grepped and re-gated on the current tree.
It defines the *input space* the simulator accepts — every `EngineSpec` axis, its source file, its
editable range, its validation range, and the range the shipped presets actually exercise. It does
**not** claim accuracy inside that space; accuracy status lives in [14. What is still unverified](14_what_is_still_unverified.md)
and `docs/physics-validation.md`.

---

## 0. How to read this document

Three range sources, all read from the repo on 2026-11-21 (branch state at writing; no model edits):

| Class | Source | Meaning |
|---|---|---|
| **UI** | `scripts/ui/panel/panel_schema.gd` (918 lines, 52 numeric controls) | what the build panel lets a user edit |
| **Schema** | `scripts/presets/schema.json` | declarative preset validation ranges. **Not enforced at runtime** — only referenced in a comment at `scripts/presets/presets.gd:6`; no validator code found in `scripts/` or `tests/` |
| **Preset** | `assets/engines/*.json` — 25 files (24 library engines + `new_engine.json`, the default CBR150R save) | the exercised space, extracted programmatically (workspace scripts `extract_envelope.py`, `aggregate_axes.py`) |

Spec defaults (`scripts/sim/engine_spec.gd`, 257 `@export` fields) are the fallback physics when a
preset omits a key. Confidence tags follow the [README](README.md) convention: **[D]** derived,
**[P]** primary-source confirmed, **[S]** secondary, **[T]** textbook/recalled. **ESTIMATE** = a
number the code itself labels unverified; every such constant in `engine_model.gd` and
`engine_spec.gd` is listed in §13–14.

Axis tables give: spec field (file:line) · UI range · schema range · preset-observed range · default.
"—" = no range declared at that layer.

---

## 1. Configuration and geometry

Source: `scripts/sim/engine_spec.gd` unless noted. Firing: `scripts/engine/firing_orders.gd`.
Crank geometry: `scripts/model/engine/engine_model.gd` (visual) + `engine_spec.gd` crank helpers.

| Axis | Spec | UI | Schema | Preset observed | Default |
|---|---|---|---|---|---|
| cylinders | `engine_spec.gd:4` | 1–16 step 1 | 1–16 | 1, 2, 3, 4, 6, 8, 16 | 1 |
| layout | `:88` | option inline / V / W | enum **inline, V only (stale)** | inline, V, W | inline |
| bank_angle ° | `:89` | 1–180 | 0–180 | 45, 60, 75, 90 | 90 |
| bore mm | `:86` | 30–150 step 0.1 | type only | 48.5–96.0 | 57.3 |
| stroke mm | `:87` | 20–150 step 0.1 | type only | 31.8–96.8 | 57.8 |
| displacement cc | `:85` | derived, not editable | type only | 148.7–8000 | derived |
| compression_ratio | `:266` | 6–15 step 0.1 | type only | 6.8–14.8 | 11.3 |
| rod_ratio (rod/stroke) | `:90` | 1.2–3.5 | type only | 1.5–2.45 | 1.6 |
| slant_deg | `:291` | −90–90 | type only | 0, 15, 20, 35 | 20 **ESTIMATE** |
| twin_pin_deg | `:137` | 0–360 (`pin_sep`) | enum 180/270/315/360 | 180, 270, 315, 360 | 360 |
| crossplane (I4) | `:141` | toggle | boolean | true (R1M/MT-07 class), false | false |
| split_pin_v4 | `:138` | toggle | boolean | true (Panigale), false | false |
| shared_v_crankpins | `:139` | — | — | true (3 presets) | false |
| crank_pin_sep_deg | `:140` | — | — | not in presets | 0 |
| fire_deg[] | `:142` | — | array of number | 13 distinct wirings | [] |
| vehicle_type | `:7` | option motorcycle / car | enum motorcycle, car | motorcycle (20), car (5) | motorcycle |

**Derived displacement envelope [D]:** presets span 148.7 cc (Ninja 150 RR) to 7992.9 cc
(Centodieci W16). The UI corner combinations allow 14.1 cc (1 cyl, 30×20 mm) to 42.4 L
(16 cyl, 150×150 mm). Nothing in the model refuses either corner; they are untested (§12).

**Firing (`firing_orders.gd`):**
- `ORDERS` tables exist for **3, 4, 6, 8** cylinders only (`:5–10`); every other count falls back
  to sequential 1..n with even 720/n spacing (`order_for`, `fire_angles`).
- `for_spec` (`:29`) prefers the preset's own `fire_deg` when its length equals the cylinder count.
  All three multi-bank presets with unusual wiring carry explicit arrays: Centodieci W16
  (two banks of 8 at 0/90/…/630), Aalampour flat-plane V8 (90/0/270/180/450/360/630/540, shared
  pins), AMG W17 V6 (0/240/120/360/480/600) and M276 (0/240/480/120/360/600).
- Special cases coded: 2-cyl twin at `twin_pin_deg` (360 even, 270/180 uneven); split-pin V4
  `[0, 630, 480, 390]` (Panigale, from engine-sim's wiring); crossplane I4 `[0, 450, 270, 540]`;
  shared-pin V pair rewrite with `v3r_style` bank-offset sign for the 75° V3; unshared V-twin
  interval = `bank_angle − crank_pin_sep_deg`.
- **"flat" is not a layout value.** A flat-plane engine is modelled as `V` + `shared_v_crankpins`
  + explicit `fire_deg` (Aalampour). UI offers inline/V/W only (`panel_schema.gd:206`).
- W crank pin count: `ceili(cylinders/4)` (`engine_spec.gd` `crank_pin_count`); shared-pin V:
  `ceili(cylinders/2)`.

**Dead key:** `split_pin_v6` appears in `amg_v6_w17.json` (true) and `m276_de30la.json` (false)
but is consumed nowhere in `scripts/` or `gdextension/src/` (grep verified). Both V6s fire
correctly via their explicit `fire_deg`; the key itself is inert. Flagged, not fixed (S2 is
write-only).

---

## 2. Cycle, induction and fuel metering

| Axis | Spec | UI | Schema | Preset observed | Default |
|---|---|---|---|---|---|
| stroke_type | `engine_spec.gd:14` | option four_stroke / two_stroke | enum same | four_stroke ×23, two_stroke ×2 | four_stroke |
| induction | `:17` | option | — | injection ×23, carburettor ×2 | injection |
| intake_port_type (2S) | `:273` | — | enum reed / rotary / piston | reed ×2 | piston |

- **Four-stroke:** 720° cycle, poppet valves, `scripts/engine/cylinder.gd`.
- **Two-stroke:** 360° cycle, ports, `scripts/engine/two_stroke_cylinder.gd` (native twin
  `gdextension/src/two_stroke_kernel.cpp`, parity harness `tests/unit/engine/two_stroke_native_test.gd`;
  not re-run in this pass). Shipped: Yamaha RD350 (347 cc, reed, expansion chamber),
  Kawasaki Ninja 150 RR (148.7 cc, reed, expansion chamber). Both carry zero valve timing —
  correct, they have ports, not valves.
- **Induction** selects the fuel-metering physics, not just the drawing: `carburettor` runs the
  jet/venturi model (`scripts/fuel/carburettor.gd`, native twin, doc 14 entry 2026-11-16);
  `injection` runs the lambda-map nozzle. Both shipped carbs are two-strokes.

**Two-stroke port timing convention** (`two_stroke_cylinder.gd:130–146`): `*_open_deg` is ATDC;
close happens at `360 − *_close_deg` ATDC (symmetric about BDC when open = close). Reed intake is
pressure-driven (no fixed timing, opens when crankcase pressure < intake pressure); rotary and
piston-port intake use the timed convention.

| 2S axis | Spec | Preset observed (RD350 / Ninja150RR) | Default |
|---|---|---|---|
| crankcase_compression_ratio | `:268` | 1.4 (RD350) | 1.4 |
| crankcase_volume_cc (override) | `:283` | 0 = derive from swept × CCR | 0 |
| transfer_port_open/close_deg | `:269–270` | 120 / 150 | — |
| exhaust_port_open/close_deg | `:271–272` | 95 / 95 | — |
| intake_port_open/close_deg | `:274–275` | 60 / 60 (reed: ignored) | — |
| transfer/exhaust/intake_port_area_mm2 | `:284–286` | 385.7–450 / 325.7–380 / 274.3–320 | 0 |
| reed_stiffness / reed_damping | `:276–277` | not in presets | spec defaults |
| expansion_chamber | `:278` | true ×2 | false |
| expansion_chamber_length_m / volume_cc | `:279–280` | volume 600 cc (one preset) | — |
| oil_injection_ratio | `:281` | 50 (1:50) | 50 |
| oil_pump_type | `:282` | not in presets | spec default |

**2S compression ratio semantics:** `clearance = swept / (CR − 1)` is the same formula as 4S
(`two_stroke_cylinder.gd:119`), but the shipped 6.8/6.9 values are *trapped/effective* ratios, not
geometric. The UI CR range 6–15 therefore means different things per cycle type. Flagged for S4:
do not compare 2S and 4S CR values as the same quantity.

---

## 3. Valvetrain and cam (four-stroke)

Timing convention (`engine_spec.gd:657–670`): events are degrees **after firing TDC** on the 720°
cycle; open = centre − duration/2, close = centre + duration/2.

| Axis | Spec | UI | Schema | Preset observed | Default |
|---|---|---|---|---|---|
| intake_centre_deg | `:235` | 360–600 | 360–600 | 460–480 | 470 |
| intake_duration_deg (seat) | `:236` | 150–300 | 150–300 | 190–284 | 240 |
| intake_lift_mm | `:237` | 2–15 | 2–15 | 6–12.4 | 6 |
| intake_valve_mm | `:238` | 10–60 | type only | 20–36 | 20 **ESTIMATE** |
| exhaust_centre_deg | `:260` | 120–360 | 120–360 | 240–260 | 255 |
| exhaust_duration_deg (seat) | `:261` | 150–300 | 150–300 | 190–280 | 230 |
| exhaust_lift_mm | `:262` | 2–15 | 2–15 | 5–12 | 5 |
| exhaust_valve_mm | `:239` | **not UI-editable** | type only | 17–30 | 17 |
| valves_per_cylinder | `:242` | not UI-editable | — | absent in all presets | 4 |
| cam_lobe_profile | `:103` | — | — | 1 (5 presets explicit) | 1 |
| intake/exhaust_lobe_profile | `:104–105` | — | — | 1 | 1 (−1 = inherit) |
| intake/exhaust_lift_curve | `:108–109` | — | — | absent | [] |
| intake/exhaust_flat_fraction | `:111–112` | — | — | absent | legacy, unused by cam-card lobe |
| intake/exhaust_duration_050_deg | `:118–119` | — | — | 220 (one preset) | 0 = seat/1.14 |
| intake/exhaust_open/close_ramp_deg | `:114–117` | — | — | open 10–18, close 15–22 (4 presets) | 0 |

**Lobe profiles** (`enum CamLobeProfile`, `engine_spec.gd:102`): `HALF_SINE=0`, `CAM_CARD=1`
(default), `CUSTOM=2`. The cam-card lobe (`cylinder.gd:279–303`, MGI-calculator form) is a raised
cosine between the 0.050-inch (1.27 mm) checking points plus quintic Hermite seat ramps
(zero lift/velocity/acceleration at the seat). `seat_ramps` (`engine_spec.gd:691–700`): explicit
ramps are capped at 45% of seat duration each; `duration_050` is clamped to [0.5×seat, seat];
blank 050 falls back to seat/1.14 (`SEAT_OVER_050`). CUSTOM interpolates a [deg, lift_mm] array
over 0–720°.

**Cam realizability:** the generic spec-driven lobe realizes the convex envelope of the lift
program and validates for every shipped preset — 52/52 lobes valid, zero schematic fallbacks
(task `t_dc440d35`, `scripts/model/engine/cam_profile.gd`, docs 16). Metric-split diagnostics
(`env_peak_lift`/`prog_peak_lift`/`lift_area_loss_frac`) added in `t_a7926a97`.

**Modelling gap (flagged, not fixed):** `valves_per_cylinder` is consumed only by
`scripts/model/engine/engine_model.gd` (visual) and the audio layers
(`scripts/audio/layers/valvetrain_layer.gd`, `sound_context.gd`). The breathing model hard-codes
**two intake + two exhaust** curtain areas (`cylinder.gd:340, 442, 681`: `2.0 * PI * d * lift`,
capped at `0.5 * PI * d²`). A 5-valve preset draws and sounds like 5 valves but breathes like 2+2.
The envelope therefore supports 2–5 valves *geometrically/acoustically*, 2+2 *thermodynamically*.

---

## 4. Intake and breathing

| Axis | Spec | UI | Schema | Preset observed | Default |
|---|---|---|---|---|---|
| runner_length_m | `:252` | 0.05–1.0 step 0.001 | type only | 0.10–0.35 | 0.25 **ESTIMATE** |
| runner_bore_mm | `:253` | — | 0–100 | not in presets | 0 = legacy |
| throttle_bore_mm | `:76` | not UI-editable | type only | 28–52 | 30 **ESTIMATE** |
| throttle_count | `:77` | — | ≥1 | 2, 4 | 1 |
| individual_throttles | `:81` | — | — | true ×4 | false |
| throttle_body_length_mm | `:82` | — | — | not in presets | 40 **ESTIMATE** |
| velocity_stack_length_mm | `:255` | 10–200 (`stack_length`) | — | not in presets | 70 |
| manifold_volume_scale | `:83` | — | — | not in presets | 1 |
| intake_area_scale | `:75` | — | — | 1.2, 2.0 | 1 |
| intake_port_throat_mm2 | `:258` | — | — | 1256 (one preset) | older native libraries only |
| intake_port_loss_k | `:259` | — | — | 0.7 (one preset) | 0 → 1.5 **ESTIMATE**, lumped runner only |
| valve_cd | `:257` | — | — | 0.75, 0.82 | 0.7 **ESTIMATE** |
| ve_scale | `:218` | — | — | 0.73–1.25 | 1.0 |
| idle_air_scale | `:244` | — | 0.05–2.0 | 0.3, 0.7, 1 | 1 |
| idle_air_ki | `:247` | — | — | not in presets | spec default |

**Calibration axes, flagged per charter:** `ve_scale` and `wall_heat_scale` (§9) are global
multipliers on volumetric efficiency and wall heat. They are the only knobs that can bend a preset
toward a reference curve without new physics; 21 presets carry `ve_scale` values (0.73–1.25).
They are declared here so S4 cannot silently widen them. No per-bike fudge beyond these two axes
is sanctioned by this envelope.

Port-loss physics: signed quadratic loss solved with the valve flow, both directions, nothing
carried between steps (doc 14, 2026-11-15 replacement; `Cylinder.port_valve_flow` + native mirror).
The dyno path still models the intake as one lumped resonator and the exhaust valve sees constant
atmospheric pressure — wave tuning is **not** in the dyno path (doc 14). That is an accuracy
limit, not an envelope limit.

---

## 5. Fuel and mixture

Source: `scripts/fuel/fuel.gd:14–22` (`KINDS`), `scripts/sim/engine_spec.gd:96, 221`.

| kind | AFR stoich | LHV J/kg | density kg/m³ | latent J/kg | octane |
|---|---|---|---|---|---|
| ron90 | 14.7 | 44e6 | 745 | 350e3 | 90 |
| ron92 | 14.7 | 44e6 | 745 | 350e3 | 92 |
| ron95 (default) | 14.7 | 44e6 | 745 | 350e3 | 95 |
| ron98 | 14.7 | 44e6 | 745 | 350e3 | 98 |
| ron100 | 14.7 | 44e6 | 745 | 350e3 | 100 |
| e85 | 9.76 | 30.2e6 | 780 | 742e3 | 105 |

- Presets use ron95 (×19), ron98 (×4: AMG M276, Centodieci, H2R, M276 DE30LA), ron100 (×1: W17).
  **No diesel, no avgas** — the envelope is spark-ignition petrol/ethanol only.
- RON grades differ only in octane (knock threshold); energy content is identical by construction.
- `lambda_target` (`engine_spec.gd:221`) is an rpm-indexed Array map; JSON `null` (15 presets)
  means "use the spec default map". UI exposes a scalar lambda trim 0.6–1.4 (`panel_schema.gd`).
- Carburettor axes: `carb_float_level_mm` (`:250`, schema 0–20), `carb_pump_ml` (`:251`, schema
  0–2). Jets are sized from bore + lambda map, not fitted (doc 14, 2026-11-16).
- `fuel_capacity_l` (`:45`), `ecu_binary` (`:97`) — tank and ECU-flash axes, preset wiring.

---

## 6. Forced induction

Sources: `scripts/sim/engine_spec.gd:47–74`, `scripts/intake/engine_air.gd`,
`scripts/intake/turbo.gd`, `scripts/intake/turbine.gd`, `scripts/sim/engine_sim.gd:760–776`.

| Axis | Spec | UI | Schema | Preset observed | Default |
|---|---|---|---|---|---|
| max_boost_ratio (absolute) | `:47` | 1–3 | ≥1 | 1.25, 2.2, 2.4, 2.5, 3.0 | 1.0 |
| electric_compressor | `:48` | toggle | — | true (V3R) | false **ESTIMATE** |
| mechanical_blower | `:49` | toggle | — | true (H2R) | false |
| supercharger_type | `:198` | — | — | centrifugal (H2R) | none |
| supercharger_drive_ratio | `:199` | — | — | 9.2 (Kawasaki) | — |
| supercharger_rated_rpm | `:200` | — | — | 128,800 (H2R: 9.2 x 14,000) | 0 = boost follows the throttle |
| supercharger_lobes / blades / gear_teeth | `:202–204` | — | — | not in presets | — |
| compressor_map_id | `:55` | — | — | **"" in all 5 boosted presets** | "" |
| compressor_inertia_kgm2 | `:56` | — | — | 2e-5–8e-5 | — |
| compressor_battery_wh | `:51` | 0–500 | — | 0 / 40 | 40 **ESTIMATE** |
| compressor_power_w | `:52` | 0–10000 | ≥0 | 0 / 2000 / 10000 | 2000 **ESTIMATE** |
| compressor_charge_w | `:53` | 0–10000 | ≥0 | 0 / 1000 | 1000 **ESTIMATE** |
| boost_spool_time s | `:54` | 0.01–5 | — | 0.15, 0.3, 0.8 | 0.6 |
| wastegate_type | `:58` | — | — | internal ×4 | internal |
| wastegate_pressure_ratio | `:59` | — | — | 1.8, 2.5, 3.5 | — |
| turbine_a_r | `:57` | — | — | 0.55, 0.63, 0.82 | — |
| turbine_efficiency | `:60` | — | — | 0.7, 0.72, 0.75 | — |
| intercooler_effectiveness | `:73` | — | — | 0.65, 0.85 | 0 |
| intercooler_pressure_drop | `:74` | — | — | 0.025, 0.16 | 0 |
| compressor geometry (7 fields) | `:64–70` | — | — | **absent in all presets** | 0 |
| compressor_count | `:70` | — | — | not in presets | 1 |

**The five induction paths, and who actually uses them** (verified against `engine_air.gd:59–121`
and the preset dump):

1. **NA** — 19 presets, boost = 1.
2. **Legacy spool turbo** — `max_boost_ratio > 1`, no map, no geometry, not electric/blower:
   first-order lag toward `1 + (max_boost−1)·running·throttle` with `boost_spool_time`
   (`engine_air.gd:115–121`). **All four turbo car presets run this path** (M276 2.2, W17 3.0,
   Centodieci 2.5, M276 DE30LA 2.2). Wastegate fields are consumed by `turbo.gd` on the
   map/geometry paths; on the legacy path `max_boost_ratio` itself is the ceiling.
3. **Map turbo** — `compressor_map_id` loads `assets/compressor_maps/<id>.json`. Only
   `garrett_gtx3076r.json` ships. **No preset selects it**; exercised by
   `tests/unit/intake/compressor_map_test.gd` only.
4. **Geometry turbo** — Euler impeller work + slip factor (`turbo.gd:compressor_geometry`,
   doc 15 §6), enabled when all 7 geometry fields are given (`compressor_geometry_given`,
   `engine_spec.gd:576`). **No preset supplies them.**
5. **Electric compressor** — V3R: battery-energy and power-limited, speed-independent
   (`engine_air.gd:100–109`). **Mechanical blower** — H2R: centrifugal, geared 9.2 : 1 to the
   crank; boost follows impeller speed (`EngineAir.blower_pressure_ratio`, doc 15 §15).

Turbine backpressure applies to every turbo path: `engine_sim.gd:_update_turbine` computes
turbine PR from compressor power per kg of exhaust (`Turbine.pressure_ratio`), added to exhaust
backpressure. Intercooler: `charge_temp` pulled toward ambient by effectiveness, boost penalized
by pressure drop (`engine_air.gd:143–145`).

**Validation status:** component-level compressor-map validation is in scope and tested.
**Whole-vehicle turbo validation is BLOCKED on reference data — no turbo dyno curves exist in
`assets/dyno/`.** No boosted preset may be called "validated" until such references exist.

---

## 7. Exhaust

| Axis | Spec | UI | Schema | Preset observed | Default |
|---|---|---|---|---|---|
| header | `:91` | option | — | stock, 4-1, 4-2-1, turbo, twin_turbo, expansion | 4-2-1 |
| header_primary_mm | `:92` | — | — | 24–52 | 0 → generic 32 mm **ESTIMATE** |
| muffler_style | `:93` | — | — | preset wiring | — |
| catalytic_converter | `:94` | — | — | preset wiring | — |
| exhaust_ir_path | `:98` | — | — | per-preset IR | — |

- The spec comment at `:91` says "stock | 4-1 | 4-2-1" but presets also use **turbo, twin_turbo,
  expansion** — the comment is stale; consumption is at `exhaust_layout.gd:99–100`
  (`4-2-1` gets secondary pairs when n ≥ 3; anything but `stock` gets long primaries) and the
  sim cache key (`engine_sim.gd:1079`).
- The 1D method-of-characteristics pipe solver (`scripts/exhaust/exhaust_gas.gd`, native twin
  `exhaust_native.cpp`) **is the audio source** — one solver, two outputs (charter coupled
  domain). Expansion chambers serve the two two-strokes.

---

## 8. ECU and operating limits

| Axis | Spec | UI | Schema | Preset observed | Default |
|---|---|---|---|---|---|
| redline_rpm | `:121` | 2000–25000 step 50 | 2000–**20000 (stale)** | 5000–17000 | 10600 |
| idle_target_rpm | `:122` | 400–6000 | 400–**4000 (stale)** | 700–5000 | 1200 |
| ignition_offset_deg | `:263` | −10–10 | −10–10 | 0 (all) | 0 |
| power_mode | `:164` | — | — | F ×4 | F (F/M/L) |
| limiter_spark_cut | `:152` | — | — | preset wiring | — |
| decel_cut | `:150` | — | — | preset wiring | — |
| overrun_pop | `:153` | — | — | preset wiring | — |
| quickshifter (+cut/blip/flat-shift fields) | `:145, 151, 154–162` | QS sens 0.1–1, cut 20–100 ms, blip 20–200 ms / 0.1–0.5 | min_rpm ≥0 | true ×4 of 10 | false |
| launch_control / launch_rpm / throttle / speed | `:146, 166–169` | — | — | true ×2 of 6 | false |
| has_abs / abs_* | `:147, 207, 210–213` | — | — | preset wiring | — |
| has_traction_control / traction_control_enabled | `:148, 215` | — | — | preset wiring | — |
| speed_limit_enabled / kmh | `:171–172` | 50–400 | **100**–400 (stale) | preset wiring | false / 300 |
| ecu_binary | `:97` | — | — | preset wiring | "" |

**Drift:** the W17 preset idles at 5000 rpm — above the schema's 4000 cap and inside the UI's
6000 cap. Since the schema is not enforced (§0), nothing rejects it. S4 must pick one authority
(recommendation: UI ranges are the live envelope; schema.json gets reconciled or retired).

---

## 9. Mechanics, friction and thermal

| Axis | Spec | UI | Preset observed | Default |
|---|---|---|---|---|
| piston_kg | `:335` | — | 0.09–0.38 | 0.09 **ESTIMATE** |
| rod_kg | `:336` | — | 0.18–0.55 | 0.20 **ESTIMATE** |
| rod_big_fraction | `:337` | — | preset wiring | 0.4 **ESTIMATE** |
| balancer_kg | `:338` | — | preset wiring | 0.2 **ESTIMATE** |
| flywheel_kg | `:124` | 0.1–50 | 1.2–10 | 2.5 **ESTIMATE** |
| flywheel_radius_mm | `:265` | 10–300 | preset wiring | 75 **ESTIMATE** |
| flywheel_width/rim/holes/hole/bore | `:125–129` | 5–120 / 5–20 / 3–8 / 10–28 / 5–30 | preset wiring | 35/10/5/24/16 |
| crank_friction_nm | `:123` | — | preset wiring | spec default |
| gearbox_input_inertia_kgm2 | `:131` | — | preset wiring | 0.002 **ESTIMATE** |
| gearbox_input_drag_nm | `:132` | — | preset wiring | 0.02 **ESTIMATE** |
| wall_heat_scale | `:256` | — | absent in all presets | 1.0 (calibration axis, §4) |
| ambient_pressure_pa / temp_k / relative_humidity | `:300–302` | — | not in presets | std atmosphere |
| oil_temp_c / coolant_temp_c / operating temps | `:304–307` | — | preset wiring | spec defaults |
| oil thermal network (8 fields) | `:310–322` | — | preset wiring | enabled when all finite & positive (`oil_thermal_enabled`) |
| wall/coolant thermal network (4 fields) | `:324–327` | — | preset wiring | enabled when all finite & positive (`thermal_balance_enabled`) |
| starter_torque_nm | `:303` | — | not in presets | 0 → 20 N·m per 150 cc **ESTIMATE** |
| dry_clutch / slipper_clutch / slipper_ramp | `:205, 296–297` | — | preset wiring | — |
| knock_frequency_hz | `:206` | — | preset wiring | spec default |

Reciprocating mass feeds `reciprocating_kg()` used by both cylinder kernels; the defaults are
small-single estimates and every preset that publishes masses overrides them (21 presets carry
piston/rod masses).

---

## 10. Drivetrain and vehicle (whole-vehicle loop)

Same integration step as the engine (charter coupled domain). Sources: `engine_spec.gd:7–46,
84, 130–136, 189–195, 287–289, 329–333`; `scripts/drivetrain/`, `scripts/sim/engine_sim.gd`.

- **Gearing:** `primary_ratio`, `gear_ratios[]` or tooth-count pairs
  (`gearbox_main_tooth_counts`/`gearbox_counter_tooth_counts`), `final_drive`,
  `final_drive_style` (chain/belt, visual), `transmission_type`, `gearbox_housing`.
- **Clutch:** `clutch_capacity_nm`, `dry_clutch`, `slipper_clutch`, `slipper_ramp`.
- **Wheels/tyres:** `wheel_radius_m`, front/rear radius, tire width/aspect/rim,
  `wheel_inertia_kgm2`, `tyre_kg` (8 **ESTIMATE**), `rim_kg` (8 **ESTIMATE**).
  Pacejka MF 6.2 pure-Fx path behind `physics/pacejka_enabled` (docs 17; PDX1=1.05,
  PKX1=25.0212 derived from κ_peak=0.12, task `t_0707bf3e`).
- **Vehicle:** `vehicle_kg` (215 **ESTIMATE**), `rider_kg`, `vehicle_mass_includes_rider`,
  `drag_area_m2`, wheelbase/track/dimensions, `engine_position` (front/mid/rear),
  `engine_offset_mm` (schema 0–3000), `drive_wheels`, `differential_type` (open/locked only —
  LSD rejected by `_first_problem`), `rear_load_share` + `cg_height_m` (driven-axle load transfer,
  `driven_axle_given`).
- **Accessories:** `alternator_drive_ratio/poles`, `starter_reduction/segments`,
  `primary_crank_teeth`, `gearbox_input_teeth`, `rear_sprocket_teeth`, `turbo_blade_count`,
  `compressor_blade_count` (audio/visual tooth-passing axes).
- **Dyno automation axes** (`:329–333`): `dyno_shift_fraction/style`, `dyno_rider_skill`,
  `dyno_plateau_rpm/after` — harness parameters, owned by @builder's automation, listed for
  completeness.

---

## 11. Audio axes

`engine_spec.gd:174–186`, mirrored in `panel_schema.gd` and schema `snd_*`:
8 layer gains 0–2 (valvetrain, mechanical, gear whine, driveline, turbo, knock, rasp, intake),
mic distances 0–3 m (exhaust, engine), IR mix 0–1, tone trims ±12 dB (low/high).
IR assets in `assets/ir/`; the exhaust IR renders come from the same 1D solver (§7).
Audio gate (WAV + spectrogram, no clipping, no DC, deterministic) applies per IR per render.

---

## 12. Numerics — solver operating envelope

Declared steps (all read from code this pass):

| Quantity | Value | Source |
|---|---|---|
| vehicle physics step | 1/1200 s default; menu Fast 1/1200 → Ludicrous 1/28800 | `engine_sim.gd:25` |
| 4S cylinder integration | 10° crank | `cylinder.gd:31` (`STEP_DEG`) |
| 2S cylinder integration | 5° crank | `two_stroke_cylinder.gd:24` |
| port-flow substep cap | 2.5e-4 s | `cylinder.gd:58` (`MAX_FLOW_DT`), applied at `engine_sim.gd:674` |

Computed corners [D]:
- 10° at 17000 rpm (ZX-25R redline) = **98.0 µs/step**; at the UI-max 25000 rpm = 66.7 µs.
- 5° at 12000 rpm (2S max redline) = 69.4 µs.
- Mean piston speed, shipped presets: max **27.16 m/s** (V3R, 67.9 mm × 12000 rpm); the field
  spans 11.92–27.16 m/s. UI corner (150 mm stroke × 25000 rpm) = **125 m/s** — far beyond any
  production engine (~25 m/s limit). **No piston-speed guard exists**; the model will run that
  corner. S4 should decide whether to clamp or warn; this envelope does not silently endorse it.
- Displacement corners 14.1 cc / 42.4 L (§1) are likewise unguarded and untested.

Numerics gate (charter): energy conserved in a closed cylinder, mass conserved across
intake/exhaust, no silent blowups — harnesses in `tests/unit/engine/`
(`closed_cylinder_energy_test.gd` etc.). Step-size justification above is the declared basis.

---

## 13. Estimate audit — `scripts/model/engine/engine_model.gd` (task requirement)

Grep `estimate|Estimate|ESTIMATE` → **40 matching lines** (re-grepped 2026-11-21 after R4,
`t_77ec4bec`; 35 at writing). All accounted for: 6 constants + 16 dictionary keys + 1 per-preset
override + 12 comment-only sites + the dictionary header comment (line 32) + 4 continuation lines
of the R4 closer-block rationale (lines 70, 74, 77, 82). Classification verified by
reading each site: `engine_model.gd` is the scene builder; the thermodynamic loop reads
`EngineSpec`, not these constants. **Every item below is UNVERIFIED; none feeds the physics
loop** — they shape drawn geometry and the desmo linkage animation. The one computed number is
marked.

**Constants (lines 13–21):**

| Line | Constant | Value | Status |
|---|---|---|---|
| 13 | PISTON_CROWN | 0.30 bores | ESTIMATE, visual |
| 14 | PISTON_SKIRT | 0.32 bores | ESTIMATE, visual |
| 15 | HEAD_HEIGHT | 0.45 bores | ESTIMATE, visual |
| 16 | HEAD_RADIUS | 0.62 bores | ESTIMATE, visual |
| 20 | CAM_BASE | 0.12 (12 mm base circle) | ESTIMATE, visual — physics cam lives in `cam_profile.gd`/`cylinder.gd`, not here |
| 21 | LOBE_WIDTH | 0.08 | ESTIMATE, visual |

**DESMO architecture dictionary (lines 32–88)** — Ducati desmodromic layout, free sources only,
labelled ESTIMATE in-file; only the architecture (finger opener + fork closer) is sourced.
Rows marked **R4** are re-estimates from `t_77ec4bec` (OPTION A, 2026-11-21): gated green on the
permanent accuracy assertions at the sourced 12.4/10.8 mm lift, but **pending Yves/steve
ratification** of the pad-line move and the per-port collar. Still ESTIMATE, not sourced. If
ratification reverts `closer_pad_lat` to 0.20, the closing-locus assertion redds (3.39 mm thinned
section vs the 5.246 mm floor) and these rows must be re-synced.

| Line | Key | Value | Note |
|---|---|---|---|
| 40 | cam_base | 0.16 | brief 2.2, 15–17 mm mid; CAM_BASE 0.12 rejected |
| 41 | lobe_width | 0.12 | brief 2.2, 10–14 mm mid |
| 42 | pivot_cam | 0.20 | ESTIMATE a; t_2745327e could not upgrade |
| 43 | pivot_valve | 0.34 | ESTIMATE b; **ratio 1.70 is COMPUTED** from a/b |
| 46 | exhaust_angle_deg | 10.5 | 10–11° range, only intake side announced |
| 50 | cam_base (desmo) | 0.16 | opener ratio ~1 |
| 51 | lobe_width (desmo) | 0.10 | two lobes per valve on one shaft |
| 52 | pivot_cam (desmo) | 0.20 | "almost directly above the valve stem" [C1] |
| 54 | closer_base | 0.26 | "large-diameter closing cam lobes" [14] |
| 55 | closer_pad_lat | **0.24** | **R4** (was 0.20): pad line 22→26 mm off the stem axis on the SAME Ø52 base circle (pad depth 10 mm below the axis, not 16.6 — `sqrt(26²−20²)`; the in-file comment's "16.1" is a typo, flagged to builder). Nothing grows. Restores pad arm 2→6 mm, lever ratio 7.75→2.58 (pre-R4 tree: 3.38), so the closing locus keeps its thinned section (9.813 mm IN / 8.834 mm EX vs floors 5.246 / 4.655). Ratification pending |
| 64 | closer_hook | 0.045 | bearing 4.5 mm outboard [C1][C2] |
| 65 | closer_pivot | **0.200** | **R4** (was 0.180): rigid class-1 arc reach 12.353→14.346 mm of lift (old value saturated under the sourced 12.4 mm intake peak); pin lateral swing 11.15→9.754 mm IN / 9.44→8.544 mm EX |
| 71 | closer_roller | 0.012 | hardened pin in fork |
| 72 | closer_collar_ratio | **0.95** | **R4**: REPLACES `closer_collar` 0.080 (flat Ø16, fitted at the placeholder 6.0/5.0 mm lift). Collar now sized per PORT: 0.95 × that port's retainer disc (`retainer_r = max(0.34·d_head, 1.3·r_guide)`) → Ø21.96 mm IN / Ø17.77 mm EX. The permanent collar<retainer check caps it: the EX retainer is only Ø18.7 mm, so no single absolute collar clears the 12.4 mm intake swing and stays the smaller fitting. Ratification pending |
| 78 | closer_collar_h | 0.020 | 2 mm shoulder [C1][C2] |
| 79 | closer_arm_drop | **0.032** | **R4** re-sweep (was 0.016): the widened collar band makes the old 1.6 mm drop interpenetrate (−0.8844 mm exact SDF); 2.4 → −0.2982, 2.8 → −0.0027, 3.2 → +0.2929 mm — first value with real margin, 0 inside samples over all 16 valves 0–720°. Pin and tracking law untouched |

**Per-preset visual override (line 89):** `honda_cbr250rr.bucket_radius = 0.10` — Ø~20 mm
ESTIMATE (brief 5, MC22 analogy; lines 90–91 repeat it for `_2020` / `_sp_qs`).

**Comment-only estimates (no constant):** lines 457 (casting contour), 478 (seam/bolt heads),
516 (support webs), 590 (gearbox wall/gap), 920 (corner size from bore), 992 (liquid-cooled
jackets), 1021 (rocker cover), 1557 (hairpin torsion spring — every dimension ESTIMATE),
1591 (per-port collar sizing, new in R4), 1622 (closer arm layout), 1779 (common DOHC drive
placeholder), 1826 (chain guides).

**Verdict:** all 40 matching lines are visual/animation estimates. They are flagged UNVERIFIED as
required; they cannot move a dyno number. Upgrading them needs measured factory geometry (desmo
briefs 2.2/5, C1/C2), which is a data request, not a modelling fix. The four R4 closer re-estimates
are the one case of estimates re-fitted to make permanent *geometry* assertions pass at the sourced
lift: annulus rim margins +1.228 mm IN / +0.339 mm EX, reach 14.346 mm, arm-vs-collar worst
clearance +0.2934 mm, tangency 68 checks at 0.00004 mm (`reports/valvetrain_review/r4/r4_final_verify.log`,
index `EVIDENCE.md`). Re-gated on the current tree for this sync: engine/valvetrain **0 of 3**
(accuracy + generic + motion, TEST_JOBS=1, 2026-11-21 17:40); R4's serial full sweep was 19 of 274
vs the 20-of-274 baseline, only delta `valvetrain_accuracy` red→green, zero new reds; headless
smoke rc=0. No assertion was weakened.

---

## 14. Estimate audit — `scripts/sim/engine_spec.gd` defaults (physics fallbacks)

Grep → **30 matches**. Unlike §13 these **do feed physics** whenever a preset omits the key.
Each is a documented fallback, overridden by sourced preset values where they exist.

| Group | Fields (line) | Default | Note |
|---|---|---|---|
| Electric compressor | `:48, 51–53` | 40 Wh / 2000 W / 1000 W | estimated; V3R preset overrides power to 10000 W |
| Intercooler drop model | `:72` comment | — | constant-drop simplification; real drop grows with flow² |
| Throttle | `:76, 82` | bore 30 mm, body 40 mm | fallback estimates; override only with a source |
| Exhaust primary | `:92` | 0 → 32 mm tube | per-bike values sourced or similar-bike estimates |
| Inertia | `:124, 131–132` | flywheel 2.5 kg, input 0.002 kg·m², drag 0.02 N·m | CBR150R estimates |
| Breathing defaults | `:238, 252, 257–259` | valve 20 mm, runner 0.25 m, Cd 0.7, throat 981.7 mm², K 1.5 | small-single estimates; shaped port K ~0.5–1.0 |
| Calibration | `:256` | wall_heat_scale 1.0 | keeps generic wall-heat estimate (§4 flag) |
| Flywheel radius | `:265` | 75 mm | not published; idle-hold sizing |
| Vehicle masses | `:287–289` | 215 / 8 / 8 kg | bike+rider, tyres, rims — estimates |
| Slant | `:291` | 20° | not from a manual |
| Starter | `:303` | 0 → 20 N·m per 150 cc | estimate |
| Reciprocating | `:335–338, 340` | piston 0.09, rod 0.20, big-end 0.4, balancer 0.2 kg, radius 0.02 m | estimates; 21 presets override piston/rod |
| Carb jets | `:249` comment | — | sized from bore + lambda map; estimates unless preset says otherwise |

The header comment at `:188` states the policy: *"Defaults are documented estimates. A preset
overrides them where a service manual or measured part gives the value."* This envelope adopts
that policy unchanged.

---

## 15. Known gaps, drift and dead keys (flagged, not fixed — S2 is write-only)

1. **schema.json is stale and unenforced.** Layout enum lacks `W` (Centodieci would fail a real
   validator); redline cap 20000 < UI 25000; idle cap 4000 < W17 preset 5000; speed-limit floor
   100 > UI 50. No runtime validation exists (`presets.gd:6` comment only). S4 must reconcile.
2. **`split_pin_v6` dead key** in two V6 presets (§1).
3. **`valves_per_cylinder` not in the flow model** — 2+2 curtain hard-coded (§3).
4. **No preset uses the map or geometry turbo paths** — all four turbo cars run the legacy spool
   lag; the Garrett map is test-only (§6). Whole-vehicle turbo validation blocked on reference
   data (no turbo curves in `assets/dyno/`).
5. **Dyno gate status (doc 14, 2026-11-15/16):** mean absolute errors 15.8 / 5.5 / 13.2 / 24.2 /
   23.4% for CBR250RR 2020 / SP QS / Ninja 300 / CBR1000RR-R SP / R1M — only SP QS inside the
   old 5% mean threshold; the charter gate is <2% on five metrics, so **no row is green yet**.
   The port model explains at most 12 hp of the RR-R's 76 hp gap; wave tuning is absent from the
   dyno path. Envelope approval does not change this.
6. **Unguarded physical corners:** 125 m/s mean piston speed and 42.4 L displacement are reachable
   from the UI (§12). No clamp, no warning.
7. **2S CR semantics** differ from 4S (trapped vs geometric, §2).
8. **`header` spec comment stale** (§7); `flat_fraction` legacy-unused (§3).
9. **Two-stroke native parity** harness exists (`two_stroke_native_test.gd`); not re-run in this
   pass — status per doc 14 and the latest test run, not claimed here.

---

## 16. What Yves is approving

> **APPROVAL RECORD (2026-11-22).** Yves Caesario approved the section 16 decisions in full,
> direct confirmation to the leader in chat: "envelope approved (the section 16 decisions in
> 19_engine_envelope.md)". Recorded by @steve the same day. The S4 approval gate is satisfied.
> Arc sequencing ratified in the same exchange: arc B (`t_56abb0ae`) first, then re-measure,
> then arc A (`t_b4665b87`).

By approving this envelope before S4:

1. The axis inventory (§1–11) is the complete supported input space of `EngineSpec` as shipped —
   257 exported fields, grouped, each with its source file.
2. The **UI ranges are the live editable envelope**; schema.json is advisory until reconciled
   (§15.1).
3. Every ESTIMATE constant in `engine_model.gd` (§13, 40/40 matching lines accounted for) is
   accepted as **unverified visual geometry** — including the four R4 closer re-estimates, whose
   ratification rides on `t_77ec4bec` — and every `engine_spec.gd` fallback estimate (§14) as
   **unverified physics default**, overridden by sourced preset data where present.
4. The flagged gaps (§15) are logged as modelling/data gaps — none is silently fixed by S4, and
   no preset is "validated" by this document.
5. The two calibration axes (`ve_scale`, `wall_heat_scale`) are the only sanctioned curve-bending
   knobs; S4 may not add per-bike multipliers.

---

## Sources read for this document (2026-11-21)

`scripts/sim/engine_spec.gd` (full field list + helpers) · `scripts/model/engine/engine_model.gd`
(estimate audit) · `scripts/model/engine/cam_profile.gd` · `scripts/engine/cylinder.gd`
(lobe/flow/step constants) · `scripts/engine/two_stroke_cylinder.gd` (port conventions) ·
`scripts/engine/firing_orders.gd` (full) · `scripts/intake/engine_air.gd`, `turbo.gd`,
`turbine.gd` (boost paths) · `scripts/sim/engine_sim.gd` (steps, turbine, cache key) ·
`scripts/fuel/fuel.gd` (KINDS) · `scripts/ui/panel/panel_schema.gd` (full) ·
`scripts/presets/schema.json`, `presets.gd` · `assets/engines/*.json` (25, programmatic
extraction) · `assets/compressor_maps/`, `assets/dyno/` (listings) ·
`docs/engine_physics/14_what_is_still_unverified.md`, `README.md`.
Extraction scripts and raw dumps: kanban workspace `t_7aec7509`
(`extract_envelope.py`, `aggregate_axes.py`, `preset_axes.txt`, `axes_agg.txt`,
`ui_ranges.txt`, `schema_ranges.txt`, `model_estimates.txt`, `spec_estimates.txt`,
`spec_fields.txt`).
