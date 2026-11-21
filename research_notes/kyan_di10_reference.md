# Kyan Motors DI-10 and Aalampour flat-plane V8 — reference engine data

**Author:** @researcher
**Date:** 2026-11-14
**Status:** brief, not yet accepted by @steve
**Sources:** kyanmotors.com (primary, designer's own site); aalampour.com (primary, designer's own site)
**Proposed merge target:** `docs/competitor_analysis.md` (reference-data section) or `docs/engine_sim_build_reference.md` (needs @builder) — @steve to rule.

---

## Summary

Two bespoke, naturally aspirated, high-revving engines designed by one person (Joshua Kyan Aalampour) are useful as **reference geometry and valvetrain data** for the simulator. Neither is a motorcycle, and neither is a competitor product, but both publish enough primary geometry to check the sim's crank kinematics, valvetrain limits and intake-tuning assumptions:

1. **DI-10 "Dies Irae"** — 3.0 L 90° V10, 868 hp, 19,000 rpm, 100.7 kg dry, **pneumatic (nitrogen) valve return**, variable-length intake trumpets. Extreme specific output and valvetrain acceleration make it a useful upper-bound case for high-rpm NA breathing and valve float.
2. **NA flat-plane DOHC V8** — 5.0 L, 96 mm bore / 86 mm stroke, 142 mm rod, fully parametric (51 user parameters, 1,124 timeline features), with derived geometry (deck height = throw + rod + compression height) and published mean piston speed / peak piston acceleration.

Both are design studies, not production engines: the DI-10 is "in development and not currently offered for sale", and the V8 is a CAD/verification exercise. Treat every figure as **design intent, not measured output**, unless the page states a test.

---

## Evidence

| # | Claim | Citation | Access date |
|---|-------|----------|-------------|
| E1 | DI-10: 868 hp, 100.7 kg dry, 19,000 rpm redline | https://kyanmotors.com/ | 2026-11-14 |
| E2 | DI-10: 97 mm bore, 40.57 mm stroke, 2,998 cc, 90° bank | https://kyanmotors.com/ | 2026-11-14 |
| E3 | DI-10: 41.2 mm titanium intake valves, 15.5 mm intake lift | https://kyanmotors.com/ | 2026-11-14 |
| E4 | DI-10: 40 pneumatic valve units, 4 gear-driven camshafts; nitrogen return; cam peak acceleration >8,000 g | https://kyanmotors.com/ | 2026-11-14 |
| E5 | DI-10: piston acceleration 9,700 g at TDC at 19,000 rpm | https://kyanmotors.com/ | 2026-11-14 |
| E6 | DI-10: variable-length intake trumpets, 44 mm max travel, 5 per bank, hydraulically moved; "outlawed by Formula 1's 2006 engine rules" | https://kyanmotors.com/ | 2026-11-14 |
| E7 | DI-10 in development, not for sale; founder is a composer/physicist (UC Berkeley), self-taught engineer | https://kyanmotors.com/ | 2026-11-14 |
| E8 | V8: 96 mm bore, 86 mm stroke, 4,980 cc, 90° bank, 142 mm rod, rod ratio 1.651, bore/stroke 1.116, deck 214 mm, compression height 29 mm, throw 43 mm, bore spacing 106 mm, CR 12.5:1 target | https://aalampour.com/engineering/flat-plane-v8 | 2026-11-14 |
| E9 | V8: 4 cams, 32 valves (Ø36 in / Ø30 ex, 12 mm lift), timing chain 14T crank / 28T cam = 2.000 | https://aalampour.com/engineering/flat-plane-v8 | 2026-11-14 |
| E10 | V8: at 9,000 rpm, mean piston speed 25.8 m/s, peak piston acceleration ~5,100 g; interference-verified over full 720° | https://aalampour.com/engineering/flat-plane-v8 | 2026-11-14 |
| E11 | V8: 51 user parameters drive 1,124 timeline features; deck height derived as r + l + hc = 43 + 142 + 29 = 214 mm | https://aalampour.com/engineering/flat-plane-v8 | 2026-11-14 |
| E12 | V8: flat-plane crank, throws 0/180/180/0, 5 mains; secondary imbalance accepted for the sound | https://aalampour.com/engineering/flat-plane-v8 | 2026-11-14 |

---

## DI-10 spec sheet (as published)

| Field | Value | Note |
|-------|-------|------|
| Configuration | 90° V10, DOHC, 40 valves | 4 gear-driven camshafts |
| Displacement | 2,998 cc | derived below, matches |
| Bore × stroke | 97 mm × 40.57 mm | oversquare, short stroke |
| Power | 868 hp | peak rpm not published |
| Dry weight | 100.7 kg | |
| Redline | 19,000 rpm | |
| Intake valves | 41.2 mm titanium | |
| Intake lift | 15.5 mm | |
| Valve return | pneumatic (nitrogen) | 40 units; no coil springs |
| Valve acceleration | >8,000 g peak | cam profile at 19,000 rpm |
| Piston acceleration | 9,700 g at TDC | calculated, at 19,000 rpm |
| Intake | 5 variable-length trumpets per bank | 44 mm travel, hydraulic |

