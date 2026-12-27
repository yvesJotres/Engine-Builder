# Motorcycle brake references

Research for rebuilding brake hardware in the 3D models. Only values that a source states are listed. Every entry gives its source and the model or years it applies to. Gaps are listed at the end and were not filled with estimates.

Research date: 2026-12-23.

## 1. CBR250RR service manual (local file)

Source: `docs/manuals/cbr250rr_extracted` (text of `Honda-CBR250RR-Service-Manual-EN.pdf`, 471 pages, fax-scanned). Page numbers below are PDF page numbers from `pages/pNNNN.txt`; the printed section page is noted where it differs.

**Model caveat:** this manual is the CBR250R/RR service manual, not identified by variant or model year. Its rear brake is a **drum** (section 14), which does not match the 2017-18 CBR250RR found online (single 240 mm rear disc, see section 3). Use the manual's values only for the bike it covers, and check its year before applying them to another CBR250RR.

| Item | Value | Source (file, page) | Notes |
| --- | --- | --- | --- |
| Front disc thickness, standard | 3.8-4.2 mm | `pages/p0245.txt` (printed 15-1) | Service standard table |
| Front disc thickness, service limit | 3.5 mm | `pages/p0245.txt`, `pages/p0250.txt` (15-6) | |
| Front disc thickness, standard (maintenance table) | 4.0 mm | `pages/p0045.txt` | Maintenance table lists "Standard thickness: 4.0mm, Service limit: 3.5mm" |
| Front disc deflection limit (runout) | 0.3 mm | `pages/p0245.txt`, `pages/p0250.txt` | Replace if above |
| Front disc count | Two discs, one each side of hub; six socket bolts each | `pages/p0201.txt`-`pages/p0204.txt` (13-12 to 13-15) | Manual describes a left and right disc with a shim on each hub. Read as text, the layout is not clear; verify with the drawing |
| Front disc bolt torque | 3.7-4.3 kg-m | `pages/p0203.txt`, `pages/p0204.txt` (13-14, 13-15); also `pages/p0191.txt` table "Brake disk bolt 3.7-4.3" | |
| Front disc surface | Keep free of oil and grease | `pages/p0202.txt` | Wipe disc before assembly |
| Front caliper bracket bolt torque | 2.4-3.0 kg-m | `pages/p0249.txt`, `pages/p0255.txt` | |
| Front caliper bracket to disc clearance | at least 0.7 mm on both sides of disc | `pages/p0205.txt` (13-16) | Checked with 0.7 mm gauge |
| Hanger pin torque | 1.5-2.0 kg-m | `pages/p0249.txt`, `pages/p0255.txt` | |
| Hanger pin plug torque | 0.1-0.2 kg-m | `pages/p0249.txt`, `pages/p0255.txt` | |
| Caliper piston outer diameter, standard | 26.918-26.968 mm | `pages/p0245.txt` | Service limit 26.91 mm; replace at or below limit (`pages/p0254.txt`: "26.91 mm -> Replace") |
| Caliper cylinder inner diameter, standard | 27.000-27.050 mm | `pages/p0245.txt` | Service limit 27.06 mm (`pages/p0254.txt`: "27.06mm -> Replace") |
| Caliper piston count | Not stated as a number | `pages/p0253.txt`, `pages/p0254.txt` | Manual says "Attach pistons" and "Face the open side of the piston" in plural, but the text does not state a count. See gaps |
| Master cylinder bore (ID), standard | 14.000-14.043 mm | `pages/p0245.txt` | Service limit 14.055 mm (`pages/p0251.txt`) |
| Master piston outer diameter, standard | 13.957-13.984 mm | `pages/p0245.txt` | Service limit 13.945 mm (`pages/p0251.txt`) |
| Master cylinder holder bolt | 1.0-1.4 kg-m, upper bolt tightened first | `pages/p0199.txt`, `pages/p0252.txt` | Holder "UP" mark faces up; aligns with punched mark on handle |
| Brake hose joint bolt | 2.5-3.5 kg-m, two new sealing washers | `pages/p0252.txt`, `pages/p0255.txt` | |
| Brake hose tightening bolt (second value in table) | 3.0-4.0 kg-m | `pages/p0245.txt` | Table lists both hose bolts; which one is which is unclear in the scan |
| Bleeder valve torque | 0.4-0.7 kg-m | `pages/p0245.txt`, `pages/p0248.txt` | |
| Brake fluid | DOT 3 or DOT 4 (manual says "Use DOT3 or DOT4") | `pages/p0247.txt`, `pages/p0045.txt`, `pages/p0049.txt` | |
| Brake hose replacement interval | Every four years | `pages/p0045.txt` | |
| Front pad wear, standard thickness and limit | Not in the text | `pages/p0049.txt` | Text says to replace pads when worn to the limit mark. The numeric limit is not readable in the scan |
| Master cylinder mount | Holder fixed to handle bar, master cylinder not hung by hose | `pages/p0195.txt` | |
| Caliper removal | Two bracket bolts, caliper bracket removed from fork, pads and springs removed | `pages/p0253.txt` | |
| Caliper and pads | Piston removed by low-pressure air at hose hole, boot and seal replaced | `pages/p0253.txt` | |
| Disc (front) removal | Front axle must be removed before disc can come off | `pages/p0201.txt`, `pages/p0202.txt` | |

