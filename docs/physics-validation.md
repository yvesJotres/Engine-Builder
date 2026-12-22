# Physics Validation Inventory

**Purpose.** When the simulation produces wrong numbers we must rule out whole components. That works only if each scientific formula is pinned by a test against a value from **outside the code**: a closed form, a textbook or paper table/figure, or a hand calculation, with the reference cited. This file is the inventory of what exists today and the gaps, ranked by how much they matter for dyno accuracy and realism.

**Scope.** Every physics module in:
- `gdextension/src/*.cpp` (C++ native: cylinder kernel, ECU, intake, exhaust)
- `scripts/engine/*.gd` (GDScript: cylinder, two-stroke, firing orders)
- `scripts/sim/*.gd` (GDScript: engine_sim, gas_properties, wheel, abs_controller)
- `scripts/ecu/*.gd` (GDScript: ECU with launch, quickshift, overrun)

Config/serde, UI, and unit-conversion helpers are skipped.

**Legend**

- ✅ **external** — a test asserts a value that does not come from running the code: closed form, published table, figure read from paper, or hand evaluation of the cited formula. Tags: `[hand]` hand evaluation of cited formula (checks implementation, not that formula is the right model), `[closed]` exact closed form or limit, `[table]` published table, `[fig]` value read from published figure (tolerance = reading error), `[meas]` published measurement, `[ind]` independent implementation (other language).
- 🟡 **self-consistent only** — tests exist but check conservation, symmetry, monotonicity, "stays finite", loose plausibility bands, or compare code with itself.
- ❌ **untested** — nothing found that exercises the model's numbers.

**Reading depth.** I read the bodies of the tests that carry the physics (all of `gas_properties`, `cylinder_kernel`, `ecu_model`, `engine_sim` headers). For scenario/integration tests (`tests/integration/*`, `tests/unit/*`) I judged from name and leading comment only; they are robustness tests and none counted as ✅ unless they assert an external value.

**Status note (2026-11-12).** This inventory was four rows out of date: gas properties, the C++/GDScript parity gate, ABS hysteresis and Chen–Flynn all have tests that assert values from outside the code, and all four pass. They are marked ✅ below with the file that carries them. Two tests are knowingly red and both are code problems, not stale gates: `two_stroke_native_test` (the native kernel has not been ported to the five GDScript two-stroke fixes) and `shift_behavior_test` (`gearbox_load` alternates sign per firing pulse). Tracked in [AGENT_SYNC.md](AGENT_SYNC.md).

**Run them:** `run_test.bat --physics` (or any `TEST_FILTER` prefix, e.g. `run_test.bat engine/woschni`).

---

## 1. Gas Properties (Temperature-Dependent cp, cv, u, h)

| Model | Source in Code | Test | Reference Value | Status |
|-------|----------------|------|-----------------|--------|
| cp_air(T) 29-point table 300–3000 K | `scripts/sim/gas_properties.gd:18` `gdextension/src/cylinder_kernel.cpp:25` | ✅ `tests/unit/engine/gas_properties_test.gd` | Keenan & Kaye / Cengel *Thermodynamics* Appendix tables | ✅ `[table]` |
| cp_burnt(T) 29-point table | `gas_properties.gd:21` `cylinder_kernel.cpp:28` | ✅ `gas_properties_test.gd` | Stoich hydrocarbon flame products (same sources) | ✅ `[table]` |
| u(burnt, T) = ∫cv dT (trapezoid) | `gas_properties.gd:74` `cylinder_kernel.cpp:108` | ✅ `gas_properties_test.gd` — u(1000 K) against the trapezoid of the table | Integral of cv; u(300K)=0 by construction | ✅ `[closed]` |
| h(burnt, T) = u + R·T | `gas_properties.gd:90` `cylinder_kernel.cpp:125` | ✅ `gas_properties_test.gd` | R = 287.05 J/(kg·K) | ✅ `[closed]` |
| temp_from_u(burnt, energy) Newton 5-iter | `gas_properties.gd:95` `cylinder_kernel.cpp:130` | ✅ `gas_properties_test.gd` — round trip error printed, gate is exact | Inverse of u(T); monotonic, 200–4000 K clamp | ✅ `[closed]` |
| C++/GDScript parity (1e-9) | `cylinder_kernel.cpp:19` | ✅ `tests/unit/engine/cylinder_native_test.gd` — single-step gate at 1e-9, 600-frame run on 3 presets | Both implementations must agree to 1e-9 | ✅ `[ind]` |

**Done — all six closed.** `tests/unit/engine/gas_properties_test.gd` (table points, u as the trapezoid, exact u↔T round trip) and `tests/unit/engine/cylinder_native_test.gd` (1e-9 single-step parity plus a 600-frame run on three presets).

---

## 2. Cylinder Thermodynamics (Four-Stroke)

