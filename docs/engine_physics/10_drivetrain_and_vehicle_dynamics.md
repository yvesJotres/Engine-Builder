# 10. Drivetrain and vehicle dynamics

[Index](README.md) · Physics reference

## 10.1 Gearing

- Engine speed to road speed: v = ω_wheel · r_roll, and ω_wheel = ω_engine / (i_primary · i_gear · i_final), assuming an engaged clutch, negligible tyre slip and ratios defined as input speed divided by output speed. Omit i_primary only if it is already included in another ratio.
- Road speed in km/h for N in rpm and r_roll in m: **v (km/h) = 0.37699 · N · r_roll / (i_primary · i_gear · i_final)** [D, from the unit conversion].

## 10.2 Drivetrain efficiency

- Chain drive per stage: about 0.97–0.99 [S, forum and manufacturer comparison pages].
- Gearbox per stage: about 0.95–0.98 [T, not confirmed].
- Crank to rear wheel: commonly 0.85–0.92 for a chain-driven motorcycle [S; Wikipedia gives a 5–20 % loss range].

## 10.3 Resistance forces

- Aerodynamic drag: F_d = ½ · ρ · C_d · A_f · v² [D, definition].
- Rolling resistance: F_r = C_rr · m · g [D, definition]. A 2021 peer-reviewed study measured five motorcycle tyres under ISO 18164 at C_rr = 0.0089 to 0.0137 [S, Energy Reports]. A forum estimate gives about 0.020 as an upper bound [S].
- Air density ρ: 1.18–1.225 kg/m³ at sea level, depending on temperature [T; see section 2].
- Top speed balances engine power against resistance: η_dt · P_engine = (½ · ρ · C_d · A_f · v² + C_rr · m · g) · v [D, derived].

## 10.4 Tyre radius

- Loaded radius is less than the free radius. Measure under rider load for the rolling calculation [T].

---

## Driven axle and differential (2026-11-16)

Before this the driveline pushed the whole vehicle with the clutch torque and no tyre in the path (one road speed, no left or right), so no
wheel could spin and a differential could not matter. `scripts/sim/driven_axle.gd` (`DrivenAxle`) adds two driven wheels with their own speeds,
the tyre curve of `Wheel` (peak mu 1.05 at 12 percent slip, falling to 0.75), and a differential:
- **open**: equal torque to both sides, so the axle can pull no harder than twice its weaker side (limit 2 x min(mu N_l, mu N_r)); the carrier turns at the mean
  of the two wheels.
- **locked**: both wheels turn together; the limit is the sum of both sides.
- Limited-slip is not modelled: it needs the maker's preload and bias, and no preset has them.
A wheel is stuck (rolling with the road, carrying the force the torque asks, up to its limit) or slipping (I dw/dt = torque - F r with F = mu(slip) x grip x load).
`EngineSim._advance_driveline` uses the axle only while the cycle-mean drive force exceeds the axle's limit or a wheel is still slipping; the clutch then works
against the carrier speed, not the road. In every other case it runs the old rigid driveline unchanged. The mean (`gearbox_load`) decides, not each firing pulse,
because the wheels and the vehicle's inertia filter the pulses.

