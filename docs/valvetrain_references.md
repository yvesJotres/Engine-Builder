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
| Honda TRX520 | [Honda Foreman specifications](https://hondanews.com/en-US/powersports/releases/release-4a62399486fac040cc2639ce590b87d8-2025-honda-foreman-4x4-specifications) | "OHV pushrod & rocker arm; 2 valves/cylinder" |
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

- Harley 883 rocker ratio, cam positions, gear teeth and valve sizes: not found. The model uses 1.5, and 24/48 teeth for the 2:1 drive.
- The TRX520's cam arrangement is not sourced; it reuses the Harley-style cam row. Its real engine sits lengthways.
- `valves_per_cylinder` stays 4 for both, because friction and the valvetrain sound read it. Only the drawing shows two valves, each with
  the total area of the pair it replaces.
- R1M lever lengths, cam size and valve angles: not found; it borrows the CBR1000RR-R estimates.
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
