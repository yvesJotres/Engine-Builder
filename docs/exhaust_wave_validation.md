# Exhaust pipe solver

Every engine breathes against its own pipes: their length, bore, cones and joins act on the gas at the exhaust valve, so they change torque and sound together. There is no switch. An older native library without `ExhaustNative.port_impedance` falls back to the mean resistance of the pipes (`Backpressure`).

## Method (`gdextension/src/exhaust_gas.cpp`; `scripts/exhaust/exhaust_gas.gd` only passes calls on)

- 1D Euler equations with area change, piecewise-parabolic in space (Colella and Woodward 1984; limiter that keeps true peaks, Colella and Sekora 2008), cells of about 20 mm, pipes at their drawn length.
- Joins: one pressure for all pipes, with Bernoulli and Borda-Carnot losses and a sonic limit (Benson; Winterbone and Pearson). Open end and exhaust valve: characteristics.
- Open end: radiation load of an unflanged pipe (Levine and Schwinger 1948).
- Silencer packing: gas also moves through the perforated core into fibre, with Darcy drag. Fibre glass at 100 kg/m3, 4896 rayl/m, porosity 0.962, core 25.7 % open (I. J. Lee, dissertation, Ohio State University, 2005).
- Silencer heat (2026-12-23): the core loses heat through the fibre to the case, and the case to the outside air by convection and radiation, in steady state. The fibre's temperature falls with the logarithm of the radius, and its drag and gas density follow.
  Before, all of the fibre was as hot as the core and the core cooled as if it stood in open air. Conductivity: 0.057 W/(m K) at 150 C and 0.081 at 250 C ([GLT Radial Wrap](https://www.gltfabricators.com/wp-content/uploads/2019/07/radial-wrap-rolled-fiberglass-insulation-technical-info.pdf)), a straight line beyond;
  [ORNL/TM-2003/98](https://info.ornl.gov/sites/publications/Files/Pub57339.pdf) finds over 0.100 at 400 C. The fibre's own heat capacity is left out, which only shortens the warm-up.
- Wall heat follows the gas's own speed and temperature inside the engine step. Held for the whole step it lags the wave, and an open pipe drones by itself.
- A sudden step in bore passes only the smaller bore.
- Wall friction: Darcy-Weisbach. Catalyst: laminar channels (f Re = 56.9, Shah and London). Widening loss: Crane TP-410.

## Checks

| Check | Theory | Solver, 15 mm cells |
|---|---|---|
| Echo, 2 pipes into 1 | -0.33 | -0.32 |
| Echo, 4 pipes into 1 | -0.75 | -0.74 |
| Echo, area x2.4 | -0.41 | -0.41 |
| Echo, area x0.5 | +0.33 | +0.33 |
| Echo, open end | -1 | -0.98 |

The echo table is from the earlier scheme; `pipe_geometry_test.gd` checks the same echoes in this one.

Sound lost along a plain pipe, 35 mm bore:

| Note | 60 mm cells (before) | 20 mm cells (now) |
|---|---|---|
| 1000 Hz | 3.9 dB/m | 0.09 dB/m |
| 2000 Hz | 73 dB/m | 2.0 dB/m |

That loss was numerical, and it is what made every engine sound muffled.

Packed silencer against Lee's measured transmission loss (values read off fig. 7.18a):

| Note | Solver | Measured |
|---|---|---|
| 250 Hz | 16.5 dB | 15 dB |
| 500 Hz | 20.8 dB | 20 dB |
| 1000 Hz | 25.3 dB | 27 dB |
| 1500 Hz | 30.0 dB | 34 dB |

Above 2 kHz the model silences too little (about 11 dB against 27 at 3 kHz).

Tests: `exhaust_native_test.gd` (loss along a pipe, packed silencer, no note from a steady flow), `pipe_geometry_test.gd` (echo, delay, step-rate copies, and torque against length and bore), `misfire_test.gd`, `live_exhaust_idle_test.gd` (stability).

## Not measured (estimates)

- Catalyst cell density (400 per square inch) and the friction factor (0.045).
- The inside of each stock, sport and short can: modelled as a straight packed core, except the MT-07 can and the Panigale V4 box, which have their real chambers with estimated sizes (`silencer_core`, docs/exhaust_references.md). Many stock cans have baffles instead; no dimensioned cutaway or drawing has been found. The "chambered" can has no packing.
  Removing one part at a time (full throttle, 2 to 4 kHz) shows how much rests on this: the can takes 26 dB on the CBR150R at 9,010 rpm and 10 dB on the R1M at 11,000 rpm; the catalyst takes 9 dB on the CBR150R and none on the R1M.
  Searched 2026-12-22: [Mohite and Bhatia, Mahindra, 2015](https://www.comsol.com/paper/download/296821/bhatia_presentation.pdf), slides 5 to 13, draw the stock can of the single-cylinder Mojo: a perforated baffle, three volumes,
  a connecting pipe and a tailpipe that doubles back. Its loss rises with frequency. No lengths, bores, hole sizes or frequency scale are given, so it cannot be built from.
  SAE 2014-32-0122 (three chambers and a catalyst) shows only its abstract. Nothing was found for the CBR150R or ZX-25R, so the cans are unchanged.
- The tailpipe outlet (56 mm on every four-stroke, or `exhaust_tail_mm`). A narrower one is quieter, not brighter: 28 mm on the ZX-25R SE costs 9 dB at 2 to 4 kHz.
- No pressure trace from a real engine has been compared.