Rear brake (drum, CBR250R/RR manual, section 14):

| Item | Value | Source | Notes |
| --- | --- | --- | --- |
| Rear brake drum inner diameter, standard | 140 mm | `pages/p0221.txt` (14-0) | Service limit 141 mm (`pages/p0221.txt`, `pages/p0227.txt`: "141mm -> Replace") |
| Rear brake lining thickness, standard | 4.0 mm | `pages/p0221.txt` | Service limit 2.0 mm (`pages/p0227.txt`) |
| Rear brake panel bolt | 8.0-10.0 kg-m | `pages/p0227.txt` | |
| Rear brake pedal | Pedal to right step pivot, circlip retained, pivot nut 2.5-3.0 kg-m | `pages/p0230.txt` | |

Free play (maintenance table, text partly garbled):

| Item | Value | Source |
| --- | --- | --- |
| Front brake lever free play at lever end | 20-30 mm (as scanned) | `pages/p0045.txt` |
| Rear brake pedal free play | 20-30 mm | `pages/p0045.txt`, `pages/p0048.txt` |

ABS: the manual has no ABS text. None of the pages mention an ABS sensor, air gap, or ABS unit (`grep` across `pages/` returned no hits for "ABS" or "wheel speed sensor").

## 2. Per-bike values from online sources

Sources are `moto-data.net` pages (fetched) unless noted. Values were quoted from those pages.

| Bike | Front | Rear | ABS (per source) | Source | Applies to |
| --- | --- | --- | --- | --- | --- |
| Kawasaki ZX-25R (SE) | "Single 310 mm semi-floating disc, 4 piston caliper" | "Single 220 mm disc, 1 piston caliper" | "Standard" | https://www.moto-data.net/kawasaki/zx-25r-ninja-se-2022/m:amp | ZX-25R / ZX-25R SE, 2022 listing |
| Kawasaki ZX-25R (SE) front, second source | 310 mm, 4-piston radial | 220 mm | - | Search results: https://www.totalmotorcycle.com/motorcycles/2026/2026-kawasaki-ninja-zx25r-se/ (not fetched) | 2026 SE listing; not read in full |
| Kawasaki Ninja 300 | "Single 290 mm petal disc"; "Single balanced actuation dual-piston" | "Single 220 mm petal disc"; "Caliper: Dual-piston" | Not stated; wet weight "172 kg ... ABS 174 kg" | https://www.moto-data.net/kawasaki/ninja-300-2014/m:amp | Ninja 300, 2014 page (year of listing) |
| Honda CBR1000RR-R SP | "2x 330mm discs w/ radially mounted 4-piston Brembo Stylema calipers" | "Single 220mm disc w/ 2-piston Brembo caliper" | "Standard" | https://www.moto-data.net/honda/cbr1000rr-r-fireblade-sp-2020/m:amp | CBR1000RR-R SP, 2020 page |
| Honda CBR1000RR-R SP, front second source | 2x 330 mm, ABS on front | - | ABS on front | Search result: https://motorcycles.honda.com.au/models/onroad/supersport/cbr1000rr-r-sp/specifications (site returned HTTP 403 when fetched) | Honda Australia spec page, not read |
| Yamaha YZF-R6 | "2x 320mm discs 4 piston calipers" | "Single 220mm disc 1 piston caliper" | Not stated on moto-data page | https://www.moto-data.net/yamaha/yzf-600-r6-2018/m:amp | YZF-R6, 2018 page |
| Yamaha YZF-R6, front (year split) | 298 mm 4-piston (1999-2004); 310 mm 4-piston radial (2005-2016); 320 mm 4-piston radial, ABS (2017-2021) | 220 mm single disc; 2-piston (1999-2002) and 1-piston (2003+, ABS 2017+) per bikeswiki; 2-piston per a 2015 Motoplanete listing | ABS 2017+ per bikeswiki | https://bikeswiki.com/Yamaha_YZF-R6 (search result; not fetched) | R6 by year. Rear caliper count conflicts between sources |
| Yamaha YZF-R6 front 320 mm | Yamaha factsheet "Hydraulic dual disc, Ø320 mm at the front" | "Hydraulic single disc, Ø 220 mm" | - | https://cdn2.yamaha-motor.eu/prod/product-assets/2019/YZF600R6/Factsheets/2019-YZF600R6_en.pdf (search snippet; PDF fetch returned binary, not readable) | 2019 R6 |
| Honda CBR250RR (2017-18) | "Single 310mm disc 2 piston caliper" | "Single 240mm disc 1 piston caliper" | No separate ABS brake spec; ABS wet weight 167.8 kg vs 164.5 kg | https://www.moto-data.net/honda/cbr-250rr-2017-2018/m:amp | CBR250RR 2017-18 (ABS variant per cyclechaos search result) |
| Honda CBR250RR front 310 mm, rear 240 mm | - | - | - | https://cyclechaos.com/wiki/Honda_CBR250RR_(2017) (search snippet, agrees) | 2017 CBR250RR |
| Honda CBR250R (non-ABS, Nissin caliper, aftermarket) | ~296 mm OD, 5.0 mm thick, 94 mm ID, six 6.5 mm holes | - | - | https://mybikebits.co.uk/products/moto-master-motorcycle-brake-discs-113245 (aftermarket listing) | Aftermarket disc fitment, 2011-2014 or 2006-2017 (sources disagree); not OEM |

