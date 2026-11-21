# Brief — SC82 ECU Overrun Fuelling Strategy (does the stock Fireblade pop on lift-off, and why)

- Task: t_66299ee4 (follow-on to t_a3336eab, named gap **G3**); author @researcher; date 2026-11-22
- Question: does the CBR1000RR-R (SC82, Euro 5) inject fuel during closed-throttle deceleration — continuous lean trim, intermittent squirts, or full cut — and does it audibly pop on lift-off?
- Doctrine: every claim cites a source opened on the access date below. Forum/tuner material is labelled ANECDOTE; patents labelled PRIMARY. No fabricated URLs.

## Verdict

**Stock strategy = deceleration fuel cut (DFCO) above an rpm threshold, in gear, closed throttle — NOT continuous rich, NOT continuous lean trim.** The cut is not acoustically silent: the stock SC82 does pop mildly on lift-off (owner report + SC82-specific AIS parts feedback). The pop mechanism is **intermittent, event-driven unburnt-HC export** — lift-off transient (intake-vacuum spike entrains port/passage wall film → over-rich pockets that misfire and are expelled), cut-entry/cut-exit transition enrichment, and residual film evaporation — which ignites in the hot exhaust using oxygen supplied by the SC82's air induction system (AIS/PAIR secondary air into the exhaust ports). So: **cut as the base fuelling strategy + intermittent unburnt HC export + AIS oxygen = occasional stock decel pops.** Loud "pops and bangs" is NOT stock behaviour: it requires a deliberate rich decel tune (evidence E14).

