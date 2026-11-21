# Valvetrain Geometry Brief — Finger / Bucket / Desmo Archetypes

| Field | Value |
|---|---|
| Task | kanban `t_45c3de4e` (accuracy-phase input; consumed after the generic-valvetrain foundation per @steve's 2026-11-20 reframe) |
| Author / date / status | @researcher · 2026-11-20 · for @steve acceptance |
| Presets covered | `honda_cbr1000rrr_sp` (finger-follower), `honda_cbr250rr_2020` (bucket-tappet), `ducati_panigale_v4` (desmodromic) |
| Scene-unit conversion | 1 scene unit = 100 mm (`scripts/app/units.gd`: `M_TO_SCENE := 10.0`, `MM_TO_SCENE := 0.01`) |

## Summary

1. **Actuation types confirmed from OEM sources.** The RR-R uses shaft-pivoted finger-follower rocker arms with shim adjustment and dual valve springs.[4][5][7] The MC51 CBR250RR uses bucket tappets ("LIFTER, VALVE") with shim-under-tappet adjustment and single valve springs.[8][9] The Panigale V4 is **desmodromic** — two cam lobes per valve with a finger-type opening rocker and a fork-type closing rocker, no conventional valve springs.[12][14][17] The current `engine_model.gd` fallback draws the V4 as a bucket engine: **wrong archetype**, it needs opening + closing rockers per valve.
2. **V4 preset cam data diverges massively from measured reality.** Preset lift (6.0/5.0 mm) is roughly half the teardown-measured valve lift (12.40/10.80 mm); preset durations (240°/230°) vs measured 255.5°/267°.[14]
3. **RR-R timing now has an official HRC source:** IN opens 18° BTDC / closes 48° ABDC, EX opens 48° BBDC / closes 9° ATDC, tappet clearances 0.16 mm IN / 0.30 mm EX.[10] Preset duration 256.5°/256.5° diverges (sourced values imply 246°/237°). Preset lift 10.0 mm remains an unsourced estimate, indirectly consistent only with Honda's 'high cam lift' claim for the semi-cam gear train[5].
4. **MC51 dimensional data is a real gap.** Valve head diameters (IN 24.5 / EX 21.0 mm) are officially sourced;[6] actuation and spring arrangement are OEM-sourced;[8][9] but included angle, stem diameter, valve length, guide, spring dimensions, cam lift/duration/base circle are not in any free OEM publication. The widely circulating "CBR250RR Service Manual EN" PDF is the **1990s MC22 inline-four manual, not the MC51 twin** — a trap already flagged in `docs/cbr250rr_references/README.md`.[2]
5. The illustrative constants (`FINGER_LENGTH 0.24`, `PAD_THICKNESS 0.02`, `CAM_BASE 0.12`, `LOBE_WIDTH 0.08`) diverge from sourced/estimated real values as detailed in §5[7][14].

## 1. Actuation type per preset (task gate: CONFIRMED)

| Preset | Presumed type | Confirmed type | Evidence |
|---|---|---|---|
| `honda_cbr1000rrr_sp` | finger-follower | **Finger-follower rocker arms, shaft-pivoted, shim-adjusted, dual springs** — "new finger-follower rocker arms, doing away with the shim-under-bucket design of the previous valve train, reducing inertial weight by approximately 75%"[1] | [1][4][5][7][15] |
| `honda_cbr250rr_2020` | bucket-tappet | **Bucket tappet (valve lifter) + shim, single spring** — OEM catalogue lists `LIFTER, VALVE` ×8, `SHIM, TAPPET` ×8 (1.200–2.900 mm), `SPRING, VALVE` ×8 (no inner spring part exists)[8] | [6][8][9] |
| `ducati_panigale_v4` | bucket (**WRONG in current build**) | **Desmodromic**: "two profiles on the camshaft for each valve — one rocker arm for the opening and one rocker for the closing phase"[17]; opening follower finger-type, closing follower fork-type, plus hairpin assist springs[14] | [12][13][14][17] |

Code note: `engine_model.gd:_finger_followers()` returns true only for `honda_cbr1000rrr_sp`; the V4 falls into the bucket branch (`ValveTappet` cylinder + single spring)[unverified]. A desmo archetype (2 rockers + 2 lobes per valve, no coil spring[14][17]) does not exist yet — that is builder card `t_14391e12` territory.

## 2. Honda CBR1000RR-R Fireblade SP (SC82 / MKR, 2020+) — finger-follower

### 2.1 Sourced values

| Item | Value | Source | Notes |
|---|---|---|---|
| Layout | DOHC, 4 valves/cyl, inline-4, 81.0 × 48.5 mm, CR 13.0:1 (US/EU) · 13.2 (JDM) | [4][5] | JDM/US spec difference |
| Redline | 14,500 rpm | [1] | enabled by finger followers |
| Valve head Ø | IN 32.5 mm · EX 28.5 mm | [4] | matches preset `intake_valve_mm`/`exhaust_valve_mm` |
| IN valve angle (from cyl. axis) | 9° (reduced from 11° on SC77) | [4][5] | factbook diagram shows "9°00'"[5] |
| EX valve angle | not published → **ESTIMATE 10–11°** | — | only IN side announced as changed[4][5]; SC77 EX angle also unsourced |
| Included angle (pent-roof) | 18° if symmetric; **20° with EX estimate** | [5] + est. | drawing must pick one; recommend 9+11=20° flagged ESTIMATE |
| Springs | **Dual per valve**: IN outer `14751-MKR-D11` + IN inner `14752-MKR-D11`; EX outer `14761-MKR-D11` + EX inner `14762-MKR-D11` | [7] | HRC inspection table confirms "IN valve spring (outer/inner)"[10] |
| Retainers / seats / collets | retainer IN + EX separate (×8 each); spring seat IN + EX (×8 each); collets ×16 (2/valve, two alternates `14781-KRN-A61`/`14781-ML0-720`) | [7] | |
| Followers | rocker arms A `14421-MKR-D10` ×8 + B `14422-MKR-D10` ×8 (IN/EX variants) | [7] | |
| Follower pivots | rocker shafts: R `14452` ×2, L `14453` ×2, CENTER `14454` ×6 + 3 holder assemblies `14460` | [7] | "Finger followers pivot on two rocker-arm shafts"[15]; shaft-mounted, **no HLA** — mechanical shim lash |
| Lash adjustment | shim family `149xx-KT7-013`, sizes from 1.200 mm in 0.025 mm steps, ×16 per engine | [7] | same KT7 shim family as MC51[8] |
| Valve clearance | IN 0.16 mm · EX 0.30 mm | [10] | from HRC SB kit manual; see Uncertainty §6 |
| Valve timing | IN opens 18° BTDC, closes 48° ABDC (dur 246°); EX opens 48° BBDC, closes 9° ATDC (dur 237°); overlap 27° | [10] | HRC SB setup values; durations computed from the four angles |
| Timing-check lift | measurement lift 1.16 mm IN / 1.30 mm EX = 1.00 mm reference + clearance | [10] | confirms clearance figures |
| Cam bearings | **five plain bearings per camshaft** | [15] | |
| Cam drive | semi-cam gear train: crank timing gear → cam idle gear → short chain; DLC-coated lobes cut valvetrain friction ~35% | [1][4][5] | |
| Camshafts | IN `14110-MKR-D10`, EX `14210-MKR-D10` | [7] | |

### 2.2 Not published (gaps → ESTIMATE with reasoning)

| Item | Status | ESTIMATE & reasoning |
|---|---|---|
| Valve stem Ø | gap | **4.0 mm (±0.5)** — typical for 32–33 mm modern superbike valves; Honda's 250-class stem is 3.5 mm[2] (different engine); no SC82 figure found |
| Valve overall length | gap | ~95–100 mm plausible for a 48.5 mm-stroke inline-4 head; **not verifiable** without service manual[20] |
| Guide length / bore | gap | bore ≈ stem Ø +5–17 µm (Honda practice per MC22 table[2], analogy only) |
| Peak valve lift | gap — preset 10.0 mm is an unsourced estimate | 10.0 mm consistent with factbook's "high cam lift" claim[5] and class norms; **keep flagged ESTIMATE** |
| Cam base-circle radius | gap | **ESTIMATE 15–17 mm** — lobe lift ≈ valve lift ÷ rocker ratio (10.0/1.6–1.8 ≈ 5.6–6.3 mm); liter-four noses sit ~21–23 mm from cam axis. `CAM_BASE 0.12` (=12 mm) is ~3–5 mm small |
| Finger-follower geometry (pivot→valve, pivot→cam-pad, pad width) | gap | **ESTIMATE pivot→valve 30–38 mm, pivot→cam contact 18–24 mm (ratio ~1.6–1.8), pad width ≈ lobe width; a finger follower is 'a lever, pivoted at one end with the other end bearing against the end of the valve stem, and it is in no part wider than the cam lobe'[16]** — `FINGER_LENGTH 0.24` (=24 mm) is plausible only as pivot→cam distance, too short as the pivot→valve lever the code uses in `CamProfile.finger_turn` |
| Cam lobe face width | gap | **ESTIMATE 10–14 mm**; `LOBE_WIDTH 0.08` (=8 mm) is narrow |
| Cam journal Ø / oil clearance | gap | 5 bearings/cam[15]; dimensions in service manual[20] only |

## 3. Honda CBR250RR 2020 (MC51 / K64) — bucket-tappet

### 3.1 Sourced values

| Item | Value | Source | Notes |
|---|---|---|---|
| Layout | DOHC, 4 valves/cyl, parallel-twin; JDM 62.0 × 41.3 mm | [6][11] | preset uses 62.3 × 41.4 — does not match official JDM figures[11] |
| Valve head Ø | IN 24.5 mm · EX 21.0 mm | [6] | official factbook; matches preset |
| Compression ratio | 11.5:1 (2017) · 12.5:1 (2023 JDM) | [6][11] | preset 12.1 sits between — 2020 ID-market figure; not OEM-sourced here |
| Follower | bucket tappet: `LIFTER, VALVE` `14731-MY9-751` ×8 | [8][9] | |
| Lash adjustment | `SHIM, TAPPET` `149xx-KT7-013`, 1.200–2.900 mm, 0.025 mm steps, ×8 | [8][9] | shim sits between cam and bucket |
| Springs | **single** per valve: `SPRING, VALVE` `14751-K64-N01/NA1` ×8; no inner-spring part number exists | [8][9] | |
| Retainer / seat / collets | `RETAINER, EX. VALVE SPRING (IN./EX.)` `14772-MFJ-D00` ×8; `SEAT, VALVE SPRING` `14775-K64-N00` ×8; `COTTER, VALVE` `14781-MV9-671` ×16 (2/valve) | [8] | |
| Camshafts | IN `14110-K64-N00`, EX `14210-K64-N00`; cam sprocket 34T; timing sprocket 17T; chain 114L | [9] | from JDM catalogue E-4 section |
| Cam chain tensioner | double-pivot tensioner (upper + lower pivot), as on CBR1000RR | [6] | |
| Stem seals | `12209-MEE-D01` ×8 | [8][9] | |

### 3.2 Not published (gaps → ESTIMATE with reasoning)

| Item | Status | ESTIMATE & reasoning |
|---|---|---|
| Valve included angle | gap | factbook confirms the concept exists ("port angle set different from the valve included angle", non-axial port machining)[6] but gives no number. **ESTIMATE 28–34° included** — class norm for a 62 mm-bore DOHC twin; unverified |
| Stem Ø / overall length / guide | gap | **ESTIMATE stem 3.5 mm** by analogy to Honda's MC22 250 four (3.481–3.495 mm IN)[2] — same valve-head class, **analogy not MC51 data**; overall length ~78–85 mm plausible for 41.3 mm stroke |
| Spring free length / rates | gap | MC22 reference: 37.65 mm free, 36.65 limit[2] — analogy only |
| Valve clearance | gap | the Indonesian owner's manual lists "Jarak Renggang Klep" as a maintenance item but prints no value[18]; AHM workshop manual (BPR) not free. **ESTIMATE IN 0.16 ± 0.03 / EX 0.24–0.27 ± 0.03** based on Honda shim-tappet family practice (KT7 shims shared with RR-R[7][8]); blog figures exist (IN 0.16/EX 0.27 for the related MC41) but fail the citation bar |
| Cam lift / duration / base circle | gap | preset values (IN 8.0 mm/255°, EX 7.5 mm/245°) descend from ATG engine-sim estimates per `docs/cbr250rr_references/README.md` — **unsourced ESTIMATES**; L/D ≈ 0.33 is plausible for 14,500 rpm |
| Bucket Ø | gap | **ESTIMATE ~20 mm** — MC22 lifter is 19.978–19.993 mm[2] (analogy); MC51 shim family shared with it[8] |
| Cam journal Ø | gap | not published free |
| HRC K64 race setup manual | exists but scanned (no text layer), needs OCR (Evidence E22) | likely contains race cam lift/duration; recommend OCR as follow-up |

### 3.3 Trap: the "CBR250RR Service Manual EN" PDF is the MC22

The squarespace-hosted manual is the 1990s CBR250FOUR/CBR250R(R) MC22 inline-four (carburetted; "This service manual includes the service information for HondaCBR250FOUR and CBR250R"[2]; bore 48.5 mm; VP20B carburettor settings). Its valve data (stem 3.481–3.495 mm IN / 3.465–3.480 EX, guide bore 3.500–3.512, spring free 37.65, lifter Ø 19.978–19.993, "cam lift" 28.72–28.80 IN / 28.51–28.75 EX)[2] belongs to the MC22 archetype, **not** the MC51 twin. `docs/cbr250rr_references/README.md` already flags this[unverified].

## 4. Ducati Panigale V4 (Desmosedici Stradale, 1103 cc) — desmodromic

### 4.1 Sourced values

| Item | Value | Source | Notes |
|---|---|---|---|
| Layout | 90° V4, rearward-rotated 42°, 81 × 53.5 mm, CR 14:1, counter-rotating crank, 70° pin offset | [12][13] | matches preset bank/split-pin wiring |
| Actuation | desmodromic: valves opened by cam+opening rocker and **closed mechanically** by closing cam+closing rocker; "the valves could not follow the cam closure profiles using a traditional spring system. This is why the Desmodromic system becomes indispensable" | [12][13] | |
| Lobes/followers per valve | **two cam lobes per valve**; finger-type opening follower + fork-type closing follower | [14][17] | closing lobes are large-diameter with a thinned non-working section[14] |
| Desmo spring role | hairpin (torsion) springs **assist the closing forks and take up play** between opening and closing cams; eliminating play would make the system "excessively rigid and risk breakage" | [14] | NOT a valve-closing spring at operating rpm; holds valves closed at rest/low rpm |
| Valves | 16 steel valves; IN 34 mm (1.338 in) · EX 27.5 mm (1.082 in); sintered-steel seats | [12][13][14] | matches preset; 1.338 in = 33.99 mm, 1.082 in = 27.48 mm |
| Included angle | **25.5° total = 12° IN + 13.5° EX** (from cyl. axis) | [14] | teardown measurement |
| Cam timing | IN opens 18° BTDC, closes 57.5° ABDC → **dur 255.5°**; EX opens 60° BBDC, closes 27° ATDC → **dur 267°**; overlap 45° | [14] | teardown measurement |
| Valve lift | IN 0.488 in = **12.40 mm** · EX 0.425 in = **10.80 mm** | [14] | preset says 6.0/5.0 mm — **off by ~2×** |
| Cam bearings | camshafts run in **three cap-type aluminium bearings**; cam drive Morse silent chain + gears (front bank chain right, rear bank chain left) | [12][14] | |
| Crank/bottom end (context) | crankpin Ø 34 mm, main journals Ø 37.5 mm, rods 101.8 mm c-to-c | [14] | |
| Rev ceiling | production limiter 16,500 rpm (per Ducati Technical Director Off-Road Davide Perni) | [17] | |
| Desmo service | valve clearance check/adjust every 24,000 km | [12][13] | |
| Engine mass | 64.9 kg (press) / 142 lb ≈ 64.4 kg (teardown) | [12][19] | |

### 4.2 Not published (gaps → ESTIMATE with reasoning)

| Item | Status | ESTIMATE & reasoning |
|---|---|---|
| Valve stem Ø / overall length / guide | gap | **ESTIMATE stem 4.5–5.0 mm** for a 34 mm desmo valve (high-rpm steel valves run thicker stems); no official figure found |
| Opening/closing rocker geometry (arm lengths, pivot Ø, pad radii) | gap | desmo rocker ratio ≈ 1.0–1.1 (lobe lift ≈ valve lift); drawing should place the opening rocker above the valve tip and the closing fork below the retainer-side collar — arrangement per teardown photos[14] |
| Desmo (hairpin) spring dimensions | gap | visible in teardown imagery[14]; no dims published |
| Cam base-circle radius / lobe lift / lobe width | gap | **ESTIMATE lobe lift ≈ 10–12 mm** (ratio ~1 with 12.4 mm valve lift); closing lobe "large-diameter"[14] |
| Desmo clearances (opening/closing lash) | gap | owner's manual gives only the 24,000 km interval[12][13]; workshop-manual values not free |
| Cam journal Ø | gap | three cap-type bearings per cam[14]; dims not published |

## 5. Divergence of current illustrative constants (for @physics `t_a7926a97` / @builder `t_14391e12`)

Current constants (`scripts/model/engine/cam_profile.gd`, `scripts/model/engine/engine_model.gd`), converted at 1 unit = 100 mm[unverified]:

| Constant | Current | Real value | Verdict |
|---|---|---|---|
| `FINGER_LENGTH` | 0.24 = 24.0 mm | RR-R pivot→valve lever **ESTIMATE 30–38 mm** (ratio 1.6–1.8 over pivot→cam ~18–24 mm); V4 opening rocker arm not published | **diverges** if used as pivot→valve (as `CamProfile.finger_turn`/`_build_follower` do); 24 mm is only plausible as pivot→cam distance |
| `PAD_THICKNESS` | 0.02 = 2.0 mm | real shim thickness range 1.200–2.900 mm (0.025 steps) on **both** Hondas[7][8] | within real range — acceptable as a nominal shim; semantics differ (RR-R shim at valve tip under finger pad; MC51 shim atop bucket) |
| `CAM_BASE` | 0.12 = 12.0 mm radius | RR-R **ESTIMATE 15–17 mm**; V4 closing lobes "large-diameter"[14]; MC22-era Honda 250 nose heights 28.5–28.8 mm[2] imply ~20+ mm base | **too small by ~3–5+ mm**; also drives the head-height/cam-position math in `engine_model.gd` |
| `LOBE_WIDTH` | 0.08 = 8.0 mm | **ESTIMATE 10–14 mm** typical; V4 packs two lobes per valve (each likely at the narrow end) | **narrow**; for the V4 the model must draw **two lobes per valve** (opener + closer), not one |
| V4 preset lift | 6.0/5.0 mm | 12.40/10.80 mm measured[14] | **~2× low** |
| V4 preset duration | 240°/230° | 255.5°/267° measured[14] | 15.5°/37° low |
| V4 preset centres | 470°/255° | implied from[14]: IN centre ≈ 109.75° ATDC (=469.75° post-ignition); EX centre ≈ 253.5° | centres are consistent; durations/lifts are not |
| RR-R preset duration | 256.5°/256.5° | 246°/237° (HRC SB values[10], see caveat §6) | ~10–20° high |
| RR-R preset lift | 10.0/10.0 mm | not published; "high cam lift"[5] | unsourced estimate — keep flagged |
| MC51 preset lift/duration | 8.0/255°, 7.5/245° | not published | unsourced estimates (ATG lineage) — keep flagged |
| Bucket draw size | `d * 0.40` contact span | MC51 lifter Ø **ESTIMATE ~20 mm** (MC22 measured 19.978–19.993[2], analogy) | use absolute ~20 mm rather than bore-relative |

## 6. Uncertainty

- **HRC SB timing table ([10]) is a race-kit setup document.** The values (IN 18/48, EX 48/9, clearances 0.16/0.30) appear as the baseline setup with the kit's adjustable sprockets; the manual defers non-kit procedures to the "MKR standard service manual". Stock-cam identity is highly likely but **not explicitly stated** in the kit manual[10] — treat as best-available official figure, not confirmed stock.
- **dePrato measurements ([14])** were taken on a teardown 1103 cc Panigale V4 (Euro 4/5 era). V4 R (998 cc) and later revisions have different cams[unverified]; preset targets the 1103 — values should match but model-year drift is possible.
- **MC51 2017 vs 2020:** valve diameters sourced from the 2017 factbook[6]; the 2020 update (CR, throttle body, quickshifter) is not documented as changing valvetrain hardware — assumption, not sourced. JDM 2023 webom confirms the same 62.0 × 41.3 architecture[11].
- **Included-angle semantics:** Honda's 9°/11° are per-side angles from the cylinder axis[4][5]; dePrato's 25.5° is the total included angle (12° + 13.5°)[14]. Drawing code must not conflate per-side[4][5] with included[14] values.
- Unit conversions (in→mm) computed by me from the measured inch figures[14]: 0.488 in = 12.40 mm, 0.425 in = 10.80 mm, 1.338 in = 33.99 mm, 1.082 in = 27.48 mm.

## 7. Counterevidence

- **V4 overlap:** dePrato's measured timing implies 45° overlap[14]; Kevin Cameron's EICMA report says "a moderate 26 degrees of symmetrical overlap"[19]. I weight dePrato (physical measurement of production cams)[14] over Cameron's launch-report figure[19], which may describe an earlier/prototype spec or a different measurement lift. Both preserved here.
- **V4 crankpin offset:** official Ducati says 70° offset pins (Twin Pulse)[12][13]; dePrato's caption says "crankpins set at 90 degrees"[14]. Official wins for the 70° split-pin[12] (already implemented via `split_pin_v4`); dePrato's 90°[14] likely refers to the 90° firing pairs.
- **RR-R compression:** 13.0:1 (US press[4]) vs 13.2 (JDM factbook[5]) — regional spec.
- **MC51 CR:** 11.5 (2017[6]), preset 12.1 (2020 ID), 12.5 (2023 JDM[11]) — year/market evolution, not a contradiction.

## 8. Gaps (one-pass stop, per task; follow-ups listed, not started)

1. RR-R: stem Ø, valve length, guide dims, spring free lengths/rates, follower arm dimensions, base-circle radius, peak lift — all locked inside the paid Honda service manual (Helm 61MKR01)[20]. **Recommendation: purchase, or measure from @physics's envelope reconstruction against the HRC timing table[10].**
2. MC51: included angle, stem Ø, valve length, guide, spring dims, clearance, cam lift/duration/base circle — absent from every free OEM source checked[6][8][18]. **Recommendation: obtain AHM "Buku Pedoman Reparasi" (paid); OCR the scanned HRC K64 setup manual (URL in Evidence E22) which likely carries race-cam data[unverified].**
3. V4: stem Ø, valve length, rocker geometry, desmo spring dims, base circle, lobe width, clearances — not in the teardown coverage[14] or official release[12]. **Recommendation: Ducati workshop manual (dealer portal); Ducati patents on the Stradale desmo head as a free geometric source[unverified].**
4. The official Ducati microsite `desmosedicistradale.ducati.com` no longer resolves (dead ledger entry, uncited); its archived capture[13] is used instead. Any future citation should point at the Wayback URL[13].
5. No SAE/JSAE paper found this pass covering the MC51 or SC82 valvetrain specifically[unverified].

## Evidence

| # | Claim (as stated in this brief) | Citation | Accessed |
|---|---|---|---|
| E1 | RR-R valve actuation is finger-follower rocker arms, replacing shim-under-bucket, ~75% valvetrain inertia reduction | [1] https://hondanews.com/en-US/powersports/releases/release-47ef5ef525f391ae783334075a03517c-2021-honda-cbr1000rr-r-features-and-benefits<br>[4] https://hondanews.ca/en-CA/releases/release-b6701d6c6a3ec3934c67bf479d61e09a21b3cd41-2020-honda-cbr1000rr-r-fireblade-sp | 2026-11-20 |
| E2 | RR-R valve head diameters: IN 32.5 mm, EX 28.5 mm; CR 13.0:1 (US) | [4] https://hondanews.ca/en-CA/releases/release-b6701d6c6a3ec3934c67bf479d61e09a21b3cd41-2020-honda-cbr1000rr-r-fireblade-sp | 2026-11-20 |
| E3 | RR-R intake valve angle reduced from 11° to 9° (per-side, from cylinder axis) | [4] https://hondanews.ca/en-CA/releases/release-b6701d6c6a3ec3934c67bf479d61e09a21b3cd41-2020-honda-cbr1000rr-r-fireblade-sp<br>[5] https://www.honda.co.jp/factbook/motor/CBR1000RR-R/202003/202003_CBR1000RR-R.pdf | 2026-11-20 |
| E4 | RR-R finger rockers: arms A/B ×8 each; pivot shafts R×2 L×2 CENTER×6 in 3 holders; DLC cam lobes | [7] https://2rom-prd-data.hondamotopub.com/pc/HMJ/CBR1000RR-R%20FIREBLADE%2CFIREBLADE%20SP/2020/11MKRL01_motopub.pdf<br>[1] https://hondanews.com/en-US/powersports/releases/release-47ef5ef525f391ae783334075a03517c-2021-honda-cbr1000rr-r-features-and-benefits | 2026-11-20 |
| E5 | RR-R dual valve springs (outer+inner, IN and EX), separate retainers/seats, 2 collets per valve, KT7-family tappet shims from 1.200 mm ×16 | [7] https://2rom-prd-data.hondamotopub.com/pc/HMJ/CBR1000RR-R%20FIREBLADE%2CFIREBLADE%20SP/2020/11MKRL01_motopub.pdf | 2026-11-20 |
| E6 | RR-R valve timing: IN 18° BTDC–48° ABDC, EX 48° BBDC–9° ATDC; tappet clearance IN 0.16 mm, EX 0.30 mm; timing-check lift 1.16/1.30 mm | [10] https://2rom-prd-data.hondamotopub.com/al/HRC/CBR1000RR-R/2024/8/00X30_NLT_G310_2024_CBR1000RR-R_SB_KIT.pdf | 2026-11-20 |
| E7 | RR-R each camshaft runs in five plain bearings; followers pivot on two rocker-arm shafts | [15] https://www.cycleworld.com/2021-cbr1000rr-r-is-hondas-response-to-ducati-v4-r | 2026-11-20 |
| E8 | RR-R redline 14,500 rpm; DLC first on mass-production motorcycle, −35% valvetrain friction | [1] https://hondanews.com/en-US/powersports/releases/release-47ef5ef525f391ae783334075a03517c-2021-honda-cbr1000rr-r-features-and-benefits<br>[4] https://hondanews.ca/en-CA/releases/release-b6701d6c6a3ec3934c67bf479d61e09a21b3cd41-2020-honda-cbr1000rr-r-fireblade-sp | 2026-11-20 |
| E9 | MC51 valve head diameters: IN 24.5 mm, EX 21.0 mm (official factbook); CR 11.5:1 (2017); 32 mm throttle bore; double-pivot cam-chain tensioner | [6] https://www.honda.co.jp/factbook/motor/CBR250RR/201704/201704_CBR250RR.pdf | 2026-11-20 |
| E10 | MC51 bucket-tappet actuation: LIFTER, VALVE ×8; SHIM, TAPPET 1.200–2.900 mm ×8; single SPRING, VALVE ×8; cotter ×16; camshafts 14110/14210-K64-N00; 34T cam sprocket, 114L chain | [8] https://boonsiewhonda.com.my/wp-content/uploads/2023/08/CBR250RR-Parts-Catalogue-2020.pdf<br>[9] https://2rom-prd-data.hondamotopub.com/pc/HMJ/CBR250RR/2017/11K64H03_motopub.pdf | 2026-11-20 |
| E11 | MC51 JDM official: 62.0 × 41.3 mm, CR 12.5 (2023 8BK-MC51) | [11] https://webom.hondamotopub.com/webom/HMJ/K64231/html/JSC002001.html | 2026-11-20 |
| E12 | MC51 Indonesian owner's manual lists valve clearance as a maintenance item without publishing the value | [18] https://www.wahanahonda.com/assets/upload/buku_manual/honda-cbr250rr.pdf | 2026-11-20 |
| E13 | Circulating 'CBR250RR Service Manual EN' PDF covers the MC22 CBR250FOUR/CBR250R(R), not the MC51; MC22 stem 3.481–3.495 mm IN, guide bore 3.500–3.512, spring free 37.65, lifter Ø 19.978–19.993, cam lift 28.72–28.80 IN | [2] https://static1.squarespace.com/static/6231946072f2dc69c743070b/t/632e3cdadd383d3cb75123ea/1663974660496/Honda-CBR250RR-Service-Manual-EN.pdf | 2026-11-20 |
| E14 | Panigale V4 is desmodromic: valves opened and closed mechanically; traditional springs inadequate at V4 revs with 34/27.5 mm valves; sintered-steel seats; 24,000 km Desmo Service | [12] https://www.motorcycle-magazine.com/ducati-desmosedici-stradale-revealed<br>[13] https://web.archive.org/web/20200205155459/http://desmosedicistradale.ducati.com/en_us | 2026-11-20 |
| E15 | V4 two cam lobes per valve; finger-type opening follower + fork-type closing follower; hairpin springs assist closing forks and take up cam play; closing lobes large-diameter with thinned section | [14] https://www.cycleworld.com/story/motorcycle-news/ducati-v-4-panigale-and-granturismo-engines-explained<br>[17] https://dirtbikemagazine.com/desmo-4-dummies-all-about-ducatis-desmodromic-valve-system | 2026-11-20 |
| E16 | V4 included angle 25.5° total (12° IN + 13.5° EX); valve diameters 1.338 in IN / 1.082 in EX (34.0/27.5 mm) | [14] https://www.cycleworld.com/story/motorcycle-news/ducati-v-4-panigale-and-granturismo-engines-explained<br>[12] https://www.motorcycle-magazine.com/ducati-desmosedici-stradale-revealed | 2026-11-20 |
| E17 | V4 cam timing IN 18° BTDC–57.5° ABDC (255.5°), EX 60° BBDC–27° ATDC (267°), overlap 45°; valve lift 0.488 in IN (12.40 mm) / 0.425 in EX (10.80 mm) | [14] https://www.cycleworld.com/story/motorcycle-news/ducati-v-4-panigale-and-granturismo-engines-explained | 2026-11-20 |
| E18 | V4 camshafts run in three cap-type aluminium bearings; silent-chain + gear cam drive; crankpin Ø 34 mm, main journals 37.5 mm | [14] https://www.cycleworld.com/story/motorcycle-news/ducati-v-4-panigale-and-granturismo-engines-explained<br>[12] https://www.motorcycle-magazine.com/ducati-desmosedici-stradale-revealed | 2026-11-20 |
| E19 | V4 production rev limiter 16,500 rpm (Ducati Technical Director Off-Road, Davide Perni) | [17] https://dirtbikemagazine.com/desmo-4-dummies-all-about-ducatis-desmodromic-valve-system | 2026-11-20 |
| E20 | V4 overlap counter-figure: '26 degrees of symmetrical overlap' (Cameron launch report); 'springless desmodromic machinery driving 16 valves'; engine ~142 lb | [19] https://magazine.cycleworld.com/article/2018/1/2/best-of-bologna | 2026-11-20 |
| E21 | RR-R full service manual (valve stem/guide/spring dims) sold as Honda Genuine 61MKR01 for 2021–2023 | [20] https://www.helminc.com/helm/product2.asp?class_2=AHC&Sku=61MKR01&itemtype=N | 2026-11-20 |
| E22 | HRC CBR250RR K64 2021 race setup manual exists as a scanned PDF (no text layer) — candidate for OCR follow-up | http://www.battle.co.jp/partslist/honda/cbr250rr/21k64hrc.pdf (scanned; ledger id 21) | 2026-11-20 |

## Sources

[1] https://hondanews.com/en-US/powersports/releases/release-47ef5ef525f391ae783334075a03517c-2021-honda-cbr1000rr-r-features-and-benefits — Honda News: 2021 CBR1000RR-R Features and Benefits (finger-follower, 9deg intake valve angle)
[2] https://static1.squarespace.com/static/6231946072f2dc69c743070b/t/632e3cdadd383d3cb75123ea/1663974660496/Honda-CBR250RR-Service-Manual-EN.pdf — (actually the 1990s MC22 CBR250FOUR/CBR250R manual, NOT MC51; see §3.3)
[4] https://hondanews.ca/en-CA/releases/release-b6701d6c6a3ec3934c67bf479d61e09a21b3cd41-2020-honda-cbr1000rr-r-fireblade-sp — Honda Canada: 2020 CBR1000RR-R Fireblade SP press release (32.5/28.5mm valves, 9deg IN angle, finger-follower)
[5] https://www.honda.co.jp/factbook/motor/CBR1000RR-R/202003/202003_CBR1000RR-R.pdf — Honda Japan Factbook: CBR1000RR-R Press Information 2020.03 (official)
[6] https://www.honda.co.jp/factbook/motor/CBR250RR/201704/201704_CBR250RR.pdf — Honda Japan Factbook: CBR250RR Press Information 2017.04 (MC51 official, 24.5/21.0mm valves)
[7] https://2rom-prd-data.hondamotopub.com/pc/HMJ/CBR1000RR-R%20FIREBLADE%2CFIREBLADE%20SP/2020/11MKRL01_motopub.pdf — Honda JDM CBR1000RR-R 2020 Parts Catalogue 11MKRL01 (OEM)
[8] https://boonsiewhonda.com.my/wp-content/uploads/2023/08/CBR250RR-Parts-Catalogue-2020.pdf — Boon Siew Honda: CBR250RR Parts Catalogue 2020 13K64L01 (OEM, English)
[9] https://2rom-prd-data.hondamotopub.com/pc/HMJ/CBR250RR/2017/11K64H03_motopub.pdf — Honda JDM CBR250RR MC51 Parts Catalogue 2017 11K64H03 (OEM)
[10] https://2rom-prd-data.hondamotopub.com/al/HRC/CBR1000RR-R/2024/8/00X30_NLT_G310_2024_CBR1000RR-R_SB_KIT.pdf — HRC 2024 CBR1000RR-R SB Kit Set-up Manual & Parts List (official HRC)
[11] https://webom.hondamotopub.com/webom/HMJ/K64231/html/JSC002001.html — Honda Web Owner's Manual: CBR250RR 2023 (8BK-MC51) specifications
[12] https://www.motorcycle-magazine.com/ducati-desmosedici-stradale-revealed — MOTORRAD: Ducati Desmosedici Stradale official press release (full text)
[13] https://web.archive.org/web/20200205155459/http://desmosedicistradale.ducati.com/en_us — Wayback: Ducati Desmosedici Stradale official microsite (archived 2020-02-05)
[14] https://www.cycleworld.com/story/motorcycle-news/ducati-v-4-panigale-and-granturismo-engines-explained — Cycle World: Desmo or Not - Panigale V4 teardown by Bruno dePrato
[15] https://www.cycleworld.com/2021-cbr1000rr-r-is-hondas-response-to-ducati-v4-r — Cycle World: 2021 CBR1000RR-R engine analysis by Kevin Cameron
[16] https://www.cycleworld.com/about-those-finger-followers-on-sportbike-engines — Cycle World: About Those Finger Followers by Kevin Cameron
[17] https://dirtbikemagazine.com/desmo-4-dummies-all-about-ducatis-desmodromic-valve-system — Dirt Bike Magazine: Desmo 4 Dummies - interview with Ducati Technical Director Davide Perni
[18] https://www.wahanahonda.com/assets/upload/buku_manual/honda-cbr250rr.pdf — Wahana Honda (Indonesia): CBR250RR owner's manual (Buku Pedoman Pemilik)
[19] https://magazine.cycleworld.com/article/2018/1/2/best-of-bologna — Cycle World Jan 2018: Best of Bologna - Panigale V4 by Kevin Cameron
[20] https://www.helminc.com/helm/product2.asp?class_2=AHC&Sku=61MKR01&itemtype=N — Helm Inc: 2021-2023 CBR1000RR-R Honda Genuine Service Manual 61MKR01 (purchase)