**Active only when a rear-wheel-drive car gives both `rear_load_share` and `cg_height_m`** (`EngineSpec.driven_axle_given`). No preset does: the bike's weight
share and CG height are not a car's, and no car's figures are in the repo. So today every preset runs the old rigid driveline. `differential_type` defaults to open.
Other limits: the all-wheel-drive and front-wheel-drive cars keep the rigid driveline (a front axle and a centre split are per-car data); bikes keep it too
(the one-wheel case is not wired); the surface grip per side is a scenario input on `EngineSim` (`surface_grip_left`, `surface_grip_right`, default 1), not a
car constant; load transfer uses last step's acceleration. The Aalampour car runs on the simulator's default vehicle mass (about 190 kg), not a car's.
Tests: `tests/unit/sim/driven_axle_test.gd` (hand limits 1,680 N open and 5,040 N locked on split grip, equal torque on the open sides, the weak side spinning,
locked faster than open, energy balance within 2 percent) and `tests/unit/sim/driven_axle_sim_test.gd` (with grip so large no wheel can slip the result equals the
rigid driveline's to 1e-9; a slippery launch spins the wheels; split grip open vs locked). The drawn differential, rear half-shafts and wheels now take their
turns from the axle's wheel speeds while the tyres slip (`CarModel.update`).

## Clutch torque capacity: what a search found (2026-11-16)

Why: the sim's default clutch capacity (about 25.2 N.m, or 0.1 N.m per cc) equals the engine's peak torque, so after an upshift the engine settles to the new gear's rpm in 0.22 s
instead of about 0.06 s (`tools/diagnostics/shift_probe.gd`). Searched for the real clutch of the CBR250RR and similar 250 cc twins to size it from data.

Found (secondary sources; no torque rating anywhere):
- Honda CBR250RR (MC51, 2017 to 2023): aftermarket kits list 5 friction plates plus 1 narrow one (a 6-piece paper-based kit for the 2022 to 2023 model) and 5 steel plates
  ([Amazon listing](https://www.amazon.com/Clutch-Friction-Compatible-CBR250RR-2017-2023/dp/B0GHNZY62Z), [2022-23 kit](https://www.amazon.com/CBR250S3AN-CBR250RR-MC51-140-2022-2023-Motorcycle/dp/B0DPY8W5JH)).
  Wikipedia says the July 2020 update made the assist and slipper clutch standard ([Honda CBR250RR (2017)](https://en.wikipedia.org/wiki/Honda_CBR250RR_(2017))).
- A Honda CBR250RR/R service-manual copy (probably the older 1990s CBR250RR, primary reduction 2.966, so NOT the MC51; check before relying on it) gives a multi-wet-plate clutch, friction disc
  thickness 2.9 to 3.0 mm (limit 2.6), clutch spring resting length 34.79 mm (limit 33.79) ([manual text](https://pdfcoffee.com/honda-cbr250rr-service-manual-en-pdf-free.html)).
  A CBR250R maintenance guide lists 7 friction and 6 plain plates for that older engine. The full manual PDF is too big to read from here; plate diameters and the spring load are not in the text read.
- Kawasaki Ninja 300 / Z300: 5-plate replacement kits ([TRW Lucas MCC238-5](https://www.motor-x.com/p/clutch-discs-5-pieces-trw-lucas-mcc2385-kawasaki-z-300-ex-300-ninja)); other sellers list 9-plate sets, so the count is not settled.
  ZX-25R: wet multi-plate, cable operated, slipper and assist, peak torque about 22.9 N.m ([BikesWiki](https://bikeswiki.com/Kawasaki_ZX-25R)).
- Formula: torque capacity = clamp force x friction coefficient x mean radius x number of friction faces (uniform wear: mean radius 2/3 (ro^3 - ri^3)/(ro^2 - ri^2)); wet coefficient 0.06 to 0.14
  ([FIRGELLI](https://www.firgelliauto.com/blogs/mechanisms/friction-clutch)).
- A motorcycle clutch sits behind the primary reduction, so it carries the engine torque multiplied by it ([Cycle World, The Friction Clutch](https://issues.cycleworld.com/article/1984/5/1/how-motorcycles-work-3)).
- Safety margin: only an automotive hybrid patent example of 1.3 (30 percent above engine torque) ([US 7472769](https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/7472769)); nothing for motorcycles.
  A general machine-design note gives service factors of 1.0 to 2.5 ([Skill-Lync](https://resources.skill-lync.com/branches/mechanical-engineering/questions/machine-design/clutch-design-parameters)).

Not found for any 250: friction plate outside and inside diameter, spring load or rate, a rated clutch torque capacity. No Reddit or Quora thread gave one (cbr250.net has a "Clutch Slipping" thread that was not opened).
So capacity cannot yet be computed from the clutch's own geometry; only the plate count and thickness are known.
