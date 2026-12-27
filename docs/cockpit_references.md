# YZF-R1M (2015) bars, controls and cockpit references

Model: `scripts/model/bike/parts/cockpit_r1m.gd`. 1 scene unit = 100 mm. Photos and diagrams are third-party and stay in `tmp/r1m_refs/`.

## Sources

| Ref | What | Applies to | Used for |
|---|---|---|---|
| A | `left_side/r1m_2015_left_2015x1343.jpg`, left side | 2015 R1M | bar end height and fore-and-aft, lever ball, dash angle |
| B | `engine_top/dm_2020_r1m_05-4318.jpg`, from above, 1.353 mm/px at the bars | 2020 R1M | bar sweep, lever outlines, clamp positions |
| C | `engine_top/dm_2020_r1m_07-9218.jpg`, rider's view | 2020 R1M | yoke, ignition switch, fork caps, switch layout |
| D | `engine_top/dm_2020_r1m_06-9937.jpg`, dash | 2020 R1M | dash outline and lamps |
| E | `cockpit/diagrams/`, parts pages P360, P280, P460, P490, P370 | 2015 R1M | which parts exist, twin throttle cables, separate throttle housing, radial master with remote cup |
| F | [Yamaha 2014 release](https://global.yamaha-motor.com/news/2014/1104/yzf-r1.html) | 2015 R1 | 4.2 inch screen |
| G | [Spider clip-ons](https://www.motorcycleraceparts.co.uk/spider-clip-on-handlebars-25mm-offset-yzf-r1-o50mm-fork-diameter) | R1, 50 mm fork | fork diameter at the clip-ons |

B, C and D show a 2020 bike. Where the 2015 diagrams differ (throttle housing, cables), the diagrams win.

## Dimensions

| Item | Value | Label |
|---|---|---|
| Width over the bar ends | 690 mm | SOURCED, published overall width |
| Bar tube | 22.2 mm (7/8 in) | SOURCED, aftermarket bar listing |
| Fork tube in the clamps | 54 mm drawn; 50 mm published (G) | GAP: the model's fork leg is 4 mm over, unchanged here |
| Bar end from the front axle | 542.7 mm up, 364.9 mm back | MEASURED on A |
| Bar droop | 22 degrees | MEASURED on A from the bar end, inner grip flange and grip edges: 21 to 25 depending on the sweep and a 3 px reading error. 22 also seats the clip-on under the yoke |
| Bar sweep | 24 degrees | MEASURED: A gives about 22, B about 26 |
| Fork clamp boss, clip-on ring | boss as thick as the yoke; ring 1 mm under it | MEASURED on A that no thicker boss shows; the 1 mm is an ESTIMATE |
| Lever centre lines, pivots | see `CLUTCH_BLADE`, `BRAKE_BLADE` | MEASURED on B and C |
| Lever blade height, thickness | 14 mm at the root | ESTIMATE |
| Yoke outline, slots, ignition switch | see `YOKE_BODY`, `SLOTS`, `SWITCH` | MEASURED on C |
| Yoke thickness | 16 mm | ESTIMATE |
| Dash housing | 176 x 91 mm | ESTIMATE, scaled from the 4.2 in screen on D |
| Dash place | 640 mm above, 136 mm behind the axle, leaning 15 degrees | MEASURED on A, edge only |
| Dash mounting stays | | ESTIMATE, no reference for the bracket |
| Switch cube size, button sizes | | ESTIMATE from C |
| Master cylinder body, fluid cup | | ESTIMATE from B and E |

## Motion

The levers swing about their own leaning pivot bolts, driven by the rider's brake and clutch inputs. The right grip turns with the throttle.

## Fit against the 2015 side photo

Overlay on A (`tools/diagnostics/overlay_r1m_photo.gd`, about 1.1 mm per pixel): the bar end, grip, inner flange, lever arm and blade lie on the photo within about 10 mm. The levers were 15 to 20 mm low before, because the bar drooped only 17 degrees; the levers themselves were not moved on the bar. What is left is fore-and-aft: A (2015) and B (2020) disagree by 5 to 9 pixels at the lever's elbow. The right side mirrors the left; no photo here shows it square on.

## Gaps

- The brake feed joins the master from below: ESTIMATE. The parts page (P370) shows the banjo and its bolt, but no photo here shows the hose angle.
- The screen is dark: the 2015 display's layout is not verified.
- Steering damper: position not sourced, not built.
- Steering lock angle not sourced; clearances were checked straight ahead only.
- Cable routes round the steering head are ESTIMATES chosen to clear the frame, forks and hoses.
