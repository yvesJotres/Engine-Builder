# 17 — Pacejka MF 6.2 steady-state tyre (pure longitudinal)

**Status:** implemented, flag default **ON** since 2026-11-20. Coefficient set adjusted per Yves's ruling 2026-11-20
(task t_0707bf3e, relayed by steve): both acceptance points measured GREEN, peak at the documented κ=0.12;
flag-ON regression sweep matched the flag-OFF baseline failure-for-failure.
**Code:** `scripts/sim/wheel.gd` (`pacejka_coeffs`, `_pacejka_Fx`, `tyre_mu`). **Test:** `tests/unit/sim/pacejka_test.gd`.
**Plan:** `docs/NATURAL_FEEL_PLAN.md` Phase 1 Task 1.1. **Validation row:** `docs/physics-validation.md` §5.

## Model

Magic Formula 6.2, pure longitudinal slip, no camber, no combined slip (Pacejka, *Tire and Vehicle Dynamics*,
3rd ed., 2012, Ch. 4 Appendix E, Eq. 4.E1–4.E9):

```
dfz  = (Fz − Fz0) / Fz0                          nominal-load deviation
Dx   = (pDx1 + pDx2·dfz) · Fz                    peak factor (μx·Fz)
Cx   = pCx1                                      shape factor (> 1)
Ex   = pEx1 + pEx2·dfz + pEx3·dfz² + pEx4·sgn(κ) curvature factor
Kxκ  = Fz · (pKx1 + pKx2·dfz + pKx3·dfz²)        slip stiffness, Eq. 4.E9 — carries Fz
Bx   = Kxκ / (Cx·Dx)                             stiffness factor
Shx  = pHx1 + pHx2·dfz                           horizontal shift
Svx  = Fz · (pVx1 + pVx2·dfz)                    vertical shift
Fx0  = Dx·sin[Cx·atan(Bx·κ' − Ex·(Bx·κ' − atan(Bx·κ')))] + Svx,   κ' = κ + Shx
```

`tyre_mu(κ)` returns `|Fx0(|κ|, Fz)| / Fz` when the flag is on and `pacejka_coeffs` is non-empty, else the legacy
`_simple_mu` curve. `grip_force()` and `advance()` route through `tyre_mu`. Static `Wheel.mu(slip)` is unchanged
(the legacy API used by `driven_axle.gd` and existing tests); it now wraps `_simple_mu`.

## Coefficients (plan set + the three ruling changes, example 120/70ZR17 front)

| | | | | |
|---|---|---|---|---|
| PCX1 1.6 | **PDX1 1.05** ← 1.0 | PDX2 −0.05 | PDX3 0 | |
| PEX1 0.4 | PEX2 0 | PEX3 0 | PEX4 0 | |
| **PKX1 25.0212** ← 21.0 | PKX2 10.0 | PKX3 −0.4 | | |
| PHX1 0 | PHX2 0 | PVX1 0 | **PVX2 0** ← 1.0e5 | |
| RBX1 1.0 | RBX2 0 | RBX3 0 | RCX1 1.0 | REX1 0, REX2 0, RHX1 0 |

RBX*/RCX*/REX*/RHX* are rolling-resistance **moment** (My) coefficients in MF 6.2; the simplified pure-Fx form does
not use them. Kept in the dictionary for completeness, not applied.

### Why these three changes (Yves's ruling 2026-11-20)

1. **PDX1 = 1.05** — the plan's own documented peak-μ target (`TYRE_MU_PEAK`, acceptance table). With PDX1 = 1.0,
   Dx = 1.0·Fz caps the whole curve at μ = 1.0 (sine ≤ 1); 1.05 was structurally unreachable. Measured miss of the
   plan-verbatim set: Fx(0.12)/Fz = 0.996859, −5.061 % (re-measured on the current tree 2026-11-20, RED run).
2. **PKX1 = 25.0212 — derived from the documented peak location, not tuned.** For Cx = 1.6, Ex = 0.4 the sine term
   peaks where Cx·atan(g(u)) = π/2 with g(u) = (1−Ex)·u + Ex·atan(u), i.e. g(u) = tan(π/3.2) = 1.496606 →
   u_peak = 1.787230 (bisection, independent Python probe). κ_peak = u_peak/Bx, so κ_peak = 0.12 requires
   Bx = 14.893582, and at dfz = 0, Bx = PKX1/(Cx·PDX1) → **PKX1 = 14.893582·1.6·1.05 = 25.021218**, shipped as
   25.0212 (ΔFx/Fz < 1e-6). Correction to the first report: its "PKX1 ≈ 18.5" estimate inverted the ratio
   (21·0.12/0.136 instead of 21·0.136/0.12·1.05). Measured on the current tree, PKX1 = 18.5 with PDX1 = 1.05 puts
   the peak at κ = 0.1623 and gives Fx(1.0)/Fz = 0.788256, **+5.1008 % — outside the locked band**. It ships a
   miss, so the derived value is used instead. PKX1 = 21 (plan) with PDX1 = 1.05 passes both force points but
   peaks at κ = 0.1430, not the documented 0.12.
