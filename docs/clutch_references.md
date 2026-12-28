# Clutch references: lever to gearbox input

What each part of the drawn clutch is based on, and what is still unsourced. Code: `scripts/model/bike/control_lines.gd`
(perch, cable or hydraulic line), `clutch_release.gd` (release mechanism), `clutch.gd` (plate pack, hub, cover).

No drawing gives real dimensions for any of it, except where a number is listed below. Every size in the model is a visual
estimate fitted to the existing layout.

## Release type per preset

| Preset | Model (`clutch_release_model`) | Springs | Source | Status |
|---|---|---|---|---|
| `honda_cbr250rr` (MC51, 2017) | `shaft_arm` | 5 | Honda parts book 2017, E-8, E-10, E-15, F-4; used-part photos | layout sourced |
| `honda_cbr250rr_2020`, `_sp_qs` | `shaft_arm` | 3 | Japan and Indonesia 2020 parts books | layout sourced |
| `honda_cbr250rr_mc14` | `cover_push` | 4 | CBR250RR service manual, PDF pp.156-170 | sourced |
| `honda_cbr150r`, `_k45r` | `cover_push` | 3 | Boon Siew Honda K45 parts book, E-6 (p.41), E-8 (p.42) | sourced |
| `honda_cbr1000rrr_sp` | `cover_push` | default 6 | Honda owner manual (cable, 10-20 mm free play) | arm position not confirmed |
| `kawasaki_ninja_300` | `cover_pull` | 3 | Kawasaki E1350 (EX300B) | sourced |
| `kawasaki_zx25r`, `_se` | `cover_pull` | default 6 | photo of the right cover | outside only; spring count unsourced |
| `kawasaki_h2r` | hydraulic slave | 6 | Kawasaki E1350 and F2380 (ZX1000Y) | sourced |
| `ducati_panigale_v4` | hydraulic slave | default 6 | Ducati bulletin in NHTSA MC-10190054-0001, pp.3, 13 | side and spring count not confirmed |
| `yamaha_yzf_r1m` | `cover_rack` | 3 | Yamaha 2020 kit manual pp.62-64 | sourced |
| `yamaha_mt07` | `cover_rack` | default 6 | MT-07 2016 parts diagram (partsss.com) | sourced |
| `yamaha_yzf_r6` | `cover_rack` | 3 | none, copied preset | unsourced |
| `yamaha_rd350` | `shaft_screw` | default 6 | retailer part listings (CMSNL, RichsYamaha) | search snippets only |
| `harley_sportster_883` | `cover_ramp` | diaphragm | US patent 7,320,390 B1, cols 6-7, figs 4-7 | patent, not the 883 parts book |
| `honda_trx520` | `automatic` | - | automatic clutch, no hand lever | sourced |
| `honda_v3r900`, `kawasaki_ninja_150rr`, `new_engine` | `cover_pull` default | default 6 | none | unsourced |

## Links

