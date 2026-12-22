# Rear suspension and swingarm pivot references

What `scripts/model/bike/rear_suspension.gd` and `swingarm.gd` were drawn from (viewed 2026-12-22). A preset picks its layout with `rear_suspension` in the `drivetrain` block; the key only affects the 3D model.

The pictures establish which part bolts to which, the order of the bolts and rough proportions. No maker's pivot, link or shock mounting positions in millimetres were found, so **every length in the code is an estimate**, scaled to the space between the swingarm pivot and the rear tyre.

| Layout | Presets | Source | What it shows |
|---|---|---|---|
| `link` | Honda CBR250RR (MC51) presets | [CBR250RR swingarm and link, eBay photo found through Bing Images](https://www.bing.com/images/search?q=Honda+CBR250RR+2017+frame+swingarm+pro-link+rear+suspension+naked+chassis); proportions from [Honda's CB500X Pro-Link drawing](https://www.bluestradatours.com/wp-content/uploads/2025/01/Honda-Pro-Link.jpg) | Rocker bolted to a bracket on the swingarm, shock on its front corner, rod from its lowest corner forward to the frame. The frame casting ends in a round boss at the pivot |
| `frame_rocker` | Ducati Panigale V4 | [2023 Panigale V4 parts diagram, found through Bing Images](https://www.bing.com/images/search?q=Ducati+Panigale+V4+rear+suspension+linkage+shock+single+sided+swingarm+engine+pivot+side+view+naked), [link rod photo](https://www.motocorsestore.com/43625-large_default/aluminum-rear-suspension-link-rods-kit-panigale-v4-streetfighter-v4.jpg) | Rocker's front bolt on an engine bracket, rods from its lowest corner back up to the swingarm, shock on its rear end |
| `frame_rocker` | Kawasaki H2R | [Ninja H2 close-up](https://www.mcnews.com.au/wp-content/uploads/2014/11/15ZX1000N_Rear_shock.jpg), [2022 H2R specification](https://www.kawasaki.com/en-us/products/ProductSpecSheetPDF/2022-ninja-h2r) | Same order as the Ducati. The H2R has a single-sided swingarm on a mounting plate, so the preset is now `single_sided` |
| `frame_rocker` | Kawasaki Ninja 300 | Uni-Trak arm and rods, thumbnail only, [Bing Images](https://www.bing.com/images/search?q=Kawasaki+Ninja+H2+single+sided+swingarm+mounting+plate+Uni-Trak+linkage+shock+parts+diagram) | One rocker with a wide pivot and two rods. Its place on the frame is inferred from the H2 |
| `frame_rocker` | Yamaha RD350 (1983, YPVS) | [31K swingarm with its relay arm](https://motoparts22.com/images/galleries/product/full/28502_1691131853.JPG) | Two rods hang from the arm to a relay arm that reaches forward. A single shock: the twin shocks belong to the 1973 RD350 |
| `horizontal_back_link` | Kawasaki ZX-25R, ZX-25R SE | [ZX-25R linkage photo](https://www.webike.id/news/wp-content/uploads/2020/06/shock-belakang-zx-25r.jpg) | Shock lying above the arm. Bowed rocker: middle bolt to the arm, front bolt to a rod going down, rear bolt to the shock |
| `twin_shock` | Harley Sportster 883 | [Sportster swingarms, thumbnails, Bing Images](https://www.bing.com/images/search?q=Harley+Sportster+883+swingarm+pivot+frame+rear+shock+mount+side+view+bare+frame) | One-piece fork, shock lugs just ahead of and above the axle slots |

## Known gaps

- **MT-07 and R1M** keep the default `link` layout, which is not verified for them. The MT-07's shock is reported as [mounted horizontally on the engine hanger](https://www.autoby.jp/_ct/17292111/album/16785300/image/16838673?fr=al); no picture of its linkage could be read, so it was left as it was.
- **CBR1000RR-R, CBR150R, MC14, Ninja 150 RR, V3R 900, TRX520** also use the default without a picture of their own.
- The ZX-25R tie rod's lower bolt is hidden in the photo. It is assumed to be on the frame just above the pivot.
- The Panigale's shock really sits to the left. Ours is on the centreline because the model's rear exhaust header runs down that side.
- The pivot plates close in from engine-wide frame rails, which is how this model's frame is built, not a copy of any one frame. On carburetted bikes they pass behind the airbox.
- Nothing moves: the linkage is drawn at one ride height, with no suspension travel.
