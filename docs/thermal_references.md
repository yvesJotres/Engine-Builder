# Thermal simulation references

## Visible exhaust wall glow

- **Sourced:** The [Draper point](https://en.wikipedia.org/wiki/Draper_point) is approximately 525 °C for barely visible red incandescence under dark viewing conditions. [Thermal emission](https://www.gerardharbers.com/cie_book/illuminants/blackbody.html) shifts from dim red toward orange and yellow as temperature rises.
- **Sourced:** Motorcycle exhaust thermal analysis treats gas, metal and outside air separately. [SAE 2016-01-1080](https://saemobilus.sae.org/articles/motorcycle-dual-exhaust-muffler-design-improvement-eliminate-failure-caused-thermal-stress-2016-01-1080)
- **Estimate:** The visual model uses a soft onset from 550 to 650 °C at the pipe wall. Gas temperature decays toward ambient along the existing routed length, and simulated port mass flow controls how strongly the gas heats the wall. The 0.65 m⁻¹ cooling coefficient, 2 kg/(m² s) half-coupling flux, wall response times and visible emissivity are generic estimates. Exact surface temperatures and brightness have yet to be calibrated by preset.
- **Scope:** Exposed hot-gas tubing can emit. Packed can shells, catalyst covers, outlet trim and hardware are shaded with their normal materials. An unpacked megaphone is exposed tubing. This model does not change exhaust geometry.

The [S 1000 RR owner report](https://s1000rrforum.co.uk/threads/glowing-red.11347/) describes 10–15 seconds of visible red on the two inner headers at startup. The startup glow diagnostic uses the existing CBR1000RR-R inline-four exhaust and an illustrative gas-temperature and flow history to reproduce that pattern. The temperatures displayed are simulated wall temperatures. Neither the thermal inputs nor the geometry describe a measured BMW setup.

Run the diagnostic from the project with Godot using `-s tools/diagnostics/exhaust_startup_glow.gd`. Add `--headless` to check the sequence or append `-- --capture` to render stills into `.godot`.

Code: `scripts/sim/cooling.gd`, `thermal_balance.gd`, `oil_thermal.gd`. Enabled on the liquid-cooled four-stroke bike presets (see the generic values below), with the R1M's own core sizes. Looked for figures on 2026-12-27; Yamaha and Honda service-manual cooling values were not reachable online.

## Heat paths

Gas → walls (Woschni, `cylinder.gd`) → coolant → radiator → air. Friction → oil → air (sump and oil cooler) and → coolant (water-cooled case).
Radiator and cooler: effectiveness-NTU, crossflow, both unmixed (Kays & London), air side from Chang & Wang (1997) louvred-fin correlation.

## R1M values

| Value | Used | Status |
|---|---|---|
| Radiator core width, height | 256 x 218 mm | ESTIMATE, from photos (`cooling_r1m.gd`, about 15 mm) |
| Radiator core depth | 22 mm | ESTIMATE |
| Oil cooler core | 190 x 144 x 40 mm | ESTIMATE, from photos, left side mirrored |
| Fin and louvre geometry | constants in `cooling.gd` | ESTIMATE |
| Coolant in the circuit | 2.25 L → 8400 J/K | ESTIMATE: an unopened owner-manual search snippet, model year not stated |
| Oil | 3.9 L → 6600 J/K | ESTIMATE: [Webike 2015 R1M spec table](https://thai.webike.net/news/en/?p=22414), unit not stated |
| Head and cylinder metal | 18000 J/K | ESTIMATE (about 20 kg aluminium) |
| Wall to coolant | 450 W/K | ESTIMATE: 5 kW/(m2 K) over about 0.09 m2 of jacket |
| Oil to coolant | 150 W/K | ESTIMATE |
| Sump to air | 30 W/K | ESTIMATE |
| Water pump at redline | 150 L/min | ESTIMATE |
| Oil through the cooler at redline | 40 L/min | ESTIMATE |
| Thermostat | 82 to 95 °C | ESTIMATE |
| Fan | on 103 °C, off 98 °C | ESTIMATE |
| Air speed through core | 0.3 x road speed, fan 2.5 m/s, still 0.3 m/s, dyno cell 10 m/s | ESTIMATE |

No value was adjusted to make a temperature or dyno figure come out right.

## Known gap: R1M flat out

Held wide open at 200 km/h for 3 minutes the R1M reads 128 °C coolant (131 °C oil) in `cooling_test`; a real one sits about 100 °C (ESTIMATE, no sourced figure). The radiator model sheds about 402 W/K against about 41 kW of heat. The airflow share and fin geometry behind that are both ESTIMATE; fixing it needs sourced values, not tuning.

Sensitivity at 200 km/h (same model, not sourced values): airflow share 0.3 gives 402 W/K, 0.5 gives 528, 1.0 gives 737; a 30 mm core at share 0.3 gives 482. The water side (about 7100 W/K) does not limit it. The heat load is itself probably low (see Not modelled), so raising airflow alone to reach a temperature would be fitting.

Searched 2026-12-28, not found: R1 radiator core dimensions, pump flow, airflow share through a motorcycle core, coolant heat share, fin geometry. Worth getting: the Yamaha service manual, a measured 2CR-12461 radiator, and the full text of [SAE 2009-32-0138](https://saemobilus.sae.org/papers/simultaneous-evaluation-aerodynamics-air-cooling-performances-motorcycle-using-cfd-analysis-2009-32-0138) (abstract read; measures velocity through motorcycle heat exchangers) and SAE 2007-01-1396 (Ducati 999 radiator, title only).

## Not modelled

- Heat from the exhaust port walls into the coolant, so the radiator load is low compared with a real heat balance.
- Boiling and the pressure cap; coolant loss.
- Oil pressure: no R1M pump, relief or clearance data, so it stays off.
- Air-cooled engines.

## Generic values for other liquid-cooled four-stroke bikes

All ESTIMATE, scaled from the R1M by r = displacement / 998 cc and written into each preset:

| Value | Rule |
|---|---|
| Radiator core width, height; depth | [256, 218] mm x r^0.25; 22 mm |
| Wall metal | 18000 J/K x r |
| Coolant, pump flow | 8400 J/K x r^0.75, 150 L/min x r^0.75 |
| Wall to coolant | 5000 W/(m2 K) x bore-and-head area |
| Oil mass | 6600 J/K x r^0.75 |
| Sump to air, oil to coolant | 30 and 150 W/K x r^(2/3) |
| Thermostat, fan | as the R1M |

No separate oil cooler. The TRX520 is assumed liquid-cooled.

Left on the older warm-up:
- Harley 883: air-cooled.
- RD350, Ninja 150RR (two-strokes): the thermal model changes their wall temperature and with it their calibrated torque (RD350 about +9 % at 6000 rpm).
- CBR250RR MC14: stalls at idle with the oil and wall models both on.
- Cars.
