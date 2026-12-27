# YZF-R1M bodywork references

For `assets/models/yamaha_yzf_r1m/bodywork.glb`, built in Blender by `tools/diagnostics/build_yamaha_yzf_r1m_bodywork.py`. Variant: first generation R1M, 2015 to 2017, silver, blue and carbon.

## Sources

| Source | Applies to | Used for |
|---|---|---|
| [Yamaha news release, 4 November 2014](https://global.yamaha-motor.com/news/2014/1104/yzf-r1.html) | 2015 R1 and R1M | 2,055 x 690 x 1,150 mm overall, 1,405 mm wheelbase, 860 mm R1M seat height, 17 L aluminium tank, carbon fairing, layered side panels, lamps either side of the central intake |
| [Yamaha, Tokyo Motor Show 2017, YZF-R1M](https://global.yamaha-motor.com/showroom/event/tokyo-motorshow-2017/exhibitionmodels/yzf-r1m/) | R1M | Front photo, the MOTOBOT display bike (widths, nose, intake, headlights, mirrors, stripe), rear three-quarter photo (tail lamp, hanger, tail wings) |
| [Yamaha, Tokyo Motor Show 2015, YZF-R1](https://global.yamaha-motor.com/showroom/event/tokyo-motorshow-2015/exhibitionmodels/yzf-r1/) | R1, same body shapes, other colours | Tail lamp, tail wings, plate hanger, indicators, lamp position, black rear frame |
| `docs/reference_images/frame/r1m_2015_left_side_2015x1343.jpg` | 2015 R1M | All side outlines: every panel, screen, seat, tail, mudguard, stripes, bolts |
| `docs/reference_images/yamaha_r1m/dm_2020_r1m_05-4318.jpg` | 2020 R1M, whose nose and tail differ from 2015 | Widths behind the forks: fairing, seat, side covers, tail wings |
| `docs/reference_images/other/cycleworld_2015_yzf_r1_gallery/gallery-09.jpg`, `gallery-10.jpg` | 2015 R1, bare | How the nose is carried: the headlight carrier's arm bolts to the frame spar outside the fork leg |

The tank is not in this file. `scripts/model/props/fuel_tank_model.gd` already draws the R1M's from photos.

## Dimensions

| Figure | Value | Label |
|---|---|---|
| Photo scale | 1,405 mm between the axles, allowing for the photo's perspective (camera 10.7 m away) | SOURCED wheelbase, ESTIMATE camera |
| Overall length, tyre to plate hanger | 2,045 mm in the model, 2,055 mm published | Check against SOURCED |
| Overall height, ground to screen | 1,160 mm in the model, 1,150 mm published | Check against SOURCED |
| Seat, lowest point | 858 mm in the model, 860 mm published | SOURCED. The side photo alone gives 841 mm, so the dip is raised over the photo's outline |
| Foot of the screen on the centre line | 922 mm above the ground | ESTIMATE, front photo; the mirror hides it in the side photo |
| Fairing half width | 253 mm at the widest | ESTIMATE, top photo, scaled on 690 mm over the bar ends; agrees with the outline in the front photo |
| Mirrors, tip to tip | 836 mm; about 847 mm in the top photo | ESTIMATE. The published 690 mm width leaves out the mirrors |
| Panel thickness | 4.5 mm | ESTIMATE, by eye |

Yves accepted the photo-based widths on 2026-12-27, including the side covers at 180 mm (next section). They stay ESTIMATE until a drawing, scan or measurement replaces them.

## Where the panels leave the real shape to fit this frame

- **Side covers beside the seat's nose:** 180 mm out from the centre. The top photo shows about 135 mm, but the game's seat rail (`frames.gd`) runs 171 mm out there.
- **Right fairing:** up to 16 mm further out than the left, between z 0.2 and 2.4. The game's right frame arm reaches 261 mm.
- **Lower panel beside the engine:** pulled in less than the front photo suggests, to clear the alternator cover, the oil filter cup and the water pump hose.
- **Subframe:** its lower tube enters the tail through the underside, which is where it carries the tail.
- **Mudguard, rear edge:** ends 13 degrees short of the real one, where the game's radiator stands.

## Estimates and gaps

- The screen's curvature, the section shapes of seat and tail, the belly below the fork legs and the carbon weave size are read by eye. No dimensioned drawing or scan was found.
- The carrier arms follow gallery-10 in layout only. Their thickness, the spacers behind the wing and lower panel, and the belly's brackets to the oil pan are estimates.
- The black panel inside the nose, beside the forks, stands 145 mm out (ESTIMATE). It was drawn at 175 mm and over the fork leg until 2026-12-27; the side photo shows the leg and the lever in front of it, so it now ends at the leg's front edge. At rest it clears the bars, levers, cables and master cylinder by 7 mm or more. Bars turned: not checked.
- The right side mirrors the left; no square-on photo of the right side was used.
- Logos are simple strokes and the game's own Barlow font, not Yamaha artwork. The Ohlins decal is left out.
- Not modelled yet, though the photos show them: dashboard, tank louvres, pillion pegs and their brackets.
- Clearance was sampled at rest, against the cables, hoses, levers, shift linkage, forks and cooling parts. The nearest that is not a mount is the front brake hose, about 4 mm from the headlight carrier's arm. The shift rod, arm and shaft stub also clear the panels at both ends of the pedal's stroke (`shift_linkage_test`). The hand levers, the pedals themselves, steering and fork travel were not swept.
- The appearance panel's body colour does not reach these panels; their colours are in the file.
- The set does not refit itself when the engine, frame or wheel sizes are changed.
