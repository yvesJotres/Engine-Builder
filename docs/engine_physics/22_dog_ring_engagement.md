# 22 — Dog-ring gear engagement: a force balance, not a rule

Owner: physics (`@physics`). Code: `scripts/drivetrain/gearbox.gd` (`Gearbox.dog_gate`, `_request_engagement`,
`tick`, `engagement_state`). Regression: `tests/unit/drivetrain/dog_engagement_test.gd`. Riding evidence:
`tools/probe_dog_engagement.gd` → `reports/gearbox_load_lockout/`.

## 1. The mechanism being modelled

A sportbike gearbox is **constant-mesh**: every ratio pair is always in mesh, and a **dog slider** (dog ring)
on the mainshaft locks one pair at a time. Shifting moves the slider axially on its fork; it does not slide
gears. The slider carries protruding **dogs** that drop into pockets on the target gear. Two things resist the
fork's axial push:

1. **Unseating the loaded dogs.** The gear currently engaged carries the through-torque `T`. Its dog flanks are
   cut at a back-cut angle, so torque wedges the slider *in* (this is why a dog box does not jump out of gear
   under load). The fork must first push against that wedge.
2. **Entering the target dogs against a speed mismatch.** The slider side is clutch-locked to the engine; the
   target gear free-spins at the road speed for its ratio. If they differ, the dog chamfers clash. The fork must
   force the slider past that clash while the clutch holds the slider side to engine inertia.

Engagement happens iff the fork can supply the sum of these two axial forces. This is one equation for up and
down shifts; the asymmetry between them is **derived from geometry and inertial loading direction**, not a rule.

## 2. The force balance

```
F_req = F_wedge + F_clash
engages  <=>  F_req <= F_fork
```

### 2.1 Wedge (exit dogs)

```
phi      = atan(mu)                              # friction angle
alpha    = alpha_drive  if T > 0  else alpha_coast
F_wedge  = |T| / r_dog * tan(alpha + phi)        # only if a gear is engaged (has_exit_dogs)
```

`T` is the torque at the mainshaft, where the dogs sit: the cycle-mean clutch torque (`sim.gearbox_load`, crank
side) times `spec.primary_ratio` (N·m; positive = driving, negative = engine braking). The flank angle switches with the sign of `T`: drive torque loads the back-cut
drive flank, engine braking loads the near-straight coast flank. Neutral has no exit dogs → `F_wedge = 0`.

### 2.2 Clash (entry dogs) and the inertial-direction factor K

```
slip     = w_slider - w_target                   # rad/s at the mainshaft; slider side clutch-locked to engine
K        = 1                          if slip < 0   (DOWNSHIFT)
         = clamp(T / T_ref, 0, 1)     if slip > 0   (UPSHIFT)
F_clash  = c_clash * clutch_engage * |slip| * r_dog * K     # only if target is a gear (has_entry_dogs)
T_ref    = F_fork * r_dog / tan(alpha_drive + phi)
```

`w_target = speed / r_tire * final_drive * ratio(target)`. Neutral has no entry dogs → `F_clash = 0`.

**Why K is asymmetric (first-order, derived — NOT a quickshifter privilege):**

- **Downshift (slip < 0):** the target dogs spin *faster* than the slider. Insertion must spin the clutch-locked
  engine **up** through the tooth contact. Engine inertia resists that acceleration, so at any large mismatch the
  teeth butt and the fork cannot force them past → full clash (`K = 1`) regardless of torque sign. The way through
  is a smaller mismatch (a throttle **blip** raises `w_slider` toward `w_target`) or an unlocked clutch. This is
  exactly why a downshift quickshifter needs a blip and a plain clutchless downshift at high rpm refuses.
- **Upshift (slip > 0):** the target dogs spin *slower*. Insertion **decelerates** the engine side, which the
  engine is already free to do once drive torque is interrupted. While torque still drives the teeth together the
  mismatch butts (`K → 1`); as `T → 0` the chamfers ride and the slider goes in with a bang scaled by the residual
  slip (`K → 0`). `T_ref` is the torque whose drive-flank wedge *alone* reaches the fork budget — derived from the
  same constants, no free parameter. This is why production quickshifters are up-only and work by cutting torque.

`clutch_engage` (0..1) scales the clash: a pulled clutch decouples the slider from engine inertia, so the clash
term collapses and engagement passes. The wedge term uses the actual through-torque, which also falls to ~0 with
the clutch open.

### 2.3 Contact

While `F_wedge > F_fork` the slider has not moved, so it cannot touch the target dogs: the event is `held` (silent).
`clash` is emitted only once the slider can unseat and meets mismatched dogs, either on the press or later in the
same attempt. A `refuse` is the attempt timing out.

### 2.4 Auto-blip downshift

While the ECU is blipping and the exit dogs are free (`F_wedge <= F_fork`), the slider leaves the old gear and waits
in the gap (`gear = 0`, label `-`). The input shaft is then free of the road, so the blip can spin it up to the lower
gear and the ordinary balance lets it in. In the old gear the road speed pins the revs and the shift cannot match.
If it never matches, the attempt times out and the old gear is restored. That is a simplification: a real box can be
left in a false neutral. Manual shifts without a blip keep the old gear until the target engages.

### 2.5 Upshift cut length and the measured load

The dogs only let go once every cylinder has missed, so an upshift cut lasts at least one engine cycle (720 deg), however
short the cut table says: 60 ms at 2,000 rpm. `gearbox_load` is the mean clutch torque over the *last* engine cycle,
refreshed every eighth of a cycle. Over fixed back-to-back cycles a short cut could straddle two and leave the dogs held
by torque that was already gone.

