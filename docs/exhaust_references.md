# Exhaust routing references

Looked at 2026-12-22. These support the **shape of the route** (what merges with what, and which way pipes run). None is dimensioned, so lane spacing, bend radii,
silencer sizes and clearances in the code are game estimates.

| Layout | Source | What it supports | Code |
|---|---|---|---|
| Ducati Panigale V4 (Akrapovic full system, aftermarket) | https://www.cubemoto.com.au/assets/full/CM96481387C.jpg | Front and rear pipes merge running the same way; wide bends; pipes converge rearward | `ExhaustLayout._v_headers` |
| Harley Sportster 883, 2-into-1 (aftermarket) | https://www.ebay.com/itm/357373530949 (photo https://i.ebayimg.com/images/g/mJMAAeSw9QppBauP/s-l500.png) | Both head pipes turn down, run rearward side by side into one can | `_v_headers` |
| Mercedes M276 V6 (OEM parts diagram, E350 2016) | https://mbparts.mbusa.com/v-2016-mercedes-benz-e350--base--3-5l-v6-gas/exhaust-system--exhaust-system-on-6-cylinder-gasoline-vehicles | One line per bank: manifold, catalyst, long pipe, muffler | `CarExhaust` |
| BMW M54 inline six headers (aftermarket) | https://static.schmiedmann.dk/ProductPictures/image_69106_big.jpg | Two 3-into-1: front three and rear three, collectors side by side | `resolve_header` groups, `CarExhaust` chunks |
| Flat-plane V8, 4-2-1 per bank | https://www.einhornindustries.com/uploads/1/0/3/2/103221034/s118190238260646536_p1_i13_w1440.jpeg | Merges parallel and rearward | `CarExhaust` |
| Collector merge angle | https://burnsstainless.com/blogs/articles-1/vince-in-shorts-collectors-part-one | About 15 degrees typical (7 to 18) | `CarExhaust.MERGE` |

## Muffler types (`ExhaustLayout.CANS`)

Generic shapes, **not measured from any product**: stock can, sport slip-on, short GP can, chambered (two boxes and a neck), straight-through (pipe bore inside a
case), megaphone (open cone), and no muffler.

## Gaps and known limits

- No OEM routing drawing for the Sportster, Panigale V4, V3R900 or Bugatti W16. Those routes are inferred from the photos above and clearance in the model.
- Panigale V4: stock box silencer built from photos, see "Owner's photos" below. Other silencer types on it are drawn as a side can.
- Bugatti W16: the two port rows of a bank sit closer than the pipe diameter, so neighbouring runners overlap by about 3 cm at the port.
- Check with `tools/diagnostics/exhaust_audit.gd` (joint angles, overlaps, clipping; `-- --shots=<tag>` renders).

## Six-cylinder bike: 6 into 2 (Honda CBX 1000)

Sources, viewed 2026-12-22:
- Marving reproduction of the original system, six headers in two sets of three and two silencers:
  https://www.ukbikeparts.com/marving-original-style-chrome-6-into-2-exhaust-system---honda-cbx-1000-za-x281979-1980x29-4004-p.asp
- Used 6-into-2 headers on a bench (listed as non-original): each set of three runs side by side and merges into one pipe.
  https://dkmotorcycles.co.uk/product/honda-cbx1000-cbx-1000-1979-1982-non-original-6-into-2-exhaust-system/

Used for: three headers per side dropping down the front of the engine, run under it side by side, one collector and
one silencer per side. Any inline bike can be set to this (Exhaust > Silencers); Auto does it for six cylinders.

Not from the references (estimates): pipe lengths, collector and silencer positions, the catalyst on each side
(the CBX 1000 had none), and the silencer sizes. The CBX's own cans are reverse-cone; the game draws the selected
muffler type.

## Known departures from the real machines

- V bikes other than the stock Panigale V4 and Sportster keep a raised side can.
- Bugatti: the outer half of each bank merges further forward and passes over the inner half's merge to stay between
  the rear tyres. A layout choice for clearance, not taken from a reference. Its stacked port pairs still touch (24-31 mm).

## V rear headers, side view (2026-12-22)

- Harley Sportster Iron 883, stock, 2021 studio right side: https://www.totalmotorcycle.com/wp-content/uploads/2021/01/2021-Harley-Davidson-Iron-883d-scaled.jpg
  Supports: two separate pipes, no visible collector, both silencers on the right, rear one above; the rear pipe leaves the
  back of the head and slopes down and back over the gearbox case. Replaces the 2-into-1 routing used before for this preset.
- Ducati Panigale V4 systems off the bike (Akrapovic, Vandemon; aftermarket, so joints and cans differ from stock):
  https://www.dennispowersport.com/cdn/shop/products/42A018569629FBC1D48F611A47676FF7_1024x1024.webp
  https://cdn.shopify.com/s/files/1/0863/7238/5055/files/2021-2022DucatiPanigaleV4TitaniumExhaust-DJI1_c21de5b9-4b39-4aca-82af-c191a52fc32b.webp
  Supports: rear headers arch over and drop beside the clutch before meeting the front pipes underneath.
