# 15. Turbocharger and compressor: what the sources support, and what the simulator has

Written 2026-11-16. Each claim says where it comes from. "Recalled" means it is from general knowledge and was not found in a
source during this pass; it is listed so it can be checked, not relied on.

## 1. Is there a "most documented" turbo model?

Not established. Two web searches did not name one.

- Compressor maps are normally made from rig tests or predicted by software, and a similar compressor's map can be scaled
  ([Wikipedia, compressor map](https://en.wikipedia.com/wiki/Compressor_map)).
- Car and engine makers usually hold only a small number of turbocharger maps
  ([ASME GT2011-45345](https://torroja.dmt.upm.es/congresos/asme_2011/data/pdfs/trk-18/GT2011-45345.pdf)), which fits the lack
  of open data.
- Garrett's own guide explains how to read a map: efficiency, flow range, boost capability and turbo speed
  ([Garrett Turbo Tech 103](https://www.garrettmotion.com/wp-content/uploads/2018/06/Turbo-Tech-103.pdf)).
- A US military report describes mapping the Garrett T2 compressor
  ([DTIC ADA346353](https://apps.dtic.mil:443/sti/pdfs/ADA346353.pdf)); a Rennlist thread links T3-family map images of unknown
  origin ([Rennlist map library](https://rennlist.com/forums/944-turbo-and-turbo-s-forum/480654-turbo-compressor-map-library.html)).
  Neither was opened or checked for tabulated data.
- Recalled, not found: the Garrett T3 family and the Mitsubishi TD04 are among the most written about in tuning circles. That is
  popularity, not a complete published data set, and it is the wrong test for choosing a model: what the simulator needs is a
  full primary-source data set (section 4).

## 2. What a compressor map must look like (sourced)

- Along a constant-speed line the pressure ratio **falls** as mass flow rises, between the surge line on the left and the choke
  line on the right ([NPTEL lecture 19](https://archive.nptel.ac.in/content/storage2/courses/101101002/downloads/Lect-19.pdf);
  [NPTEL module 4.8](https://archive.nptel.ac.in/content/storage2/courses/112104117/chapter_4/4_8.html); a
  [NASA report](https://ntrs.nasa.gov/api/citations/19740000067/downloads/19740000067.pdf) bounds the operating range by the
  surge and choke flows). Choke is the sonic limit on mass flow.
- **The repo's only map is the wrong way round.** `assets/compressor_maps/garrett_gtx3076r.json` stores points as
  `[pressure ratio, flow, efficiency]` (`scripts/intake/compressor_map.gd`), and on every speed line the pressure ratio rises with
  flow (at 50,000 rpm: 1.0 at flow 0.02 up to 2.5 at 0.14). Its name field says "approx". It has never been run on data with the
  shape of a real map. No preset names it now (removed in commit fcf9d0b, no reason recorded).

## 3. A physical compressor from geometry (the relations, sourced, to be checked against a textbook before use)

- Euler work: work per unit mass is the outlet whirl velocity times tip speed minus the inlet term; with no inlet whirl it is
  the slip factor times the tip speed squared ([Rajagiri, module 6](https://www.rajagiritech.ac.in/Home/mech/Course_Content\Semester%20IV/ME%20206%20Fluid%20Machinery/Module%206.pdf)).
- The slip factor is the actual outlet whirl over the ideal; the work input factor is actual work over Euler work (it carries disc
  friction and windage); isentropic efficiency is the isentropic temperature rise over the actual one
  ([LNCT notes](https://lnct.ac.in/wp-content/uploads/2020/04/ME-603_UNIT-IV-Air-Compressor-Theory-2.pdf)).
- The work coefficient is the stage work over the tip speed squared ([ASME GT2011-45502](https://torroja.dmt.upm.es/congresos/asme_2011/data/pdfs/trk-33/GT2011-45502.pdf)).
- Chain (recalled from standard texts, not in the sources above): `cp (T02 - T01) = work input factor * slip factor * U2^2`, then
  `p02 / p01 = (T02 / T01) ^ (gamma / (gamma - 1) * polytropic efficiency)`, with `U2 = omega * r2`.
- Every input is a geometry or a property of the turbo: the exducer radius `r2`, the blade count and backsweep (for the slip
  factor), the inducer area (for choke flow), and an efficiency. None of them is in any preset.

## 4. What the simulator has, and what it needs

- **Today.** A turbo or blower with no compressor map is at its configured boost whenever the engine runs and the throttle is open,
  and follows the throttle with `boost_spool_time`; it has no dependence on engine speed or exhaust flow (see
  `14_what_is_still_unverified.md`, 2026-11-16). The shaft model (`Turbo.update_map`, exhaust pressure at the turbine inlet and the
  compressor inertia) runs only when a preset names a compressor map, and none does.
- **Needed per turbo, from a primary source (a manufacturer or a measured report), not from a forum image:** the compressor map
  (or the geometry in section 3 so one can be computed), the turbine's flow capacity and efficiency, the shaft inertia, and how many
  turbos share the flow, since one map fed all of an engine's cylinders would simply choke.
- **Per preset, none of this exists in the repo:** Bugatti Centodieci (four turbos, staged), AMG M276 V6 and M276 DE30LA
  (twin turbo), AMG W17 (single turbo with MGU-H), and the Kawasaki H2R (a crank-driven blower, which needs a blower map and drive
  ratio instead of a turbine).

## 5. How the data may be used (the owner's call)

1. **A selectable catalogue part**, a named turbo a builder can fit, labelled as exactly that and not as any car's own turbo.
2. **A scaled map**: a sourced map scaled by similarity to the real turbo's sourced wheel size, labelled an estimate
   (the scaling idea is in the Wikipedia page above). The scale may not be picked from the dyno.
3. **A documented gap**: the OEM turbos stay as in `14_what_is_still_unverified.md`.

Not allowed under the project rules: passing another turbo's map off as a car's own, or choosing any constant by sweeping it against
a dyno curve.

## 6. The geometry compressor that is now in the simulator (2026-11-16)

Implemented in `Turbo.compressor_geometry` / `Turbo.update_geometry` (`scripts/intake/turbo.gd`) and mirrored in
`gdextension/src/turbo_model.cpp`. It runs only when a preset gives ALL of `compressor_exducer_mm`, `compressor_exit_blade_height_mm`,
`compressor_backsweep_deg` (0 = radial, -1 = not given), `compressor_slip_factor`, `compressor_efficiency`,
`compressor_inducer_area_mm2` and `compressor_count`, and has no compressor map and no electric compressor. A partial set gives a
panel warning and stays inactive. No preset gives it today, so every preset behaves exactly as before.

Relations (section 3 sources; the Dixon-style slip definition and the stagnation/static density step are recalled from standard
texts and should be checked against the book):
- `U2 = omega D2 / 2`; exit whirl `c_theta2 = sigma (U2 - c_m2 tan(beta2))`; Euler work `w = U2 c_theta2` (no inlet whirl).
- `PR = (1 + eta w / (cp T01))^(gamma/(gamma-1))`; compressor power `m w`.
- `c_m2 = m / (rho2 pi D2 b2)`, with the exit static density found by 8 fixed passes (fixed so script and native agree).
- Choke: the inducer's sonic mass flow `A p01 sqrt(gamma/(R T01)) (2/(gamma+1))^((gamma+1)/(2(gamma-1)))`; flow above it is clipped
  and counted as choke. There is no surge model.
- Shaft: `d(1/2 I omega^2)/dt = P_turbine - P_compressor`, so a shaft at rest spins up with no starting-speed constant.
- Disc friction and windage (the work-input factor) are not modelled: `eta` is applied to the Euler work.

Tests: `tests/unit/intake/compressor_geometry_test.gd` (hand-calculated zero-flow work 81,000 J/kg and PR 1.9012, radial work
independent of flow, backswept work falling with flow, choke flow 0.3546 kg/s, shaft energy balance, spin-up from rest, and
script-vs-native agreement to 2e-16).

**This does not make spool physical on its own.** The turbine side is still the old estimate (see `14_what_is_still_unverified.md`).
To enable it for a turbo, a preset needs from the manufacturer or a measurement: wheel exducer diameter, exit blade height, exit
blade angle, a slip factor for that wheel, isentropic efficiency, inducer area, the number of turbos, the shaft inertia (the spec's
default is an estimate), and the turbine's flow capacity. The H2R's blower needs a blower map and drive ratio instead.

## 7. Surge, "chuff", flutter and blow-off / bypass valves (research, 2026-11-16, no model yet)

Sourced (one search each, secondary sources; no primary paper opened):
- **Mechanism.** With the throttle shut under boost, the flow through the compressor falls while the wheel is still fast. The air
  separates from the blades (like a wing stalling), some flows backward, the charge-pipe pressure falls, the blades regrip, and
  the cycle repeats: a pressure pulse train in the charge pipe heard as "choof" or flutter. The shaft does not stop or reverse
  ([GFB](https://gfb.com.au/tech/tech-articles/11-the-truth-about-compressor-surge/); [EngineLabs](https://www.enginelabs.com/?p=248301)).
- **Names differ.** One source reserves "surge" for open-throttle events and calls the closed-throttle case reversion
  ([CarAdvice](https://www.caradvice.com.au/587685/what-is-turbo-flutter-and-compressor-surge-is-it-bad/)).
- **Blow-off valve (vents to atmosphere) vs bypass valve (recirculates to the compressor inlet).** A spring-and-piston valve,
  held shut by equal pressure on both sides, opens when the charge pipe is above the manifold, which is in vacuum behind the
  closed throttle ([Wikipedia](https://en.wikipedia.org/wiki/Blowoff_valve); [GFB](https://gfb.com.au/tech/tech-articles/62-all-you-ever-needed-to-know-about-blow-off-valves/)).
  It gives the flow a path so the compressor stays out of surge. It does not make the flutter sound, and it fails if set too stiff
  or too small ([GFB](https://gfb.com.au/?p=8895)).
- **Model that fits it.** Surge dynamics are the Greitzer lumped model: compressor, a plenum (the charge pipe and intercooler) and
  a throttle, with the parameter B (plenum stored energy over the flow's inertia) deciding whether deep surge with reverse flow
  occurs; it applies to centrifugal compressors too (Hansen et al., as cited in
  [this paper](https://www.e3s-conferences.org/10.1051/e3sconf/202341402006)). The formulas themselves were not read; take them from
  Greitzer (1976) before use.

What a model would need, none of it in the repo: a charge-pipe plus intercooler volume, the blow-off valve's flow area and opening
pressure, and the compressor's speed lines on the negative-flow side (the geometry model has no surge or reverse-flow branch).
These are per-car values. The sound (chuff frequency) would then follow from the plenum volume and the compressor, not be set.

## 8. Turbo geometry actually found

- No public wheel geometry was found for the Bugatti Centodieci, Mercedes M276 (IHI turbos; only port sizes are listed) or the W17.
- The Garrett GTX3076R Gen II: 58 mm inducer, 76 mm exducer, trim 58, 0.60 A/R; turbine 60 mm inducer, 55 mm exducer, trim 84
  (retailer listings of Garrett's table, [Full-Race](https://www.full-race.com/garrett-gtx3076r-gen-ii-turbo),
  [Cartoys](https://cartoys.com.au/product/garrett-gtx3076r-gen-ii-turbocharger/)).
- Recorded as a labelled catalogue part in `assets/turbo_parts/garrett_gtx3076r_gen2.json` (owner's choice, 2026-11-16). Exit blade
  height, backsweep, slip factor, efficiency, inducer flow area and shaft inertia are not published and are left null, so the
  geometry compressor stays inactive. No preset uses the part.

## 9. Second data search and a wiring audit (2026-11-16)

**Found (secondary sources, extended search):**
- Kawasaki H2R supercharger: 69 mm impeller, 6 blades at the tip widening to 12 at the base (Cycle World) or 12 blades (Motorcyclist),
  driven at 9.2x crank speed (1.15x step gear x 8x planetary), nearly 130,000 rpm at about 14,000 engine rpm per Kawasaki's own H2R page
  ([Cycle World](https://www.cycleworld.com/sport-rider/sportbikes/image-gallery-inside-2015-kawasaki-ninja-h2/),
  [Motorcyclist](https://www.motorcyclistonline.com/inside-kawasaki-centifiugal-motorcycle-supercharger/),
  [Kawasaki](https://content.kawasaki.com/en-us/motorcycle/ninja/hypersport/ninja-h2r)). Derived [D]: tip speed
  U2 = 13,614 rad/s x 0.0345 m = 470 m/s. Not found: exit blade height, backsweep, inducer size, boost pressure.
- Bugatti W16: four turbos in two stages (two below about 3,800 rpm, per secondary sources); no wheel sizes, supplier or paper found
  ([Wikipedia](https://en.wikipedia.org/wiki/Bugatti_W16_engine)). M276: IHI turbos, only port sizes. W17: nothing.
- Garrett GTX3076R Gen II: still only retailer listings (58/76 mm compressor, 60/55 mm turbine, 145,000 rpm maximum shaft speed,
  67 lb/min maximum flow); no Garrett page was returned.
- Slip factor can be computed instead of assumed: Wiesner's form `sigma = 1 - sqrt(sin(beta2)) / Z^0.7` was recalled, and the search
  confirmed Wiesner as a standard model that deviates from measurement on backswept wheels; check the coefficients against a
  textbook before coding it. It needs the blade count and the blade angle, so it does not remove the need for backsweep.

**Wiring fixed in the geometry compressor:** a crank-driven blower is excluded (its speed is crank rpm x drive ratio, no turbine; it
warns instead of using the exhaust-turbine estimate), and the copied `1 + (PR - 1) x throttle` term is gone (the throttle is after the
compressor). Still open: choke clips only the compressor's own flow, the manifold still receives the unclipped demand; the engine
re-runs intake setup only when the map id changes, so geometry added to a running session keeps the old shaft speed; the
control panel's "boosted" test (`control_panel.gd`) ignores geometry; the catalogue part file is not loaded by anything.

**Intake and exhaust leads found, none changed (no source):**
- Bugatti Centodieci, both M276s and the W17 give no `throttle_bore_mm` or `throttle_count`, so each runs one 30 mm throttle
  (7.07e-4 m2): an 8.0 L W16 and a 1,600 hp class engine share one throttle area with a 125 cc-per-cylinder bike default. This may be
  a cause of the power shortfall and must be checked before any turbo data is judged. The H2R does give 4 x 50 mm.
- The Bugatti has no valve sizes or runner bore, and its cam numbers (470/240/6, 255/230/5) equal the Honda V3R900's exactly:
  they look like placeholders.
- Headers: the M276 V6 uses a `4-2-1` (a four-cylinder layout), the Bugatti `stock`; `compressor_count` should follow the exhaust
  branches (two for the M276 twin turbo, four for the W16) and the pipes still have no turbine restriction (`turbine_a_r` unused).

**Throttle and valve search (owner chose "fix throttles first"), found nothing usable:** no throttle bore or valve diameter for the
Bugatti W16 (4 valves per cylinder, 86 x 86 mm bore and stroke confirmed;
[Wikipedia](https://en.wikipedia.org/wiki/Bugatti_W16_engine)), the M276 DE30 LA (88 x 82.1 mm confirmed; the preset's 35/30 mm valve
sizes could not be confirmed;
[Wikipedia](https://en.wikipedia.org/wiki/Mercedes-Benz_M276_engine)) or the F1 V6 (the FIA 2014 regulations fix an 80 mm bore, two inlet
and two exhaust valves and a 4.95 mm minimum stem, with no stated maximum valve diameter or throttle size;
[FIA 2014 Article 5](https://www.fia.com/sites/default/files/regulation/file/1-2014%20TECHNICAL%20REGULATIONS%202014-01-23_0.pdf)).
These sizes live in workshop manuals (Mercedes WIS, Bugatti service data), which were not reachable. The four presets keep the 30 mm
default throttle until a source or a derivation the owner approves is found.

## 10. Sensitivity of the boosted presets to missing intake sizes (diagnostic only, 2026-11-16)

Tool: `tools/diagnostics/throttle_sensitivity.gd` (full throttle, rpm held at 6,000, boost model as shipped, native library). Nothing
below is a preset value or a fit; the overrides are probes to see which missing number matters.
- Total throttle area (the spec default is one 30 mm throttle, 7.1 cm2): Bugatti 232 N.m at 7.1 cm2, 288 at 14.1, 307 at 28.3, 303 at
  56.5; M276 V6 309, 327, 328, 328; W17 363, 377, 378, 378. So the default throttle costs the Bugatti about 25 percent and the V6s
  about 5 percent, and the effect saturates at about 28 cm2.
- Valves (Bugatti, 4 throttles): the preset has no valve sizes, so the 20 mm default head and the 6 mm intake and 5 mm exhaust lift
  (the same numbers as the Honda V3R900) apply. 20 mm / 6 mm: 307 N.m. Probing 30 mm / 10 mm intake: 458. Also 26 mm / 9 mm exhaust:
  1,082 N.m. The stated rating is 1,600 PS at 7,000 rpm (about 1,600 N.m near that speed), so the valves and lift, not the throttle or
  the turbo, are the dominant reason the Centodieci is far under its rating. The probe values are guesses and must not be shipped.
- Rules that could size valves without a car's own data (Taylor's ratio of piston area to valve area, with a rule-of-thumb minimum of
  0.6 at peak rpm, cited by a forum and a NACA report) each need a mean flow coefficient and a limit that this project does not source,
  so none was applied.
- Next data needed, per car: intake and exhaust valve head diameters and lifts, throttle bores and count, from the maker or a teardown.

## 11. Where to see the geometry: images, CAD and drawings (2026-11-16)

Found by search only; the pages were not opened, so image quality, file formats and licences are unchecked, and nothing was downloaded.
"The worm" is read as the screw / helical rotors of twin-screw and Roots superchargers.

**Turbocharger (compressor, turbine, shaft, housings)**
- Labelled cutaways: [Cartech anatomy](https://www.cartechbooks.com/techtips/anatomy-of-a-turbocharger-whats-inside-and-how-it-works),
  [BuyAutoParts diagram](https://www.buyautoparts.com/blog/the-ultimate-turbocharger-diagram/),
  [Tameless Performance](https://tamelessperformance.com/blogs/news/turbocharger-anatomy-explained-how-each-part-works).
- Theory and shaft assembly: [DieselNet](https://dieselnet.com/tech/air_turbocharger.php); the [Wikipedia turbo page](https://www.wikipedia.org/wiki/Turbo)
  has twin-scroll and variable-geometry cutaways.
- CAD (GrabCAD, free sign-in; formats and licences unchecked): compressor wheel
  ([joko.engineering](https://grabcad.com/joko.engineering-1/models)), turbine and exhaust housing
  ([vyt](https://grabcad.com/vyt-1/models)), Garrett T28 / GT2860R ([likes page](https://grabcad.com/josias.reyes-1/likes)), a turbo listed as STEP
  ([listing](https://grabcad.com/7ec74dfe97-1/likes)). Others: [3DCADBrowser](https://www.3dcadbrowser.com/3d-model/turbocharger-compressor-wheel);
  [STL Finder](https://stlfinder.com/model/compressor-wheel/2887484) mirrors some as STL.

**Centrifugal supercharger (the H2 type)**
- [Wikipedia](https://en.wikipedia.org/wiki/Centrifugal-type_supercharger), [ProCharger](https://www.procharger.com/centrifugal-supercharger/),
  and a [fluid-cooled supercharger patent](https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/7469689) with airflow drawings.
- No Kawasaki H2 cutaway was found; best leads are [Cycle World](https://www.cycleworld.com/sport-rider/sportbikes/image-gallery-inside-2015-kawasaki-ninja-h2/)
  and Motorcyclist.

**Blow-off and bypass valves**
- [Stealth316 GReddy Type-S anatomy](https://stealth316.com/2-greddy-bov-anatomy.htm) (the author's own CAD images),
  [Mishimoto](https://www.mishimoto.com/engineering/2020/04/blow-off-valve-tech), and
  [Turbosmart's exploded parts list](https://www.turbosmart.com/wp-content/uploads/instructions/Blow_Off_Valve_BOV_BOV1_Type1_Multifit_Universal_Legacy_Fitting_Instructions_Installation/051109172632.html).

**Screw and Roots rotors**
- [Design Society twin-screw rotor-profile paper](https://designsociety.org/download-publication/23143/INTELLIGENT+DESIGN+OF+ROTOR+PROFILES+FOR+EFFICIENT+PERFORMANCE+OF+TWIN-SCREW+SUPERCHARGERS)
  (a 5-lobe male rotor meshing a 7-groove female), [engrXiv Roots-profile preprint](https://engrxiv.org/preprint/view/4850/version/9230)
  (MATLAB code with CAD export), patents [US7882826](https://patents.google.com/patent/US7882826) and
  [US7488164](https://patents.google.com/patent/US7488164). A twist of 360 degrees divided by the lobe count is cited from a patent.

**Turbine volute, A/R and variable geometry**
- Patents with drawings: [variable geometry turbine](https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/7108481)
  (sliding nozzle ring), [progressively variable A/R](https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/10132190)
  (moving-divider volute, about 0.88 down to 0.40 in one example); paper: [core.ac.uk turbine study](https://core.ac.uk/download/162922255.pdf).
- Patents carry the most reliable dimensioned drawings; retail pages show shape but rarely true sizes.

## 12. 3D parts built from the references (2026-11-16)

`scripts/model/engine/boost_hardware.gd` (`BoostHardware`) builds original procedural parts, checked by eye against the six downloaded
Wikimedia Commons images in `docs/reference_images/` (licences in `LICENSES.md`): a turbocharger (compressor and turbine wheels, scroll
housings with tangential outlets, inlet and outlet snouts, centre housing, shaft), a centrifugal blower (69 mm impeller, volute, drive
case), a blow-off valve (inlet, chamber, outlet, piston, spring, cap, vacuum nipple) and a Roots/screw rotor pair (n lobes, helical twist,
case). Only wheel diameters are sourced (the Garrett catalogue part file, the H2R's 69 mm). Blade counts, blade height, backsweep (30
degrees), volute and housing proportions, spring and port sizes are visual estimates and feed nothing in the simulator. The volute's
tube radius follows `rho_max sqrt(phi / 2 pi)`, so its area is linear in angle like an A/R. Test: `tests/unit/model/boost_hardware_test.gd`;
renders: `tools/diagnostics/render_boost_hardware.gd` (needs a window). Not yet placed on any engine model, driven from the sim's shaft
speed, or shown in the panel.

## 13. Hardware attached to the engine drawing (2026-11-16)

`EngineModel._attach_boost_hardware` draws forced-induction parts for every engine with a compressor (not the electric V3R900):
- **Turbo engines** (Centodieci, both M276s, W17): the catalogue GTX3076R shape, one per exhaust bank (twin-bank V6 gets two, the W16 up to
  four, a `turbo` header one). It is a **placeholder** (node meta `visual_placeholder`): the cars' own turbo sizes are unknown, so this is not
  any car's turbo, and its position beside the engine is a guess. The exhaust pipes are not routed through it.
- **H2R**: replaced on 2026-12-22, see section 15. Other blower engines draw nothing.
- **Spin**: `update_boost` (called from `main.gd` after `update_crank`) turns a turbo's wheels at the sim's shaft speed
  (`intake.compressor_speed_rpm`; zero for engines with no shaft model, so their wheels stand still because nothing exists to show) and the
  blower at 9.2 x crank speed. Cosmetic cap: the drawn speed is limited to 900 rpm, because a 100,000 rpm wheel would only strobe at 60 fps (120 rpm since 2026-12-22).
Tests: `tests/unit/model/boost_attach_test.gd`. Render: `tools/diagnostics/render_boost_attached.gd` (needs a window).

**Placement fix (2026-11-16, later):** `EngineModel.place_boost_on_exhaust(layout)` (called from `main.gd` after the exhaust layout is built) now seats
each drawn turbo on the real exhaust: the turbine inlet on the start of a secondary pipe (a twin-turbo bank merge) or, with none, of the
collector, and the gas leaving the turbine along that pipe. Checked in `boost_attach_test.gd` (inlet within 1 mm of the pipe start, exit along the
pipe) and by eye from below on the M276 car (`tools/diagnostics/render_car.gd`): a turbo at each bank's merge, feeding its downpipe. Still not
done: the pipes are not changed (the pipe's first stretch overlaps the turbine outlet), the sim's exhaust model still has no turbine in the path,
the compressor outlet is not connected to any intake pipe, and the Centodieci, the W17 and the H2R blower were not re-rendered.

## 14. The loop is drawn and connected (2026-11-16)

`EngineModel._build_charge_loop` draws pipes from each compressor outlet to an intercooler (a finned core between two tanks, only when the spec has a cooler) and from
there to the throttle body (or straight from the outlet to the throttle without a cooler). The cooler's placement and size are visual guesses; the pipes are straight.
In the sim the same path now exists as numbers: compressor -> heated charge -> cooler -> throttle -> manifold (`charge_temp_k`), and turbine back-pressure on the exhaust side
(see `14_what_is_still_unverified.md`, 2026-11-16 turbo loop). Tools: `tools/diagnostics/charge_loop_probe.gd`.

## 15. The H2R blower and the turbo layouts, rebuilt from references (2026-12-22)

**Sources.** All were viewed online; no image was added to the repo.
- [K] Kawasaki, [2015 Ninja H2R press kit](https://content2.kawasaki.com/ContentStorage/KMC/NewsArticles/Media/5bf4a8f6-aaae-42ef-80c7-d1d2268ea1d8.pdf), pages 2, 3, 4, 6 and 8.
- [C] Wikimedia Commons, sectioned H2R engine: `Kawasaki Ninja H2R engine cutaway supercharger.JPG`, `... cutaway rear.JPG`, `... cutaway cylinder.JPG`.
- [B] Wikimedia Commons, Bugatti W16: `Twin Turbos on one side of a Bugatti W16 engine (53249394775).jpg`, `Bugatti W16 Engine (53253994589).jpg`.
- [F] FIA, [2022 Formula 1 technical regulations, issue 8](https://www.fia.com/sites/default/files/formula_1_-_technical_regulations_-_2022_-_iss_8_-_2021-12-15.pdf), article 5.1.4.
- [S] Kawasaki Australia, [2024 Ninja H2R specification sheet](https://www.kawasaki.com.au/en-au/products/ProductSpecSheetPDF/2024-ninja-h2r): 228 kW (310 PS) at 14,000 rpm, 240 kW (326 PS)
  with ram air, 165 Nm at 12,500 rpm. Wikipedia gives 156 Nm. The press kit [K] gives no power or torque.
- [G] [Garrett GTX3076R Gen II listing](https://www.full-race.com/garrett-gtx3076r-gen-ii-turbo): 8-blade compressor.

**H2R mechanism** (`EngineAir.blower_pressure_ratio`, the same in the native `IntakeModel`).
- The impeller is geared to the crank: 1.15 step x 8 planetary = 9.2, one ratio [K p.4]. The two-speed drive in the old preset had no source and is gone.
- Boost is 2.4 at 14,000 rpm (128,800 at the impeller). Below that the isentropic work follows impeller speed squared (the fan law), so
  `PR = (1 + (2.4^((g-1)/g) - 1) (n/n_rated)^2)^(g/(g-1))`. It does not follow the throttle, which is after the blower, and has no spool time.
- The crank pays the compression power as friction torque.
- **Native only.** A library built before 2026-12-22 ignores the rated speed. The script then charges nothing and the preset's 0.3 s spool time applies, as before.
- **Assumed:** that 2.4 is reached at the 14,000 rpm limit. Kawasaki publishes the peak ratio and the peak speed, not a curve. The fan law also ignores how
  the ratio changes with airflow; that needs a compressor map, and none was found. The boost is also held at 2.4 above the rated speed.
- **Not modelled:** what the blower does on a closed throttle. The sim charges the crank only for the air the engine swallows (0.3 Nm at 12,500 rpm); a real
  blower would vent or recirculate the rest, and that costs work too. Engine braking is therefore understated.
- **Conflict inside [K]:** page 6 seals the chamber at about 2 bar (29.4 psi) while page 4 gives 2.4 times atmospheric (35 psi). The 2.4 is used. No efficiency is published, so the work is isentropic (the least it can be).

| rpm | boost before | boost after | torque before | torque after | Kawasaki [S] |
|---|---|---|---|---|---|
| 1,500 | 2.40 | 1.01 | 168 | 82 | |
| 3,000 | 2.40 | 1.05 | 183 | 92 | |
| 6,000 | 2.40 | 1.19 | 188 | 107 | |
| 9,000 | 2.40 | 1.48 | 175 | 117 | |
| 12,500 | 2.40 | 2.04 | 142 | 117 | 165 |
| 13,500 | 2.40 | 2.27 | 130 | 114 | |

- **Figures above are from before the intake port was sized (15.1).** With it, the same held probe gives 122, 124 and 121 N·m at 9,000, 12,500 and 13,500 rpm.
- **Open:** the engine makes less than published: 161 kW held at 13,500 rpm and 153 kW (206 hp) at 13,800 rpm on the full dyno pull
  (why the two differ was not checked); Kawasaki gives 228 kW without ram air. It breathes 0.188 kg/s at 13,500 rpm where
  Kawasaki gives more than 200 L/s (about 0.24 kg/s): the cylinders fill to about 79 % of the manifold's density. The old constant boost hid it. The cam
  timing in the preset is the first thing to source. Nothing was tuned to close the gap.

**H2R geometry** (`BoostHardware.make_centrifugal_blower`, `make_intake_chamber`; placed by `boost_attach.gd`).

| Feature | Value | Basis |
|---|---|---|
| Impeller diameter | 69 mm | [K p.4] |
| Blades | 6 to the eye, 12 at the rim, pointed nose | [K p.4], [C] |
| Eye | 52 mm | derived: 200 L/s at 100 m/s is 2,000 mm2 [K p.4], plus the hub |
| Planetary | 8:1 | [K p.4]; the tooth counts 10/35/80 are illustrative |
| Chamber | 6 litres, aluminium | [K p.6]; its proportions are estimated |
| Inlet on the rider's left, scroll winding, duct rising at the rear, sealed joint, split chamber | shape | [C] |
| Blower centred behind the cylinders | [K p.4] says "located centrally": the unit spans the middle, with the impeller at its left end | [K p.4], [C] |
| Shaft position, ring gear and sprocket places along it | about +-15 mm | scaled from [C] against the 76 mm bore |

- **Not sourced:** which planetary member is held (a held carrier is drawn, since it turns the impeller the way the scroll is wound), any relief
  valve (not in [K], not drawn), scroll cross-sections, wall thickness, blade angles. The drive below the planetary is in 15.2.
- The H2R's crank is now drawn turning forward, like its wheels: the crank gear and clutch gear are one mesh and the gearbox pair a second, so the
  directions match. The drawn wheels are capped at 120 rpm, since a faster chain or blade row seems to run backward at 60 frames a second.
- The intake duct from the fairing to the inlet is not drawn. The four drawn funnels are the stock model's and open inside the chamber.

**Turbo layouts.**
- Bugatti: two per side along the block, low and outboard, compressor inlets facing outboard, 7 compressor blades [B]. Which turbo is the first stage is not modelled.
- W17: always one turbo, shaft along the crank within 25 mm of the centre plane, fed by both banks [F]. Its height and fore-and-aft place are not published; it sits
  behind the block on top of the bellhousing. The preset is a 2016-style power unit and the article is from 2022; Mercedes' split compressor and turbine
  layout was not confirmed from a photo and is not drawn.
- M276: left as it was, one per bank. The sources found disagree on where the turbos sit.
- All still show the Garrett catalogue shape at its own size (`visual_placeholder`). The exhaust pipes keep their route, since the sound uses it: on the W17 the two
  banks still run to their own mufflers beside the feed pipes to the turbine.
- Scrolls now wind the way their wheel turns, and wheel hubs and shrouds are curved flow paths.

Tests: `tests/unit/intake/blower_test.gd`, `tests/unit/model/boost_attach_test.gd`, `tests/unit/model/boost_hardware_test.gd`.

### 15.1 Why the H2R is short of Kawasaki's torque (checked 2026-12-22)

Crank, full dyno pull (GDScript/native dyno, peaks near 13,830 rpm); graphs in `reports/sim_dyno/attempts/h2r_*.png`.

| Attempt | Crank power | Note |
|---|---|---|
| Preset before | 205.7 hp | small-engine intake port defaults |
| Port sized from the 32 mm valves (now in the preset) | 219.7 hp | peak torque 113 to 118 N·m |
| + H2R cam timing as reported (65/75, 75/25) | 226.3 hp | **not applied**: the manual was not read |
| + road H2 cam timing (37/47, 50/30) | 214.4 hp | diagnostic only |
| Kawasaki | 310 PS (228 kW) | without ram air |

- **The rest is not H2R-specific.** The same code gives the CBR1000RR-R 125 rear-wheel hp against a 199.8 hp reference and the R1M 106 against 178 (full pulls, this date). See section 14, "Where it probably is".
- **Exhaust waves** (pipe solver on or off) barely change the fill at 9,000 to 13,500 rpm.
- **The 1D intake runner** is now in the game (chapter 6.10). Full pull, estimated rear wheel: H2R 208.0 to 212.3 hp and 112.4 to 113.2 N·m, CBR1000RR-R 128.5 to 130.6 hp. It closes little of the gap to Kawasaki and Honda.
- **Cam timing source.** The H2R figures come from a search summary of a mirrored service manual (over 10 MB, not fetched). The sim also caps a duration at 300 degrees.

### 15.2 Every part held, every moving part driven (2026-12-23)

**Sources.** [R] Kawasaki, [Technical Review 180](https://global.kawasaki.com/en/corp/rd/magazine/180/pdf/n180en04.pdf) (2019), p. 4, figs. 4 and 5.
[P] Kawasaki parts catalogue, [2015 ZX1000N "Super Charger"](https://www.kawasaki.com/en-us/owner-center/parts/259584/2015/ZX1000NFF) (read by a research
agent, not opened again). Also `docs/reference_images/sectioned_garrett_turbocharger.jpg`.

| Part | Value | Basis |
|---|---|---|
| Path | gear on the crank's 6th web, intermediate shaft, chain, planetary, impeller | [R] text and fig. 4 |
| Sprockets | 22 teeth on the intermediate shaft, 25 on the supercharger | [P]; which is which follows from "drive" and "driven" |
| Gears | 60 on the crank, 46 on the shaft | 46 from [P] (listed as the balancer gear); 60 gives [R]'s 9.18, an inference |
| Gear module, chain pitch | 2 mm, 8 mm | estimates |
| Intermediate shaft place | 106 mm from the crank (from the module), 55 degrees above horizontal-behind | estimate; fig. 4 fits about 40, but below 55 the cover crosses the drawn gearbox case |
| Impeller bearings | two, with a spring, in a casing on the back plate | [R] fig. 5; sizes scaled against the 69 mm wheel |
| Planets | on pins in a carrier held by three arms to the gear case | the held member is assumed |

- The whole drive is posed from the drawn crank angle, so every frame shows the teeth in mesh.
- Fixed: the sun and planet gears were drawn 30 mm to one side of the ring gear and meshed with nothing.
- Turbos: each scroll now sits on a back plate and blade wall carried by the centre housing, and every turbine outlet has a duct back to its pipe.
- Turbo cars: each row of intake mouths now ends in a plenum fed from the intercooler; before, the charge pipe ended at one throttle and the
  other mouths were open. A Formula 1 plenum with runners to the heads and the cooler pipe into it is from Honda's
  [power unit page](https://global.honda/en/tech/motorsports/Formula-1/Powertrain_V6_power_unit/) (read by a research agent, not opened again). For the
  M276 and W16 no source fixed the layout. The drawn plenums are plain pipes sized from the drawn mouths, not the makers' manifolds, and each mouth
  keeps its own drawn throttle.
- **Gaps.** No chain tensioner or guide (in [R] fig. 4). The catalogue's chain (92057, "98XRH2020-78N2") may mean 78 links, which would need the shafts
  about 218 mm apart; 129 mm is drawn. No turbo shaft bearings (inside the solid centre housing). The turbo scrolls are slimmer than the sectioned
  photo's, which is a different turbo. The intercooler is still held by its pipes only: no source places a mount. The exhaust pipes and the sim's
  exhaust still do not run through the turbine.
