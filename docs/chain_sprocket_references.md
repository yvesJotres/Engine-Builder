# Chain, sprocket and belt references

Checked 2026-12-22. No ISO 606 text and no OEM manual could be opened, so every figure here is secondary.

## Chain sizes (mm)

| Size | Pitch | Roller dia | Inner width | Pin dia | Plate height | Plate thickness |
|---|---|---|---|---|---|---|
| 428 | 12.70 | 8.51 | 7.75 | 4.45 | 11.8 | 1.6 |
| 520 | 15.875 | 10.16 | 6.35 | 5.08 | 15.0 | 2.0 |
| 525 | 15.875 | 10.16 | 7.95 | 5.08 | 15.0 | 2.0 |
| 530 | 15.875 | 10.16 | 9.53 | 5.08 | 15.0 | 2.0 |

- [Go-kart USA chain size chart](https://gokartsusa.biz/pages/chain-size-chart), [Gearing Commander](https://gearingcommander.com/gc_techinf.htm), [JT chain spec sheet 2025](https://www.jtsprockets.com/fileadmin/files/JT%20Drive%20Chain%20Spec%20Sheet%202025.pdf), [US Tsubaki table](https://catalog.ustsubaki.com/view/303480282/112/) (08B, 428 equivalent).
- Sprocket pitch radius P / 2 sin(180/N) and tip diameter P (0.6 + cot(180/N)) are the usual roller-chain formulas; the standard text was not read.

## Per-preset gearing

| Preset | Size | Teeth | Links | Source and confidence |
|---|---|---|---|---|
| YZF-R6 | 525 | 16/45 | 114 | [JT catalogue](https://www.jtsprockets.com/catalogue/model/s3332), opened |
| YZF-R1M | 525 | 16/41 | 114 | [JT R1 2015-2021](https://www.jtsprockets.com/catalogue/model/s3487), opened; R1M not listed separately |
| MT-07 | 525 | 16/43 | 108 | [JT 2024 MT-07](https://www.jtsprockets.com/catalogue/model/s3369/), opened |
| ZX-25R, SE | 520 | 14/48 | 114 | Search summaries only; 114 carried over from the ZX-4RR |
| CBR250RR (all MC51), 2020, SP QS | 520 | 14/41 | **112** | [Honda OEM chain 40540-MGS-D31, standard 112L](https://thai.webike.net/en/sd/th0531104); [112-link CBR250RR MC51 listings](https://store.shopping.yahoo.co.jp/kurrku1/520srx2-crnp-112-5.html); [SUNSTAR fitment CBR250RR 17-20 OEM 112](https://webike.eu.com/product/motorcycle-chain-520-size-gold-24624898). Changed from 102 on 2026-12-24. The 2022 facelift is reported as 14/42 and the 2023 Honda release gives 3.000 final drive; the SP QS preset still uses 14/41/2.928, not changed in this 3D chassis pass |
| CBR150R, K45R | 428 | 15/45 | 120 | [Satu Piston](https://www.satupiston.com/2022/06/ukuran-gear-standar-cbr150r-facelift.html) search summary for teeth; links conflict (120/132), 120 keeps a plausible swingarm |
| Ninja 150RR | 520 | 14/39 | unchanged (102) | [Motor Nation](https://www.motornation.id/bongkar-tuntas-ukuran-gear-belakang-ninja-rr-original-menguak-rahasia-performa-legendaris-dari-pabrikan/) search summary; it says 428, Otomotifnet says 520 |
| Ninja 300 | 520 (default, not checked) | 14/42 | unchanged (102, not checked) | SOURCED teeth and ratios: [moto-data 2015](https://moto-data.net/kawasaki/ninja-300-2015/m:amp) and [motorcyclespecs 2016-17](https://www.motorcyclespecs.co.za/model/kawasaki/kawasaki_ninja_300_16.htm), both opened. Primary 71/23, gears 38/14, 34/19, 31/22, 29/25, 27/27, 25/28. Changed 2026-12-28 from estimates: primary 1.857, final 2.8 |
| CBR1000RR-R SP | 525 | 16/40 | 118 | JT search summary, page not opened |
| Ninja H2R | 525 | 18/42 | 116 | Kawasaki part listings and kits, pages not opened |
| Panigale V4 | 525 | 16/41 | unchanged (102) | Aftermarket and spec-site listings (search summaries). Final drive changed 2.206 to 2.563 on 2026-12-22; listed link counts conflict (110/114) |
| Sportster 883 | unchanged (chain) | estimated | unchanged | [Harley 2017 Iron 883 sheet](https://my2017.h-dmediakit.com/assets/documents/my17-bikes/specs/Iron-883.pdf) (search summary): 29/68 belt, 137T, 14 mm pitch. Final drive changed 2.6 to 2.345 (68/29) on 2026-12-22. Switching the model to belt makes the pulley cut into the crankcase cover, so it still draws a chain |

Tooth counts are used only when within 3% of the preset's `final_drive`; otherwise the model estimates them.

## Gaps

- Not sourced, gearing left estimated: CBR250RR MC14, RD350, V3R 900, custom preset.
- TRX520 is a shaft-drive ATV; the model still draws a chain.
- Plate waist shape, pin length, sprocket tooth width and flank profile, lightening holes and carrier are not dimensioned by any source.
- Belt pulleys are plain discs with no teeth.

## Mounting and drive audit (2026-12-23)

Rules applied: no floating part, no motion without a source, geometry checked against a photo.

**Drive source.** Engine, gearbox, countershaft, front sprocket, chain, rear sprocket, rear wheel. The rear side of that chain now
takes its speed from the rear wheel (`EngineSim.rear_wheel_rpm`), so wheelspin and a locked wheel show; the front wheel follows the road.

**Mounts.** Front sprocket: on the countershaft (lengthened 10 mm past its old end) with a lock washer and one nut. Rear sprocket:
carrier hub to the rim hub, six carrier arms, six studs and six nuts.

**Photo overlay.** `tmp/chassis/ref/cbr_fitted.png` (supplied CBR1000RR-R photo, source page not recorded), matched on rear axle
(1276,740) and swingarm pivot (258,580) with `tools/diagnostics/overlay_reference.py`. Render: `.omc/renders/chain_sprocket_overlay_cbr1000.png`.
- Rear chain circle and six nut positions line up with the photo. Nut circle = 0.82 of the pitch radius, read from this photo.
- The model's chain runs do not follow the photo's towards the front. The photo is in perspective and the pivot point is judged by
  eye, so this does not show which is wrong. Countershaft and pivot placement: not verified.
- The photo's sprocket ring has slots; the model's has round holes. Not changed.

**Sizes not verified.** Rear nut: M10, 14 mm across flats, from a search snippet of an aftermarket Yamaha R6 listing, applied to every
bike; 8 mm height assumed. Front nut and washer: sized from the model's shaft, no source. Real small bikes may hold the front
sprocket with a two-bolt plate instead: not checked. No front sprocket cover and no cush-drive rubbers are modelled.

## Countershaft to swingarm pivot (2026-12-23)

**Photo.** "Running without front sprocket cover." thread photo, r6-forum.com (1627x1080, found by image search; exact page link and
model year not recorded). Left side, sprocket cover off, close to side-on. Annotated: `.omc/renders/front_sprocket_pivot_r6.png`.

**Scale.** Chain pitch 15.875 mm over four pins. The circle through the wrapped pins gives a 41.7 mm radius against 40.7 mm for
16 teeth.

| Countershaft to pivot | Photo | Model (R6 preset) |
|---|---|---|
| Pivot behind | about 79 mm | 63 mm |
| Pivot above | about 11 mm | 15 mm |
| Straight distance | about 80 mm | 65 mm |

The model's pivot comes from the engine envelope (`chassis.gd` `build_chassis`: `pivot.z = upper.z`), not from the countershaft.
MT-07, CBR1000RR-R, H2R also draw about 64 mm and Panigale V4 88 mm; none of those four was checked against a photo.
Limits: one photo, one bike. The height depends on the photo being level. Not changed.
