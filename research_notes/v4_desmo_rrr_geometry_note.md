# V4 Desmo Opener/Closer Geometry + RR-R Finger Lever Arms — Sourced Follow-up Note

| Field | Value |
|---|---|
| Task | kanban `t_2745327e` (follow-up from physics card `t_a7926a97` items 3-4 + ESTIMATE confirmation) |
| Author / date / status | @researcher · 2026-11-21 · for @steve acceptance |
| Acceptance brief | `research_notes/valvetrain_geometry_brief.md` (`t_45c3de4e`) §2.2, §4.1, §4.2 |
| Presets covered | `ducati_panigale_v4` (desmodromic), `honda_cbr1000rrr_sp` (finger-follower) |
| Labels used | **MEASURED** = physical measurement in a cited teardown; **OEM** = manufacturer publication; **VERBATIM** = exact quote; **COMPUTED** = arithmetic by me from sourced figures; **ESTIMATE** = unsourced reasoned value |

## Summary

1. **V4 desmo geometry: architecture fully sourced; every numeric dimension requested (opener/closer rocker ratios, pivot locations, pad/fork contact spans, lobe lift program) is CONFIRMED UNOBTAINABLE from free primary sources.** The best citable geometric anchor is Kevin Cameron's description of the modern desmo: the opening cam lobe acts "almost directly above the valve stem" through a pivoted finger follower, while a complementary half-moon closing lobe acts on an L-shaped lever whose forked end bears on the underside of a collar on the valve stem.[C1][C2][C3] This supports the brief's ratio **ESTIMATE ≈ 1.0–1.1** but does not replace it with a measured value. Ducati's 1986-87 Desmoquattro head patents (Bordi/Mengoli) source the two-rocker architecture, separate support pins, axial-spring + torsion-spring-loaded closing rockers, and shim ("calibrated register") lash on the valve stem.[P1][P2] No Ducati patent describing the Stradale/V4 desmo head has been published (Google Patents assignee search post-2015: zero desmo-valve filings).
2. **RR-R finger lever arms: ESTIMATE a=20 mm / b=34 mm (ratio 1.70) cannot be replaced.** The HRC SB Kit manual (83 pp., fully text-extracted and searched) contains no rocker dimensions; Honda's official engineer interview confirms only that the finger rockers are DLC-coated and that the reciprocating system's "basic dimensions [are] carried over from the RC213V"/RC213V-S.[H1] Neither valve lift nor lobe lift is published for the SC82, so the ratio cannot be derived from any free source. The paid Helm service manual 61MKR01 remains the only authoritative source.[20]
3. **V4 lift/timing/centres RE-CONFIRMED verbatim** from the dePrato teardown full text: "Intake valve lift is 0.488 inch, exhaust valve lift is 0.425 inch"; IN 18° BTDC–57.5° ABDC, EX 60° BBDC–27° ATDC, "resulting in 45 degrees of overlap".[14] **COMPUTED:** IN 12.395 mm ≈ **12.40 mm**, EX 10.795 mm ≈ **10.80 mm**; durations **255.5°/267°**; centres IN **469.75°** (post-ignition 720° convention) / EX **253.5°** ATDC (power-TDC convention) — all consistent with the brief and with preset centres (470°/255°), while preset lifts (6.0/5.0 mm) are **~2.07×/2.16× low** and preset durations (240°/230°) are 15.5°/37° low.

## 1. Ducati Panigale V4 desmodromic valvetrain (card item 1)

### 1.1 Sourced architecture (what physics can rely on)