| Model | Source in Code | Test | Reference Value | Status |
|-------|----------------|------|-----------------|--------|
| Volume vs crank angle (slider-crank) | `scripts/engine/cylinder.gd:236` | ✅ `tests/unit/engine/cylinder_geometry_test.gd` — V(0)=Vc, V(180)=Vc+Vd, V(90) exact, symmetry about TDC, monotone | V(θ) = V_c + ½V_s[1-cosθ + (1-√(1-λ²sin²θ))/λ] λ=r/L | ✅ `[closed]` |
| Valve curtain area vs lift (Heywood) | `cylinder.gd:310` `_intake_area:367` | ✅ `tests/unit/engine/valve_curtain_test.gd` — 2·π·d·L below the cap, 2·(π/4)·d² at it, linear in lift, one opening per cycle | A = π·d_valve·lift per valve, capped at the valve head area. The Cd-vs-L/D shape is still gap 4 | ✅ `[closed]` geometry |
| Orifice mass flow (Heywood App C) | `cylinder.gd:318` `cylinder_kernel.cpp:180` | ✅ `tests/unit/engine/orifice_flow_test.gd` — choked, subsonic, continuity at 0.5283, sign symmetry, linearity | Choked: ṁ = Cd·A·p0·√(γ/R/T0)·(2/(γ+1))^((γ+1)/(2(γ-1))) | ✅ `[closed]` |
| Wiebe burn fraction | `cylinder.gd:813` `cylinder_kernel.cpp:580` | ✅ `cylinder_geometry_test.gd` — x(0)=0, x(Δθ)=1-e^-a=0.999, fraction-of-window scaling, monotone and bounded | x_b = 1-exp(-a·((θ-θ0)/Δθ)^(m+1)); a=6.908, m=2 | ✅ `[closed]` |
| **Heat transfer: Woschni (1967) SAE 670931** | `cylinder.gd:600` `cylinder_kernel.cpp:540` | ✅ `tests/unit/engine/woschni_validation_test.gd` (hand calc at motored / fired / gas-exchange points) + `woschni_test.gd` (conservation) | h = 3.26·B⁻⁰·²·p⁰·⁸·T⁻⁰·⁵⁵·w⁰·⁸; w = C1·v_p + C2·(V_d·T_r·(p-p_m))/p_r·V_r | ✅ `[hand]` |
| **Heat transfer: Annand (1963)** | `cylinder_kernel.cpp:550` (optional) | ❌ none | h = a·Re^b·Pr^c; a=0.52, b=0.7, c=0.33 (Annand) | ❌ |
| **Wall heat scale** | `cylinder.gd:640` `engine_sim.gd:80` | ❌ none | Global multiplier `wall_heat_scale` (default 1.0) | ❌ |
| **Endpoint energy solve: Newton 4-iter on m·u(T) - source + ½(p_old + mRT/V)·dV = 0** | `cylinder.gd:680` `cylinder_kernel.cpp:760` | ❌ none | Exact for any u(T); replaces linearized cv·T solve | ❌ |
| **Residual gas mixing by energy (u)** | `cylinder.gd:765` `cylinder_kernel.cpp:436` | ❌ none | u_mix = (m_air·u_air + m_res·u_res)/m_total; T from u | ❌ |
| Compression ratio: geometric | `cylinder.gd:221` | ✅ `tests/unit/engine/cylinder_geometry_test.gd` — equals what setup was handed, and (clearance+swept)/clearance | (V_s + V_c)/V_c | ✅ `[closed]` |
| Compression ratio: effective (IVC) | `cylinder.gd:231` | ✅ `cylinder_geometry_test.gd` — falls back to geometric before IVC, then V_ivc/V_tdc, below geometric | V_IVC / V_TDC | ✅ `[closed]` |

**Key references:** Heywood Ch.6 (valve flow), Ch.9 (combustion), Ch.12 (heat transfer); Woschni SAE 670931; Qasemian 2020 (IOP) for Woschni constants per phase.

**How accurate can heat transfer be?** The paper itself is in `docs/papers/` (Qasemian and Rezaei 2020, §3.1). Against a measured HCCI pressure trace it reports the original Woschni correlation is worst in expansion: "The error is more evident in expansion stroke, which has an average of 13 percent." The authors then re-fit the constants for that engine with a genetic algorithm, which is to say the published triple is engine-dependent at the ±10 % level. Nothing in this repo pins the correlation tighter than that, and it is the reason the CBR250RR power gate sits 5 % high (see [AGENT_SYNC.md](AGENT_SYNC.md)): the gap is inside the model's own quoted accuracy, not a bug to be tuned away by scaling `wall_heat_scale`.

---

## 3. Two-Stroke Cylinder

