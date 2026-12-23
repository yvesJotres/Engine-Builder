# Motorcycle frame references

What `scripts/model/bike/frames.gd` was drawn from (viewed 2026-12-22). A preset picks its frame with `frame_style` in the `drivetrain` block, and may recolour it with `frame_color`; both only affect the 3D model.

**Every shape and section below is an estimate.** The owner allowed photo scaling where makers publish no sizes. Each frame was traced from a side photo and scaled by the two points every photo shows, the steering head and the swingarm pivot; the photo's scale came from the bike's published wheelbase where both axles were visible. Width, wall depth and tube diameters were judged by eye against the known parts next to them. The one published size used is the 75 mm beam depth of the 1986 CBR250 FOUR.

| `frame_style` | Drawn from | Used by | Published figures |
| --- | --- | --- | --- |
| `twin_spar` | [Bare CBR1000RR-R SC82 frame](https://www.ricardo.ch/de/a/honda-cbr-1000rr-r-sc82-2021-rahmen-frame-1309500266/) | CBR1000RR-R SP | aluminium diamond, 2 mm wall, 24°, trail 102 mm, wheelbase 1455 mm (hondanews.ca) |
| `deltabox` | [Yamaha Deltabox frame](https://www.yamaha-megautama.com/wp-content/uploads/2017/05/DELTABOX-FRAME.jpg), [Yamaha on Deltabox](https://global.yamaha-motor.com/business/mc/mc-tech/standard-technology/deltaBox.html) | YZF-R1M, YZF-R6 (R1 shape assumed) | R1M 24°, 102 mm, 1405 mm |
| `beam` | Honda brochure in Yahoo! Auctions Japan lot j1149584359; bare frames in lots m1232338439 and b1226777029 | CBR250RR MC14 | 75 mm beam depth; 26°, 97 mm, 1370 mm ([Honda, 1986](https://global.honda/jp/news/1986/2860411c.html)) |
| `trellis` | [Ninja H2 frame](https://www.mcnews.com.au/wp-content/uploads/2014/11/ZX1000N_15_frame.jpg), side view from the [Z H2](https://www.cyclenews.com/wp-content/uploads/2020/02/2020-kawasaki-zh2-review-Corner-Z-H2-Frame.jpg); [V3R 900 show bike](https://mcn-images.bauersecure.com/wp-images/369705/820x0/honda_eicma_2024_015___2_.jpg) | H2R, V3R 900 (silver) | H2R 25.1°, 1450 mm |
| `trellis_plate` | [ZX-25R chassis](https://www.kawasaki.co.th/uploads/products/ninjazx25r/feature-chassis.jpg) | ZX-25R, ZX-25R SE | 24.2°, 1380 mm |
| `truss` | [CBR250RR frame and swingarm](https://www.motorival.com/wp-content/uploads/2016/08/Honda-CBR250RR-Frame-SwingArm.jpg); [CBR150R K45 frame](https://down-id.img.susercontent.com/file/id-11134207-8224x-ml2ciq0bcmiq0b) | CBR250RR (all), CBR150R (both) | CBR250RR 1390 mm |
| `diamond` | [Ninja 300 frame](https://i.ebayimg.com/images/g/NAcAAOSwjjJmQpM1/s-l1600.jpg) | Ninja 300 | 27°, 1405 mm |
| `backbone` | [MT-07 frame 1WS-21101](https://www.vbmotoparts.nl/wp-content/uploads/2023/09/Yamaha-MT-07-frame-chasis-chassis-kader-1WS211101000-9977.jpg) | MT-07 | none |
| `double_cradle` | [RD350 YPVS 31K frame](https://www.picclickimg.com/k34AAOSwvzllHtPB/Yamaha-RD350LC-YPVS-31k-Frame-with-V5-1984.webp); [TRX520 frame diagram](https://cdn.partzilla.com/cdn-cgi/image/quality=50/MTE/d/8/MTA3NjkwMjg-8b3a1efe.png) | RD350 (red), TRX520 | RD350 about 1385 mm |
| `backbone_cradle` | [Sportster 883 frame](https://cdn.mxlocker.com/Rd0LYr6RlNQyTFHE4plpqWkuoR22/products/eOwgrtnNmOpxcDu8Lt3L/image176997865150_9_1751570635117_1920x2560?width=500&t=500&optimizer=image) | Sportster 883 | 29.6°, 117 mm, 1524 mm |
| `perimeter_cradle` | [Ninja 150 R/SS frame](https://down-id.img.susercontent.com/file/id-11134207-7ra0o-mckr5en43p5j9f) | Ninja 150RR | 24°, 1300 mm (moto-data.net) |
| `front_frame` | [Panigale V4 rolling chassis](https://www.devittinsurance.com/wp-content/uploads/2018/01/PANIGALE-V4-SPECIALE-ROLLING-CHASSIS-00.jpg), about 2.46 mm per pixel from the 1469 mm wheelbase | Panigale V4 | 1469 mm |
| `monocoque` | [Ducati 1199 chassis](https://mcn-images.bauersecure.com/upload/286210/panigale-chassis-2.jpg), about 3.44 mm per pixel from the 1437 mm wheelbase; [exploded view](https://static.motorcyclespareparts.eu/msp_devices/jpg/17/ducati_superbike_1199_panigale_eu_2012_2012_022.jpg) | no preset, pick it in the panel | 1437 mm |

`standard` is the older plain set of rails and stays on `new_engine`.

## Known gaps

- No maker's tube diameter or pivot position was found for any of these bikes.
- The Deltabox photo does not name its R1 generation. The Ninja 150 photo is an R/SS frame, and the RR is assumed to share it. Only the TRX520's diagram was found, so its loop borrows the RD350's proportions.
- The swingarm pivot plates and the rear leg just above them are shared by every type: they follow this model's chain line and airbox, not a photo. On the Panigale V4 and 1199 the engine itself carries the pivot, so the drawn leg stands in for the crankcase.
- The Sportster and TRX520 tanks stand far too high. The engine model's straight intake stacks reach that high and the tank is placed above them; the frame only follows.
- Some swaps can be picked in the panel but do not fit. A `backbone_cradle` passes through the H2R's intake chamber, the ZX-25R's airbox and the ignition coils of the RD350 and Ninja 150RR. A `trellis` grazes the end of the R1M's exhaust camshaft by 4 mm. On the Sportster and TRX520, whose spark plugs stick out of the side of the head, frames with side spars or tubes at head height can touch the plugs, by up to 23 mm. The test lists these pairs under `MISFITS`.

`tests/unit/drivetrain/frame_types_test.gd` builds every type on every motorcycle engine and checks that it reaches the head tube, carries the shock's top mount and stays out of the engine.

## Width

The main frame hugs the engine where it passes it: the widest engine part above the crankcase covers, plus the member's own thickness, and never wider than the old 80 % of the covers' width. The rear legs curve in below the engine to the pivot plates, staying out only beside parts that reach back to them. No maker publishes a frame width, and the engine models are wider than the real engines (the cam drive sticks out on one side), so the big fours are still about as wide as before.

## Seat and tail (`seat.gd`)

Shapes and widths are estimates from photographs. Seat heights used, mm (published figure, where it was found):

| Bike | Height | Source |
|---|---|---|
| ZX-25R | 785 | [Roadsumo](https://roadsumo.com/kawasaki-zx25r/), third party |
| CBR1000RR-R SP | 831 | [Motorcycle.com](https://www.motorcycle.com/specs/honda/sport/2025/cbr1000rr-r/fireblade-sp/detail.html) |
| YZF-R6 | 850 | [Motorcycle.com](https://www.motorcycle.com/specs/yamaha/sport/2020/yzf/r6/detail.html) |
| H2R | 830 | [Motorcycle.com](https://www.motorcycle.com/specs/kawasaki/track/2025/ninja-h2-r/base/detail.html) |
| Panigale V4 | 830 | [Bikez](https://bikez.com/motorcycles/ducati_panigale_v4_2018.php) |
| CBR250RR | 790 | Honda 2017 factbook, search summary only |
| CBR250RR MC22 | 735 | wiki page, low confidence |
| Ninja 300 | 785 | [Motorcycle.com](https://www.motorcycle.com/specs/kawasaki/sport/2017/ninja-300/abs/detail.html) |
| MT-07 | 805 | [Motorcycle.com](https://www.motorcycle.com/specs/yamaha/standard/2021/mt/07/detail.html) |
| RD350 | 800 | [Wikipedia](https://en.wikipedia.org/wiki/Yamaha_RD350) |
| Sportster 883 | 760 | [Motorcycle.com](https://www.motorcycle.com/specs/harley-davidson/standard/2020/sportster/iron-883/detail.html) |

R1M, V3R, CBR150R, Ninja 150RR and TRX520 heights are estimates. The model does not always reach the published height: the seat is kept below the tank's crown and above the rear tyre's travel, and this game's tank height comes from the engine model. No bare seat subframe or tail photograph could be verified.

## Sportster 883 layout

Reference: [right-side photo of an Iron 883](https://upload.wikimedia.org/wikipedia/commons/c/c8/Harley-davidson-sportster-iron-883.jpg) (Wikimedia Commons, dated 2008 there, so an earlier model year than the 2018 preset). Scale: the published 1515 mm wheelbase ([Motorcycle.com 2018](https://www.motorcycle.com/specs/harley-davidson/standard/2018/sportster/iron-883/detail.html)), about 2.6 mm per pixel.

- From the photo (estimates): seat dip about 710 mm (Harley gives 759 unladen), round air cleaner on the right between the heads, shock tops on a rail behind the seat post, downtubes close ahead of the engine.
- Drawing only: the intake manifold turns out to the air cleaner and no longer draws the 292 mm physics runner. The throttle bodies are still two; the real EFI engine has one.
- `wheelbase_mm` 1515 also feeds the riding physics.
- The 60 mm pivot half width is chosen to clear the clutch cover, not measured.
- Unresolved: no bare-frame photo, no oil tank or side cover, air cleaner size is estimated.

## What any bike can borrow

| Part | How |
|---|---|
| 13 frame types | "Chassis" dropdown (`frame_style`) |
| 5 seat and tail shapes, with the cruiser's fender | "Seat and tail" dropdown (`seat_style`); height stays the bike's. Replaces an authored body model |
| Side air cleaner | "Intake appearance" dropdown; two-cylinder V, injected four-stroke only, sized for the Sportster |
| 4 rear suspensions, twin shocks among them, with their rail | "Rear suspension" dropdown (`rear_suspension`) |
| Narrow swingarm pivot | Sportster only: it clears that primary drive |

The seat, cleaner and suspension choices are drawing only. Borrowed frames that run into an engine are listed in `frame_types_test.gd` (`MISFITS`).

Swapped rear suspensions that pass through other parts (not fixed): linked monoshock on both ZX-25R (muffler); horizontal back link on the Panigale V4 (header), RD350 (engine) and Ninja 150RR. Twin shocks clear every bike on its own frame.

## Tank and handlebar size (estimates, not OEM measurements)

- Fuel tank drawn about 279 x 216 x 527 mm for 12 L, from a cafe-racer tank listing seen in a search result (page not opened):
  https://desertcart.lk/products/184725479-the-manta-cafe-racer-gas-tank-black-motorcycle-gas-fuel-tank-3-2-gallon-12-l
  No OEM sportbike tank measurement was found.
- Bar ends give about 610 mm between grip centres. Published overall widths are 694-850 mm; the lever tips still reach past that.
- Open: the steering head looks low (about 735-780 mm above ground); no published figure found. Many presets carry 12 L where the maker lists 14-15 L.

## Spar to swingarm pivot (all frame types)

- Reference, checked 2026-12-23: studio photo of the bare 2017 Suzuki GSX-R1000 frame, subframe and swingarm, rear three-quarter view, seen as the Google Images result "New 2017 Suzuki GSX-R1000R and GSX-R1000 | MCNews" (mcnews.com.au; article page not opened).
- Supports, by eye only: the spars stay wide to the back of the engine, the narrowing is gradual, and each ends in a deep side casting; the swingarm's front is nearly as wide as the castings.
- Not supported: any width or depth in mm. `SHOULDER_SHARE` 0.45 (frames.gd) and the pivot plate depth (rear_suspension.gd) are estimates fitted to the model's own engine and chain line.
- The frame's width no longer counts the cam-chain tunnel (checked 2026-12-23). Spars, bosses and head bolts bend out round it on that side only, over `RAMP` 1.4 (140 mm, estimate), so that side is still wider.

## Swingarm shape and bracing

- References, checked 2026-12-23 as Google Images results (article or listing pages not opened): loose 2012-16 CBR1000RR swingarm, side view (eBay listing "12-16 Honda CBR1000RR CBR1000 REPSOL Rear Swingarm"); loose Yamaha R1M swingarm on its Yamaha parts box (Facebook listing "Yamaha R1M swingarm for sale at discounted price"); 2021 CBR1000RR-R Fireblade SP, fitted, side view (Cycle News review).
- Supports, by eye only: a cast section with rounded edges, much deeper in the front half than at the axle; an upper brace arching over the front with an open window under it and a web across the window.
- Model: `double_sided_braced` ("Braced sport arms"), used by the CBR1000RR-R SP and R1M presets. Corner chamfer (0.2), depth factors (1.35 braced, 1.25 single-sided), brace heights and the single post are estimates; no dimension is published or measured.
- Gaps: which side and how deep each real brace runs differs between these bikes (the drawn one is the same on both arms); no single-sided or box-section reference was checked this pass, so those only gained the chamfer and depth at first; see the next two points.
- Single-sided, checked the same day: loose Panigale V4R arm, seen from ABOVE, not from the side as first noted here (eBay listing "Ducati Rear Swing Arm Panigale V4R 2019-2020", Google Images). Supports by eye: arched top, deep front, large round hub carrier. Model: front depth factor 1.8, hub radius 65 mm, a proud eccentric centre; all estimates. The photo's downward linkage leg and clamp bolts are not drawn.
- Box-section, checked the same day: loose 2013-17 Ninja 300 (EX300) arms, several views (eBay and Sun Coast Cycle Sports listings, Google Images). Supports by eye: straight parallel rectangular tubes and a triangulated front cross member. Model: two struts from the cross member to the blades; section and positions are estimates.
- Overlay check: `tools/diagnostics/overlay_reference.py PHOTO PRESET X1 Y1 X2 Y2 [--pivot|--swingarm]` lays the model's side view over a side photo, matched on the rear axle and the front axle or pivot. The braced arm's depth and brace height were set by overlaying the Cycle News CBR1000RR-R side photo: front depth factor 2.2, pivot and axle ends 1.5 and 1.35, brace peak about 105 mm above the beam. The brace is a solid wall with one small triangular window towards the rear (owner: the arm is solid, not tubes), and the front crosspieces are solid too. This replaces the 1.35 and 0.2/0.15 figures above. The photo is slightly off square, so these are estimates to a few tens of mm.
- Pivot end: the arms now splay right behind the pivot plates (knee 0.15, elbow 0.27). The width between the arms at the pivot is still limited by the chain line, which the plates sit just inside.
- Single-sided overlay: chain-side photo of a Panigale V4 S (Cycle World, "999S vs. Panigale V4 S", Google Images) matched on the axles, and the loose V4R arm from above (`--top --swingarm --pivot`). Added a solid hump ahead of the wheel (about 125 mm above the beam) and a solid front reaching across to the far pivot lug. Estimates: the side photo is small and dark, and the hump may include a cover.
- H2R single-sided overlay: official 2022 Ninja H2R left-side studio photo, 1920x1080 (https://cdn.motor1.com/images/mgl/qA3j1/s1/2022-kawasaki-h2r---left-side-studio.jpg), matched on the axles at full size. The hump height agreed; the real arm stays deep further towards the wheel, so the hump now ends at 0.84 of the arm (was 0.74), for the Panigale too. The loose arm on eBay (ZX1002, H2 SX) is a different, longer part and was not used for dimensions.

## Photo overlay pass (2026-12-23)

`tools/diagnostics/overlay_reference.py ... --frame` lays the frame alone over a bare-frame photo (points: swingarm pivot, steering head), or with `--axles` over a whole-bike photo; `--view front|rear` looks along the bike.

- `twin_spar`: the three full-size photos of the bare SC82 frame in the ricardo.ch listing above (side, top, rear). Side view overlaid: the spar edges already matched; the window now starts at u 0.79 instead of at the head, and the web behind it is closed. Top and rear views not yet overlaid. The rear engine hanger is left out: the engine models are wider than the real engine and it ran into them.
- `trellis`: official H2R left-side studio photo (cdn.motor1.com, 1920x1080). The upper tube is raised to v 0.36-0.39 behind the middle, and the visible diagonals follow the photo. Tubes hidden by the fairing are unchanged estimates. The official H2 bare-frame photo (mcnews.com.au, ZX1000N) is a rear three-quarter view and was only compared by eye. V3R 900 shares this type and was not checked.

### Remaining frame types (2026-12-23)

Full-size images, each opened on its own. Overlays were matched on swingarm pivot and steering head; used frames photographed at an angle only line up roughly.

| Type | Image | Result |
|---|---|---|
| `diamond` | https://i.ebayimg.com/images/g/NAcAAOSwjjJmQpM1/s-l1600.jpg (side, used Ninja 300 frame) | Main tube lowered to v 0.10-0.125; the old line bulged to 0.19 |
| `perimeter_cradle` | https://down-id.img.susercontent.com/file/id-11134207-7ra0o-mckr5en43p5j9f (side, Ninja RR/SS frame) | Spar raised to v 0.10-0.17 and carried back to u 0.26 |
| `backbone_cradle` | https://cdn.mxlocker.com/Rd0LYr6RlNQyTFHE4plpqWkuoR22/products/eOwgrtnNmOpxcDu8Lt3L/image176997865150_9_1751570635117_1920x2560 | Unchanged. The real backbone runs straight and the seat post leans forward to it; here the air cleaner and rear cylinder set the line |
| `double_cradle` | https://www.picclickimg.com/k34AAOSwvzllHtPB/Yamaha-RD350LC-YPVS-31k-Frame-with-V5-1984.webp | Top tubes match; unchanged. The real downtubes rake back, ours follow the engine model's box |
| `front_frame` | https://www.devittinsurance.com/wp-content/uploads/2018/01/PANIGALE-V4-SPECIALE-ROLLING-CHASSIS-00.jpg | Matches; unchanged |
| `backbone` | https://www.vbmotoparts.nl/wp-content/uploads/2023/09/Yamaha-MT-07-frame-chasis-chassis-kader-1WS211101000-9977.jpg | Three-quarter view, not overlaid; unchanged |
| `deltabox`, `truss`, `trellis_plate` | yamaha-megautama.com DELTABOX-FRAME.jpg, motorival.com Honda-CBR250RR-Frame-SwingArm.jpg, kawasaki.co.th feature-chassis.jpg | Three-quarter views, structure compared by eye; unchanged |

`beam`, the TRX520 cradle and `monocoque` were not rechecked. The rear subframes in these photos (long, low rails) differ from ours, which are placed from the seat.

## Rider rearsets and rear brake reservoir (2026-12-23)

- Hanger and heel guard: Honda OEM rider rearset photo, https://i.ebayimg.com/images/g/kPQAAeSw-2ppzo7U/s-l1200.webp (eBay listing; the exact model year is not stated). Supported: a triangular hanger on two bolts with a lightening opening, a slotted heel guard rising back from the peg hinge. Panigale V4 naked side photo (devittinsurance.com, above) shows the same layout.
- Rear reservoir with a lug bolted beside the master: eBay "CNC rear brake fluid tank" install photos, seen in image search only.
- Proportions are by eye from the photos around the existing peg and bolt positions. No measured dimensions. One shape is shared by every preset; per-bike rearsets are not modelled.