| # | Fact | Status | Source (verbatim where quoted) |
|---|---|---|---|
| A1 | Two cam lobes per valve; finger-type opening follower + fork-type closing follower | OEM/teardown | "The Panigale's desmo cambox is a busy place, crowded with two cam lobes for each valve and their related finger-type opening and closing followers." [14] (caption, VERBATIM) |
| A2 | Both lobes for a valve sit on that valve's own camshaft (4 camshafts total) | OEM | "we have two profiles on the camshaft for each valve—you have one rocker arm for the opening and one rocker for the closing phase." [17] (Perni, VERBATIM); "The four Desmosedici Stradale engine camshafts control the sixteen valves" [13] (VERBATIM); "A second, complementary cam lobe on the same camshaft operates an L-shaped closing lever" [C2] (VERBATIM) |
| A3 | Opener kinematics: pivoted finger follower, cam lobe positioned almost over the valve stem | journalism (technical editor) | "a conventional opening cam pushes the valve open through a pivoted finger follower, with the cam lobe acting almost directly above the valve stem." [C1] (VERBATIM) |
| A4 | Closer kinematics: L-shaped lever, pad end against closing lobe, forked (clevis) end under a collar/fitting on the valve stem | journalism | "A second and complementary cam lobe, looking much like a half moon, then pulls the valve closed by acting on an L-shaped closing lever. One end of this lever carries a pad against which the closing cam acts. The other end is forked to bear against the underside of a fitting attached to the valve stem." [C1] (VERBATIM); "whose clevis-shaped other end pulls the valve closed, acting against the underside of a collar fixed to the valve stem" [C2] (VERBATIM) |
| A5 | Closing lobes are large-diameter with a thinned non-working section (still bears on follower during opening phase, does not operate the valve) | MEASURED/teardown | "the large-diameter closing cam lobes feature a thinner section with reduced surface area: This is where they still bear against the follower, but do not operate the valve which is in its opening phase" [14] (VERBATIM) |
| A6 | Hairpin (torsion) springs assist the closing forks and take up play between opening and closing cams; play is by design | MEASURED/teardown | "Those hairpin springs are a peculiar component exclusive to the desmo concept; they assist the valve-closing forks and help take up the play between the opening and the closing cams. Eliminating that play altogether would make the desmo system excessively rigid and risk breakage." [14] (VERBATIM) |
| A7 | Helper-spring function is starting/idle only (holds valve on seat at rest) | journalism | "light 'helper' springs … This aids start and idle by holding the valve more positively to the seat." [C3] (VERBATIM, caption) |
| A8 | Closing rockers are spring-loaded against their cam (axial + torsion spring), lineage architecture | OEM patent | "the rockers for closing the valves are mounted on the support pins are are loaded by an axial spring and by a torsion spring which keeps the rocker in contact with the camshaft." [P1] claim 3 (VERBATIM) |
| A9 | Each valve: pair of rockers on separate support pins, controlled by parallel camshafts; opening rocker can slide along its pin axis (against a spring) for lash-shim access | OEM patent | "each by a pair of rockers, one for closing and the other for opening the respective valve, each rocker being mounted on a separate support pin, and the rockers being controlled by parallel camshafts" [P1] claim 1 (VERBATIM) |
| A10 | Lash adjustment = "calibrated registers" (shim discs) on the valve stem between opener pad and closer collar; opening rocker mounted with two degrees of freedom (rotate + translate on its pin) | OEM patent | "two rockers for each valve, which control its closure and opening respectively and which act on the valve stem by way of the so-called calibrated registers" [P2] abstract (VERBATIM); "the valve opening rocker is mounted with two degrees of freedom on its pin … the rocker can be moved laterally onto or off the valve stem" [P2] (VERBATIM) |
| A11 | The two cam profiles per valve must be manufactured as a matched complementary pair | journalism | "To maintain valve clearance at all points, the two cams must be made with considerable accuracy." [C1] (VERBATIM); desmo rationale: valves "could not follow the cam closure profiles using a traditional spring system. This is why the Desmodromic system becomes indispensable" [13] (VERBATIM) |
| A12 | Architecture is current across Ducati desmo families (2-valve, 4-valve twin, V4, Desmo450 MX) | journalism | "This is desmodromic valve operation from Ducati's classic two-valve-per-cylinder engines (four-valve is identical in theory)." and "Expect the Desmo450 MX to mimic the design of the Panigale's head." [C3] (VERBATIM) |
| A13 | Valve included angle 25.5° total (12° IN + 13.5° EX from cylinder axis); valves IN 1.338 in / EX 1.082 in | MEASURED | "the valves set at a 25.5-degree included angle (12 degrees inlet and 13.5 degrees exhaust). Inlet valves have a 1.338-inch diameter, exhausts 1.082-inch." [14] (VERBATIM) |
| A14 | Camshafts run in three cap-type aluminium bearings; Morse silent-chain + gear drive (front bank right, rear bank left) | MEASURED/OEM | "Cam drive is via Morse chain and gears; the camshafts run in three cap-type aluminum bearings." [14] (VERBATIM); hybrid chain-cog layout detail [12] |
| A15 | Desmo levers are structurally spring-like (bending compliance) — validated Ducati research practice | journalism (reported Ducati R&D) | "Because the L-shaped closer levers are loaded in bending during valve closure, they are in a real sense 'valve springs' … They have a natural frequency, they bend and deflect, and the valve may not be where it should be at every instant." [C1] (VERBATIM); Ducati's validation: "Cams were equipped with rotary encoders … Laser displacement gauges took aim at valves to measure their lift" [C4] (VERBATIM) |
| A16 | Desmo service (clearance check/adjust) every 24,000 km | OEM | "Valve clearance check … 24,000 km (15,000 mi)" [23] (VERBATIM); [12][13] |