| Model | Source in Code | Test | Reference Value | Status |
|-------|----------------|------|-----------------|--------|
| Port timing (transfer, exhaust, intake) | `scripts/engine/two_stroke_cylinder.gd:180` | ❌ none | Geometric angles from spec | ❌ |
| Reed valve flow | `two_stroke_cylinder.gd` | ✅ `two_stroke_state_test.gd` — matches Cd·A·sqrt(2Δp/ρ)·ρ·dt to 1e-9; nothing when the port is below crankcase pressure | Heywood App C orifice | ✅ `[closed]` |
| Scavenging (perfect mixing / perfect displacement) | `two_stroke_cylinder.gd:280` | ❌ none | Blair *Two-Stroke Engine* Ch.3 | ❌ |
| Residual capture at transfer close | `two_stroke_cylinder.gd` | ✅ `two_stroke_state_test.gd` — residual read at the OPENING edge, fresh charge counted across the window, fraction a real fraction | mass at transfer opening | ✅ `[closed]` |
| **Burn duration vs RPM** | `two_stroke_cylinder.gd` | ✅ `two_stroke_state_test.gd` — 35 deg at rest, 44 at 6000, linear in rpm | burn_deg = BURN_DEG_BASE + BURN_DEG_PER_RPM·RPM | ✅ `[closed]` |
| **Crank radius inertia torque** | `two_stroke_cylinder.gd` | ✅ `two_stroke_state_test.gd` — recip_kg moves the returned work (18.496 vs 18.534 J), so the term is live; it was multiplying a member stuck at 0 | crank_r = stroke·0.5 (was 0 — bug fixed) | ✅ `[closed]` |
| Exhaust port backfire | `two_stroke_cylinder.gd:270` | ❌ none | Unlit charge + hot port → auto-ignite | ❌ |

**Gap:** No two-stroke specific validation data in `tests/fixtures/`. What does exist is a parity gate: the native
kernel and the GDScript reference agree field for field over 540 comparisons (`tests/unit/engine/two_stroke_native_test.gd`,
`[ind]`), so the two-stroke is at least one model in two languages — not a model checked against measurements. The reed
valve is a hard switch on sign(intake_p − crankcase_pressure), so the two builds agree to ten significant digits for the
first revolution and then diverge to 1.3% on the fields the switch feeds; both trajectories stay self-consistent.

Three defects found and fixed while writing this section, each of which stopped the engine outright: the fuel charge was
zero on every cycle (residual re-read at the closing edge), the port events fired once and never again (`phi` compared
unwrapped), and the manifold was told the engine breathes nothing (`advance` returned an unassigned `fuel_consumed`),
which let a closed throttle feed full air. Start-up now holds ~2,300 rpm on the starter and idles at 600–1,100 rpm;
`tools/diagnostics/probe_two_stroke_start.gd` prints the trace, `probe_two_stroke_fuel.gd` the charge.

---

## 4. ECU (Idle, Launch, Quickshifter, Overrun)

| Model | Source in Code | Test | Reference Value | Status |
|-------|----------------|------|-----------------|--------|
| Idle PID (target_rpm, spark trim) | `scripts/ecu/ecu.gd:180` `gdextension/src/ecu_model.cpp:80` | 🟡 `tests/unit/ecu/idle_test.gd` (holds idle) | Heywood §12.5; typical Kp=0.1, Ki=0.05 deg/(rpm·s) | 🟡 |
| **Launch control: PI controller** | `ecu.gd:150` `ecu_model.cpp:115` | ❌ none | Kp=10, Ki=30 (rel rpm error), bias limit ±1.0, lock at clutch_engage≥0.98 | ❌ |
| Quickshifter upshift cut | `ecu.gd:120` `ecu_model.cpp:95` | 🟡 `tests/unit/drivetrain/quickshift_shift_test.gd` | Cut time from spec profile; min RPM gate | 🟡 |
| Quickshifter downshift blip | `ecu.gd:135` `ecu_model.cpp:100` | 🟡 `tests/unit/drivetrain/downshift_blip_test.gd` | Blip throttle profile vs gear | 🟡 |
| Overrun fuel cut (decel) | `ecu.gd:200` `ecu_model.cpp:75` | ❌ none | OVERRUN_CUT=2.2×idle, RESUME=1.25×idle | ❌ |
| Power modes (F/M/L) λ & timing | `ecu.gd:220` `ecu_model.cpp:85` | ❌ none | λ_mult: F=1.0, M=1.05, L=1.1; timing offset | ❌ |

**Key gap:** No launch PI validation against measured clutch slip / RPM trace.

---

## 5. Drivetrain & Vehicle

