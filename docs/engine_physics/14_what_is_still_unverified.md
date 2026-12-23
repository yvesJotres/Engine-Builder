# 14. Fact-check log and what is still unverified

[Index](README.md) · Physics reference

This log records selected checks of claims in sections 1–13; it does not establish that every claim has been independently verified. Later passes read the Metghalchi–Keck, Qasemian, Tadros and Reitz papers, and the MIT OCW corrections, in full. Items still open are listed at the end.

**Updated 2026-11-12** with competitor validation patterns (amt911/engine-sim, vICE, Moto-Braking-Dynamics, GT-Power SAE papers).

---

## 2026-11-15 validation inventory update

The ranked tables below are historical and should not be read as the current test inventory. `tests/unit/engine/woschni_validation_test.gd` and `orifice_flow_test.gd` exist and passed their formula checks on this date. These checks do not validate the models against measured engine data. `tests/unit/intake/compressor_map_test.gd` reads the Garrett map and passed its tests in this pass. The five-reference `tests/integration/dyno/dyno_regression_test.gd` exists. An initial run failed to compile EngineSim due to stale Godot script metadata and falsely printed PASS with no points; the harness now checks script instantiation and completion. After a Godot import, the dyno run completed and failed: mean absolute errors were 14.1% (CBR250RR 2020), 3.9% (CBR250RR SP QS), 12.4% (Ninja 300), 23.9% (CBR1000RR-R SP), and 22.5% (R1M). Only the SP QS met both the 5% mean and 10% worst-point thresholds. Reference provenance and the assumed drivetrain efficiency remain limits on this comparison.

A diagnostic rerun with 64 revolutions at each point instead of 16 changed mean absolute errors from 14.1% to 14.5% for CBR250RR 2020, 23.9% to 24.0% for CBR1000RR-R, and 22.5% to 22.3% for R1M. A 1/9600 s step instead of 1/2400 s produced 13.6%, 23.9%, and 22.1%, respectively. These checks do not establish numerical convergence, but neither change explains the large discrepancies. The Ninja 300 curve is estimated rather than digitized, and the SP QS reference averages two charts; see `research_notes/dyno_reference_provenance.md`. CBR250RR 2020 and RR-R presets also document unverified valve and intake parameters. Do not infer a particular physics defect from curve error alone.

The intake port-loss model ignores reverse flow: a probe (since removed: it read a last-step flow the cylinder no longer keeps, and `tests/unit/engine/intake_port_loss_test.gd` covers the case now) set identical states with cylinder pressure 120 kPa and port pressure 100 kPa, then obtains the same -0.056474651 kg/s intake flow whether the previous flow is 0 or -0.03 kg/s. A passive port should oppose reverse flow as well as forward flow. This one-step reproduction does not establish the impact on dyno error or numerical stability of a correction. Both script and native implementations require matching changes, regression tests and rebuilt platform libraries.

A signed quadratic loss candidate was tested in an isolated Windows build. The focused reverse-flow case agreed between GDScript and native (-0.055820536 kg/s), but the full native comparison failed its Ducati exact-frame gate (60 frames against a 120-frame minimum). The five-bike dyno comparison also failed for every reference; mean absolute errors were 15.5%, 5.5%, 13.2%, 24.1%, and 23.3% in the same order above. A controlled build of the same source without the candidate produced 15.5%, 5.5%, 13.2%, 24.1%, and 23.2%: the earlier difference from the workspace DLL was due to the binary/source version, not the candidate alone. Seventy-two deliberately backflowing one-step comparisons passed native parity; the full Ducati trajectory showed tiny initial numerical differences that grew until the 1e-6 torque gate failed. These figures do not validate the reference data or prove instability. The candidate was not retained in runtime code; it is saved as `research_notes/intake_reverse_flow_candidate.patch`. For the same-state Ducati backflow setup (previous flow -0.03 kg/s, cylinder 120 kPa, port 90 kPa, start 360 degrees), advances of 1–9 degrees matched exactly; a 10-degree advance first differed in prior intake mass flow by -8.67e-19 kg/s. This localizes a one-ULP difference but does not identify the internal operation. Broader parity/stability work and platform builds are needed before changing the runtime solver.

## 2026-11-15 intake port loss: parity diagnosis and replacement

**Superseded 2026-12-23:** the separate port loss is gone, a measured curve that includes the port replaced it (06, 6.3); `intake_port_loss_test.gd` became `valve_flow_test.gd`.

Logs, probes and the diagnostic patches are in `reports/intake_port_parity_2026-11-15/`. The signed-loss candidate above is superseded.

