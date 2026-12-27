# ZX-25R fuel tank, air cleaner and fuel system references

Applies to `kawasaki_zx25r` and `kawasaki_zx25r_se`. Diagrams are the 2024 ZX-25R SE OEM parts fiche; the non-SE is
assumed to share them (not checked). Other bikes: see "Other bikes" below.

Base URL: `https://www.powersportskawasaki.com/partFinder/fiche/kawasaki/2024/zx250-ninja-zx-25r-se/`

| Page | Supports |
|---|---|
| `4-air-cleaner` (E1130) | lower case over the four stacks, flat panel element 11013, ribbed lid, seals, ram air duct 39045 from the front into the case |
| `19-fuel-injection` (E1530) | ECU 21175 in a rubber holder 92161 on the air cleaner lid; crank sensor, sensors |
| `17-throttle` (E1510) | injector rail in two halves 49056 joined by a centre tee 31064 where the hose enters; injectors 49033 |
| `18-fuel-pump` (E1520) | pump module 49040 bolted up into the tank floor with its level float; hose 51044 |
| `49-fuel-tank` (F2410) | tank 51093 shape: hump with filler on top, narrow rear with knee recess, cover panels |

The ECU on the air cleaner lid is also shown in a workshop photo:
`https://livedoor.blogimg.jp/ds_brog/imgs/f/5/f50327d6.jpg` (2りんかん article on the ZX-25R intake and ECU).

## Estimates, not measurements

No dimensioned drawing or scan was found. All of these are read off photos and diagrams by eye:

- air cleaner case, element and duct sizes, and the box position relative to the stacks
- tank section widths and heights; the depth of the arch over the air cleaner is set by the drawn box
- pump flange, motor and nipple sizes; pump position along the floor
- injector and tee sizes; hose routing

## Not drawn

Fuel level float inside the tank, breather hoses, evaporative system, intake
air temperature sensor, velocity stacks inside the case, tank side covers, filler cap detail.

## Fit with the frame

The frame reads `EngineModel.intake_envelope()` and routes the tank mounts, rails and seat round the air cleaner and ECU.
The ram air duct is kept inboard of the lower frame tubes; its path is an estimate.

## Intake detail (second pass)

- Air cleaner diagram E1130: cut-corner case and lid with screws, element frame, drain hoses and plugs 92192/92192A/92066,
  duct clamp 92171, resonator 16181, mouth rubber 92093B, air switching valve 49116 and hoses.
- Fuel Injection diagram E1530: air temperature sensor 21176A on the case.
- Throttle diagram E1510 (sensors 21176 and their hoses) and a photo of the removed ZX-25R throttle bodies (blibli.com
  listing): joining castings, centre throttle motor, balance hoses.
- Workshop photo of the opened air box (imotorcycle.jp, Sprint Filter fitting): outline with cut corners.
- Estimates: every size and position above, hose and wire routes, the valve's location.
- Open conflict: the photo shows a motor-driven throttle, but both ZX-25R presets say `throttle_link_model: push_pull`,
  so the cable pulley and cables are still drawn. The preset was not changed.

## Other bikes (`air_cleaner.gd`)

Only the layout comes from references; every size and position is an estimate. Sources were image-search views of parts
diagrams and photos of removed cases, not dimensioned drawings. Exact page URLs were not recorded: a gap.

| Presets | Layout | Seen |
|---|---|---|
| YZF-R6 | box on the bodies, front inlet | photo of a removed 2006 R6 case; Yamaha intake diagrams |
| YZF-R1M, CBR1000RR-R, Panigale V4 | same, front inlet | thumbnails of diagrams only; CBR1000 results were mostly older models. Shared layout assumed |
| CBR250RR (all), Ninja 300, MT-07, MC14 | box on the bodies, side inlet | Partzilla CBR250 diagram (may not be the twin), MC22 case photos, Ninja 300 and MT-07 thumbnails |
| CBR150R (both) | box behind, rubber duct, flat element | K45 box photos on Indonesian parts listings |
| TRX520 | box behind, rubber duct, round element | Partzilla ATV air cleaner diagrams |

Drawn intake pipe length is capped at 60 mm between throttle body and stack (an estimate from photos). The simulated
runner length is unchanged.

Not covered: Honda V3R900 (no production reference), Kawasaki H2R (supercharged intake, separate work), cars,
`new_engine`. The two-stroke carburettor bikes keep their earlier generic box. Ram air ducts to a mouth ahead of the steering head are drawn for the ZX-25R (one, left) and
R6 (two) only; see "Ram air". `honda_cbr250rr_mc14` is set to fuel injection, but the MC14/MC22 manual shows carburettors.

## Ram air

Simulation: while riding, the air box pressure rises by `ram_air_recovery` x 0.5 x 1.2 x v^2 and its temperature by
v^2 / (2 x 1005). Zero on the dyno and on bikes without the setting.

`ram_air_recovery` 0.66 is one value for all ducted bikes: Kevin Cameron's (Cycle World) report that a privately built
superbike reached about two thirds of the full ram pressure at 160 mph, read from a search result summary (the page
refused fetching). It is not measured on any of these bikes.

Set on: ZX-25R, ZX-25R SE, H2R, YZF-R6, YZF-R1M, CBR1000RR-R, Panigale V4. Before, every vehicle got 0.15.

Check against Kawasaki's figures (37.5 kW with ram air; the Indonesian launch quoted 50 PS to 51 PS, +2%): ZX-25R
sim peak with the air speed forced at 0 / 30 / 60 / 83 m/s: 44.72 / 44.85 / 45.27 / 45.89 hp. The maker does not state
the speed for its figure.

Duct layout: ZX-25R from the OEM air cleaner diagram (one duct, left side); R6 from photos of the removed pair of ducts
(2003-05 and 2008-16 parts, not the 2017 model: gap). Route, diameter and mouth position are estimates. R1M,
CBR1000RR-R, Panigale V4 and H2R have the pressure rise but no drawn duct: layout not verified.

## Selectable intake assemblies

- **SOURCED**, 2024 ZX-25R SE E1130 and E1530 (linked above), and the Kawasaki workshop photo in
  [reference_images/intake-fuel/zx25r/zx25r_airbox_workshop.jpg](reference_images/intake-fuel/zx25r/zx25r_airbox_workshop.jpg).
  The factory housing carries the ECU and supports the inlet hardware. The ZX-25R and ZX-25R SE builder keeps the housing
  because an alternate ECU mount has not been verified. No new fit dimensions were derived.
- **ESTIMATE**, existing generic intake models. The selectable open bellmouth is a simulator assembly using the existing throttle
  outlet and stack mesh. The short-runner geometry uses the existing mesh-wall thickness as the minimum visible coupler.
  Tank and bodywork clearance for arbitrary custom sizes requires verification on the specific vehicle.