- Gaps: no dimensions taken from any photo. Arch height, slope (0.5 back per 1 down), header spacing and silencer positions
  are layout estimates fitted for clearance. The Sportster's hidden crossover pipe is not built. V3R900 follows the same
  slope by inference. Silencer shapes are the selected muffler type, not the OEM can.

## Owner's photos: stock Panigale V4 and Sportster (2026-12-23)

Four photos supplied by the owner, not published here; no source link or model year came with them.

- Panigale V4, whole system off the bike, and the same system in pieces. Supports: rear pair dips out of the head, rises,
  arches over and comes down side by side into a 2-into-1 cone, clamp and neck on the rear top of a box silencer; front pair
  drops with staggered bends, 2-into-1 collector with sensor bosses, clamp, wide canister, box nose; pressed shell with weld
  seams; bright shield low on the right, pointed at the front; valve pulley with two red-sleeved cables to a black motor.
- Panigale V4 on the bike, right side. Supports: black slotted cover over the rear arch behind the head; box under the
  engine ending just ahead of the tyre; meshed outlet, nearly flush, at its lower right rear corner.
- Sportster Iron 883, right side. Supports: black throughout; two long plain silencers with a tapered nose and square end,
  nearly in line, the front one starting under the engine, the rear one carrying on past the axle.
- 4-2-1-2 layout, two catalysts and two lambda probes for the 2020 V4: https://www.bikez.com/motorcycles/ducati_panigale_v4_s_2020.php
- ESTIMATES, no measurement behind them: box 335 x 260 x 100 mm and its inside (modelled as one empty chamber), arch height,
  cone lengths, valve, cable and motor positions, Sportster can 90 mm across and up to 570 mm long (scaled by eye against
  the wheelbase).
- Gaps: only the right outlet is shown, so the second one of the 4-2-1-2 is not built. The photos do not show where the
  second catalyst sits; it is placed in the rear neck. The exhaust valve is drawn but does not move or act on the gas: no
  schedule found. The arch is shorter than the real one because the model leaves less room between head and tyre. The Sportster's catalysts
  are assumed to sit in the silencer noses.

## Mounts (2026-12-23, `scripts/model/pipe/exhaust_mounts.gd`)

Every frame end is the nearest point on the real frame part's mesh. No source found gives a bracket's dimensions: bar 20 x 6 mm, lug height 12 mm and bolt heads are ESTIMATE.

| Bikes | Mount built | Evidence |
|---|---|---|
| Ninja 300 | Lug near the front top of the can, plus a rubber-mounted lug from the mid pipe to the pivot | Kawasaki parts diagram E1140, 2017 EX300BHFA: https://www.kawasaki.com/en-us/owner-center/parts/213463/2017/EX300BHFA (can lug goes to the footrest casting; M10 x 55 and M8 x 35 bolts) |
| H2R | Short stay from the can to the footrest plate, collector lug to the pivot plate with two rubbers | Kawasaki E1140, 2023 ZX1000YPFNN: https://www.kawasaki.com/en-us/owner-center/parts/348511/2023/ZX1000YPFNN (stay 35063-1278, bolt 8 x 18, bushings 92092-1081 x2) |
| CBR1000RR-R | Open triangle, two bolts on the subframe, one on the can | R&G EH0101 fitting sheet, 2020 model: https://assets1.rg-racing.com/Images/files/Fitting-Instructions/Exhaust%20Hanger/EH0101-FITTING-INSTRUCTIONS-HONDA-CBR-1000RR-R-2020-.pdf ; photos of the OEM pillion hanger |
| CBR150R K45 | The same triangle | Marketplace photos of the OEM pillion footrest hangers |
| CBR250RR, MC14, R1M, R6, V3R900, new engine, inline-six | The same triangle, by analogy | No diagram of these found |
| TRX520 | The same triangle | Honda catalogue page F-33 shows two rubber-mounted pins on a bracket at the REAR top of the can: https://cdn.shopify.com/s/files/1/0978/2162/files/Reservedelskatalog_TRX520FA6.pdf . Not matched: this model has no rear rack frame there |
| MT-07 | Stay to the footrest plate | Photos of the stock can bolted beside the pivot; the real can is a short one under the engine, ours is the selected muffler type |
| Sportster 883 | One rail behind both cans, two plates to the frame | Harley figure is08785: https://serviceinfo.harley-davidson.com/sip/service/document/1874971772429283715 (the slip-on kit, not the stock system) |
| Panigale V4, ZX-25R, Ninja 150RR, RD350 | One bracket a side (ZX-25R and 150RR: one) to the pivot plate | Position and shape are ESTIMATE; no readable diagram found |