3. **PVX2 = 0** — defect fix, ruling-authorized ("1e-5, or set it to 0"). The plan's 1.0e5 made
   Svx = Fz·PVX2·dfz = ±7.5e7 N at dfz = ±0.5 (measured μ ≈ ±5.0e4 in the RED run). 0 removes the vertical shift
   entirely (PVX1 = 0 too): the pure-Fx curve stays symmetric and load-sensitivity lives only in Dx, Kxκ, Ex —
   where MF 6.2 puts it. 1e-5 would also have been safe (Svx = 0.0075 N at Fz = 1500 N) but adds an offset term
   with no documented purpose.

## Assumptions and deviations from the plan sketch

1. **Fz0 = 1000 N** (`Wheel.PACEJKA_FZ0_N`). The plan never defines `dfz` or Fz0. 1000 N ≈ static front load of a
   ~200 kg sportbike. Assumption, not a measured figure. Acceptance points are ratios at dfz = 0, independent of Fz0.
2. **Kxκ carries Fz** (Eq. 4.E9). The plan sketch computes `BCDx = PKX1 + PKX2·dfz + PKX3·dfz²` without Fz, giving
   `Bx = 21/(1.6·Fz)`. At Fz = 1000 N that is Bx = 0.0131 → μ(0.12) = 0.0025 and the curve peaks near κ ≈ 114:
   physically wrong. With the Fz factor the plan set gave Bx = 13.125 and a peak at κ = 0.136. This is a correction
   to the sketch's algebra, not a coefficient change.
3. **Router named `tyre_mu`, not `mu`.** GDScript cannot hold a static and an instance method of the same name;
   static `mu(slip)` is the legacy API with live callers. Same routing semantics as the plan's `mu(kappa)`.

## Measured acceptance (Fz = Fz0 = 1000 N, dfz = 0; GDScript run 2026-11-20, independent Python agrees to 6 dp)

| Point | Target | Band ±5 % | Measured | Delta | Verdict |
|---|---|---|---|---|---|
| Fx(κ=0.12)/Fz | 1.05 | [0.9975, 1.1025] | **1.050000** | **−0.000 %** | PASS |
| Fx(κ=1.0)/Fz | 0.75 | [0.7125, 0.7875] | **0.749898** | −0.014 % | PASS |
| true peak | at κ≈0.12, ≈1.05 | — | μ=1.050000 at κ=0.1200 | location exact | PASS |

Ruling regression checks (in `pacejka_test.gd`, RED on the plan-verbatim set, GREEN on the ruling set):

- Peak location: |κ_peak − 0.12| ≤ 0.01 (grid step 0.0005). Plan set: 0.1360 → FAIL. Ruling set: 0.1200 → PASS.
- Off-nominal boundedness, μ ∈ [0, 1.2] at Fz = 500/1500 N, κ = 0.12/1.0 (blow-up guard, not an acceptance band):
  plan set μ ≈ ±5.0e4 → FAIL; ruling set μ = 1.061133 / 0.799919 (500 N), 1.017645 / 0.710932 (1500 N) → PASS.
  Load sensitivity is physical: peak μ falls with load (PDX2 = −0.05), 1.075 at 500 N → 1.025 at 1500 N.
- Flag-off path: bit-identical to legacy `Wheel.mu` over a slip sweep and through `advance()`/`grip_force()`
  (exact float equality, unchanged from attempt 1).

## PVX2 hazard — RESOLVED by the ruling

The plan's PVX2 = 1.0e5 gave Svx = Fz·PVX2·dfz = +7.5e7 N at Fz = 1500 N (dfz = +0.5), −2.5e7 N at 500 N.
Braking transfers load (`engine_sim.gd:1336-1338`), so dfz ≠ 0 in normal use — flag ON with that set blew the
integrator up. Fixed to PVX2 = 0 per the ruling (see above); the off-nominal regression check now guards it.

## Scope notes