- **Source of the differences.** The editor's math library and the extension's (MSVC) disagree by one ULP or more on 3% of sin and cos inputs (up to 17 ULP), and on 0.05–0.5% of pow, exp and acos inputs; sqrt agrees. The first differing step of the Ducati run is frame 0, call 181, phase 9.75°: the wall heat loss differs by 1 ULP with the heat-transfer coefficient identical, so the difference enters through the wall area, which comes from the cylinder volume (sin, cos). It is there with and without the candidate.
- **No state-mapping error.** Running both kernels from the same state on all 192,000 calls of the run, no state value differed by more than 8e-10 relative in one call, with the baseline (6,286 calls differ), the candidate (6,209) and the replacement (6,308).
- **What the candidate changed.** Sensitivity. Free-running, the baseline holds the native gap near 1e-12 for the whole run; the candidate grows it to 1e-5 by frame 60 and fails the 1e-6 torque gate there. GDScript against itself with lambda + 1e-10 shows the same: largest torque gap at part throttle 3.4e-5 baseline, 0.14 candidate; closed throttle 3.3e-3 against 0.76. The cause is the one-step lag: the reverse flow fed the next step's loss. Sign flips of the intake flow are the same in both (about 10 per cylinder cycle on the starter).
- **Replacement (in the runtime code).** `Cylinder.port_valve_flow` and its native mirror solve the loss with the valve flow (section 6.6), both directions, nothing carried between steps. Native gap stays near 1e-12; parity test passes with Honda 600, Kawasaki 85, Ducati 357 exact frames (need 80, 40, 120). Self-sensitivity is 1.1e-3 at part throttle and closed throttle: above the baseline at part throttle, below it closed. Debug-build sim time rose roughly 5–20% (noisy); release and Android were not timed. The Android library was not rebuilt and still runs the old loss.
- **Dyno.** Mean absolute errors before 15.5, 5.5, 13.2, 24.1, 23.2%; after 15.8, 5.5, 13.2, 24.2, 23.4% (same order as above). All five fail before and after. Graph: `reports/dyno_port_solver_2026-11-15.png`.
- **Where the dyno error is not.** On the CBR1000RR-R at 13,900 rpm (reference 199.8 hp): baseline 123.6; no port loss 135.7; no port loss and no runner drag 141.1; port area from the valve throat 131.0. The port model explains at most 12 hp of a 76 hp gap.
- **Where it probably is, unproven.** Volumetric efficiency there is 0.79 (0.88 with both losses off). The reference needs about 13.8 bar BMEP, which a naturally aspirated engine reaches only with wave tuning the dyno path does not model (the valve sees constant atmospheric exhaust pressure, and the intake is one lumped resonator with a fixed 150 cm³ port volume). The valve coefficient is also low for this head: Taylor's Mach index with the model's 0.42 peak coefficient is about 0.5 at 13,900 rpm, at the breathing limit of section 6.4, while the real engine peaks at 14,500. Raising the coefficient 1.5 times as a sensitivity gave 142 hp. On the CBR250RR the runner drag (K = 1.5 on a default 29 mm runner) costs 6 hp at 12,500 rpm. None of these was changed: each needs a measured value (head flow-bench curve, runner and port dimensions, a wave model) and none may be fitted to the curves. Since 2026-12-23 the intake wave model exists for presets with a measured runner bore (chapter 6, section 6.10); the others still need that bore.
- **Not done.** The full physics gate (`run_test.bat --physics`) was started after the change and its result was not read in this pass.

## 2026-11-16 carburettor: fuel metering from the jets, not from a lambda map

Before: `induction == "carburettor"` changed only the drawing. The mixture came from the injection lambda map (1.00 at idle, 0.85 at wide open) times a heuristic accelerator-pump factor (`ACCEL_ENRICH_*`), so a carburettor behaved as a perfect injector. Now (`scripts/fuel/carburettor.gd`, native twin `gdextension/src/carburettor_model.cpp`, `tests/unit/engine/carburettor_test.gd`, parity in `carburettor_native_test.gd`):

