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