- CBR250RR 2017: https://2rom-prd-data.hondamotopub.com/pc/HMJ/CBR250RR/2017/11K64H03_motopub.pdf
- CBR250RR 2020 Japan: http://www.battle.co.jp/partslist/honda/cbr250rr/11K64L01.pdf
- CBR250RR 2020-2022 Indonesia (standard and SP): https://www.hondacengkareng.com/wp-content/uploads/2022/11/Katalog-Suku-Cadang-Honda-CBR-250RR-K64N.pdf
- CBR250RR left sprocket cover with arm: https://auctions.yahoo.co.jp/jp/auction/r1233863304
- CBR250RR bare engine, cable brackets on the gearbox top: https://auctions.yahoo.co.jp/jp/auction/r1233857443
- CBR250RR cable past the steering head (owner's post): https://ameblo.jp/nightmare-of-solomon-89/entry-12582513184.html
- CBR150R: https://boonsiewhonda.com.my/wp-content/uploads/2023/08/CBR150R-PC-Book_18K45MM1.pdf
- MC14 manual: `docs/manuals/Honda-CBR250RR-Service-Manual-EN.pdf`
- Ninja 300: https://www.kawasaki.com/en-us/owner-center/parts/213467/2017/EX300BHFA
- H2R: https://www.kawasaki.com/en-us/owner-center/parts/348516/2023/ZX1000YPFNN and
  https://www.kawasaki.com/en-us/owner-center/parts/348557/2023/ZX1000YPFNN
- Panigale V4: https://static.nhtsa.gov/odi/tsbs/2021/MC-10190054-0001.pdf
- R1: https://cdn.yamaha-motor.eu/local_assets/eu/binary/hq/racing/gytr/2020_YZF_R1_Kit%20manual_EN.pdf
- MT-07: https://partsss.com/en/yamaha/spareparts/mt-series/mt-07/2016/clutch/pid414867.html
- CBR1000RR-R: https://webom.hondamotopub.com/webom/HMEE/MKR241/html/GMT020002.html
- ZX-25R cover photo: https://d1uzk9o9cg136f.cloudfront.net/f/16782548/rc/2020/03/18/96fee39cf964688ce93b3ca7c6fff3bba50468b4_xlarge.jpg
- Sportster: https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/7320390

## Known gaps and simplifications

- Basket bearing: only the CBR250RR (MC51, all three presets) has one (see below). Every other bike keeps a solid boss.
- Friction lug length, steel plate bore: set to reach the drawn basket fingers and hub splines, not measured, no photo overlay.
- The primary gears turn by their drawn tooth counts, which can be half a tooth off the preset ratio.
- Cable and hose routing: only the CBR250RR's path past the steering head has a source. The rest is chosen by the router
  (`_clutch_route`) as the straightest path that misses the frame, running gear and the engine covers it checks. It leaves
  a visible S past the steering head on most cable bikes.
- Line into the casing: on the CBR250RR (all but MC14), H2R and Panigale the release sits on the far end of the gearbox,
  inside the drawn crankcase casting, so its cable or hose passes through the casting wall (`clutch_path_test` prints
  `KNOWN`). No reference gives the real casting opening.
- The lever perch follows the CBR250RR (MC51) parts drawing on every cable bike, Kawasaki, Yamaha and Harley included. No
  source shows that they share it.
- Not met: every part having a reference. The releases on the R6, V3R900, Ninja 150RR and the new-engine preset have none,
  and nothing sources the push direction or plate layout on the CBR1000RR-R.
- CBR250RR: the left sprocket cover that carries the release shaft is not modelled; only the shaft, its boss, spring, arm
  and cable hook are. The installed arm angle and exact cable path are unconfirmed (the photographed cover was loose).
- Harley: the real primary and clutch are on the left; the preset draws them on the right. Diaphragm slots are not drawn.
- The clutch cover is the hull of the clutch and drive gear circles, not a casting. It encloses the large driven gear, so
  it is bigger than a real cover, most visibly on the TRX520.
- Brake pedal: the toe was shortened by 27 mm to stop behind the cover, as on an MC51 with
  aftermarket rearsets (https://cdn.snsimg.carview.co.jp/minkara/note/000/007/267/367/7267367/p12.jpg). The amounts are
  what clears the model, not a measurement. Used on every bike but the V3R900, whose cover sits where that would put it.
- TRX520: the swingarm pivot sits 40 mm and the footrests 25 mm further back to clear its cover. No reference; it is an ATV
  drawn as a motorcycle.
- The return spring is drawn as stacked coils.

## Panigale V4 hose behind the cam chain case (2026-12-23)

No routing diagram or photo was consulted. The path (outside the frame, down, then in behind the leaning rear cam chain case) is chosen only so the hose clears the model. Treat it as unverified.

## Basket needle bearing (2026-12-24)

CBR250RR, clutch page E-8 of the 2017 Japan and 2020 Indonesia parts books (links above; 2020 page 54, drawing K64NE0800).

| Part | Size | Label |
|---|---|---|
| Needle bearing 91012-KYJ-901 | 28 x 33 x 16.8 mm (bore, outside, width) | SOURCED, `clutch_bearing_mm` |
| Thrust washer 90404-KVK-900, between outer and centre | 20 x 40 x 2 mm | SOURCED, `clutch_washer_mm` |
| Guide, clutch outer 22116-K64-N00 | outside 28 mm from the bearing bore | layout sourced; length = bearing width, ESTIMATE |
| Roller diameter | 2.5 mm, half of 33 - 28 | derived, assumes rollers run straight on the guide and boss bore |
| Roller count (24), cage end rings (1.5 mm) | | ESTIMATE |
| Boss outside radius over the bearing (19 mm), and the gear bore on it | | ESTIMATE |

Axial position (washer between the basket web's inner face and the hub, the boss running 7.5 mm past the driven gear's
gearbox-side face) is what the drawn gear and web allow, not measured. The whole pack and its cover sit 4.55 mm further out
than without a bearing, so the 16.8 mm width reaches no further into the crankcase than the old shaft stub (ESTIMATE). That leaves the driven gear 6.8 mm behind the basket's back web (2.25 mm
before), joined by the boss; no drawing gives that gap. The drawing shows a flange on one end of the guide;
its size is unsourced, so it is not drawn. The drawing is exploded and not to scale: the comparison
(`tools/diagnostics/out/clutch_bearing_v1.png`) checks parts and order, not dimensions. The mainshaft journal's 21.98 mm is
the MC14 manual's figure; the washer bore is 20 mm, so the shaft is drawn stepped down to 20 mm from the washer on. Where
the step falls is an ESTIMATE.

Searched and not found (one pass each, 2026-12-24): bearing sizes for the CBR250RR MC14 (its manual gives the guide bore 22 mm
but no bearing size), Ninja 300, ZX-25R, H2R, Ninja 150RR, R1M, R6, MT-07, RD350,
Panigale V4, Sportster and TRX520. A search snippet gives 35 x 39 x 22.5 mm for a 2026 CBR1000RR-R SP: not opened, another
model year, position unconfirmed, so not used.

CBR150R K45R (2021), checked 2026-12-28: the [parts book](https://boonsiewhonda.com.my/wp-content/uploads/2023/08/CBR150R-PC-Book_18K45MM1.pdf), E-8, shows no basket needle bearing. The clutch outer (22100-K45-NL1) runs on a plain guide (22105-K56-N00) with a 20 mm washer (90434-K56-N00); no guide dimensions are given, so none is modelled. SOURCED and already matching the preset: three clutch springs, a lifter rod, a 6903 lifter bearing and a 23T primary drive gear. Not checked for the K45N (2017).
