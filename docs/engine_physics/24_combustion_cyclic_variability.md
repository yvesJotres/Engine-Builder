# 24 — Combustion cycle-to-cycle variability (cyclic dispersion)

Status: implemented, round 2 (card t_ad4aa02f, engine-sound realism gap 2). Both solver twins carry it:
`scripts/engine/cylinder.gd` (GDScript) and `gdextension/src/cylinder_kernel.cpp` (native), with the
PRNG state, the per-cycle factor and the capped sigma in the shared state array so the two paths draw the
identical sequence and a save/load preserves it.

Round 2 ships a **validity-bounded** dispersion (`CCV_SIGMA_MAX = 0.15`) and reports a **measured wall**:
the ~3 % idle pulse-COV target and "no CORE regression" are jointly unreachable inside the Wiebe complete-burn
model. Numbers below are re-derived on the current tree from paired baseline/after renders (workspace `r2_*`).

## Why

A real spark-ignition engine does not burn the same way twice. Successive cycles differ in flame-kernel
development, so peak pressure, IMEP and burn duration scatter cycle-to-cycle. At idle the coefficient of
variation (COV) of the firing pulse is a few percent; the measured Ninja 300 idle recording sits at about
3.6 %. The deterministic Wiebe burn this sim used before produced an identical pulse every cycle (idle pulse
COV ~1.2–1.6 %, the remainder being governor speed drift), which is why the firing harmonics sounded crisp and
mechanical out to ~1.5 kHz where a real idle is smooth. This is gap 2 in `docs/sound_layers.md`.

## The model

The 10–90 burn duration of each firing cycle is multiplied by a factor drawn once per cycle, at intake closing
(the trapped charge is fixed):

    burn_deg_cycle = burn_duration_deg(rpm) * clamp(factor * (1 + eps), 0.5, 1.5)
    factor = clamp(1 + sigma * xi, 0.5, 1.5)
    sigma  = min(ccv_gain * x_residual * (S_L_ref / S_L), CCV_SIGMA_MAX)

`xi` is a zero-mean, unit-variance, **bounded** random variate: the sum of four independent uniform(0,1) draws
minus 2, divided by sqrt(1/3) (Irwin–Hall n=4). It is bounded to about ±3.46, so with the clamp no cycle can
run away — the factor always stays in [0.5, 1.5]. The draw uses a seeded xorshift32 PRNG (Marsaglia), identical
in both twins, carried in the state array as an exact double (< 2^32). `ccv_seed` seeds it; `ccv_gain = 0`
disables the dispersion exactly (factor = 1, the old behaviour).

The dispersion magnitude is physically motivated, not arbitrary noise:

    sigma = min(ccv_gain * x_residual * (S_L_ref / S_L), CCV_SIGMA_MAX)

- `x_residual` is the trapped residual-gas fraction. Cyclic variability in SI engines is dominated by the early
  flame kernel, which is most sensitive to the dilution and temperature of the charge near the plug at ignition;
  more residual means a slower, more variable kernel (Heywood, *Internal Combustion Engine Fundamentals*, 1988,
  §9.6 "Cycle-to-cycle variations"; the idle/high-residual case is where COV is largest).
- `S_L` is the existing Metghalchi–Keck laminar flame speed (`flame_speed_m_s`, doc 07), evaluated at the trapped
  charge temperature, pressure, equivalence ratio and dilution. A faster flame shortens the kernel-development
  window and reduces dispersion; a slow burn (high dilution, lean, cold) increases it. `S_L_ref = 0.40 m/s` is the
  model's ~298 K / 1 atm reference for iso-octane, so the ratio is order unity at a warm stoichiometric charge and
  grows as the flame slows.

### The sigma validity bound (round 2)

At true idle the trapped residual fraction is high (~0.49), which collapses `S_L` to its 0.05 m/s floor and makes
the *uncapped* sigma ~2.3. With `xi` bounded to ±3.46 that pins the factor at 0.5 / 1.5 on most cycles — bang-bang
half/double-duration burns, burn COV ~46 %. That is not cyclic dispersion of a complete burn but a partial-burn /
misfire regime the Wiebe model cannot represent. `CCV_SIGMA_MAX = 0.15` keeps `|sigma*xi| <= 0.52`, so clamp
activation is below ~0.1 % of draws and every cycle is a complete burn with a small duration scatter. This is a
model-validity guard, not a tuning knob: it is the largest sigma that stays inside the complete-burn linearization.

### Mean-work stretch guard — measured INACTIVE (round 2 finding)

`eps = 0.5*kappa*sigma^2`, `kappa = -b*W''/W'`, clamped to `[0, CCV_STRETCH_MAX=0.25]`, was added to cancel the
mean-work bias of the scatter to O(sigma^2). `W(b)` is an ideal-gas work-potential surrogate (Wiebe PDF × isentropic
work potential `1-(V/V_bdc)^(gamma-1)`, 12-node Gauss–Legendre, analytic first/second derivatives).