| Model | Source in Code | Test | Reference Value | Status |
|-------|----------------|------|-----------------|--------|
| Clutch capacity (slipper) | `engine_sim.gd:957` | ✅ `drivetrain_formulas_test.gd` — positive from geometry, spec override honoured | τ_max = f(gear_load) × slipper_ramp (0.5 on overrun) | ✅ `[hand]` |
| Clutch torque transfer (stiffness) | `engine_sim.gd:968` | ✅ `drivetrain_formulas_test.gd` — zero at match, saturates at capacity, sign follows slip, linear in slip when soft | τ = k·Δω·dt; k = CLUTCH_STIFFNESS | ✅ `[closed]` |
| Gearbox ratios + efficiency | `scripts/model/bike/gearbox_model.gd` | ❌ none | DRIVE_EFFICIENCY=0.93 (crank→wheel) | ❌ |
| **Wheel slip ratio** | `scripts/sim/wheel.gd:26` | ✅ `tests/unit/sim/drivetrain_formulas_test.gd` — rolling 0, locked -1, spin +1 clamped, crawl floor | s = (ω·r - v)/v; clamp -1..1; MIN_SPEED=0.5 m/s | ✅ `[closed]` |
| **Tire μ(slip) curve** | `wheel.gd:34` | ✅ `drivetrain_formulas_test.gd` — μ(0)=0, peak 1.05 at 0.12, decaying to the 0.75 asymptote, symmetric | Peak 1.05 at 0.12 slip; locked 0.75 (simple peak model) | ✅ `[hand]` |
| **Pacejka Magic Formula (MF 6.2), pure Fx** | `scripts/sim/wheel.gd` (`_pacejka_Fx`, `tyre_mu`; flag `physics/pacejka_enabled`) | ✅ `tests/unit/sim/pacejka_test.gd` — Fx(0.12)/Fz = 1.050000 (target 1.05 ±5 %), Fx(1.0)/Fz = 0.749898 (target 0.75 ±5 %), peak at κ = 0.1200 ±0.01, off-nominal μ bounded (PVX2 blow-up guard), flag-off bit-identical to legacy; independent Python MF agrees to 6 dp | Plan targets (`NATURAL_FEEL_PLAN.md` Task 1.1) checked as written; Pacejka 2012 Eq. 4.E1–4.E9; ruling set 2026-11-20: PDX1 = 1.05, PKX1 = 25.0212 (derived from κ_peak = 0.12), PVX2 = 0. Doc: `engine_physics/17_pacejka_tyre_model.md` | ✅ `[hand]` `[ind]` |
| **Driven-axle tyre routing (rear drive, same flag)** | `scripts/sim/driven_axle.gd` (`_tyre_force`; flag `physics/pacejka_enabled`) | ✅ `tests/unit/sim/driven_axle_pacejka_test.gd` — flag OFF bit-identical: 600-step traces of both differentials on split grip replayed with exact float equality (raw-float64 fixtures, pre-change capture); flag ON: force == signf(s)·tyre_mu(s)·(grip·load) at every slipping step, μ(0.12) = 1.061133 @500 N → 1.017645 @1500 N (load sensitivity live) | Same ruling MF 6.2 set as the braked wheels, no new coefficients; Fz = effective load (grip×load); stick cap stays `TYRE_MU_PEAK` under both flags (documented simplification). Doc: `engine_physics/17_pacejka_tyre_model.md` § Driven-axle routing | ✅ `[hand]` `[ind]` |
| **Dynamic load transfer** | `engine_sim.gd:1030` | ❌ none | ΔFz = ±m·a·h/L; h=0.62m, front_static=0.48 | ❌ |
| **ABS controller (hysteresis)** | `scripts/sim/abs_controller.gd` | ✅ `tests/unit/sim/abs_controller_test.gd` — apply slew, release faster than apply, cycles counted, lever handed back under the cutoff | Release at 1.15×target, reapply at 0.8×target; slew: release 60k, apply 12k N·m/s | ✅ `[hand]` (spec constants, not measured wheel data) |
| Brake torque (per wheel) | `engine_sim.gd:1040` | ❌ none | front: brake·brake_torque_nm; rear: ×0.35 share | ❌ |

**Pacejka gate record (2026-11-20, task t_0707bf3e, Yves's ruling).** Measured on the current tree with
`tests/unit/sim/pacejka_test.gd` (Fz = Fz0 = 1000 N): Fx(0.12)/Fz = **1.050000** vs target 1.05, tolerance **±5 %**
(band [0.9975, 1.1025]), delta −0.000 %; Fx(1.0)/Fz = **0.749898** vs target 0.75, tolerance **±5 %**
(band [0.7125, 0.7875]), delta −0.014 %; true peak μ = 1.050000 at κ = 0.1200 (location check ±0.01). Tolerances
are the plan's as written — none widened. Coefficients: PDX1 = 1.05 (documented target), PKX1 = 25.0212 (derived
from κ_peak = 0.12; the 18.5 floated earlier measured +5.10 % on the locked point and was rejected), PVX2 = 0
(defect fix). Regression: `run_test.bat --physics`, TEST_JOBS=1 serial, twice on the same tree — flag OFF baseline
117 ok / 12 fail, flag ON 117 ok / 12 fail, **failure sets identical** (`diff` empty), zero SCRIPT ERROR / TIMEOUT /
NO LOG in either run. The 12 are pre-existing and unrelated to the tyre path (5 engine incl. view/parts tests,
1 exhaust header_size, sim clutch_margin = missing `EngineSim.CLUTCH_SAFETY_FACTOR` parse error, sim golden_trace =
honda_cbr150r rpm/torque/fuel/intake_pa drift with no brake fields, 4 dyno reference-band failures). Dyno and golden
trace cannot see the flag by construction: `_brake_force` returns 0 with no brake input (`engine_sim.gd:1326-1327`),
wheel `advance()` is only called inside it (:1346-1347), the golden fixture has zero brake frames, and the driven
axle uses static `Wheel.mu`. Flag default **ON** as of this record; rollback = `physics/pacejka_enabled=false` in
project.godot, no code revert. Full derivation: `engine_physics/17_pacejka_tyre_model.md`. Post-sweep note: a
concurrent `engine_model.gd` refactor (`_build_follower` signature/call out of sync, :1214/:1377) subsequently broke
dependent tests with parse errors — flag-independent, not tyre-related; `pacejka_test` and `wheel_test` re-verified
PASS on that tree with the flag ON.