### 1.2 What this means for the sim (physics → equations), with sourced anchors

| Modelling element | Recommendation | Anchor | Status |
|---|---|---|---|
| Opener rocker ratio R_op | ≈ 1.0–1.1 (cam acts "almost directly above the valve stem" ⇒ pivot→cam ≈ pivot→valve) | [C1] + brief §4.2 | **ESTIMATE** — no measured value exists in free sources |
| Opening lobe lift | = valve lift ÷ R_op ⇒ **COMPUTED** IN 11.27–12.40 mm, EX 9.82–10.80 mm | [14] + ESTIMATE ratio | **COMPUTED from MEASURED + ESTIMATE** |
| Closing lobe | kinematically complementary to the opening lobe (matched pair, A11); larger base circle ("large-diameter closing cam lobes", A5); during valve opening its thinned section still tracks the follower pad | [14][C1] | sourced qualitatively; profile **not published** |
| Lash | two lash interfaces per valve (opener pad↔stem register; closer fork↔collar register) taken up by hairpin springs; play intentional | [P2][14] | sourced; clearance values **not published** |
| Valve spring | none at operating rpm (positive closing); hairpin springs hold seat at rest/idle | [13][17][C3] | sourced |
| Follower compliance | closing lever bends under load (acts as a spring element with its own natural frequency) — relevant near the 16,500 rpm limiter | [C1][17] | sourced qualitatively |
| Bucket approximation | invalid for the V4: the bucket branch understates the real contact geometry and (per card preview) overstates undercut (IN 2.34 mm at 12.40 mm lift) because a desmo opener is a finger lever (A3), not a flat tappet | [C1][14] | sourced |

### 1.3 CONFIRMED UNOBTAINABLE (exact list of what is missing)

Searched and found nowhere in free sources (coverage in §4 Gaps):

1. **Opener/closer rocker ratios as numbers** (any production Ducati desmo, incl. V4). Closest citable anchor: "almost directly above the valve stem" [C1] ⇒ ratio ≈ 1.
2. **Pivot locations / pin centres / pivot pin diameters** for opening rocker and closing lever.
3. **Pad and fork contact spans** (opener pad width/radius, closer fork bearing width, collar diameter).
4. **Lobe lift program** (opening and closing lobe profiles, base-circle radii, lobe widths). Ducati states only that the V4 R cams have "a different profile that delays the exhaust valve opening" [21] and "offer greater valve lift" [22] — no numbers for either 1103 or 998.
5. **Desmo clearance (lash) values** for the V4 — workshop-manual only.
6. **No Ducati patent exists for the Stradale/V4 desmo head** — Google Patents assignee search (Ducati Motor Holding, post-2015) returns no desmo-valve filing; the only desmo head patents are the 1986-87 Desmoquattro-lineage filings [P1][P2] (architecture, no dimensions).
7. Realistic routes if physics needs measured numbers: **Ducati workshop manual (dealer portal, paid)**, physical measurement of openers/closers from a teardown engine, or Ducati Corse engineering contact.

## 2. Honda CBR1000RR-R finger lever arms (card item 2)

