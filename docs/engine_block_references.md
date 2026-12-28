# Engine block construction references

## Kawasaki ZX-25R

The ZX-25R and SE presets select `geometry.casting_profile = "ribbed_primary"`. The default `standard` profile retains the original basket envelope. Select a profile only after checking the engine reference and its installed clearances. The engine and clutch generators read this field independently of the bike name.

| Component | Evidence used | Limits |
| --- | --- | --- |
| Cylinder bank | [Kawasaki brochure, page 4](https://cdn.kawasaki.com.my/file/product/1726713518.75HqT.pdf#page=4) confirms 50.0 mm bore and 31.8 mm stroke for the ZX-25R. [Front engine view](https://www.autoby.jp/_ct/17339496) shows the base flange, separate head, vertical lands and lower ribs. | The jacket recesses fit the existing liner and block bounds. Jacket wall thickness, pitch and casting draft lack dimensional confirmation. |
| Crankcase and cam cover | The front and overhead views in the same photo set show light castings, lower reinforcing webs, a plug row and a central recess. | Rib positions use the game's crank spacing. The OEM casting split, mounting eyes and cam-chain enclosure have not been reconstructed. |
| Clutch cover | [Right side photograph](https://d1uzk9o9cg136f.cloudfront.net/f/16782548/rc/2020/03/18/96fee39cf964688ce93b3ca7c6fff3bba50468b4_xlarge.jpg) shows a dark dome, short radial ribs, inspection plug and raised actuator. The dome uses directions taken from that image. | Cover depth, fastener positions, release pivot and side profile remain simplified. The basket size, shaft spacing and primary gear module are game values. Tooth enclosure verifies the rendered assembly only. |

The standard housing cannot be assumed to enclose the primary driven gear. Trial fitting the wider shoulder produced mesh collisions with swingarm pivots or exhaust parts on other layouts. The new gear enclosure test applies to the referenced profile only. Check those other engines against their own parts and dimensions before changing their profiles.

The [Kawasaki 2021–2022 ZX250 GMFNN/GNFNN parts catalogue](https://kawasakikorea.com/post_file_download.cm?c=YTo1OntzOjEwOiJib2FyZF9jb2RlIjtzOjIyOiJiMjAyMjEwMjg1NzI0Y2U0YTBmOWYxIjtzOjk6InBvc3RfY29kZSI7czoyMjoicDIwMjIxMDI4NGYwYWY2ZmFmZTg0MiI7czo5OiJmaWxlX2NvZGUiO3M6MjI6InAyMDIyMTAyODQ1ZDg4ZGRiYjUzNGIiO3M6MTk6Im1lbWJlcl9jb2RlIjtOO30%3D) lists a cylinder assembly (11005-0712), a cylinder-base gasket (11061-1383), and a separate crankcase set (14001-0714). The drawing represents the separate base gasket for the ZX-25R presets. This source covers the named 2021–2022 variants; applicability to the project's 2020 Indonesian reference remains to be confirmed.

The catalogue also lists oil and water pumps. It does not establish internal passage geometry, bearing dimensions, cylinder liner construction, or exterior dimensions. The drawn bore surfaces and main-bearing supports are generic geometry tied to the model's bore and crank journals, not a reconstruction of factory components. The bearing rings have illustrative webs connecting them to the estimated case; their thickness and shape are not factory measurements. The generic open-top box crankcase has an interior cavity, 32-sided shaft openings and estimated wall thickness. The shaft openings circumscribe the drawn journal plus 2 mm nominal clearance. Its inner boundary is sized around the drawn crank and rod sweep with 2 mm nominal radial clearance, but it is not an OEM case profile or a dimensionally verified casting. The translucent inspection bore is a complete illustrative surface, not proof of a removable liner. Exhaust-clearance checks conservatively treat the case as a solid bounding box.

Four-stroke cylinder castings and their drawn head/base gaskets now have through-bores. The 32-sided cut is circumscribed around the configured bore diameter so its flat sides do not intrude into the piston envelope. This geometric approximation does not specify a real liner material, sleeve fit or bore finish.

Two-stroke barrels also have through-bores and illustrative rectangular exhaust and transfer openings. Their heights use the configured opening angles and visual piston travel; their widths approximate the configured port areas. The shapes, routing and locations are not verified against Yamaha measurements. The openings are symmetric about bottom dead centre, whereas the existing solver accepts separate opening and closing angles and applies port area as a step, so the drawing does not reproduce its full timing or flow. The visual piston uses rod length divided by crank radius, but the two-stroke solver currently uses the configured rod-length-to-stroke ratio directly. Correcting the solver worsened the existing RD350 idle failure into a stall in a preliminary test, so that correction was not retained; resolving and validating the idle behavior is needed before making it.

The RD350 expansion chambers start at the illustrated exhaust openings, but a preliminary clearance check reports intersections with the frame, swingarm and foot controls. The older head-mounted outlet also produced clearance failures. Chamber routing needs separate correction and visual validation.

## Honda CBR250RR (2017, 2020 and 2023 SP QS)

Honda's [2017 engine cutaway](https://global.honda/content/dam/site/global-jp/news-new/cq_img/2017/04/dl/2170418-cbr250rr_026H.jpg) shows a light-coloured crankcase and a ribbed oil pan. The visual model uses a light metallic case and illustrative sump ribs, with shallow circular bosses to break up its generic case exterior. The bosses' position and shape are not established by the cutaway. Four-stroke head, cylinder and gasket corners and upper/lower edges use estimated chamfers; the enclosed cam cover, plug openings and cover bolts are similarly generic. These are visual approximations, not dimensions measured from Honda, and the case remains a box-shaped shell rather than a faithful exterior reconstruction. The same generic chamfers and cam-cover construction also apply to other four-stroke engines; the Honda image is not evidence of their factory shapes.

Honda's [2017–2019 Japanese parts catalogue](https://2rom-prd-data.hondamotopub.com/pc/HMJ/CBR250RR/2017/11K64H03_motopub.pdf) and [2020 Indonesian catalogue](https://2rom-prd-data.hondamotopub.com/pc/AHJ/CBR250RR/2020/PC%20CBR250RR_%282020%29.pdf), sections E-2, E-5, E-14 and E-15, list one cylinder head, one cylinder assembly, its base gasket, a crankcase set, a separate oil pan, oil pump and pickup strainer. The model uses a shared cylinder and head with a separate base gasket and adds an oil pan, pump housing and strainer for the 2017 and 2020 presets. Honda identifies the [2017 MC51 engine as liquid cooled](https://global.honda/en/CBR/models/2017_cbr250rr/); the blue cutaway around each bore illustrates a coolant jacket, not its measured boundaries or passage routing. External shapes, dimensions and pump/strainer locations remain illustrative. The amber connections in inspection view are a schematic from pickup to pump and crank bearings, not the factory's measured gallery locations and not a simulation of oil flow. The 2020 catalogue lists 21-tooth oil-pump drive and 43-tooth driven gears, but their module, locations and intermediate connections are not established in the model.

The catalogues also list a water pump (E-12) for these variants. The inspection view represents it with an illustrative pump housing and an inlet connection to both blue jackets, which connect to an illustrative shared passage in the head. Pump placement and passage positions and dimensions are not established by the catalogues; this is a diagram of connectivity rather than a reconstructed coolant circuit, and it does not calculate flow. It does not show the radiator or thermostat.

The [2022 Indonesian catalogue](https://2rom-prd-data.hondamotopub.com/pc/AHJ/CBR250RR/2022/PC%20CBR250RR%282022%29.pdf) also covers the CBR250S3AP SP ABS-QS (MC82E) and lists the same categories of cylinder, head, oil pump and strainer, alongside a different oil pan for that model. The 2023 SP QS preset therefore uses the same illustrative arrangement; its pan and passage geometry are not claimed to match the older models' parts. The displayed pump rotor uses the 21/43 speed ratio and opposite direction expected for a direct external gear mesh; the tooth counts and gear mesh are now sourced (see the 2026-12-23 oil section); the drawn rotor form remains unverified, and the animation does not calculate oil flow.

Honda's [2017 press-image index](https://global.honda/jp/news/2017/2170418-cbr250rr/image_download.html) labels one image “aluminium cylinder sleeve” (アルミシリンダースリーブ). The caption does not establish sleeve thickness, coating, removability or the 2020 model's construction; the current generic bore surface is not a dimensionally verified sleeve.

## Cooling model status

Four-stroke wall heat is calculated separately in GDScript and the native kernel. Both accept a wall temperature, which defaults to the previous fixed 420 K when the coupled thermal model is unavailable. The two-stroke runtime also accepts a coupled wall temperature and otherwise retains its previous 450 K default. Its heat-transfer coefficient remains a separate approximation and requires validation. The two-stroke native kernel source accepts an optional wall temperature, with the old configuration retaining the fixed default; the currently installed binary is older and the two-stroke runtime uses GDScript. A separately rebuilt Windows kernel passed default-temperature parity for reed and piston intakes and changing-temperature parity for piston intake. A reed test at a different wall temperature exceeded the existing flow tolerance near pressure equilibrium, so that case is not yet verified. The legacy coolant warm-up is not connected to cylinder heat loss. The new balance passes synthetic energy-conservation tests, but thermal response still needs measured validation. Thermal masses, heat-transfer paths and cooling-system parameters require defensible sources; the presence of a water pump alone does not determine them. Older four-stroke native libraries fall back to the script solver when a non-default wall temperature is requested.

The [2020–2021 Indonesian CBR250RR owner's manual](https://2rom-prd-data.hondamotopub.com/om/BSH/CBR250RR/2020-2021/Owners%20Manual%20Book%20CBR250RR%20%2832K64C000%29.pdf), p. 108, specifies 0.80 L cooling-system capacity. This is not an engine thermal mass or a heat-transfer coefficient. Corti et al., [Control-Oriented Engine Thermal Model](https://doi.org/10.1016/j.egypro.2018.08.134) (2018), describe a motorcycle thermal model whose capacities and radiator parameters were calibrated against measurements; its values cannot be assumed for the Honda. `scripts/sim/thermal_balance.gd` implements a simpler two-mass energy balance and both runtime cylinder types connect it to gas heat loss when supplied with valid wall and coolant heat capacities and conductances. The balance solves wall-to-coolant exchange and radiator rejection simultaneously, treating the gas heat for each step as an average power; tests compare long steps with shorter subdivisions. No preset supplies these parameters yet. The radiator conductance is a fixed effective value, with no thermostat, pump flow, fan or speed dependence; this is not the detailed Corti model.

## Rounded crankcase profile review — 2026-11-16

The case now has rounded lower corners, an open cylinder deck, end walls and coaxial shaft openings. Its inner contour remains outside the circular crank/rod sweep. Corner radius (40% of case radius), wall thickness and bosses are illustrative estimates. Honda's Fireblade history (https://global.honda/en/about/history-digest/75years-history/chapter3/section1_2/) supports the integrated casting direction, not these dimensions. The separate transmission shell remains: a unified casting is unfinished. No physics or shaft positions changed in this profile review. Renders and logs: reports/crankcase_shape_review/. Existing assembly-test conflict exceptions remain; test passes do not mean every preset is free of clipping.

Valvetrain geometry and source audit (2026-11-16): see [review](../reports/valvetrain_review/README.md), including the RR-R finger-follower construction, rigid-pad motion equation, shared valve/spring improvements, tests and remaining geometric approximations.

## Flywheel: drawn rotor against inertia disc — 2026-11-17

`flywheel_radius_mm` and `flywheel_kg` are the solid disc the rotating inertia is computed from; the CBR250RR's 103.2 mm and 3.6 kg are from the project's ATG `cbr250rr.mr` file, where they are an inertia model and not a measured rotor (ATG's own `cbr250rr_sp.mr` marks 1.5 kg and 55 mm as `[EST]`). The drawing and the alternator cover now read `flywheel_draw_diameter_mm` through `EngineSpec.rotor_radius_m()`; 0 draws the inertia disc as before. The three CBR250RR presets set 125 mm, an estimate: aftermarket stator listings for 250 cc class engines give about 99-115 mm outside diameter (for example the Suzuki GN250 at 102 mm), and a rotor cup stands outside its stator. It is not a measured Honda figure. Inertia does not read the drawn diameter (tests/unit/model/engine/rotor_radius_test.gd). Other presets still draw the inertia disc until a drawn diameter is set.

Drawn rotor diameters set on 2026-11-17, all estimates (no Honda, Yamaha, Kawasaki or Ducati rotor figure was found): 125 mm for the 250 cc to 1000 cc sport motorcycles and the V3R900 (stator listings for 250 to 750 cc class engines run about 99 to 115 mm outside diameter, and the rotor cup stands outside its stator), 105 mm for the 150 cc class (weaker: smaller stators, no listing found), 120 mm for the RD350 flywheel magneto. The Harley Sportster 883, the TRX520 and the cars keep the inertia disc, because their flywheels really are that large (primary-drive flywheels in the Harley, clutch flywheels in the cars).

## Oil pan, side covers — 2026-11-17

Every wet-sump four-stroke now draws an oil pan (box with six ribs a side) under the crankcase, sized from the bore and case radius; before, only the CBR250RR presets had one. Two-strokes (the crankcase is the charge pump) and the Bugatti W16 (dry sump) do not. The Honda catalogue lists a separate oil pan for the CBR250RR only; for the other bikes the pan is an assumption that a wet-sump engine has one, and its size and ribs are illustrative. The clutch cover (on the -X side, over the primary gear and clutch) and the alternator cover (+X, over the rotor) are illustrative shells sized from the parts they cover (side_cover.gd); both turn see-through in inspection view. tests: oil_pan_test.gd, clutch_fit_test.gd (cover against frame and exhaust).

## Unified crankcase and gearbox casting — 2026-11-17

For every motorcycle preset that draws its gearbox case (all but those in GearboxModel.CASE_CONFLICTS, and not the cars), the crankcase shell now wraps back round the gearbox: its outline is the hull of the old rounded box and three circles about the crank centre, the mainshaft and countershaft gear tips (each with GearboxModel's CASE_GAP and CASE_WALL) and the selector drum below them. The deck above the cylinders stays open; behind the crank the top is closed. The gearbox's own translucent walls and end plates are unchanged inside it. The outline is a hull of circles, so it is rounder than a real casting and has no split line or bosses behind the crank; all sizes follow the drawn gears and are illustrative. tests/unit/drivetrain/gearbox_case_fit_test.gd now requires the crankcase casting to contain the gearbox case instead of counting it as another part passing through the walls.

## Deck holes, water jacket (2026-12-23)

- Source: photo of a genuine Kawasaki ZX-25R head gasket (shop listing), https://down-id.img.susercontent.com/file/sg-11134201-22120-gjoj5ctqzklvbf
- Supported: ten stud holes on an inline four (a pair at each end and at each bore boundary), coolant holes beside each bore, cam chain slot at one end.
- Estimated, not measured: hole diameters and positions, jacket radius (0.515-0.54 x bore), jacket and rim heights. The jacket is narrower than a real one so it stays inside the drawn outer wall.
- Applied to the other presets as a generic liquid-cooled four-stroke layout (air-cooled finned blocks get stud holes only). No per-model evidence.
- Not built: oil galleries and drains (the photo does not identify which holes are oil), two-stroke barrels, a full head water jacket.

## Crankcase exterior (2026-12-23)

- Source: photo of a displayed ZX-25R engine, https://www.motorival.com/wp-content/uploads/2020/02/2020-kawasaki-zx-25r-engine01.jpg
- Supported: horizontal split between the crankcase halves with bolt bosses along it, finned sump floor.
- Estimated, not measured: split at the crank axis, boss count (one per main bearing station plus one), every size.
- Applied to inline twins and fours with a unit case. Singles (vertical split) and V engines unchanged.
- Not built: engine mount lugs, side cover bolt flanges, gearbox upper case shape.

## Oil and cooling system parts — review 2026-12-23

No new oil or cooling geometry was built in this pass. The references found do not give the dimensions the AGENTS.md rule requires, so nothing was invented.

Sources checked:
- Honda CBR250R/RR service manual, model code MC14 (inline four, `honda_cbr250rr_mc14`), extracted at `docs/manuals/cbr250rr_extracted/pages/`. Pages 97 and 99 (cooling system: maintenance, radiator inspection and removal), 102 (radiator cap and pressure test), 105 to 106 (water pump). The manual gives:
  - radiator cap valve opening 0.75 to 1.05 kg/cm²;
  - thermostat opening 80 to 84 °C, fully open 95 °C, full-open lift stated as "8 mm or more" (the OCR reads "Smm or more", so the digit is unconfirmed);
  - cooling water capacity 1,300 cc total, radiator side about 1,100 cc, reservoir tank 200 cc;
  - tightening torques: radiator upper stay 1.0 to 1.4 kg·m, radiator grill 0.8 to 1.2 kg·m, thermostat cover 1.0 to 1.4 kg·m.
  - Applies to MC14 only. The manual does not give radiator core size, fin area, pump housing or hose dimensions. A search of all extracted pages for millimetre figures near radiator, water pump, oil pump or oil filter returned no match.
- Honda CBR250RR MC51 (twin, `honda_cbr250rr`, `_2020`, `_sp_qs`): the 2017 and 2020 parts catalogues list the oil pan, oil pump, strainer and water pump as parts, but no dimensions. The existing pump, strainer and pan shapes remain illustrative.
- Web search (MC51 radiator core dimensions, water pump): no MC51 dimensions found. The only MC51-relevant hit was a Yoshimura radiator core protector manual, which gives no core dimensions.

Searches for the other motorcycle presets, 2026-12-23 (ZX-25R, H2R, Ninja 300, MT-07, R1M, R6, CBR1000RR-R SP, CBR250RR MC51, Panigale V4; the Sportster 883 for its oil filter only). Delegated web research; the figures were not independently checked, so none is used:
- Radiators and oil coolers: no stock core size found on a page that states model years and stock or oversize. The R1M and R6 core figures seen exist only as search snippets on pages that refused fetching. No front-on radiator photo found.
- Oil filters: sizes come almost entirely from search snippets (K&N, Hiflofiltro, retailers), with conflicts for the R1M and Ninja 300. No source found states where a filter sits or which way it points, so there is nothing to overlay.

Existing parts that fail the 2026-12-23 "nothing floats, nothing spins by itself" rule (CBR250RR twins; code unchanged):
- CBR250RR (MC51/MC82) oil pump drive, drawn: 21T gear on the crankshaft end (Honda parts catalogue K64N, E-16 ref. 18, 15131-K64-N00) meshing with the 43T driven gear on the pump (E-14 ref. 5, 15133-K64-N00). Tooth counts SOURCED; module, centre distance, width and position ESTIMATE. Known deviation: E-16 puts the 21T gear outboard of the primary drive gear; there the 43T gear runs into the modelled clutch, so both gears sit inboard. The pump axis is 22 deg below level behind the crank (ESTIMATE, 28 Dec): the drawn gear clears the gearbox mainshaft and the crankcase from 18 to 26 deg. Honda's 2017 cutaway (linked above, no scale) shows the driven gear lower still, under the clutch; the drawn casing does not let it go there. The catalogue page E-14 shows the MC51 filter as a spin-on cartridge (15410-MFJ-D02); the model still draws the MC14-style element there.
- The pump housing, pickup strainer and schematic water pump have no mounts drawn; their positions are illustrative.
- Open choice: keep these as schematic inspection aids, or remove them until measurements exist.

Gaps, so none of these parts can be built to scale yet:
- Radiator core size, fin area and mounting points, for any preset.
- Water pump housing and impeller dimensions, and its connection positions, for any preset.
- Oil cooler and oil filter dimensions and mounting positions. The MC14 manual covers the filter's torque and removal only.
- Hose routing and diameters.
- Whether the MC14 four or any other preset has an oil cooler at all.

What would settle it: a dimensioned radiator and water pump drawing or measurement from the MC14 or MC51 engine, or the Honda genuine MC51 service manual (not the MC22 or multi-model scan).

## Oil system built from estimates (2026-12-23)

The user chose estimates with image matching for these parts, overriding the measurement rule for them. Code: `scripts/model/engine/oil_system.gd`.

- Sources: MC14 service manual (`docs/manuals/Honda-CBR250RR-Service-Manual-EN.pdf`), p. 65 exploded view (filter element, ribbed cover, centre bolt, strainer bell, drain bolt) and p. 66 lubrication diagram (strainer, pump, filter, main gallery, bearing and camshaft feeds, pump chain from the mainshaft).
- Matched by overlay: the filter element and cover outline against the p. 66 section (height 0.65 x diameter, cover 1.32 x diameter). Routing was compared side by side; the p. 66 diagram is unfolded, so positions cannot be overlaid.
- ESTIMATES: element diameter 64 mm (unverified listings give 64 to 69 mm), every other size a ratio of it or of the bore, all positions in the sump, pipe diameters, sprocket size and tooth count, pump speed (mainshaft speed).
- Applies the MC14 layout to every wet-sump motorcycle. No per-model evidence for the others.
- CBR250RR twins (MC51): filter only; their earlier illustrative pump, strainer and gallery stay, and that pump still has no drawn drive.
- Panigale V4: no filter drawn; no position under the sump clears its headers. Filter positions moved to clear the exhaust (tests/unit/drivetrain/clip_test.gd): mirrored on the H2R and TRX520, centred on the CBR1000RR-R SP and R1M. These are clearance choices, not real positions. Camshaft feeds run along the crankcase wall and up the intake side. The pump chain sits outboard of the gearbox end wall.
- Not built: pressure relief valve, pressure switch, sump bolt ring, gearbox shaft oil feeds; oil cooler except on the R1M. Cars are unchanged.

## Panigale V4 firing order (2026-12-23)

Sources (launch coverage repeating Ducati's timing diagram): https://www.motorcycle.com/manufacturer/ducati/ducati-desmosedici-stradale-v-4-engine-revealed.html and https://www.asphaltandrubber.com/bikes/ducati-desmosedici-stradale-engine/ . 90 deg V, crankpins offset 70 deg, firing at 0/90/290/380 deg. `fire_deg` in the preset is now [0, 630, 290, 200]. Which cylinder number is front-left is not verified. The fallback table for `split_pin_v4` without `fire_deg` (firing_orders.gd/.cpp) still holds the old engine-sim values.


## Yamaha YZF-R1M (2015) engine layout (2026-12-23)

Applies to the 2015 to 2019 YZF-R1 / R1M crossplane engine, `yamaha_yzf_r1m`. Code: `GearboxModel.stacked*`, `transmission_casting.gd`, `clutch.gd`, `side_cover.gd` (`tower`).

Sources: Cycle World 2015 YZF-R1 gallery (https://www.cycleworld.com/sport-rider/sportbikes/image-gallery-inside-2015-yamaha-yzf-r1), pictures 08, 12, 13, 14, 15 and 16; MCNews 2015 reveal (https://www.mcnews.com.au/2015-yamaha-yzf-r1-full-reveal/), rear right cutaway and Yamaha's specification sheet.

Published: bore x stroke 79.0 x 50.9 mm; primary 67/41; gears 39/15, 37/17, 35/19, 30/19, 29/21, 30/24; final 41/16; wheelbase 1405 mm.

Measured, none of it published:

| Item | Value | How | Uncertainty |
|---|---|---|---|
| Mainshaft from the crank | 121 mm back, 84 mm up | cutaways; the side photo gives 122 back, 77 up | 10 mm |
| Output shaft from the crank | 150 mm back, 20 mm up | left cutaway, scaled by the 16-tooth 525 sprocket | 10 mm |
| Cylinder lean | 30 deg | cutaways; the side photo's cylinder ribs give 30.8 | 2 deg |
| Cylinder pitch | 1.10 x bore, 86.9 mm | piston spacing against the 79 mm bore, picture 16 | 3 mm |
| Shift drum | 104 mm above the output shaft | rear cutaway | 10 mm |
| Fork shaft | 66 mm above, 20 mm behind the output shaft | rear cutaway | 10 mm |
| Shift shaft | 130 mm above, 10 mm behind the output shaft | rear cutaway, picture 12 | 10 mm |
| Clutch cover, crank cover | 195 mm, 107 mm across | side photo | 5 mm |

- Side photo: picture 08, scaled by the wheelbase (1.301 mm per pixel) and turned back by its own 2.4 deg tilt. Picture 12 is a close-up from too near to measure across parts at different depths; do not use it for positions.
- Check: `overlay_r1m_photo.gd -- <out_dir> <tag> engine`, `tests/unit/drivetrain/gearbox_stacked_test.gd`.

### Traced castings (stage 2, 2026-12-23)

Code: `scripts/model/engine/engine_r1m.gd`; every outline there is in mm ahead of and above the crank. Check: the same overlay tool, `engine` view.

| Part | Source | Built |
|---|---|---|
| Clutch cover flange, 10 bolts, dome, centre boss, filler cap | picture 08 | traced; pushed out where needed to stay 3 mm off the drawn 67-tooth gear |
| Crank end cover, 5 bolts | picture 08 | traced |
| Clutch release | picture 08, MCNews rear cutaway (027) | shaft leaves the cover downward and 14 deg back, splined end below, cable comes in low from the front |
| Right end of block and head, two ribs, two panels | picture 08 | traced |
| Lower case, pan joint, pan | picture 08 | traced; bottom 180 mm below the crank |
| Water pump, delivery pipe, lower hose | picture 08, MCNews 027 | traced side view; 94 mm housing, 23 and 25 mm pipes |
| Sump bowl, pickup, drain bolt | picture 14, moved back 60 mm so its pan flange ends where picture 08 has it | bowl stops at 200 mm below the crank, not the photo's 227 mm: the drawn collectors are in the way |
| Oil filter, sight glass, pressure switch | picture 14 | filter 64 mm can; its position is good to about 20 mm |

- ESTIMATES: every width across the bike (see the next section; pump and filter depth, dome height), bolt sizes, the pan bolts on the left (mirrored from the right), where both water pipes enter at the front.
- Not built: raised lettering; the crank position sensor and brackets on the right; the traced alternator and sprocket covers.

### Radiator, coolant and oil cooler (stage 5, 2026-12-24)

Code: `scripts/model/bike/parts/cooling_r1m.gd` (on the chassis, so the frame is not fitted round it), the two pump pipes in `engine_r1m.gd`,
the cooler's place in the circuit in `oil_system.gd`. R1M only. No published size for any of these parts was found; all sizes are off photographs.

- Sources: Cycle World pictures 08, 09, 14 and MCNews DET_005, DET_027 (2015 R1/R1M); Yamaha recall bulletin M2015-013R for every 2015 R1/R1M,
  https://static.nhtsa.gov/odi/rcl/2015/RCSB-15V802-4153.pdf, workshop photos on pages 3, 4, 5 and 7 (kept in `tmp/r1m_refs/cooling/`).
- Method: side view scaled on the 1405 mm wheelbase in picture 08. Across the bike: 08, 09 and DET_005 solved together as three cameras, good to about 15 mm.
  Tube spacing from the repeat distance in the photo.

| Part | Status | Built |
|---|---|---|
| Radiator end tanks, core height and lean, curve | measured | about 330 mm over the tanks, core 218 mm high, middle 20 mm behind the ends, tubes 6.9 mm apart |
| Reservoir, filler cap, lower outlet and hose | measured in the side view | on the right |
| Oil cooler | side view and right end measured | 190 x 144 mm, passages 13 mm apart; left end mirrored: ESTIMATE |
| Return pipe (steel) and delivery pipe (black) round the case front | order and ends seen in the bulletin | exact path is an ESTIMATE that clears the headers |
| Oil lines, right and left | ends seen in the bulletin | path is an ESTIMATE; which one feeds the cooler is an ESTIMATE |
| Thermostat housing behind the head, left | seen in 14 and DET_027 | size and depth ESTIMATE |

- ESTIMATES with no photo: core depth 22 mm, fan size, blade count and that there is one, hot hose from the thermostat to the left tank, radiator stays, cooler hangers, the lower cooler bracket behind its front end.
- The fan stands still: nothing in the simulation switches it on. The parts are drawn only; engine temperature does not depend on them.
- Headers: the photo has the vertical run centred 163 mm ahead of the crank. `header_drop_back_mm` (58, R1M only) moved the model's from 225 to 167. Primaries
  got 82 to 83 mm shorter on the drawn bike, which the in-game exhaust sound uses. The dyno builds its own layout and is unchanged.
- The front brake hose went through the filler cap; it now passes outside it and the bottom yoke (`PAST_CAP` in `rear_r1m.gd`, ESTIMATE).
- Not built: bleed hose at the radiator's top right, the fan's wiring, the stamped upper cooler arm, the holes in the lower bracket.

### Width across the bike (stage 3, 2026-12-23)

No published bore spacing, case or frame width was found. Everything here is scaled off photographs, good to about 10 mm.
Pictures 13, 14 and 15 are Yamaha's 2015 engine cutaways (`cw_2015_r1_13..15.jpg`), "top" is the 2020 R1M from above (`dm_2020_r1m_05-4318.jpg`).

| Size, mm from the bike's centre line | Source | Photo | Model before | Model now |
|---|---|---|---|---|
| Bore spacing | none published; 79 mm bore, about 8 mm of metal between bores | - | 86.9 | 86.9 |
| Cam chain | 13, scaled on the bore spacing | right, 193 to 208 | left, 178 to 216 | right, 187 to 199 |
| Clutch cover, right | top, scaled on the 2055 mm overall length | 222 to 230 | 258 | 236 |
| Left end of the crank | 13 | 218 to 226 | 280 | 236 |
| Spars beside the back of the tank | top | 153 to 167 | 252 to 264 | 161 |

- `crank_ends_mm` (56, was a fixed 100 for every engine) and `cam_drive_side` (right) are preset fields; every other bike keeps the old values.
- Gearbox half of the case: about 200 mm wide in picture 15, stepped in from the clutch chamber, joint through both shafts, ribs, bolt bosses. Rib count and boss sizes are ESTIMATES. The rear mounting lugs are the ones `frame_r1m.gd` builds.
- The swingarm pivot is placed from the back of the case. `pivot_back_mm` went from 10 to 4.4 so the pivot stays 569 mm ahead of the rear axle (photo 572) with the new case.
- Balance shaft chamber ahead of the crank: ESTIMATE, drawn round the model's shaft. No photo shows it.
- Still open: over both covers the engine is 472 mm wide (538 before), the photos give about 445; the spars beside the cylinders have no reference. Tank and bars: `frame_references.md`.


## R1M fit corrections (2026-12-24)

- Balance shaft chamber: hollow, with the crank chamber's front wall open to it. Before, that wall stood in the path of the weight and gears. Its size follows the drawn balance shaft: ESTIMATE.
- Top edge of the lower case behind the crank: 13 mm lower at the back, 3 mm at the front, to clear the inner gearbox case. ESTIMATE.
- Clutch cable: led round the front of the right frame spar. No routing diagram found, so the path is an ESTIMATE.
- Clutch release: was built as a mirror image, now turned instead. Same place and same arm.

## R1M oil system (2026-12-27)

Sources
- SOURCED: wet sump, forced feed, 3.9 L. Yamaha 2015 YZF-R1 specification sheet, `docs/reference_images/yamaha_r1m/mcn_2015_EUR_TECHN-SPECS_03112014.jpg`.
- SOURCED: strainer cover held by 12 bolts. Yamaha Tech Exchange M2023-002, p.2, 2015-2021 R1/R1M, https://static.nhtsa.gov/odi/tsbs/2023/MC-10234194-0001.pdf.
- SOURCED (existence and place only): main oil gallery in the block behind the cylinders, a sprung bolt under it holding a bent piston oil jet. Cycle World 2015 R1 gallery, picture 16.
- SOURCED (oil stand-in): Mobil 1 Racing 4T 10W-40, 85.9 mm2/s at 40 C, 13.4 at 100 C, 0.849 g/ml at 15 C. https://www.mobil.com/en-us/passenger-vehicle-lube/pds/us-xx-mobil-1-racing-4t-10w-40

ESTIMATE
- Gallery 17 mm across, 66 mm behind the cylinder axis and 65 mm below the deck, measured on picture 16 with the bore walls as 79 mm (deck line +/- 4 mm).
- Jet tips: the photo puts them 91 mm below the deck; drawn 17 mm lower, so they clear the model's estimated piston skirt at BDC.
- Pump on the water pump's axis (inference; no photo shows the pump). Its chain sprocket turns at clutch basket speed on the mainshaft line; no visible join to the basket is modelled. Also estimated: relief valve size and place, filter line run under the crank (82 mm), bolt positions.

Gap outside the oil parts: the crank model has four main journals, so there is no feed to a fifth bearing.

Not found: pump rotors and drive tooth counts, pump displacement, relief and bypass pressure, specified oil pressure, gallery sizes. Oil pressure is therefore not simulated on the R1M. `OilPressure.viscosity_pa_s` is not yet used by the engine: `engine_sim.gd` still passes one fixed viscosity.

## R1M cylinder head (2026-12-27)

Applies to the 2015 YZF-R1 / R1M (RN32) only. Code: `scripts/model/engine/head_r1m.gd`. No head dimensions published by Yamaha were found.

Sources
- SOURCED: 79.0 mm bore, 33 / 26.5 mm valves, 13.0:1 (preset figures). These set the scale and the chamber volume.
- PHOTO-DERIVED, about 5 percent either way: Cycle World 2015 R1 gallery pictures 14 and 16 (section, straightened and scaled on the 33 mm valve), 13 (across the engine, scaled on the drawn 86.9 mm bore spacing). Files in `reference_images/other/cycleworld_2015_yzf_r1_gallery/`.
- PHOTO-DERIVED: outside of the cover from photos of a used cover, part 2CR-11191-00-00.

| Part | Status |
|---|---|
| Head outline, cam box, valley, three water passages, port centrelines and shapes, block water slots | read off picture 16 |
| Intake and exhaust flange angle, height and stud pattern | read off pictures 13, 14 and 16 |
| Spring cups 61 mm above the gasket face | read off picture 16 |
| Intake valves 17 mm either side of the cylinder and 15 mm behind it | COMPUTED: where two 33 mm valves clear each other by 1 mm in a 79 mm bore. Picture 16 reads about 17 mm behind, 3 mm either way |
| Pent roof height, piston dome and valve pockets | COMPUTED from 13.0:1 and the modelled valve and piston travel; about 17.7 cc of crown, 17.1 cc wanted. The chamber is not exactly 13.0:1 |
| Cover roof height, wall thickness, 1 mm squish, head bolt position, water holes along the engine | ESTIMATE |
| 33 mm coil holes in the cover | PHOTO-DERIVED, about 5 percent either way, from the used cover |
| Header flange: stud places | PHOTO-DERIVED; its outline, 8 mm plate and 13 mm nuts are ESTIMATES |
| Front engine lug 6 mm wide, was 10 | ESTIMATE, to clear the outer exhaust stud |
| Chain end of the head | drawn about 201 mm out; the photo has 213 to 221 mm |

- Block water slots: 7.6 mm wide at the front, 4.8 at the back, read off picture 16.
- The chain tunnel's outer wall runs down to the edges of the crank and clutch covers, as in photo 08; its depth there is an ESTIMATE.
- Checked 2026-12-27: section laid over picture 16; valve to piston crown 1.43 mm intake, 1.44 mm exhaust at the closest, every 2 degrees.
- Outside casting (2026-12-28), read off picture 13 at three times size: 8.06 px/mm across, scaled on the 86.9 mm bore spacing; height and depth from a camera 26 degrees above the gasket face, worked out from the 7.2 px/mm vertical scale. PHOTO-DERIVED: places and widths of the port hoods, stud shoulders, pillar pairs, middle boss, dimple panels (2.85 mm pitch), the joint-face ear, and the gasket face swelling forward to about 72 mm ahead between cylinders 1-2 and 3-4 (the photo reads 76, 8 mm either way).
- ESTIMATE: how far the pillars, ribs, middle boss and pad stand out of the wall, how the block fades in under the swell, and the size of the hollow posts on the cam caps.
- Still simpler than picture 13: no blended radii where the shapes meet, no casting letters, a plain block front (it is cut away in the photo), and the second joint-face ear, at the chain end, is not drawn. What the ears hold was not found.
- Not found: what the two round bosses on the left end serve. The lug's place in picture 13 differs from the drawn one and was left alone.
- The plain flange is still drawn if another muffler is fitted to the R1M; its lugs then touch the head's studs.

## Generic motorcycle radiator (2026-12-27)

`scripts/model/bike/parts/cooling_generic.gd`: every liquid-cooled bike except the R1M (traced) and the air-cooled Sportster. A generic part, not any one bike's.

- Layout reference (flat core, side tanks, cap, hoses): the R1M radiator, Cycle World 2015 R1 photo 08 and Yamaha recall M2015-013R.
- SOURCED: core depth 26 mm. Kawasaki H2/H2R replacement listing https://s3performance.com.au/stopp-radiator-fits-kawasaki-ninja-h2-h2r-zx-1000/RRNJH215 ; TRX520 replacement listing https://nicheindustries.com/products/niche-519-crd2235a (268 x 240 x 26, search snippet, not re-verified).
- ESTIMATE: core width and height, [256, 218] mm x (cc / 998)^0.25 (the preset's `radiator_core_mm` if it has one), tanks, cap, hoses, stays and every position. No core size was found for R6, Ninja 300, MT-07, ZX-25R, CBR250RR, CBR150R, CBR1000RR-R, RSV4, Panigale V4 or Ninja 150RR.
- Placement is computed: ahead of the engine and exhaust, clear of the frame. Hoses run to the nearest clear casting, not to the bike's real water spigots.
- Three hoses use fixed routes (`ROUTES`) found by a skin-clearance search: TRX520 lower, Ninja 150RR upper, RD350 upper. ESTIMATE, like every hose route. `tests/unit/drivetrain/radiator_test.gd` passes on all 22.
- Oil sump: every four-stroke bike already has the generic pan in `engine_model.gd` (`_build_oil_pan`).


## R1M case openings and brake line route (2026-12-27)

All ESTIMATE, no reference: shaft holes radius 7 mm (mainshaft, countershaft) and 8 mm (spindle); the case joint stops short of each. The front lines, rear feed crossing points (FEED_OVER) and ABS unit position (MODULE, now 0.32 units further inboard) in parts/rear_r1m.gd were re-fitted to clear the narrowed frame.

## CBR250RR MC51 oil pan seat (2026-12-28)

- SOURCED: the pan hangs under the lower crankcase, with the oil filter on the front face above it. Honda 2017 engine cutaway, https://global.honda/content/dam/site/global-jp/news-new/cq_img/2017/04/dl/2170418-cbr250rr_026H.jpg (CBR250RR MC51).
- Model: the pan is level with the bike and seated on the flat floor of the shared transmission casting, as far forward as the flat runs (`honda_cbr250rr`, `_2020`, `_sp_qs`). The strainer and drain bolt move with it.
- ESTIMATE: pan size (unchanged), fore-aft and side position, strainer position.
- Gaps: the cutaway shows a much deeper finned pan than the flat tray drawn; the filter is still drawn inside the case, not on the front face. The pan is not seated this way on other bikes.
