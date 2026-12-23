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

The [2022 Indonesian catalogue](https://2rom-prd-data.hondamotopub.com/pc/AHJ/CBR250RR/2022/PC%20CBR250RR%282022%29.pdf) also covers the CBR250S3AP SP ABS-QS (MC82E) and lists the same categories of cylinder, head, oil pump and strainer, alongside a different oil pan for that model. The 2023 SP QS preset therefore uses the same illustrative arrangement; its pan and passage geometry are not claimed to match the older models' parts. The displayed pump rotor uses the 21/43 speed ratio and opposite direction expected for a direct external gear mesh; that mesh and the drawn rotor form remain unverified, and the animation does not calculate oil flow.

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
- `OilPumpRotor` turns at 21/43 of crank speed with no drive gear, driven gear or shaft drawn. The catalogue gives only the tooth counts, not module or positions, so the drive cannot be built to scale. `tests/unit/engine/mc51_oil_parts_test.gd` checks the rotation.
- The pump housing, pickup strainer and schematic water pump have no mounts drawn; their positions are illustrative.
- Open choice: keep these as schematic inspection aids, or remove them until measurements exist.

Gaps, so none of these parts can be built to scale yet:
- Radiator core size, fin area and mounting points, for any preset.
- Water pump housing and impeller dimensions, and its connection positions, for any preset.
- Oil cooler and oil filter dimensions and mounting positions. The MC14 manual covers the filter's torque and removal only.
- Hose routing and diameters.
- Whether the MC14 four or any other preset has an oil cooler at all.

What would settle it: a dimensioned radiator and water pump drawing or measurement from the MC14 or MC51 engine, or the Honda genuine MC51 service manual (not the MC22 or multi-model scan).

## Panigale V4 firing order (2026-12-23)

Sources (launch coverage repeating Ducati's timing diagram): https://www.motorcycle.com/manufacturer/ducati/ducati-desmosedici-stradale-v-4-engine-revealed.html and https://www.asphaltandrubber.com/bikes/ducati-desmosedici-stradale-engine/ . 90 deg V, crankpins offset 70 deg, firing at 0/90/290/380 deg. `fire_deg` in the preset is now [0, 630, 290, 200]. Which cylinder number is front-left is not verified. The fallback table for `split_pin_v4` without `fire_deg` (firing_orders.gd/.cpp) still holds the old engine-sim values.
