# 6. Valve flow and breathing

[Index](README.md) · Physics reference

## 6.1 Compressible orifice flow [T for the subsonic form; choked ratio confirmed in secondary sources]

For the ideal-gas, steady, isentropic restriction model, use upstream stagnation pressure p_u and temperature T_u, downstream static pressure p_d, absolute pressures, constant γ and specific gas constant R. C_d accounts approximately for nonideal flow; p_u ≥ p_d. Reverse flow requires swapping upstream and downstream states. See [NASA’s compressible flow derivation](https://www.grc.nasa.gov/www/k-12/airplane/mflchk.html).

**Subsonic** (p_d / p_u above the critical ratio):

ṁ = C_d · A_geo · p_u / √(R T_u) · √(2γ / (γ − 1)) · [ (p_d/p_u)^(2/γ) − (p_d/p_u)^((γ+1)/γ) ]^(1/2)

**Choked** (p_d / p_u ≤ critical ratio):

Critical ratio = (2 / (γ + 1))^(γ / (γ − 1)) ≈ 0.528 for γ = 1.4 [D; the value 0.528 is also quoted by secondary sources, S].

ṁ = C_d · A_geo · p_u / √(R T_u) · √γ · (2 / (γ + 1))^((γ + 1) / (2 (γ − 1)))

For γ = 1.4 the choked coefficient is ≈ 0.685 [D]. The same choked form is quoted by a secondary source [S].

## 6.2 Valve flow area

For a poppet valve of head diameter D_v at lift L:
- **Curtain area** (flow past the seat, low lift): ideal form A_curtain = π · D_seat · L, where D_seat is the seat diameter and L the lift [S, NASA propulsion-control report as quoted by a FIRGELLI engineering page]. This ideal form ignores seat angle, stem and guide blockage and throat contours. A seat-angle factor (for example sin α, with α often 45°) appears in some texts, but I could not confirm the Heywood form that includes it [unverified].
- **Seat or throat area** (cap at high lift): A_max = π · D_v² / 4 [T, standard geometry; the seat diameter is what is used in practice].
- **Effective flow area:** A_eff = min(A_curtain, A_max) · C_d.

## 6.3 Discharge coefficient

- C_d is the ratio of actual to ideal flow [D, definition].
- **In the simulator (2026-12-23)** `Cylinder.flow_coefficient` (`cylinder.gd`, `cylinder_kernel.cpp`) is a measured curve: the flow of a valve pair, port included, over the area of
  the valve SEATS, 0 to 0.5775 at lift / seat diameter 0 to 9/33.7 and flat above. Source [S]: El-Adawy et al., Alexandria Engineering Journal 56 (2017) 727-736, fig. 5, mean of two benches, read off the figure to
  about +-0.01. Its 1 to 3 mm points read 15, 9 and 3% more than the open 45 deg seat gap can pass, so they are held at the gap [D]. It is one head, measured on intake valves; the exhaust uses it as a stand-in.
- `valve_cd` scales the curve: 0.7 is the curve itself. The old 0.30 to 0.42 coefficient rested on two paywalled SAE papers (820154, 962527) that were never read.
- At the end of the 1D runner the valve draws from the stagnation pressure and temperature of the arriving gas [D, isentropic relations].
- Flow-bench measurements are commonly taken at 28 inH₂O (about 7 kPa, 28 × 249.09 Pa = 6.97 kPa [D]) pressure drop [T, common practice].

## 6.4 Breathing limit (Taylor)

**Inlet Mach index (Taylor):** Z = (A_p / A_i) · (S_p / (C_i · a)), where A_p = piston area, A_i = total inlet valve area, C_i = mean valve flow coefficient, a = speed of sound [S; secondary sources cite Taylor's text].

Breathing falls sharply once Z exceeds about 0.5–0.6 [S].

## 6.5 Gas-dynamic tuning

**Helmholtz frequency of an intake system** (neck area A_n, cavity volume V, effective length L_e):

f_H = (a / 2π) · √(A_n / (V · L_e)) [T, standard acoustics; not read in a source]

**Quarter-wave pipe:** f = a / (4 L_e) [T, standard acoustics].

**Tuning rule (secondary):** filling is best when the intake natural frequency is near a multiple of the intake-event frequency. One source gives the Helmholtz frequency near twice the piston frequency as a rule of thumb for four-stroke engines [S, thesis on volumetric-efficiency modelling].

**Runner length (secondary):** shorter runners favour high speed; longer runners help low and mid speed [S].

## 6.6 Passage loss in series with a valve

**Minor (dynamic) loss of a passage:** Δp = K · ρ v² / 2, with K the dimensionless loss coefficient, ρ the density of the gas in the passage and v its velocity [S, Engineering ToolBox, "Minor or Dynamic Loss Coefficients for Pipe or Tube System Components", equation 1, read 2026-11-15; the same definition is in fluid-mechanics texts, T]. The loss is dissipation, so it always opposes the flow: written with a sign, Δp = K · ρ v |v| / 2.

**In terms of mass flow** [D]: with v = ṁ / (ρ A), Δp = K · ṁ |ṁ| / (2 ρ A²).

**Passage and valve in series** [D]: a valve fed through a passage sees the passage pressure less the loss when the gas flows toward it, and discharges against the passage pressure plus the loss when the gas flows back out. With the compressible orifice flow ṁ_v(p_up, T_up, p_down) of section 6.1, the flow from a port at p_port into a cylinder at p_cyl is the root of

ṁ = ṁ_v(p_port − K ṁ |ṁ| / (2 ρ A²), p_cyl), with ρ = p_port / (R T) of the gas in the passage: manifold air for inflow, cylinder gas for backflow.

The right side falls as ṁ rises, so there is one root, between zero and the loss-free flow, and also below the flow whose loss would use up the whole pressure difference, ṁ² ≤ |p_port − p_cyl| · 2 ρ A² / K.

**Small pressure difference** [D]: both restrictions become incompressible and the pair acts as one orifice with 1 / (C_d A)_eq² = 1 / (C_d A_valve)² + K / A². Used in place of the root in the simulator it gave 6% less power on a litre engine at 13,900 rpm (115.0 against 122.9 rear-wheel hp), where the pressure ratio across the valve is far from 1, so it is a check, not a substitute for the root.

**ATG engine-sim comparison** [P, local source `docs/cbr250rr_references/local/atg_source/gas_system.cpp`, `GasSystem::flowRate`, lines 183–229]: ATG's flow function takes the higher pressure as upstream and returns a signed flow, so every restriction it models acts identically in both directions. It has no separate passage-loss term; the runner and the valve are each one flow constant.

**Unverified:** the value K = 1.5 and the passage area (two 25 mm ports, one size for every engine) are estimates with no source. Reverse flow through a real port has a different K from forward flow; no measured value is on file.

---

## Individual throttle bodies (opt-in)

`EngineSpec.individual_throttles` gives every cylinder its own butterfly and a small volume behind it, instead of one plenum with a shared throttle. It is off by default and no preset uses it yet; with it off the simulator is bit-identical to before (`tools/diagnostics/intake_baseline.gd`).

- **Model** [D]: the air in front of the bodies (the airbox) is at the supply pressure, which already carries the boost, the cooler and the ram air. Behind each butterfly, a control volume V = π (bore / 2)² · `throttle_body_length_mm` holds a pressure p_i that moves with the flow in through the butterfly and the idle bypass (an equal share each) and out into that cylinder's runner: dp_i/dt = R T / V · (ṁ_in − ṁ_i). The inflow is the same compressible orifice as the plenum's, signed, so a pulse pushed back out of the runner raises p_i above the supply and flows out through the butterfly. Filling and emptying of a control volume, Heywood, *Internal Combustion Engine Fundamentals*, ch. 14; ATG engine-sim `src/intake.cpp` uses the same node-and-flow scheme. The cylinder's own runner (inertia, port volume) is unchanged and sits downstream of p_i.
- **Solver**: the body is far smaller than a plenum, so the step is implicit (one linearised step of the orifice flow, slope by a 50 Pa difference). The inflow booked for the step is the linearised one, so the air gained equals inflow minus draw exactly (`tests/unit/intake/individual_throttles_test.gd`). The 5 kPa pressure floor is the only place air is added; it is reached only by a draw that ignores the vacuum it makes.
- **Reads**: `intake.pressure` is the mean of the bodies (the ECU's MAP axis, the sound's air density and the stop check read it); each cylinder is given its own p_i.
- **Limits**: four-stroke fuel-injected engines only. A carburettor engine or a two-stroke keeps the shared manifold (the two-stroke path steps its manifold once per frame step, not per substep, and a carburettor per cylinder needs one jet set per body). An older native library without `individual_update` also falls back to the shared manifold.
- **Throttle area**: with the switch on the inlet area is one `throttle_bore_mm` butterfly per cylinder, not `throttle_count` of them. Turning it on for a preset therefore changes its dyno, so each bike needs its real bore and body length from a source first.
- **Unverified**: `throttle_body_length_mm` (40 mm) is an estimate; the volume it gives is small against the 150 cm³ port volume the cylinder already carries.

**Runner volume in the sim** [D, 2026-11-17]: each cylinder's port gas volume is its runner's own volume, area x length (`Cylinder`, `cylinder_kernel.cpp`), replacing a fixed 1.5e-4 m3 estimate. The runner is then one lumped mass (A/L) and compliance (V = A L), so the sim's resonance is sqrt(R T)/(2 pi L), about 0.134 a/L. This is a lumped pipe, not a Helmholtz resonator (which needs a separate cavity, section 6.5), and it sits about 46% below the quarter-wave a/(4L) of section 6.5. The geometric volume is sourced; the resulting resonance is not a tuned one. The valve pocket is not included. Measured old -> new on the GDScript path, same tree: CBR250RR 2020 35.12 -> 36.76 hp, MC14 34.68 -> 36.13, SP QS 31.57 -> 32.31, Ninja 300 32.85 -> 34.13, MT-07 56.72 -> 56.80, R1M 121.21 -> 120.98, CBR1000RR-R 132.34 -> 131.63, Panigale 93.64 -> 93.38 (peak torque unchanged everywhere). Earlier note, native and GDScript agree: Panigale V4 93.6 -> 93.4 hp (no change); CBR250RR (2020) 35.1 -> 36.8 hp (+4.8%), peak 11,834 -> 12,880 rpm. It does not close the superbike gap.

## 6.8 Spec-driven intake port throat and loss [D, 2026-11-21]

**Superseded 2026-12-23.** The measured curve of 6.3 includes the port, so no separate port loss is taken at the valve. `intake_port_throat_mm2` now only reaches native libraries built
before that date; `intake_port_loss_k` is still the drag of the lumped runner.

The four-stroke intake passage was one fixed throat in series with the valve curtain:
`INTAKE_PORT_AREA = 2 pi (12.5 mm)^2 = 981.7 mm2` with `RUNNER_LOSS K = 1.5`, identical for
every engine in both kernels. Series orifices add as `1/A_eff^2 = 1/A_valve^2 + 1/A_throat^2`;
with the Fireblade's full-lift curtain (~690 mm2 at Cd 0.6) the passage capped flow at
~535 mm2 effective — Mach ~0.65 at the throat at 13900 rpm, choking a litre four-valve head
and making VE nearly insensitive to cam timing (measured: HRC-event cam changed top-end
torque < 0.1% with the old throat). The 12.5 mm radius is a small-single estimate, not a
scale law: throat area must scale with valve size.

Now `EngineSpec.intake_port_throat_mm2` (total per cylinder, both valves) and
`intake_port_loss_k` (dp = K rho v^2 / 2 at the throat), 0 = legacy defaults so every
shipped preset is bit-unchanged unless it opts in. Native config indices 28/29 (C_SIZE 30);
older DLLs fall back to GDScript when geometry is non-default (`cylinder.gd` guard).
Sizing: throat dia ~0.85-0.90 x valve head dia per valve (Blair, *Design and Simulation of
Four-Stroke Engines*, SAE 1999, ch. 3 port sizing); shaped production port K ~0.5-1.0
(Taylor, *The Internal Combustion Engine in Theory and Practice*, vol. 1, ch. 7 flow losses).
Fireblade: 2 x (0.87 x 32.5 mm) = 1256 mm2, K 0.7. Measured effect (hold probe, crank hp):
13900 rpm 126.5 -> 137.3 (+8.5% with cam override; +10.6% with HRC cam), VE 0.775 -> 0.816.
Regression: `tests/unit/engine/intake_port_geometry_test.gd` (defaults unchanged for 25
presets, wiring, monotone flow response, GD/native one-step parity 1e-9 at 8 crank phases).
Gate after change: other four bikes byte-identical means (13.4 / 4.3 / 12.2 / 24.4%),
Fireblade 24.7% -> 23.0% — still red; see `reports/fireblade_calibration/README.md` for the
residual-gap stop-condition report (missing 2020 cam card, exhaust valve schedule, header
and runner geometry).

## 6.9 Exhaust-flow history bank — numerical boundedness [D, 2026-11-22]

The cylinder records exhaust mass flow into a fixed bank of **90 cells per 720 deg cycle**
(8 deg/cell; `EXHAUST_FLOW_BINS`, `cylinder.gd` / `cylinder_kernel.cpp`; the dead legacy
mirror `cylinder.cpp` uses 180). Each flow substep writes `m_out/sdt` into the bins its
crank window `[phi0, phi1]` spans. This is a recording discretisation, not a new physical
model — the cell count is the finest history the bank can hold.

Two guards keep one `advance()` bounded for ANY input (card t_70e61aba, defense in depth
against an absurd crank speed making a frame unbounded):

- **Substep count** (`_flow_steps` / `flow_steps`): the crank-angle term
  `ceil(|dphi|/max_deg)` is capped at `EXHAUST_FLOW_BINS` — one flow sample per bin is the
  finest recordable subdivision, so resolving more is meaningless. The frame-clock dt term
  shares the ceiling. Non-finite input / zero `max_deg` takes the cap explicitly (GD and
  native make the identical decision; `ceili(INF/NaN)` is UB in C++). Every `ceili`
  argument — including the two finer-split terms — is clamped in float BEFORE the int
  cast, identically in both twins; the finer terms clamp at the same `maxi(steps, 24)`
  ceiling the final `mini` already imposes, so no reachable value changes.
- **Bin walk**: a window covering >= 720 deg writes every bin the same flow, so a single
  constant fill is the EXACT final state of the walk (>= BINS+1 consecutive indices cover
  every residue mod BINS) — O(BINS) instead of O(span). Span is checked in double before
  any int cast; absurd accumulated phase is reduced mod 720 first (reducing p by 720 deg
  shifts `floor(p*BINS/720)` by exactly BINS, a whole bank: posmod-identical). The index is
  computed as `p*BINS/720` in the original order, bit-identical to the pre-cap walk in range.

Normal operation is untouched (dphi <= ~19 deg at the limiter, dt term <= 4 per physics
substep, both far below 90). Regression: `tests/unit/engine/exhaust_bin_bound_test.gd`
(normal-window GD/native bit-parity, full-cycle uniform bank, absurd dphi=1e9 and
EngineSim omega=1e7 terminate inside a frame budget; red rc=124 hang -> green PASSED).
GD/native parity gate `backfire_gas_gate_test.gd` 417/417 unchanged. No preset/calibration
edit. Handoff: `reports/tutorial_freeze_diag/HANDOFF.md`.

## 6.10 One-dimensional intake runner [T; D for the checks, 2026-12-23]

`scripts/intake/intake_runner_gas.gd`, twin in `gdextension/src/cylinder_kernel.cpp`. The runner is a 1D column of gas (Euler equations,
finite volumes, MUSCL-Hancock with van Leer limiter and Rusanov flux; Toro, "Riemann Solvers and Numerical Methods for Fluid Dynamics",
ch. 14). Its pressure waves fill the cylinder (6.5), which the lumped runner and port cannot.

- **Open end** (Blair, "Design and Simulation of Four-Stroke Engines", ch. 2; Toro 6.3): the pressures set the direction. Inflow is
  isentropic from the reservoir, so it carries the reservoir's temperature, matched to the pipe along the acoustic characteristic
  p - rho c u. Outflow leaves at the reservoir's static pressure with the pipe's own gas. The first version matched inflow with the pipe's
  temperature, so fresh air never entered a warm pipe and the gas heated without limit (485 to 1991 K in 4 s on the R6).
- **Valve coupling is implicit.** The valve flow depends on the port and cylinder pressures, and both move with that flow. In a 10 mm cell
  and a nearly closed cylinder the move is larger than the difference driving it, so an explicit step reversed the flow every substep
  (306 reversals in one stroke) and cooled the charge with gas that never moved: figures measured that way were too high. Each pipe step
  now solves m = valve(p_port - k_pipe m, p_cyl + k_cyl m) for m by regula falsi, k_pipe = gamma R T / (A dx), k_cyl = gamma R T / V,
  and the cylinder takes the enthalpy of what actually left the pipe. Test: "a filling cylinder does not chatter" in
  `intake_runner_gas_test.gd`.
- **Individual throttles:** the reservoir is the throttle body's volume, filled through the plate and bypass and updated every pipe step.
- **Which presets:** only those with a measured `runner_bore_mm` (Panigale V4, CBR1000RR-R, H2R, MT-07, R1M, R6). Without it the area is the
  29 mm placeholder, which chokes a large cylinder in a real pipe (the Sportster lost half its torque). Other presets keep the lumped model.
- **Needs the native library** with `CylinderKernel.config_size() >= 33`; an older one (phones until the APK is rebuilt) runs lumped.
- **Cell size 20 mm.** Full pulls on the H2R, CBR1000RR-R and R6 at 5, 10, 15 and 20 mm: peak power differs by 0.3% or less and peak torque
  by 0.7% or less, so the coarsest is used.
- **Result, estimated rear wheel (crank x 0.93), peak hp / N·m**, lumped to 1D (graph `reports/sim_dyno/runner_1d_all_presets.png`, measured before the overlap
  fresh-air fix): Panigale 129.2/104.8 to 132.5/103.1, CBR1000RR-R 128.5/91.2 to 130.6/90.1 (reference 200 hp), H2R 208.0/112.4 to
  212.3/113.2, MT-07 53.3/61.0 to 55.4/60.8 (reference 66/62; its runner bore and cams come from an ATG file, not Yamaha), R1M
  110.8/82.8 to 114.7/80.7 (reference 178 hp), R6 81.5/51.5 to 84.3/50.0. The other presets with a dyno curve are unchanged. The V6 W17 and
  the two two-strokes give no curve with either model (the clutch take-up fails, on the committed version too).
- **Later figures:** the valve flow and seat size changes since moved most presets; see `reports/sim_dyno/after_exhaust_all_presets.md` and its graph.
- **CPU:** 75 to 100 ms per second of engine time for a four-cylinder at 9,000 rpm on the development PC (10 ms lumped), 40 ms for the MT-07,
  optimised build. Not measured on a phone.
- **Not modelled:** the airbox between throttle and runners as a volume of its own, the taper of the runner, and heat from the port walls.

## Exhaust bend losses (2026-12-23)

- **Formula:** K = A1 x 0.21 / sqrt(R/D) for R/D of 1 or more, and A1 x 0.21 / (R/D)^2.5 below that. A1 is 0.9 sin(angle) up to 70 degrees, 1 at 90,
  and 0.7 + 0.35 angle/90 from 100. Below Re 3e5 it is multiplied by 11.5 / Re^0.19. Source: Idelchik, *Handbook of Hydraulic Resistance*, diagram 6-1,
  read through its implementation in the Modelica Standard Library (`Modelica.Fluid.Dissipation.PressureLoss.Bend`,
  https://github.com/modelica/ModelicaStandardLibrary), not from the book itself.
- **Where:** `ExhaustLayout.Pipe.bend_k()` reads the bends from the drawn pipe. `exhaust_gas.cpp` applies them as drag in the cells where the pipe turns, and
  `Backpressure` adds them to its mean estimate. An engine library built before this ignores them.
- **Check:** `bend_loss_test.gd`. Three 90 degree bends in a 40 mm pipe cost 1,231 Pa in the solver and 1,235 Pa by the formula.
- **Effect:** peak power falls by 0 to 1.3 %, most on engines that rev high (measured before the intake runner fix, not rerun). Graph: `reports/exhaust/bend_loss_dyno.png`.
- **Limits:** each bend is treated alone, with settled flow before it. The angle at which pipes join is still free. The formula is for steady flow, used here at
  each instant of a pulsing one. A turn more than 60 degrees out of the last one's plane counts as a new bend: an estimate.
- **Off-bike layout:** the mid pipe used by the calibration dyno had two folds that the fitted exhaust does not. It now uses the fitted bike's single curve.

## Header sweep (2026-12-23)

`tools/diagnostics/header_sweep.gd` runs the dyno over a grid of header lengths and bores on the fitted exhaust; `header_sweep.py` graphs it. On the Panigale V4,
224 to 768 mm by 34 to 46 mm gives 139.6 to 147.2 hp, against 146.5 hp stock (crank, after the intake and fresh-air fixes). The peak stays between 10,820 and 11,070 rpm
at every length, a weak response to length; the causes are below. The preset's cam timing is unsettled, so do not use the sweep to choose a real header.

**Why header length does so little** [D, 2026-12-23]. The wave does reach the valve: on the Panigale the mean port pressure during overlap runs from -37 to +25 kPa
as length and rpm change. Those pressures were read before
the intake runner fix. Three things kept it from becoming torque:

1. **A bookkeeping fault, fixed 2026-12-23.** At exhaust closing `residual_kg = mass` (`cylinder_kernel.cpp`, twin in `cylinder.gd`) booked everything in the cylinder as
   burnt gas, including the fresh air a good wave drew in during overlap, so that air never got fuel. The kernel now tracks the air drawn in since exhaust opening
   (`S_NEW_AIR_KG`), takes it out with the outflow in proportion to its share of the mass (perfect mixing, an assumption: real short-circuiting loses more), and leaves
   it out of the residual. Test: `overlap_air_test.gd`. The mean torque spread between lengths went from 7.0 to 10.9% on the R6 (63 deg overlap, x0.6 to x2.0).
   Peak crank power: R1M 123.5 to 129.3 hp, R6 90.7 to 94.5, ZX-25R SE 41.4 to 42.3, CBR1000RR-R 140.1 to 142.0, Panigale 146.4 to 146.5; no preset lost more than
   0.1%. Graph: `reports/exhaust/fresh_air_fix.png`.
2. **The Panigale's cam timing.** The preset has 20 deg of overlap; the teardown timing in 13_sources (IN 18/57.5, EX 60/27) gives 45. The same list has a 26 deg
   figure, so the sources disagree. With the preset's 20 deg the fix alone changes nothing (1.5% spread both ways); with 45 deg and the fix it is 2.1%,
   and peak power is 159.4 hp instead of 146.5.
3. **Little to scavenge.** At 14.8:1 the clearance volume is 1/14.8 = 6.8% of the cylinder, and about 3% of the trapped mass is leftover gas.

A small effect on peak power is also what a published simulation shows: 1 to 325 mm on a 200 cc Triumph single moved peak power about 3% (10.75 to 11.12 hp) and mainly
moved the rpm of the torque peak (DeValve, Princeton thesis, figs 30-32, Virtual 4-Stroke). No measured length-only data was found. Graph: `reports/exhaust/header_length_cause.png`.

The weak CBR1000RR-R and R1M: see the next section.

## Why the CBR1000RR-R and R1M are weak at high rpm (2026-12-23)

Measured in a private build of the kernel. Rear-wheel hp (crank x 0.93, an estimate) at the reference bike's peak rpm:

| | CBR1000RR-R, 13,900 rpm | R1M, 12,700 rpm |
|---|---:|---:|
| Simulator before | 129 | 120 |
| + measured valve curve, its port loss included | 163 | 141 |
| + stagnation pressure at the valve | 166 | 145 |
| + 45 mm headers, no catalyst or muffler (a bound, not the stock bike) | 179 | 158 |
| + 0.23 m runner as well (a bound) | 182 | 163 |
| Reference | 200 | 178 |

1. **Valve flow coefficient too low, about half the gap** [S]. `discharge_cd` runs 0.30 to 0.42 on min(curtain, head area), cited to SAE 820154 and 962527, which were
   never read (paywalled), and the port loss is then taken off as well. El-Adawy et al., Alexandria Engineering Journal 56 (2017) 727-736, figs 5 and 6, a four-valve
   head (36 mm valves, 33.7 mm seats, 600 mmH2O, port included): flow coefficient 0.56 to 0.60 on seat area at 9 mm lift, and about 1.0 on the seat gap at 1 to 3 mm. On that head the
   model passes 22 to 28% too little at 9 mm and about half the measured flow at 1 to 3 mm. Jia et al., J. Applied Fluid Mechanics 11 (2018) 217-224: 0.62 to 0.66 on seat area at full lift.
   Read off the figures, about +-0.01. The same curve was used for the exhaust valve, which neither paper measured.
2. **Static pressure at the valve, 3 to 4 hp** [D]. The 1D runner hands the valve its last cell's static pressure. The orifice equation of 6.1 takes the upstream stagnation pressure.
3. **The rest is not proven.** Header bore, catalyst, muffler and runner length are estimates in these presets. Moved to the bounds above they do not close the gap either, and the
   R1M stays 20 hp low at 9,000 rpm. Longer cam overlap or later intake closing (20 deg) lowered power; so did the HRC cam card. Removing all wall heat, which is not physical, adds roughly 10 to 19 hp crank.

**Fixed the same day (items 1 and 2), native and script.** At those speeds the simulator now gives 165 and 144 hp. Peak crank hp, before to after (reference / 0.93):

| Bike | Before | After | Reference |
|---|---:|---:|---:|
| CBR1000RR-R | 142.4 | 178.2 | 214.8 |
| R1M | 128.8 | 168.8 | 191.6 |
| CBR250RR 2020 | 35.9 | 39.1 | 37.7 |
| CBR250RR SP QS | 31.2 | 38.5 | 35.6 |
| CBR250RR MC14 | 39.2 | 43.2 | 44.4 |
| Ninja 300 | 33.0 | 42.4 | 35.5 |
| MT-07 | 59.6 | 89.4 | 70.9 |

- **MT-07, 26% too strong.** Its cams are now sourced (FIA homologation form 2023-06-XCAR-MT07, `tools/diagnostics/mt07_fia_cam.py`): 7.6 mm lift where the preset had 10. That took it from 97.6 to 89.4. Main cause of the rest: see "Valve seat sizes" below.
- **Ninja 300, 19% too strong.** No source for its valve sizes or cams was found; they are unchanged estimates.
- **ZX-25R and SE** stalled at idle with the new curve: more overlap flow raised the burnt share from about 0.24 to 0.36, and the burn dies at 0.45. Their cams were generic placeholders shared with the
  CBR150R; they now use the owner's engine-sim file, also an estimate. Peak 45.8 and 42.0 hp. A dyno sheet reported for the base bike gives 41.4 hp at the wheel, about 44.5 at the crank (bikewale.com, called unverified by others).
- Idle speed swings more than before on several small bikes, for the same reason.

Graphs: `reports/sim_dyno/weak_superbikes_cause.png`, `reports/sim_dyno/valve_flow_fix.png`.

### Valve seat sizes: why the MT-07 is too strong (2026-12-23, in the simulator)

Before this change the curve of 6.3 was moved from seat area to valve head area with the bench head's own ratio, seat 33.7 / head 36 mm = 0.94. The FIA forms give narrower seats [S]:

| Engine (FIA form) | Intake seat / head, mm | Exhaust seat / head, mm |
|---|---:|---:|
| MT-07 (2023-06-XCAR-MT07) | 27.45 / 31.5 = 0.87 | 21.5 / 26.5 = 0.81 |
| R6 (2020-03-XCAR-R6) | 24.0 / 27 = 0.89 | 20.0 / 23 (preset) = 0.87 |
| MT-09 889 (2023-04-XCAR-MT09) | 26.9 / 31 = 0.87 | 20.5 / not read |

Held 8,750 rpm, crank hp, one change at a time on the MT-07 (reference 65.9 wheel / 0.93 = 70.9; Yamaha claims 73.8 at 9,000):
now 88.5; real seats 78.3 (intake only 82.4, exhaust only 84.1); 31 mm headers 85.2; 120 mm runner 85.0; 250 mm runner 88.8; real piston and rod weights 88.7; real rod length 88.4.
On top of the real seats: 31 mm headers 75.6, no catalyst 78.4, compression 11.0 77.1, cams 2 deg either way 77.9 and 78.4. The seats were tested by giving the preset the valve size that has the
bench head's proportions around the real seat (29.32 and 22.97 mm). About 7 hp stays unexplained; the header bore (37 mm, the exhaust port is 31 mm) and the runner length are estimates.

The same assumption sits in every bike. At 0.87 for both valves, an ESTIMATE, crank hp goes: CBR1000RR-R 169.6 to 159.7 (13,900 rpm), R1M 156.1 to 149.6 (12,700), Ninja 300 42.6 to 41.6 (11,000).
Graph: `reports/sim_dyno/mt07_too_strong_cause.png`.

### Idle popping on individual throttles: cause (2026-12-23, diagnosis, not fixed in the simulator)

At idle the intake valve opens on a vacuum while the exhaust valve is still open, and exhaust flows back through the cylinder into the intake. The new valve curve passes more of it.
On bikes with individual throttles the model lets too much back, because the volume behind each butterfly (`node_p` in `Cylinder`) is kept at the charge temperature: dp = R T_charge / V dm.
Hot gas pushed into it is cooled at once, so its pressure rises too little to stop the flow, and it recovers too little before the next intake stroke. The 1D runner beside it does conserve energy.

Test on a frozen copy with the 0.87 seats, script path, exhaust solver on: the same volume with an energy balance, V dp/dt = (gamma - 1) sum(enthalpy flow). Pops in 5 s of idle, burnt gas share at idle, exhaust drawn back per cycle:

| Bike | Now | With the energy balance |
|---|---|---|
| CBR1000RR-R | 12, 0.391, 31.5 mg | 0, 0.378, 24.9 mg |
| R1M | 38, 0.311, 25.7 mg | 0 (6 in a following 8 s), 0.233, 14.0 mg |
| R6 | 24, 0.367, 23.7 mg | 1, 0.342, 10.4 mg |
| Panigale V4 | 0, exhaust drawn back 6.8 mg | 0, 0.206, 6.8 mg |

Held full-throttle power moves by 0.3% or less (CBR1000RR-R, R1M, R6). Air past the throttle and air trapped agree (59 and 60 mg a cycle), so no mass is lost.
Published support for the direction: with a throttle at each port, a port that recovers to ambient before overlap has no backflow (SAE 890679, abstract only read: https://saemobilus.sae.org/papers/effects-load-control-port-throttling-idle-measurements-analyses-890679).
Second, smaller lever: the CBR1000RR-R's `runner_length_m` includes the funnel ahead of the butterfly, and `throttle_body_length_mm` (40, estimate) adds volume on top. Not proven; no measured butterfly-to-valve volume found.

**Now in the simulator:** `intake_seat_mm` and `exhaust_seat_mm` (MT-07 and R6 from the FIA forms above; 0 means `Cylinder.SEAT_OF_HEAD` = 0.87 x head, an ESTIMATE,
on every other bike). Valve head sizes are unchanged and still size the 3D model and the valve clatter. A native library older than this change still flows on the head size.
Full pulls, peak crank hp, head-size flow to seat flow: MT-07 89.4 to 77.7, R6 114.5 to 109.1, CBR1000RR-R 178.2 to 164.7, R1M 168.8 to 158.2, H2R 289.5 to 272.1,
Panigale V4 196.9 to 181.3. Graph: `reports/sim_dyno/valve_seats_before_after.png`.
