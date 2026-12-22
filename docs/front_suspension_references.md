# Front suspension references

What `scripts/model/bike/forks.gd` was drawn from (viewed 2026-12-22). A preset picks its fork with `fork_model` in the `geometry` block and gives its figures in `fork_tube_mm`, `fork_travel_mm`, `rake_deg` and `trail_mm`. The keys only affect the 3D model. Leave out any figure that has no source: the model then uses the default below.

## Figures per bike

| Preset | Fork | Tube mm | Rake | Trail mm | Travel mm | Source |
|---|---|---|---|---|---|---|
| Ducati Panigale V4 | inverted | 43 | 24.5° | 100 | 120 | [mcnews](https://mcnews.com.au/ducati-panigale-v4/3), [UltimateSpecs](https://www.ultimatespecs.com/motorcycles-specs/ducati/ducati-panigale-v4-2020) |
| Kawasaki H2R | inverted | 43 | 25.1° | 108 | 119 | [Kawasaki 2023 sheet](https://www.kawasaki.com/en-us/products/ProductSpecSheetPDF/2023-ninja-h2r), [bikez, 2022](https://bikez.com/motorcycles/kawasaki_ninja_h2r_2022.php) |
| Honda CBR1000RR-R SP | inverted | 43 | 24° | 102 | not found | [Webike](https://japan.webike.net/moto_news/latest-news/20200326-honda-launches-the-big-super-sport-cbr1000rr-r-fireblade-sp/) |
| Yamaha R1M | inverted | 43 | 24° | 102 | not found | [Yamaha 2020 factsheet](https://cdn2.yamaha-motor.eu/prod/product-assets/2020/YZF1000R1SPL/Factsheets/2020-YZF1000R1SPL_en-GB.pdf) |
| Honda CBR250RR (MC51), three presets | inverted | 37 | 24.5° | 92 | not found | [Honda factbook](https://global.honda/factbook/motor/CBR250RR/201704/P08.pdf), [Motor-Fan](https://motor-fan.jp/article/27421/2/) |
| Honda CBR150R K45R | inverted | 37 | 25° | 91 | 120 | [autofun](https://www.autofun.co.id/berita-motor/simak-spesifikasi-all-new-honda-cbr150r-2021-kena-update-fitur-dan-desain-makin-agresif-22412), [motorcyclespecs](https://motorcyclespecs.co.za/model/Honda/honda_cbr150r_21.html) (its rake and trail labels are swapped) |
| Kawasaki ZX-25R, ZX-25R SE | inverted | 37 | 24.2° | not found | not found | [custom_3d_parts.md](custom_3d_parts.md) |
| Honda V3R 900 | inverted | not published | not published | not published | not published | [photos](https://www.bing.com/images/search?q=Honda+V3R+900+E-Compressor+front+wheel+fork+brake+caliper) |
| Yamaha MT-07 (2014) | conventional | 41 | 24°50′ | 90 | 130 | [Yamaha](https://global.yamaha-motor.com:443/business/mc/lineup/mt/mt-07.html) |
| Harley Sportster 883 | conventional | 39 | 30° | 117 | 92 | [Iron 883 media kit](https://h-dmediakit.com/assets/documents/motorcycles/specs/models/us/iron-883.pdf), [motodealers](https://motodealers.co.uk/bikes/harley-davidson/sportster-iron-883/2018/specs) |
| Kawasaki Ninja 300 | conventional | 37 | 27° | not found | not found | [custom_3d_parts.md](custom_3d_parts.md) |
| Honda CBR250RR (MC14) | conventional | not found | 26° | 97 | not found | [Honda 1986 release](https://global.honda/jp/news/1986/2860411c.html) |
| Yamaha RD350 (1983) | conventional | 32 | 26° | 96.5 | 140 | [motorcyclespecs](https://www.motorcyclespecs.co.za/model/yamaha/yamaha_rd350lc%2083.htm), see the gaps |
| Kawasaki Ninja 150 RR | conventional | 33 | not found | not found | not found | [Webike](https://japan.webike.net/KAWASAKI/Ninja+150RR/13257/m-spec/) |
| Honda CBR150R K45N | conventional | 31 | not found | not found | not found | [Wikipedia](https://en.wikipedia.org/wiki/Honda_CBR150R), model column uncertain |

Defaults where nothing was found, all estimates: 37 mm conventional or 43 mm inverted tube, 25° rake, 120 mm travel, and a steering axis 30 mm behind the legs.

## Derived from those figures

- **Steering axis:** parallel to the legs and behind them by `tyre radius × sin(rake) − trail × cos(rake)`. That puts the published trail on the ground: 24 mm on the H2R up to 49 mm on the RD350.
- **Steering head height:** the lower yoke clears the tyre with the whole travel used up, plus 22 mm to the yoke's centre for the mudguard, half the yoke and 10 mm of air (estimate). The forks come out 574 to 630 mm from the axle to the top of the tube.
- **Leg spacing:** the disc and its tone ring, 3 mm of air, then the axle casting. 174 to 221 mm between leg centres.

## Shapes taken from photos

- CBR250RR fork assembly and feet (listing photos on junkyard-parts.com and auctions.yahoo.co.jp) and R1 2015-19 fork feet (eBay photos), all found through Bing Images: casting round the stanchion ending about 110 mm above the axle, axle boss about 46 mm wide closed by two pinch bolts, caliper lugs behind, outer tube about 1.3 times the stanchion with a collar about 1.5 times at the seal.
- R1 front end: yokes are plates square to the legs, with a round boss at each tube and the stem boss behind them.
- MT-07 and Sportster fork assemblies (yamahaforktubes.com, hdforums): slider over the lower half of the leg with the seal on top, lower yoke roughly a quarter to a third of the way down.

## Known gaps

- **RD350:** one page gives 32 mm tubes for 1983 and another gives [35 mm for the 1990-92 RD350R](https://www.moto-data.net/yamaha/rd-350r-1990-1992/m:amp). Its rake and trail come from a listing for another year.
- **TRX520:** the real machine is a quad with [double wishbones](https://www.honda.co.uk/atv/models/trx520-foreman/specifications.html). The game draws it as a two-wheeler, so it gets the default fork.
- Casting widths, yoke thickness, bolt sizes, the wheel collar and the mudguard stays are visual estimates.
- Not drawn: steering damper (Panigale), adjusters on the fork caps, the Sportster's rubber gaiters, one-piece handlebars for the MT-07, Sportster and RD350 (all bikes have clip-ons).
- Every `twin_330` bike gets two front discs. The number of discs was not checked per bike.
- Nothing moves: the fork is drawn at full extension and does not turn or dive.
