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
