# Instrument face references

Drawn by `scripts/ui/dash_screen.gd`, placed by `scripts/ui/dash_view.gd`. Pictures are third-party and are not stored here.

## 2015 YZF-R1 / R1M, street mode
- Source: screenshot of Yamaha's online meter simulator, https://www.revzilla.com/common-tread/yamaha-r1-meter-simulator (dated 3 March 2015 by its file name).
- SOURCED: 4.2 in screen (Yamaha release, see `cockpit_references.md`); layout, colours and labels (measured on the screenshot).
- ESTIMATE: 93 x 52.6 mm, from the diagonal and the screenshot's 480:272 shape.
- Gaps: the simulator shows the R1, not the R1M's ERS line or its track mode. MODE, PWR, TCS and SCS show the picture's values; brake pressure, G and air temperature are empty. MPH and °F became km/h and °C.

## 2020 ZX-25R
- Source: Kawasaki press picture of the lit cluster, https://young-machine.com/2020/09/16/124070/ (INTERFACE-02-03 image).
- SOURCED: face layout (measured on the picture); 0 to 20 thousand rpm, red from 17 thousand (same article).
- ESTIMATE: the face covers the model's 175 x 93 mm gauge case. The case size has no source.
- Gaps: the picture is slightly in perspective and was not rectified. Traction level is blank. Lamp symbols are letters, not the printed icons.
- Model fit: the ZX-25R's `CockpitLiner` (`bodywork_zx25r.gd`) stands over the bottom of the gauges. The corner camera skips it; the main 3D view still shows the overlap.