Caliper and disc models: the CBR250RR 2017 and the manual's CBR250R/RR are different generations. The manual's values apply to that manual's bike, not to the 2017 CBR250RR.

## 3. Aftermarket fitment data (used only for bolt pattern, not OEM)

| Item | Value | Source | Fits |
| --- | --- | --- | --- |
| Kawasaki Ninja 300 front 290 mm EBC disc | 5 holes, 150.0 mm bolt-hole circle, 130.2 mm inner diameter, 4.5 mm thick | Search snippet: https://www.brixiamoto.com/en/ebc-motorcycle-brake-disc-md4166c-289994.html (EBC CONTOUR MD4166C, D.290) | Ninja 300 2013-2017 per listing. A second listing gives Ninja R 300 only; check the seller's table |
| Kawasaki Ninja 300 rear rotor | EBC Pro-Lite rear rotor; EBC high-tensile rear bolt set | Search snippet: https://www.jpcycles.com/product/ebc-pro-lite-rear-brake-rotor-kawasaki-ninja-250-300-versys-300-2008-2025 | Ninja 250/300, 2008-2025 |
| Kawasaki Ninja 300 rear wave rotor | Galfer DF204W | Search snippet: https://www.jpcycles.com/product/galfer-usa-wave-rotor-rear-kawasaki-ninja-2008-2017 | Ninja 300 2013-2017 (ABS included) |
| Kawasaki EX300 / Ninja 300 ABS front wave rotor | EBC fixed wave | https://www.sportbiketrackgear.com/ebc-2015-2016-kawasaki-ex300-ninja-300-abs-front-brake-wave-rotor/ | 2015-2016 EX300 ABS |
| Honda CBR1000RR-R SP Brembo SuperSport disc | "T-Drive Pistabassa 330 mm" for CBR1000RR-R 2020-2022 | Search snippet: https://www.wrs.it/en/brake-discs/339016-brembo-front-brake-disc-t-drive-pistabassa-330mm-honda-cbr-1000-rr-r-2020-2022.html | CBR1000RR-R 2020-2022; one retailer says race only |
| Yamaha YZF-R6 08-16 Brembo GP4-RX | 320 mm rotor, "108mm radial" caliper | Search snippet: https://www.sportbiketrackgear.com/brembo-yamaha-yzf-r6-08-16-320mm-rotor-108mm-radial-gp4-rx-front-caliper-kit/ | YZF-R6 2008-2016 aftermarket kit; not OEM mounting |
| Kawasaki ZX-25R Plot bolt set | M10 x 1.25 offset-collar mount for 108 mm-pitch radial calipers | Search snippet: https://bikeman.jp/en/products/plot-cbk-04afb (listing names ZX-25R) | Aftermarket bolt set; does not state the OEM caliper pitch |
| Pitch convention (general) | 108 mm common on Japanese bikes; 100 mm on most European bikes | Search snippet: https://motovationusa.com/what-size-brembo-calipers-fit-my-bike.html (Motovation/BikeHut) | General statement, not a measurement for any bike listed here |

## 4. Images

No verified image URLs of brake parts (front caliper, rear caliper, master cylinder, disc) were collected for these bikes. The searches returned product and listing pages, but the image files were not checked. The following should be fetched and checked before use:

- ZX-25R front caliper and disc, side and rear view: search Kawasaki owner-center parts diagrams (`kawasaki.com/en-us/owner-center/parts/...`) for the ZX-25R front brake page.
- CBR1000RR-R SP Stylema caliper and disc: Honda parts diagram or Brembo product page.
- Ninja 300 petal disc and caliper: Kawasaki parts diagram.
- YZF-R6 front caliper and master cylinder: Yamaha parts catalog or moto-data image.
- CBR250RR (2017) front caliper, rear caliper and master cylinder: Honda Global factbook (`global.honda/factbook/motor/CBR250RR/201704/201704_CBR250RR.pdf`) was found in search but not fetched.

## 5. Gaps

Not found in any source checked. Do not fill these with estimates.

