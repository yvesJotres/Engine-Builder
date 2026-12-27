# Toyota Supra Turbo 2JZ-GTE (1997, US) — preset references

Preset: `assets/engines/toyota_supra_2jz_gte.json`.
Model year **1997**, market **US**, body **Supra Turbo (JZA80) Sport Roof**, engine **2JZ-GTE (non-VVT-i)**, gearbox **V160 six-speed manual**. Period sources are kept to that one year and market unless a row says otherwise.

## Sourced values

| Item | Value | Basis | Source |
|---|---|---|---|
| Engine code | 2JZ-GTE | 1997 US Supra Turbo | [Toyota Supra Turbo (US, 1993–1998)](https://www.toyota-supra.info/supra/mk4/us-supra-turbo/) |
| Layout | inline-6, DOHC, 24 valves, belt-driven cams | SOURCED | [Wikipedia: Toyota JZ engine](https://en.wikipedia.org/wiki/Toyota_JZ_engine), [Ziptek 2JZ overview](https://ziptekautoparts.com/new/Toyota-2JZ-GE-GTE-FSE-Engine-Specs-Problems-Reliability.html) |
| Bore × stroke | 86 × 86 mm | SOURCED | [Wikipedia: Toyota JZ engine](https://en.wikipedia.org/wiki/Toyota_JZ_engine) |
| Displacement | 2,997 cc | SOURCED (86 × 86 × 6 = 2,996.8 cc) | [Toyota Supra Turbo (US)](https://www.toyota-supra.info/supra/mk4/us-supra-turbo/) |
| Compression ratio | 8.5:1 | SOURCED | [Toyota Supra Turbo (US)](https://www.toyota-supra.info/supra/mk4/us-supra-turbo/), [Wikipedia: Toyota JZ engine](https://en.wikipedia.org/wiki/Toyota_JZ_engine) |
| Firing order | 1-5-3-6-2-4 | SOURCED | [Ziptek 2JZ overview](https://ziptekautoparts.com/new/Toyota-2JZ-GE-GTE-FSE-Engine-Specs-Problems-Reliability.html) (the same order the game already uses for its generic six) |
| Rated power | 320 hp at 5,600 rpm | SOURCED (SAE net, US) | [Toyota Supra Turbo (US)](https://www.toyota-supra.info/supra/mk4/us-supra-turbo/), [KBB 1997 Supra](https://www.kbb.com/toyota/supra/1997/) |
| Rated torque | 315 lb-ft at 4,000 rpm | SOURCED (US) | [Toyota Supra Turbo (US)](https://www.toyota-supra.info/supra/mk4/us-supra-turbo/), [1997 Auto Channel review](https://www.theautochannel.com/vehicles/new/reviews/1997/russ092697.html) |
| Idle speed | 650 ± 50 rpm | SOURCED (1997 US repair manual DI-153) | [MK4 service specs](https://www.toyota-supra.info/supra/mk4/service-specs/) |
| Ignition timing at idle | 10 ± 2° BTDC | SOURCED (DI-154); not entered as an offset, the simulator uses its own spark model | [MK4 service specs](https://www.toyota-supra.info/supra/mk4/service-specs/) |
| Redline on tachometer | 6,800 rpm | SOURCED from photographed 1997 cars | [1997 Supra Turbo listing](https://bringatrailer.com/listing/1997-toyota-supra-36/) |
| Gearbox | V160 six-speed manual | SOURCED (1997 US repair manual names the V160) | [MK4 service specs](https://www.toyota-supra.info/supra/mk4/service-specs/) |
| Gear ratios | 3.827, 2.360, 1.685, 1.312, 1.000, 0.793 | SOURCED (RM502U NCF-125) | [MK4 service specs](https://www.toyota-supra.info/supra/mk4/service-specs/) |
| Final drive | 3.133 | SOURCED (US 2JZ-GTE manual, 1993 and 1997) | [MK4 service specs](https://www.toyota-supra.info/supra/mk4/service-specs/) |
| Wheelbase | 2,550 mm | SOURCED | [Toyota Supra Turbo (US)](https://www.toyota-supra.info/supra/mk4/us-supra-turbo/) |
| Length / width / height | 4,516 × 1,811 × 1,265 mm | SOURCED (1998 data book, same A80 body) | [Toyota Supra Turbo (US)](https://www.toyota-supra.info/supra/mk4/us-supra-turbo/) |
| Tracks | 1,519 mm front / 1,524 mm rear | SOURCED (same A80 body) | [Toyota Supra Turbo (US)](https://www.toyota-supra.info/supra/mk4/us-supra-turbo/) |
| Curb mass | 1,590 kg (3,505 lb) | SOURCED for the 1997 US Turbo manual | [Cars.com 1997 Supra specs](https://www.cars.com/research/toyota-supra-1997/specs/104340/), [1997 Auto Channel review](https://www.theautochannel.com/vehicles/new/reviews/1997/russ092697.html) |
| Tyres | 235/45ZR17 front, 255/40ZR17 rear | SOURCED (US Supra Turbo from 1993, unchanged) | [MK4 service specs](https://www.toyota-supra.info/supra/mk4/service-specs/), [1997 Auto Channel review](https://www.theautochannel.com/vehicles/new/reviews/1997/russ092697.html) |
| Wheels | 17×8 front, 17×9.5 rear | SOURCED (US Supra Turbo) | [MK4 service specs](https://www.toyota-supra.info/supra/mk4/service-specs/) |
| Wheel radii | 0.32165 m front, 0.3179 m rear | DERIVED from the above tyre sizes | calculation |
| Fuel tank | 70 L | SOURCED | [Toyota Supra Turbo (US)](https://www.toyota-supra.info/supra/mk4/us-supra-turbo/) |
| Fuel | premium unleaded; `ron98` used as nearest grade | SOURCED grade, grade mapped by the preset | [1997 Auto Channel review](https://www.theautochannel.com/vehicles/new/reviews/1997/russ092697.html) |
| Top speed limiter | 155 mph = 250 km/h | SOURCED | [Toyota USA Newsroom: Supra chronology](https://pressroom.toyota.com/supra-chronology/) |
| ABS | standard on all 1997 Supras | SOURCED | [1997 Auto Channel review](https://www.theautochannel.com/vehicles/new/reviews/1997/russ092697.html) |
| Traction control | standard on the Turbo | SOURCED | [1997 Auto Channel review](https://www.theautochannel.com/vehicles/new/reviews/1997/russ092697.html) |
| Limited-slip differential | standard Torsen-type | SOURCED; **not modelled** by the game | [1997 Auto Channel review](https://www.theautochannel.com/vehicles/new/reviews/1997/russ092697.html) |
| Drag coefficient | 0.32 (turbo) | SOURCED | [Wikipedia: Toyota Supra (A80)](https://en.wikipedia.org/wiki/Toyota_Supra_(A80)) |

## Engine 2JZ-GTE (USDM) valvetrain

USDM 2JZ-GTE, as fitted to the 1993–1998 US Supra Turbo:

| Item | Value |
|---|---|
| Intake duration | 233° |
| Intake lift | 8.25 mm |
| Intake valve diameter | 33.5 mm |
| Intake opens / closes | 3° BTDC / 50° ABDC |
| Intake centre | 113.5° ATDC → derived 473.5°, stored as 474.0° (the panel's 1° spin button cannot represent the half degree) |
| Exhaust duration | 236° |
| Exhaust lift | 8.40 mm |
| Exhaust valve diameter | 29.0 mm |
| Exhaust opens / closes | 52° BBDC / 4° ATDC |
| Exhaust centre | 114° BTDC → preset value 246° |
| Valve overlap | 7° |

Sources: [USDM 2JZ-GTE cam events](https://www.supraforums.com/threads/na-t-using-tt-intake-cam-and-na-exhaust-cam-on-a-na-head.578612/), [USDM vs JDM cams lift/duration](https://www.supraforums.com/threads/usdm-tt-cams-vs-jdm-aristo-tt-cams.618267/), [Ziptek USDM cam figures](https://ziptekautoparts.com/new/Toyota-2JZ-GE-GTE-FSE-Engine-Specs-Problems-Reliability.html). The centre values are DERIVED with the same convention as the shipped R6/R1M presets: intake centre = 360 + (duration/2 − BTDC opening), exhaust centre = 360 − (duration/2 − ATDC closing). The intake half-degree is rounded up to 474.0 because the control panel's spin button has a 1° step, and a preset that read back 474.0 after the panel applied it would otherwise fail the panel-defaults check. The durations and lifts are seat-to-seat figures as published by those references.

Other engine figures:

| Item | Value | Basis | Source |
|---|---|---|---|
| Connecting rod length | 142 mm | SOURCED | [Tomei 2JZ-GTE 3.4 rod dimensions](https://www.tomeiusa.com/manuals/TA201-TY03A.pdf) |
| Rod ratio | 1.651 | DERIVED: 142 / 86 | calculation |
| Bore spacing | 93 mm | SOURCED | [DSPORT: Dart Iron Eagle vs OEM 2JZ](https://dsportmag.com/the-tech/dart-iron-eagle-2jz-vs-oem-2jz/) |
| Cylinder pitch factor | 1.081 | DERIVED: 93 / 86 | calculation |
| Throttle body | 65 mm, one | SOURCED (OEM diameter quoted by a throttle-body adapter maker) | [Powerhouse Racing adapter listing](https://garagewhifbitz.co.uk/powerhouse-racing-74mm-bosch-drive-by-wire-throttle-body-adapter-for-2jz-gte) |
| Turbocharging pressure | 61–75 kPa (8.8–10.8 psi) gauge | SOURCED (1997 US workshop manual service data) | [1997 Supra workshop manual](https://www.manualzz.com/doc/65251478), [A80 service manual excerpt](https://jdmfsm.info/Auto/Japan/Toyota/Supra/A80%20Supra%20%281993-2002%29/Supra%20Service%20Manual%20%28excerpt%29.pdf) |
| Boost ceiling `max_boost_ratio` | 1.74 absolute | DERIVED: 101.325 + 75 kPa over 101.325 kPa | calculation |
| Header primary diameter | 41.0 mm | DERIVED from two 29 mm exhaust valves: 29 × √2, the convention in the other shipped presets. It is not a Toyota manifold measurement. | calculation |

## Engine setback (front-mid, drawing only)

The 1997 Supra is front-engine, rear-wheel drive. The 2JZ is a longitudinal front-mid installation: the whole engine is behind the front axle. The game's first version used `engine_offset_mm = 800`, carried over from the other front-engine car presets without a Supra source. In the car-centered top view that placed the engine block too far back: the engine front was 416 mm behind the front axle and the engine rear only 171 mm ahead of the wheelbase midpoint, which made the block read as mid-mounted. The user flagged the top view, and the setback was moved forward.

The 500 mm setback was then tried. It put the engine front 116 mm behind the front axle and the block visibly in the front, but `tests/unit/drivetrain/car_drivetrain_test.gd` then failed: exhaust primary 6 crossed the front right tyre and an unnamed drivetrain mesh. The game's car-exhaust lane passed outboard at the port's own longitudinal station and had no front-wheel bypass; at 500 mm the front-most exhaust port is 54 mm inside the front tyre's longitudinal envelope. The exhaust front-wheel bypass was then added, and the 500 mm state now passes the car drivetrain test.

| | Before (`engine_offset_mm = 800`) | Now (`engine_offset_mm = 500`) |
|---|---|---|
| Crank centre behind the front axle | 800 mm | 500 mm |
| Engine front face behind the front axle | 416 mm | 116 mm |
| Engine envelope centre behind the front axle | 760 mm | 460 mm |
| Engine rear face behind the front axle | 1,104 mm | 804 mm |
| Engine rear face ahead of the wheelbase midpoint | 171 mm | 471 mm |
| Car-frame intercooler centre from the rear axle | 3.05 m | 3.05 m (re-anchored from +1.30 m to +1.00 m ahead of the crank) |

The game's engine envelope is 688 mm long (front face +384 mm and rear face -304 mm from the crank), shorter than the 865 mm 2JZ engine overall figure. The real engine length and the front-mid layout put the engine front near the front axle and the engine rear near the firewall; the game's shorter block cannot match both ends, so the 500 mm crank setback is a compromise.

**Exhaust front-wheel bypass (code change, not a Toyota dimension)**: `CarExhaust._front_wheel` finds the front wheel on the exhaust chain's side. A primary whose lane is outboard of that wheel's inner face is kept inboard of the wheel assembly until behind the front tyre. The inboard face uses `CarDrivetrain.DISC_IN + UPRIGHT_IN` (0.9 + 0.45 = 1.35 scene units from the wheel centre, more than the 1.175-unit front tyre half width); the pipe centre is kept inboard by the pipe radius plus 0.25 units. `front_clear_z` is 0.5 scene units (50 mm) behind the front tyre's rear edge. The detour uses the innermost exhaust lane (outboard of the front shaft) and then moves outboard to the primary's own lane. The new `UPRIGHT_IN` constant replaces the former 0.45 literal in `CarDrivetrain` so the drivetrain and exhaust use the same upright face. The bypass is general for any car chain whose exhaust port lies inside its front tyre's length; the Supra at 500 mm is the case that exercises it.

**ESTIMATE**: Toyota does not publish the front-axle-to-crank setback. The 500 mm figure is not a measured Toyota dimension; it is a visual placement based on the 2JZ's front-mid installation (the engine is fully behind the front axle), the engine-bay drawings [EM-23](reference_images/intake-fuel/toyota_supra/tsrm_em_023_engine_removal.png) and [EMS-27](reference_images/intake-fuel/toyota_supra/tsrm_ems_027_engine_bay.png) showing the engine front close to the radiator support, and the user's visual correction. The previous 800 mm was also an estimate. The intercooler and charge-pipe waypoints were shifted back by the same 300 mm in engine-local x, so the cooler stays at the same 3.05 m car-frame station.

## Charge air cooler (CAC) placement

The 1997 US Supra Turbo has the 2JZ-GTE's side-mount charge air cooler (CAC) in the **RH front fender**, not above the engine.

**SOURCED location text and layout**

- Toyota 1997 Supra repair manual, ENGINE - TURBOCHARGER SYSTEM (2JZ-GTE), EG-160 / TC-21, "CHARGE AIR COOLER (CAC) COMPONENTS FOR REMOVAL AND INSTALLATION": the CAC, CAC duct, No.2 air hose, No.4 air hose and RH front fender splash shield seal are shown as a group at the RH front corner. Saved: [EG-160 components](reference_images/intake-fuel/toyota_supra/tsrm_tc_021_cac_components.png) (from [TSRM TC-21](https://tsrm.sasquatchvc.com/mk4/tsrm/TC/21)).
- Toyota 1997 Supra repair manual, EG-216: "The CAC is an air cooling type located at the inside of the RH front fender, utilizing the vehicle windstream to cool the turbocharged air." The same wording appears in the [A80 service manual excerpt](https://jdmfsm.info/Auto/Japan/Toyota/Supra/A80%20Supra%20%281993-2002%29/Supra%20Service%20Manual%20%28excerpt%29.pdf), page EG-216.
- Toyota 1997 Supra repair manual, EG-217, TURBOCHARGER SEQUENTIAL OPERATION: the CAC is drawn at the front left of the schematic (the RH side of the car) with its top connection on the compressor side and its bottom connection on the throttle side. Saved: [EG-217 operation](reference_images/intake-fuel/toyota_supra/tsrm_eg217_operation.png) (from the same service-manual excerpt).
- Toyota 1997 Supra repair manual, EG-161 / TC-22, CAC REMOVAL: step 4 removes the RH front fender splash shield seal; step 6 disconnects the No.2 air hose and No.3 air hose from the CAC; step 7 removes the CAC and CAC duct through the RH fender. Saved: [EG-161 removal](reference_images/intake-fuel/toyota_supra/tsrm_tc_022_cac_removal.png) (from [TSRM TC-22](https://tsrm.sasquatchvc.com/mk4/tsrm/TC/22)).

**SOURCED overall core size (owner measurement, not Toyota)**

| Item | Value | Source |
|---|---|---|
| Overall width, core face | about 10.375 in = 263.5 mm | [DSM Tuners "Supra SMIC Install Guide - Long Version"](https://www.dsmtuners.com/threads/supra-smic-install-guide-long-version.234172/) |
| Overall length, end-tank axis | about 9.25 in = 235.0 mm | same |
| Overall depth, front to back | about 5 in = 127.0 mm | same |

The manual's drawings show the end tanks at the top and bottom and the core face facing the windstream. The page 146/EG-216 layout labels the No.2 air hose at the top tank and the No.3 air hose lower. I read the top tank as the inlet (compressor side) and the bottom tank as the outlet (engine side), following the EG-217 operation diagram. That flow direction is an **interpretation of the diagram**, not a Toyota sentence saying "inlet is the top tank". The alternative reading (top tank = outlet) would reverse the two hoses but leave the position unchanged.

**ESTIMATE: position**

The manual gives the fender and the parts, not a dimensioned CAC centre. The drawing has no scale and the game's car is a hidden generic shell, so a true photo/model overlay is not possible. I placed the CAC centre from the car dimensions and the manual's location:

| Frame | Value | Basis |
|---|---|---|
| Car frame, RH side | x = -0.75 m (0.75 m right of the centre line) | ESTIMATE, inside the 1.811 m body width; the front wheel outer face is at 0.877 m and the body half-width is 0.905 m |
| Car frame, height | y = 0.42 m above the ground | ESTIMATE, low in the fender behind the bumper; the CAC is below the 0.643 m front tyre top and above the 0.20 m ground reference |
| Car frame, longitudinal | z = 3.05 m from the rear axle, 0.50 m ahead of the 2.55 m front axle | ESTIMATE; the front tyre front edge is at 2.872 m and the car body front is at 3.533 m, so the 127 mm-deep CAC sits behind the bumper and ahead of the tyre |
| Preset `position_mm` | [1000, 128, 750] mm from the crank centre | DERIVED from the car-frame estimate, with the revised 500 mm engine setback: +1.00 m forward, +0.128 m above the crank (crank is 0.292 m above the game ground), +0.75 m to the right |

The game's `intercooler_placement.position_mm` is relative to the crank centre in engine-local axes (+x forward, +y up, +z to the car's right), the same reference as the exhaust anchors. `BoostAttach._placement_origin` adds the crank's local position, so the preset does not depend on the engine model's build origin.

**DERIVED: orientation and model size**

- Rotation `rotation_deg = [0, 90, -90]` (Node3D YXZ Euler) maps the model's end-tank X axis to **down**, its core-width Y axis to the car's left, and its depth Z axis to **forward**. The top tank is the model's -X inlet; the bottom tank is the +X outlet. The core face (X-Y) then lies in the car's lateral/vertical plane and faces the windstream. This is DERIVED from the manual's top/bottom tanks and forward-facing core.
- The game's `BoostHardware.make_intercooler(length, height, depth)` adds about 20% of the core length for the two end tanks and about 10% of the core depth for the tank thickness. To make the overall body 235 x 264 x 127 mm from the owner measurement, the preset uses `size_mm = [196, 264, 116]` mm (core parameters), which gives an overall body of about 235.2 x 264 x 127.6 mm. The conversion is DERIVED from the game model's proportions; it is not a measured core/tank split.

**Before / now (drawing only)**

| | Before (generic) | Now | Reference tolerance |
|---|---|---|---|
| Centre in the car frame | x = -0.049 m, y = 0.803 m above ground, z = 1.518 m from the rear axle (above the rear of the engine) | x = -0.750 m, y = 0.420 m above ground, z = 3.050 m from the rear axle (RH front fender, 0.50 m ahead of the front axle) | ESTIMATE; the manual gives the fender, not these coordinates; the car's width, wheelbase and front-axle position are sourced to mm |
| End-tank axis | horizontal, fore-aft (model X) | vertical, inlet at the top (model X -> down) | manual drawing EG-160 shows top/bottom tanks |
| Core parameters | 300 x 130 x 60 mm | 196 x 264 x 116 mm (overall 235 x 264 x 128 mm) | owner measurement 263.5 x 235 x 127 mm overall; game tank proportions derived |
| Charge pipes | generic elbows above the engine | waypoints over/inboard of the front tyre and across the front of the engine | drawing-only estimate; no measured hose coordinates |

**ESTIMATE: charge-pipe waypoints**

The manual gives the hose/tube layout (CAC -> No.2/No.3 hoses, No.2/No.3 air tubes across the front of the engine) but no coordinates. The preset carries drawing-only waypoints, in engine-relative millimetres:

| Pipe | Waypoints | Why |
|---|---|---|
| Turbo to CAC inlet (`inlet_route_mm`) | [-410, 500, 378], [950, 500, 378], [950, 500, 750] | rises above the RH front tyre, runs forward inboard of the tyre, then moves outboard only ahead of the tyre; ends at the top-tank inlet |
| CAC outlet to plenum (`outlet_route_mm`) | [1000, -13, 550], [1000, 500, 550], [1000, 500, -352], [-303, 500, -352] | leaves the bottom tank below the core, rises ahead of the tyre, crosses the front of the engine, returns along the left side above the intake plenum, and drops to the plenum end |

These are ESTIMATES chosen to follow the manual's front-of-engine tube layout and clear the front tyre and the intake plenum. They are not measured hose centre lines. The game's charge pipes are 20 mm radius (40 mm diameter), not the stock hose diameter. `tests/unit/model/boost_attach_test.gd` checks that the placed cooler is in the RH fender ahead of the front tyre, the end-tank axis is vertical, the inlet is the top tank, the 196 x 264 x 116 mm core is used, and no charge-pipe path point enters the front tyre envelope.

**NOT BUILT**: the CAC duct (the black plastic air guide in front of the core), the CAC-to-body mounting points, the rubber hoses and clamps, the stock angled lower outlet, and any front wheel-arch liner. The game still draws one lumped turbocharger and one boost source for the sequential twin system. The car body shell remains the hidden generic shell.

## Values that are ESTIMATEs

These are not published by Toyota for this car; they are labelled estimates in `metadata.notes` and are kept conservative.

| Field | Value | Why / basis |
|---|---|---|
| `piston_kg` | 0.46 kg | Tomei lists a 326 g piston and a 133 g pin (459 g); the OEM piston and pin were not weighed in a source found. |
| `rod_kg` | 0.76 kg | Owner-measured stock 2JZ-GTE rods reported at 758–763 g: [MKIV Supra forum thread](https://www.mkivsupra.net/topic/158372-weight-of-2jzgte-engine-parts/). |
| `rod_big_fraction` | 0.42 | No published big-end mass fraction; value follows the other presets. |
| `flywheel_kg` | 8.5 kg | No OEM flywheel mass found. HKS lists a 5.5 kg aftermarket flywheel for the stock six-speed; the OEM dual-mass unit is heavier. |
| `flywheel_radius_mm` | 120 mm | No published radius; typical estimate, also used by the other car presets. |
| `tyre_kg`, `rim_kg` | 11 kg, 10 kg | No published tyre/wheel weights. 17-inch Supra tyre/wheel masses estimated from comparable sizes. |
| `drag_area_m2` | 0.58 m² | Cd 0.32 is sourced; frontal area 1.81 m² is estimated from width × height × 0.79. |
| `engine_offset_mm` | 500 mm | Drawing-only placement; revised from 800 mm after the top-view check, with the CarExhaust front-wheel bypass added so the 500 mm state clears the car drivetrain test. See Engine setback. The manual gives no dimension, so it is still an ESTIMATE. |
| `electrical_load_w` | 220 W | No published accessory load; value carried from the other car presets. |
| `clutch_capacity_nm` | 600 N·m | No published clutch torque capacity; selected above the 427 N·m engine peak so the model does not slip on a stock engine. |
| `intercooler_effectiveness` | 0.65 | No published side-mount intercooler effectiveness; generic air-to-air estimate. |
| `intercooler_pressure_drop` | 0.10 | No published drop; generic estimate. |
| `wastegate_pressure_ratio` | 1.74 | Assumed to open at the boost ceiling; the field is unused on the legacy boost path but is included for consistency. |
| `block_model`, `rod_model`, `cam_drive_style` | `bank_casting`, `split_shell`, `belt` | Visual/model classifications. The timing belt and split-shell rods are sourced; the exact visual taxonomy is not. |

## Left at simulator defaults (not sourced)

- `runner_length_m` (0.25 m) and `runner_bore_mm` (0, the legacy 29 mm-equivalent runner).
- Valve seat diameters.
- Cam lobe profile and ramp angles.
- `ignition_offset_deg` = 0, `ve_scale` = 1.

## Known modelling gaps

- The 2JZ-GTE has two sequential CT12B turbochargers. The game's legacy boost path is one lumped pressure source, and `BoostAttach` draws one turbo for a single-bank inline engine. The preset therefore uses one boost ceiling and the drawing shows one turbocharger. This is a limitation of the current game, not a claim about the car.
- The factory Torsen limited-slip differential is not modelled (`differential_type` supports only open or locked). The preset leaves it open.
- The game draws a generic car shell, hidden by default (`CarModel.SHELL_VISIBLE = false`). This preset adds the engine, drivetrain, exhaust and wheels; it does not add a Supra body mesh.
- This US 1997 car does not have VVT-i. Toyota added VVT-i to the 2JZ-GTE in Japan from September 1997; that is a different market/variant and its cams are not used here.

## Verification (2026-12-24)

Headless checks run after the preset was added:

| Check | Result |
|---|---|
| `tests/unit/engine/preset_validation_test.gd` | PASS |
| `tests/unit/exhaust/header_size_test.gd` | PASS; 41.0 mm primary, 0.48 of the 86 mm bore |
| `tests/unit/controls/panel_defaults_test.gd` | PASS after the intake centre was rounded from the derived 473.5° to the panel's selectable 474.0° |
| `tests/unit/drivetrain/vehicle_dimensions_test.gd` | PASS (27 presets) |
| `tests/unit/drivetrain/car_drivetrain_test.gd` | PASS (6 cars, 0 exhaust/driveline clashes) |
| `tests/unit/drivetrain/car_drivetrain_test.gd -- toyota_supra_2jz_gte` | PASS (engine at 17.5 of 25.5 scene units, 34 drivetrain parts, 13 exhaust pipes, 0 clashes) |
| `tests/unit/engine/car_upright_test.gd` | PASSED |
| `godot --headless --path . --quit-after 120` | Booted without a `Preset validation failed` or script error |

`tests/unit/test_engine.gd` was also run. It reports two failures unrelated to this preset: the default CBR150R idle lands at 1,047 rpm (the test's owner-reported range is 1,100–1,600) and the FuelTankModel reference bounding volume check fails. Both use `EngineSpec.new()` defaults and the tank model directly, not any Supra preset value. They are left untouched as pre-existing working-tree failures.

Dyno runs (no calibration, no fudge factors):

| Path | Crank peak | Crank torque peak | Wheel peak |
|---|---|---|---|
| GDScript | 287.08 hp at 5,879 rpm | 433.62 N·m at 3,631 rpm | 266.98 hp |
| Native | 287.08 hp at 5,879 rpm | 433.24 N·m at 3,610 rpm | 266.98 hp |

For comparison, the published US rating is 320 hp at 5,600 rpm and 315 lb-ft (427 N·m) at 4,000 rpm. The simulated torque peak is close, while peak power is about 10% low and the torque peak sits about 400 rpm early. No reference rear-wheel dyno chart was added, so no calibration pass was attempted.

After the intercooler placement and engine-setback change (2026-12-24): `tests/unit/model/boost_attach_test.gd` PASSED, including the Supra section that checks the cooler's RH-fender position, vertical end-tank axis, top-tank inlet, 196 x 264 x 116 mm core, and that no charge-pipe path point enters the front tyre envelope. `tests/unit/drivetrain/car_drivetrain_test.gd` PASSED at the current 500 mm setback (6 cars, 0 clashes) after adding the `CarExhaust` front-wheel bypass. The first 500 mm trial before the bypass FAILED with exhaust primary 6 through the front right tyre and an unnamed drivetrain mesh; the bypass now keeps that primary inboard of the front wheel assembly until behind the tyre. `tests/unit/engine/preset_validation_test.gd`, `tests/unit/controls/panel_defaults_test.gd`, `tests/unit/drivetrain/vehicle_dimensions_test.gd`, `tests/unit/engine/engine_geometry_test.gd` and the headless boot also passed. `tests/unit/test_engine.gd` still reports only the two pre-existing default-engine failures (CBR150R idle 1,047 rpm and the FuelTankModel bounding volume).

Visual checks after the fix: `tools/diagnostics/render_car.gd` produced [side](../tools/diagnostics/out/car_supra_ic_toyota_supra_2jz_gte_side.png), [top](../tools/diagnostics/out/car_supra_ic_toyota_supra_2jz_gte_top.png), [below](../tools/diagnostics/out/car_supra_ic_toyota_supra_2jz_gte_below.png) and [rear-quarter](../tools/diagnostics/out/car_supra_ic_toyota_supra_2jz_gte_quarter.png). A [front view](../tools/diagnostics/out/supra_ic_front.png) was also rendered. The front view shows the finned core face and its top/bottom tanks ahead of the RH front tyre; the top view shows the end-tank axis vertical and the core face fore-aft; the charge pipes run above or inboard of the front tyres and no pipe was seen crossing a wheel or the driveline. The inline-six engine sits between the axles, the six exhaust primaries merge into the car exhaust, and the propshaft reaches the rear differential. The car body shell is hidden by design, so the body is not a Supra shell. The service manual has no dimensioned CAC centre and the game has no Supra body shell to overlay, so this is a position anchored to the manual's stated fender and to the car's wheelbase, track, width and height; it is not a measured photo overlay. Those `render_car` images were made at the earlier 800 mm engine setback; the cooler's car-frame station is unchanged, and the current 500 mm state is covered by the in-game captures below and by `boost_attach_test`.

Real-game check (2026-12-24, current 500 mm setback): `scenes/main.tscn` was instantiated, the Supra was selected through the game's preset panel, and the game's own orbit camera was used. The live UI read `Toyota Supra Turbo 2JZ-GTE (1997)`; the preset reported `car mode=true vehicle=car position=front wheels=rwd`, `engine_offset_mm=500`. The engine envelope centre is at car-frame z = 20.9005 units (4.6 units behind the 25.5-unit front axle); the cooler is at world `(10.0, 2.2, 7.5)`, car frame `(-7.5, 2.2, 30.5)` (0.75 m right, 0.42 m above ground, 0.50 m ahead of the front axle). The car-centered top view now shows the inline-six engine block just behind the front wheels and ahead of the gearbox; the large smooth silver cylinder in the middle is the bellhousing/gearbox, not the engine. The default `Vehicle` view looks from behind the car, so the cooler is not visible there. Current captures: [front-RH quarter with UI](../tools/diagnostics/out/supra_ingame_front_right_500.png), [car-centred top](../tools/diagnostics/out/supra_ingame_top_500.png), [right side](../tools/diagnostics/out/supra_ingame_side_500.png) and [RH fender close-up](../tools/diagnostics/out/supra_ingame_fender_500.png). The earlier captures from the 600 mm and 800 mm states remain as the intercooler-placement record: [Vehicle view with UI](../tools/diagnostics/out/supra_ingame_vehicle.png), [front-RH quarter](../tools/diagnostics/out/supra_ingame_front_right_600.png), [top 600](../tools/diagnostics/out/supra_ingame_top_600.png), [side 600](../tools/diagnostics/out/supra_ingame_side_600.png), [RH fender close-up 600](../tools/diagnostics/out/supra_ingame_fender_600.png), [fender top](../tools/diagnostics/out/supra_ingame_fender_top.png) and [right side 800](../tools/diagnostics/out/supra_ingame_side.png). The car shell is hidden, so the cooler and charge pipes are exposed and appear to float; that is the game's bodyless car presentation, not a missing fender in the preset.

Publishing: `python server/publish_update.py --draft` was re-run after the engine-setback change and stopped at the test gate on `unit/test_engine` with the same two pre-existing failures. Nothing was published, and no draft was stored. This is separate from the Supra change; the gate is currently blocked by failures that use defaults, not this preset.

Device check: `adb devices -l` reported no attached devices, so no on-device run or logcat capture was possible. The headless checks above are the verification that ran.
