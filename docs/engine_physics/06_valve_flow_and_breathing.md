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
- C_d depends on lift-to-diameter ratio L/D_v [S, SAE 820154; SAE 962527]: it is low at small L/D and rises as the valve opens. Published figures for the low-lift region are roughly 0.3–0.4, approaching 0.4–0.45 near L/D = 0.25 [S].
- Steady-flow bench C_d can overstate the real dynamic flow at higher lift, by up to about 20% in one study [S, SAE 820154].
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