1. **ZX-25R** front caliper bolt spacing (radial mount pitch). Not found; the Plot listing mentions 108 mm but does not confirm OEM.
2. **ZX-25R** front master cylinder bore and piston size. Not found.
3. **ZX-25R** front caliper piston diameters (bore and piston OD). Not found; moto-data gives only "4 piston".
4. **ZX-25R** rear caliper mount and rear master cylinder bore. Not found.
5. **Ninja 300** petal disc OEM bolt pattern and center bore. Only EBC wave disc data found; petal disc dimensions not found. The Galfer rear wave is not a petal disc.
6. **Ninja 300** front and rear caliper piston diameters, master cylinder bore. Not found.
7. **CBR1000RR-R SP** Stylema caliper mount pitch (mm), piston diameters, master cylinder bore. Not found. Brembo and Honda spec sheets were not reachable (Honda AU returned 403).
8. **CBR1000RR-R SP** disc inner bolt circle, bolt count and thickness (OEM). Not found; aftermarket T-drive disc only.
9. **YZF-R6** front caliper piston diameters, mount pitch, master cylinder bore (year-specific). Not found. The Yamaha factsheet PDF was not readable as text.
10. **YZF-R6** rear caliper piston count: sources conflict (1-piston vs 2-piston).
11. **CBR250RR (2017-18)** front caliper piston diameters, master cylinder bore, disc bolt circle. Not found; the manual covers an older generation.
12. **CBR250RR** front disc: the manual's disc count and layout (two discs, six bolts each) conflicts with the 2017 listing (single 310 mm disc, two-piston caliper). Verify which bike the manual covers.
13. **CBR250RR** front pad wear limit (mm). Not found in text; manual says "limit mark" only.
14. **ABS sensor air gap** for every bike. Not found. The CBR250RR manual has no ABS section.
15. **Hose routing** and hose lengths for all bikes. Not found.
16. **Disc inner diameter, bolt-circle diameter, bolt count** for OEM front discs on ZX-25R, Ninja 300, YZF-R6, CBR250RR 2017. Not found; only aftermarket listings.
17. **Image URLs** (section 4): none verified.
</content>

## Hoses and banjo fittings (used by scripts/model/bike/brakes.gd)

| Value | Source | Applies to |
|---|---|---|
| Hose OD 10.2 mm, ID 3.2 mm | Semperit 1/8 in SAE J1401:2013 datasheet, https://hoses.semperitgroup.com/products/industrial-hoses/vehicle/fbh (read from a search summary) | Generic rubber brake hose, not an OEM part |
| M10 banjo eye OD 21 mm, height 13 mm | https://www.bat-motorsport.de/en/8-9mm-barbed-banjo-m10-10.5mm-eye-banjo-blue-anodized (search summary) | Generic M10 banjo. Another source gives 17 mm OD |

Estimates or unbuilt: routing of both lines, port position on each caliper, neck length, clip band and tab size.
Bolt head and sealing washers are not drawn.

## YZF-R1M rear brake, footrests and brake lines (parts/rear_r1m.gd, model "r1m_220")

Applies to: 2015 YZF-R1 / R1M (2CR). The photos show the 2015 R1 except the left side one, which is an R1M. That both share the rear brake is assumed, not confirmed by a parts list.

Photos and links: `docs/frame_references.md`. All read at full size (1600x1067; left side 2015x1343).

| Photo | Scale | How |
|---|---|---|
| Cycle World gallery 20 (rear wheel) | 0.5554 mm/px | circle through 109 of 152 edge points of the disc, radius 198.06 px, scatter 0.22 px, taken as 110 mm |
| Cycle World gallery 08 (bare frame) | 1.3010 mm/px at the frame, 1.3163 at the disc | wheelbase; disc circle 83 of 129 points, scatter 0.19 px. Photo turned back 2.39 degrees |
| Cycle World gallery 18 | route of the hoses only | not scaled |
| Left side, R1M | 1.0643 mm/px | wheelbase |

Read from the photos (mm, side view only):

| Part | Value |
|---|---|
| Disc | 40 drilled holes of 7 mm: five times a pattern of eight, 9 degrees apart; five fixing bolts at radius 61.3; ABS slots from radius 42.5 to 48.8 |
| Caliper | Nissin, one 37.4 mm piston boss, sliding on two pins, on top of the arm; bracket on the axle, inside the arm; hose union on top |
| Footrest | 189 mm behind and 26 mm below the swingarm pivot; the two side photos agree within 1.7 mm on the hanger bolts |
| Master cylinder | upright on the inside of the right footrest hanger, pushed from below by the pedal |
| Reservoir | 36 mm across, 105 mm behind and 139 to 188 mm above the pivot, on a strap from the back of the frame |
| Reservoir across the bike (2020 R1M from above, `dm_2020_r1m_05-4318.jpg`) | MEASURED: cap centre 100 px from the middle, about 140 mm; strap's frame bolt about 122 to 126 px, 171 to 176 mm. Scale 1.40 mm/px, taken between 1.353 at the bars and 1.43 at the pegs; good to about 5 mm. The cap then reads 41 mm across against 38 drawn. That 2020 shares the part with 2015 is assumed; `mcn_2015_EU_MS1RB_DET_005_03.jpg` shows the same layout on a 2015 bike |
| Caliper hose | from the union forward over the arm's top edge, held by clips, then down behind the frame |

ESTIMATE: how far the strap leans in at the cup (148 mm at its upper bolt). Not built: the small bright plate that lies over the front of the cap in both photos; how it is fixed could not be seen.

