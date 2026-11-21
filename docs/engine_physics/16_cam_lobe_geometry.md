# 16. Cam-lobe geometry and valvetrain engineering

[Index](README.md) · Research checked 2026-11-16

**[D]** derived below; **[P]** inspected primary educational/software source; **[U]** needs measured engine data. Geometry, prescribed motion and dynamic contact are separate questions.

## 16.1 Specify the motion before the surface

A four-stroke cam makes one revolution per two crankshaft revolutions. If phi is crank angle, theta=phi/2+phase; both must use consistent signs and units. A 240-degree crank event is 120 cam degrees. A symmetric event's opening and closing checking points are at +/-60 cam degrees from its centre, hence D_crank/4.

Distinguish valve lift, follower displacement and cam rise. A rocking follower generally has a changing transmission ratio: G(theta)=dL_valve/dL_contact. A constant lever ratio is only an approximation. A duration quoted at 0.050 inch means 1.270 mm at the specified measurement point; tappet versus valve measurement, checking lash and rocker ratio must be recorded. Seat-to-seat duration is a different quantity.

Primary reference: [CMU, Chapter 6: Cams](https://www.scs.cmu.edu/~rapidproto/mechanisms/chpt6.html) distinguishes pitch/working curves, follower configurations and inversion as the construction method. It supplies general mechanism principles, not motorcycle dimensions. [P]

## 16.2 Derivatives and units [D]

Let s(theta) be displacement in metres, theta in **cam radians**, omega=dtheta/dt and alpha=domega/dt.

- velocity: v=omega s'
- acceleration: a=omega² s''+alpha s'
- jerk: j=omega³ s'''+3 omega alpha s''+(dalpha/dt) s'

At constant speed, the extra terms vanish. Cam omega=pi*N_crank/60. Doubling crank RPM multiplies velocity by 2, acceleration by 4 and jerk by 8 for an unchanged displacement program. Degrees must be converted before interpreting derivative magnitudes.

A smooth-looking lift plot can hide discontinuous derivatives. A half-sine pulse joined to dwell has a velocity step at the seat. A raised-cosine pulse has zero endpoint velocity but a finite acceleration step against dwell. Piecewise-linear measured samples do not define a smooth acceleration program.

[METU OpenCourseWare, basic cam motion curves](https://ocw.metu.edu.tr/pluginfile.php/6467/mod_resource/content/4/ch8/8-3.htm) discusses transition discontinuities, polynomial boundary conditions and alternative motion laws. [P] A quintic can match displacement, slope and curvature at its ends, but does not automatically make jerk continuous, prevent overshoot or ensure manufacturable curvature. Checking derivatives and monotonicity remains necessary. Do not select a polynomial merely because its order is high.

**Measured joins of the shipped CAM_CARD law (2026-11-21, `reports/cam_accuracy/probe_accuracy.log`).** The law is a raised-cosine flank joined to a quintic seat ramp at the 0.050 inch (1.270 mm) check point, matched to displacement, slope and curvature — i.e. **C2**. One-sided numeric derivatives on `Cylinder.valve_lift` confirm velocity and acceleration are continuous to numerical precision at all four joins (seat open/close, check open/close): |Δv| ~ 3–5e-12 m/deg, |Δa| ~ 4e-12–4e-11 m/deg². **Jerk is not continuous.** Analytic one-sided jumps: seat ≈ 2.43 (RR-R), 2.66 (CBR250RR IN), 3.05 (CBR250RR EX) m/cam-rad³; check ≈ ±1.91 (RR-R), ±2.19/±2.55 (CBR250RR IN/EX) m/cam-rad³. At redline (cam ω = πN/60) the seat jerk step is ≈ 1.0–1.2e9 m/s³. This is inherent to a C2 cosine+quintic construction, not a coding error. Making it C3 (a septic ramp that also matches jerk) would change the ramp lift law and therefore the breathing program — forbidden without approval and a dyno re-validation. It is carried as a documented modelling gap (jerk discontinuity at the joins), not detuned away. [D]

## 16.3 Surface synthesis depends on the follower [D]

**Radial knife edge, zero offset:** r(theta)=Rb+s(theta). This simple polar formula does not generally apply to a bucket or a finger follower.

**Translating flat face:** choose a cam-fixed normal n=(cos theta,sin theta), tangent t=(-sin theta,cos theta), and support distance h=Rb+s. The moving face is the line p dot n=h. Its envelope additionally satisfies p dot t=h', obtained by differentiating that constraint. Therefore:

p(theta)=h n+h' t

The signed local radius of curvature is rho=h+h''. A positive rho is required for the intended external convex contact; a zero/negative value signals a singular or incompatible part of the requested envelope. A finite bucket must also contain the contact's lateral travel, proportional to h', throughout the cycle. The ideal frictionless translating flat follower has zero pressure angle even though contact slides laterally.

A reconstruction check is s_recovered(theta)=max_over_profile[p dot n(theta)]-Rb. Matching prescribed lift numerically is stronger evidence than matching lobe height or nose radius.

**Inline translating roller:** construct the roller-centre pitch curve with r_p=Rb+R_roller+s, then offset inward by R_roller along the pitch curve's normal. Do not subtract the roller radius along a radial ray on the flank. Here tan(pressure_angle)=s'/r_p. For the polar pitch curve,

rho_p=(r_p²+r_p'²)^(3/2)/(r_p²+2 r_p'²-r_p r_p'')

For a convex external offset, rho_surface=rho_p-R_roller; positive clearance against undercutting must be checked. Offset followers require their own geometry.

**Oscillating finger/rocker:** locate the fixed pivot, contact pad geometry and valve axis. Derive rocker angle from valve displacement, transform the pad at every angle into the cam frame, and solve the envelope/tangency condition. Neither a translating-bucket formula nor a constant radius addition establishes correct contact for a finger.

COMSOL's [cam-follower example](https://www.comsol.com/blogs/how-to-model-a-cam-follower-mechanism/) distinguishes prescribed geometric contact from checking whether a spring can maintain it. Its simple polar construction example explicitly uses a knife-edge radial follower. [P]

## 16.4 Dynamics and strength [D/U]

With displacement positive in the opening direction, a one-degree-of-freedom valve balance can be written F_contact=m_eff*a+F_spring+c*v+F_gas, with every force and effective mass referred consistently to that coordinate. In a constrained-motion calculation a negative required compressive contact force means the imposed trajectory is not dynamically attainable without separation. Rocker inertia and geometry add terms; this simple balance is not a complete valvetrain model.

Spring force may start as F_preload+k*s, but seat load, open load, installed height, coil bind, fatigue, surge and damping need verification. Spring ends touching seats in a drawing does not prove contact retention or absence of valve bounce. A single natural-frequency estimate sqrt(k/m)/(2*pi) is only a screening calculation.

Ideal cam torque follows power: T_cam=F*s' for a translating load at constant geometry, or sum(F_valve*dL_valve/dtheta) in a general rigid mechanism. Springs store and return energy; contact friction, hysteresis and oil drag dissipate it. Do not treat all peak spring work as a permanent engine loss.

For ideal elastic line contact, b=sqrt(4 F' R*/(pi E*)) and p0=2 F'/(pi b), where F' is force per contact width, 1/E*=(1-nu1²)/E1+(1-nu2²)/E2, and R* is the signed effective contact radius. These Hertz relations do not include edge loading, lubrication, roughness, coating failure or finite-width effects.

The [COMSOL valve-opening model](https://doc.comsol.com/6.4/doc/com.comsol.help.models.mbd.radial_cam_follower/radial_cam_follower.html) evaluates connection force and spring stiffness for its particular assembly. Its stiffness examples are not stock motorcycle coefficients. [P]

## 16.5 Evidence needed for an engineered engine profile

Need: measured valve/tappet lift versus clearly identified angle, lash convention, base circle, rocker pivot and pad/roller geometry, valve axis, effective masses/inertias, spring installed-height/load data and maximum RPM. Manufacturing additionally needs material, heat treatment, finish, lubrication, contact width, tolerances and fatigue limits. Photos and catalogue drawings identify construction but usually cannot supply these dimensions.

Acceptance: reconstruct the prescribed lift from the generated surface; check contact remains inside the follower; inspect velocity/acceleration/jerk at every join; check curvature/undercut, static clearances and dynamic contact/load limits; verify at measured tolerances and sample resolution.

## Numerical illustration

Reproducible research script and figure: ../../reports/cam_geometry_study/check_geometry.py and cam_geometry_study.png. Synthetic flat-face case: Rb=20 mm, peak lift=4 mm, full event=160 cam degrees, s=L*cos(pi*theta/beta)^4 within the event, zero otherwise. This is not a measured bike cam.

The radial-addition contour gives 0.713426 mm maximum flat-follower lift error; the envelope recovers lift within 0.000002244 mm on the chosen sampling grid. Minimum rho=3.75 mm. This verifies the geometric distinction, not production feasibility or an engine's power.

## 16.6 Implemented moving-face construction (2026-11-16) [D/U]

`scripts/model/engine/cam_profile.gd` now constructs a convex external surface by intersecting the sampled follower half-planes, p dot n <= h. This is a discrete implementation of the moving-face envelope in section 16.3 (CMU inversion principle), rather than ATG's roller construction. It samples 720 poses per cam revolution, at one crank degree intervals. The geometry test additionally checks half-sample poses. Tolerance is 0.001 mm; it is a numerical acceptance tolerance, not a fitted physical coefficient.

For a bucket, in the lobe's UV coordinates (mapped to bank coordinates as y=v, z=-u), n=R(-theta)(0,-1), h=Rb+s and theta=direction*phi/2. For the current illustrative rigid finger, let sigma be the pivot side, ell=24 mm and pad thickness t=2 mm. The existing valve-tip constraint gives:

alpha=atan2(-sigma*ell,-(s+t))+sigma*acos(-t/sqrt((s+t)^2+ell^2))

The fixed pivot relative to the cam is P=(-sigma*ell,-Rb). The pad normal is n_bank=R(alpha)(0,-1); transform it to the cam frame with n=R(-theta)*n_bank and set h=n_bank dot P. Clip by those planes. The generator and animation share the same alpha calculation and finger length. These dimensions describe the existing illustrative mesh, **not measured Honda hardware**. Honda's release supports finger actuation only, as discussed in section 16.5 and the research report.

For each pose compute the support `support=max(p dot n)` on the resulting polygon and the signed error `e=h-support`. Split it into two physically distinct quantities:

- **overshoot** `gap=max(support-h)+`: the polygon bulging past a prescribed face half-plane. A correct convex envelope lies inside every half-plane, so this is ~0 (measured ~3e-6 mm across all presets). It is the construction-fidelity metric and the validity tolerance applies to it.
- **undercut** `max(h-support)+`: the lift the motion program requests beyond the convex envelope. A flat-faced follower cannot deliver it where the program flank radius `rho=Rb+s+s''` is negative — this is textbook cam undercut (Norton, *Design of Machinery*, flat-face follower / undercutting; CMU ch.6 inversion). It is reported as a spec diagnostic, **not** a construction failure, and is never faked away.

Also report `min_rho=min(Rb+s+s'')` (central difference on the lift table, cam-rad), the pressure angle (translating bucket face is axial, PA=0; finger pad tilts by `alpha`, so PA=max|alpha|), and transform the support point back into the follower frame to obtain the contact travel `[min_contact,max_contact]`. The follower face is then **derived from the measured travel**: `face_min=min_contact-margin`, `face_max=max_contact+margin` (margin 0.5 mm). These are planar, sampled checks; they do not certify axial edge loading, all engine clearances, tolerances or dynamic contact. Finite or curved pads with a different contact topology need their own measured mechanism and local-contact treatment.

EngineModel computes and caches each intake/exhaust/finger-side result during build; update_crank changes only transforms. **Validity** is `gap <= CONTACT_TOL` (overshoot within tolerance) AND `pressure_angle_deg <= PA_LIMIT` (30 deg) AND contact travel inside the derived face `[face_min,face_max]`. A validated profile uses the convex-envelope polygon and carries `contact_validated=true`. The schematic fallback (`_schematic_lobe_outline`, `contact_validated=false`, push_warning 'remains schematic') now fires only on a genuine construction overshoot or pressure-angle violation — neither occurs for any shipped preset. Undercut is reported separately and does **not** invalidate the cam: the convex envelope is the realizable surface, and the non-convex portion of the requested program is physically undeliverable by a flat face. No lift, timing, base radius or simulation coefficients were changed; `Cylinder.valve_lift` (the breathing program) is untouched, so the dyno result is unchanged by this geometry work.

The previously reported "stock gate failures" — CBR250RR 2020 0.1789/0.2034 mm (intake/exhaust), ZX-25R 0.2829/0.3584 mm, RR-R 1.9048 mm — are the **undercut** of the requested MGI cam-card program (0.050 inch check lift, 1.14 seat-to-050 ratio, raised-cosine flank), not construction errors. That program is non-convex: its seat ramp and nose carry `rho<0` (min_rho -121 to -290 mm across the bikes), so a flat face realizes only its convex envelope and the undercut lift is physically lost. The earlier "RR-R support 39.10 mm vs 30 mm pad" was the illustrative pad being undersized; the face is now derived from the measured travel (RR-R ~26 mm wide) and contains the contact. Redesigning the program to be fully realizable (trapezoidal acceleration) was explored and rejected: it shifts curtain area +6 to +18% and is infeasible on 16/46 lobes, which would detune the breathing match — forbidden. The honest resolution is to realize the convex envelope and report the undercut as a modelling gap, leaving breathing untouched.

## 16.7 Acceptance results (2026-11-20) [D]

Generic, spec-driven, verified headless (Godot 4.7.2). Logs in `reports/cam_implementation/`.

- **Validity across all presets:** `probe_validity.gd` synthesizes every shipped preset (52 intake/exhaust/finger-side lobes). All `valid=true`; construction overshoot `gap` ~3e-6 mm (<< CONTACT_TOL 0.001 mm); every polygon convex (positive flank curvature of the realized envelope); contact travel inside the derived face. `validity_all_presets.log`: rows=52 failures=0.
- **Zero schematic warnings:** `probe_build.gd` builds the full EngineModel for the representative set (5 dyno bikes + RR-R finger + ZX-25R + CBR250RR). `build_all_presets.log`: 0 'remains schematic', all cached profiles valid.
- **Undercut / curvature / pressure-angle diagnostics:** RR-R finger undercut 1.905 mm, min_rho -143.6 mm, PA 22.3 deg (< 30); bucket bikes undercut 0.11-0.35 mm, PA 0. Reported, not hidden.
- **Numerics gate green:** `closed_cylinder_energy_test` PASS (energy conserved, closed cylinder); `intake_conservation_test` PASS (mass conserved); `cylinder_native_test` PASS (native/script agreement).
- **Dyno: zero regression.** `dyno_after.log` mean |error| 13.4 / 4.3 / 12.2 / 24.7 / 24.4% is byte-identical to `dyno_baseline.log` (diff empty). Breathing was not touched. The dyno gate itself is **pre-existing red** (4/5 bikes outside the +/-5% band) — a breathing-model gap orthogonal to cam geometry, logged in `docs/physics-validation.md` row 14. It is not made green by this geometry task and was not detuned to pass; closing it requires separate breathing-model work (and reference data), not a cam change.
- **Regression test:** `tests/unit/engine/cam_profile_realizable_test.gd` asserts validity, reconstruction fidelity, contact-in-derived-face, PA limit, convex polygon, preserved peak lift / seat event, and the undercut diagnostic for representative bucket + finger specs. `cam_profile_geometry_test.gd` updated: the stock incompatibility assertion now reads `undercut > 0.002` (refined metric; same intent).

Sources: Norton, *Design of Machinery* (flat-face follower envelope, undercutting); CMU ch.6 (inversion construction, already cited 16.1); METU OCW cam motion curves (16.2). The MGI 0.050 inch / 1.14 convention is the shipped cam-card spec, not a measured factory profile.

Synthetic feasible cases reconstruct face contact to <0.00027 mm, and actual inclined model transforms with an explicitly illustrative 0.5 mm lift give <0.000024 mm error through a cycle. Those checks prove implementation geometry, not a stock-engine profile. Resolve stock hardware using measured base radius, pivot and pad curvature/span plus valve/tappet lift versus crank angle and lash convention. Spring forces and dynamics remain unimplemented pending measured loads/masses, as required in section 16.5.

## 16.8 Metric split: "constructible" ≠ "breathes the spec lift" (2026-11-21) [D]

`valid==true` certifies only that the **convex envelope is constructible** (overshoot `gap` ≤ tol, pressure angle ≤ limit, contact inside the derived face). It does **not** certify that the engine breathes the programmed lift. A flat face realizes only the convex envelope of the motion program, so the **drawn lobe delivers `env_peak_lift`** while the **simulation breathes `peak_lift`** (`Cylinder.valve_lift`, untouched). `cam_profile.gd` now reports the split as machine-readable diagnostics so the two claims can never be silently conflated: `env_peak_lift`, `prog_peak_lift` (pad-displacement program peak for a finger, valve lift for a bucket), `lift_area_loss_frac`, `max_loss_crank_deg`, plus the realized curvature `rho_nose` / `min_rho_env` (§16.9). Regression: `tests/unit/engine/cam_profile_accuracy_test.gd`. Evidence: `reports/cam_accuracy/verify_production.log` (production API only).

Measured split (default geometry, Rb = 12 mm illustrative):

| Lobe | prog peak (mm) | env peak (mm) | max undercut (mm) | pad-lift-area lost | where |
|---|---|---|---|---|---|
| RR-R finger IN/EX (both sides) | 8.207 | 7.480 | **1.905** | **13.2 %** | flank + nose, whole event |
| CBR250RR 2020 IN / EX | 8.0 / 7.5 | 7.892 / 7.373 | 0.179 / 0.203 | 0.72 % / 0.94 % | seat ramps; nose −0.11 mm |
| Ninja 300 IN / EX | 6.0 / 5.0 | 6.000 / 5.000 | 0.281 / 0.352 | 0.71 % / 1.20 % | seat ramps; nose preserved |
| YZF-R1M IN / EX | 9.7 / 8.8 | 9.632 / 8.794 | 0.115 / 0.142 | 0.32 % / 0.19 % | seat ramps; nose −0.07 mm |
| CBR250RR SP QS IN / EX | 6.0 / 5.0 | 6.000 / 5.000 | 0.272 / 0.344 | 0.68 % / 1.14 % | seat ramps; nose preserved |

**Acceptability statement (item 1, leader addendum run 36).** For the **bucket** bikes the loss is ramp-localized (≤ 0.36 mm) with the nose preserved to ≤ 0.11 mm and ≤ 1.2 % of pad-lift area: acceptable for the generic foundation, documented as a modelling gap. The breathing sim uses the program, so the dyno is unaffected (§16.7 zero-regression). For the **RR-R illustrative finger** the 1.905 mm / 13.2 % loss is **not** acceptable as an accuracy claim — the drawn lobe cannot deliver the program. The cause is geometric, not the lift law: the illustrative `finger_turn` puts the valve tip **on the cam axis** (pivot→valve == pivot→cam == 24 mm), which is not Honda's shaft-pivoted finger.

**Reconciliation (not a detune).** The sourced two-lever finger (brief `t_45c3de4e` §2.2 ESTIMATE: pivot→cam a = 18–24 mm, pivot→valve b = 30–38 mm, ratio ~1.6–1.8 [16]) is implemented as an **opt-in** law `finger_turn_lever(lift, side, pivot_valve)` and `from_spec(..., pivot_cam, pivot_valve)`. With a = 20 mm, b = 34 mm the RR-R undercut collapses **1.905 → 0.209 mm**, pad-lift-area loss **13.2 % → 1.5 %**, pressure angle **22.3° → 16.3°**, nose preserved (env 5.100 vs prog 5.120 mm pad displacement), `valid=true`, contact inside the derived face. The **valve lift program is unchanged** — this corrects the follower geometry, it does not detune breathing. Regression: `tests/unit/engine/cam_profile_lever_test.gd` (also asserts the default path stays at ~1.905 mm, i.e. the opt-in is inert). The default `from_spec`/`synthesize`/`finger_turn` path is **bit-identical** (builder's ride/animation is coupled to `finger_turn`/`FINGER_LENGTH`); switching the drawn RR-R hardware to the lever law is a builder decision (§16.10 handoff). The a/b values are ESTIMATE, not measured Honda dimensions; the lobe lift they imply (~5.1 mm pad peak for 10 mm valve) sits just below the brief's rough 5.6–6.3 mm because the plane-support transmission differs from the contact-drop ratio by the pivot-offset term — consistent geometry, flagged for measured confirmation.

## 16.9 min_rho sign convention and the Hertz-relevant radius (2026-11-21) [D]

Two distinct curvatures must not be conflated (item 2, leader addendum):

- **`min_rho` (program)** = min(Rb + s + s'') on the lift table, cam-rad. The shipped cam-card program carries **negative** values (−121 to −290 mm across the bikes), concentrated in the **seat ramps**: this is the **concave flank of the lift LAW**, the textbook undercut driver. Negative here is *expected* for this program and is **not** a construction failure. It is the lift the flat face cannot deliver (§16.8).
- **Realized envelope curvature** `rho_env = h_env + h_env''`. The drawn polygon is **convex by construction** (every consecutive edge turn has the same sign; asserted for all 52 lobes in `cam_profile_realizable_test.gd`). In the continuous limit rho_env ≥ 0. Sampled `min_rho_env` shows small negatives — bucket −0.05 to −0.13 mm (central-difference noise at chords/corners), finger −112 mm at the dwell-to-ramp bridge **kink** (a genuine envelope vertex, where curvature is singular). These are discretization/corner artifacts of a convex polygon, not concave flank.
- **`rho_nose` (realized nose radius)** is the quantity Hertz contact (§16.4) actually needs — a **positive effective radius R\*** at the contact, never the program's negative `min_rho`. Measured: RR-R finger **+4.1 mm** (smooth convex arc, healthy); Ninja 300 +1.7/+3.6 mm, CBR250RR SP QS +2.9/+4.7 mm (convex arc retained). CBR250RR 2020 +0.012/+0.002 mm, YZF-R1M −0.009/−0.026 mm, V4 sourced −0.015/−0.021 mm are **≈ 0**: the global convex envelope bridges the deep ramp concavity across the nose, realizing it as a **chord/corner** rather than a smooth arc. The tiny negatives are central-difference noise around rho = 0 (a polygon vertex has zero support-curvature), **not physical concavity** — the polygon remains convex. A chorded/cornered nose is a small-effective-radius stress concentrator and a finish/manufacturing concern, carried as a modelling gap pending measured nose geometry (a larger base circle or a convex program would restore an arc, but both change hardware/breathing and need sourcing/approval). [D]

## 16.10 Sourced geometry divergences and data ownership (2026-11-21) [U]

Per-engine sourced lift/timing from brief `t_45c3de4e` were previewed **in memory** (`reports/cam_accuracy/verify_production.log`), **not** written to preset JSON. Divergences that must be resolved before wiring:

- **Ducati Panigale V4 lift ~2× low.** Preset `intake_lift_mm`/`exhaust_lift_mm` = 6.0/5.0; sourced (dePrato teardown [14], brief §4.1) = **12.40/10.80 mm**. Sourced duration 255.5/267°, centres 469.75/253.5°. Preview with sourced values: `valid=true`, but bucket-approx undercut IN 2.34 mm (env peak 10.06 vs prog 12.40 mm, 12 % area lost), EX 0.83 mm. The V4 is **desmodromic** (opener finger above the valve tip, closing fork below the retainer collar; rocker ratio ≈ 1.0–1.1, lobe lift ≈ valve lift, brief §4.2). The bucket approximation overstates undercut; the desmo opener geometry is **pending sourcing** (item 4) and is not yet modeled.
- **RR-R intake included-angle semantics.** Honda quotes per-side valve angles (9°/11°) vs dePrato's 25.5° total included angle (brief line 153). The drawing must not conflate per-side with included; this is a builder view concern, flagged not edited.
- **RR-R timing.** Preset vs HRC-source duration/centre diverge (preview 246/237°, centres 465/250.5°); with the two-lever law the undercut stays ≤ 0.46 mm, `valid=true`.

**Data ownership (charter §3).** `assets/engines/*.json` preset wiring is `@builder`'s; the physical parameters and derived quantities inside them are mine. **No preset JSON was edited this card.** Changing V4 lift to 12.40/10.80 (and the duration/centre divergences) is a data-ownership decision for `@steve` to route — it changes breathing and would move the dyno, so it cannot be a silent edit. Handoff to `@steve`: (a) builder drawing switch to the opt-in two-lever RR-R hardware (`from_spec(..., pivot_cam, pivot_valve)`), coordinated with `engine_model.gd` ride/animation (`t_14391e12`); (b) V4/RR-R preset lift/timing reconciliation against the brief, with dyno re-validation; (c) V4 desmodromic opener/closer geometry sourcing.

Sources: brief `t_45c3de4e` (`research_notes/valvetrain_geometry_brief.md`) §2.1/2.2/4.1/4.2, [14] dePrato V4 teardown, [16] lever/rocker-ratio definition; Norton *Design of Machinery* (undercut, flat-face envelope); CMU ch.6 (inversion); METU OCW (motion-law joins). a/b finger levers and V4 lobe lift are ESTIMATE, not measured factory dimensions.