### 2.1 Verdict: keep ESTIMATE a = 20 mm (pivot→cam), b = 34 mm (pivot→valve), ratio b/a = 1.70 (**COMPUTED** 34/20)

No measured Honda/HRC figure exists in any free source. Negative results, documented:

| Source checked | Result |
|---|---|
| HRC 2024 CBR1000RR-R SB Kit set-up manual 00X30-NLT-G310 [10] (83 pp., PDF text-extracted in full and searched this pass) | Contains valve timing (IN 18° BTDC–48° ABDC / EX 48° BBDC–9° ATDC), tappet clearances (0.16/0.30 mm), timing-check lifts (1.16/1.30 mm), parts list. **No rocker/finger dimensions, no lobe lift, no valve lift, no ratio.** |
| Honda Global "CBR1000RR-R Engineers Talk" (OEM interview series) [H1] | "The FIREBLADE engine comes with the reciprocating system (reciprocating area) in the basic dimensions carried over from the RC213V." / "this engine uses almost the same reciprocating system as the RC213V-S whose valve operations are controlled by a spring instead of pneumatic control" / "cam shaft and finger rocker follower are DLC coated" (VERBATIM). Lineage sourced; **no dimensions**. |
| Honda Canada/US press releases [4][1] | "they're also now operated by finger-follower rocker arms (as opposed to bucket valve drive) which reduces inertial weight by approximately 75%… Friction is further reduced by the use of Diamond Like Carbon (DLC) on the cam lobes – just like the RC213V-S" (VERBATIM); "To drive such high-rpm/high-cam lift performance the chain is driven from the timing gear located on the crank shaft via the cam idle gear" (VERBATIM). **No lift number, no ratio.** |
| Honda Japan factbook [5] | Press-information PDF; text layer uses garbled CID encoding (re-downloaded and inspected this pass) — visual/diagram content only; no lever dimensions. |
| JDM parts catalogue 11MKRL01 [7] | Rocker arms A/B `14421/14422-MKR-D10`, shafts `14452/14453/14454`, holders `14460`, KT7-family shims 1.200–2.900 mm — part numbers only, no dimensions. |
| Google Patents (Honda, finger-follower/valve-operating, 2018-2021) | No SC82-specific publication with follower dimensions located (query rate-limited on retry; no hits surfaced). |
| Aftermarket cam cards (Web Cam Inc. et al.) | No indexed camshaft card for the SC82 that would expose lobe lift vs valve lift (which would let the ratio be derived). |
| Helm service manual 61MKR01 [20] | **Exists, paid** — the only authoritative source for follower/pivot/pad dimensions. |

### 2.2 Constraints physics can still source

- Finger-follower definition and pad: "It is a lever, pivoted at one end with the other end bearing against the end of the valve stem, and it is in no part wider than the cam lobe. Facing the cam lobe is a smoothly ground curved pad, given great surface hardness to resist wear." [16] (VERBATIM) ⇒ contact pad span ≈ lobe width.
- Pivot arrangement: "Finger followers pivot on two rocker-arm shafts. Each camshaft is supported by five plain bearings…" [15] (VERBATIM).
- Shim lash at the valve tip (KT7 family, 0.025 mm steps) [7]; HRC clearances 0.16/0.30 mm and check lifts 1.16/1.30 mm [10].
- Consistency note: with the ESTIMATE ratio 1.70 and preset lift 10.0 mm (itself an ESTIMATE, brief §2.2), implied lobe lift ≈ 5.9 mm — mid-range for a liter-four finger-follower engine; nothing sourced contradicts a=20/b=34, and nothing free confirms it. **Label stays ESTIMATE.**
- If a sourced replacement is ever required: buy Helm 61MKR01 [20], or measure an RC213V-S/SC82 rocker (OEM states basic dimensions carried over [H1]).

## 3. V4 valve lift / duration / centres re-confirmation (card item 3)

Verbatim source sentence [14] (dePrato teardown, photo caption for the desmo camshafts):