**Measured (`tools/diagnostics/ccv_stretch_scan.gd`): `W'' < 0` (concave) across the whole firing envelope**, and the
solver's own IMEP-vs-burn-duration fit agrees (`ccv_work_probe`: `c2 = -0.13 kPa/deg^2 < 0`). A concave `W` means
zero-mean scatter *lowers* `E[W]` (Jensen), so the non-negative stretch guard evaluates to **0 everywhere here** —
it is a correct guard that is **inactive** in this concave regime, not an active compensation. This contradicts the
round-1 premise that "efficiency-vs-burn-duration is convex, so scatter raises mean torque". Mean-work neutrality at
the shipped cap is delivered by the small validity-bounded scatter near a work extremum (probe: dIMEP −0.54 %, within
~1 SEM), not by the stretch. A concave-aware (signed-eps) compensation, or removal of this guard, is a flagged
follow-up; the guard is kept because it is harmless (multiplies by 1+0), parity-green, and correct where `W` is convex.

`ccv_gain` is the one calibrated constant (0.6 shipped); the same gain runs every preset, and the residual/flame-speed
terms make the dispersion larger at idle (high residual) and smaller at warm wide-open throttle (low residual, fast
flame) — the correct physical trend. The mean burn-duration law `burn_duration_deg(rpm)` is unchanged by this model (since 2026-12-21 it is also multiplied by `Cylinder.burn_scale` for temperature, pressure and dilution); only its
cycle-to-cycle scatter is added. The exhaust radiation model and the measured IRs are untouched (gap 1 / pass 2).

## Where it lives

- `cylinder.gd`: `CCV_GAIN_DEFAULT`, `CCV_SEED_DEFAULT`, `CCV_SL_REF`, `CCV_FACTOR_MIN/MAX`, `CCV_SIGMA_MAX`,
  `CCV_GAMMA`, `CCV_STRETCH_MAX`, `CCV_GL_T/W`; public `ccv_gain`, `ccv_seed`; `_ccv_next_u()` (xorshift32),
  `_ccv_draw()` (sigma + cap + bounded draw), `_ccv_work_derivs()`, `_ccv_mean_stretch()`. The draw runs in
  `_fuel_charge` for a firing cycle; the factor multiplies `burn_deg` in `_advance_gd`. State slots
  `S_CCV_STATE = 150`, `S_CCV_FACTOR = 151`, `S_CCV_SIGMA = 152` (`STATE_SIZE` was 153 then, 156 now); config slot `ccv_gain`
  (index 31, `CONFIG_SIZE = 32`). Packed/unpacked in `_advance_native`.
- `cylinder_kernel.cpp`: twin constants, `flame_speed_m_s` (ported so sigma is identical), `ccv_next_u32`,
  `ccv_draw`, `ccv_work_derivs`, `ccv_mean_stretch`; the draw runs in `fuel_charge`, the factor multiplies `burn_deg`
  in `advance`. `S_CCV_STATE/S_CCV_FACTOR/S_CCV_SIGMA` in `cylinder_kernel.h` (`S_SIZE` was 153 then, 156 now), `C_CCV_GAIN` (`C_SIZE = 32`).
- Native eligibility: the GD path falls back to script unless the loaded library reports `config_size >= 32` and
  `state_size >= 153` (or `ccv_gain <= 0`), so an old DLL never silently desyncs the dispersion.

## Determinism and parity

The PRNG state rides in the state array, so GD and native draw the same sequence from the same seed and a save/load
replays it. `tests/unit/engine/cylinder_native_test.gd` one-step porting gate is **bit-exact** (worst rel diff 0.0 on
the `draw` and `stretch` variants across cbr150r / zx25r / panigale_v4); the long-run smoke stays within the existing
libm-ULP chaos floor (`ccv_parity_probe` diverges at frame ~11 at ~1e-9 torque — the editor-vs-extension libm floor,
not a formula error). `tests/unit/engine/combustion_variability_test.gd` (12 checks) asserts the variation is present
(burn COV above a floor), bounded (factor clamp), deterministic (same seed → identical sequence), seed-sensitive,
exactly zero at `ccv_gain = 0` on both paths, and pins the concave-work / inactive-stretch finding above.

## Validation (round 2, re-derived on the current tree)

Paired renders via `tools/diagnostics/audio_lab/render_sound.gd` (`solver=live`, measured Ninja IR), baseline
`ccv_gain=0` vs after `ccv_gain=0.6` with `CCV_SIGMA_MAX=0.15`. Baseline renders are **bit-identical** to the round-1
baseline artifacts on all four clips (rig reproduced); the shipped after renders are bit-identical across two
independent runs (determinism). Burst-COV metric: 40–300 Hz Butterworth → Hilbert envelope → 2.5 ms smoothing →
one peak per firing cycle; COV of burst peaks (`ccv_measure.py`, ninja rpm 1400 span 2–6 s, cbr rpm 1385).

| clip | before COV_peak | after COV_peak |
|---|---|---|
| Ninja idle, exhaust mic | 1.25 % | 1.39 % |
| Ninja idle, engine mic | 3.88 % | 3.95 % |
| CBR250RR idle, exhaust mic | 3.89 % | 4.41 % |
| Ninja light rev (span 0.5–6.5 s) | 4.64 % | 4.98 % |

