# Valvetrain references

What the drawn valve gear is based on (`scripts/model/engine/valvetrain_parts.gd`, `valvetrain_hardware.gd`, `engine_model.gd`).
Checked 2026-12-22. Photographs give shape and proportion only. None of them gives a dimension, so every absolute size is an ESTIMATE
unless `VALVETRAIN_HARDWARE` says otherwise. Valve lift and timing still come from the presets.

## Sources

| Type | Source | Used for |
|---|---|---|
| Finger follower | [Bennetts, What is a finger follower](https://www.bennetts.co.uk/bikesocial/news-and-views/features/bikes/what-is-a-finger-follower), and [the same kind of cutaway on LinkedIn](https://www.linkedin.com/posts/b-madhusudana_fingerrockerarm-enginetechnology-valvetraininnovation-activity-7306004012015702017-JL86). The engine looks like a Kawasaki ZX-10R; the pages do not confirm it. | Valve, spring, guide and retainer proportions; finger shape |
| Desmodromic | [Dirt Bike Magazine, Desmo450 section](https://dirtbikemagazine.com/desmo-4-dummies-all-about-ducatis-desmodromic-valve-system/) | Opener above the stem tip, closing lever forked under a collar, no coil spring. It is the Desmo450, not the Panigale V4. |
| Harley gearcase | [Hammer Performance, cam alignment photo](https://www.hammerperf.com/images/camalignment.jpg) | Four single-lobe cams in a row on the right, crank pinion driving one large gear, equal gears meshing along the row |
| Harley layout | [Wikipedia, Evolution engine](https://en.wikipedia.org/wiki/Harley-Davidson_Evolution_engine) and rocker box parts diagrams (search thumbnails only) | Four gear-driven cams, pushrods; rocker arms across the head |
| Harley 883 valves | [W&W Cycles, Manley valves for Evolution Sportster 883 1986-2003](https://www.wwag.com/en/manley-severe-duty-valves-for-evolution-sportster-883-1986-2003) ; [Hammer Performance, XL heads](https://hammerperf.com/ttxlheads.shtml), checked 2026-12-28 | SOURCED: 40.2 mm intake, 34.2 mm exhaust, one of each per cylinder. Hammer lists 1.585 / 1.350 in for every 883 head, 1986 to "07-Present" |
| Harley 883 stock cams | [Andrews catalogue p. 21](https://rssd.cld.bz/Andrews-Products-Catalogue/21), checked 2026-12-28 | SOURCED, stock "W" grind, 1991-up, timing at .053 in lift: intake opens 10 BTDC, closes 28 ABDC (218 deg, 256 at .020 in, centre 99, max lift .474 in, .122 in at TDC); exhaust opens 38 BBDC, closes 16 ATDC (234, 272 at .020, centre 101, .474 in, .138 in at TDC). The row names no model. NOT IN THE PRESET: in the sim about a third of the idle charges misfire (42 % burnt gas left over from the 71 deg overlap; none misfire with the same lobes and no overlap), and the 3.6 kg flywheel, an ESTIMATE with no source found, lets the engine stall on them |
| Harley 883 intake | [Hammer Performance, XL throttle bodies](https://hammerperf.com/ttxlthrottlebody.shtml), checked 2026-12-28 | SOURCED for the stock fuel-injected XL: 45 mm throttle plate, then a 41 mm neck, manifold inlet and manifold outlets. Not found: runner length (the preset's 292 mm is an ESTIMATE). In the preset: 45 mm throttle, 41 mm runner bore |
| Honda TRX520 | [Honda Foreman specifications](https://hondanews.com/en-US/powersports/releases/release-4a62399486fac040cc2639ce590b87d8-2025-honda-foreman-4x4-specifications) | "OHV pushrod & rocker arm; 2 valves/cylinder" |
| Kawasaki Ninja 300 | Kawasaki launch text on [Ultimate Motorcycling](https://ultimatemotorcycling.com/2012/09/13/2013-kawasaki-ninja-300-preview/) and [Total Motorcycle](https://www.totalmotorcycle.com/motorcycles/2013models/2013-Kawasaki-Ninja300), checked 2026-12-28 | SOURCED: intake valve 23.6 mm (was an estimate of 27). ESTIMATE, no source found: exhaust valve 24 mm, which is larger than the intake and so suspect; lift; cam timing |
| Yamaha R1M | [Yamaha YZF-R1M features](https://yamahamotorsports.com/models/24-yzf-r1m/features) | "Compact rocker-arm valve actuation" |

## Proportions read from the finger-follower cutaways

Relative to the valve head diameter d: valve length about 2.4 d, stem 0.12-0.14 d, tulip blending into the stem about 0.55 d above the
face, spring outside diameter about 0.68 d with wire about 0.06 d, spring seat about 55% of the way up the valve, guide reaching up inside
the spring. The model keeps its existing head height, so the match is approximate.

## Drawn per layout

- Bucket: a hollow cup over the retainer and spring. Neighbouring buckets keep clear of each other.
- Finger: forged lever on its own pin, pressing a stem tip that stands 2.5 mm proud of the retainer.
- Desmo: tracking law and tested rods unchanged; bodies added round them.
- Pushrod, one cylinder per bank (Harley 883, TRX520): cams in the case on the rider's right, one intake and one exhaust valve per
  cylinder, transverse rockers. Other pushrod engines keep the older fore-and-aft arrangement.

## Gaps

- Harley 883 rocker ratio, cam positions, gear teeth, valve spacing and angle, intake runner length: not found. The model uses 1.5, and 24/48 teeth for the 2:1 drive.
- The TRX520's cam arrangement is not sourced; it reuses the Harley-style cam row. Its real engine sits lengthways.
- The drawing limits a valve head to 44 % of the bore so the pair cannot touch, so the 883's 40.2 and 34.2 mm heads are drawn at
  33.5 mm. The gas flow uses the real sizes. Drawing them full size needs the real valve spacing and angle.
- The TRX520 has 2 valves per cylinder (Honda), but `valves_per_cylinder` stays 4 until its head sizes are found: one valve at the
  default 20 mm would be wrong. Its drawing shows two valves, each with the total area of the pair it replaces.
- R1M lever lengths and cam size: not found, ESTIMATES. Its valve angles are read off a photo, see its own section below.
- Follower type not confirmed for ZX-25R, CBR150R, MC22, MC14, V3R900 and the W16. They stay drawn as buckets.
- The M276 probably has roller fingers with hydraulic lash adjusters (secondary sources only). It stays drawn as buckets.
- The finger eye is smaller than in the photographs, because the estimated pivot sits close to the cam nose.

## Desmo rocker-to-rocker knock (sound only, 2026-12-23)
- `desmo_play_mm` (V4 preset: 0.28) is opener + closer clearance, taken from a Panigale 1199 forum post
  (https://www.ducatisportingclub.com/showthread.php?t=380261: intake 0.10-0.15 + 0.13-0.18, exhaust 0.15-0.20 + 0.08-0.13 mm).
  Not an OEM figure and not the V4's; other desmo pages give less (http://ducatimeccanica.com/desmo_valves.html).
- Model: at each acceleration reversal above checking lift the valve crosses that play in free flight (gas load, oil, friction left out),
  about 2 m/s at 11000 rpm against 5.9 m/s at seating. Not compared with a recording.
- Seen on the way: the cam model's fitted seat ramps have their own acceleration reversals near the seat.

## Yamaha YZF-R1 / R1M 2015 (RN32), added 2026-12-27
| Source | What it shows | Status |
|---|---|---|
| Yamaha valve diagram 2CR1300-P040 (fowlersparts.co.uk listing) | one rocker shaft per side with a locating bolt, finger rockers on it, tappet pad, single spring, a cup round each spring | SOURCED: parts and arrangement |
| Cycle World 2015 R1 gallery pictures 13 and 14 (Yamaha photos) | thick camshafts, spring cups in section | SOURCED: form only |
| Camshaft and chain diagram (motorcyclespareparts.eu CE_34690_1) | two sprockets, one chain, curved tensioner blade, guide, tensioner | SOURCED for layout; model guides are still straight bars |

Picture 14 shows both rocker shafts forward of their valve, so the intake pivot is inboard. The curved guide shape, camshaft diameter
(19 mm, the most the stick coils leave room for), shaft, cup and pad sizes: ESTIMATE. The cup's holes are not drawn. Lever lengths, cam base, valve angles, cam timing and lift: not sourced, unchanged.

Valve angles: 11.5 deg intake, 14 deg exhaust, PHOTO-DERIVED from picture 16, the straight-on section (13.5 deg each side, read from the
angled picture 14, before). Head 90 mm to the camshafts and spring cups 61 mm above the gasket face, also from picture 16. Lever arms
20 mm to the cam and 24 mm to the valve: ESTIMATE fitted to that section. The head itself: `engine_block_references.md`, "R1M cylinder head".