> "Desmo camshafts are unmistakable. Note that the large-diameter closing cam lobes feature a thinner section with reduced surface area… Inlets open at 18 degrees BTDC and close 57.5 degrees ABDC; exhausts open at 60 degrees BBDC and close at 27 degrees ATDC, resulting in 45 degrees of overlap. Intake valve lift is 0.488 inch, exhaust valve lift is 0.425 inch."

| Quantity | Sourced (MEASURED [14]) | **COMPUTED** conversion/derivation | Preset | Delta |
|---|---|---|---|---|
| IN valve lift | 0.488 in | ×25.4 = 12.3952 → **12.40 mm** | 6.0 mm | preset is 0.484× sourced (**~2.07× low**) |
| EX valve lift | 0.425 in | ×25.4 = 10.795 → **10.80 mm** | 5.0 mm | preset is 0.463× sourced (**~2.16× low**) |
| IN duration | opens 18° BTDC, closes 57.5° ABDC | 18+180+57.5 = **255.5°** | 240° | −15.5° |
| EX duration | opens 60° BBDC, closes 27° ATDC | 60+180+27 = **267°** | 230° | −37° |
| Overlap | "45 degrees of overlap" [14] (VERBATIM) | 18+27 = 45° ✓ consistent | — | — |
| IN centre | from the four angles | 255.5/2 − 18 = 109.75° ATDC (overlap-TDC convention) = **469.75°** (post-ignition 720° convention) | 470° | +0.25° (rounding) ✓ |
| EX centre | from the four angles | EVO = 120° ATDC (power-TDC convention); 120 + 267/2 = **253.5°** (= 106.5° BTDC overlap TDC) | 255° | +1.5° ✓ |

Context figures (all MEASURED [14], VERBATIM where quoted): valve heads "1.338-inch diameter, exhausts 1.082-inch" = **COMPUTED** 33.99/27.48 mm; included angle 25.5° (12°+13.5°); spring-valve sibling V4 Granturismo for contrast: "inlets opening at 12 degrees BTDC and closing at 30 degrees ABDC. The exhausts open at 43 degrees BBDC and close at 1 degree ATDC for 13 degrees of overlap. Inlet and exhausts both lift 0.315 inch." ⇒ **COMPUTED** 222°/224°, 8.00 mm lift — i.e. the desmo head runs ~55% more lift and ~33-43° more duration than the spring head on the same architecture, which is exactly the envelope advantage the sim's desmo archetype should express.

**Preset reconciliation numbers are now firm**: sourced lift 12.40/10.80 mm, duration 255.5°/267°, centres 469.75°/253.5° (conventions as tabulated). The @steve data-ownership decision can proceed on these values. Note the teardown era caveat in §4.

## 4. Uncertainty

- **Ratio ESTIMATE provenance**: the 1.0–1.1 opener/closer ratio remains unsourced as a number. Its support is geometric-qualitative only: "almost directly above the valve stem" [C1] plus teardown photos showing near-equal opener arms [14]. Treat any lobe-lift figure derived through it as **COMPUTED from MEASURED valve lift ÷ ESTIMATE ratio**.
- **[C1]-[C4] are technical-editor journalism** (Kevin Cameron, Cycle World), not measurements of a V4 head. Cameron's modern-desmo description predates the V4 (2013) but he explicitly extends it to the current 4-valve family ("four-valve is identical in theory", "Expect the Desmo450 MX to mimic the design of the Panigale's head" [C3]). Weight: same class as [14][15][19] already in the ledger.
- **Patents [P1][P2] are 1986-87 Desmoquattro-lineage filings**, not V4 documents. Architecture continuity to the V4 is inferred from [14] photos + [17] interview + [C3]; the V4 head is officially "fully redesigned, miniaturised components" [12] (VERBATIM), so pin/lever details may differ even if the kinematic scheme does not.
- **Teardown model-year drift**: dePrato's engine is a Euro 4/5-era 1103 ("In street-legal Euro 5 trim, it generates 215.5 hp at 13,000 rpm" [14] VERBATIM caption). V4 R (998) cams are officially different ("a different profile that delays the exhaust valve opening" [21]; "greater valve lift" [22]); Euro 5 MY21 keeps "the same maximum power and torque levels" [23] (VERBATIM). The 2025+ Panigale V4 is a further engine generation — preset targets the 1103 2018-2024 family, for which [14] is the right source.
- **HRC SB Kit values [10]** are race-kit setup figures (caveat carried from brief §6): stock-cam identity highly likely but not explicit in the kit manual.
- **Honda factbook [5]** could not be re-verified as text this pass (CID-font garbling); its earlier-cited items ("high cam lift" claim, 9° diagram) stand from the t_45c3de4e pass.
- **COMPUTED conversions**: 0.488 in = 12.3952 mm (brief rounds to 12.40); 0.425 in = 10.795 mm (rounds to 10.80); 0.315 in = 8.001 mm. Centres use the same conventions as the preset table (IN referenced post-ignition 720°, EX referenced to power TDC) — physics should keep the two conventions from being conflated.