**Derived checks (my arithmetic, not from the page):**
- Displacement: π/4 × 97² × 40.57 × 10 = 2,998,040 mm³ ≈ 2,998 cc. Matches the published figure.
- Mean piston speed at 19,000 rpm: 2 × 0.04057 × 19000/60 = 25.7 m/s.
- Peak piston acceleration at TDC: ω²·r·(1 + r/l). With r = 20.285 mm, ω = 1989.7 rad/s, ω²r = 80,300 m/s² = 8,186 g. The published 9,700 g implies (1 + r/l) = 1.185, i.e. r/l ≈ 0.185, rod length ≈ 110 mm. **Rod length is not published**, so the 9,700 g figure is consistent but not independently verifiable from the page.

---

## Flat-plane V8 spec sheet (as published)

| Field | Value |
|-------|-------|
| Configuration | 90° V8, DOHC, 32 valves, flat-plane crank |
| Displacement | 4,980 cc (derived, matches) |
| Bore × stroke | 96 mm × 86 mm |
| Rod length | 142 mm |
| Rod ratio | 1.651 (= rod / stroke) |
| Bore / stroke | 1.116 |
| Deck height | 214 mm (= 43 + 142 + 29) |
| Compression height | 29 mm |
| Crank throw radius | 43 mm |
| Bore spacing | 106 mm |
| Compression ratio | 12.5:1 target |
| Valves | 16 in (Ø36) + 16 ex (Ø30), 12 mm lift |
| Cam drive | chain, 14T crank / 28T cam = 2.000 |
| Crank | throws 0/180/180/0, 5 mains |
| Mean piston speed @ 9,000 rpm | 25.8 m/s |
| Peak piston acceleration @ 9,000 rpm | ~5,100 g |

**Derived checks (my arithmetic):**
- Displacement: π/4 × 96² × 86 × 8 = 4,979,881 mm³ ≈ 4,980 cc. Matches.
- Mean piston speed: 2 × 0.086 × 9000/60 = 25.8 m/s. Matches.
- Peak piston acceleration: ω = 942.48 rad/s; ω²r = 38,195 m/s² = 3,894 g; × (1 + r/l) = 1 + 43/142 = 1.303 → 5,074 g ≈ 5,100 g. Matches.

---

## Relevance to Engine Builder

| Sim area | What these engines contribute | File / section |
|----------|------------------------------|----------------|
| Crank kinematics | Two independent slider-crank datasets (bore, stroke, rod, deck) with published mean piston speed and peak acceleration to check against the sim's crank dynamics | `scripts/sim/engine_sim.gd`; `docs/engine_physics/04` |
| Valvetrain | Pneumatic (nitrogen) valve return is a high-rpm alternative to coil springs; the sim currently models springs only. DI-10 gives a real >8,000 g valve-acceleration target for float/follower analysis. | `docs/engine_physics/06`; sim valvetrain |
| Intake tuning | Variable-length trumpets are a pressure-wave tuning device the sim does not model (it has a lumped runner resonator). DI-10's 44 mm travel and 5-per-bank layout is a concrete reference for wave-tuning intent. | `docs/engine_physics/06`; `docs/EXHAUST_GEOMETRY.md` |
| Parametric geometry | The V8's "51 parameters drive 1,124 features, every other dimension follows from four" is a clean example of derived geometry the preset format could adopt. | `scripts/engine/presets/`; `docs/engine_sim_build_reference.md` §2 |
| High-rpm NA upper bound | 290 hp/L at 19,000 rpm is an extreme NA breathing case; useful as a sanity ceiling, not a target. | `docs/competitor_analysis.md` §2 |

---

## Uncertainty

- **All DI-10 figures are design intent.** The page says the engine is in development and not for sale; no dynamometer sheet, no test ambient conditions, no power rpm, no rod length. 868 hp cannot be checked against a measured curve.
- **The 9,700 g piston acceleration is "calculated" per the page**, not measured. My check shows it implies a rod length near 110 mm, which is not published.
- **The flat-plane V8 is a CAD/verification exercise.** Interference and kinematics are checked in CAD; there is no engine build, no dyno, no measured output. "9,000 rpm target" is a design target.
- **Rod ratio convention differs between the two pages.** DI-10 does not publish one; the V8's 1.651 is rod/stroke, not rod/crank-radius. Do not mix conventions when entering data.
- **Neither is a motorcycle.** Chain drive, mass, tyre and vehicle-dynamics parameters do not transfer.

---

## Counterevidence

- The DI-10 page gives **no correction standard, no ambient conditions and no measured curve**, so it cannot be used as a validation reference under the project's own three-part rule (`research_notes/dyno_reference_provenance.md`). It is geometry/valvetrain reference only.
- The V8 page's "zero interference through a full 720° cycle" is a **CAD check**, not a physical clearance measurement; thermal growth and bearing wear are outside it.
- Specific output of 290 hp/L is high even for a bespoke racing NA engine; without a measured curve it should be treated as an aspiration, not a benchmark.

---

## Gaps

- DI-10: rod length, compression ratio, peak-power rpm, torque, cam duration/lift profile, measured curve, valve mass, nitrogen charge pressure.
- V8: power, torque, rpm limit, cam profile, port areas, measured anything.
- Neither: ambient-corrected measured data, which is what the sim's validation actually needs.

---

## Recommendation to @steve

1. **Accept** this brief as reference data (not validation data).
2. **Merge target:** add a "Reference engines (design studies)" section to `docs/competitor_analysis.md` §3 (reference data available in this repo / from external design studies), or create `docs/reference_engines.md` if the team prefers to keep competitors and reference engines apart. @builder owns `engine_sim_build_reference.md`, so the valvetrain/intake rows there need @builder.
3. **Do not** add either engine to `assets/dyno/` or the measured-data inventory in Charter §6; there is no measured curve.