- `driven_axle.gd` (rear drive tyre) is routed through the same flag as of the Task 1.1 follow-up (task t_9f33f769,
  2026-11-20): `_tyre_force` evaluates `Wheel.tyre_mu` / `_pacejka_Fx` at the side's effective load when the flag is
  ON, and the legacy arithmetic verbatim when OFF (bit-identical, exact-float trace test). See "Driven-axle routing"
  below. Front/rear grip models are now consistent under power.
- Dyno sweeps never brake (`engine_sim.gd` `_brake_force` returns 0 with no brake input, :1326-1327; wheel `advance()`
  is only called inside it, :1346-1347), and the golden trace has no brake frames — the flag cannot change dyno or
  golden-trace numbers by construction. Verified by A/B serial sweeps: identical failure sets, flag OFF vs ON.
- Flag-off path is bit-identical to the pre-change behaviour (test asserts exact float equality over a slip sweep
  and through `advance()`/`grip_force()`).
- Flag default **ON** since 2026-11-20: green row + gate record in `docs/physics-validation.md` §5 (measured μ,
  ±5 % tolerances as written, regression output). Rollback without code revert: `physics/pacejka_enabled=false`
  in project.godot.

## Driven-axle routing (Task 1.1 follow-up, task t_9f33f769, 2026-11-20)

Gap closed: `driven_axle.gd` `_tyre_force` called static `Wheel.mu` regardless of the flag, so with the flag ON the
braking wheels used MF 6.2 while the rear drive tyre stayed on the legacy two-parameter curve — front/rear grip
inconsistent under power.

Change (equations only; node lifecycle/wiring untouched, charter §3):

- `_tyre_force(s, effective_load)` is now an instance method with the flag branch. OFF: `signf(s) * Wheel.mu(s) *
  effective_load` verbatim. ON: `signf(s) * _tyre.tyre_mu(s) * effective_load`, where `_tyre` is one `Wheel`
  evaluator carrying the ruling `pacejka_coeffs` (no new coefficients) with `load_n` set to the side's effective
  load immediately before evaluation. `advance()` is synchronous, so no state races.
- Fz for the MF evaluation is the axle's already-computed `effective_load = grip[i] * load_n[i]` — the MF load
  sensitivity (Dx = (PDX1 + PDX2·dfz)·Fz) now applies to the drive tyre. Measured through the axle: μ(0.12) =
  1.061133 at 500 N, 1.017645 at 1500 N (matches `pacejka_test` off-nominal values exactly).
- Pure Fx only; combined slip remains out of scope (plan Task 1.1 simplification).

Deliberately unchanged: the stick/slip decision cap still uses `Wheel.TYRE_MU_PEAK` (1.05) under both flag states.
At Fz0 the MF peak μ is exactly 1.05, so the cap coincides with the MF peak at nominal load; off-nominal it differs
by the load sensitivity (≈ +1.1 % at 500 N, −1.7 % at 1500 N). Keeping the cap flag-independent preserves flag-off
bit-identity and adds no new decision boundary; noted as a simplification, not a fitted constant.

Bit-identity proof (`tests/unit/sim/driven_axle_pacejka_test.gd`): a 600-step trace of both differentials on split
grip (4000 N vs 800 N effective), captured on the UNTOUCHED tree with the flag OFF, replayed with exact float
equality — stuck hold, spin-up, spin-down through zero into engine braking, weak-side re-stick, post-re-stick hold.
The trace floats are embedded as raw float64 bytes (base64): GDScript decimal-literal parsing measured 1-ulp lossy
(`102.03211486205527` parses to the neighbour double), so decimal fixtures cannot prove bit-identity. The capture
probe was verified deterministic across processes (byte-identical repeat runs). Flag ON: exact equality with
`signf(s) * tyre_mu(s) * (grip*load)` at every slipping step of both differentials (slip sampled pre-step, as
`advance()` evaluates it), plus grid, load-sensitivity, odd-in-slip, zero-load and live-toggle checks.

## References

- Pacejka, H. B., *Tire and Vehicle Dynamics*, 3rd ed., Butterworth-Heinemann, 2012 — Ch. 4, Appendix E (MF 6.2),
  Eq. 4.E1–4.E9. (Book source; `@researcher` owns `13_sources.md` — entry to be added there by him.)
- `docs/NATURAL_FEEL_PLAN.md` Task 1.1 — coefficient set and acceptance targets (Yves's plan).
- Yves's ruling 2026-11-20 via steve, task t_0707bf3e comment thread — PDX1 → documented 1.05, PVX2 defect fix,
  PKX1 to place the peak at the documented slip; flag ON gated on a green `physics-validation.md` row.
- Legacy curve: `scripts/sim/wheel.gd` pre-change `mu()`; textbook peak slip 10–15 %, locked ≈ 70 % of peak.