## 5. Counterevidence

- **V4 overlap**: dePrato measures 45° [14]; Kevin Cameron's launch report says "a moderate 26 degrees of symmetrical overlap" [19]. Both preserved; dePrato (physical measurement of production cams) weighted higher, as in the acceptance brief. Note Cameron's own desmo columns [C1] show Ducati race cams ran 254-346° intake duration historically, so 255.5° for a 2018+ street desmo is plausible and 26° overlap is the outlier.
- **Desmo power claims**: "Many have in the past believed that desmo Ducatis make more power because there are no valve springs exerting extra pressure on the mechanism. In high-rpm race engines, friction may consume as much as 25 percent of their gross horsepower, but valve drive has been shown to contribute only a small fraction of that." [C3] (VERBATIM) — cautions against over-weighting friction savings in the sim's desmo rationale; the sourced rationale is valve-control accuracy at high rpm ("the valves could not follow the cam closure profiles using a traditional spring system" [13]).
- **V4 rev ceiling**: 16,500 rpm limiter (Perni, [17]) vs 16,000 rpm "limiter set at 16,000 rpm (16,500 rpm in sixth gear)" for the V4 R [22] (VERBATIM) — model/gear-dependent, not a contradiction for the 1103.

## 6. Gaps (stop-and-report per card)

1. **V4 desmo numeric geometry** (ratios, pivots, spans, lobe program, lash values): unobtainable free; routes = Ducati workshop manual (dealer portal, paid), physical measurement, Ducati Corse.
2. **RR-R finger a/b**: unobtainable free; routes = Helm 61MKR01 (paid) [20], or measure RC213V-S/SC82 rocker (lineage per [H1]).
3. **No SAE/JSAE/ATA paper** covering the Desmosedici Stradale valvetrain geometry was found (searches: SAE desmodromic Ducati; Ducati patent family; FIM homologation listings — FIM publishes only the homologated-model list, not per-model spec forms).
4. **bikeboy.org/duccamspec.html** (historic Ducati race-cam timing/lift table) is referenced by Cameron [C1] but is a hobbyist compilation — fails the citation bar; the figures Cameron quotes from it in print (851: 346° IN duration 1987 → 296° 1997 → 254° 2005) are citable via [C1] only.

## Evidence