Estimates (no source): the 220 mm diameter itself (the bike's listed size, not confirmed on an OEM page), everything across the bike (the disc stands 16 mm further in than on the other bikes so that the bracket fits between disc and arm; hanger and master positions), inner half of the caliper, hidden pad ends, 48 ABS slots, 1.5 mm washer under the union, the pedal's pivot (hidden; put on the footrest's axis), the ABS unit's place and stays, and the front lines' route along the inside of the right spar.

### Brake line routes (2026-12-27)

| Item | Value | Label |
|---|---|---|
| Tightest bend allowed | 38 mm radius for the 10.2 mm hose, [Semperit FBH](https://hoses.semperitgroup.com/products/industrial-hoses/vehicle/fbh) | SOURCED, weakly: read from a search summary, the page itself gave a 404. Generic hose, not Yamaha's |
| Front hose, behind and above the front axle | 202 / 261, 186 / 175 (at its holder), 161 / 81 mm (caliper) | SOURCED: Cycle World gallery 08, 1.301 mm/px, photo turned back 2.39 degrees |
| Hose holder | grey bracket on the caliper's upper bolt, so it moves with the wheel | SOURCED for the right side (same photo); its width and thickness, and the same bracket on the left, are ESTIMATE |
| Route along the spar, spar clips, ABS unit's place and ports | fitted around the drawn parts | ESTIMATE. ManualsLib's R1 routing pages (1904845, pages 81, 83, 85) refused access |
| Right to left caliper hose | behind the fork legs, clipped to the middle of the mudguard | ESTIMATE |
| Front feed's banjo | neck angled 45 degrees down and back under the radial master (`parts/cockpit_r1m.gd`) | ESTIMATE. That the hose comes up from below is noted in that file without its photo |
| Steering lock used in the check | 25 degrees each way | ESTIMATE, no Yamaha figure found |

The caliper end of the rear hose is lifted to clear the caliper body, which the photo does not show. The feed is held by the rear spar clip only: the front clip would take away the slack it needs at left lock.

Measured in the running game, bodywork on:

| Line | Tightest bend | Nearest part | Nearest other line |
|---|---|---|---|
| Front feed | 43 mm | 4.4 mm | 3.5 mm |
| Front hose | 42 mm | 2.7 mm | 2.9 mm |
| Right to left caliper | 53 mm | 3.7 mm | 2.9 mm |
| Rear hose | 43 mm | 3.2 mm | clear |
| Rear feed | 42 mm | 5.0 mm | clear |

Bars and fork (geometry only, the game's front end does neither): the part of the front hoses that moves with the wheel stays 3.7 mm or more off the fixed parts up to 25 degrees each way and 120 mm of fork travel, tightest at full right lock with the fork bottomed (radiator core). The front hose has 803 mm between spar clip and holder and needs at most 518. The feed has 683 mm to its clip and needs 650 at 25 degrees left, in a straight line. Not checked: how the free hose hangs as it moves, and the rear hose through the swingarm's travel.

The foot controls are in the next section.

Checks: `tests/unit/drivetrain/rear_r1m_test.gd`; overlays with `tools/diagnostics/overlay_r1m_photo.gd` (views `rear` and `disc`), renders with `tools/diagnostics/render_r1m_rear.gd`.

## CBR250RR (MC51) front master cylinder (`parts/front_cbr250rr.gd`)

**Current state (2026-12-24): the part was rebuilt to the parts-catalogue assembly; see "Rebuilt" at the end of this section. The sections headed "Derived geometry", "Overlay check" and "Why the first model..." describe the rejected first model.**

Applies to the 2017 and 2020 CBR250RR presets (`honda_cbr250rr`, `honda_cbr250rr_2020`) when `front_master_model` is `cbr250rr_axial`. The 2023 SP QS and the older MC14 keep the generic master: no matching reference was checked for them.

### Sources

- OEM part photo, viewed 2026-12-23: [eBay, "HONDA CBR 250 RR MC51 2017 - 2020 FRONT BRAKE MASTER CYLINDER OEM LOT87"](https://www.ebay.com.au/itm/334475739290). The listing now gives an error; the photo is saved as `docs/reference_images/brakes/honda_cbr250rr/mc51_front_master_ebay.jpg` (and the crop ...). It shows a black Nissin axial master with the reservoir cast over the body, two flat-head cap screws, the lever pivot bracket at the outboard end and the banjo boss at the inboard end. The seller's identification is not a Honda document; it agrees with the installed photo and the Honda parts list below.
- Installed bike, viewed 2026-12-23: [Tandem Style, CBR250RR review](https://www.tandem-style.com/bike/117572/) — `mc51_cockpit_source.jpg`, cropped to `mc51_cockpit_installed.jpg`. It shows the reservoir standing above the bar on the rider's right clip-on. The bike in the photo has different colours from the 2020 model; the master layout is the point of the comparison.
- Honda parts list, 2017 CBR250RR front brake page: [bike-parts-honda](https://www.bike-parts-honda.com/honda-motorcycle/250-MOTO/CBR/2017/CBR250RRH/Frame/FRONT-BRAKE-MASTER-CYLINDER-CBR250RR-/93040/F_05/2/29845): `CYLINDER SUB ASSY., FR. MASTER (NISSIN)` 45510-K64-J01; `SCREW, FLAT, 4X12` 93600-040121G. The 2020 ABS page lists 45510-K64-N01, and the 2024 page also lists N01; the seller's 2017-2020 application and the unchanged bracket/cap layout are the only support for sharing this shape with the 2020 preset. The 2023 SP was left on the generic master.
- Honda banjo bolt: [90145-MS9-612 "OIL BOLT, 10X22"](https://www.bike-parts-honda-my.com/honda-motorcycle/assignment_spare_parts/90145MS9612). The shared hose builder draws the M10 eye; the bolt head and sealing washers are not drawn.
- Used 2017 MC51 listing says "Master size 1/2" ([Webike](https://www.webike.hk/products/2030364237.html), and a 2022 MC51 listing also says 1/2). That is the bore/piston class (1/2 in = 12.7 mm), not an outside dimension. The bore is not represented physically.
- Handlebar: the 2017-19 MC51 bar is Ø22.2 mm ([K-FACTORY kit](https://shop.k-factory.com/products/detail/12066), [OVER Racing](https://www.webike.sg/products/26047547.html)). The model's clip-on tube is 20 mm (`BikeCockpit.BAR_RADIUS`), so the clamp bore is drawn for the model's 20 mm bar. That is a known model discrepancy, not an OEM dimension.
- M4 flat-head screw head: 8 mm diameter per JIS B 1111 (standard table). Used as the photo scale.

### Derived geometry

The photo was measured in pixels against the two M4 screw heads (8 mm), which gives roughly 9 px/mm near the reservoir. The pivot-to-banjo distance reads about 95-100 mm on that scale. The banjo bolt's head size was not confirmed from a Honda document, so the screw heads are the only scale anchor. Only the part number, layout, cap-screw size, banjo-bolt size, bore class and bar diameter are sourced. The body and reservoir sizes below are photo-derived estimates (±15%), not measured OEM dimensions.

| Model figure | mm | Basis |
| --- | --- | --- |
| Body | 70 long × 26 OD | photo outline |
| Body axis | 28 above bar centre, 8 forward | photo; bar/clamp fit |
| Clamp | 30 inboard of the grip's inner end; 20 bore (model); 30 OD; 14 wide | model bar; photo position |
| Lever pivot boss | 12 inboard, 26 forward; 18 OD; 10.4 bore; 25 high | cockpit lever perch; real pin diameter not found |
| Reservoir | 56 long × 32 wide × 16 high | photo outline |
| Cap | 58 × 34 × 3; two M4 screws 46 apart | photo outline; sourced screw size |
| Banjo outlet | eye centre 110 inboard, 20 above the bar, 8 forward; neck Ø13 from the body end to the eye | photo end; outlet not dimensioned |

The bore, piston, seals and fluid passages are not drawn. The part is visual only and does not change brake physics. The master hangs on the rider's right bar, above the bar and ahead of it; the lever pivot is the cockpit's existing pivot point.

### Not built or still uncertain

- Casting edge radii, the NISSIN relief and the warning text on the cap, the cross recesses in the cap screws, the holder bolts, the brake light switch and its wire, the banjo bolt head and washers, and the exact angle of the outlet are not built.
- The real lever pivot height is not measured from a side view. The boss is fitted to the model's existing lever perch at bar-axis height, while the body is 28 mm above the bar, so the bracket reaches down. A side view of an installed MC51 is still needed to settle the real height.
- Hose routing still uses the shared generic guide points. The master port moved to the inboard end; no MC51 hose-routing reference was found.
- The 2017-2020 shape is shared with the 2020 preset on the seller's fitment and the matching parts diagram; the 2020 ABS page lists N01, so confirm the 2020 part is the same casting.
- The 2023 SP QS and MC14 masters are unbuilt (generic master) until references are collected.

### Checks

- `tests/unit/drivetrain/cbr250rr_master_test.gd`: 28 checks for the two presets: body and reservoir present, clamp on the bar, body clear above the bar, reservoir above the body, pivot boss aligned with the brake lever, banjo inboard, below the body's centre and clear of the bar, two cap screws and the pivot arm. The 2023 SP and MC14 are asserted to still be generic.
- Render: `godot --path . -s res://tools/diagnostics/render_cbr250rr_master.gd` writes top, outboard, inboard, front, above, and bare top/above views of the 2017 bike to `tools/diagnostics/out/cbr250rr_master_*.png`.
- Compared with the OEM photo and the installed photo from those angles: the above-bar axial body, reservoir with cap and two screws, clamp under the body, outboard pivot and inboard banjo are present. The model is more box-like than the casting, the pivot sits lower than the body, and the hose route is unchanged.

### Overlay check, 2026-12-24 — failed

The side-by-side comparison above is not enough under the 3D rule: the reference has to be overlaid on the model. `tools/diagnostics/overlay_cbr250rr_master.gd` does that now. It registers the master on the two M4 cap-screw heads, which are circles on the cap plane. The fitted ellipses are saved as `mc51_screw_ellipse_left.png` and `mc51_screw_ellipse_right.png`.

- Head major diameters 81.55 px (left) and 76.79 px (right), average 79.17 px for the 8 mm JIS flat-head; scale 0.101 mm/px.
- The two head centres are 419.1 px apart, i.e. 42.4 mm. The model has the screws 46.0 mm apart, so its screw spacing is 8.6% too long and the cap/body length around it must be re-measured.
- The inboard head's minor/major ratio is 0.483, giving about 61° between the view and the cap normal. The other fit gives 0.663 (about 49°) because the left ellipse includes the cap edge; the tilt is not settled to better than about 12°. With the 61° tilt the pivot height is close in the overlay, but the two screw centres cannot both match at the 46 mm model spacing, and the banjo eye sits below the photo's banjo. The reservoir width is not settled either: the two ellipse ratios give about 33 mm and 24 mm, and no independent width measurement exists.
- The earlier no-tilt plan overlay was not a valid 3D check; it ignored the photo's perspective and is not used as evidence.

The model fails this check. The table above is the unverified current geometry, not a measured drawing. The only sourced numbers are the part number, the M4×12 cap screws, the 10×22 banjo bolt, the 1/2-inch bore class, the 22.2 mm bar and the 8 mm JIS screw-head diameter. A dimensioned drawing, service manual or measured master is still needed for the outer body, reservoir, pivot and banjo positions. The two presets currently select this part in the working tree; that selection is not a validation and the part should not be shipped as measured.

### Why the first model was structurally wrong (2026-12-24)

The 2020 CBR250RR parts catalogue, page F-5-10 (PDF page 63; saved as `docs/cbr250rr_references/CBR250RR-Parts-Catalogue-2020.pdf`, diagram crop `docs/reference_images/brakes/honda_cbr250rr/cbr250rr_master_parts_catalogue_2020.png`), separates the front brake into:

- 7 — 45510-K64-N01 `CYLINDER SUB ASSY., FR. BRAKE MASTER (NISSIN)`, with two bottom mounting ears;
- 10 — 45517-166-006 `HOLDER, MASTER CYLINDER`: a separate C-shaped clamp, not part of the master;
- 14 — 53175-K64-N02 `LEVER, R. STEERING HANDLE`; 15 — 90114-KGH-900 `BOLT, HANDLE LEVER PIVOT`;
- 9 — 45513-KK1-771 `CAP, MASTER CYLINDER`; 11/12 — diaphragm and plate; 19/20 — the two 4×12 cap screws;
- 24 — 96001-06022-07 `BOLT, FLANGE, 6X22` (two) through the holder; 23 — 96001-06012-07 `BOLT, FLANGE, 6X12`;
- 16 — 90145-GAZ-981 `BOLT, OIL, 10X22`; 17 — 90545-300-000 `WASHER, OIL BOLT`.

That is the structure the 2017 seller photo shows as well: the master's flat ear with the large hole at the outboard end is one of the two **mounting ears** for the holder bolts, and the holder is the C-clamp underneath it. The tall vertical post near the body is the **lever pivot boss**, and the separate lever sits on its top. The current model got those roles wrong:

- It treats the flat mounting-ear hole as the lever pivot and draws a tall ring there.
- It has a full clamp ring at the body's inboard end instead of the separate C-clamp under the mounting ears, and no 6×22 holder bolts.
- It draws the lever pivot down at bar height, so the tall ring has to reach it; the real lever is up on the pivot boss and the cockpit's generic bar-height lever does not match it.
- It omits the master's mounting ears, the cap/diaphragm stack and the oil bolt and sealing washers. The 2020 master is N01, while the 2017 photo/parts page is J01; the banjo bolt differs too (2017 MS9-612, 2020 GAZ-981).

This is why the part reads as a box on a cylinder with a tower under it: the assembly was built as one ring-and-box stand-in, not as the OEM master + holder + lever/pivot arrangement. The parts catalogue gives the structure but no dimensions. A 2020 N01 master photo or measured master is still needed; the 2017 J01 photo must not be treated as the 2020 N01 geometry without checking. The 28 test checks only confirm the node names and rough placement, so they did not catch this.

### Rebuilt 2026-12-24

The rebuilt kit now follows the parts-catalogue arrangement and the 2017 J01 photo's shape:

- The master casting (`front_cbr250rr.gd`) has the rounded/tapered reservoir, cap and two cap screws, the two mounting ears at 15 and 30 mm inboard of the grip, the tall lever pivot post at 18 mm inboard and 26 mm forward, and the inboard banjo outlet with its oil bolt and two sealing washers.
- The holder is a separate split C-clamp at 22.5 mm inboard, open at the bottom, with two 6×22 flange bolts up through the mounting ears. The pivot post top is 32 mm above the bar; the lever eye spans the last 8 mm and the cockpit brake lever pivots at 40 mm above the bar, with its blade dropping to the grip.
- The cap screw spacing is now 42.4 mm (21.2 mm each side of the cap centre), the figure measured from the 2017 photo at the 8 mm screw-head scale. The body is 64 mm long and 26 mm OD; the reservoir 58 × 32 × 16 mm, tapering to 52 × 26 at the body; the cap 60 × 34 × 3 mm.
- The lever, eye, holder, bolts, collar and oil-bolt parts are separate nodes; names and checks are in `tests/unit/drivetrain/cbr250rr_master_test.gd` (40 checks).

Overlay rerun with the same scale: the two model cap-screw centres now sit on the photo's two centres (difference about 6 px; model 42.4 mm against 42.4 mm at 0.101 mm/px). The earlier 46 mm spacing was the main longitudinal error. The remaining overlay differences are the cap/reservoir width and the outer casting shape; those depend on the 61° tilt fitted from the inboard screw ellipse, so they are still estimates. The holder, mounting ears, pivot post and lever support now follow the parts catalogue instead of the rejected ring-and-box arrangement.

Remaining gaps: the 2020 N01 casting and the 2017 J01 photo have not been shown to be the same external shape; the 2020 oil bolt is GAZ-981, while the 2017 parts page lists MS9-612. The lever is still the project's generic straight lever with a new high pivot and drop, not the cast part 14 shape. The holder's C-clamp opening and the exact mounting-ear size are approximations. There is no transparent view yet. The outer dimensions are still photo-derived, not from a dimensioned drawing or a measured master.

Checks after the rebuild: `tests/unit/drivetrain/cbr250rr_master_test.gd` 40 checks pass; `cockpit_test.gd`, `brake_visual_test.gd`, `clip_test.gd` (21 presets, no clipped pairs) and `front_suspension_test.gd` (1016 checks) pass. Render and overlay: `godot --path . -s res://tools/diagnostics/render_cbr250rr_master.gd` and `godot --path . -s res://tools/diagnostics/overlay_cbr250rr_master.gd`. The eight check views from this rebuild (top, outboard, inboard, front, above, bare top, bare above, overlay) are saved in `docs/reference_images/brakes/honda_cbr250rr/checks/`; the source photo, screw-ellipse crops and the 2020 parts-catalogue diagram are in the parent folder.

## YZF-R1M foot controls and sidestand (parts/footrest_r1m.gd, 2026-12-27)

Applies to: 2015 YZF-R1 / R1M (2CR). Used by the R1M preset only. No drawing, parts-list picture or published dimension was found; dealer and manual sites refuse automated reading. Every figure below is read from photos.

| Photo | Used for |
|---|---|
| Left side, R1M, 2015x1343 (1.0643 mm/px, `docs/frame_references.md`) | positions on the left: lever, rod, sidestand, peg |
| Cycle World gallery 08, bare frame (1.3010 mm/px, turned back 2.39 degrees) | positions on the right: hanger, brake pedal |
| Cycle World gallery 12, left close-up | outlines of the lever, bracket and hanger relief, fitted to points measured on the side photo (hanger fit within 0.3 mm) |
| [2015 YZF-R1, Warsaw show, left](https://commons.wikimedia.org/wiki/File:Yamaha_YZF-R1_(MSP15).JPG) and [right](https://commons.wikimedia.org/wiki/File:Yamaha_YZF-R1_(2)_(MSP15).JPG), CC BY-SA 3.0 | shapes only: peg teeth, tip bolt, rod ends, sensor, sidestand, pedal |
| 2020 R1M from above | widths, about 1.43 mm/px at peg height. The scale comes from the peg-to-toe spacing. That 2020 shares these parts with 2015 is assumed |

MEASURED, from the swingarm pivot (ahead, up, mm). Side-view positions are good to about 2 mm, widths to about 5 mm:

| Part | Value |
|---|---|
| Peg | (-187, -26); ribbed part 214 to 291 mm from the middle of the bike; tip bolt 27 mm down and 14 mm back |
| Shift lever | pivot (58, -140), ball (110, -130), toe (-51, -88): the toe is behind the pivot |
| Shift rod | almost upright, about 256 mm between balls in the photo |
| Shaft's clamp arm | 29 mm, pointing forward |
| Brake pedal toe | (-66, -65) to (-46, -75), 176 to 221 mm from the middle |
| Sidestand | pivot (17, -160), folded back to about (-238, -140) |

ESTIMATE:
- The brake pedal's pivot, (-166, -32), and its line across the bike. The hanger hides both.
- How the sidestand bracket is fixed to the frame, its 12 mm thickness and distance from the middle.
- The rod's distance from the middle: taken as the lever's.
- Travel: the shaft turns 0.26 rad as on the other bikes, which the measured arms make about 0.14 rad and 17 mm at the toe.
- Tooth size on the peg and toe pad, bolt and pin diameters, plate thickness, spring wire.

The game's shift shaft sits at (91, 142); the photo shows about (92, 128). It follows the gearbox and was left alone, so the rod is longer than in the photo.

Known gap: with the toe behind the pivot, an upshift turns the shaft the opposite way to the other bikes, but the shift drum still turns the same way as theirs. Which way the real drum turns was not found.

Not built: the quick-shifter's lead, the brake pedal's return spring, the brake light switch and the sidestand switch.

Checks: `tests/unit/drivetrain/shift_linkage_test.gd -- yamaha_yzf_r1m` (rod stays on both balls), `rear_r1m_test.gd` (pushrod), overlays `left` and `rear`.