- **Main circuit** (Heywood ch. 7): venturi depression `dp = m_air^2 / (2 rho_a (Cd A)^2)`, jet `m_f = A_jet sqrt(2 rho_f (dp - rho_f g h))`. The jet is sized for the wide-open lambda the way a tuner sizes it (`A_jet = Cd A_v sqrt(rho_std/rho_f) / (afr lambda_wot)`), the needle taper is the spec's lambda map at redline (jetting target against slide position). What comes out of the equations, with nothing fitted: lambda follows sqrt(air density) (hot or thin air runs richer), and a bowl level below the jet exit (`carb_float_level_mm`) starves the main jet at low flow.
- **Idle circuit**: pilot jet fed by the vacuum behind the slide, sized for the choked idle bypass air at the vacuum where the choke begins, so deeper vacuum feeds more fuel than air (idle runs rich, lambda about 0.8 to 0.9 on the RD350 and Ninja 150 RR).
- **Wall film** (Aquino SAE 810494) and an **accelerator pump** (`carb_pump_ml`): a quick opening runs lean until the film builds, and the pump covers it. Fuel is conserved through the film (tested).
- The air through the jets is the cylinders' cycle-mean draw; the intake also exposes `plate_inflow`, `bypass_inflow`, `supply_pa` (GDScript and native).

Constants that are literature-typical and **not calibrated to any carburettor**: film fraction 0.3 and time 0.25 s (Aquino's ranges 0.2 to 0.5, 0.2 to 1 s), pump discharge time 0.3 s. Float level defaults to 0 (level at the jet exit) and the pump to 0: no preset publishes either. Not modelled: choke/starter circuit and cold-start enrichment, constant-vacuum slide dynamics (the open area follows the sim's own throttle law), air bleeds and emulsion tubes, fuel evaporation in the venturi, needle taper beyond the lambda-map schedule, altitude (the simulator has a fixed ambient pressure, so the density dependence is exercised only by tests and the ram-air/boost supply pressure). ATG engine-sim has no carburettor model to compare with.

## 2026-11-16 boost: a battery that gated every turbo, and no spool model

