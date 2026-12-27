# Motorcycle frame references

What `scripts/model/bike/frames.gd` was drawn from (viewed 2026-12-22). A preset picks its frame with `frame_style` in the `drivetrain` block, and may recolour it with `frame_color`; both only affect the 3D model.

**Every shape and section below is an estimate.** The owner allowed photo scaling where makers publish no sizes. Each frame was traced from a side photo and scaled by the two points every photo shows, the steering head and the swingarm pivot; the photo's scale came from the bike's published wheelbase where both axles were visible. Width, wall depth and tube diameters were judged by eye against the known parts next to them. The one published size used is the 75 mm beam depth of the 1986 CBR250 FOUR.

| `frame_style` | Drawn from | Used by | Published figures |
| --- | --- | --- | --- |
| `twin_spar` | [Bare CBR1000RR-R SC82 frame](https://www.ricardo.ch/de/a/honda-cbr-1000rr-r-sc82-2021-rahmen-frame-1309500266/) | CBR1000RR-R SP | aluminium diamond, 2 mm wall, 24°, trail 102 mm, wheelbase 1455 mm (hondanews.ca) |
| `deltabox` | [Yamaha Deltabox frame](https://www.yamaha-megautama.com/wp-content/uploads/2017/05/DELTABOX-FRAME.jpg), [Yamaha on Deltabox](https://global.yamaha-motor.com/business/mc/mc-tech/standard-technology/deltaBox.html) | YZF-R6 (R1 shape assumed) | none |
| `deltabox_r1` | [2015 YZF-R1 without its fairing, right side](https://www.cycleworld.com/sport-rider/sportbikes/image-gallery-inside-2015-yamaha-yzf-r1), 1600x1067, 1.301 mm per pixel from the 1405 mm wheelbase; see the R1M section below | YZF-R1M | 24°, 102 mm, 1405 mm |
| `beam` | Honda brochure in Yahoo! Auctions Japan lot j1149584359; bare frames in lots m1232338439 and b1226777029 | CBR250RR MC14 | 75 mm beam depth; 26°, 97 mm, 1370 mm ([Honda, 1986](https://global.honda/jp/news/1986/2860411c.html)) |
| `trellis` | [Ninja H2 frame](https://www.mcnews.com.au/wp-content/uploads/2014/11/ZX1000N_15_frame.jpg), side view from the [Z H2](https://www.cyclenews.com/wp-content/uploads/2020/02/2020-kawasaki-zh2-review-Corner-Z-H2-Frame.jpg); [V3R 900 show bike](https://mcn-images.bauersecure.com/wp-images/369705/820x0/honda_eicma_2024_015___2_.jpg) | H2R, V3R 900 (silver) | H2R 25.1°, 1450 mm |
| `trellis_plate` | [ZX-25R chassis](https://www.kawasaki.co.th/uploads/products/ninjazx25r/feature-chassis.jpg) | ZX-25R, ZX-25R SE | 24.2°, 1380 mm |
| `truss` | [CBR250RR frame and swingarm](https://www.motorival.com/wp-content/uploads/2016/08/Honda-CBR250RR-Frame-SwingArm.jpg); [CBR150R K45 frame](https://down-id.img.susercontent.com/file/id-11134207-8224x-ml2ciq0bcmiq0b) | CBR150R (both) | CBR250RR 1390 mm |
| `truss_cbr250rr` | [Honda 2017 CBR250RR press kit p. 8](https://www.honda.co.jp/factbook/motor/CBR250RR/201704/201704_CBR250RR.pdf), frame/swingarm CG saved at `docs/reference_images/frame/honda_cbr250rr/factbook_p08_img0.jpeg`; see the CBR250RR section below | CBR250RR MC51 (2017, 2020, 2023 SP QS) | 1390 mm wheelbase, 24°30′, 92 mm trail; 595 mm swingarm; 112-link 520 chain |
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
- Model: `double_sided_braced` ("Braced sport arms"), used by the CBR1000RR-R SP preset (the R1M has its own arm, below). Corner chamfer (0.2), depth factors (1.35 braced, 1.25 single-sided), brace heights and the single post are estimates; no dimension is published or measured.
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

## Yamaha YZF-R1M (2015): swingarm, frame legs and engine height

Looked up 2026-12-23.

- References: [2015 YZF-R1M, left side, 2015x1343](https://www.totalmotorcycle.com/motorcycles/2015/2015-Yamaha-YZF-R1M3.jpg); [2015 YZF-R1, right side without fairing, 1600x1067](https://www.cycleworld.com/sport-rider/sportbikes/image-gallery-inside-2015-yamaha-yzf-r1) (standard R1, assumed to share the frame and arm); [loose R1 2015-2025 swingarm with its chain, 1200x1200](https://i.ebayimg.com/images/g/L2oAAeSwYIJo7-OL/s-l1200.jpg) (eBay listing, part B3L-22110-00). The photos are not in the repository.
- Scale: the published 1405 mm wheelbase between the two axle centres of the left photo, 1.064 mm per pixel. Points were read by eye; expect a few millimetres of error, more where lens perspective matters.
- Read off the left photo: pivot 573 mm ahead of and 101 mm above the rear axle; arm crest about 137 mm above and 260 mm behind the pivot; upper chain run about 27 mm above the pivot at 212 mm behind it. Off the right photo: frame leg about 95-100 mm wide at the pivot, ending 107-149 mm below it.
- Supported by the photos: the chain runs inside the frame leg, over a slider on the lower beam, through an opening in the left arm and along the inside of its rear; the rear of each arm is one solid body with one small window.
- Model: `double_sided_window`, `BikeSwingarm.TRACE` and `RearSuspension.LEG`. `engine_rise_mm` 127, `pivot_rise_mm` -27 and `pivot_back_mm` 10 are fitted to the photo's pivot and chain line; they are not published figures. `tank_back_mm` 5 only keeps the tank off the steering head and its own rubbers (clear from 3 to 6 mm); it is not measured either. The front brake lines along the right spar follow its inner wall, 10 mm further in since the engine got narrower; their route is still an estimate.
- Estimates: every width across the bike (wall thickness, leg thickness, gap to the chain, bridge), and the arm's lower front edge, hidden behind the rearset. No top or rear view with a scale was found, and RevZilla's parts diagrams refused access (HTTP 403).
- Gaps: the shafts are stacked as on the real engine since 2026-12-23 (engine_block_references.md); the lower crankcase is still too shallow. The leg's front edge stands back from the photo's to clear the crankcase.
- Main spar (`deltabox_r1`, 2026-12-23): both edges, the front plate and the front engine bolt were read off the right photo, which shows the frame bare, and turned 2.4 degrees to undo the paddock stand. Cross-check between the two photos: pivot to rear axle 572 and 573 mm; pivot to the upper rear frame bolt 120 and 115 mm. The front engine bolt is 419 mm ahead of and 102 mm above the pivot.
- Spar gaps: the pressed recess in the front plate is not modelled. The spar ahead of the fork is hidden in both photos, so its end at the head tube is an estimate, as are its widths. The front engine mount is described in the next section.
- Check: `tools/diagnostics/overlay_r1m_photo.gd` lays the model over either photo (`left` or `bare`); `tests/unit/drivetrain/rear_suspension_test.gd` tests that the chain's full section clears the arm, slider, leg, bridge, brace and rearset bosses.

## Yamaha YZF-R1M (2015): engine, seat and tank mounts

Looked up 2026-12-23. Same two photos and scales as the section above (left photo 1.064 mm per pixel, right photo 1.301 mm per pixel, turned 2.39 degrees). Built by `scripts/model/bike/parts/frame_r1m.gd`.

| Point, mm ahead / above the swingarm pivot | Right photo | Left photo | Built |
|---|---|---|---|
| Front engine bolt | 420.8 / 102.2 | 389.5 / 102.5 | 420.8 / 102.2 on both sides |
| Upper rear engine bolt, black cap in the leg | 0.5 / 116.7 | -0.8 / 117.9 | 0 / 117 |
| Lower rear engine bolt, at the leg's front toe | 39.4 / -102.3 | 39.8 / -101.6 | 39.6 / -102 |
| Seat rail bolt | 16.9 / 258.7 | hidden | 16.9 / 258.7 |
| Lower seat stay bolt | -47.7 / 202.8 | hidden | -47.7 / 202.8 |
| Tank's rubber bush on the spar | 153.8 / 322.8 | hidden | 153.8 / 322.8 |

- Supported by the photos: the bolts' places in side view, the round lug at the end of the front plate, the cap over the upper bolt and the toe of the leg reaching ahead to the lower bolt.
- Conflict: the left photo puts the front bolt 31 mm further back. Whether the two sides really differ is not settled, so both use the right photo, which shows the frame bare.
- Estimates: everything across the bike, bolt and spacer diameters, and the shape of every lug on the engine. The engine's own lugs are longer than real ones, because this model's crankcase ends 60 mm ahead of the pivot and its cylinders stand about 100 mm behind the front bolt. The seat stay's bolt and the tank bush are read off one photo only.
- Gaps: no bolt sizes, torques or bolt count were verified. RevZilla's 2015 R1M frame page refused access (HTTP 403). The real rear mounts may be through bolts with an adjusting collar; that is not modelled.
- Checks: `tests/unit/drivetrain/frame_r1m_test.gd` (bolts at the photo's points, lugs joined to the castings, nothing cut, chain clear), `tools/diagnostics/overlay_r1m_photo.gd`, `tools/diagnostics/render_r1m_frame.gd`, `tools/diagnostics/frame_mounts_in_game.gd` (the same mounts in the full game).

## Honda CBR250RR MC51 (2017, 2020, 2023 SP QS) — chassis pass 2026-12-24

References, opened full size:

- Honda 2017 CBR250RR press kit, pp. 7-8: [201704_CBR250RR.pdf](https://www.honda.co.jp/factbook/motor/CBR250RR/201704/201704_CBR250RR.pdf). Page 7 has the 1390 mm wheelbase and 790 mm seat; page 8 states the steel tube truss frame, the aluminium GDC (gravity die-cast) swingarm with the right-hand arm shaped like へ to clear the exhaust, and the Pro-Link rear suspension. The embedded frame/swingarm CG is saved at `docs/reference_images/frame/honda_cbr250rr/factbook_p08_img0.jpeg` (1417×992); pages 7-10 are also saved at 200 dpi. The motorival copy is `cbr250rr_frame_swingarm_motorival.jpg` (800×600, same CG).
- 2020 model sheet: [CBR250RR_sp_spec.pdf](https://www.honda.co.jp/content/dam/site/www/CBR250RR/cq_img/pdf/CBR250RR_sp_spec.pdf) (this file is dated 2025-02, type 8BK-MC51): 1390 mm wheelbase, 24°30′ rake, 92 mm trail, 790 mm seat, final drive 2.781/3.000.
- 2023 CBR250RR release: [2230113-cbr250rr_link.pdf](https://global.honda/content/dam/site/global-jp/news-new/cq_img/2023-new/01/2230113-cbr250rr_link.pdf), saved as `docs/cbr250rr_references/2023_cbr250rr_release.pdf`: 1390 mm wheelbase, final drive 2.781/3.000.
- Used MC51 swingarm listing, [Webike 2031902311](https://www.webike.sg/products/2031902311.html): pivot width 230 mm, pivot Ø15 mm, pivot centre to axle centre 595 mm, axle inner width 220 mm. The page is now 404; the figures are from the indexed listing.
- Drive chain: Honda OEM 40540-MGS-D31, standard 112 links, 520 pitch; the 112-link figure is repeated by aftermarket CBR250RR MC51 listings (see `docs/chain_sprocket_references.md`).

Modelled changes:

| Item | Before | Now | Basis |
|---|---|---|---|
| Swingarm pivot to rear axle | 522 mm | 595 mm | pivot back 7.2 mm added to the engine-derived pivot; 112 links instead of 102; derived to match the 595 mm arm |
| Chain | 102 links | 112 links | Honda 40540-MGS-D31 standard 112L; 520 pitch |
| Wheelbase | 1390 mm | 1390 mm (2017/2020); SP preset still 1385 mm | 2017 press kit; the 2023 release says 1390, but the SP number also touches the preset's drivetrain so it was left for a separate decision |
| Head to pivot | 758 mm | 700 mm (2017/2020), 696 mm (SP QS) | model, from the 112-link axle position and pivot shift |
| Frame | shared `truss` with CBR150R | CBR250RR `truss_cbr250rr` | more steel-tube triangulation and a tail brace; the cast pivot/front hanger areas remain the generic frame version; traced from the official 3/4 CG |
| Subframe | generic seat rails | CBR250RR tail triangulation + lower stay | official 3/4 CG only; no side view with a scale |
| Swingarm | symmetric twin cast arms, black | asymmetric aluminium gull arm: right arm gull-shaped, left arm straight | press kit p. 8 and the official CG; section and gull depth are estimates |
| Engine mounts | generic front hanger and mount bolt | retained as before: same engine-envelope mount points and front hanger plate | mount positions are not dimensioned; the press-kit rubber-mounted hanger tubes are not distinguished |

Checks:

- `tests/unit/drivetrain/cbr250rr_chassis_test.gd`: 34 checks. The three MC51 presets use `truss_cbr250rr` + `gull`, a 112-link chain, the 7.2 mm pivot shift, a 595 mm pivot-to-axle arm, a 1390/1385/1390 mm wheelbase as preset, both blades, the right-hand gull rise, aluminium arm material and the `SubframeBrace` tail nodes. The MC14 keeps the beam frame and twin arms.
- `tests/unit/drivetrain/cbr250rr_master_test.gd`: 40 checks; `cockpit_test.gd`, `brake_visual_test.gd`, `preset_validation_test.gd`, `panel_display_test.gd` and `front_suspension_test.gd` (1069 checks, 22 bikes) pass. The CBR250RR rows of `clip_test.gd` have 0 clipped pairs; the overall 22-preset run has an unrelated Aprilia exhaust contact.
- Diagnostics: `tools/diagnostics/probe_cbr_chassis.gd` prints the arm/pivot/chain figures; `tools/diagnostics/render_cbr250rr_chassis.gd` saves a bare right/front three-quarter frame/swingarm view at `tools/diagnostics/out/cbr250rr_chassis_34_right.png`. The 3/4 view is compared with `factbook_p08_img0.jpeg`; the side frame and both swingarm sides are rendered for the gull/straight arm check. The head-tube side/front/top views are the existing `overlay_reference.gd` outputs. The saved check images (3/4 chassis, frame side, gull arm both sides, and the before frame/swingarm for comparison) are in `docs/reference_images/frame/honda_cbr250rr/checks/`.
- Not fixed tests outside this pass: `frame_types_test.gd` still has existing failures on the Aprilia preset and on the H2R with `deltabox_r1`; `clip_test.gd` has an existing Aprilia exhaust contact. The CBR250RR rows are clean. Those failures are not taken as CBR geometry proof.

Gaps:

- The official CG is a three-quarter view, not an orthographic side/top/rear drawing; there is no scale side view of the bare MC51 frame. Frame tube diameters/wall thickness, the exact cast-plate outline, the tail triangulation and the gull-arm section are estimates, not measured OEM dimensions. A side-view overlay was not possible; the check is a 3/4 comparison plus known wheelbase/pivot/swingarm dimensions.
- The 595 mm and 112-link figures fit each other in the model only with the 7.2 mm pivot shift; that shift is derived, not a Honda-published frame dimension.
- The 2023 SP QS preset still has 1385 mm wheelbase and 14/41 (2.928) final drive, while the 2023 Honda release says 1390 mm and 2.781/3.000. That is a chassis/drivetrain-number discrepancy outside this 3D geometry pass; leave it for the owner's decision.
- The upper engine hanger tube mounts and rubber grommets visible in the press-kit CG are stylised, not measured; the real front hanger plate bolt positions and the frame's engine-bolt hardware are unbuilt.
- The gull arm is one casting with a left/right asymmetry; the model sweeps two arms with a side-specific bow and does not reproduce the open truss web, ribs or the axle adjuster slots in the casting.
- No transparent check of frame-to-engine/airbox clearance has been recorded for this pass; the clip scan covers whole-bike intersections.

Sources beyond the model's earlier `truss` entry: press kit pages 7, 8; 2023 release; used swingarm listing; chain listings. The earlier truss entry remains for CBR150R and is unchanged.

## Yamaha YZF-R1M: tank and handlebars (2026-12-24)

Code: `FuelTankModel.R1M` and `fit_r1m()`, `BikeCockpit.R1M_BAR_END_X` and `R1M_LEVER`.

| Source | Used for | Scale |
|---|---|---|
| Yamaha's 2015 YZF-R1 specification sheet (`mcn_2015_EUR_TECHN-SPECS_03112014.jpg`) | overall width 690 mm | published |
| 2020 R1M from above (`dm_2020_r1m_05-4318.jpg`) | tank and airbox cover outline, filler cap, bars, levers | 1.353 mm per pixel: 510 pixels over the bar ends taken as the 690 mm |
| 2015 R1M, left side (same photo as the frame) | top and lower edge of tank and cover | 1.064 mm per pixel from the 1405 mm wheelbase |

| Size, mm | Photo or published | Before | Now |
|---|---|---|---|
| Widest point of tank and cover | 454 | 290 | 454 |
| Over the bar ends | 690 | 763 | 690 |
| Over the lever tips | about 695 | 860 | 702 |
| Filler cap | 114 | 90 | 114 |

- Assumption: the 690 mm is over the bar ends without the mirrors; the 2020 bike's tank has the 2015 outline.
- Tank and airbox cover are one shell in one colour. The joint, the vents, the badges, the wings beside the forks and the black side covers under the tank are not modelled.
- ESTIMATES: how round the shell is between its outline and its top; everything under it.