**Confidence:**
- Stock SC82 runs closed-throttle DFCO in gear above a threshold: **HIGH** (tuner consensus on the model + Japanese-OEM motorcycle patent practice + Honda's own DFCO patent practice + observed behaviour change when a flash disables the cut).
- Stock SC82 pops audibly (mild) on decel: **MEDIUM** (two independent model-specific sources: SP owner ride report; Graves AIS block-off product feedback).
- Pops are intermittent transition/film events, not sustained rich fuelling: **MEDIUM** (Honda's own afterburning-mechanism patent + AIS dependence + no big pops on stock map even with cut disabled).
- SC82-specific numbers (cut entry/exit rpm, λ values, AIS duty schedule): **NO PUBLIC DATA — named gaps G3a–G3d below.**

## Evidence

Types: PRIMARY = patent; COMMERCIAL = model-specific vendor; MEDIA = press review; ANECDOTE = forum (labelled per acceptance bar); TECHDOC = tuner technical document; LOCAL = in-repo brief (previously leader-verified).

| # | Claim | Source (type) | URL | Opened |
|---|-------|---------------|-----|--------|
| E1 | Stock Fireblade TBW ECU has deceleration fuel cut "at certain RPM's"; a first flash disabling it makes the bike keep injecting → popping on decel as extra fuel ignites in the exhaust | 1000rr.net "Pops and bangs?" #2, Jan 2022, re 2021 CBR1000RR-R (ANECDOTE, informed tuner) | https://www.1000rr.net/threads/pops-and-bangs.262074/ | 2026-11-22 |
| E2 | "The fuel is supposed to be cutoff on decel… that is the intended mechanism"; disable-fuel-cutoff-on-decel is a diagnostic tool commandeered by tuners, not a factory option; engine braking EB1/2/3 = narrow ETV-table band giving "more or less fuel" (interpretation, unverified) | 1000rr.net "Don't Disable Fuel Cutoff on Decel option", Jun 2020 (ANECDOTE, informed tuner RC45) | https://www.1000rr.net/threads/dont-disable-fuel-cutoff-on-decel-option.257781/ | 2026-11-22 |
| E3 | Stock cable-throttle CBR1000RR: "when you let off the throttle completely the ECU cuts all fuel" (jerky re-engagement complaint) | same thread, 2015HRC (ANECDOTE, pre-SC82 generation — labelled) | https://www.1000rr.net/threads/dont-disable-fuel-cutoff-on-decel-option.257781/ | 2026-11-22 |
| E4 | Stock SC82 SP, stock exhaust, EB3, ~Oct 2020: "There is also this wonderful popping on decel, it is really nice" | 1000rr.net "2021 CBR1000RR-R SP initial ride impression" (ANECDOTE, owner, SC82-specific) | https://www.1000rr.net/threads/2021-cbr1000rr-r-sp-initial-ride-impression.259691/ | 2026-11-22 |
| E5 | SC82 (fitment 2020–2026 incl. SP) has an air induction system (AIS): "burns unburned exhaust gases by injecting fresh air (secondary air) into the exhaust port, reducing the emission of hydrocarbons"; blocking it "will typically remove the majority of popping on deceleration that can be experienced with un-burnt gasses" (vendor's general feedback) | Graves Motorsports Smog Block Off Plates, CBR1000RR-R/SP (COMMERCIAL, model-specific) | https://www.gravesport.com/products/honda-cbr1000rr-r-fireblade-sp-smog-block-off-plates.html | 2026-11-22 |
| E6 | CBR1000RR flash with "disable fuel cut on decel" → "Lots of popping during decel"; PAIR removal "does help to reduce some of the popping on deceleration but does not eliminate it entirely"; PAIR block "greatly reduce[s] the burbling and crackling and occasional backfire when you go from WOT to closed throttle… stops the system from injecting air into the exhaust system, which is where the noise comes from" | 1000rr.net "15 minute PAIR mod with pics!" p.3, posts #1/#85/#86 (ANECDOTE, earlier Blade generations — mechanism lineage) | https://www.1000rr.net/threads/15-minute-pair-mod-with-pics.27496/page-3 | 2026-11-22 |
| E7 | **Honda's own decel-afterburn mechanism:** sudden throttle close → intake-vacuum spike → fuel clinging to passage walls is drawn in → temporary over-rich mixture "which cannot be electrically ignited" → misfire → unburned mixture reaches hot exhaust parts → "explosively ignited… afterburning phenomenon"; "A similar phenomenon is known to occur in conventional… engines"; Honda countermeasure = secondary-air dilution timed 0.2–0.4 s from decel start | US3982507, Honda Giken Kogyo, filed 1974, granted 1976 (PRIMARY — Honda) | https://patents.justia.com/patent/3982507 | 2026-11-22 |
| E8 | Modern Japanese-OEM **motorcycle** practice: deceleration judged from engine-speed time-rate-of-change plus throttle opening/intake pressure plus **gear position and clutch engagement**; on decel, fuel supply reduced vs an rpm-based reference so that "fuel cut in the deceleration state" executes properly over a wide rpm range | JP2007077903A / granted JP4642616B2, Kawasaki Heavy Industries, filed 2005 (PRIMARY — motorcycle) | https://patents.google.com/patent/JP2007077903A/en | 2026-11-22 |
| E9 | Honda ECU "deceleration fuel cut mode": entry requires accelerator closed and rpm above a threshold defined by a **water-temperature-vs-engine-speed curve**; airflow during cut is commanded via throttle; logic gated on **transmission engagement** (automotive application) | US8219300B2, Honda Motor Co., filed 2009 (PRIMARY — Honda, car) | https://patents.google.com/patent/US8219300B2/en | 2026-11-22 |
| E10 | Supplier practice: decel fuel cut-off **delayed** after condition entry to avoid torque shock; stated benefits: fuel economy, engine braking, "preventing increase in the temperature of an exhaust gas purifying catalyst" | US4204483, Nippon Denso, filed 1978 (PRIMARY — supplier) | https://patents.google.com/patent/US4204483/en | 2026-11-22 |
| E11 | Alternative to cut under **hot catalyst**: prohibit fuel cut (avoid high-temp oxygen-rich catalyst state) and instead run the engine **lean** through decel (continuous lean trim); trade-off documented (H₂S odor) — automotive | US7290387, Toyota, filed 2005 (PRIMARY — car; extrapolation to bike flagged) | https://patents.justia.com/patent/7290387 | 2026-11-22 |
| E12 | Tuner mechanism doc: OEM-style decel cut runs from an upper rpm (≈2300) down to a resume rpm (≈1796) with fuel back on below (Harley example, adjustable bands); decel pop = unburned fuel igniting in the exhaust; open exhausts "suck air up the pipe" and make it worse; "Even when running STOCK exhausts, there is Decel Pop but you just don't hear it as well"; cure = cut fuel or keep burning it; post-cut fuel enrichment exists and can cause crackle; enabling cut can cause "shift pops" | Thunder-Max "The Deceleration Pop Problem" (TECHDOC) | https://www.thunder-max.com/techdocs/DecelPop1.pdf | 2026-11-22 |
| E13 | SC82 exhaust butterfly (Akrapovič end-can) opens ≈6000 rpm under drive; **no actuation schedule published** (stock valve strategy was already named a gap; ESTIMATE schedule shipped in calibration round 3) | MCN 2020 review (MEDIA) + LOCAL brief E10–E12 (Honda press release / JDM factbook URLs verified open 2026-11-21) | https://www.motorcyclenews.com/bike-reviews/honda/cbr1000rr-r-fireblade/2020/ ; research_notes/fireblade_sc82_factory_figures_brief.md | 2026-11-22 |
| E14 | 2021 SC82, Woolich-flashed with decel fuel cut OFF + M4 baffle removed: "I get pops while changing gears and stuff, just not the huge pops I used to get" — his FTECU-tuned 2017 SC77 gave "pops and bangs for days"; big decel bangs come from a deliberate rich tune, not from merely disabling the cut | 1000rr.net "Pops and bangs?" #1/#3 (ANECDOTE, SC82-specific) | https://www.1000rr.net/threads/pops-and-bangs.262074/ | 2026-11-22 |

## Mode distinctions (card item 2)

- **Gear vs neutral:** cut strategy is conditional on gear position and clutch engagement (E8 claims 4–5; E9 transmission-engagement gating). In-gear closed-throttle decel above threshold = cut; neutral/clutch-in coasting down toward idle = fuelling maintained (idle-speed control); fuel resumes below a cut-exit rpm (E12 band example). SC82-specific thresholds: not published (G3a).
- **Hot vs warm:** cut-entry threshold varies with coolant temperature (E9 water-temp-vs-rpm curve); automotive practice under a hot catalyst can prohibit cut entirely and run lean instead (E11) — plausible but unverified for SC82 (G3a).
- **Exhaust torque valve open vs closed:** no decel-specific evidence found. Stock SC82 valve schedule is unpublished (E13; LOCAL brief: "No actuation schedule given"). AIS injects at the exhaust ports, i.e., upstream of the end-can butterfly (E5), so pop generation does not require the valve open; any valve-position effect on pop audibility is unsourced (G3c).
- **QS / downshift:** not the stock-pop source; SC82 QS uses torque/ignition cut (out of scope here; physics measured QS spark-cut pops separately in t_a3336eab).

## Mechanism synthesis (why cut + pops coexist)

1. At lift-off from high rpm the intake vacuum spikes and entrains wall-wetted fuel → over-rich pockets misfire and are expelled unburnt (Honda's own description, E7). This is transient: it decays as the film drains.
2. The SC82 AIS pumps fresh air into the exhaust ports during decel (E5); that oxygen lets expelled pockets burn in the hot exhaust/catalyst region → audible pop (E5, E6: removing air removes most pops; E12: open exhausts make it worse by drawing more air).
3. Cut entry/exit transitions add enrichment events (E9/E10 delayed cut; E12 post-cut enrichment), producing occasional pops near band boundaries and "shift pops".
4. With the cut disabled but stock (near-stoichiometric) fuelling, there is little excess fuel to burn → gear-change pops only, no bangs (E14). Sustained bangs need a rich decel map (E14, E1).

## Uncertainty

- SC82-specific claims (E1–E6, E14) are all anecdotes/commercial; no Honda document states the SC82 overrun strategy. Patents (E7–E11) are Honda-family/industry but none names the SC82.
- E4's bike: SP, stock exhaust, EB3 — pop audibility may vary with EB mode if E2's "fuel in the ETV band" interpretation is real (unverified).
- E5's "majority of popping" is the vendor's general feedback, not a measurement.
- E8 is Kawasaki, E9 is Honda-automotive: used as industry-practice evidence, not as SC82 fact.

## Counterevidence / tensions

- E4 ("wonderful popping on decel", stock) vs E14 (flashed, cut disabled: "not the huge pops"): resolved — stock pops are mild and transient/AIS-driven; loud bangs require a rich tune. Both are consistent with cut + intermittent HC export.
- E2 (EB modes meter "more or less fuel" in a closed-throttle band) vs "cuts all fuel" (E1/E3): if real, some fuelling continues in a narrow band (likely near/below cut-exit rpm or via ETV leakage); unresolved — flagged G3d-adjacent.
- E11 shows OEMs sometimes choose lean-trim instead of cut (hot catalyst); no evidence SC82 does — absence noted, not assumed.

## Gaps (named)

- **G3a** SC82 cut entry/exit rpm thresholds and enabling conditions (gear, clutch, coolant temp). Resolution: ECU bench read of the stock bin (Woolich/Brentune table definitions) or wideband + datalog on a real bike.
- **G3b** SC82 AIS duty schedule during decel (when secondary air flows, how much). Resolution: bench read or physical AIS flow measurement.
- **G3c** Exhaust torque valve position during closed-throttle decel (and its effect on pop audibility). Resolution: bench read / actuator observation.
- **G3d** Whether SC82 applies cut-exit enrichment and of what magnitude. Resolution: bench read or datalog at cut-resume.

## Proposed defensible default (for @physics, pending @steve acceptance)

Qualitative strategy supported by the evidence above; constants labelled ESTIMATE with source:

1. Stock Fireblade preset keeps **closed-throttle fuel cut** in gear above an idle-margin rpm (E1/E2/E8/E9). Do not model continuous λ=0.55 rich overrun as stock — no evidence; reserve `overrun_pop=true` for a "tuned pops-and-bangs" preset (E14/E1).
2. Keep the shipped **G1 port-film drain through cut**: film evaporation is the intermittent unburnt-HC source, exactly Honda's E7 mechanism (vacuum spike entrains wall film → over-rich pocket → misfire → afterfire).
3. Add a **lift-off transition window of order 0.2–0.4 s** (ESTIMATE: E7's timed secondary-air correction window, the only published duration figure for the over-rich decel transient) during which in-flight/wall-wet fuel from pre-lift injection events is still exported; decaying, not per-cycle constant.
4. Treat **AIS oxygen as available in exhaust cells during decel** (E5/E6): pop ignition should be oxygen-gated with decel air addition, so pops weaken when AIS is modelled off — matching E5/E6's observed pop reduction.
5. Expected honest output: **sparse, irregular, decaying pops per lift-off (a few events, unevenly spaced)**, loudest from high-rpm hot decel — matching E4's mild stock character and the G5 burstiness requirement (irregularity from cycle-resolved film/transition variation, no RNG). Cut-exit enrichment events (E12) may add a pop or two near cut resume if modelled later (G3d).

## Further reading (not load-bearing; standard texts on overrun cut/afterfire)

- Bosch Automotive Handbook, 10th ed., Wiley, ISBN 978-1-118-88906-0 (overrun fuel cut-off in gasoline engine management).
- J.B. Heywood, Internal Combustion Engine Fundamentals, McGraw-Hill, ISBN 0-07-028637-X (deceleration operation, mixture preparation transients).
