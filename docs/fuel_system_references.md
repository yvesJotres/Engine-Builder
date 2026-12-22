# ZX-25R fuel tank, air cleaner and fuel system references

Applies to `kawasaki_zx25r` and `kawasaki_zx25r_se`. Diagrams are the 2024 ZX-25R SE OEM parts fiche; the non-SE is
assumed to share them (not checked). Other presets keep the plain tank and draw no air cleaner.

Base URL: `https://www.powersportskawasaki.com/partFinder/fiche/kawasaki/2024/zx250-ninja-zx-25r-se/`

| Page | Supports |
|---|---|
| `4-air-cleaner` (E1130) | lower case over the four stacks, flat panel element 11013, ribbed lid, seals, ram air duct 39045 from the front into the case |
| `19-fuel-injection` (E1530) | ECU 21175 in a rubber holder 92161 on the air cleaner lid; crank sensor, sensors |
| `17-throttle` (E1510) | injector rail in two halves 49056 joined by a centre tee 31064 where the hose enters; injectors 49033 |
| `18-fuel-pump` (E1520) | pump module 49040 bolted up into the tank floor with its level float; hose 51044 |
| `49-fuel-tank` (F2410) | tank 51093 shape: hump with filler on top, narrow rear with knee recess, cover panels |

The ECU on the air cleaner lid is also shown in a workshop photo:
`https://livedoor.blogimg.jp/ds_brog/imgs/f/5/f50327d6.jpg` (2りんかん article on the ZX-25R intake and ECU).

## Estimates, not measurements

No dimensioned drawing or scan was found. All of these are read off photos and diagrams by eye:

- air cleaner case, element and duct sizes, and the box position relative to the stacks
- tank section widths and heights; the depth of the arch over the air cleaner is set by the drawn box
- pump flange, motor and nipple sizes; pump position along the floor
- injector and tee sizes; hose routing

## Not drawn

Fuel level float inside the tank, breather and drain hoses, evaporative system, air switching valve and hoses, intake
air temperature sensor, velocity stacks inside the case, tank side covers, filler cap detail.

## Fit with the frame

The frame reads `EngineModel.intake_envelope()` and routes the tank mounts, rails and seat round the air cleaner and ECU.
The ram air duct is kept inboard of the lower frame tubes; its path is an estimate.
