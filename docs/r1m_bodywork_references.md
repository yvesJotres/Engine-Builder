# YZF-R1M bodywork references

For `assets/models/yamaha_yzf_r1m/bodywork.glb`, built in Blender by `tools/diagnostics/build_yamaha_yzf_r1m_bodywork.py`. Variant: first generation R1M, 2015 to 2017, silver, blue and carbon.

## Sources

| Source | Applies to | Used for |
|---|---|---|
| [Yamaha news release, 4 November 2014](https://global.yamaha-motor.com/news/2014/1104/yzf-r1.html) | 2015 R1 and R1M | 2,055 x 690 x 1,150 mm overall, 1,405 mm wheelbase, 860 mm R1M seat height, 17 L aluminium tank, carbon fairing, layered side panels, lamps either side of the central intake |
| [Yamaha, Tokyo Motor Show 2017, YZF-R1M](https://global.yamaha-motor.com/showroom/event/tokyo-motorshow-2017/exhibitionmodels/yzf-r1m/) | R1M | Side photo (panel outlines), front photo (widths, nose, intake, mirrors, stripe), studio photo (colours, marks, tank louvres) |
| [Yamaha, Tokyo Motor Show 2015, YZF-R1](https://global.yamaha-motor.com/showroom/event/tokyo-motorshow-2015/exhibitionmodels/yzf-r1/) | R1, same body shapes, other colours | Tail lamp, tail wings, plate hanger, indicators, lamp position, black rear frame |

## Derived dimensions

- Scale comes from the 1,405 mm wheelbase in the side photo: 706 px between the axles. The front tyre then measures about 297 mm in radius against 300 mm in the game.
- The model is about 2,070 mm long and 1,180 mm high by the same scale, against 2,055 and 1,150 mm published. The photo has perspective, so the outlines carry an error of a few per cent.
- The seat's lowest point is set at the published 860 mm.

## Estimates and gaps

- Widths behind the forks are not the real ones. The game's frame spars and mount bolts reach 281 mm either side, wider than the real bike, so the panels are widened to about 290 mm to clear them.
- Tank section shapes, panel thickness (4.5 mm), screen curvature and the weave size are read by eye. No dimensioned drawing or scan was found.
- Logos are drawn from simple strokes and a stock font, not from Yamaha artwork.
- Radiator, inner ducts, dashboard, fuel cap detail and the right side of the tail have no usable photo and are simplified, mirrored or left out.
- The generated clutch cable passes through the right frame cover at about y 5.35, z 3.0. Its route is set by `control_lines.gd`, which does not know about bodywork.
- The set does not refit itself when the engine, frame or wheel sizes are changed.
