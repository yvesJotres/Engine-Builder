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

### Kawasaki Ninja 300 (2013 EX300A) — Akrapovič S-K3SO1-HZC

- **SOURCED** — [ECE R92 certificate E26 92R-008003, page 1](https://www.motobike.de/shop/media/pdf/af/a1/4f/S-K3SO1-HZC-ece.pdf). The EX300A installation retains the original header and catalyst. Silencer M-HZ058 has a 105.6 × 132.6 mm hexagonal section, a 300 mm sleeve between the caps, and a 28 mm outlet. The 300 mm dimension excludes both caps and the inlet link pipe.
- **SOURCED** — [S-K3SO1-HZC parts schematic, page 2](https://www.ramirezmoto.es/admin/pictures/files/Escape-Akrapovic-S-K3SO1-HZC.pdf#page=2) lists the V-TUV105 stainless insert and the Ninja 300-specific clamp. [Akrapovič Ninja 300 installation manual, page 8, figures 9–10](https://www.carpimoto.com/Images/Products/Pdf/S-K3SO1_300_Install.pdf#page=8) shows the muffler strap attaching to the original passenger-footrest bracket via a spacer and the inlet link clamping to the original exhaust. The manual illustrates a titanium sleeve on the installed assembly.
- **SOURCED for appearance** — [Full-resolution product photo](reference_images/exhaust/kawasaki_ninja_300/akrapovic_s-k3so1-hzc_product.jpg) from the [S-K3SO1-HZC gallery](https://www.genialmotor.it/en/exhaust-carbon-approved-muffler-akrapovic-for-kawasaki-ninja-300-2013-2016-99481.html) shows the carbon sleeve and end cap, metal inlet taper and link, and riveted end bands. Its oblique view establishes the arrangement, with the certified sleeve length as one axial scale anchor.
- **ESTIMATE** — The product photo's axial proportions give roughly 32 mm for the front cap and 60 mm for the rear cap using the 300 mm sleeve as scale. Installation figures 5–10 inform the roughly 32° rise, the single 40 mm mounting strap starting 65 mm from the front of the sleeve, and the tab and spacer. The link follows the existing catalyst outlet and is reshaped to reach the can, which sits 20 mm inboard of the game's generic fit. Link bore, section corner rounding, hanger dimensions and 68 mm insert length are approximate. The mount uses the game's existing subframe attachment geometry.
- **In-game fit check** — The Ninja 300 factory-header side route now offers the Akrapovič carbon silencer in place of the generic sport option. Its 28 mm insert is fixed. Windows rendered front, side, top and rear three-quarter views, with the bike visible and with the exhaust isolated. Static clearance proxies found no contact. The modeled rear wheel and axle swept an arc through ±132 mm vertically around the static pose in 6 mm steps and reported no contact against the exhaust proxies. The [2013 Kawasaki service manual, technical specifications](https://mariosmanuals.com/kawa/ninja300.pdf#page=21) specifies 132 mm of total wheel travel. The sweep brackets the unknown sag of the modeled bike. It does not animate the swingarm or validate real-bike mount and fairing clearances. A calibrated camera overlay and sound validation remain open.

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

- A V twin with its own pipe and silencer per cylinder ignores "Under the engine" (2026-12-27): two separate pipes have no
  room ahead of the rear tyre, so both stay down the right side as on the Iron 883 photo above; the panel greys the option out.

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

Where header pipes end on one point, the drawn ends arrive as a touching cluster (triangle for three, diamond for four) and a
shell pulls the round tubes together, creases kept, into the round outlet. The gas solver's pipes are unchanged.
- Photo (viewed 2026-12-24, eBay listing "Vibrant Performance 10308 4-1 Merge Collector", found by image search for
  "4-1 merge collector motorcycle exhaust header welded"): four round tubes in a diamond, converging, creases between them,
  welded to a round outlet. Supports shape only; no dimension was taken from it, and no 2-into-1 or 3-into-1 photo was compared.
- Vibrant Performance 4-1 merge collector, 2.25 in inlets, 3.5 in merge OD (ratio 1.56), from a search summary of
  https://www.jegs.com/i/vibrant-performance-231-10316-4-1-stainless-steel-merge-collector ; the page returned 403.
- ESTIMATES: the 8% bite between neighbouring tubes; the same 1.56 for three pipes; the ease-in distances; the collector keeps the
  solver's length (70 mm), shorter than the real part's 264 mm overall.

4-2-1 slip joints (`Exhaust._slip_line`, `_slip_joint`, drawing only): the two secondaries arrive side by side and straight,
each in its own socket with a spring hooked from the pipe to the socket, on the outer side of each. ESTIMATES, no drawing or
photo behind them: socket 30 mm deep with a 2.2 mm wall, 45 mm straight run, spring 22 mm long, spacing of the pair.

## Routing pass, all engines (2026-12-23)

Checked by `tools/diagnostics/exhaust_audit.gd`. Not taken from any reference: header approach lengths, the longer V3R link,
the car runners turning in behind their ports and the W16 upper-over-lower crossover are routing ESTIMATES.
That pass left four 6-7 mm overlaps on the Centodieci where neighbouring runners entered their merge. The wider runner lanes in the car routing update below clear those overlaps.

## Car routing and the 992 GT3 RS

- **SOURCED:** Porsche's 17 August 2022 launch studio rear image
  (`reference_images/exhaust/porsche_992_gt3_rs/direct_back.jpeg`) shows two adjacent outlets at the centre of the rear diffuser.
  The studio side image in the same folder shows the rear overhang. [Porsche launch gallery](https://newsroom.porsche.com/en/2022/products/porsche-911-gt3-rs-world-premiere-29177.html).
- **SOURCED and DERIVED:** 335/30 ZR 21 rear tyres give a nominal unloaded radius of
  (21 × 25.4 / 2 + 335 × 0.30 = 367.2) mm. The 275/35 ZR 20 fronts remain 350.25 mm.
  [Porsche technical data, page 3](https://download.newsroom.porsche.com/dam/jcr%3A1d390f77-93c3-49c0-89c7-634f5f02b26a/S22_3515_en.pdf#page=3).
- **ESTIMATE:** Approximately 38 px between outlets against approximately 530 px of rear body width in the launch rear view.
  The ratio sets a procedural target of 7% of body width. The view does not establish the exact outlet diameter, height or
  longitudinal depth. The bank silencers and their connecting elbows are packaging approximations sized from the
  existing model. They do not reproduce the OE silencer internals.
- The common car route keeps each feeder joined through the collector, converter and mid pipe in the same coordinate
  frame. The tail outlets use the current body's rear plane. The rear-engine boxer route fits the runner lanes inside
  the rear tyres and above the cradle rails. The simulated body shell is generic, so its rear plane serves as a placement
  target rather than a measured diffuser. The other cars retain simulated bank outlets, including simplified Bugatti
  and F1 layouts.
- The front wheel bypass staggers and raises the affected Supra runners so they cross the adjacent lanes after the
  tyre without touching. The W16 uses extra spacing between primary runners. The seven bundled car presets pass the
  feeder-joint, rear outlet, pipe-to-pipe and static drivetrain/wheel clearance tests. Catalyst deletion was checked
  for joint continuity and outlet position. These checks do not cover suspension travel or a factory underbody scan.

## Inside of the stock Panigale V4 and MT-07 silencers (2026-12-24)

Layout SOURCED from owners who cut theirs open. Dimensions are not, except where given. Built 2026-12-24 as `silencer_core` (`two_chamber`, `three_chamber`) in `ExhaustLayout`, on the two bikes' presets. ESTIMATE sizes:
  Panigale, scaled off the photos against the drawn 335 mm box: wall half way, valve pipe 45 mm and small tube 18 mm bore, 55 mm long, joined into one opening, valve always open,
  catalyst cans 74 x 100 mm. MT-07: three equal chambers in the drawn can, baffle opening and long tube at the can's inlet bore; the 1 in outlet is taken as the bore, and the plate drawn around it has no reference.
  Rear-wheel sim peak: MT-07 72.5 to 69.9 hp, Panigale 171.7 to 170.2 hp.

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

## DB killer (2026-12-24, `spec.db_killer`, off by default)

The insert narrows the gas bore of the outlet tip; the solver, the dyno and the sound read that bore. Drawn as a tube in the
outlet, a washer and a screw.
- https://shop.sc-project.com/en/accessories/db-killer/db-sc1r-db-killer-for-sc1-r-exhaust : sold as an insert with its own fixing screw.
- https://www.barrelexhaust.com/blogs/blogs/who-said-db-killers-cant-be-made-for-crt-scproject : slides into the outlet, held by grub screws.
- ESTIMATE, no source: 26 mm default bore (settable, `db_killer_mm`), 50 mm tube in the tip, one screw. No dimensioned page was found. Noise figures seen only as
  search summaries (2 to 5 dB quieter) and not used to set anything.

## Four-into-one collector on an inline four (2026-12-24)

Photos viewed: Delkevic 4into1 header for the Honda CB400F (4into1.com, through Bing image search): pipes run side by side into
stubs on a short cone. XForce CL4S-200-300 4-1 merge collector (carid.com): four stubs, a welded joint, one round cone.
- SOURCED: Vibrant 10308 4-1 collector, 2 in slip-over inlets, 3 in outlet, 10.12 in overall (jegs.com listing, via search
  result). Drawn shell length taken as five primary diameters.
- ESTIMATE: outlet diameter is the solver's (1.25 primary, the parts above are 1.5).
- Inline bikes with a 4-1: the collector itself (solver and drawing) is five primary diameters long, running rearward from
  the old merge point, so the header pipes keep their length.
  The merge sits 55 mm further back so the upper stubs can rise behind the sump, which takes that length out of the
  collector where the rear tyre limits it: 90 mm on the CBR1000RR-R, 56 mm on the H2R, 65 mm on the MC14. So the
  five-diameter length is NOT reached on these bikes (ESTIMATE: turn-in starts 100 mm back, 30 % spare spacing abreast, outer pipe rolls over
  the inner in the last 70 mm; `tests/unit/model/pipe/exhaust_collector_test.gd` keeps the pipes a diameter apart).

## Modular Yamaha R1M exhaust

The 2015 YZF-R1M selects the stock system in `assets/exhaust/systems/yamaha_r1m_stock.json`.
System entries refer to separate JSON entries in `headers`, `catalysts` and `mufflers`.
The files supply the display names, part IDs and geometry model IDs. The vehicle refers to
a system by its filename without the extension. Built-in shape implementations live in
the exhaust scripts.
The R1M heat shields, their fasteners and the slip-joint clamp belong to the R1M link pipe.
They stay in place when a different muffler can is fitted to that pipe.

**SOURCED.** The original 2015 geometry reuses the header, catalyst shell and muffler references
recorded in `scripts/exhaust/exhaust_r1m.gd`, including the Yamaha photo supplied to Cycle World
and stored as `reference_images/exhaust/cycleworld_2015_yzf_r1_gallery18_exhaust_swingarm_chain.jpg`.
The diagram `reference_images/exhaust/hd_sportster_slipon_muffler_install_fig_298909.jpg` documents
the Sportster's stacked exhaust and shared chassis stay.

**ESTIMATE.** An R1M muffler swap retains the sleeve and cap dimensions. Its hanger follows the
transformed muffler lug to the existing host chassis geometry. Catalyst stays use the existing
rubber-bar model between the R1M box lugs and the nearest host frame surfaces. The 2015 R1M uses
its original exhaust hardware. No OEM adapter dimensions were available for the donor installations.

Static collision proxies reported no overlap for the complete kit on the R1M and R6 in the
tested pose. They flagged rear tyre or axle contact on the CBR150R and Ninja 300, and engine,
shock or tyre contact on the Sportster and Panigale V4. These results do not cover bracket
clearance, suspension travel, full-mesh contact or multiple-view reference overlays.

### R1M stock system: how it was measured (2015 YZF-R1/R1M)

Frame: [across, ahead, up] mm from the crank, right side negative. Constants are in `scripts/exhaust/exhaust_r1m.gd`.

| Feature | Value used | Status and source |
|---|---|---|
| Two pipes enter the box, one outlet on the right | 4 into 2 into box | SOURCED: [Yoshimura fitting sheet, YZF-R1/R1M '15-](https://www.yoshimura-jp.com/files/expansion/1536824434_b7e8408d35193a39ad6fbb28ef7bf266.pdf). Its mid pipe has two inlets, a sensor boss on one |
| Pipe under the engine | 54 mm across | DERIVED: inside the 55-59 mm clamp range on the same sheet |
| Box, shields and silencer, heights and lengths | box 206-458 mm behind the crank; silencer sleeve 268 mm | MEASURED on Cycle World 2015 R1 gallery photo 08, scaled on the 1405 mm wheelbase |
| Widths across the bike | silencer centre 207 mm right, about 80 mm wide | MEASURED, about 15 mm either way: Cycle World photos 09 and 18 and mcnews DET_005 solved together, checked against the 2020 R1M from above (`reference_images/yamaha_r1m/dm_2020_r1m_05-4318.jpg`) |
| Rubber mount under the frame leg | 231 mm behind, 130 mm below | MEASURED on photo 08. The plates it joins are ESTIMATES |
| Spacing of the two pipes | 85 mm each side | ESTIMATE, right one read from the photos |
| Space ahead of the catalyst, catalyst size | 30 mm; 155 x 64 mm | ESTIMATE: no photo of an opened box was found |
| Box to silencer pipe, outlet bore | 57 mm; 50 mm | ESTIMATE |

**Not built.** The exhaust valve motor: its position was not found, so the cables end at a clip on the frame. The left bracket plate and
side-stand mount seen in Cycle World photo 19. The inside of the box beyond the three spaces above.

**Sound.** Crank held at speed, full throttle, mounted layout (2026-12-27): against the same system with the box narrowed to pipe size, the
box takes 9.0 dB off at 12,000 rpm and 1.5 dB at 4,000. Its volume smooths the pulses. The box's inside is an estimate, so this figure is too. The dyno does not use this layout: it builds the common 4-2-1 pipes without the box.

## Yamaha YZF-R6 2017 (RJ27) stock exhaust (2026-12-24)

The R6 preset is the only R6 in the library: 2017 YZF-R6 (RJ27), 1375 mm wheelbase. The bike has a 4-2-1 header, a
wide twin-catalyst box under the engine, an EXUP outlet at the box rear/right, and a long right-side titanium silencer
with a formed silver heat shield. The project previously had only the common 4-2-1 layout and a generic side can.

Sources viewed 2026-12-24:

- [Asphalt & Rubber, 2017 Yamaha YZF-R6 high-resolution gallery](https://www.asphaltandrubber.com/bikes/2017-yamaha-yzf-r6-photos/), photos Yamaha Motor USA. Saved in `docs/reference_images/exhaust/yamaha_yzf_r6/yamaha_press/`: the 3000x2000 originals `R6_2017_01.jpg` through `R6_2017_40.jpg` are downloaded (01-07 studio/motion, 08-25 road, 26-40 detail/studio). These are the accepted high-resolution R6 references; `R6_2017_04.jpg`, `R6_2017_02.jpg` and `R6_2017_28.jpg` are the current can/heat-shield checks.
- [Visordown, 2017 Yamaha YZF-R6 first ride](https://www.visordown.com/reviews/first-ride/first-ride-2017-yamaha-yzf-r6-review): `visordown_2017-03 Yamaha R6 Press Spain-23.JPG` (right side on track).
- [KFM-Motorräder, Yamaha BN6-14610-00-00 exhaust pipe manifold](https://www.kfm-motorraeder.de/item/yamaha-BN6146100000): the 2017 (RJ27) and later BN6 header/catalyst photos, saved in `docs/reference_images/exhaust/yamaha_yzf_r6/kfm_2017_bn6_header/` (`main_820.webp`, `one_820.webp`; 820x550). The 2017-2022 R6 uses **BN6-14610-00-00**, not the earlier 13S-14610-30-00; the 13S photos downloaded from a 2016 listing are a different part and are not used for the 2017 geometry. **Resolution gate:** these 820x550 files fail the high-resolution workbench's 1200x800 minimum; they are provisional method notes only and cannot support a final measured header overlay. The KFM page itself offers a 1020x680 version, still below that gate.
- [Upgarage, 2023 YZF-R6 Race genuine exhaust assembly, BN6-14610-00 plus BN6-14753-00](https://www.upgarage.com/en/ec/item/19032905/): a complete 2017-2022 BN6 exhaust with the `BN6-14610-00-00` header/catalyst and `BN6-14753-00-00` can, saved in `docs/reference_images/exhaust/yamaha_yzf_r6/upgarage_bn6_2023/` (full-size s0-s9, 1280x960). The 2023 Race bike can omit the 2017 stock can heat shield; the header/catalyst part is the same BN6. These 1280x960 originals pass the 1200x800 workbench gate and are the highest-resolution correct BN6 photographs available here; the KFM 820x550 pair remains below the gate.
- **Wrong-variant high-resolution headers screened out (2026-12-24):** image search returned two attractive 2048x1536 headers that are not BN6. A Baboon `cdn.baboon.eu/5659793/978439-1.jpg` result whose image-search query said R6 is actually the **Yamaha YZF-R1 1998-1999 (4XV)** header (product 000001821076). A Bike Part Out `IMG_5897/5898/5899` set is the **2008-2016 13S-14610-00** header (product 43771). Both were rejected and their temporary files removed; they were not used for any R6 geometry. The Upgarage BN6 images show the correct two O2 sensors; the 13S and R1 images do not.
- 2017 parts diagrams/listings: exhaust pipe assembly **BN6-14610-00-00**, silencer **BN6-14753-00-00**, oxygen sensors **2CR-8592A-20** and **BN6-8592A-10-00** (two on the RJ27; an aftermarket note calls out the 2018 USA model as having one), locating dampers **4FM-24181-00** (qty 2), muffler stays **13S-21446-00** / **13S-21435-00**, EXUP servo **2CR-85820-00-00** (Yamaha OEM listings found through search). The 2017 press material describes the titanium silencer and EXUP system; the head pipes appear stainless in the BN6 photos.
- **High-resolution service manual obtained:** Yamaha `2017 SERVICE MANUAL YZF-R6`, publication **LIT-11616-30-60 / BN6-28197-10**, 532 pages, saved at `docs/reference_images/exhaust/yamaha_yzf_r6/manuals/17-20_R6_SERVICE_MANUAL.pdf` (20.8 MB; public Google Drive folder `https://drive.google.com/drive/folders/1pGoyseIgWyQCRyEySG-5c_JdM-2dEQ-D`, file `17-20 R6 SERVICE MANUAL.pdf`). Pages **5-9 / 5-10** (PDF pages 218-219) contain the stock exhaust removal exploded drawings; rendered at 300 dpi to `service_manual_page_218_300dpi.png` and `service_manual_page_219_300dpi.png`. These high-resolution vector drawings show the four header flanges, the 4-2-1 stock exhaust-pipe assembly, the twin-catalyst box, the three stock brackets, the EXUP servo/cover and the separate stock muffler. This is the accepted high-resolution header/catalyst reference. It establishes arrangement and shape, not a dimensioned primary centre-line; the header-pipe dimensions remain unlabelled.
- [Revista Moto, 2017 Yamaha YZF-R6](https://revistamoto.com/wp_rm/2017/11/yamaha-yzf-r6-2017-alto-nivel/): describes the 2017 engine/exhaust as retaining two lambda sensors and two catalysts, matching the Upgarage image 02 twin sensors and the BN6 two-inlet box.
- [Toce Performance, 2006-2020 R6 Razor/Single Tip installation instructions](http://www.toceperformance.com/directions/R6RCS.pdf), saved at `manuals/toce_r6_with_exup.pdf`: states the EXUP servo is behind the rear shock and is removed with two M6 bolts, one each side of the shock spring. This is the 2017-2020 location; the 2017-specific illustration is not present, so the exact installed bracket orientation is not verified.
- [Graves Motorsports, R6 full exhaust installation instructions](https://www.gravesport.com/content/instructions/EXY-15R6-FTxW3%20instructions.pdf), saved at `manuals/graves_r6.pdf`: the noise-reduction valve cable clamp is on the right rearset. Used for the cable endpoint; the servo location comes from the Toce instructions.

Measurement (rework in progress, 2026-12-24): `R6_2017_04.jpg` and `R6_2017_02.jpg` are the 3000x2000 originals. The 1375 mm wheelbase scales the side photo (rear/front axle centres about 620,1437 and 2462,1465 px). The current working silencer centreline, after the high-resolution grid check, is [ahead, up] = [-342, +13] mm at the front and [-849, +148] mm at the rear (across -205 mm is an ESTIMATE: no top-view scale). The previous 374 mm / 110 mm can record was wrong because the heat shield and valve shroud constants in `ExhaustR6Model` had been entered in metres but used as scene units; the shell was 10x too small and invisible inside the can. The current heat-shield body is about 128 x 132 mm with a 148 x 160 mm formed rear cap, a 76 mm outlet, and a working can length of about 525 mm; these are provisional figures still being fitted and are **ESTIMATE**, not signed-off measurements. The 2017 press `R6_2017_28.jpg` shows the shaped rear end cap, recessed outlet and retaining screws, so the rear end is not a plain constant oval.

The 2017-2022 BN6 header photos show a 4-2-1 with two secondaries entering a **wide, flat twin-catalyst box** under the engine, not the single round catalyst used by the common layout. The box is about 173 mm long, 220 mm wide and 90 mm high; its two catalyst lanes are 110 mm apart. The two secondaries enter the front of the box, the EXUP outlet is at the rear/right, and the can's front sits at that outlet. These are photo-relative ESTIMATES: no BN6 part drawing or installed bare-frame reference found; the box is hidden by the 2017 fairing in the press photos. The 2017 can's heat shield, two bands, recessed oval outlet and the black front shroud are visible on the press photos; the BN6 header photos show the black outlet casting and the rubber mounting points.

Modelled:

- `ExhaustR6.add_box()` now runs after the four primary pipes, before the common secondaries merge into one collector. The common primary builder uses R6-specific symmetric pair merges at x = +/-55 mm (the two box lanes), so the R6 pairs end on the box inlets. The four primary paths still use the common inline-four control-point builder including its forward route; a trial that cancelled the 85 mm forward reach was reverted because the exhaust audit found all four primaries clipping the engine by 43 mm and the counterbalancer by 6 mm. The branch then adds two R6 secondaries, two catalyst lanes, the R6 catalyst box, a balance pipe between the two inner primaries, the black EXUP outlet casting and the R6 silencer.
- `ExhaustR6Model` draws the wide flat catalyst box with a silver top heat shield and two rubber locating dampers, four cast header flange plates with two stud holes each, two oxygen sensors on the secondaries just before the box (the generic single-collector lambda sensor is skipped for the R6), the formed silver silencer shield (oval sleeve, oval rear end with round outlet), two retaining bands and bolts, the silver top hanger tab, the black front valve shroud, the black EXUP outlet housing over the catalyst-box-to-can rise, the EXUP pulley and two cables to a clamp on the right rearset, and the EXUP servo behind the rear shock with its bracket and cables. ExhaustMounts hangs the two box damper anchors to the nearest frame spars with estimated steel arms/bolts. The shield/shroud constants were corrected from metres to scene units on 2026-12-24: the 0.064/0.075 values had been 6.4/7.5 mm scene radii, so the heat shield and black shroud rendered inside the 110 mm can; they are now 0.64/0.75 scene units (64/75 mm radii).
- The R6 box has two 72 mm catalyst lanes in parallel; the exhaust report now counts two catalysts. The EXUP valve is represented by its outlet casting/housing plus pulley/cables/servo, not by a moving butterfly; the preset's `exhaust_valve` remains false. The simulated exhaust flow uses the new twin-catalyst path, so the mounted R6 gas path is no longer the common layout.

Gaps and limits:

- **Flange-plane perspective (2026-12-24):** the Upgarage BN6 close-up has four visible flange bolt holes, one per port. Fitting the four ports plus those four known flange holes gives **RMS 8.9 px, focal 5303 px**, using only the known cylinder-head flange plane. This fit shows the common **0.85/0.60** forward reach is materially closer to the photographed headers than the 0.30-0.36 reductions, which had been driven by the unreliable KFM box-top camera. The R6-specific forward override is therefore back at **0.85/0.60**; the pair merges and the rest remain R6-specific. The 0.30/0.15 trial with the shorter reach clipped the engine by 5 mm, and the zero-reach trial clipped by 43 mm / counterbalancer 6 mm. The flange-plane fit still leaves the forward/inner pipes and box out of alignment, so this is a corrected perspective, not a finished header.
- The header flange plate size/hole positions and the balance-pipe station (y=1.95 scene units, just below the ports) are ESTIMATES from the BN6/Upgarage photos; no flange drawing or balance-pipe dimension was found. The balance pipe is drawn from the two common inner primary paths, so its exact angle follows those paths rather than a measured R6 crossover.
- The catalyst box dimensions/position, its two catalyst lanes, the silver top shield and the rubber bobbins are photo-relative ESTIMATES; the 2017 fairing hides the box on the installed bike. The BN6 header photos are correct for 2017-2022, but the 2023 complete-exhaust photos show a Race bike (same BN6 header/can part numbers, possibly without the 2017 stock can heat shield). The box shell is a simplified superellipse, not the formed pressing; there is no central seam, no exact catalyst honeycomb, no O2 sensor boss and no head-shield fixings.
- The EXUP valve is an outlet casting/housing with a pulley and two cables through the right-rearset clamp to a modelled servo of `2CR-85820-00-00` behind the rear shock. No butterfly is modelled. The servo/cable shape comes from the Upgarage BN6 photos and the location from Toce; the servo bracket/backplate and two arms are attached to the shock upper-eye area as an ESTIMATE, because no 2017 frame-bracket drawing was found. The 2017 bracket cover (5VY-85829-01) is not identified/modelled. The can across position, the shield's exact cross-section, the black valve cover outline, the retaining bands and the outlet recess are estimates. The R6 shield in the photo has a formed, stepped end; the current model uses a flared oval rear cap but still does not reproduce the pressed step/bead or the two end-cap screws at the correct stations.
- The R6 2017 silencer is titanium; the material is a colour approximation. The two locating dampers (`4FM-24181-00`) are modelled on the box top; ExhaustMounts hangs their anchors to the nearest frame spars with estimated arms/bolts, because no 2017 R6 frame-bracket drawing was found. The can uses the common hanger/mounts, and the silver hanger tab is a separate visible lug. The two O2 sensor bodies/bungs are modelled on the secondaries, but their exact stations, orientation and the sensor lead routing (ExhaustMounts routes both to the nearest pivot/down-tube) are estimates; the 2018 USA one-sensor variant is not selected by the preset. The high-resolution 2017-2020 service manual's exhaust-removal parts list shows **one** O2 sensor (USA manual); that is a market/variant difference to resolve before changing the European two-sensor build. No head-shield fixings or servo cover (5VY-85829-01) are built; the box-to-frame brackets are the estimated arms above.
- The `exhaust_audit` now reports no geometry clips after the box was lowered and the outlet moved outboard; the catalyst-to-collector joint is 90 deg inside the box, and the catalyst is a chamber, so that bend is not a measured R6 pipe route.
- The exhaust-only overlay (`r6_2017_exhaust_overlay.png`) aligns the can and valve housing to the studio photo on the axle
  fit, but the reference fairing hides the headers/collector and the photo is not a pure side view; the shield cross-section
  and the can's across position remain estimates. The whole-bike overlay (`r6_2017_side_overlay.png`) does not line up the
  fairing/frame proportions and is not used as geometry proof. No transparent view of the exhaust-to-swingarm/tyre
  clearance was saved; the `exhaust_audit` report shows no tangles.
- The exhaust report lists the R6 can as 110 mm because the layout has a round can of that diameter; the exterior R6 heat shield is larger (working estimate 128 x 132 mm body, 148 x 160 mm rear cap), drawn by `ExhaustR6Model`. The unit correction that made the shield visible is not yet a finished shape: the 2017 press shows a pressed/stepped edge and recessed outlet that the simple oval/flared shell does not yet reproduce.

- **User decision (2026-12-24):** cross-reference between the available reference views is permitted, and the O2-sensor variant is not important. The target is fixed as the **Euro BN6 two-O2 build** shown on the Upgarage BN6 exhaust; the US one-O2 service-manual variant is not a geometry blocker. The high-resolution KFM and Upgarage views will be cross-referenced with the service-manual drawing to derive photo-relative measurements; these remain **ESTIMATE** where no dimensioned BN6 drawing exists.
- **Blender static geometry (2026-12-24):** the current R6 exhaust was exported from Godot, joined into one static object **R6ExhaustStatic** in Blender 4.3.2 (**29,110 verts / 46,808 tris / 47 materials**), and written to `assets/models/yamaha_yzf_r6/exhaust_static.glb` with `tools/blender/r6_exhaust_static.blend`. This is the current 0.85-forward geometry; it is not wired into the game or presented as the final shape. The Blender export/static scripts are under `tools/blender/`. The static mesh uses the current geometry, not a new hand-shaped header; the flange-plane camera is the better starting perspective for a hand pass.
- **Perspective cross-reference (2026-12-24):** fitting the four port centres, the two box front inlets, and the measured can front to the complete Upgarage BN6 assembly gives **RMS 13.3 px** (focal 18074 px); the four ports fit under 1 px and the can front 1.5 px, but the current model's can centreline still sits below the photographed Race can. The KFM header-only view with the current box top gives RMS 39.1 px (focal 24600 px). Both renders show the primaries still too far forward in the KFM view even after the 0.36 reach change; the perspective and primary fit are in progress, not final.
- **Cross-reference finding (2026-12-24):** the KFM BN6 part views (`main_820.webp`, `one_820.webp`, both 820x550) show **two circular catalyst outlet stubs** at the rear face of the catalyst box. The current `ExhaustR6` layout merges the two catalyst lanes into a single collector/outlet, and the model box shows one outlet. A trial that routed both lanes directly to the can front was rejected: `exhaust_audit` reported tangles 2 and collector clips of 9-32 mm against the shock/linkage (`RockerEye`, `ShockEye`, `LinkRodEye`). A second trial with two short outboard stubs also failed (catalyst/outlet tangles, 144 deg joint). The flow was reverted to the single collector, test PASS and audit 0 clips. **Visible geometry:** two outlet sleeves (`R6CatalystOutlet1/2`) are now drawn at the box rear at the two catalyst lane stations (x = +/-55 mm, y = box centre + 25 mm, z = BOX_REAR to BOX_REAR + 10 mm), with radius 36 mm. This makes the bare BN6 box show the two KFM outlet stubs while the merged flow collector remains for the shock-safe route; the box-to-EXUP two-outlet flow path is still an approximation and must be reworked before the final. KFM is 820x550 and is a cross-reference, not a final verification image.

**High-resolution header reference now present; primary dimensions still unresolved (2026-12-24):** the Yamaha
2017-2020 service manual **LIT-11616-30-60** is now obtained; pages 5-9/5-10 show the stock four-flange 4-2-1 exhaust
and twin-catalyst box at high resolution. This satisfies the high-resolution reference gate and confirms the
arrangement, the two catalyst inlets and the separate stock muffler. It does **not** label primary centre-lines,
forward drop or pair-merge stations, so those remain photo/diagram-relative ESTIMATES. The KFM 2017 BN6 listing
(820x550; largest listing image 1020x680) remains below the workbench gate of 1200x800. The Upgarage 2023
complete BN6 assembly (1280x960) now passes; its two O2 sensors confirm the European BN6 variant, while the
high-resolution service manual's US parts list shows one O2. The 2016 13S header is a different part and was removed.
The four primary tubes therefore still use the common inline-four control-point route (with their pair merges
moved); only the R6 pair merges, balance pipe, flanges, secondaries, twin-catalyst box, EXUP and silencer are
R6-specific. The overlay/pick workbench is in `tools/diagnostics/overlay_fit_tool.py`; it
records the SHA-256/resolution and refuses to label an allowed low-res pass as verified.

Tests and checks: `tests/unit/exhaust/r6_exhaust_test.gd` passes (two separated catalyst lanes, four header flanges,
balance pipe, symmetric pair merges, EXUP pulley/clamp/servo nodes, box/shield nodes and the two box-mount arms, two O2
bosses and the second sensor lead, can hanger/shield nodes, can start/end at the measured stations, 374 mm can, recessed
tail);
`exhaust_audit.gd -- yamaha_yzf_r6` reports no geometry clips, no tangles and a 90 deg catalyst-to-collector joint inside
the box; `tools/diagnostics/exhaust_report.gd` gives the R6 layout 3268 mm with two catalysts (the reported can is the
110 mm round layout shell; the shield mesh is larger). Saved checks are in
`docs/reference_images/exhaust/yamaha_yzf_r6/checks/`: the before/after side, side-solo, rear, rear-solo and top renders,
`r6_exhaust_solo_side.png`, `r6_2017_exhaust_overlay.png` (exhaust-only overlay) and `r6_2017_side_overlay.png`
(whole-bike full overlay, not clean because the model's fairing/frame proportions differ from the photo). The 2017 R6
references are in `docs/reference_images/exhaust/yamaha_yzf_r6/yamaha_press/`, `kfm_2017_bn6_header/`,
`upgarage_bn6_2023/`, `manuals/` and `visordown_2017-03 Yamaha R6 Press Spain-23.JPG`. The 2016 13S photos were removed
because that is a different header/catalyst part. `exhaust_anchor_test.gd` in the current tree has an unrelated
`yamaha_mt07` fixture drift; the R6 test is separate.

### Outlet liner and band clearance

- SOURCED for construction only — Harley-Davidson Sportster slip-on installation diagram, [figure 298909](reference_images/exhaust/hd_sportster_slipon_muffler_install_fig_298909.jpg), items 3 and 8. Both bands wrap around a continuous pipe. Their centres are open. This reference supplies no dimensions for other silencers.
- SOURCED for appearance only — [992 GT3 RS direct rear photograph](reference_images/exhaust/porsche_992_gt3_rs/direct_back.jpeg). Reflections are visible on the inside near each lip with a darker bore farther in. The photograph provides no depth measurement.
- ESTIMATE — The shared procedural renderer retains the existing outer band radius, width and placement. The annular opening uses the existing pipe radius less the renderer wall allowance. This removes the hidden cap across the pipe without assigning new preset measurements. The shade falloff, finish and carbon gradient are visual estimates in units of each existing liner radius. No changes to solver sizes or authored model assets.
- Diagnostic on the CBR1000RR-R SP scene — before the change the centre ray crossed both strap caps and the muffler clamp. Afterwards it reaches the midpipe without hitting a band. Outlet views at 0, 18, 48 and 70 degrees of camera yaw check depth and parallax only. OEM bore dimensions, model-specific internal construction, photo overlays and all-preset clearance remain unverified.

## Turbo seating on the exhaust (2026-12-27)

- Manifold into the side of the turbine scroll, shaft across the flow, downpipe off the shaft end: SOURCED from
  `docs/reference_images/sectioned_garrett_turbocharger.jpg` and a 2JZ single-turbo swap photo
  (cxracing.com, Tacoma 2JZ-GTE kit, car photo 30). No photo of the M276 or Bugatti joint was checked.
- ESTIMATE: 135 mm from the header merge to the turbine flange on the Bugatti (`FLANGE_NECK`).
- ESTIMATE: a tapered inlet necks each manifold into the turbo's drawn inlet duct; no photo of a real flange was measured.
- Checked in renders from three angles per turbo (M276, DE30LA geometry shared, Bugatti, Supra, inline six), 2026-12-27.
- A car secondary longer than 300 mm end to end keeps its routed path (`SLIP_REDRAW`); shorter ones still get the one-bend redraw.

## Shut-throttle roar: header pairing, exhaust valves and idle vacuum (checked 2026-12-24 and 2026-12-27)

- YZF-R1 2015: headers join 1-2 and 3-4, then a 5.2 L chamber. Two passages run from chamber to silencer, one shut at low and mid
  rpm and open at high rpm: SOURCED, Presto (Yamaha importer), https://www.presto-corp.jp/lineups/15_yzf_r1/ . The gas path has the
  pairing; it does not have the valve. Open: passage bores and the opening rpm.
- CBR1000RR-R: which headers pair is NOT SOURCED. 1-4 / 2-3 makes the sim's roar about 10 dB quieter, which is not evidence; left alone.
- CBR1000RR-R exhaust valve: `ExhaustValve` adds its drop to the mean backpressure only. Trial with the same closed area as a 20 mm
  orifice joined into the mid pipe (14.8 mm radius): shut-throttle level 5.6 to 4.0 Pa on a blip. Not in the game.
- Model a sudden narrowing as its own pipe (`core`), not as a step in `radii`: the step rings and gives false levels.
- Idle vacuum, sim against manual: R1M 42 / 26.0 kPa (2015-17 manual, read in a search extract only), H2R 52 / 33.3 +-2.7 kPa (H2R manual, same). Open. Twice the
  idle air changes the roar by under 1 dB.

## Bugatti W16 header ports (2026-12-27)
- SOURCED: Veyron manifold photo, https://racecarsdirect.com/content/UserImages/131703/742793.jpg: each manifold has one flat flange face with four
  ports in a straight row and a short cast runner into the turbo. Veyron, assumed to carry over to the Centodieci.
- Drawn: both ports of each pair on the outer row's face, a quarter of the station pitch either side along the crank (ESTIMATE, not measured).
  Car clash test: Bugatti 152 before, 0 after. Inner-row primaries 927-1300 mm before, 714-1086 mm after.
- Open: the real manifold is short and cast, with the turbo bolted to it; ours are long separate tubes. The engine model does not stagger the two
  narrow rows along the crank.

## Clearance fixes (2026-12-28)

No new source and no new dimension. Each value below is a fit offset against this model's own parts, **ESTIMATE**, not a
measurement of the motorcycle.

- R6 header flanges are square to the port, so they lean with the head (they were upright).
- R6 secondaries: upper inlet 19 mm above the box centre (was 25), to pass under the gearbox case, and lower inlet 30 mm
  below it (was 25), so headers 1 and 4 miss the upper pipe; the upper sensor sits level.
- R6 header forward reach 0.36 (was 0.34), so header 1 clears the crankcase front. The 0.85/0.60 reach quoted in the
  2026-12-24 flange-plane note above is not what the code holds.
- R6 can centre line 218 mm from the crank plane (was 205), outboard of the swingarm brace.
- R6 EXUP servo 7 mm further back, its arms 1 mm further out, against the shock body, and the cables held on top of the right rearset boss by
  a clamp that stands on it.
- R6 outlet now follows the tail pipe size setting (28 mm radius when unset).
- A long 4-into-1 (H2R): the merge sits low enough for the two upper pipes to pass under the gearbox case, and the run
  under the sump comes down with it, clear of the oil filter cover.
- W16: spacing between header lanes 1.5 times the common gap (was 2), so primaries 6 and 7 miss the secondary.
- A clamp is no longer drawn where a turbine stands in place of the pipe.