- **Fault fixed.** The map-less boost model (GDScript `EngineAir.manifold_update`, native `IntakeModel::manifold_update`) ran the electric compressor's battery arithmetic for every engine without a compressor map and let the charge gate the boost. The Kawasaki H2R's crank-driven blower (preset: 10 kW draw, no charging) lost all its boost in two seconds (boost 1.08 at 0.25 s, 1.00 at 2 s; crank torque 89 N·m with and without boost at 3,000 rpm), and any turbo with the spec's default battery (40 Wh, 2 kW draw, 1 kW charge) would lose it after about 144 s of full throttle. Now only a motor-driven compressor has a battery (`electric_compressor`); a turbo or blower is not limited by one. Test: `tests/unit/intake/boost_battery_test.gd` (script and native, up to 200 s at full throttle).
- **Evidence, same probe before and after** (`tools/diagnostics/boost_probe.gd`, full throttle at a held rpm): the Bugatti, AMG M276, W17 and V3R give identical numbers; the H2R holds 2.40 (1.79 at 0.25 s, 2.14 at 0.5 s, 2.35 at 1 s) and its torque at 3,000 rpm goes from 89 to 229 N·m. H2R dyno wheel peak 99.8 hp at 10,812 rpm before, 269.9 hp at 11,900 rpm after (graph `reports/sim_dyno/kawasaki_h2r_blower_fix.png`). Nothing was tuned: the preset's own max boost 2.4 and spool time 0.3 s are all that changed what the engine sees.
- **Dead engine-speed ramp removed.** The same model computed a ramp from 1,500 to 5,000 rpm that the battery line overwrote for every engine; its two speeds were unsourced, so it was deleted, not revived. Behaviour is unchanged for every engine except the H2R.
- **Still unverified: there is no turbo spool model.** A map-less turbo is at its configured boost as soon as the engine runs and follows the throttle with `boost_spool_time` (0.6 s default). It does not depend on engine speed or exhaust flow: the W16 shows 1.51 bar after a quarter second and 2.50 after four at 1,500 rpm and at 6,000 rpm alike. The shaft model (`Turbo.update_map`, exhaust pressure and compressor inertia) exists but runs only when a preset names a compressor map, and none does: the five turbo presets that named `garrett_gtx3076r` on 2026-11-09 (commit f9c1ae8) had it blanked in fcf9d0b with no recorded reason, and that is an aftermarket map for a much smaller turbo. The turbine fields in the presets (`turbine_a_r`, `turbine_efficiency`, `wastegate_pressure_ratio`, `compressor_inertia_kgm2`) are read by nothing on the map-less path.
- **Data needed for a physical spool model, per preset.** A compressor map (corrected flow, speed lines, efficiency) and a turbine flow capacity for each turbo; for staged or sequential turbos (the Centodieci's four, the AMG's twin-scroll pair) also the staging rule. None of the five is available in the repo: Bugatti Centodieci, AMG M276 V6, M276 DE30LA, AMG W17 (the H2R's blower now has its drive ratio, see `15_turbo_compressor_research.md` section 15, but still no map).
- **Lead on the power shortfall, unverified.** `EngineSpec` defaults the valve heads to 20 mm (intake) and 17 mm (exhaust), "the small-single estimate", so a preset that gives no valve sizes inherits them: Bugatti (86 mm bore), Panigale V4, Sportster, V3R and TRX520 (96 mm bore). Two 20 mm intake valves are about a tenth of the piston area on an 86 mm bore, where road engines sit near a third. These presets all peak at 3,000 to 5,000 rpm on the dyno. Not changed: it needs the real valve sizes.
- **Build note.** The native debug library was rebuilt on 2026-11-16; the Android library was not and still runs the old battery logic. The release DLL (`template_release`) was not rebuilt either, so a release build still runs the old battery logic until it is.

## 2026-11-15 source check

- [Metghalchi and Keck (1982)](https://james-keck-memorial-collection.unibs.it/JCKeck-papers/MetghalchiKeck-CombustionFlame-48-191-1982.pdf), pp. 200–201, recommend the power-law fit for 1–50 atm and 350–700 K; they warn it underestimates room-temperature velocities. The 298 K Table 3A parameter is a fitted coefficient, not a measured room-temperature speed. Dilution was measured only for stoichiometric isooctane–air at f = 0–0.2. Section 7 now states these limits.
- Section 5 now specifies units and net IMEP, section 7 corrects energy versus power notation, and section 10 includes the primary drive ratio. Section 6 specifies the ideal-flow assumptions and upstream stagnation conditions; see [NASA’s derivation](https://www.grc.nasa.gov/www/k-12/airplane/mflchk.html).
- This was a targeted source and dimensional check, not a complete independent verification of all claims or current simulator behavior. Existing unverified entries remain open.

## Closed in the later passes

**Read in full text:**

- **Metghalchi and Keck (1982), Combustion and Flame 48, 191.** The text was extracted from the PDF in the James Keck memorial collection. It confirms:
  - The power-law form S_u = S_u0 (T_u/T0)^α (p/p0)^β (1 − 2.1 f), with T0 = 298 K, p0 = 1 atm, S_u in cm/s, p in atm, and f the diluent mass fraction (not the residual gas fraction).
  - α = 2.18 − 0.8(φ − 1) and β = −0.16 + 0.22(φ − 1).
  - S_u0 = B_m + B_2(φ − φ_m)², with isooctane values φ_m = 1.13, B_m = 26.32 cm/s, B_2 = −84.72 cm/s (read from the extracted table; check the printed digits before use in code).
  - The ATG engine-sim flame constants are not this fit. At φ = 1.13 they give about 0.30 m/s against 0.263 m/s, and the exponents differ.

- **Tadros et al. (2025), Algorithms 18(7), 415** (open access). It gives a "standard" Chen–Flynn set in its Table 4: A = 0.5, B = 0.006, C = 600, Q = 0.2. The units are not stated and cannot all be in bar with S in m/s. Its equation is FMEP = A + (1/n) Σ (B·P_max + C·S + Q·S²). Tagged [S].

**Confirmed by a peer-reviewed secondary paper (Qasemian and Rezaei 2020, read in full) [S]:**

- Woschni exponents B^−0.2, P^0.8, T^−0.55, w^0.8, and the gas-velocity form. C1 = 2.28 for compression and combustion/expansion, 6.18 for gas exchange; C2 = 0.00324 (listed as 3.24 × 10⁻³) for combustion and expansion, zero otherwise. The paper's constants are for an HCCI engine and it says they need correction.
- The coefficient 3.26 agrees with the paper's original prefactor X5 = 0.013 if that prefactor uses Pa: 3.26 × 1000^(−0.8) = 0.0130. The paper does not explicitly identify the pressure unit beside the correlation. This numerical consistency does not establish the unit or check SAE 670931.
- Gasoline LHV 42.9–44 MJ/kg; density 720–775 kg/m³; heat of vaporisation 350–440 kJ/kg; iso-octane density 690.3 kg/m³ and enthalpy of vaporisation 308.4 kJ/kg.
- Air composition and molar mass (two sources agree).
- CA50 optimum near 7–8° ATDC (two SAE papers); peak-pressure crank angle at MBT 12–14° ATDC (one SAE paper).
- Rolling resistance of motorcycle tyres 0.0089–0.0137 (2021 study).
- Annand form (Re exponent 0.7, bore as length scale, mean piston speed as velocity) and coefficient a = 0.35–0.8 (Colorado State notes).
- Rod ratio 3–4 for small engines (x-engineer.org).
- Friction near 10 % of indicated power at full load (Heywood Fig. 13.2, as quoted).
- SAE J1349 correction with the 1.18 and −0.18 terms (calculator and tuning sites).
- Taylor breathing limit Z ≈ 0.5–0.6 (forum sources).

**Confirmed by DOI or citation record [P]:**

- Woschni (1967), SAE 670931, DOI 10.4271/670931. The paper's text was not reached; only the citation.
- Patton, Nitschke, Heywood (1989), SAE 890836, DOI 10.4271/890836.

**Derived or standard definitions [D]:** unit conversions, torque–power constants, BMEP and power relations, swept volume, mean piston speed, cycle counts, choked-flow coefficient 0.685 and critical ratio 0.528, Wiebe a = 6.908, stoichiometric equation and A/F 15.1 for iso-octane, road-speed constant 0.37699.

---

## Corrections made so far

- **Metghalchi–Keck flame speed.** Section 7.3 now gives the full-text equations and isooctane parameters. The ATG constants do not match the 1982 fit.
- **Diluent factor f.** Described as the diluent mass fraction (simulated combustion products), not the residual gas fraction.
- **Chen–Flynn.** Added the standard set quoted in the 2025 paper, with its unit problem noted.
- **Woschni constants.** C1, C2, the exponents and the prefactor are now confirmed by a peer-reviewed paper (Qasemian and Rezaei 2020), tagged [S]. The 3.26 value matches the paper's 0.013 once units are converted.
- **Temperature-dependent gas properties.** Implemented 29-point cp tables for air and burnt gas (300–3000 K), trapezoidal u integration, Newton temp_from_u. Mirrors C++ exactly (1e-9 parity required).
- **Endpoint energy solve.** Newton 4-iteration on m·u(T) - source + ½(p_old + mRT/V)·dV = 0 — exact for any u(T).
- **Residual mixing by energy.** u_mix = (m_air·u_air + m_res·u_res)/m_total; T from u.
- **Two-stroke fixes.** Residual capture at transfer close, burn duration vs RPM, crank radius inertia (was 0).
- **Launch control PI.** Kp=10, Ki=30, bias limit ±1.0, lock at clutch_engage≥0.98.
- **Wheel/ABS model.** Slip ratio, μ(slip) peak 1.05 at 0.12, locked 0.75; load transfer; ABS hysteresis (release 1.15×, reapply 0.8×, slew 60k/12k N·m/s).
- **Laminar flame speed (2026-11-12).** `Cylinder.flame_speed_m_s` implements the Metghalchi–Keck fit with the coefficients above (B_m 26.32 cm/s, B_2 −84.72 cm/s, φ_m 1.13), validated by hand evaluation in `tests/unit/engine/flame_speed_test.gd`: reference point returns B_m exactly, 600 K/5 bar/φ 1.0 gives 0.886 m/s, 10 % diluent scales by 0.79, and the stoichiometric speed lands at 0.2525 m/s. The burn still runs on the Wiebe duration — wiring the flame speed into `burn_duration_deg` changes every dyno result and needs its own before/after comparison, so it is not done.

---

## Still unverified (and why) — Ranked by Impact

| Rank | Item | Blocker | Competitor Reference |
|------|------|---------|---------------------|
| ~~1~~ | ✅ **Gas properties table validation** — closed 2026-11-12, `tests/unit/engine/gas_properties_test.gd` | — | amt911: ✅ table points; vICE: Cantera backend |
| ~~2~~ | ✅ **C++/GDScript gas_properties parity** — closed, `tests/unit/engine/cylinder_native_test.gd` (1e-9, 600 frames, 3 presets) | — | amt911: mutation testing catches this |
| **3** | **Woschni heat transfer at 2 operating points** (motored + fired) vs hand calc | No validation test; Qasemian 2020 gives constants but "needs correction" | amt911: ✅ hand calc at 2 pts; GT-Power: wall temp/heat flux correlation |
| **4** | **Valve Cd vs L/D** (3 points from Heywood Fig 6-18) | No test; SAE 820154/962527 paywalled | amt911: ✅ 2 fig points + slope; Heywood Ch.6 |
| **5** | **Orifice mass flow** (choked + subsonic continuity at critical) | No test; Heywood App C | amt911: ✅ hand calc + continuity |
| **6** | **Closed-cylinder pressure trace** vs published motored data | No SAE 2002-01-0492 access | amt911: ❌ gap #1; GT-Power: ±3% IMEP target |
| **7** | **Fired IMEP / peak P / CA50** vs measured | No cylinder pressure data | GT-Power: ±3%/±5%/±1.5°; amt911: ❌ gap #2-3 |
| **8** | **Exhaust open-end reflection** (Levine & Schwinger 0.6133a) | No test; Silva 2009 fit | amt911: ✅ end correction + Silva fit |
| **9** | **Pacejka Magic Formula tire model** (replace simple μ(slip)) | Not implemented | Moto-Braking: ✅ full MF 6.2; amt911: ❌ |
| ~~10~~ | ✅ **ABS hysteresis validation** — closed, `tests/unit/sim/abs_controller_test.gd` (spec constants, not measured wheel data) | — | Moto-Braking: load transfer + thermal fade; Bosch lit |
| **11** | **Launch PI control** vs measured clutch slip/RPM trace | No OEM launch data | GT-Power: launch correlation rare |
| ~~12~~ | ✅ **Chen-Flynn FMEP** — closed, `tests/unit/engine/friction_fmep_test.gd`, exact at two load/speed points | — | amt911: ✅ Chen-Flynn validation; Tadros 2025 table |
| **13** | **Turbo compressor map** (Garrett GTX3076R) validation | Map exists in assets, no test reads it | vICE: ✅ GT4088 map + operating line; amt911: ✅ Garrett |
| **14** | **Automated dyno sweep** vs measured curves (±5%) | Manual comparison only | GT-Power: full-load sweep correlation |
| **15** | **Two-stroke validation data** | No SAE two-stroke papers reached. The native kernel is now ported (540-comparison parity, `[ind]`), so what is missing is measurement, not agreement | Blair Ch.3; ATG source has 2-stroke? |

---

## Original unverified items (from earlier passes)

- **Woschni original text (SAE 670931).** The SAE page only shows a loading screen, and the full text is paywalled. Needs library access.
- **Chen–Flynn values for the speed terms.** The Reitz (2018) lecture gives C = 0.25 bar, PF = 0.005, MPSF = 0.1, MPSSF = 0, but does not state the units of the speed terms.
- **Chen–Flynn original coefficients (SAE 650733).** The SAE record opened: its title is "Development of a Single Cylinder Compression Ignition Research Engine", and the abstract is about engine design, with no friction equation. Full text is paywalled. The 2025 paper's table is a secondary source with unclear units.
- **Heywood's textbook.** The PDF in `docs/papers` is only the front matter and contents (9 pages). It gives the chapter pages: heat transfer is Chapter 12 (page 668), friction Chapter 13 (page 715 for total friction, page 719 for friction data), SI combustion Chapter 9 (page 402). The chapter text is not in our copy. Still needed for Annand's radiation term, wall temperatures, Wiebe m, flame-development values, and the valve curtain area with a seat-angle factor.
- **DIN 70020 formula.** Reference conditions confirmed; formula not found in any source reached [T].
- **SAE J1349 document.** Formula quoted by secondary sites; the revision that keeps these constants is not confirmed [S].
- **Iso-octane lower heating value (44.3 MJ/kg).** Not found in any source reached [T].
- **Wiebe exponent m ≈ 2.** Not confirmed; a secondary source says it is fitted per engine [S].
- **Wall temperatures (liner 400–450 K, head 450–500 K, piston crown 500–600 K).** Recalled only. The lecture notes give ordering and limits, not these means [T].
- **Gearbox efficiency per stage (0.95–0.98)** [T].
- **Helmholtz rule of thumb** (twice the piston frequency) [S].
- **Flame development 18–29°** [S, GitHub discussion citing Heywood Fig. 9-17].
- **Drivetrain efficiency range 0.85–0.92.** General sources only; a measured figure needs a crank and wheel test on one motorcycle.

---

## Next steps that need you or a library

1. Heywood, *Internal Combustion Engine Fundamentals*, chapters 9 (flame development), 12 (heat transfer, Annand, wall temperatures) and 13 (friction, Chen–Flynn). A university library copy would close most of the [T] items.
2. SAE 670931 (Woschni) and SAE 650733 (Chen–Flynn) through a library or the SAE subscription.
3. The SAE J1349 and DIN 70020 standard texts.
4. A measured crank-and-wheel drivetrain efficiency for one motorcycle. This needs a test on a dyno or a coast-down with a known rolling resistance; I cannot do it from here.

---

## Competitor-Driven Action Items (Priority Order)

| Priority | Action | File | Reference |
|----------|--------|------|-----------|
| ~~P0~~ | ✅ Create `tests/unit/engine/gas_properties_test.gd` — done 2026-11-12 | Existing | amt911 pattern; Keenan & Kaye tables |
| ~~P0~~ | ✅ Create `tests/unit/engine/cylinder_native_test.gd` for C++/GDScript 1e-9 parity — done | Existing | `cylinder_kernel.cpp:19` reference |
| **P0** | Create `tests/unit/engine/woschni_validation_test.gd` with 2 hand-calc points | New file | Qasemian 2020 Table 1; amt911 pattern |
| **P1** | Create `tests/unit/engine/valve_flow_test.gd` (Cd vs L/D, curtain area) | New file | Heywood Fig 6-18; SAE 820154 |
| **P1** | Create `tests/unit/engine/orifice_flow_test.gd` (choked/subsonic/continuity) | New file | Heywood App C; amt911 pattern |
| **P1** | Create `tests/unit/exhaust/open_end_reflection_test.gd` (Levine & Schwinger) | New file | Levine & Schwinger 1948; Silva 2009 |
| **P2** | Implement Pacejka MF 6.2 in `scripts/sim/wheel.gd` + test | Modify + new | Moto-Braking-Dynamics coeffs |
| **P2** | Create `tests/unit/sim/abs_controller_test.gd` (hysteresis, cycles) | New file | Bosch ABS; Moto-Braking |
| **P2** | Create `tests/integration/dyno/dyno_regression_test.gd` (all 5 bikes ±5%) | New file | `assets/dyno/*.json`; GT-Power targets |
| **P3** | Create `tests/unit/engine/friction_test.gd` (Chen-Flynn at 3 loads) | New file | Chen & Flynn 1965; Reitz 2018 |
| **P3** | Create `tests/unit/intake/turbo_map_test.gd` (Garrett GTX3076R) | New file | vICE GT4088; `assets/compressor_maps/` |

---

## Validation Infrastructure Needed

- **CI gate** for physics validation tests (run on every PR)
- **Mutation testing** (like amt911's cargo mutants) for GDScript — investigate `gut` mutation support
- **Coverage gate** excluding long dyno sweeps (like amt911's 10-min coverage vs 3-4h full)
- **Golden trace acceptance** — automated `git diff tests/fixtures/sim_golden_trace.json` review
- **External value tags** in test names/comments: `[hand]`, `[table]`, `[closed]`, `[fig]`, `[meas]`, `[ind]`

---

## References for Unverified Items

| Item | Primary Source | Access |
|------|----------------|--------|
| Woschni original | SAE 670931 | Paywalled |
| Chen-Flynn original | SAE 650733 | Paywalled (abstract only) |
| Heywood Ch.9,12,13 | McGraw-Hill 1988 | Library only (front matter in repo) |
| SAE 820154 / 962527 | Valve flow coefficients | Paywalled |
| SAE J1349 / DIN 70020 | Correction standards | Paywalled / not found |
| SAE 2002-01-0492 | SI combustion validation | Paywalled |
| GT-Power 2018-01-0161 | Turbo GDI correlation | EPA snapshot (open) |
| GT-Power 2017-01-1794 | Acoustic correlation | SAE Mobilus (paywalled) |
| Pacejka MF 6.2 | *Tire and Vehicle Dynamics* | Book (€200) / Moto-Braking extraction |
| Levine & Schwinger 1948 | Open-end correction | Phys. Rev. 73 (open via archives) |
| Silva et al. 2009 | Exhaust reflection fit | J. Sound Vib. 322 (paywalled) |

## 2026-11-16 turbine side of the turbo is still an estimate

The geometry compressor (doc 15, section 6) and the map path both take their turbine power from one estimate,
`Turbo._exhaust_turbine_power`: a fixed 900 K exhaust temperature, stoichiometric exhaust flow (air flow x (1 + 1/14.7)), the pipe
model's pressure at the turbine inlet (the pipes do not know a turbine exists), the spec's `turbine_efficiency`, and a wastegate cap.
`turbine_a_r` is stored but unused, and there is no turbine flow-capacity model. Until that is replaced, shaft speed and spool time
are not predictions. Not fixed this turn. The geometry compressor also needs a wastegate pressure ratio above 1 (or type `none`);
the existing map path still computes a negative wastegate power for a ratio of 0.

## 2026-11-16 turbo loop: charge heating, intercooler, turbine back-pressure

What was added (all boosted presets, native and script in step; `charge_cooler_test`, `turbine_test`):
- **Charge temperature.** The compressor heats the air: outlet T = T01 (1 + (PR^(0.4/1.4) - 1) / eta_c). Where a preset gives no `compressor_efficiency` the
  isentropic rise (eta_c = 1) is used, which is the LEAST heating any compressor gives, so the temperatures are a lower bound (390 K at a pressure ratio of 2.5). The
  manifold fill, the orifice flow and the cylinders' intake temperature now read this temperature; at a boost of 1 it is exactly 300 K, so unboosted engines are unchanged.
- **Intercooler.** T_out = T_in - effectiveness x (T_in - 300 K ambient), and the cooler costs a share of the boost pressure rise. The values are LABELLED ESTIMATES, not the
  cars' own: 0.60 to 0.70 for air-to-air and 0.75 to 0.95 for liquid-to-air coolers (a hobbyist source, [Xcceleration](https://xcceleration.com/intercooler101.htm)), and a pressure drop of
  1.5 to 1.75 psi at about 10 psi boost for air-to-air (a forum) against 0.25 psi for air-to-water ([Performance Racing Industry](https://www.performanceracing.com/magazine/columns/06-01-2021/make-case-air-air-vs-air-water-intercoolers),
  one vehicle). Used: Centodieci 0.85 / 2.5 percent (Bugatti's press material says water/air), M276 V6, M276 DE30LA and W17 0.65 / 16 percent (their cooler type was not
  confirmed). The Kawasaki H2R has none (its preset notes say so). The real pressure drop grows with the flow squared; here it is a share of the boost rise.
- **Turbine back-pressure.** `Turbine.pressure_ratio` gives the turbine pressure ratio that makes the compressor's power from the exhaust (an energy balance, doc text in
  `scripts/sim/turbine.gd`), from the sim's own air flow, the smoothed exhaust gas temperature and the preset's `turbine_efficiency`. The engine pumps against the resulting
  gauge pressure (charged as pumping work, like the pipes' own back-pressure). It is a LOWER BOUND on the real back-pressure: full flow through the turbine (no wastegate
  bypass), mechanical efficiency 1, no exhaust pulsation. At full throttle and 6,000 rpm: W17 1.33, M276 V6 1.23, Centodieci 1.28 (real turbos run higher).
- Effect at 6,000 rpm, full throttle (crank torque, N.m, before this change -> now without cooler -> now with the estimated cooler): W17 363 -> 291 -> 306, M276 V6 309 -> 270 -> 265,
  Centodieci about 232 to 307 (depending on throttles) -> 168 -> 164. Power fell, as it should once boost is no longer free; nothing was retuned to compensate, and no dyno
  graphs have been regenerated yet. With the M276's estimated 16 percent pressure drop the cooler's density gain is outweighed.

Still missing: the turbine's flow capacity (so no lag, and the pressure ratio does not rise with flow), a turbine in the 1D exhaust solver (the sound is unchanged), the
compressor map / geometry path's own turbine estimate still runs only when a preset uses it, wastegate bypass, per-car cooler data, the cooler's thermal mass, and the
unboosted case of knock from hotter charge (not checked).

## 2026-12-22 idle misfires

Two causes, both fixed for every four-stroke. The intake port weighed the exhaust pushed into it during valve overlap as if it were cold, so it stored about 40 percent too much and handed it back
(`cylinder.gd` and `cylinder_kernel.cpp`: port pressure now follows the sum of m R T). And the engine had no pumps or alternator to turn, see 09 section 9.0. The idle air valve's default gain was halved
(1.2 to 0.6 per second) because the CBR150R stalled after its start flare with the heavier drag. The CBR150R's idle target was also wrong: 1,200 rpm, now 1,600 (Honda owner's manual 32K45B000, page 111: 1,600 +/- 100). Test: `idle_misfire_test`.

Still open: electrical loads are estimates, the friction model is outside its data above about 6,000 rpm, the M276 DE30LA still stalls at hot idle (it holds 700 rpm when given the
M276 V6 preset's 8.5 kg, 115 mm flywheel instead of its own 4 kg, 90 mm; neither figure is sourced), and the ZX-25R SE needs the starter held for about a second.

## 2026-12-22 ZX-25R stalls after a blip

The idle-misfire work gave the engines their real drag. Both ZX-25R presets still carried `idle_air_scale` 0.7, a correction from the
low-drag days, so they idled on too little air; it is gone. The SE's crank (1.0 kg, 53.2 mm) also falls about 12,000 rpm a second off a
blip, and the ECU gave the fuel back at a fixed 1,875 rpm, too late for a charge to burn. The fuel now returns two engine cycles before the
speed would reach that point (`RESUME_LEAD_CYCLES`), and the idle loops hold what they learned until the fall is caught. Raising the
resume speed with the rate of fall is an established method (US patents 4,357,924 and 4,644,922 are examples found by search; read as search
extracts, not in full). Two cycles is an ESTIMATE: one to draw the charge in, one to burn it.

Open: the M276 DE30LA stalls sooner than before. It holds with 8.5 kg at 115 mm, but neither that nor its present flywheel has a source.
The Harley's idle spread is 51 rpm, just over the test's 50. A starter tap of half a second or less no longer starts the SE.