The oxygen sensor now points level and outboard, and its lead runs to a connector on the frame (the lead and connector are drawn in the diagrams above; the connector's place is ESTIMATE).

Open:
- Cars: the sensor has no lead yet.
- V3R900: the can was moved 170 mm forward (2026-12-23) but still ends about 280 mm behind the rear axle; the photos end it
  near the wheel centre (https://news.imotorbike.com/en/2025/11/honda-unveils-v3r-900-e-compressor-prototype-at-eicma-2025/ ,
  design filing https://cdn-fastly.motorcycle.com/media/2026/07/13/19031/production-2027-honda-v3r-900-e-compressor-revealed-in-design-filing.jpg ).
  What holds it back: the rear header drops behind the swingarm's front tube, and the space ahead of that tube is filled by
  swingarm and linkage parts. ESTIMATES: catalyst 60 mm (preset), 35 mm neck and 50 mm mid-pipe run on a V's side can.

## Ducati box on other bikes (2026-12-23, `exhaust_route = "ducati_box"`)

A what-if swap asked for by the owner, not a part any of these bikes has. Inline bikes use the Panigale V4's front-pair route: all
headers drop ahead of the engine into one collector and catalyst, then the same box at the same station under the engine, ending just
ahead of the tyre. Differences: no rear cone; the rise behind the crankcase is 18 mm, not 32 mm (their rear suspension link); the
middle header bend sits further forward (upright engines); catalyst length and merge station are the Ducati's. Brackets are ESTIMATE.
TRX520: the box nose overlaps the crankcase by 30 mm.

Catalyst position on the real Panigale V4: NOT CONFIRMED. Vendor listing snippets (not opened) suggest the stock catalyst sits inside
the under-engine silencer unit, e.g. https://sharkleathers.com.au/arrow-71162pk-oec-works-ti-w-cbn-e-c-ti-l-p-du-p-g ("eliminates the
O.E. Catalytic Silencer unit"). On the owner's
instruction the model draws the catalysts as part of the silencer (its nose and rear neck), not as separate canisters. The gas
position is unchanged: immediately ahead of the box chamber.

## Merge collectors (2026-12-23, drawing only: `Exhaust._cluster`, `Exhaust._merge_collector`)

Where header pipes end on one point, the drawn ends fan into a cluster in arrival order and a shell draws down from the outline
of the tubes to the round outlet. The gas solver's pipes, lengths and areas are unchanged.
- Vibrant Performance 4-1 merge collector, 2.25 in inlets, 3.5 in merge OD (ratio 1.56), from a search summary of
  https://www.jegs.com/i/vibrant-performance-231-10316-4-1-stainless-steel-merge-collector ; the page itself returned 403 and
  was not read. No photo was compared.
- ESTIMATES: 1.8 diameters for a 2-into-1; the same 1.56 for three pipes; the ease-in distances; the collector keeps the
  solver's length (70 mm), shorter than the real part's 264 mm overall.

4-2-1 slip joints (`Exhaust._slip_line`, `_slip_joint`, drawing only): the two secondaries arrive side by side and straight,
each in its own socket with a spring hooked from the pipe to the socket, on the outer side of each. ESTIMATES, no drawing or
photo behind them: socket 30 mm deep with a 2.2 mm wall, 45 mm straight run, spring 22 mm long, spacing of the pair.

## Routing pass, all engines (2026-12-23)

Checked by `tools/diagnostics/exhaust_audit.gd`. Not taken from any reference: header approach lengths, the longer V3R link,
the car runners turning in behind their ports and the W16 upper-over-lower crossover are routing ESTIMATES.
Left over: four 6-7 mm overlaps on the Centodieci where neighbouring runners enter their merge.

## Inside of the stock Panigale V4 and MT-07 silencers (2026-12-24)

Layout SOURCED from owners who cut theirs open. Dimensions are not, except where given. Not in the sim yet: the V4 box is still one empty chamber, the MT-07 can a straight packed core.

**Panigale V4 (V4 S), stock box.** Photos: [SuperSport 939 forum, post 1](https://www.ducatisupersport939.net/threads/panigale-exhaust-mod-replacement.21301/) (V4 S box, 2023),
[Ducati Forum, "Empty original exhaust"](https://ducatiforum.com/t/empty-original-exhaust.39761/) (2019). Seen in the photos:
- One wall splits the box into two chambers, joined by two parallel pipes through it: a wide one closed by the exhaust valve (flap on its end) and a narrow bent one, always open.
- Both catalysts sit inside the box, one in each chamber. The rear bank's brick ends flush in the dividing wall, so both banks blow into the front chamber,
  and all the gas passes the valve pipe and the small tube to the rear chamber and, by elimination, the outlets. No fibre packing visible.
- Gaps: the outlets' own pipes, any further walls behind the uncut shell, chamber volumes, pipe bores and lengths, valve schedule. Neither page gives a dimension.

**MT-07 / FZ-07 (2014), stock can.** [FZ-07 forum, "Stock exhaust cross section", archived](https://web.archive.org/web/20240303163522/https://www.fz07.org/thread/1080/stock-exhaust-cross-section/).
Text only: the photo is lost. Gas path: collector, catalyst 6 in (152 mm) long, middle chamber, through a baffle to the rear chamber, a long tube to the front chamber, outlet pipe 1 in (25 mm).
- The owner's round figures, not measured to the millimetre. Whether 1 in is a bore or an outside diameter is not said.
- Gaps: chamber volumes, baffle opening, length and bore of the long tube, can size.
- Stock system weight 7.4 kg: [Bike Review](https://bikereview.com.au/mt-07la-project-akrapovic-full-system-fitment/).