| # | Claim (as stated in this note) | Citation (URL) | Accessed |
|---|---|---|---|
| E1 | Opener = pivoted finger follower with lobe "almost directly above the valve stem"; closer = half-moon lobe acting on L-shaped lever, pad end + forked end under a fitting on the stem; cams must be made as an accurate matched pair; closer levers are bending-loaded "valve springs" | [C1] https://www.cycleworld.com/2013/12/26/valve-control-101-desmodromics-part-2-of-3-by-kevin-cameron/ | 2026-11-21 |
| E2 | Opening finger follower pressed against stem end; complementary closing lobe **on the same camshaft** drives L-shaped lever with clevis end pulling the collar underside | [C2] https://magazine.cycleworld.com/article/2014/5/1/why-desmo | 2026-11-21 |
| E3 | Current desmo (Desmo450 MX era): lobe 1 opens via finger follower, lobe 2 closes via L-lever; helper springs on closing rocker for start/idle; 4-valve "identical in theory"; Desmo450 head expected to mimic Panigale's; valve-drive friction a small part of engine friction | [C3] https://www.cycleworld.com/bikes/kevin-cameron-examines-ducati-desmo450-mx-motocross/ | 2026-11-21 |
| E4 | Ducati desmo R&D method (996→Testastretta): rotary encoders on cams + laser displacement on valves; opening levers lightened 50%, L-shaped closers 20% via FEA; cams larger + hollow; plain bearings replace ball bearings | [C4] https://magazine.cycleworld.com/article/2007/8/1/tales-of-the-testastretta | 2026-11-21 |
| E5 | Desmoquattro 4-valve head architecture: pair of rockers/valve on separate support pins, parallel camshafts, opening rocker slidable along pin against spring; closing rockers loaded by axial + torsion spring keeping them on the cam; valves ~20° (1986 filing) | [P1] https://patents.google.com/patent/US4754728A/en (Ducati Motor Holding; Bordi/Mengoli; filed 1987) | 2026-11-21 |
| E6 | Lash via "calibrated registers" on the valve stem; opening rocker two degrees of freedom on its pin (rotate + translate) for register access | [P2] https://patents.google.com/patent/US4784094A/en (Ducati Motor Holding; Bordi/Mengoli; filed 1987) | 2026-11-21 |
| E7 | V4 lifts 0.488/0.425 in; timing 18/57.5 + 60/27; overlap 45°; included 25.5° (12+13.5); valve Ø 1.338/1.082 in; two lobes/valve with finger opener + fork closer; hairpin springs; large-diameter thinned closing lobes; 3 cap-type cam bearings; Morse chain + gears; GT comparison 0.315 in, 12/30 + 43/1, 13° overlap; Euro 5 street 215.5 hp | [14] https://www.cycleworld.com/story/motorcycle-news/ducati-v-4-panigale-and-granturismo-engines-explained/ (full text re-extracted this pass) | 2026-11-21 |
| E8 | Two cam profiles per valve, one opening rocker + one closing rocker; system slightly heavier than conventional (two rockers, heavier camshaft); V4 limiter 16,500 rpm | [17] https://dirtbikemagazine.com/desmo-4-dummies-all-about-ducatis-desmodromic-valve-system/ | 2026-11-21 |
| E9 | Desmo rationale (valves could not follow closure profiles with springs); 4 camshafts control 16 valves; seats sintered steel; miniaturised redesigned components | [13] https://web.archive.org/web/20200205155459/http://desmosedicistradale.ducati.com/en_us | 2026-11-21 |
| E10 | Hybrid chain-cog cam drive (front: chain→intake cam→exhaust via cogs; rear: chain→exhaust cam); Desmo Service 24,000 km | [12] https://www.motorcycle-magazine.com/ducati-desmosedici-stradale-revealed | 2026-11-21 |
| E11 | V4 R: new camshafts, "different profile that delays the exhaust valve opening" | [21] https://www.ducati.com/us/en/company/product-innovation/engines/desmosedici-stradale | 2026-11-21 |
| E12 | V4 R: dedicated desmo cam profiles "offer greater valve lift (the intake valves in titanium)"; limiter 16,000 rpm (16,500 in sixth) | [22] https://assets.ctfassets.net/x7j9qwvpvr5s/78niuHcRyAx4HTPXT5zi9K/1af1772ea08dc2f9f723a9ec43631a43/Panigale_V4R_MY2019_ENG.pdf | 2026-11-21 |
| E13 | MY21 Euro 5 V4: "retaining the same maximum power and torque levels"; valve clearance check 24,000 km | [23] https://assets.ctfassets.net/x7j9qwvpvr5s/3dttWusRKXI8VEuLlXcZ9I/0a28fca0e859c95569a04fad99f778b2/Brochure_MY21_Panigale_V4_ENG.pdf | 2026-11-21 |
| E14 | RR-R: finger rocker followers DLC-coated; reciprocating-system basic dimensions carried over from RC213V; near-identical to RC213V-S but spring valves | [H1] https://global.honda/en/tech/CBR1000RR-R_FIREBLADE/ | 2026-11-21 |
| E15 | RR-R: finger-follower rocker arms vs bucket, −75% inertia; DLC cam lobes like RC213V-S, −35% valvetrain friction; semi-cam gear train for "high-rpm/high-cam lift" | [4] https://hondanews.ca/en-CA/releases/release-b6701d6c6a3ec3934c67bf479d61e09a21b3cd41-2020-honda-cbr1000rr-r-fireblade-sp | 2026-11-21 |
| E16 | HRC SB Kit manual: timing/clearance/check-lift only; no rocker or lobe dimensions anywhere in the 83-page document (full-text extracted and searched) | [10] https://2rom-prd-data.hondamotopub.com/al/HRC/CBR1000RR-R/2024/8/00X30_NLT_G310_2024_CBR1000RR-R_SB_KIT.pdf | 2026-11-21 |
| E17 | Finger-follower definition (lever pivoted at one end, pad facing lobe, no part wider than the lobe) | [16] https://www.cycleworld.com/about-those-finger-followers-on-sportbike-engines/ | 2026-11-21 |
| E18 | Finger followers pivot on two rocker-arm shafts; five plain bearings per camshaft | [15] https://www.cycleworld.com/2021-cbr1000rr-r-is-hondas-response-to-ducati-v4-r/ | 2026-11-21 |
| E19 | Overlap counter-figure 26° "symmetrical" (launch report) | [19] https://magazine.cycleworld.com/article/2018/1/2/best-of-bologna | 2026-11-21 |
| E20 | Helm service manual 61MKR01 = paid authoritative source for RR-R valvetrain dimensions | [20] https://www.helminc.com/helm/product2.asp?class_2=AHC&Sku=61MKR01&itemtype=N | 2026-11-21 |