**Driven-axle routing gate record (2026-11-21, task t_9f33f769, Task 1.1 follow-up).** Closes the gap left by the
record above ("the driven axle uses static `Wheel.mu`"). `driven_axle.gd` `_tyre_force` now branches on
`physics/pacejka_enabled`: OFF = the legacy arithmetic verbatim; ON = the same `Wheel.tyre_mu` / `_pacejka_Fx` path
as the braked wheels, evaluated at Fz = grip×load (the axle's already-computed effective load), same ruling
coefficients, no new constants. The stick/slip cap deliberately stays `Wheel.TYRE_MU_PEAK` under both flags
(documented simplification: at Fz0 it coincides with the MF peak; off-nominal it differs by the load sensitivity).
Measured: flag OFF **bit-identical** — 600-step traces of the open and locked differentials on split grip
(4000 N vs 800 N effective), captured on the untouched tree pre-change and replayed with exact float equality
(stuck hold, spin-up, spin-down through zero into engine braking, weak-side re-stick, post-re-stick hold). Trace
fixtures are raw float64 bytes (base64): GDScript decimal-literal parsing measured 1-ulp lossy
(`102.03211486205527` → neighbour double), so decimal fixtures cannot prove bit-identity; the capture probe was
verified deterministic across processes. Flag ON — force == signf(s)·tyre_mu(s)·(grip·load) **exactly at every
slipping step** of both differentials (slip sampled pre-step as `advance()` evaluates it), plus grid equality,
odd-in-slip, zero-load guard and live-toggle checks; drive-tyre μ(0.12) = **1.061133** at 500 N, **1.017645** at
1500 N (MF load sensitivity live, matches `pacejka_test` off-nominal values). TDD: the test was RED before the edit
(8 flag-on failures, flag-off checks already green) and GREEN after. Regression: `run_test.bat --physics`,
TEST_JOBS=1 serial, A/B on the same tree — flag OFF (via temporary `override.cfg`, removed afterwards) **119 ok /
12 fail**, flag ON **118 ok / 13 fail**. Sweep A's 12 are **exactly the pre-existing set** listed above; the sim-group
failure set is identical in A and B (`clutch_margin`, `golden_trace`). B's +1
(`unit/engine/crank_valve_connections_test.gd`) is transient builder-refactor state, not flag-dependent and not
tyre-related: the test has no tyre/driven-axle references, its file was edited 00:19:32 between the two sweeps'
engine groups, and it passes standalone with the flag ON after that edit. Zero SCRIPT ERROR / TIMEOUT / NO LOG in
either sweep. Flag default ON verified restored after the override removal. Test:
`tests/unit/sim/driven_axle_pacejka_test.gd`; derivation: `engine_physics/17_pacejka_tyre_model.md`
§ Driven-axle routing.

**References:** Moto-Braking-Dynamics (Pacejka, load transfer, thermal fade); Heywood Ch.10 (vehicle dynamics).

---

## 6. Exhaust System (1D Gas Dynamics)

| Model | Source in Code | Test | Reference Value | Status |
|-------|----------------|------|-----------------|--------|
| Finite-volume solver (MUSCL-Hancock, Rusanov flux) | `gdextension/src/exhaust_gas.cpp` | `pipe_geometry_test.gd`, `exhaust_native_test.gd` | Echo at joins, steps and open end against linear theory; see `exhaust_wave_validation.md` | 🟡 no Sod test |
| Wave propagation (c + u) | `exhaust_gas.cpp` | ❌ none | Msallam 2000 eq.1-2 | ❌ |
| Open-end reflection (Levine & Schwinger) | `exhaust_gas.cpp` | ❌ none | End correction 0.6133a; Silva 2009 fit | ❌ |
| Junction merging/splitting | `exhaust_gas.cpp` | ❌ none | Benson Vol.1 §4.1; Blair §2.1-2.2 | ❌ |
| Wall friction (Darcy) | `exhaust_gas.cpp` | ❌ none | Δp = f(L/D)·½ρu² | ❌ |
| Acoustic wall loss (Kirchhoff) | `exhaust_gas.cpp` | ❌ none | α_Np/m from Tiikoja SAE 2016-01-1816 | ❌ |

**Status:** Native C++ solver exists but **zero physics-validation tests**.

---

## 7. Intake System

| Model | Source in Code | Test | Reference Value | Status |
|-------|----------------|------|-----------------|--------|
| Native intake + turbo | `gdextension/src/intake_native.cpp` | ❌ none | Compressor map (Garrett GTX3076R in `assets/compressor_maps/`) | ❌ |
| Plenum pressure dynamics | `intake_native.cpp` | ❌ none | 0D volume exchange | ❌ |
| Throttle body flow | `intake_native.cpp` | ❌ none | Orifice + curtain area | ❌ |

---

## 8. Friction (FMEP)

| Model | Source in Code | Test | Reference Value | Status |
|-------|----------------|------|-----------------|--------|
| Chen-Flynn | `scripts/engine/cylinder.gd:800` `gdextension/src/cylinder_kernel.cpp:850` | ✅ `tests/unit/engine/friction_fmep_test.gd` | FMEP = C1 + C2·v_p + C3·v_p² + C4·IMEP | ✅ `[hand]` |
| Chen-Flynn constants (Reitz 2018) | `engine_sim.gd:75` | ✅ `friction_fmep_test.gd` — exact at 3000 rpm/40 bar and 13000 rpm/60 bar | C=0.25 bar, PF=0.005, MPSF=0.1, MPSSF=0 | ✅ `[hand]` |
| Pulkrabek / Patton 1989 (SAE 890836) | Referenced in `13_sources.md:8` | ❌ none | Component breakdown: piston, bearings, valvetrain, aux | ❌ |

---

## 9. Fuel & Combustion Chemistry

| Model | Source in Code | Test | Reference Value | Status |
|-------|----------------|------|-----------------|--------|
| Gasoline LHV / AFR / density | `scripts/fuel/fuel.gd` (`FuelTank.PROPERTIES`) | ✅ `tests/unit/fuel/fuel_properties_test.gd` — every grade inside the cited bands, E85 vs petrol relations, tank bookkeeping, evaporative cooling | LHV=42.9–44 MJ/kg, AFR_stoich=14.7, ρ=720–775 kg/m³ (IEA AMF) | ✅ `[table]` |
| Fuel film evaporation | `cylinder.gd:740` `cylinder_kernel.cpp:410` | ❌ none | FILM_DEPOSIT=0.2, evaporation rate ∝ (T - T_sat) | ❌ |
| Laminar flame speed (Metghalchi-Keck) | `cylinder.gd` `flame_speed_m_s` — implemented, **not yet driving `burn_deg`** | ✅ `tests/unit/engine/flame_speed_test.gd` | S_u = S_u0·(T/T0)^α·(p/p0)^β·(1-2.1·f) | ✅ `[hand]` |
| Knock proxy | ❌ not implemented | ❌ none | Douaud-Eyzat or Livengood-Wu integral | ❌ |

---

## 10. Golden-Trace Regression (Full Dyno Sweep)

| Trace | Source | Bikes | Frames | Status |
|-------|--------|-------|--------|--------|
| `tests/fixtures/sim_golden_trace.json` | Regenerated 2026-11-12 after the gas-property, exhaust and driveline work | honda_cbr1000rrr_sp, kawasaki_h2r, kawasaki_zx25r, yamaha_yzf_r1m | 36 frames each (0–35) | ✅ **self-consistent** (regression gate only — no ground truth) |
| Measured dyno curves | `assets/dyno/*.json` | 5 bikes | Power/torque vs RPM | 🟡 Used for manual comparison only |

**Note on the trace (2026-11-12).** It is a self-consistency gate, not a physics check: it proves the simulation did not change between runs, nothing more. The `kawasaki_zx25r` torque column flips sign and magnitude between the two fixtures (+190 vs −188 N·m at 16k rpm), which is not a torque a 250cc makes in either direction and looks like an inertia artifact; it was recorded, not endorsed. `honda_cbr150r` is bit-identical across the regeneration.

**Gap:** No automated test comparing simulated dyno sweep vs measured curves with tolerance bands.

---

## 11. Measured Reference Data (Available)

| File | Type | Use For |
|------|------|---------|
| `assets/dyno/honda_cbr1000rrr_sp.json` | Dyno curve | Torque/power validation |
| `assets/dyno/kawasaki_h2r.json` | Dyno curve | Turbo validation (future) |
| `assets/dyno/kawasaki_zx25r.json` | Dyno curve | Small-bike validation |
| `assets/dyno/yamaha_yzf_r1m.json` | Dyno curve | High-RPM validation |
| `assets/dyno/honda_cbr250rr_2020.json` | Dyno curve | 250cc validation |
| `docs/cbr250rr_references/local/dyno/cbr250rr_reference_curve.json` | Measured dyno | CBR250RR regression |
| `docs/cbr250rr_references/local/sim_graphs/woschni_native.png` | Heat transfer comparison | Woschni validation |
| `docs/cbr250rr_references/local/atg/*.mr` + C++ source | ATG engine-sim | Cross-reference implementation |

**Fireblade dyno validation status [D, 2026-11-21, t_4054abd5]: NOT validated (red).**
Gate mean |error| 23.0% (was 24.7%), worst +50.9% @4000 rpm; target 5%. Stop-condition
report with per-rpm deltas: `reports/fireblade_calibration/README.md`. Landed: spec-driven
intake port throat/loss (§6.8 of doc 06) + Fireblade port geometry from published valve
size; other four bikes' gate means unchanged. Residual is a data gap, not a fudge gap:
2020 stock cam card, exhaust low-rpm valve schedule, measured header/runner geometry are
unpublished. Required VE ~0.61 @4000 -> ~1.13 @13900; model ceiling 0.966 with all
legitimate levers (HRC-2024 cam events verified but not applicable to the 2020 bike).

---

## 12. Gaps Ranked by Impact (Dyno Accuracy → Realism)

| Rank | Gap | Module | Effort | Reference |
|------|-----|--------|--------|-----------|
| ~~1~~ | ✅ **Gas properties table validation** — closed 2026-11-12 by `tests/unit/engine/gas_properties_test.gd` | `gas_properties` | — | Keenan & Kaye tables `[table]` |
| ~~2~~ | ✅ **C++/GDScript parity test** (1e-9) — closed by `tests/unit/engine/cylinder_native_test.gd` | `gas_properties` + `cylinder_kernel` | — | Internal requirement `[ind]` |
| ~~3~~ | ✅ **Woschni at 3 operating points** — closed by `tests/unit/engine/woschni_validation_test.gd` (motored 270.6, fired 3603.2, gas exchange 110.2 W/(m²·K) at 3000 rpm, each against hand arithmetic) | `cylinder` | — | Qasemian 2020; Woschni SAE 670931 `[hand]` |
| 4 | **Valve flow Cd vs L/D** (3 points from Heywood Fig 6-18) | `cylinder` | 1 day | SAE 820154 / Heywood Fig 6-18 |
| ~~5~~ | ✅ **Orifice mass flow** — closed by `tests/unit/engine/orifice_flow_test.gd` (0.028293 kg/s choked, branches meet at pr 0.5283) | `cylinder` / `intake` | — | Heywood App C `[closed]` |
| 6 | **Closed-cylinder pressure trace vs motored data** | `cylinder` | 3 days | SAE 2002-01-0492 (or similar) |
| 7 | **Fired IMEP / peak P / CA50 vs measured** | `cylinder` + `engine_sim` | 3 days | GT-Power correlation targets (±3% / ±5% / ±1.5°) |
| 8 | **Exhaust open-end reflection** (Levine & Schwinger 0.6133a) | `exhaust_gas` | 2 days | Levine & Schwinger 1948; Silva 2009 |
| 9 | **Pacejka Magic Formula tire model** (replace simple μ(slip)) | `wheel` + `abs_controller` | 5 days | Moto-Braking-Dynamics; Pacejka MF 6.2 coeffs |
| ~~10~~ | ✅ **ABS hysteresis validation** — closed by `tests/unit/sim/abs_controller_test.gd` (spec constants, not measured wheel data) | `abs_controller` | — | Bosch ABS literature; Moto-Braking `[hand]` |
| 11 | **Launch PI control vs measured clutch slip/RPM** | `ecu` + `engine_sim` | 3 days | OEM launch data (rare) |
| ~~12~~ | ✅ **Chen-Flynn FMEP vs speed** — closed by `tests/unit/engine/friction_fmep_test.gd`, exact at 2 load/speed points | `cylinder` | — | Chen & Flynn 1965; Reitz 2018 constants `[hand]` |
| 13 | **Turbo compressor map validation** (Garrett GTX3076R) | `intake_native` | 3 days | `assets/compressor_maps/garrett_gtx3076r.json` |
| ~~14~~ | ✅ **Automated dyno sweep** — built (`tests/integration/dyno/dyno_regression_test.gd`), and it is **red**: mean \|error\| 5.7 % (CBR250RR SP), 12.5 % (CBR250RR 2020), 13.1 % (Ninja 300), 22.3 % (CBR1000RR-R), 22.7 % (R1M) against a ±5 % band. The shape is the finding: every bike is **over-predicted at 4000 rpm** (+51 to +68 %) and the litre bikes are **under-predicted at the top end** (−31 to −36 %). | `tests/integration/dyno` | done (red) | `assets/dyno/*.json` |
| 15 | **Two-stroke validation data** | `two_stroke_cylinder` | 5 days | Blair Ch.3; SAE two-stroke papers |

---

## Quick Wins (Existing Public API, No New Production Code)

1. ~~**Gas properties table points**~~ — done: `tests/unit/engine/gas_properties_test.gd`.
2. ~~**C++/GDScript parity**~~ — done: `tests/unit/engine/cylinder_native_test.gd` (1e-9 single step, 600-frame run).
3. **Woschni at 2 points** — run motored (300K, 1 bar, 3000 RPM) and fired (peak 80 bar, 3000 RPM) cases, assert h within 10% of hand calc.
4. **Valve Cd at 3 L/D** — extract Heywood Fig 6-18 points (0.1, 0.25, 0.4), assert `valve_cd(L/D)`.
5. **Orifice choked flow** — hand calc from Heywood App C eq C.8, assert `orifice_mass_flow`.
6. **Exhaust end correction** — assert open-end reflection coefficient at ka=0.1, 0.5, 1.0 vs Levine & Schwinger.

---

## Notes on What Could Not Be Verified

- **Exhaust FV solver (MUSCL-Hancock, Rusanov)** — wave echoes and delays are checked against linear theory (`pipe_geometry_test.gd`); shock-tube cases are not.
- **Intake native (turbo, compressor map)** — `assets/compressor_maps/garrett_gtx3076r.json` exists but no test reads it.
- **Two-stroke scavenging models** — perfect mixing vs displacement not benchmarked.
- **Fuel film evaporation constants** — FILM_DEPOSIT=0.2, evap rate — no source cited.
- **Chen-Flynn constants** — Reitz 2018 gives C=0.25 bar, PF=0.005, MPSF=0.1; units not fully stated (bar? kPa?).
- **SAE J1349 / DIN 70020 correction factors** — formulas quoted by secondary sites only; SAE docs not reached.
- **Toro Test 2 (near-vacuum)** — HLLC known issue; amt911 marks as finding (ignored test).

---

## CI Integration Target

Add to `run_test.bat` / GitHub Actions:
```bash
# Physics validation gate (must pass before merge)
python -m pytest tests/unit/engine/gas_properties_test.py -v
python -m pytest tests/unit/engine/woschni_validation_test.py -v
python -m pytest tests/unit/engine/valve_flow_test.py -v
python -m pytest tests/unit/engine/orifice_flow_test.py -v
python -m pytest tests/unit/exhaust/open_end_reflection_test.py -v
python -m pytest tests/integration/dyno/dyno_regression_test.py --tolerance=0.05
```

---

## 13. Cam Lobe / Valvetrain Geometry

Owner: physics (`scripts/model/engine/cam_profile.gd`). Derivation `docs/engine_physics/16_cam_lobe_geometry.md`. Evidence `reports/cam_accuracy/verify_production.log`, `rebaseline_validity.log`, `rebuild_build.log` (headless `-s`, isolated; full suite serial `TEST_JOBS=1`). Card `t_a7926a97`, brief `t_45c3de4e`.

| Model | Source in Code | Test | Reference Value | Status |
|-------|----------------|------|-----------------|--------|
| Flat-face convex envelope (bucket + finger) | `cam_profile.gd` `synthesize`/`from_spec` | ✅ `cam_profile_realizable_test.gd`, `cam_profile_geometry_test.gd` | 52/52 lobes `valid`, 0 schematic, contact inside face, PA ≤ limit | ✅ `[hand]` |
| Metric split diagnostics (constructible ≠ breathes) | `cam_profile.gd` `env_peak_lift`/`prog_peak_lift`/`lift_area_loss_frac`/`max_loss_crank_deg` | ✅ `cam_profile_accuracy_test.gd` | RR-R default undercut 1.905 mm, 13.2 % area lost; buckets ≤0.36 mm ramp-local | ✅ `[hand]` |
| Realized curvature / min_rho sign convention | `cam_profile.gd` `rho_nose`/`min_rho_env` | ✅ `cam_profile_accuracy_test.gd` + realizable convex-turn gate | program min_rho −121..−290 mm = concave ramp (expected); envelope convex; RR-R rho_nose +4.1 mm | ✅ `[hand]` |
| Sourced two-lever finger (opt-in) | `cam_profile.gd` `finger_turn_lever`, `from_spec(...,pivot_cam,pivot_valve)` | ✅ `cam_profile_lever_test.gd` | a=20/b=34 mm (brief §2.2 ESTIMATE): RR-R undercut 1.905→0.209 mm, area 13.2→1.5 %, PA 22.3→16.3°, valve program unchanged | ✅ `[hand]` (ESTIMATE arms) |
| Dyno zero-regression (breathing untouched) | `Cylinder.valve_lift` unchanged | ✅ `dyno_regression_test.gd` mean/worst byte-identical to `reports/cam_implementation/dyno_baseline.log` | torque/power/BSFC/lambda/EGT means unchanged | ✅ `[ind]` |
| Numerics gate | cylinder closed loop | ✅ `closed_cylinder_energy_test.gd`, `intake_conservation_test.gd`, `cylinder_native_test.gd` | energy/mass conserved, native parity | ✅ `[hand]` |
| RR-R default finger lift delivery | illustrative `finger_turn` (valve tip on cam axis) | 🟡 `cam_profile_accuracy_test.gd` records it | drawn lobe delivers 7.48 of 8.21 mm pad peak; NOT acceptable as accuracy claim; fix = opt-in lever (builder switch) | 🟡 gap |
| CAM_CARD join continuity | `cylinder.gd` `seat_ramps`/`valve_lift` | ✅ `probe_accuracy.gd` (report) | C2: v/a continuous ~1e-11; jerk jumps seat 2.4–3.1, check 1.9–2.5 m/cam-rad³ (~1e9 m/s³ @redline) | 🟡 gap (C3 needs approval) |
| V4 desmodromic opener/closer geometry | not modeled (bucket approximation) | ❌ none | brief §4.2; preset lift 6.0/5.0 vs sourced 12.40/10.80 mm (~2× low) | ❌ pending sourcing + data ownership |
| Per-engine sourced lift/timing wiring | previewed in memory only | ❌ preset JSON unedited | V4/RR-R divergences flagged to @steve (charter §3 data ownership) | ❌ pending decision |

---

## References (Cross-Link)

- `docs/engine_physics/13_sources.md` — full bibliography with DOIs
- `docs/engine_physics/14_what_is_still_unverified.md` — known gaps narrative
- `docs/physics-validation.md` — this file (inventory + status)
- `tests/fixtures/sim_golden_trace.json` — regression baseline
- `assets/dyno/*.json` — measured dyno curves
- `amt911/engine-sim/docs/physics-validation.md` — external validation pattern (Nov 2026)
- `vICE` API — turbo matching, fuel DB, Cantera backend
- `Moto-Braking-Dynamics` — Pacejka, load transfer, thermal fade
- GT-Power SAE papers: 2018-01-0161, 2017-01-1794, 2016-01-1816, 2002-01-0492