Idle similarity (`similarity.py` CORE / "with timing" / cycle-envelope match), measured Ninja IR:

| condition | before CORE | after CORE | before WT | after WT | cycle before→after |
|---|---|---|---|---|---|
| idle exhaust | 66.4 | 65.9 | 73.3 | 73.5 | 74.3 → 77.9 |
| idle engine | 62.2 | 65.3 | 72.5 | 74.4 | 90.5 → 89.3 |
| light rev | 81.0 | 82.9 | — | — | — |

Mean-work probe (`ccv_work_probe.gd`, imposed 1400 rpm, closed throttle, 8 s, 186 cycles, Ninja 300):

| quantity | gain 0 | gain 0.6 |
|---|---|---|
| mean IMEP | 221.53 kPa | 220.33 kPa (−0.54 %, ~0.85 SEM) |
| burn 10–90 COV | 0.30 % | 14.40 % |
| mean burn 10–90 | 21.29 deg | 21.46 deg |
| IMEP-vs-burn fit c2 | — | −0.13 kPa/deg² (concave) |

Rendered idle speed: baseline 1343 rpm → after 1354 rpm (+11, small). Audio gate: peak −3.5 dBFS, 0 clip samples;
the small DC offset (cbr ~6e-3, rev ~−2e-3) is **present in the gain-0 baseline** — it lives in the radiation/IR
audio path (pass 2 / sibling scope), not introduced by CCV.

Tests green, 0 SCRIPT ERROR: `test_engine` 0 fail; `r1_runner` PASS; `dyno_slip` PASS; `flame_speed` PASS;
`combustion_dilution` 21; `combustion_variability` 12; `cylinder_native` parity bit-exact. `dyno_regression` FAIL is
**pre-existing** (5 bikes, +52/+68 % breathing residuals = gap 4, parked t_0bf4e18f), adjudicated non-blocking in round 1.

## The round-2 wall (measured counterfactual)

The gap-2 target is idle exhaust pulse COV ~3 % (toward the measured 3.6 %) **and** no CORE regression. A sigma sweep
on the current tree (same IR, same metric, paired renders) shows these are jointly unreachable inside the Wiebe
complete-burn model:

| config | idle ex COV | idle ex CORE | idle eng CORE | rev CORE | idle rpm |
|---|---|---|---|---|---|
| gain 0 (baseline) | 1.25 % | 66.4 | 62.2 | 81.0 | 1343 |
| cap 0.15 + stretch (shipped) | 1.39 % | 65.9 | 65.3 | 82.9 | 1354 |
| cap 0.30 + stretch | 2.05 % | 65.2 | 56.3 | 82.7 | 1378 |
| uncapped (round 1, no stretch) | 3.01 % | 64.9 | 59.5 | 84.8 | 1415 |

COV scales slowly with sigma (1.39 % at 0.15 → 2.05 % at 0.30); reaching ~3 % needs sigma ~0.5, i.e. the uncapped
true-idle value (bang-bang, Wiebe-invalid). Raising sigma also drifts idle rpm upward (stretch residual O(sigma^4) +
clamp saturation), and the engine-side CORE is sensitive to that firing-frequency misalignment against the real
~1343 rpm recording on an IR matched to the clean source. **No setting of the single knob holds CORE ≥ 66.4 / 62.2
and exhaust COV ≥ 3 % simultaneously.** The shipped cap 0.15 is the validity-principled choice: mean-work-neutral,
smallest CORE cost (exhaust −0.5), engine-side +3.1 and rev +1.9 CORE improve, cycle-envelope match improves.

Closing the COV gap without regressing CORE needs one of (all out of scope for this combustion pass):
1. a **partial-burn / misfire model** so near-limit idle cycles (high residual, slow flame) can carry large dispersion
   without bang-bang clamping — new physics, flagged gap;
2. **idle-governor mean-work rejection** (coupled idle/ecu change) so the rendered idle speed stays on the recording's
   rpm regardless of scatter-induced torque bias;
3. a **re-matched IR** (pass 2) — the present IR was matched to the clean source, so it penalises the very irregularity
   gap 2 adds. Lead escalates the accept-vs-regress tradeoff to Yves.

## Limits / still unverified

- The sigma law is an engineering parameterisation calibrated to the measured idle COV, not a first-principles
  prediction of cyclic dispersion; the residual and flame-speed dependencies are the physically-supported part.
  A measured per-cycle IMEP/burn-duration dataset would let the gain and the residual exponent be fitted rather than
  calibrated to one number. Logged here, not hidden.
- The draw is i.i.d. per cycle. Real idle dispersion has some temporal correlation (slow drift); a correlated model
  is a possible refinement. The bounded i.i.d. draw is the conservative first pass.
- The mean-work stretch guard is inactive in the concave regime that covers this envelope (see above); whether a
  signed-eps compensation is worth adding depends on the partial-burn / idle-control follow-ups.
- Whole-vehicle turbo validation remains blocked on reference data (charter); this pass is NA idle only.