Sources [1][4][5][7][10][12]-[20] carry their ledger definitions from `docs/engine_physics/13_sources.md` (valvetrain geometry pass section). New sources [C1]-[C4], [P1], [P2], [H1], [21]-[23] are appended to the ledger with this pass.

## Sources

[C1] https://www.cycleworld.com/2013/12/26/valve-control-101-desmodromics-part-2-of-3-by-kevin-cameron/ — Cycle World: Valve Control 101 Part 2: Desmodromics (Kevin Cameron, 2013-12-26)
[C2] https://magazine.cycleworld.com/article/2014/5/1/why-desmo — Cycle World May 2014: Why Desmo? (Kevin Cameron)
[C3] https://www.cycleworld.com/bikes/kevin-cameron-examines-ducati-desmo450-mx-motocross/ — Cycle World: Kevin Cameron Examines Ducati's Prototype Desmo450 MX
[C4] https://magazine.cycleworld.com/article/2007/8/1/tales-of-the-testastretta — Cycle World Aug 2007: Tales of the Testastretta (Kevin Cameron)
[P1] https://patents.google.com/patent/US4754728A/en — US4754728A, Four-valve cylinder head of desmodromic operation (Ducati; Bordi/Mengoli)
[P2] https://patents.google.com/patent/US4784094A/en — US4784094A, Cylinder head with desmodromic valve operation (Ducati; Bordi/Mengoli)
[H1] https://global.honda/en/tech/CBR1000RR-R_FIREBLADE/ — Honda Global: CBR1000RR-R FIREBLADE Engineers Talk (OEM)
[21] https://www.ducati.com/us/en/company/product-innovation/engines/desmosedici-stradale — Ducati official: Desmosedici Stradale engine page (OEM)
[22] https://assets.ctfassets.net/x7j9qwvpvr5s/78niuHcRyAx4HTPXT5zi9K/1af1772ea08dc2f9f723a9ec43631a43/Panigale_V4R_MY2019_ENG.pdf — Ducati Panigale V4 R MY2019 brochure (OEM PDF)
[23] https://assets.ctfassets.net/x7j9qwvpvr5s/3dttWusRKXI8VEuLlXcZ9I/0a28fca0e859c95569a04fad99f778b2/Brochure_MY21_Panigale_V4_ENG.pdf — Ducati Panigale V4 MY21 brochure (OEM PDF)
[1][4][5][7][10][12]-[20] — see `docs/engine_physics/13_sources.md`, section "Added in the valvetrain geometry pass (t_45c3de4e)".
