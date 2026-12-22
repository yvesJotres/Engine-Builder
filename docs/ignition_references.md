# Ignition geometry references

Code: `scripts/model/engine/ignition_hardware.gd`. Status 2026-12-22: renders reviewed on eight presets; engine-only views, not on the assembled bike.

## Sources
- MC22 service manual (`docs/manuals/cbr250rr_extracted`, p0008, p0266-p0270): 7-projection pulse rotor, two pulser coils 15° apart, coils #1/#4 and #2/#3 with HT leads and caps, under the tank. Used for MC14 (related model, not confirmed identical).
- [ZX-25R SE ignition diagram](https://www.powersportskawasaki.com/partFinder/fiche/kawasaki/2024/zx250-ninja-zx-25r-se/23-ignition-system): four stick coils, toothed rotor on the right crank end, pulsing coil on a crankcase bracket.
- [CBR250RR K64 wire harness](https://www.hondacengkareng.com/catalogs/katalog-suku-cadang-honda-cbr-250rr-k64j-2/f-38-wire-harness-katalog-suku-cadang-honda-cbr250rr-k64j/): two coils (30511, 30512) and noise suppressor cap.
- CBR150R K45 parts listings: coil 30510-K45-N01, cap 30700-K45-N01.
- iFixit Sportster spark plug photo: one plug per head, left side, angled, boots and leads to a coil under the tank.
- TRX520 2021 OEM head diagram (Partzilla): plug screwed into the side of the head.
- [Denso plug dimension drawings](https://www.denso.com/global/en/products-and-services/automotive-service-parts-and-accessories/plug/iridiumpower/lineup.html): thread, reach and hex; insulator and terminal heights scaled from the drawing using the 19 mm reach.
- Stick coils: photos for Panigale V4, MT-07 (F6T558), Ninja 300 and ZX-25R diagrams; mbworld AR15.12-P-2003FH for M276 coil-on-plug.

## Estimates and gaps (not verified)
- Stick coil on: CBR1000RR-R, R1M, V3R900, H2R, W17, W16, flat-plane V8: assumed.
- Coil positions and sizes, lead routing, side plug angle (45°) and its side on the TRX520.
- Stick coils are shorter than the listed 130-145 mm: the drawn head and cover stack is shorter.
- ZX-25R tooth gap position; rotor and pickup size; MC14 rotor side.
- Not built: triggers on every other preset, RD350 breaker points, generator-side pickups, CDI units and ECUs on other presets, the rest of the wiring harness.

## ZX-25R ECU and wiring

- ECU 21175 sits in a rubber holder on the air cleaner lid (OEM Fuel Injection diagram E1530; workshop photo
  https://livedoor.blogimg.jp/ds_brog/imgs/f/5/f50327d6.jpg). Black ribbed box with two multi-pin couplers.
- Trigger rotor has 15 teeth (OEM ignition parts list, "ROTOR,15T"). The position of the gap is estimated.
- Estimates: ECU size, coupler positions, and the routing of the coil, injector and pickup wires. The ECU and wiring
  are drawn for the ZX-25R only.
