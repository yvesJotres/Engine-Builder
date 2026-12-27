# ZX-25R mechanical accuracy

Reference: 2020 Indonesian ZX-25R, selected by the user on 2026-11-14.
Status: partial verification; this is not a dimensionally certified model.

## Replica scope

The first target is a stock Indonesian 2020 bike in Engine Builder. The Standard and ABS SE share parts where the references agree. Trim, rider aids and applicable controls are checked per variant. The 2023 modified-exhaust clip in Downloads identifies a separate generation and configuration.

| Area | Current evidence and remaining work |
| --- | --- |
| Exterior | First pass fitted to both presets. Subtle panel surfaces, full livery, light internals, cockpit details and bracket geometry still need closer references. [Bodywork baseline](zx25r_bodywork_references.md) |
| Rear assembly | Asymmetric swingarm, tyre hugger and chain cover fitted. Confirm the factory pivot location, rocker geometry and actual clearances through travel. [Swingarm and cover evidence](zx25r_swingarm_references.md) |
| Running gear and controls | Wheel, rim, brake, fork and linkage assemblies need same-generation checks of their shapes, mounts and motion. |
| Powertrain and exhaust | Validate the engine castings, intake, transmission, clutch, and stock muffler geometry against measured or dimensioned references. The right-side outlet and heat shield are readily visible in the Downloads still. |
| Simulation and verification | Compare stock engine response, gear behavior, sound and ride to applicable references. Run the desktop and device gates once those assemblies are validated. [Stock sound investigation](zx25r_se_stock_sound.md) |

## Evidence and implementation

| Assembly | Current model | Evidence / limitation |
|---|---|---|
| Engine | Inline four, 50 x 31.8 mm, DOHC, 16 valves | Preset specification; exterior casting, rod length, piston and crank masses remain estimates. |
| Valves | Mesh diameter follows the preset, capped to fit the bore | Intake/exhaust preset dimensions are not factory-verified. |
| Primary | 30/87 teeth, 2.900 ratio; visual gear spacing follows pitch radii | Kawasaki brochure specifies 87/30. Tooth module and shaft positions are estimates. |
| Transmission | Input [14,18,21,24,26,27], output [41,37,34,32,30,28] | These produce the six existing rounded ratios. First pair is inferred from the 2020 ratio, not copied from the later catalogue's conflicting 13T input shaft. |
| Gear fit | Each pair uses a shared module sized to the same shaft centre distance | Geometrically consistent; actual modules, profile shifts, helix and centre distances are unverified. |
| Final drive | 14/48, 520 pitch, 114 links | Related 2021-22 catalogue: 13144-0577, 42041-0178, 92057-0830. Exact 2020 Indonesian parts applicability still needs confirmation. |
| Wheels | 110/70-17 front, 150/60-17 rear, 1380 mm wheelbase | Kawasaki specifications; effective loaded tyre radius is not measured. |
| Brakes | One front 310 mm rotor, rear 220 mm | Kawasaki brochure; caliper casting, carrier and mounting dimensions remain generic. |
| Sides | Bike forward is +Z: rider left +X, right -X | Chain and shift pedal left; rear brake and clutch right. Tested with the assembled engine and gearbox. |

## Remaining accuracy gaps

- Timing drive uses generic pulley diameters and an estimated path, without factory guides or tensioner geometry. Kawasaki's related 2021–22 parts list specifies two 32-tooth sprockets and a 98XRH2010-110M chain; a chain manufacturer specifies 6.35 mm pitch for 98XRH2010. The current camshaft spacing cannot fit two sprockets of that pitch diameter, so head and valve geometry must be revised together before sizing them. The meaning of 110M and its applicability to the 2020 Indonesian bike require confirmation.
- Cylinder heads/cases are approximate castings; the ZX-25R now has a continuous inline head and barrel, but dimensions are not measured.
- Gear meshes and clutch components animate, but gearbox dog engagement is not represented and per-gear freewheel layout is generic. Neutral input-shaft inertia and drag are estimates; the full driving response remains unvalidated. Clutch pack release travel is illustrative.
- Engine cradle, swingarm pivot and countershaft locations are estimated. Clearance tests do not establish factory dimensions.
- Dynamic chain seating, slack, loaded tyre deflection, suspension movement and belt teeth remain unverified.
- The full release gate and device visual validation have not been completed for this work.
- The sim golden trace fails after adding neutral input-shaft inertia. An isolated probe using the prior driveline passes the same fixture, so the trace change is caused by this work; the fixture has not been regenerated pending validation of the estimated shaft inertia and driving behavior.

## Sources

- [Kawasaki Motors Vietnam filing, test dated 2020-10-07](https://www.vr.org.vn/contents/notice/Lists/Notice/Attachments/1352/KAWASAKI%20NINJA%20ZX-25%20ABS%20XZ250G.PDF): confirms six ratios 2.929/2.056/1.619/1.333/1.154/1.037; this market uses a different final ratio and is not evidence for Indonesian final gearing.
- [Kawasaki ZX-25R brochure](https://cdn.kawasaki.com.my/file/product/1726713400.3kopc.pdf): later Malaysian reference; bore/stroke, 87/30 primary, brake dimensions and tyre sizes. Year and market differences must remain qualified.
- Kawasaki Korea 2021-22 ZX250 GMFNN/GNFNN parts catalogue, diagrams 7, 10 and 38: cam drive, transmission and rear hub. Its first input gear differs from the 2020 ratio; do not silently substitute it.
- [Kawasaki camshaft and tensioner parts diagram](https://kawasaki-onlineshop.jp/shop/partscatalog/partsillust.aspx?booknumber=99908-1307-02&illustnumber=E1230&marketingcode=ZX250GNFNN): related 2021–22 Japanese-market sprockets, chain and guides.
- [Morse silent chain dimensional catalogue](https://www.chiaravalli.com/assets/122f370f-e0d2-4b6f-a107-40a5feebab20): 98XRH2010 dimensions, including 6.35 mm pitch.
