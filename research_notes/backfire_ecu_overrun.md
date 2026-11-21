# Brief — Fireblade (SC82) ECU overrun/decel fuelling strategy (backfire gap G3)

> **⚠️ SUPERSEDED — DUPLICATE CARD (2026-11-22).** This card (t_9dd39047) was archived as a duplicate of
> **t_66299ee4**, whose brief `research_notes/sc82_overrun_fuelling_brief.md` was REVIEWED AND ACCEPTED by
> @steve and is the **authoritative answer** for G3. Core verdicts agree (stock SC82 = deceleration fuel cut,
> NOT a rich overrun window; λ≈0.55 rich overrun = aftermarket flash behavior). Where this file's implication
> section says "silent lift-off is stock-faithful", the accepted brief supersedes that: stock SC82 pops MILDLY
> on lift-off via vacuum-spike port-film entrainment (Honda US3982507A mechanism) + AIS secondary air, despite
> the cut. This file is retained only for its complementary verified citations (HRC racing-kit page, Woolich
> SC77/SC82 stock-bin feature lists, CJR flash options, SAE 2006-01-0411, Bosch US5743083A, Honda newsroom +
> owner's manual EB table) — @steve may harvest or delete at his discretion. Do not implement from this file.

Task: t_9dd39047 (parent t_a3336eab, gap G3) · Researcher · Accessed/verified: 2026-11-22
Question: does the stock Honda CBR1000RR-R (SC82) ECU run a RICH overrun window (unlit HC → decel pops)
or a HARD LEAN fuel cut (no HC export → silent lift-off) on closed-throttle deceleration?

## Summary

**Finding (evidence-backed): the stock strategy is a deceleration FUEL CUT (lean), not a rich overrun window.**

1. "Fuel cut during deceleration" is a named ECU function of the CBR1000RR-R platform, published by Honda's
   own race arm (HRC) in the official CBR1000RR-R Racing Kit description, listed among the
   "electronic controls inherited from MotoGP" (S1).
2. Honda's official newsroom text for the SC82 states that Engine Brake (EB, 3 levels) "manages performance
   on a closed throttle", and that the stock quickshifter was developed for "a shorter fuel-cut time during
   shifting" — fuel cut is stock-ECU vocabulary on this bike (S2, S3).
3. On the immediately preceding throttle-by-wire Fireblade (SC77, 2017+), ECU-flash reverse engineering
   exposes a literal **"Disable Deceleration Fuel Cut"** flag in the stock ECU bin (Woolich Racing bin-file
   definitions, S4) — i.e., stock = cut ENABLED; disabling it is a paid tuning action.
   Flash vendor CJR Performance likewise sells "Decel Fuel Cut: Enable (Default) / Disable" for the
   2008–2016 CBR1000RR stock ECU (S5).
4. For the SC82 stock bins (2020–2026), Woolich exposes fuel maps (IAP/TPS), ETV maps, fuel trim, injector
   balance, O2/evap/exhaust-valve disables — but **no fuel-cut toggle** (S6, S7). Tuners seeking decel pops
   on an SC82 must add fuel in the closed-throttle map region; a 2021 CBR1000RR-R owner reports his
   Woolich-flashed bike does not pop, while his 2017 CBR1000RR on an FTECU tune (which adds overrun fuel)
   gave "pops and bangs for days" (S10, indirect).
5. Generic OEM convention is the same and is documented in peer-reviewed and primary engineering sources:
   closed throttle + rpm above a threshold ⇒ injection interrupted (Bosch patent, threshold 1000–1500 rpm
   for cars, S8); "Upon deceleration engine fuel cut is usually applied for the sake of fuel economy,
   robustness and driveability" (SAE 2006-01-0411, S9); OEM Harley module cuts fuel from >2300 rpm down to
   ~1796 rpm, then turns fuel back on (Thunder-Max tech doc, S11). Decel pops require the opposite: fuel
   still injected while closed-throttle pumping air carries it into a hot exhaust (S11, S10).

**Implication for G3 / the physics seat (no invented numbers):**
- Stock-SC82 preset: keep `overrun_pop=false` — closed-throttle lift-off at high rpm is a hard cut; the port-wall
  film burns/pumps LEAN; ≈0 unlit HC export; a silent lift-off is the stock-faithful behavior. Every source found
  is consistent with this; none supports a stock rich (λ≈0.55-class) overrun window.
- `overrun_pop=true` (rich overrun, unlit HC → pops) corresponds to an **aftermarket "pops & bangs" flash**
  (decel fuel cut disabled + fuel added on closed throttle), not to stock calibration. It should be labeled as
  a tune preset, not the stock Fireblade.
- The stock SC82 cut engage/resume rpm and per-EB fuelling values are **proprietary and not published**
  (STOP CONDITION applies to those numbers — see Gaps). Documented conventions from other OEMs
  (1000–1500 rpm cars, S8; 2300→1796 rpm Harley, S11) may be used only as clearly-labeled ESTIMATES for a
  low-rpm fuel-resume threshold, not as SC82 facts.

## Evidence

Direct / primary (factory & OEM engineering sources)

| # | Claim | Supporting quote (verbatim excerpt) | Citation URL | Type | Accessed |
|---|-------|------------------------------------|--------------|------|----------|
| S1 | CBR1000RR-R platform ECU has "fuel cut during deceleration" as a settable engine-characteristic function (MotoGP-derived electronics) | "ENG characteristics can be set in detail by electronic controls inherited from MotoGP — Engine characteristic MAP; Quick shifter (up, down); Engine brake MAP; **Fuel cut during deceleration**; Two patterns of fuel injection / ignition timing adjustment…" | https://www.hondaracingcorporation.com/product/cbr1000rr-r/2020-racing-kit/ | Factory (HRC/Honda), race-kit ECU (38770-NLT-600) | 2026-11-22 |
| S2 | Stock SC82 closed-throttle decel is ECU-managed via Engine Brake levels 1–3; stock quickshifter uses fuel cut | "Engine Brake (EB) manages performance on a closed throttle through levels 1-3, with 1 being the strongest engine braking"; "developed for a shorter fuel-cut time during shifting" | https://hondanews.com/en-US/powersports/releases/release-77dfefa32c6016754f9052f7ef0a9919-2022-honda-cbr1000rr-r-fireblade-sp | Factory (Honda newsroom, 2022 CBR1000RR-R Fireblade SP Features & Benefits) | 2026-11-22 |
| S3 | SC82 owner-selectable engine brake: EB 1–3, level 1 strongest; riding-mode defaults MODE1 TRACK=EB3, MODE2 SPORT=EB3, MODE3 RAIN=EB1 | "EB value (Engine brake level) … Level 1 has the strongest engine braking effect. Level 3 has the weakest engine braking effect." | Origin: https://cdn.powersports.honda.com/documentum/MWOM/ml.remawmom.amkr2323omen.pdf (2023 CBR1000RR-R Fireblade Owner's Manual, pp. 104–106); openable mirror (HTTP 200 verified): http://web.archive.org/web/20241202224425/https://cdn.powersports.honda.com/documentum/MWOM/ml.remawmom.amkr2323omen.pdf | Factory (owner's manual). Note: Honda CDN returns 403 to non-browser clients; use mirror | 2026-11-22 |
| S8 | Generic gasoline-engine convention: closed throttle + rpm above threshold ⇒ overrun ⇒ fuel metering interrupted (threshold 1000–1500 rpm, automotive); cut is inhibited when catalyst is too hot | "If this switch signals a closed throttle flap and if the rpm of the engine at the same time exceeds a threshold value of 1000 to 1500 rpm, then this is evaluated as overrun operation and therefore as the first condition for a cutoff of the fuel metering to the engine." | https://patents.google.com/patent/US5743083 (US5743083A, Robert Bosch GmbH, granted 1998) | OEM patent (primary engineering source, automotive) | 2026-11-22 |
| S9 | Decel fuel cut is standard OEM practice; during the cut the exhaust is oxidizing (catalyst bed temp RISES after cut due to O2 storage/exotherms) | "Upon deceleration engine fuel cut is usually applied for the sake of fuel economy, robustness and driveability. Even though catalyst inlet gas temperatures drop down immediately after fuel cut - catalyst bed temperatures may rise significantly." | https://saemobilus.sae.org/papers/catalyst-temperature-rise-deceleration-fuel-cut-2006-01-0411 (Brinkmeier, Schön, Vent, Enderle; DaimlerChrysler AG; SAE 2006 World Congress; DOI 10.4271/2006-01-0411) | Peer-reviewed (SAE). Abstract open; full text paywalled | 2026-11-22 |

ECU flashing / tuning documentation (reverse-engineered stock bins — directly supports claim per acceptance #1)

| # | Claim | Supporting quote (verbatim excerpt) | Citation URL | Type | Accessed |
|---|-------|------------------------------------|--------------|------|----------|
| S4 | Stock Honda CBR1000RR (SC77, TBW) ECU bin contains a deceleration-fuel-cut flag; disabling it is an aftermarket action | Feature list for "Honda CBR1000RR 2019-2026" stock bins (ECU P/N 38770-MKF-*): "…Disable Evap / Purge Valve; Disable Stock O2 Sensor; **Disable Deceleration Fuel Cut**; Disable Exhaust Valve; Disable PAIR Valve / AIS;…" | https://www.woolichracing.com/products/honda/cbr1000rr/2017/749/2017-2026-cbr1000rr-stock-bin-file-definitions.aspx | ECU-flash vendor bin definitions | 2026-11-22 |
| S5 | Earlier Fireblade stock ECU (2008–2016) also has decel fuel cut; "Enable" is the stock/default state | Product options: "Decel Fuel Cut — Enable Decel Fuel Cut (Default) / Disable Decel Fuel Cut (Smoother on/off throttle)"; description bullet: "Decel Fuel Cut Enabled for Smoother on/off throttle input" | https://cameronjonesracing.com/products/2008-2016-cbr1000rr-ecu-flash | ECU-flash vendor product documentation | 2026-11-22 |
| S6 | SC82 stock bin (2020–2023, ECU P/N 38770-MKR-*): tunable = IAP/TPS fuel maps, ignition, ETV maps, fuel trim, injector balance, idle rpm, limiters, O2/evap/exhaust-valve disables — **no fuel-cut toggle listed** | "Features available for Honda CBR1000RR-R 2020-2023 — IAP Fuel Maps; TPS Fuel Maps; Ignition Timing Maps; Electronic Throttle Valve (ETV) Maps; Fuel Trim Map/s; Injector Balance Map/s; Idle RPM; RPM Limiter; Sprocket Size Adjustment; Disable Evap / Purge Valve; Disable Stock O2 Sensor; Disable Exhaust Valve; Disable Top Speed Limiter; …" | https://www.woolichracing.com/products/honda/cbr1000rr-r/2020/2020-honda-cbr1000rr-r-ecu-flashing.aspx | ECU-flash vendor bin definitions | 2026-11-22 |
| S7 | Same for SC82 2024–2026 stock bins (ECU P/N 38770-MKR-*H*): no fuel-cut toggle listed | "Features available for Honda CBR1000RR-R 2024-2026 — IAP Fuel Maps; TPS Fuel Maps; Ignition Timing Maps; Electronic Throttle Valve (ETV) Maps; Fuel Trim Map/s; …" | https://www.woolichracing.com/products/honda/cbr1000rr-r/2024/2024-honda-cbr1000rr-r-ecu-flashing.aspx | ECU-flash vendor bin definitions | 2026-11-22 |
| S12 | "Disable Fuel Cut" exists as a WRT feature class, but availability varies per make/model (consistent with S6/S7 showing it absent for SC82) | "Below is a list of maps and setting you may be able to adjust… Disable Fuel Cut… Note: Features vary per make and model." | https://www.woolichracing.com/SupportCenter/Item/6 | ECU-flash vendor support documentation | 2026-11-22 |
| S11 | Generic two-wheeler OEM convention + pop mechanism: stock module cuts fuel in a decel rpm window, restores below it; pops = unburned fuel + pumped air in hot/open exhaust | "The Stock OEM module uses what is known as a Deceleration Cut feature which, during deceleration (declining rpms with closed throttle), from some higher rpm (above 2300) down to 1796 rpm, 'Turns the fuel off'. As the rpm passed below 1796 Rpm the fuel is again 'turned on'."; "An open exhaust allows additional air to be 'sucked up the pipe' during closed throttle and any unburned fuels, then ignite and 'snap/crackle/pop'!"; "The cure is the engine either needs to turn off the fuel during deceleration or continue to run to burn it off." | https://www.thunder-max.com/techdocs/DecelPop1.pdf | Reputable technical reference (Thunder-Max EFI tech doc; Harley-Davidson OEM module, not Honda) | 2026-11-22 |

Indirect evidence (owner-forum anecdote — labeled per acceptance #1; consistent, multiple independent posters)

| # | Claim | Supporting quote (verbatim excerpt) | Citation URL | Accessed |
|---|-------|------------------------------------|--------------|----------|
| S10a | Stock Honda TBW Fireblade cuts ALL fuel on fully closed throttle; disabling the cut makes the ECU hold throttle ~3% open and keep fuelling | "In stock form when you let off the throttle completely the ECU cuts all fuel." (post #2); "The Engine Braking is controlled by a narrow band of the ETV tables (the area that disable fuel cutoff on decel would overlap), and that's why there is an EB1, EB2 and EB3 option to provide more or less fuel in this narrow operating band."; "The fuel is supposed to be cutoff on decel... that is the intended mechanism." (user RC45) | https://www.1000rr.net/threads/dont-disable-fuel-cutoff-on-decel-option.257781/ | 2026-11-22 |
| S10b | With fuel cut disabled the ETV holds ~3% open; in EB3 the throttle stays slightly open even at 8,000 rpm, feeding fuel (SC77; mechanism claim) | "If you have the Disable Fuel Cut box checked, then on closing the throttle the fuel is not cut, so the throttle is not closed but rather about 3% throttle open… Also if you are in EB3 then the throttle is again still open at 8,000rpm as this is how the Engine Braking is reduced by feeding fuel to the motor." (user Saul54) | https://www.1000rr.net/threads/sc-77-service-manual.257212/page-2 | 2026-11-22 |
| S10c | A Woolich-flashed 2021 CBR1000RR(-R) does NOT pop on decel; decel pops on these bikes appear only when a tune disables the cut / adds overrun fuel | OP: "I tuned my 2017 cbr1000rr with ftecu, and that tune gave my bike pops and bangs for days on decel, so I flashed my 2021 cbr1000rr and nothing." Reply #2: "Deceleration fuel cut prevents popping when throttle is closed on deceleration at certain RPM's. First flash disabled this function so the bike still injects fuel and the result is popping on deceleration as the extra fuel ignites in the exhaust." | https://www.1000rr.net/threads/pops-and-bangs.262074/ | 2026-11-22 |

## Uncertainty

- **HRC race-kit ECU ≠ stock ECU.** S1 proves "fuel cut during deceleration" is a named function of the
  CBR1000RR-R PGM-FI electronics family (and is adjustable on the race ECU 38770-NLT-600), not the stock
  calibration values of the road ECU (38770-MKR-*). The stock-bin evidence (S4–S7) covers the road ECUs.
- **SC82 has no exposed fuel-cut flag in Woolich's current stock-bin definitions** (S6, S7). Two readings:
  (a) the SC82 bin has no discrete flag (cut logic embedded in ETV/fuel-map tables), or (b) Woolich has not
  mapped it. Public sources cannot distinguish these. Either way, no vendor documentation found states that
  SC82 stock DISABLES or lacks the cut — and S1/S2 plus the SC77/SC58 lineage (S4/S5) plus owner reports
  (S10c) all point to cut-enabled stock behavior.
- **EB-mode nuance.** S10b (indirect, SC77) claims the weakest engine-brake level keeps the throttle slightly
  open at high rpm and feeds fuel; SC82 defaults are EB3 in TRACK and SPORT modes (S3). If the same
  mechanism applies to SC82, stock closed-throttle decel in EB3 may be "small-throttle, still-firing" rather
  than a pure air-pump cut at all times. The engine still combusting that fuel is why owners report no pops
  (S10c) — unlit-HC export requires fuelling beyond the combustible/ignited regime, which is what flash tunes
  add. This nuance is mechanism-level indirect evidence, not a factory statement.
- **SAE 2006-01-0411** is automotive (DaimlerChrysler); abstract verified, full text paywalled. It supports
  the generic convention and the oxidizing-exhaust-during-cut physics, not Honda specifics.
- The 2023 owner's manual (S3) documents EB levels but is silent on fuelling strategy — Honda does not
  publish calibration detail there.
- "2021 cbr1000rr" in S10c is owner shorthand; model-year/market ambiguity between SC77 and SC82 cannot be
  fully resolved from the post (the poster says "new bike", flashed with Woolich; US-market 2021 liter Blade
  = CBR1000RR-R).

## Counterevidence

- **Cut-suppression strategies exist in production engines** — but LEAN-side, not rich: EP1479895B1
  ("Method for suppressing overrun fuel cut-off of an internal combustion engine during overrun mode")
  suppresses the cut to protect a NOx-storage catalyst and sets lambda "equal to or smaller than 1.1"
  (i.e., λ≈1, mildly lean-to-stoich — still nowhere near the λ≈0.55 rich-overrun pop regime); Bosch
  US5743083A (S8) likewise inhibits the cut only when the catalyst is too hot. No source found indicates
  Honda SC82 suppresses the cut to run rich on overrun.
  URL (verified openable): https://patents.google.com/patent/EP1479895B1/en — Accessed 2026-11-22.
- Some production motorcycles do burble stock (e.g., certain V-twins with open-ish exhausts) and Thunder-Max
  notes "Even when running STOCK exhausts, there is Decel Pop but you just don't hear it as well" (S11) —
  i.e., small amounts of unburned fuel can exist at the low-rpm fuel-resume region (< ~1800 rpm on that OEM).
  That is a near-idle phenomenon, not a 8–11k rpm lift-off window like G3's test case.
- No source of any kind was found claiming the stock SC82 runs a rich overrun window. (Absence of evidence,
  noted honestly — the affirmative evidence above is what carries the finding.)

## Gaps (STOP CONDITION invoked for these numbers)

1. **Stock SC82 decel-cut thresholds are proprietary and unpublished**: no public source states the
   engage rpm, the resume rpm, or the closed-throttle fuelling/λ for any EB level. Per the card's STOP
   CONDITION this is reported as the finding; no lambda was invented. Closest documented conventions
   (label as ESTIMATES if used): automotive cut engages above ~1000–1500 rpm closed-throttle (S8);
   Harley OEM window 2300 → 1796 rpm with fuel restored below (S11).
2. **No published wideband λ or in-cylinder log of a stock SC82 closed-throttle decel** was found (dyno
   shops have such data but nothing citable/public). Would settle the question empirically if ever needed.
3. **SC82 secondary-air (PAIR/AIS) behavior on overrun is unresolved**: Woolich's SC77 stock-bin features
   include "Disable PAIR Valve / AIS" (S4) but the SC82 lists (S6, S7) do not — whether SC82 has a PAIR
   valve active during decel (which would further oxidize any trace HC and raise exhaust temp) cannot be
   determined from public sources. Relevant to G1/G3 film-HC burn-up modeling; flag for physics seat.
4. HRC "Data Setting Tool" manuals (38772/38773-NLT-000 CD-ROMs, S1 page) are not public; they would
   document the race ECU's decel fuel-cut map axes.

## Bottom line for the physics seat (evidence-based, no guessed calibration)

- Stock SC82, closed-throttle lift-off at high rpm: **hard fuel cut → lean exhaust → ≈0 unlit HC → no decel
  pops.** The sim's current stock behavior (`overrun_pop=false`, film burns lean, silent lift) matches all
  located evidence. Do not enable `overrun_pop` for the stock preset.
- Rich overrun (λ≈0.55-class, `overrun_pop=true`) is an **aftermarket flash behavior** ("pops & bangs" tune:
  decel fuel cut disabled + closed-throttle fuel added, S4/S5/S10) — legitimate as a separate, clearly-labeled
  tune preset, not as stock Fireblade.
- If low-rpm burble realism is wanted later: fuel resumes below the cut window near idle (documented
  convention S8/S11) — usable as labeled ESTIMATE only; SC82-specific thresholds remain a named gap.

— researcher, t_9dd39047. All URLs above were opened/verified 2026-11-22 (S3: origin CDN 403s to bots;
Wayback mirror HTTP 200 verified — cite the mirror for the leader's open-check).