## 3. Constants (all ESTIMATE unless noted; one-line justification)

| Symbol | Value | Status | Justification |
|---|---|---|---|
| `r_dog` (`DOG_RADIUS_M`) | 0.030 m | ESTIMATE | Sportbike mainshaft ~20–25 mm dia; dogs sit just outside → ~30 mm pitch radius. |
| `mu` (`DOG_MU`) | 0.10 | ESTIMATE | Steel-on-steel, oil-bathed boundary contact; same family as wet-clutch mu (0.12), a touch lower. |
| `alpha_drive` (`DOG_DRIVE_ANGLE_DEG`) | 8° | ESTIMATE | Dog rings are back-cut ~5–10° so drive torque wedges the slider in; mid-range. |
| `alpha_coast` (`DOG_COAST_ANGLE_DEG`) | 3° | ESTIMATE | Coast flank near-straight (slight back-cut); the drive/coast geometry asymmetry. |
| `c_clash` (`DOG_CLASH_DAMPING`) | 80 N/(m/s) | ESTIMATE | Chamfer impact momentum ∝ tooth speed; scale anchored to two observable regimes (§4). |
| `F_fork` (`SHIFT_FORK_FORCE_N`) | 300 N | ESTIMATE | Rider foot ~150–200 N × pedal/fork linkage ~1.5–2 → ~300 N at the fork. |
| `SHIFT_ATTEMPT_TIME` | 0.5 s | ESTIMATE | One firm lever press holds the fork ~0.2–0.5 s; a QS cut (50–80 ms) fits inside it. |
| `DOG_COUNT` | 4 | ESTIMATE | Typical 3–6 dogs per ring; used for the clash tooth-passing frequency in the sound synth. |

**Derived (no freedom):** `phi = atan(0.10) = 5.7106°`; `tan(alpha_drive+phi) = 0.24397`,
`tan(alpha_coast+phi) = 0.15321`; wedge coefficient `8.132 N/N·m` (drive), `5.107 N/N·m` (coast);
`T_ref = 36.89 N·m`; clash coefficient `c_clash·r_dog = 2.40 N/(rad/s)`.

## 4. Anchoring the clash scale (no magic tuning)

`c_clash` is one global constant for all bikes, fixed by two observable regimes, not by scenario fitting:

- **Idle engagement from N must pass:** ~1.6 m/s tooth speed → `80 × 1.6 = 128 N < 300 N` fork. ✓
- **~4000 rpm clutchless downshift mismatch must refuse:** ~4.3 m/s → `80 × 4.3 = 344 N > 300 N` fork. ✓

The upshift/QS regime is carried by `K`, **not** by this scale: at zero torque the upshift clash is zero regardless
of `c_clash`. The constant was not retuned to make any scenario pass; the QS upshift initially refused because the
model lacked `K` (it charged full clash at zero torque), and adding the derived inertial-direction factor fixed it.

## 5. Sensitivity / modelling gaps

- The refusal threshold scales linearly with `F_fork` and `c_clash`, and with `tan(alpha+phi)` for the wedge. A
  ±20% change in `F_fork` (240–360 N) moves the loaded-downshift refusal boundary but does not change any of the
  five qualitative behaviours (refuse / clutch-pass / blip-pass / QS-pass / dead-click), because each sits well
  inside or outside the budget. The numbers are engineering estimates, not measured dog-face data.
- **Gap (logged, not fudged):** no measured dog-flank friction, fork-force, or chamfer-impact data exists in the
  project. `mu`, `alpha`, `F_fork`, `c_clash` are ESTIMATEs anchored to regimes and literature ranges. Whole-bike
  shift-feel validation against instrumented measurements is blocked on that data.
- **Native twin scope:** `gdextension/src/gearbox.cpp` / `gearbox_native.cpp` are pure ratio/selector helpers with
  **no torque/slip/clutch state** — the force balance needs live driveline context the native helper does not
  carry, so the gate lives in the GD model layer by design. Ratio parity is covered by
  `tests/unit/engine/gearbox_native_test.gd` (PASSED). `dog_gate` is `static` and context-free so a future native
  engagement twin can be fed the same numbers and parity-grid checked.
- DCT (`dual_clutch`) and synchromesh cars are **not** gated: neither is a rider-forced dog slider. Documented gap.

## 6. Behaviour summary (verified, `reports/gearbox_load_lockout/`)

| Case | Mechanism | Result |
|---|---|---|
| (a) WOT clutchless downshift, non-QS | exit-dog wedge alone > fork | refuses, silent `held` |
| (a2) high-rpm coast, throttle released, clutch out | coast wedge + downshift clash > fork | refuses (508 N vs 300 N) — Yves' exact bug |
| (b) clutch pulled, same moment | clash → 0, through-torque → 0 | engages |
| (c) matched-rpm blip downshift | slip ≈ 0 → clash ≈ 0 | clean engage (intensity 0.021) |
| (d) QS bike WOT clutchless upshift | torque cut → K → 0, wedge → 0 | engages 17 ms into cut at 0.00 N·m (emergent) |
| street drum loaded down from 1st | exit-dog wedge alone > fork | dead click, never neutral |

## 7. References

- Mechanism: constant-mesh dog engagement, shift-fork axial force, dog back-cut — standard motorcycle gearbox
  practice (e.g. Foale, *Motorcycle Handling and Chassis Design*; sportbike service manuals, transmission section).
  Specific flank angles / fork force here are ESTIMATEs within published ranges, not sourced measurements (§3, §5).
- Drivetrain context: `docs/engine_physics/10_drivetrain_and_vehicle_dynamics.md`.
- Source register (researcher-owned): `docs/engine_physics/13_sources.md`.