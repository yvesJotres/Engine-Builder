class_name Cylinder
extends RefCounted

# Single cylinder, four-stroke, stepped in crank angle.
# Phase phi (deg): 0 = firing TDC, 180 = BDC after the power stroke, 360 = exhaust TDC,
# 540 = intake BDC, 720 = firing TDC again. Gas state (mass, temperature, pressure) comes from
# the first law with mass flows through the valves. Torque comes from the gas pressure on the piston.

const G := 1.4
const R := 287.0
const CV := R / (G - 1.0)
const CP := G * R / (G - 1.0)
const CV_BURNT := 960.0 # J/(kg·K), combustion products (gamma about 1.3), estimate; air's CV is 717.5
const P0 := 101325.0 # atmosphere, Pa
const T0 := 300.0 # intake and ambient temperature, K
const CD_VALVE := 0.7 # reference discharge coefficient: valve_cd is scaled against it, so the default preset flow is unchanged
# Flow of a pair of poppet valves, port included: effective area over the total SEAT area of the valves, at lift / seat diameter in
# steps of 1 mm on a 33.7 mm seat. Bench measurement of a four-valve head, mean of its two rigs: El-Adawy et al., Alexandria Engineering
# Journal 56 (2017) 727-736, fig 5. The 1 to 3 mm points read more than the open 45 deg seat gap, pi L cos45 (33.7 + L/2) mm2, can
# pass (15, 9 and 3%), so they are held at that gap. Measured on intake valves; used for the exhaust too, for want of an exhaust curve.
const VALVE_FLOW := [0.0, 0.0852, 0.1728, 0.2630, 0.35, 0.42, 0.48, 0.525, 0.5625, 0.5775]
const VALVE_FLOW_STEP := 1.0 / 33.7
const SEAT_OF_HEAD := 0.87 # ESTIMATE for a bike with no published seat size, not a value to tune. FIA forms: MT-07 0.87 and 0.81, R6 intake 0.89
const COMBUSTION_EFFICIENCY := 0.95 # estimate
const MISFIRE_LAMBDA := 1.35 # too lean to light: fuel is not injected at all
const GAS_FUEL_MISFIRE := 24.0 # gas/fuel ratio (trapped gas incl. residual over fuel) where partial burning starts, warm engine. Shayler et al., SAE 2000-01-1208. Above it the fuel is injected but stays unlit
const BURN_DEG_BASE := 45.0 # crank degrees of burn at zero rpm, estimate
const BURN_DEG_PER_RPM := 0.002 # the flame takes about the same time in ms, so the burn spans more crank degrees as rpm rises, estimate
const CA50_TARGET := 10.0 # deg after TDC where half the charge is burnt. Inside the researched 7-12 deg window (docs/engine_physics/07). The SAE papers put best torque at 7-8; 8 was tried and pops at idle and starves the fuel flow read, so it needs an idle/cruise split with dyno evidence, not a constant change
const WIEBE_CA50 := 0.465 # Wiebe point where 50% is burnt, as a share of the burn duration
const WIEBE_A := 6.908 # Wiebe efficiency factor, 99.9% burnt at the end of the burn duration
const WIEBE_END := 0.9985 # share burnt when the flame has crossed the whole charge (the curve ends at 0.999)
const WIEBE_M := 2.0 # Wiebe form factor, slow start, fast middle, slow end
const STEP_DEG := 10.0 # cylinder integration step, deg, coarse enough to run at 60 fps
const LIVE_MULTI_STEP_DEG := 3.0 # crank-angle ceiling for the live four-or-more-cylinder path
const LARGE_RUNNER_STEP_DEG := 1.0 # large-port filling needs this resolution; see R1M convergence audit
# Woschni (1967, SAE 670931) gas-side heat transfer, SI form as in Heywood's Internal Combustion Engine Fundamentals
const WOSCHNI_H := 3.26 # W/(m²·K) coefficient, with B^-0.2 p^0.8 T^-0.55 w^0.8 (B m, p kPa, T K, w m/s)
const WOSCHNI_C1 := 2.28 # gas speed per mean piston speed, compression and expansion
const WOSCHNI_C1_GAS := 6.18 # gas speed per mean piston speed, gas exchange
const WOSCHNI_C2 := 0.00324 # m/(s·K), pressure-rise term during combustion and expansion
const WALL_TEMP := 420.0 # K, mean wall temperature; estimate inside the 400-450 K typical liquid-cooled range

# valve timing (deg, phi): intake open 350 to close 580, exhaust open 140 to close 370
const INTAKE_OPEN := 350.0
const INTAKE_CLOSE := 590.0
const EXHAUST_OPEN := 140.0
const EXHAUST_CLOSE := 370.0
const INTAKE_LIFT := 0.006 # m, peak lift, estimate
const EXHAUST_LIFT := 0.005 # m, peak lift, estimate
const INTAKE_VALVE_D := 0.020 # m, per valve (2 valves), estimate
const EXHAUST_VALVE_D := 0.017 # m, per valve (2 valves), estimate
const INTAKE_PORT_AREA := 2.0 * PI * 0.0125 * 0.0125 # m², estimate
const EXHAUST_PORT_AREA := 2.0 * PI * 0.0105 * 0.0105 # m², estimate
# Intake runner between the manifold and the valve: the air column has inertia (A/L), the port holds gas (volume).
# That lumped resonance is what makes volumetric efficiency rise to a peak at one engine speed (ram tuning).
const RUNNER_AREA := 6.6e-4 # m², runner cross-section, 29 mm bore, estimate
const RUNNER_LENGTH := 0.25 # m, throttle body to valve, estimate
const RUNNER_LOSS := 1.5 # dynamic-pressure loss coefficient of the runner, estimate
# J/kg between the two enthalpy zeros: GasProperties counts from 300 K, the pipe's constant-gamma gas from 0 K.
const PIPE_ENTHALPY_ZERO := (ExhaustGas.GAMMA * ExhaustGas.R / (ExhaustGas.GAMMA - 1.0) - GasProperties.R) * GasProperties.T_MIN
const MAX_FLOW_DT := 2.5e-4 # s, longest port step, the port volume is stiff against the valve flow
const OVERLAP_RETURN_BELOW := 0.9 # fraction of atmosphere: below this the overlap push stays in the port and is drawn back in
const PORT_THERMAL_TAU := 3.0 # s of exhaust-flow exposure for the port/header wall to follow its gas. The valve is only
# open part of the cycle, so a few seconds of flow is the tens of seconds a real header takes to heat or cool - which is why
# a bike still bangs seconds after the throttle shuts, and why a fuel-cut limiter does not cool the pipe in one. Estimate
# from the wall mass; ExhaustHeat uses the same idea for the glow.
const AUTO_IGNITE_K := 900.0 # K, GAS temp at which a flammable unlit charge lights in the exhaust, ESTIMATE (t_a3336eab G4).
# The temperature where gasoline-air ignition delay falls to the ~millisecond exhaust residence time at ~1 bar.
# NASA CR-175064 (Lefebvre, Freeman & Cowell, Purdue, 1986): autoignition when residence time exceeds ignition
# delay; tau ~ P^-n * exp(E/Ru*T), n ~ 0.5-2.5, so at exhaust pressure the ms-delay temperature sits well above
# the 650-900 K high-pressure RCM band. Kept identical to ExhaustGas.IGNITION_K so the lumped valve rule and the
# 1D pipe agree on when a flammable mix lights. A GAS temperature, not the port wall: the EVO gate reads the
# charge/blowdown mix temperature, not _port_heat (the legacy wall gate watched a cooled wall that never fired).
const BACKFIRE_BURN := 0.5 # share of the unlit charge that burns in the hot exhaust when it catches, estimate
const RICH_MISFIRE_LAMBDA := 0.65 # below this the charge is too rich to burn fully: the rest of the fuel leaves unburnt
const FILM_DEPOSIT := 0.3 # share of the sprayed fuel that lands on the port wall, estimate
const FILM_EVAP_CYCLES := 3.0 # cycles for the port-wall film to evaporate back into the charge, estimate
const EXHAUST_FLOW_BINS := 90

# Valve events of this cylinder's cams: crank degrees after firing top dead centre, and peak lift in metres.
# The stock constants above are the defaults; set_cams() takes them from the engine spec.
var intake_open := INTAKE_OPEN
var intake_close := INTAKE_CLOSE
var exhaust_open := EXHAUST_OPEN
var exhaust_close := EXHAUST_CLOSE
var intake_lift := INTAKE_LIFT
var exhaust_lift := EXHAUST_LIFT
var intake_seat_d := INTAKE_VALVE_D * SEAT_OF_HEAD # m, what the flow goes through; the head is wider
var exhaust_seat_d := EXHAUST_VALVE_D * SEAT_OF_HEAD
var intake_valve_d := INTAKE_VALVE_D
var exhaust_valve_d := EXHAUST_VALVE_D
var runner_length := RUNNER_LENGTH
var runner_area := RUNNER_AREA
var port_throat_area := INTAKE_PORT_AREA # m2. Read only by native libraries older than 2026-12-23: VALVE_FLOW already holds the port
var port_loss_k := RUNNER_LOSS # loss of the lumped runner; older native libraries also charge it at the valve
# ITB node (t_ca171b48): when node_volume > 0 the runner's upstream boundary is this cylinder's own throttle-body
# node, coupled implicitly with the runner+port inside the fine substep so the node conserves mass at any throttle.
var node_volume := 0.0 # m3, butterfly-to-runner gas volume; 0 = shared manifold (no node); set_cams takes it from the spec
var node_p := P0 # Pa, this body's node pressure, persists across advances
var node_supply := P0 # Pa, upstream supply set by the lead each advance
var node_plate_area := 0.0 # m2, effective plate orifice this advance
var node_bypass_area := 0.0 # m2, bypass orifice this advance
var node_plate_mass := 0.0 # kg through the plate this advance (out-accumulator)
var node_bypass_mass := 0.0 # kg through the bypass this advance (out-accumulator)
var wall_heat_scale := 1.0
var wall_temp_k := WALL_TEMP # K; supplied by the thermal model when available
var flow_step_deg := STEP_DEG

# Cam profile parameters (set by set_cams from EngineSpec)
var _intake_profile := 0
var _exhaust_profile := 0
var _intake_lift_curve: Array = []
var _exhaust_lift_curve: Array = []
var _intake_flat_frac := 0.3
var _exhaust_flat_frac := 0.3
var _intake_open_ramp := 0.0
var _intake_close_ramp := 0.0
var _exhaust_open_ramp := 0.0
var _exhaust_close_ramp := 0.0
var _intake_duration_050 := 0.0
var _exhaust_duration_050 := 0.0
var valve_cd := CD_VALVE

var swept := 0.0 # m³
var clearance := 0.0 # m³
var bore := 0.0 # m
var piston_area := 0.0 # m²
var stroke := 0.0 # m
var recip_kg := 0.15 # piston plus rod small end, kg
var rod_ratio := 1.6 # rod length over crank radius
var phi := 0.0 # unwrapped crank angle, deg
var mass := 0.0 # kg of gas in the cylinder
var temp := T0 # K
var pressure := P0 # Pa
var burn_energy_left := 0.0 # J still to release in this cycle
var burn_energy := 0.0 # J released by the charge in this cycle, total
var port_p := P0 # Pa, gas pressure at the intake valve
var runner_q := 0.0 # kg/s, flow along the runner toward the cylinder
var intake_wave: IntakeRunnerGas = null # a runner set by a diagnostic or test: replaces the model's own and forces the script path
# The intake runner as a 1D column of air (IntakeRunnerGas): its pressure waves fill the cylinder, which the lumped runner and port cannot.
# set_cams turns it on; setup() alone keeps the lumped model. Off (tests) or with a native library that lacks it, the lumped model runs.
const RUNNER_CELL_M := 0.02 # 5 to 20 mm cells give the same pull within 0.3 % peak power (docs 06, 6.10); 20 costs under half of 10
const RUNNER_MAX_CELLS := 64 # the native state holds this many
static var use_runner_1d := true
var runner_cells := 0 # 0: lumped runner and port
var _runner: IntakeRunnerGas = null # the script path's runner, built on first use
var exhaust_temp := 300.0 # K, the gas temperature when the exhaust valve last opened: the exhaust temperature sensor
var peak_temp := 300.0 # K, the hottest gas in the current cycle so far
var last_peak_temp := 300.0 # K, the hottest gas in the last complete cycle: the chamber temperature sensor reads it
var last_lambda := 1.0 # the mixture the O2 sensor reads, relative to stoichiometric: 1.0 is exact, above is lean
var _fired := false # true when this cycle's charge was lit, so its exhaust is hot
var film_kg := 0.0 # kg of fuel on the port wall, released into the charge over a few cycles
var fuel_unburnt_kg := 0.0 # kg of fuel injected into this charge but not lit: it leaves unburnt
var _port_heat := T0 # K, the port/header WALL temperature: an unlit charge catches from it, and it lags the gas by seconds
var backfire_j := 0.0 # J released by backfires since the engine last read it
var unlit_charge_kg := 0.0 # unlit fresh charge (fuel and its air) the exhaust valve let into the pipe since the simulator last read it, kg
var unlit_heat_j := 0.0 # the heat that charge releases burning (the fuel the air can burn, times the heating value and the combustion efficiency), J
var _back_kg := 0.0 # kg of cylinder gas that overlap pushed into the intake port and that has not come back yet
var _back_temp := T0 # K, its temperature: it returns hot, not at the manifold's temperature
# K, the gas this cylinder last pushed into its exhaust port. Last out is first back in, so a reversed flow brings it back at this heat.
# shortcut: no heat lost to the port wall while it waits; the pipe solver (exhaust_solver) carries that loss.
var port_gas_temp := T0
var _new_air := 0.0 # kg of this cycle's intake air in the cylinder: what overlap let in is air, not leftover gas
var _residual_kg := 0.0 # kg of burnt gas left in the cylinder when the exhaust valve closed
var _residual_temp := T0 # K, that gas's temperature when the exhaust valve closed: it is hot, not fresh charge
var _overlap_out := 0.0 # kg pushed back out the intake while the exhaust valve was still open; it is burnt gas, not fresh air
var _burnt := 0.0 # share of this cycle's fuel energy released so far, 0 = fresh air, 1 = all burnt
var wall_loss_j := 0.0 # J of heat lost to the walls since the cylinder was made
var _u := 0.0 # J, internal energy of the gas: the state that carries from step to step, temperature follows from it
var enthalpy_in_j := 0.0 # J of gas enthalpy brought in since the cylinder was made
var enthalpy_out_j := 0.0 # J of gas enthalpy carried out since the cylinder was made
var exhaust_mdot := 0.0 # kg/s into the pipe over the last advance, negative when the pipe flows back in
var exhaust_power := 0.0 # W of enthalpy into the pipe over the last advance
var _exhaust_flow_cycle := PackedFloat32Array()
var _cycle_work := 0.0 # J, ∮P dV since the last intake opening
var _cycle_deg := 0.0
var _cycle_peak_p := 0.0 # Pa
var _cycle_max_dp := 0.0 # Pa per crank degree
var _cycle_p := 0.0
var _ca10 := -1.0 # unwrapped crank angle where the burn fraction crossed the mark, or -1
var _ca50 := -1.0
var _ca90 := -1.0
var last_imep := 0.0 # Pa, net indicated, full four strokes of the last closed cycle
var last_peak_pressure := 0.0 # Pa
var last_dp_dtheta := 0.0 # Pa per crank degree, the steepest pressure rise of that cycle
var last_ca10 := -1.0 # crank degrees after firing top dead centre
var last_ca50 := -1.0
var last_ca90 := -1.0
var last_burn_10_90 := 0.0 # crank degrees from 10% to 90% burnt
var last_fresh_kg := 0.0 # air trapped at intake closing, residuals removed
var last_ivc_temp := T0 # K, charge temperature at intake closing
var _ivc_p := P0 # Pa, cylinder pressure at intake closing, the motored reference for Woschni
var _ivc_v := 0.0 # m³, cylinder volume at intake closing
var _ivc_t := T0 # K, cylinder temperature at intake closing
var last_residual_fraction := 0.0 # share of the trapped mass that is leftover exhaust


func setup(bore_mm: float, stroke_mm: float, compression_ratio: float, recip: float = 0.15, rod_lambda: float = 1.6) -> void:
	bore = bore_mm * 0.001
	piston_area = PI * bore * bore / 4.0
	stroke = stroke_mm * 0.001
	swept = piston_area * stroke
	recip_kg = recip
	rod_ratio = rod_lambda
	clearance = swept / (compression_ratio - 1.0)
	_cfg_dirty = true
	_ccv_state = ccv_seed if ccv_seed != 0 else CCV_SEED_DEFAULT
	_ccv_factor = 1.0
	pressure = P0
	temp = T0
	mass = pressure * clearance / (R * temp)
	_u = mass * GasProperties.u(0.0, temp)
	phi = 0.0
	port_p = P0
	runner_q = 0.0
	node_p = P0
	if intake_wave != null:
		intake_wave.reset(P0, T0)
	_runner = null
	if _st.size() > S_PIPE_CELLS:
		_st[S_PIPE_CELLS] = 0.0
	_exhaust_flow_cycle.resize(EXHAUST_FLOW_BINS)
	_exhaust_flow_cycle.fill(0.0)


# Cells of the 1D runner for this length, 0 when the lumped model is to run.
static func runner_cells_of(length: float) -> int:
	if not use_runner_1d or not native_available or _native_config_size < 33: # no native runner (or an older library): the script path is too slow to run live
		return 0
	return clampi(roundi(length / RUNNER_CELL_M), 2, RUNNER_MAX_CELLS)


# Intake runner cross-section, m²: the preset's equivalent bore, or the legacy 29 mm tube when it sets none. The physics
# and the drawn runner and head port (IntakeModel, EngineModel) both read this, so the part on screen is the one simulated.
static func runner_area_of(spec: EngineSpec) -> float:
	return PI * pow(spec.runner_bore_mm * 0.001, 2) / 4.0 if spec.runner_bore_mm > 0.0 else RUNNER_AREA


# Takes this cylinder's valve events and lifts from the engine spec.
func set_cams(spec: EngineSpec) -> void:
	intake_open = spec.intake_open_deg()
	intake_close = spec.intake_close_deg()
	exhaust_open = spec.exhaust_open_deg()
	exhaust_close = spec.exhaust_close_deg()
	intake_lift = spec.intake_lift_mm * 0.001
	exhaust_lift = spec.exhaust_lift_mm * 0.001
	intake_valve_d = spec.intake_valve_mm * 0.001
	exhaust_valve_d = spec.exhaust_valve_mm * 0.001
	intake_seat_d = spec.intake_seat_mm * 0.001 if spec.intake_seat_mm > 0.0 else intake_valve_d * SEAT_OF_HEAD
	exhaust_seat_d = spec.exhaust_seat_mm * 0.001 if spec.exhaust_seat_mm > 0.0 else exhaust_valve_d * SEAT_OF_HEAD
	runner_length = spec.runner_length_m
	runner_area = runner_area_of(spec)
	# only a measured bore makes a pipe: with the placeholder area the 1D runner would choke a big cylinder
	runner_cells = runner_cells_of(runner_length) if spec.runner_bore_mm > 0.0 else 0
	_runner = null
	if _st.size() > S_PIPE_CELLS:
		_st[S_PIPE_CELLS] = 0.0 # the native pipe restarts too
	wall_heat_scale = spec.wall_heat_scale
	
	# Cam profile parameters
	var intake_profile := spec.intake_lobe_profile if spec.intake_lobe_profile >= 0 else spec.cam_lobe_profile
	var exhaust_profile := spec.exhaust_lobe_profile if spec.exhaust_lobe_profile >= 0 else spec.cam_lobe_profile
	_intake_profile = int(intake_profile)
	_exhaust_profile = int(exhaust_profile)
	_intake_lift_curve = spec.intake_lift_curve
	_exhaust_lift_curve = spec.exhaust_lift_curve
	_intake_flat_frac = spec.intake_flat_fraction
	_exhaust_flat_frac = spec.exhaust_flat_fraction
	_intake_open_ramp = spec.intake_open_ramp_deg
	_intake_close_ramp = spec.intake_close_ramp_deg
	_exhaust_open_ramp = spec.exhaust_open_ramp_deg
	_exhaust_close_ramp = spec.exhaust_close_ramp_deg
	_intake_duration_050 = spec.intake_duration_050_deg
	_exhaust_duration_050 = spec.exhaust_duration_050_deg
	valve_cd = spec.valve_cd
	port_throat_area = spec.intake_port_throat_mm2 * 1e-6 if spec.intake_port_throat_mm2 > 0.0 else INTAKE_PORT_AREA
	port_loss_k = spec.intake_port_loss_k if spec.intake_port_loss_k > 0.0 else RUNNER_LOSS
	node_volume = PI * pow(maxf(spec.throttle_bore_mm, 1.0) * 0.0005, 2.0) * maxf(spec.throttle_body_length_mm, 1.0) * 0.001 if spec.individual_throttles else 0.0
	if spec.valves_per_cylinder != 4:
		_set_valve_count(spec)
	_cfg_dirty = true


# The flow code always works two equal valves a side. n valves flow exactly like two at sqrt(n / 2) of their diameter and
# lift: the same area at the same lift over diameter. The lobe is sampled, because its seat ramps are a fixed height and a
# smaller peak lift alone would change its shape.
func _set_valve_count(spec: EngineSpec) -> void:
	var k_in := sqrt(ceilf(spec.valves_per_cylinder * 0.5) * 0.5)
	var k_ex := sqrt(floorf(spec.valves_per_cylinder * 0.5) * 0.5)
	intake_valve_d *= k_in
	intake_seat_d *= k_in
	intake_lift *= k_in
	exhaust_valve_d *= k_ex
	exhaust_seat_d *= k_ex
	exhaust_lift *= k_ex
	_intake_lift_curve = _sampled_lobe(spec, true, k_in)
	_exhaust_lift_curve = _sampled_lobe(spec, false, k_ex)
	_intake_profile = EngineSpec.CamLobeProfile.CUSTOM
	_exhaust_profile = EngineSpec.CamLobeProfile.CUSTOM


# [degrees, mm] pairs one crank degree apart.
static func _sampled_lobe(spec: EngineSpec, intake: bool, scale: float) -> Array:
	var from := spec.intake_open_deg() if intake else spec.exhaust_open_deg()
	var to := spec.intake_close_deg() if intake else spec.exhaust_close_deg()
	var points := []
	var steps := ceili(to - from)
	for i in steps + 1:
		var deg := lerpf(from, to, float(i) / steps)
		points.append([deg, valve_lift(spec, intake, deg) * 1000.0 * scale])
	return points


# Puts the piston at a phase with the gas at atmospheric pressure, so the start state matches the volume.
func start_at(phase_deg: float) -> void:
	phi = fposmod(phase_deg, 720.0)
	mass = pressure * volume(phi) / (R * temp)
	_u = mass * GasProperties.u(0.0, temp)


# The compression ratio the geometry gives: (swept + clearance) / clearance, i.e. what setup() was handed. It is checked
# against every preset, so the number in the data and the volume the gas is squeezed into cannot drift apart.
func compression_ratio_geometric() -> float:
	return (swept + clearance) / maxf(clearance, 1e-12)


# The compression ratio the CHARGE actually sees: the cylinder volume when the intake valve shuts, over the clearance
# volume at TDC. A late intake closing pushes part of the swept volume back into the port, so this sits below the
# geometric ratio - which is why a long-duration cam loses compression at low speed without the piston changing. Before
# the first intake closing there is no measured state yet, so the geometric ratio is returned.
func compression_ratio_effective() -> float:
	if _ivc_v <= 0.0:
		return compression_ratio_geometric()
	return _ivc_v / maxf(volume(0.0), 1e-12)


# Cylinder volume at phase phi, m³.
func volume(phi_deg: float) -> float:
	var angle := deg_to_rad(phi_deg)
	var crank_radius := stroke * 0.5
	var rod_length := rod_ratio * crank_radius
	var crank_offset := crank_radius * sin(angle)
	var displacement := crank_radius * (1.0 - cos(angle)) + rod_length - sqrt(rod_length * rod_length - crank_offset * crank_offset)
	return clearance + piston_area * displacement


const CHECK_LIFT_M := 0.00127 # 0.050 inch, the cam-card checking height
const SEAT_OVER_050 := 1.14 # the calculator's seat duration when the advertised figure is left blank


# Lift of one valve, metres, using the same lobe the cylinder breathes through.
static func valve_lift(spec: EngineSpec, intake: bool, phi_deg: float) -> float:
	var profile := spec.intake_lobe_profile if intake else spec.exhaust_lobe_profile
	if profile < 0:
		profile = spec.cam_lobe_profile
	if intake:
		return lobe_lift(phi_deg, spec.intake_open_deg(), spec.intake_close_deg(), spec.intake_lift_mm * 0.001,
				profile, spec.intake_lift_curve, spec.intake_open_ramp_deg, spec.intake_close_ramp_deg, spec.intake_duration_050_deg)
	return lobe_lift(phi_deg, spec.exhaust_open_deg(), spec.exhaust_close_deg(), spec.exhaust_lift_mm * 0.001,
			profile, spec.exhaust_lift_curve, spec.exhaust_open_ramp_deg, spec.exhaust_close_ramp_deg, spec.exhaust_duration_050_deg)


# Valve lift, metres. The cam-card lobe is the MGI calculator: a raised cosine between the 0.050 inch points
# and a straight ramp from there to the seat.
static func lobe_lift(phi_deg: float, open_deg: float, close_deg: float, peak_m: float,
		profile: int, curve: Array, open_ramp: float, close_ramp: float, duration_050: float) -> float:
	var p := fposmod(phi_deg, 720.0)
	if profile == EngineSpec.CamLobeProfile.CUSTOM:
		return _curve_lift(curve, p)
	if p < open_deg or p > close_deg or close_deg <= open_deg or peak_m <= 0.0:
		return 0.0
	var seat := close_deg - open_deg
	if profile == EngineSpec.CamLobeProfile.HALF_SINE:
		return peak_m * sin(PI * (p - open_deg) / seat)
	var ramps := EngineSpec.seat_ramps(seat, duration_050, open_ramp, close_ramp)
	var check_open := open_deg + ramps.x
	var check_close := close_deg - ramps.y
	var check_m := minf(CHECK_LIFT_M, peak_m * 0.5)
	var half := maxf((check_close - check_open) * 0.5, 0.5)
	var centre := (check_open + check_close) * 0.5
	var cos_arg := clampf(2.0 * check_m / peak_m - 1.0, -1.0, 1.0)
	var omega := acos(cos_arg) / half
	var velocity := peak_m * 0.5 * omega * sin(omega * half)
	var acceleration := -peak_m * 0.5 * omega * omega * cos(omega * half)
	if ramps.x > 0.05 and p < check_open:
		return _seat_ramp((p - open_deg) / ramps.x, check_m, velocity * ramps.x, acceleration * ramps.x * ramps.x)
	if ramps.y > 0.05 and p > check_close:
		return _seat_ramp((close_deg - p) / ramps.y, check_m, velocity * ramps.y, acceleration * ramps.y * ramps.y)
	return peak_m * 0.5 * (cos(omega * (p - centre)) + 1.0)


# Quintic Hermite segment: zero lift/velocity/acceleration at the seat, matching the cosine at checking lift.
static func _seat_ramp(t: float, lift: float, velocity: float, acceleration: float) -> float:
	var a := 10.0 * lift - 4.0 * velocity + 0.5 * acceleration
	var b := -15.0 * lift + 7.0 * velocity - acceleration
	var c := 6.0 * lift - 3.0 * velocity + 0.5 * acceleration
	return t * t * t * (a + t * (b + t * c))


static func _curve_lift(curve: Array, deg: float) -> float:
	if curve.size() < 2:
		return 0.0
	for i in range(curve.size() - 1):
		var d1 := float(curve[i][0])
		var d2 := float(curve[i + 1][0])
		if deg >= d1 and deg <= d2:
			var span := d2 - d1
			if span <= 0.0:
				return float(curve[i][1]) * 0.001
			var t := (deg - d1) / span
			return lerpf(float(curve[i][1]), float(curve[i + 1][1]), t) * 0.001
	return 0.0


func _lift(phi_deg: float, open_deg: float, close_deg: float, peak: float,
		profile: int, lift_curve: Array, _flat_frac: float,
		open_ramp_deg: float, close_ramp_deg: float, duration_050: float) -> float:
	return lobe_lift(phi_deg, open_deg, close_deg, peak, profile, lift_curve, open_ramp_deg, close_ramp_deg, duration_050)


# Exhaust valve curtain area at this crank phase, m² (two valves, capped by the port).
func exhaust_valve_area(phase_deg: float) -> float:
	var lift_m := _lift(phase_deg, exhaust_open, exhaust_close, exhaust_lift,
		_exhaust_profile, _exhaust_lift_curve, _exhaust_flat_frac,
		_exhaust_open_ramp, _exhaust_close_ramp, _exhaust_duration_050)
	return minf(2.0 * PI * exhaust_valve_d * lift_m, 0.5 * PI * exhaust_valve_d * exhaust_valve_d)


# Signed mass flow, kg/s, from side 1 to side 2 through an orifice of this area.
# Flow through the exhaust valve, solved together with the pipe behind it: what the valve blows out raises the pressure it
# blows against, p = p_ex + z m (the outgoing wave, z = c/A). Without that a flow held over a whole step overfills the pipe's first cell.
# p_ex is then the pressure of the arriving wave alone. The gas swells to the pipe's temperature share, so hot gas pushes harder.
static func piped_flow(area: float, p: float, t: float, p_ex: float, t_ex: float, z: float) -> float:
	var hi := mass_flow(area, p, t, p_ex, t_ex)
	if z <= 0.0 or hi == 0.0:
		return hi
	var k := z * t / maxf(t_ex, 200.0) if hi > 0.0 else z
	var lo := 0.0
	var f_lo := hi # the flow the valve wants less the flow assumed; falls from hi to at most 0
	var f_hi := mass_flow(area, p, t, maxf(p_ex + k * hi, 200.0), t_ex) - hi
	var tolerance := 1.0e-9 * absf(hi)
	for _i in 24:
		if absf(f_hi) <= tolerance:
			return hi
		var m := hi - f_hi * (hi - lo) / (f_hi - f_lo)
		var f := mass_flow(area, p, t, maxf(p_ex + k * m, 200.0), t_ex) - m
		if (f > 0.0) == (f_hi > 0.0):
			f_lo *= 0.5 # Illinois
		else:
			lo = hi
			f_lo = f_hi
		hi = m
		f_hi = f
	return hi


static func mass_flow(area: float, p1: float, t1: float, p2: float, t2: float) -> float:
	if area <= 0.0:
		return 0.0
	if p1 >= p2:
		return _subsonic(area, p1, t1, p2)
	return -_subsonic(area, p2, t2, p1)


static func _subsonic(area: float, p_up: float, t_up: float, p_down: float) -> float:
	var pr := p_down / p_up
	var k := CD_VALVE * area * p_up / sqrt(R * t_up)
	var crit := pow(2.0 / (G + 1.0), G / (G - 1.0))
	if pr <= crit:
		return k * sqrt(G * pow(2.0 / (G + 1.0), (G + 1.0) / (G - 1.0)))
	return k * sqrt(2.0 * G / (G - 1.0) * (pow(pr, 2.0 / G) - pow(pr, (G + 1.0) / G)))


# Crank degrees per step stay coarse. A wide-open valve on a small chamber needs a shorter step than that:
# one long step can empty it, and the next step draws the exhaust back in. That reversal is a whistle.
func _flow_steps(dphi: float, dt: float, pm: float, tm: float, p_ex: float, t_ex: float) -> int:
	# Large runners lose their high-frequency filling pulse to numerical damping
	# at the legacy 10–20 degree limit; verified by the R1M timestep comparison.
	var max_deg := minf(flow_step_deg, LARGE_RUNNER_STEP_DEG) if runner_area > RUNNER_AREA else flow_step_deg
	# Boundedness (t_70e61aba): one advance never resolves more flow subdivisions than the exhaust bank has
	# cells per 720 deg cycle (one sample per bin is the finest history it can record). The crank-angle term
	# was uncapped in dphi, so an absurd crank speed made the substep count -- and the frame cost -- unbounded.
	# Cap = EXHAUST_FLOW_BINS, derived from the bank geometry. Normal dphi (<= ~19 deg at the limiter) and the
	# frame-clock dt term (<= 4 per physics substep) sit far below it, so operation is untouched. Non-finite or
	# out-of-domain input takes the cap explicitly, twin-identical with cylinder_kernel.cpp (ceili(INF) is UB).
	var angle_steps := EXHAUST_FLOW_BINS
	if is_finite(dphi) and max_deg > 0.0:
		angle_steps = ceili(minf(absf(dphi) / max_deg, float(EXHAUST_FLOW_BINS)))
	var dt_steps := 0
	if is_finite(dt):
		dt_steps = ceili(minf(dt / MAX_FLOW_DT, float(EXHAUST_FLOW_BINS)))
	var steps := maxi(1, maxi(angle_steps, dt_steps))
	if dt <= 0.0 or mass < 1e-7:
		return steps
	var mid := phi + dphi * 0.5
	var end := phi + dphi
	var cd := valve_cd / CD_VALVE
	var ex_area := maxf(exhaust_valve_area(phi), maxf(exhaust_valve_area(mid), exhaust_valve_area(end))) * cd
	var in_area := maxf(_intake_area(phi), maxf(_intake_area(mid), _intake_area(end))) * cd
	var finer := steps
	# The extra splits are clamped in float BEFORE ceili, twin-identical with cylinder_kernel.cpp: the
	# final mini(finer, maxi(steps, 24)) already bounds the result, so clamping the argument to that same
	# ceiling changes no reachable value and keeps the int cast defined for absurd-but-finite gas state.
	var lim := float(maxi(steps, 24))
	var mdot := absf(mass_flow(ex_area, maxf(pressure, p_ex), maxf(temp, 250.0), minf(pressure, p_ex), t_ex))
	mdot = maxf(mdot, absf(mass_flow(in_area, maxf(port_p, pm), maxf(tm, 250.0), minf(pressure, pm), temp)))
	var cap := 0.1 * mass
	if mdot * dt > cap * float(finer):
		finer = maxi(finer, ceili(minf(mdot * dt / cap, lim)))
	# Near equal pressure the orifice slope is steep, so a step sized on mass alone still reverses.
	var opening := maxf(ex_area, in_area)
	if opening > 0.0:
			var vol := mass * R * maxf(temp, 250.0) / maxf(pressure, 1000.0)
			var wave := sqrt(G * R * maxf(temp, 250.0))
			var dt_ok := 0.2 * vol / (opening * wave)
			if dt_ok > 0.0:
				finer = maxi(finer, ceili(minf(dt / dt_ok, lim)))
	# The crank-angle step is never coarsened. The extra splits are capped so a small chamber cannot stall the frame.
	return mini(finer, maxi(steps, 24))


func _intake_area(phase_deg: float) -> float:
	var lift_m := _lift(phase_deg, intake_open, intake_close, intake_lift,
		_intake_profile, _intake_lift_curve, _intake_flat_frac,
		_intake_open_ramp, _intake_close_ramp, _intake_duration_050)
	return minf(2.0 * PI * intake_valve_d * lift_m, 0.5 * PI * intake_valve_d * intake_valve_d)


# Native path. The hot loop below (_advance_gd) is also written in C++ (gdextension/src/cylinder_kernel.cpp, class CylinderKernel).
# When that library is loaded, advance() hands the state to it as one array and reads the result back; if it is missing (an old
# app, a platform without the library) the GDScript loop runs instead. The two must agree: tests/unit/engine/cylinder_native_test.gd.
# The state order here is CylinderKernel::StateIndex; the config order is CylinderKernel::ConfigIndex.
# ITB throttle-body node orifice (t_ca171b48): mirrors EngineAir._orifice_between / IntakeModel::orifice_between
# (CD 0.8, charge temperature t), signed by pressure difference. Couples the node to the runner implicitly.
const NODE_CD := 0.8
const NODE_FLOW_PROBE_PA := 50.0 # Pa, finite-difference slope of the orifice law about the node pressure


static func _node_orifice(area: float, up: float, down: float, t: float) -> float:
	var pr := down / up
	if pr >= 1.0 or area <= 0.0:
		return 0.0
	var kk := NODE_CD * area * up / sqrt(R * t)
	var crit := pow(2.0 / (G + 1.0), G / (G - 1.0))
	if pr <= crit:
		return kk * sqrt(G * pow(2.0 / (G + 1.0), (G + 1.0) / (G - 1.0)))
	return kk * sqrt(2.0 * G / (G - 1.0) * (pow(pr, 2.0 / G) - pow(pr, (G + 1.0) / G)))


static func _node_flow(area: float, upstream: float, downstream: float, t: float) -> float:
	return _node_orifice(area, upstream, downstream, t) if downstream <= upstream else -_node_orifice(area, downstream, upstream, t)


static var native_available := ClassDB.class_exists("CylinderKernel")
static var _native_config_size: int = int(ClassDB.class_call_static("CylinderKernel", "config_size")) if native_available else 0
static var _native_state_size: int = int(ClassDB.class_call_static("CylinderKernel", "state_size")) if native_available else 0
static var use_native := true # tests switch this to compare the two paths
# asked once: this runs for every cylinder on every sub-step
static var _native_has_ramps := native_available and ClassDB.class_has_method("CylinderKernel", "supports_smooth_seat_ramps")
const S_TANK_MASS := 43
const S_OUT_TORQUE := 44
const S_OUT_DRAWN := 45
const S_FILM_KG := 46 # fuel on the port wall, kg (in and out)
# 47 is unused: it held the last step's intake flow, which the port loss no longer reads. Kept so the layout matches built libraries.
const S_BINS := 48
const S_IVC_P := 138 # intake-closing pressure, volume and temperature (Woschni reference state)
const S_IVC_V := 139
const S_IVC_T := 140
const S_RESIDUAL_TEMP := 141 # K, temperature of the burnt gas left at exhaust closing
const S_UNLIT_KG := 142 # unlit fresh charge (fuel and its air) passed into the exhaust since the simulator last read it, kg
const S_UNLIT_J := 143 # the heat that charge releases if it burns, J
# ITB node (t_ca171b48): trailing slots, an older kernel stops before them (detected via _native_state_size).
const S_NODE_P := 144
const S_NODE_SUPPLY := 145
const S_NODE_PLATE_AREA := 146
const S_NODE_BYPASS_AREA := 147
const S_NODE_PLATE_MASS := 148
const S_NODE_BYPASS_MASS := 149
# Cycle-to-cycle combustion variability (t_ad4aa02f). The PRNG state and the current cycle's burn-duration
# factor ride in the state array so the GD and native twins draw the SAME sequence and a save/load keeps it.
const S_CCV_STATE := 150 # xorshift32 PRNG state, carried as an exact double (< 2^32)
const S_CCV_FACTOR := 151 # this cycle's multiplier on the 10-90 burn duration
const S_CCV_SIGMA := 152 # capped dispersion used this cycle (mean-work stretch input)
const S_BACK_KG := 153 # cylinder gas pushed into the intake port in overlap, not yet returned, kg
const S_BACK_TEMP := 154 # K, its temperature
const S_BURN_SCALE := 155 # this charge's burn length over the wide-open burn length
const S_EXHAUST_Z := 156 # pressure the exhaust pipe answers each kg/s with, Pa s/kg
const S_LEFT_AIR := 157 # share of the gas left in the cylinder that is unburnt air
const S_LEFT_FUEL := 158 # share of it that is unburnt fuel
const STATE_SIZE := 352
const S_NEW_AIR_KG := 47
const S_PIPE_CELLS := 159 # cells of the 1D runner held in the state; 0 restarts it at the manifold's pressure
# CCV model: sigma(burn duration) = gain * x_residual * (S_L_ref / S_L). Cyclic dispersion in a SI engine is
# dominated by the early flame kernel, which is most sensitive to the residual fraction near the plug and to
# the laminar flame speed (slow burn => more dispersion). S_L is the existing Metghalchi-Keck model; S_L_ref
# is its 298 K / 1 atm reference for iso-octane (~0.40 m/s). The draw is a bounded zero-mean unit-variance
# Irwin-Hall(4) variate, so the factor stays in [0.5, 1.5] and no cycle can blow up. gain=0 disables it exactly.
const CCV_GAIN_DEFAULT := 0.6
const CCV_SEED_DEFAULT := 2596069104 # 0x9E3779B9, non-zero so the xorshift never locks at 0
const CCV_SL_REF := 0.40 # m/s
const CCV_FACTOR_MIN := 0.5
const CCV_FACTOR_MAX := 1.5
# Validity bound on the linearized scatter (round 2, t_ad4aa02f). The factor model b' = b*(1+sigma*xi)
# is a small-dispersion linearization; the [0.5, 1.5] clamp is the physical misfire/partial-burn guard.
# |xi| <= sqrt(12) = 3.464 (Irwin-Hall(4) bound), so sigma <= 0.15 keeps |sigma*xi| <= 0.52 and clamp
# activation below ~0.1% of draws -- the dispersion stays a complete-burn cyclic scatter, and the
# second-order mean-work stretch (eps = 0.5*kappa*sigma^2 ~ 0.04) is accurate. Measured counterfactual
# (paired renders, current tree, same IR/metric): raising the cap to 0.30 lifts idle exhaust pulse COV
# only 1.39% -> 2.05% but drifts idle rpm 1354 -> 1378 (stretch residual O(sigma^4) + clamp saturation),
# dropping idle-engine CORE 65.3 -> 56.3. Reaching the ~3% pulse-COV target needs sigma ~ 0.5, i.e. the
# uncapped true-idle value (x_res ~ 0.49 collapses S_L to the 0.05 floor, sigma ~ 2.3, burn COV ~ 46%):
# bang-bang 0.5x/1.5x burns, a partial-burn regime the Wiebe model cannot represent, and idle rpm 1415
# with CORE 64.9/59.5. So COV ~ 3% and CORE >= baseline are jointly unreachable inside this model --
# reported as the round-2 wall (partial-burn model or idle-governor mean-work rejection needed). 0.15 is
# the shipped validity bound: mean-work-neutral, smallest CORE cost, engine-side + rev CORE improve.
const CCV_SIGMA_MAX := 0.15
# Mean-work stretch guard (round 2). eps = 0.5*kappa*sigma^2, kappa = -b*W''/W', clamped to [0, cap].
# MEASURED (ccv_stretch_scan + ccv_work_probe): the work-potential surrogate is CONCAVE in burn duration
# (W'' < 0) across the firing envelope, and the solver's own IMEP-vs-burn fit agrees (c2 < 0). Concave W
# means zero-mean scatter LOWERS E[W] (Jensen), so this non-negative guard evaluates to 0 everywhere here
# -- it is INACTIVE in the concave regime, not an active O(sigma^2) compensation. Mean-work neutrality at
# the shipped cap comes from the small validity-bounded scatter near a work extremum (dIMEP -0.54%, ~1 SEM).
# kappa is evaluated per cycle on an ideal-gas work-potential surrogate (Wiebe heat release x isentropic
# work potential 1-(V/V_bdc)^(gamma-1), 12-node Gauss-Legendre), NOT a fitted constant. A concave-aware
# (signed-eps) compensation or removal of this guard is a flagged follow-up; see doc 24 round-2 wall.
const CCV_GAMMA := 1.3 # burned-gas isentropic exponent for the work-potential surrogate
const CCV_STRETCH_MAX := 0.25 # hard bound on the mean stretch (eps), keeps b' inside the factor clamp logic
const CCV_GL_T := [0.9815606342467192, 0.9041172563704749, 0.7699026741943047, 0.5873179542866175, 0.3678314989981802, 0.1252334085114689]
const CCV_GL_W := [0.0471753363865118, 0.1069393259953184, 0.1600783285433462, 0.2031674267230659, 0.2334925365383548, 0.2491470458134028]
var ccv_gain := CCV_GAIN_DEFAULT
var ccv_seed := CCV_SEED_DEFAULT
var _ccv_state := CCV_SEED_DEFAULT
var _ccv_factor := 1.0
var exhaust_z := 0.0 # Pa s/kg, the exhaust pipe's wave impedance c/A at the valve; 0 blows into a fixed pressure
var _burn_scale := 1.0 # this charge's burn length over the wide-open burn length, set at intake closing
var _left_air := 0.0 # share of the gas in the cylinder at exhaust opening that is unburnt air: a misfire leaves it for the next charge
var _left_fuel := 0.0 # the same for unburnt fuel
var _kept_air := 0.0 # kg of unburnt air a misfire left in this charge. Set by _trap, read by _fuel_charge
var _kept_fuel := 0.0 # kg, the same for fuel
var _ccv_sigma := 0.0 # capped dispersion actually used this cycle (0 when gain=0); state slot 152
var _st := PackedFloat64Array()
var _cfg := PackedFloat64Array()
var _icurve := PackedFloat64Array()
var _ecurve := PackedFloat64Array()
var _cfg_dirty := true
var _native_bins := false # the exhaust flow bins live in _st while the native path is in use


func _build_native_config() -> void:
	_cfg = PackedFloat64Array([bore, piston_area, stroke, swept, clearance, recip_kg, rod_ratio, intake_open, intake_close,
		exhaust_open, exhaust_close, intake_lift, exhaust_lift, intake_valve_d, exhaust_valve_d, runner_length, wall_heat_scale,
		valve_cd, float(_intake_profile), float(_exhaust_profile), _intake_open_ramp, _intake_close_ramp, _exhaust_open_ramp,
		_exhaust_close_ramp, _intake_duration_050, _exhaust_duration_050, runner_area, wall_temp_k, port_throat_area, port_loss_k, node_volume, ccv_gain,
		float(runner_cells), intake_seat_d, exhaust_seat_d]) # a library older than these two flows on the head size
	_icurve = _flatten_curve(_intake_lift_curve)
	_ecurve = _flatten_curve(_exhaust_lift_curve)
	_cfg_dirty = false


static func _flatten_curve(curve: Array) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	for pair in curve:
		out.append(float(pair[0]))
		out.append(float(pair[1]))
	return out


# xorshift32 (Marsaglia). Identical sequence in cylinder_kernel.cpp (ccv_next_u32): uint32 overflow there wraps
# mod 2^32 exactly as the & 0xFFFFFFFF mask does here, and the state is carried as an exact double (< 2^32) so
# the GD and native twins stay bit-synchronised. Deterministic and seedable; no dependence on frame timing.
func _ccv_next_u() -> float:
	var x := _ccv_state
	x = (x ^ (x << 13)) & 0xFFFFFFFF
	x = (x ^ (x >> 17)) & 0xFFFFFFFF
	x = (x ^ (x << 5)) & 0xFFFFFFFF
	_ccv_state = x
	return float(x) / 4294967296.0


# Draw this cycle's burn-duration factor at intake closing (the trapped charge is fixed). Twin of the draw in
# cylinder_kernel.cpp fuel_charge. sigma grows with residual fraction and falls with flame speed; the bounded
# Irwin-Hall(4) variate keeps the factor in [CCV_FACTOR_MIN, CCV_FACTOR_MAX]. gain<=0 => factor 1 (no dispersion).
func _ccv_draw() -> void:
	if ccv_gain <= 0.0:
		_ccv_factor = 1.0
		_ccv_sigma = 0.0
		return
	var x_res := clampf(last_residual_fraction, 0.0, 0.6)
	var phi_eq := clampf(1.0 / maxf(last_lambda, 0.2), 0.4, 1.6)
	var sl := flame_speed_m_s(temp, pressure, phi_eq, x_res)
	var sigma := ccv_gain * x_res * (CCV_SL_REF / maxf(sl, 0.05))
	sigma = minf(sigma, CCV_SIGMA_MAX) # validity bound: keep the linearized scatter out of clamp saturation
	_ccv_sigma = sigma
	var xi := (_ccv_next_u() + _ccv_next_u() + _ccv_next_u() + _ccv_next_u() - 2.0) / 0.5773502691896258
	_ccv_factor = clampf(1.0 + sigma * xi, CCV_FACTOR_MIN, CCV_FACTOR_MAX)


# Ideal-gas work-potential surrogate for the mean-work compensation and its ANALYTIC first/second
# derivatives in burn duration b, integrated against the Wiebe PDF with 12-node Gauss-Legendre on [0,1]:
#   W(b)  = int q(x) [1 - r^g] dx,        r = V(spark + b x)/V_bdc, g = gamma - 1
#   W'(b) = int q(x) [-g r^(g-1) (V'/V_bdc) x] dx
#   W''(b)= int q(x) [-g ((g-1) r^(g-2) (V'/V_bdc)^2 + r^(g-1) V''/V_bdc) x^2] dx
# V', V'' are the slider-crank derivatives per DEGREE. Analytic, not finite differences: wp-2*w0+wm
# cancels ~1e-5 out of ~0.5 terms and amplifies the editor-vs-extension libm ULP difference into the
# burn (measured: zx25r parity horizon 103 -> 29 frames). Same nodes/weights/operation order in the
# native twin. Not the solver's energy equation -- only the curvature ratio for the stretch.
func _ccv_work_derivs(b: float, spark: float) -> Vector3:
	var v_bdc := clearance + swept
	var crank_radius := stroke * 0.5
	var rod_length := rod_ratio * crank_radius
	var k := PI / 180.0
	var g := CCV_GAMMA - 1.0
	var w0 := 0.0
	var w1 := 0.0
	var w2 := 0.0
	for i in CCV_GL_T.size():
		var t: float = CCV_GL_T[i]
		var wgt: float = CCV_GL_W[i] * 0.5
		for sgn: float in [-1.0, 1.0]:
			var x := 0.5 * (1.0 + sgn * t)
			var q := WIEBE_A * (WIEBE_M + 1.0) * pow(x, WIEBE_M) * exp(-WIEBE_A * pow(x, WIEBE_M + 1.0))
			var ang := deg_to_rad(spark + b * x)
			var sn := sin(ang)
			var cs := cos(ang)
			var s2 := rod_length * rod_length - crank_radius * crank_radius * sn * sn
			var s := sqrt(s2)
			var r := volume(spark + b * x) / v_bdc
			var rg := pow(r, g)
			var v1 := piston_area * (crank_radius * sn + crank_radius * crank_radius * sn * cs / s) * k
			var v2 := piston_area * (crank_radius * cs + crank_radius * crank_radius * (cs * cs - sn * sn) / s + pow(crank_radius, 4.0) * sn * sn * cs * cs / (s2 * s)) * k * k
			var dr := v1 / v_bdc
			w0 += wgt * q * (1.0 - rg)
			w1 += wgt * q * (-g * rg / r * dr) * x
			w2 += wgt * q * (-g * ((g - 1.0) * rg / (r * r) * dr * dr + rg / r * (v2 / v_bdc))) * x * x
	return Vector3(w0, w1, w2)


# Second-order mean stretch eps so E[W(b*(1+eps)*(1+sigma*xi))] = W(b) + O(sigma^4).
# eps = 0.5*kappa*sigma^2, kappa = -b*W''/W'. Regularized denominator keeps this continuous where the
# work slope crosses zero (optimal phasing); the floor is far above libm ULP noise.
func _ccv_mean_stretch(sigma: float, b: float, spark: float) -> float:
	if sigma <= 0.0:
		return 0.0
	var d := _ccv_work_derivs(b, spark)
	var w1_safe := minf(d.y, -1e-8 * maxf(d.x, 1e-6))
	var kappa := -b * d.z / w1_safe
	return clampf(0.5 * kappa * sigma * sigma, 0.0, CCV_STRETCH_MAX)


# The script state into the kernel's arrays; the tank mass is the caller's. Shared by the one-call path and StepLoop.
func pack_native() -> void:
	if _cfg_dirty:
		_build_native_config()
	if _cfg.size() > 27: # a library built before the wall temperature was packed has a shorter configuration
		_cfg[27] = wall_temp_k
	if _st.size() != STATE_SIZE:
		_st.resize(STATE_SIZE)
	if not _native_bins: # first native call, or back from the GDScript path: the bins move into the state array
		for i in EXHAUST_FLOW_BINS:
			_st[S_BINS + i] = _exhaust_flow_cycle[i] if i < _exhaust_flow_cycle.size() else 0.0
		_native_bins = true
	_st[0] = phi
	_st[1] = mass
	_st[2] = temp
	_st[3] = pressure
	_st[4] = burn_energy_left
	_st[5] = burn_energy
	_st[6] = port_p
	_st[7] = runner_q
	_st[8] = exhaust_temp
	_st[9] = peak_temp
	_st[10] = last_peak_temp
	_st[11] = last_lambda
	_st[12] = 1.0 if _fired else 0.0
	_st[13] = fuel_unburnt_kg
	_st[14] = _port_heat
	_st[15] = backfire_j
	_st[S_UNLIT_KG] = unlit_charge_kg
	_st[S_UNLIT_J] = unlit_heat_j
	_st[16] = _residual_kg
	_st[S_NEW_AIR_KG] = _new_air
	_st[17] = _overlap_out
	_st[18] = _burnt
	_st[19] = wall_loss_j
	_st[20] = _u
	_st[21] = enthalpy_in_j
	_st[22] = enthalpy_out_j
	_st[23] = exhaust_mdot
	_st[24] = exhaust_power
	_st[25] = _cycle_work
	_st[26] = _cycle_deg
	_st[27] = _cycle_peak_p
	_st[28] = _cycle_max_dp
	_st[29] = _cycle_p
	_st[30] = _ca10
	_st[31] = _ca50
	_st[32] = _ca90
	_st[33] = last_imep
	_st[34] = last_peak_pressure
	_st[35] = last_dp_dtheta
	_st[36] = last_ca10
	_st[37] = last_ca50
	_st[38] = last_ca90
	_st[39] = last_burn_10_90
	_st[40] = last_fresh_kg
	_st[41] = last_ivc_temp
	_st[S_IVC_P] = _ivc_p
	_st[S_IVC_V] = _ivc_v
	_st[S_IVC_T] = _ivc_t
	_st[S_RESIDUAL_TEMP] = _residual_temp
	_st[42] = last_residual_fraction
	_st[S_FILM_KG] = film_kg
	_st[S_NODE_P] = node_p
	_st[S_NODE_SUPPLY] = node_supply
	_st[S_NODE_PLATE_AREA] = node_plate_area
	_st[S_NODE_BYPASS_AREA] = node_bypass_area
	_st[S_CCV_STATE] = float(_ccv_state)
	_st[S_CCV_FACTOR] = _ccv_factor
	_st[S_CCV_SIGMA] = _ccv_sigma
	_st[S_BACK_KG] = _back_kg
	_st[S_BACK_TEMP] = _back_temp
	_st[S_BURN_SCALE] = _burn_scale
	_st[S_LEFT_AIR] = _left_air
	_st[S_LEFT_FUEL] = _left_fuel
	_st[S_EXHAUST_Z] = exhaust_z


func unpack_native() -> void:
	phi = _st[0]
	film_kg = _st[S_FILM_KG]
	mass = _st[1]
	temp = _st[2]
	pressure = _st[3]
	burn_energy_left = _st[4]
	burn_energy = _st[5]
	port_p = _st[6]
	runner_q = _st[7]
	exhaust_temp = _st[8]
	peak_temp = _st[9]
	last_peak_temp = _st[10]
	last_lambda = _st[11]
	_fired = _st[12] != 0.0
	fuel_unburnt_kg = _st[13]
	_port_heat = _st[14]
	backfire_j = _st[15]
	unlit_charge_kg = _st[S_UNLIT_KG]
	unlit_heat_j = _st[S_UNLIT_J]
	_residual_kg = _st[16]
	_new_air = _st[S_NEW_AIR_KG]
	_overlap_out = _st[17]
	_burnt = _st[18]
	wall_loss_j = _st[19]
	_u = _st[20]
	enthalpy_in_j = _st[21]
	enthalpy_out_j = _st[22]
	exhaust_mdot = _st[23]
	exhaust_power = _st[24]
	_cycle_work = _st[25]
	_cycle_deg = _st[26]
	_cycle_peak_p = _st[27]
	_cycle_max_dp = _st[28]
	_cycle_p = _st[29]
	_ca10 = _st[30]
	_ca50 = _st[31]
	_ca90 = _st[32]
	last_imep = _st[33]
	last_peak_pressure = _st[34]
	last_dp_dtheta = _st[35]
	last_ca10 = _st[36]
	last_ca50 = _st[37]
	last_ca90 = _st[38]
	last_burn_10_90 = _st[39]
	last_fresh_kg = _st[40]
	last_ivc_temp = _st[41]
	_ivc_p = _st[S_IVC_P]
	_ivc_v = _st[S_IVC_V]
	_ivc_t = _st[S_IVC_T]
	_residual_temp = _st[S_RESIDUAL_TEMP]
	last_residual_fraction = _st[42]
	node_p = _st[S_NODE_P]
	node_plate_mass = _st[S_NODE_PLATE_MASS]
	node_bypass_mass = _st[S_NODE_BYPASS_MASS]
	_ccv_state = int(_st[S_CCV_STATE])
	_ccv_factor = _st[S_CCV_FACTOR]
	_ccv_sigma = _st[S_CCV_SIGMA]
	_back_kg = _st[S_BACK_KG]
	_back_temp = _st[S_BACK_TEMP]
	_burn_scale = _st[S_BURN_SCALE]
	_left_air = _st[S_LEFT_AIR]
	_left_fuel = _st[S_LEFT_FUEL]


func _advance_native(dphi: float, dt: float, pm: float, tm: float, ign_phi: float, firing: bool,
		tank: FuelTank, lambda: float, spark: bool, limiter_cut: bool, p_ex: float, t_ex: float) -> Vector2:
	pack_native()
	_st[S_TANK_MASS] = tank.mass_kg
	_st = CylinderKernel.advance(_st, _cfg, _icurve, _ecurve, dphi, dt, pm, tm, ign_phi, firing, tank.afr, tank.lhv, lambda,
		spark, limiter_cut, p_ex, t_ex, flow_step_deg)
	unpack_native()
	tank.mass_kg = _st[S_TANK_MASS]
	return Vector2(_st[S_OUT_TORQUE], _st[S_OUT_DRAWN])


func can_run_native() -> bool:
	return native_available and use_native and intake_wave == null and _native_has_ramps and (runner_area == RUNNER_AREA or _native_config_size >= 27) and (wall_temp_k == WALL_TEMP or _native_config_size >= 28) and ((port_throat_area == INTAKE_PORT_AREA and port_loss_k == RUNNER_LOSS) or _native_config_size >= 30) and (node_volume <= 0.0 or (_native_config_size >= 31 and _native_state_size >= 150)) and (ccv_gain <= 0.0 or (_native_config_size >= 32 and _native_state_size >= 153))


func advance(dphi: float, dt: float, pm: float, tm: float, ign_phi: float, firing: bool,
		tank: FuelTank, lambda: float, spark: bool = true, limiter_cut: bool = false,
		p_ex: float = P0, t_ex: float = T0) -> Vector2:
	# Older app libraries ignore the appended runner area. Use the matching script
	# solver for non-legacy runners until that platform's native library is rebuilt.
	if can_run_native():
		return _advance_native(dphi, dt, pm, tm, ign_phi, firing, tank, lambda, spark, limiter_cut, p_ex, t_ex)
	if _native_bins: # back from the native path: take the bins out of the state array
		for i in EXHAUST_FLOW_BINS:
			_exhaust_flow_cycle[i] = _st[S_BINS + i]
		_native_bins = false
	return _advance_gd(dphi, dt, pm, tm, ign_phi, firing, tank, lambda, spark, limiter_cut, p_ex, t_ex)


# Effective flow area of a pair of valves over their seat area, at this lift and seat diameter. Held at the last measured point above it.
static func flow_coefficient(lift: float, d: float) -> float:
	var x := clampf(lift / maxf(d, 1e-6) / VALVE_FLOW_STEP, 0.0, float(VALVE_FLOW.size() - 1))
	var i := mini(int(x), VALVE_FLOW.size() - 2)
	return lerpf(VALVE_FLOW[i], VALVE_FLOW[i + 1], x - i)


# Woschni (1967) gas-side heat transfer coefficient, W/(m²·K), from this step's state (Heywood, SI form).
# Gas speed w = C1 Sp + C2 (Vd Tr)/(pr Vr) (p - p0): Sp mean piston speed; p0 motored pressure, isentropic from intake closing.
# Pressure ratios are dimensionless, so Pa can be used directly in the C2 term.
func woschni_h(w_rad: float, p_pa: float, t: float, v: float, burning: bool, gas_exchange: bool) -> float:
	var sp := stroke * w_rad / PI # mean piston speed, m/s
	var gas_speed := (WOSCHNI_C1_GAS if gas_exchange else WOSCHNI_C1) * sp
	if burning and not gas_exchange and _ivc_v > 0.0:
		var p0 := _ivc_p * pow(_ivc_v / v, G) # motored pressure, Pa
		gas_speed += WOSCHNI_C2 * swept * _ivc_t / (_ivc_p * _ivc_v) * (p_pa - p0)
	return WOSCHNI_H * pow(bore, -0.2) * pow(p_pa / 1000.0, 0.8) * pow(t, -0.55) * pow(maxf(gas_speed, 1.0), 0.8)


# Advances the cylinder by dphi degrees, taking dt seconds. pm and tm: manifold pressure and temperature.
# ign_phi: spark phase. firing: the engine is running. tank: fuel is drawn when the intake valve closes.
# limiter_cut: true when the rev limiter has cut spark for this cycle - if true, fuel is cut to prevent unburnt mixture.
# Returns Vector2(average gas torque over dphi in N·m, mass drawn from the manifold in kg).
func _advance_gd(dphi: float, dt: float, pm: float, tm: float, ign_phi: float, firing: bool,
		tank: FuelTank, lambda: float, spark: bool = true, limiter_cut: bool = false,
		p_ex: float = P0, t_ex: float = T0) -> Vector2:
	var steps := _flow_steps(dphi, dt, pm, tm, p_ex, t_ex)
	var sd := dphi / steps
	var sdt := dt / steps
	var work := 0.0
	var theta := 0.0
	var drawn := 0.0
	node_plate_mass = 0.0 # out-accumulators reset each advance (the lead books them against the intake)
	node_bypass_mass = 0.0
	var w := deg_to_rad(dphi) / dt if dt > 0.0 else 0.0 # crank speed, rad/s
	var crank_r := stroke * 0.5
	var burn_nom := burn_duration_deg(w * 60.0 / TAU) * _burn_scale
	var burn_deg := burn_nom * _ccv_factor
	if _ccv_sigma > 0.0:
		# Mean-work-neutral scatter: stretch the mean burn by the second-order compensation, then
		# re-clamp the total factor so the boundedness contract holds for the final burn duration.
		burn_deg = burn_nom * clampf(_ccv_factor * (1.0 + _ccv_mean_stretch(_ccv_sigma, burn_nom, ign_phi)), CCV_FACTOR_MIN, CCV_FACTOR_MAX)
	# The flame has from the spark to exhaust opening. What it has not reached by then leaves unburnt.
	var flame_deg := minf(burn_deg, fposmod(exhaust_open - ign_phi, 720.0))
	var previous_volume := volume(phi)
	var ex_mass := 0.0
	var ex_energy := 0.0
	var wave := intake_wave
	if wave == null and runner_cells > 0:
		if _runner == null:
			_runner = IntakeRunnerGas.new(runner_length, runner_area, runner_length / runner_cells)
		wave = _runner
	# an individual throttle: the runner draws from the body's own volume, which the plate and bypass fill, one pipe step at a time
	var feed := Callable()
	if wave != null and node_volume > 0.0:
		feed = func(h: float, m_runner: float) -> float:
			var pn := node_p
			var fp0 := _node_flow(node_plate_area, node_supply, pn, tm)
			var fb0 := _node_flow(node_bypass_area, node_supply, pn, tm)
			var sp := (_node_flow(node_plate_area, node_supply, pn + NODE_FLOW_PROBE_PA, tm) - fp0) / NODE_FLOW_PROBE_PA
			var sb := (_node_flow(node_bypass_area, node_supply, pn + NODE_FLOW_PROBE_PA, tm) - fb0) / NODE_FLOW_PROBE_PA
			var cn := R * tm / node_volume * h
			node_p = (pn + cn * (fp0 + fb0 - (sp + sb) * pn - m_runner)) / (1.0 - cn * (sp + sb))
			node_plate_mass += (fp0 + sp * (node_p - pn)) * h
			node_bypass_mass += (fb0 + sb * (node_p - pn)) * h
			return node_p
	for i in steps:
		var p0 := phi
		var p1 := phi + sd
		var next_volume := volume(p1)
		var dv := next_volume - previous_volume
		if _crossed(p0, p1, intake_open):
			_close_cycle()
			last_peak_temp = peak_temp # the cycle just ended: its hottest gas
			peak_temp = temp
			_burnt = 0.0 # a new cycle starts with fresh air

		# runner and port, solved together for their new values: the air column and the port form a resonator (about 400 Hz on this
		# engine) that an explicit step drives unstable at the finer steps. The implicit solve is stable at any step length.
		var v_run := runner_q / (runner_area * 1.2)
		var drag := 0.5 * port_loss_k * 1.2 * v_run * absf(v_run) # lagged from the last step
		var intake_lift_now := _lift(p0, intake_open, intake_close, intake_lift,
			_intake_profile, _intake_lift_curve, _intake_flat_frac,
			_intake_open_ramp, _intake_close_ramp, _intake_duration_050)
		var a_in := 0.5 * PI * intake_seat_d * intake_seat_d * valve_cd * flow_coefficient(intake_lift_now, intake_seat_d) / (CD_VALVE * CD_VALVE)
		var m_in := 0.0
		var runner_in := 0.0 # kg the runner took in at its open end this step
		if wave != null:
			var before := wave.bellmouth_kg
			m_in = wave.advance(sdt, node_p if feed.is_valid() else pm, tm, func(pp: float, tt: float, rise: float) -> float: return mass_flow(a_in, pp, tt, pressure + rise, temp), temp, feed, previous_volume)
			runner_in = wave.bellmouth_kg - before
		else:
			m_in = mass_flow(a_in, port_p, _back_temp if _back_kg > 0.0 else tm, pressure, temp) * sdt
		var exhaust_lift_now := _lift(p0, exhaust_open, exhaust_close, exhaust_lift,
				_exhaust_profile, _exhaust_lift_curve, _exhaust_flat_frac,
				_exhaust_open_ramp, _exhaust_close_ramp, _exhaust_duration_050)
		# overlap: gas leaving the cylinder through the intake is burnt gas from this cycle, and the intake stroke draws it back in
		# The port's pressure follows the space its gas takes, p V = sum of m R T. Exhaust pushed in is hot, so a kilogram of it fills
		# the port as several kilograms of intake air would, and gives that space back when it leaves. m_port is m_in in kg of intake air.
		var m_port := m_in + minf(maxf(m_in, 0.0), _back_kg) * (_back_temp / tm - 1.0)
		if m_in < 0.0 and exhaust_lift_now > 0.0:
			m_port = m_in * temp / tm
			_overlap_out -= m_in
			_back_temp = (_back_temp * _back_kg - temp * m_in) / (_back_kg - m_in)
			_back_kg -= m_in
		if wave != null:
			port_p = wave.valve_pressure()
			runner_q = wave.inflow_kg_s
		else:
			var air_a := runner_area / runner_length * sdt
			var port_c := R * tm / (runner_area * runner_length) # the runner's own gas volume A*L: resonance f = a/(2 pi L); valve pocket not included
			var k := port_c * air_a * sdt
			# The runner+port solve is linear in the upstream boundary pressure pb: q' = Q0 + Qp*pb. Shared manifold:
			# pb = pm (bit-identical to before). ITB node: pb is the node's NEW pressure, solved implicitly with the
			# node filling-emptying equation so the node conserves mass at any throttle (t_ca171b48). Denominator
			# 1 - Cn*S_in + Cn*Qp > 1 (S_in<=0, Qp>0): unconditionally stable, no pressure floor. Mirrors cylinder_kernel.cpp.
			# Inflow linearization f(pn_new) = fp0 + S_in*(pn_new - pn): the numerator carries -S_in*pn (t_a23d6af3),
			# else the fixed point demands fp = Q + |S_in|*pn - a spurious source that choked WOT to ~0.75 supply.
			var pb := pm
			if node_volume > 0.0:
				var m_in_rate := m_port / sdt if sdt > 0.0 else 0.0
				var Q0 := (runner_q - air_a * (port_p + drag) + k * m_in_rate) / (1.0 + k)
				var Qp := air_a / (1.0 + k)
				var pn := node_p
				var fp0 := _node_flow(node_plate_area, node_supply, pn, tm)
				var fb0 := _node_flow(node_bypass_area, node_supply, pn, tm)
				var fp1 := _node_flow(node_plate_area, node_supply, pn + NODE_FLOW_PROBE_PA, tm)
				var fb1 := _node_flow(node_bypass_area, node_supply, pn + NODE_FLOW_PROBE_PA, tm)
				var sp := (fp1 - fp0) / NODE_FLOW_PROBE_PA
				var sb := (fb1 - fb0) / NODE_FLOW_PROBE_PA
				var S_in := sp + sb
				var Cn := R * tm / node_volume * sdt
				var pn_new := (pn + Cn * (fp0 + fb0 - S_in * pn - Q0)) / (1.0 - Cn * S_in + Cn * Qp)
				var d := pn_new - pn
				node_plate_mass += (fp0 + sp * d) * sdt
				node_bypass_mass += (fb0 + sb * d) * sdt
				node_p = pn_new
				pb = pn_new
			var dp := (port_c * sdt * runner_q + k * (pb - port_p - drag) - port_c * m_port) / (1.0 + k)
			runner_q += air_a * (pb - port_p - drag - dp)
			port_p = clampf(port_p + dp, 1000.0, 3.0 * P0)
		var m_out := piped_flow(0.5 * PI * exhaust_seat_d * exhaust_seat_d * valve_cd * flow_coefficient(exhaust_lift_now, exhaust_seat_d) / (CD_VALVE * CD_VALVE), pressure, temp, p_ex, t_ex, exhaust_z) * sdt
		if sdt > 0.0 and is_finite(p0) and is_finite(p1):
			# Boundedness (t_70e61aba), twin of cylinder_kernel.cpp: a window covering >= 720 deg writes every
			# bin the same flow, so a single fill is the EXACT final state of the walk (>= BINS+1 consecutive
			# indices cover every residue mod BINS), O(BINS) instead of O(span). Span checked in double before
			# any int cast (inf/NaN/overflow safe); cap = bank cell count. Normal sub-cycle windows take the
			# unchanged loop. Absurd accumulated phase is reduced mod 720 first: reducing p by 720 deg shifts
			# floor(p*BINS/720) by exactly BINS (a whole bank), so the posmod bin index is unchanged. The index
			# is computed as p*BINS/720 in the ORIGINAL order -> bit-identical to the pre-cap walk in range.
			var pp0 := p0
			var pp1 := p1
			if absf(pp0) > 7.0e18 or absf(pp1) > 7.0e18:
				pp0 = fposmod(pp0, 720.0)
				pp1 = pp0 + (p1 - p0)
			var fb := pp0 * EXHAUST_FLOW_BINS / 720.0
			var lb := pp1 * EXHAUST_FLOW_BINS / 720.0
			var flow := m_out / sdt
			if lb - fb >= EXHAUST_FLOW_BINS:
				_exhaust_flow_cycle.fill(flow)
			else:
				var first_bin := floori(fb)
				var last_bin := floori(lb)
				for bin_index in range(first_bin, last_bin + 1):
					_exhaust_flow_cycle[posmod(bin_index, EXHAUST_FLOW_BINS)] = flow

		# exhaust valve closes: what is left in the cylinder is burnt gas from the last cycle, not fresh air
		if _crossed(p0, p1, exhaust_open):
			_new_air = 0.0 # here, not at intake opening: without overlap the exhaust closes first, on the old charge
			var unburnt := _quench(tank)
			_left_air = last_fresh_kg * unburnt / maxf(mass, 1.0e-12)
			_left_fuel = fuel_unburnt_kg / maxf(mass, 1.0e-12)
			var share := unburnt if unburnt > 0.0 else 1.0 # of the charge that leaves as it came in
			var air_out := last_fresh_kg * share
			# unlit fuel leaving into hot exhaust catches and pops
			if fuel_unburnt_kg > 0.0:
				# Only what the charge's air can burn pops: a rich charge passes down the pipe as hydrocarbons. Without
				# this every hot, rich overrun popped on a metronome.
				var burnable := minf(fuel_unburnt_kg, air_out / tank.afr)
				# Gas-state ignition (t_a3336eab G4): the unlit charge lights where it meets the previous cycle's hot
				# blowdown in the port, NOT off the port wall. The ignition site is the flammability-boundary pocket —
				# charge fraction 0.5 (ExhaustGas.FLAMMABLE_CHARGE_FRACTION; NFPA 69 limiting-oxygen reasoning), the
				# most-flammable mix that still carries oxygen — whose mass-weighted GAS temperature is
				# 0.5*(charge temp + hot port gas temp). The charge leaves at the cylinder's EVO gas temp (temp); the
				# port holds the last fired blowdown at exhaust_temp (held through cut). Mirrors the 1D solver's
				# gas-temp gate (ExhaustGas.IGNITION_K); replaces the legacy wall-temp placeholder, which watched a
				# heavily-cooled wall (738-835 K) that never reached the gate even with a flammable charge present.
				var t_mix := 0.5 * (temp + exhaust_temp)
				# The last wisps of a nearly finished burn are too thin in burnt gas to light.
				if t_mix >= AUTO_IGNITE_K and burnable > 0.0 and share >= ExhaustGas.FLAMMABLE_CHARGE_FRACTION:
					backfire_j += burnable * tank.lhv * BACKFIRE_BURN # afterburning pulse
				# the charge itself goes into the pipe, for the exhaust solver to carry and burn (the energy above is the older rule, used without a pipe solver)
				unlit_charge_kg += fuel_unburnt_kg + air_out
				unlit_heat_j += burnable * tank.lhv * COMBUSTION_EFFICIENCY
				fuel_unburnt_kg = 0.0
		if _fired and _crossed(p0, p1, exhaust_open):
			exhaust_temp = temp # the exhaust temperature sensor reads burnt gas as the exhaust valve opens, held through a limiter cut
		if _crossed(p0, p1, exhaust_close):
			_residual_kg = mass - _new_air
			# the gas left at exhaust closing is burnt products, not air, and it is hot: carry its temperature
			_residual_temp = temp
			_overlap_out = _back_kg # what came back before now is inside _residual_kg already

		# intake valve closes: the fresh air that came in sets how much fuel is injected and burned
		if _crossed(p0, p1, intake_close):
			_ivc_p = pressure
			_ivc_v = next_volume
			_ivc_t = temp
			_fired = false
			burn_energy = 0.0
			burn_energy_left = 0.0
			fuel_unburnt_kg = 0.0
			_trap(pm)
			if firing:
				_fuel_charge(tank, lambda, spark, limiter_cut)

		# combustion heat, released over the burn duration starting at the spark
		var dq := 0.0
		if spark and burn_energy_left > 0.0 and _in_window(p0, ign_phi, flame_deg):
			var rel := fmod(p0 - ign_phi + 720.0, 720.0)
			dq = minf(burn_energy_left, burn_energy * (_wiebe(rel + sd, burn_deg) - _wiebe(rel, burn_deg)))
			burn_energy_left -= dq
			_burnt = 1.0 - burn_energy_left / burn_energy
		elif not spark and burn_energy_left > 0.0 and _in_window(p0, ign_phi, flame_deg):
			# the spark was cut after this charge got its fuel: the fuel never burns, and it leaves unlit into the exhaust, where it pops
			fuel_unburnt_kg += burn_energy_left / (tank.lhv * COMBUSTION_EFFICIENCY)
			burn_energy_left = 0.0

		# heat lost to the walls: head plus piston crown plus the liner exposed by the piston
		var liner := (next_volume - clearance) / piston_area
		var wall_area := 2.0 * piston_area + PI * bore * maxf(liner, 0.0)
		var gas_exchange := _in_window(p0, intake_open, intake_close - intake_open) or _in_window(p0, exhaust_open, exhaust_close - exhaust_open)
		var h_wall := woschni_h(w, pressure, temp, next_volume, _burnt > 0.0, gas_exchange)
		var q_loss := h_wall * wall_area * (temp - wall_temp_k) * sdt * wall_heat_scale
		wall_loss_j += q_loss # running total, for the combustion checks

		# First law for the gas in the cylinder. The specific heats are functions of temperature and of how much of the
		# charge has burned (GasProperties), and u is the INTEGRAL of cv: a charge at 2,000 K holds more energy than
		# cv·T with air's cold cv says, which is what the constant-cv version was missing.
		var h_in := GasProperties.h(_burnt, tm if m_in >= 0.0 else temp) * m_in
		if wave != null:
			# the runner carries its own temperature, the hot gas pushed back into it included: take what left the pipe at what it left with
			var in_kg := wave.taken_in_kg
			var t_in := wave.taken_in_kg_k / in_kg if in_kg > 0.0 else tm
			h_in = GasProperties.h(_burnt, t_in) * in_kg + GasProperties.h(_burnt, temp) * (m_in - in_kg)
			_back_kg -= clampf(m_in, 0.0, _back_kg)
		elif m_in > 0.0 and _back_kg > 0.0: # last out, first back in
			var returned := minf(m_in, _back_kg)
			h_in += (GasProperties.h(_burnt, _back_temp) - GasProperties.h(_burnt, tm)) * returned
			_back_kg -= returned
			_new_air -= returned # burnt gas coming back, not air
		enthalpy_in_j += h_in # running totals, for the energy balance check
		var h_ex := GasProperties.h(_burnt, temp if m_out >= 0.0 else t_ex) * m_out
		enthalpy_out_j += h_ex
		ex_mass += m_out
		ex_energy += h_ex
		var old_pressure := pressure
		# Use the same trapezoidal P*dV work in the energy equation and shaft
		# output. Solve the ideal-gas endpoint pressure implicitly.
		var source_energy := _u + dq + h_in - h_ex - q_loss
		var new_mass := maxf(mass + m_in - m_out, 1e-12)
		# The endpoint temperature is the root of the first law itself, not of a linearisation of it:
		#     m·u(T) - source + ½·(p_old + m·R·T/V)·dV = 0
		# which is exact for any u(T), with the same trapezoidal p·dV the torque output uses. (A step with cv held
		# constant, the shape the model had before u became temperature-dependent, leaves a fraction of a joule behind on
		# every step - that is what the closed-cylinder balance measures, and it closed to 1e-4 J before this.)
		var half_dv_r := 0.5 * R * dv / next_volume
		var t_new := temp
		for _i in 4:
			var f := new_mass * GasProperties.u(_burnt, t_new) - source_energy + 0.5 * old_pressure * dv + new_mass * half_dv_r * t_new
			var slope := new_mass * GasProperties.cv(_burnt, t_new) + new_mass * half_dv_r
			t_new = clampf(t_new - f / maxf(slope, 1e-6), 200.0, 4000.0)
		# what leaves takes the cylinder's own mix with it (perfect mixing)
		_new_air = clampf(_new_air + maxf(m_in, 0.0) - _new_air / maxf(mass, 1.0e-12) * (maxf(m_out, 0.0) + maxf(-m_in, 0.0)), 0.0, new_mass)
		mass = new_mass
		temp = t_new
		_u = mass * GasProperties.u(_burnt, temp)
		peak_temp = maxf(peak_temp, temp) # the hottest gas this cycle: the chamber temperature sensor
		# The port/header wall is heated only while exhaust gas flows past it, so it equilibrates to THAT gas - the blowdown
		# is the hottest thing it sees - and not to the mean chamber temperature. A pop does not spend this heat: the metal
		# stays hot, which is why a real bike crackles all the way down an overrun instead of popping once.
		if exhaust_lift_now > 0.0:
			_port_heat += (temp - _port_heat) * minf(sdt / PORT_THERMAL_TAU, 1.0)

		pressure = clampf(mass * R * temp / next_volume, 1000.0, 1.0e7)
		if sd > 0.0 and _cycle_deg > 0.0:
			_cycle_max_dp = maxf(_cycle_max_dp, (pressure - _cycle_p) / sd)
		_cycle_p = pressure
		_cycle_peak_p = maxf(_cycle_peak_p, pressure)
		var boundary_work := 0.5 * (old_pressure + pressure) * dv
		_cycle_work += boundary_work
		_cycle_deg += sd
		if _ca10 < 0.0 and _burnt >= 0.1:
			_ca10 = p1
		if _ca50 < 0.0 and _burnt >= 0.5:
			_ca50 = p1
		if _ca90 < 0.0 and _burnt >= 0.9:
			_ca90 = p1

		var dtheta := sd * PI / 180.0
		work += boundary_work - P0 * dv
		# inertia of the moving piston and rod: a = r·ω²·(cos φ + cos 2φ / λ), torque = -m·a·r·sin φ
		var phi_r := deg_to_rad(p0)
		var accel_term := cos(phi_r) + cos(2.0 * phi_r) / rod_ratio
		work += -recip_kg * crank_r * crank_r * w * w * accel_term * sin(phi_r) * dtheta
		theta += dtheta
		drawn += runner_in if wave != null else runner_q * sdt
		phi = p1
		previous_volume = next_volume
	exhaust_mdot = ex_mass / dt if dt > 0.0 else 0.0
	exhaust_power = ex_energy / dt if dt > 0.0 else 0.0
	return Vector2(work / theta if theta > 0.0 else 0.0, drawn)


# exhaust_power on the pipe solver's enthalpy scale, W: what ExhaustGas.apply_valve expects.
func pipe_power() -> float:
	return exhaust_power + exhaust_mdot * PIPE_ENTHALPY_ZERO


# The flow bank stores the last valve substep in every bin it crosses.
# Recover a linear slope from that endpoint and the whole-step mean.
# The means of the two halves are mdot +/- this offset. Their sum always
# transports the original mass, even as a valve opens or closes.
func exhaust_half_step_delta(dphi: float) -> float:
	if exhaust_mdot == 0.0 or dphi <= 0.0 or not is_finite(dphi) or not is_finite(phi):
		return 0.0
	var max_deg := minf(flow_step_deg, LARGE_RUNNER_STEP_DEG) if runner_area > RUNNER_AREA else flow_step_deg
	if max_deg <= 0.0:
		return 0.0
	var n := ceili(minf(absf(dphi) / max_deg, float(EXHAUST_FLOW_BINS)))
	if n <= 1:
		return 0.0
	var phase := fposmod(phi, 720.0) if absf(phi) > 7.0e18 else phi
	var bin_index := posmod(floori(phase * EXHAUST_FLOW_BINS / 720.0), EXHAUST_FLOW_BINS)
	var last := _st[S_BINS + bin_index] if _native_bins else _exhaust_flow_cycle[bin_index]
	var offset := (last - exhaust_mdot) * 0.5 * n / (n - 1.0)
	# Do not extrapolate a flow reversal from a single opening edge.
	return clampf(offset, -absf(exhaust_mdot), absf(exhaust_mdot))


func exhaust_flow_at(phase_deg: float) -> float:
	if _exhaust_flow_cycle.is_empty():
		return 0.0
	var position := fposmod(phase_deg, 720.0) * EXHAUST_FLOW_BINS / 720.0
	var index := floori(position)
	if _native_bins:
		return lerpf(_st[S_BINS + index], _st[S_BINS + (index + 1) % EXHAUST_FLOW_BINS], position - index)
	return lerpf(_exhaust_flow_cycle[index], _exhaust_flow_cycle[(index + 1) % EXHAUST_FLOW_BINS], position - index)


# The share of the charge's fuel the flame never reached, as the exhaust valve opens. Its fuel moves to fuel_unburnt_kg.
func _quench(tank: FuelTank) -> float:
	if burn_energy <= 0.0:
		return 1.0 # nothing was lit
	if _burnt >= WIEBE_END:
		return 0.0 # the flame got through the whole charge
	fuel_unburnt_kg += burn_energy_left / (tank.lhv * COMBUSTION_EFFICIENCY)
	burn_energy_left = 0.0
	return 1.0 - _burnt


# Splits the gas trapped at intake closing into air and burnt gas. Air and fuel a misfire left behind are not burnt gas: they
# join this charge as _kept_air and _kept_fuel.
func _trap(pm: float) -> void:
	# In vacuum the overlap push sits in the port and the intake stroke draws that gas back in, so it is
	# not air. Wide open, the runner is flushing fresh air and this trapped mass is the air the power figures use.
	var came_back := 0.0
	if pm < P0 * OVERLAP_RETURN_BELOW:
		came_back = minf(maxf(_overlap_out - _back_kg, 0.0), maxf(mass - _residual_kg, 0.0))
	_overlap_out = 0.0
	var old := minf(_residual_kg + came_back, mass)
	_kept_air = old * _left_air
	_kept_fuel = old * _left_fuel
	last_fresh_kg = mass - old + _kept_air
	last_ivc_temp = temp
	last_residual_fraction = (old - _kept_air - _kept_fuel) / maxf(mass, 1.0e-12)


func _fuel_charge(tank: FuelTank, lambda: float, spark: bool, limiter_cut: bool = false) -> void:
	last_lambda = 1.0 # neutral when cycle is cut or not fired
	var fresh := last_fresh_kg # the burnt gas left from the last cycle, including what overlap pushed into the port, takes no fuel
	var lit := spark
	# A fuel cut (deceleration / limiter) stops the INJECTOR, not the port-wall film. Film evaporation is driven
	# by the port conditions (the Aquino x-tau model), not by the injector pulse, so the film keeps boiling into
	# the charge through the cut. With the throttle shut there is little fresh air, so that fuel runs far too rich
	# to light and leaves unlit — the hydrocarbon charge that pops in the hot exhaust on an overrun. Freezing the
	# film on the cut (the old early-return) left the port dry and made a closed-throttle lift-off silent.
	var sprayed := 0.0
	if not limiter_cut and lambda < MISFIRE_LAMBDA:
		var wanted := (fresh - _kept_air) / (tank.afr * lambda) # the ECU meters the air that came in, not what a misfire left
		sprayed = minf(wanted, tank.mass_kg)
		tank.mass_kg -= sprayed
	# port injection: a share of the spray lands on the port wall, and that film evaporates back into the charge over a few cycles
	var evap := film_kg / FILM_EVAP_CYCLES
	film_kg += FILM_DEPOSIT * sprayed - evap
	var supplied := (1.0 - FILM_DEPOSIT) * sprayed + evap
	var fuel := supplied + _kept_fuel
	if fuel <= 0.0:
		return # cut with a dry port: nothing to burn or carry, charge stays as it was
	mass += supplied # the fuel joins the charge, so the gas carries the mass it releases energy from
	_u += supplied * GasProperties.u(_burnt, temp) # at the gas temperature, so the mix stays at the same temperature
	if not lit:
		fuel_unburnt_kg = fuel # injected but not lit: it stays unburnt and leaves with the exhaust
		return
	last_lambda = fresh / (tank.afr * fuel) # the air-fuel ratio actually burned, relative to stoichiometric: what the O2 sensor sees
	# only the fuel the air can burn releases energy: in a rich mixture the excess passes through unburnt and cools the exhaust
	var burnable := minf(fuel, fresh / tank.afr)
	if not limiter_cut:
		_burn_scale = burn_scale(temp, pressure, clampf(1.0 / maxf(last_lambda, 0.2), 0.4, 1.6), last_residual_fraction)
		if not is_finite(_burn_scale): # too diluted or too lean for a flame to travel: a misfire
			fuel_unburnt_kg = fuel
			_burn_scale = 1.0 # a fuel-cut cycle keeps the last length, and must not find an endless one
			return
	# Too rich to light: the air cannot burn all the fuel that is in the charge, and the rest leaves unburnt. This is what a
	# wet manifold passes into the pipe on a closed-throttle overrun, and it is what lights the pipe on the way down.
	if last_lambda < RICH_MISFIRE_LAMBDA:
		fuel_unburnt_kg = fuel - burnable
	burn_energy = burnable * tank.lhv * COMBUSTION_EFFICIENCY
	burn_energy_left = burn_energy
	# A fuel-cut cycle burning a trace of film is not a firing event: the exhaust-temp sensor reads the bulk hot gas and is
	# held through the cut (see the EVO update). Registering the trace burn as _fired would snap exhaust_temp to the cool
	# pumped-gas temperature and step the temperature-scaled exhaust note into a transient. The trace energy still releases
	# (Wiebe above), so the speed trace stays smooth; only the firing flag / exhaust-temp hold is preserved.
	_fired = not limiter_cut
	if _fired:
		_ccv_draw() # per-cycle burn-duration dispersion (t_ad4aa02f); twin draw in cylinder_kernel.cpp fuel_charge


# Crank degrees from spark to the end of the burn at this speed. Shared with the spark timing in EngineAir.
static func burn_duration_deg(rpm: float) -> float:
	return BURN_DEG_BASE + BURN_DEG_PER_RPM * rpm


# Fraction of the charge burnt at this many degrees after the spark.
static func _wiebe(rel: float, burn_deg: float) -> float:
	return 1.0 - exp(-WIEBE_A * pow(clampf(rel / burn_deg, 0.0, 1.0), WIEBE_M + 1.0))


# Laminar flame speed from Metghalchi and Keck (1982), m/s:
#   S_u = S_u0 * (T/T0)^alpha * (p/p0)^beta * (1 - 2.1 f)
#   alpha = 2.18 - 0.8 (phi - 1)      beta = -0.16 + 0.22 (phi - 1)
#   S_u0  = B_m + B_2 (phi - phi_m)^2
# f is the diluent MASS FRACTION (burnt products mixed into the charge), not the residual fraction of the trapped
# charge, which is a different quantity. Isooctane coefficients as read in the paper's own text (see
# docs/engine_physics/14_what_is_still_unverified.md): B_m = 26.32 cm/s, B_2 = -84.72 cm/s, phi_m = 1.13, T0 = 298 K,
# p0 = 1 atm.
# Diluent is clamped below 1/2.1: the fit is only defined while (1 - 2.1 f) is positive, and a charge that heavily
# diluted burns slowly rather than backwards.
# It stretches the burn through burn_scale and sets the cycle-to-cycle scatter. Tests: flame_speed_test.gd, slow_burn_test.gd.
const FLAME_T0 := 298.0 # K
const FLAME_P0 := 101325.0 # Pa
const FLAME_PHI_M := 1.13 # phi of peak speed, isooctane
const FLAME_S0 := 0.2632 # m/s, B_m = 26.32 cm/s
const FLAME_B2 := -0.8472 # m/s, B_2 = -84.72 cm/s
const FLAME_DILUENT := 2.1 # the (1 - 2.1 f) factor
const FLAME_DILUENT_MAX := 0.475 # just under 1 / FLAME_DILUENT, where the fitted speed reaches zero


static func flame_speed_m_s(t_k: float, p_pa: float, equivalence_ratio: float, diluent: float = 0.0) -> float:
	var su0 := FLAME_S0 + FLAME_B2 * pow(equivalence_ratio - FLAME_PHI_M, 2.0)
	var alpha := 2.18 - 0.8 * (equivalence_ratio - 1.0)
	var beta := -0.16 + 0.22 * (equivalence_ratio - 1.0)
	var dil := 1.0 - FLAME_DILUENT * clampf(diluent, 0.0, FLAME_DILUENT_MAX)
	return su0 * pow(maxf(t_k, 200.0) / FLAME_T0, alpha) * pow(maxf(p_pa, 1.0) / FLAME_P0, beta) * dil


# How much longer a charge burns than a wide-open one. Both burn intervals of Hires, Tabaczynski and Novak (SAE 780232) scale
# as (piston speed x kinematic viscosity)^(1/3) x (chamber height / S_L)^(2/3). burn_duration_deg carries the speed, and one
# engine keeps its height, so what is left is the charge: viscosity goes as T^1.7 / p. The state at intake closing stands in
# for the state at the spark: compression multiplies T and p by the same factors in both charges, so the ratio is the same.
# The reference is the wide-open charge burn_duration_deg describes.
# shortcut: the flame-speed fit was measured to 20 % dilution; past that this extrapolates, and at FLAME_DILUENT_MAX the burn
# runs past exhaust opening. That stands in for a partial burn; use a real quench model if misfire itself matters.
const BURN_REF_T := 350.0 # K, wide-open charge at intake closing, ESTIMATE
const BURN_REF_P := 115000.0 # Pa, the same charge, ESTIMATE
const BURN_REF_RESIDUAL := 0.04 # the same charge, ESTIMATE


static func burn_scale(t_k: float, p_pa: float, equivalence_ratio: float, residual: float) -> float:
	var speed := flame_speed_m_s(t_k, p_pa, equivalence_ratio, residual)
	if residual > FLAME_DILUENT_MAX or speed <= 0.0:
		return INF # the flame speed has fallen to zero: nothing burns
	var flame := flame_speed_m_s(BURN_REF_T, BURN_REF_P, equivalence_ratio, BURN_REF_RESIDUAL) / speed
	var viscosity := pow(maxf(t_k, 200.0) / BURN_REF_T, 1.7) * BURN_REF_P / maxf(p_pa, 1.0)
	return pow(flame, 2.0 / 3.0) * pow(viscosity, 1.0 / 3.0)


# Stores the closed cycle. A short first pass, before the crank has been round once, is discarded.
func _close_cycle() -> void:
	if _cycle_deg >= 400.0 and swept > 0.0:
		last_imep = _cycle_work / swept
		last_peak_pressure = _cycle_peak_p
		last_dp_dtheta = _cycle_max_dp
		last_ca10 = fposmod(_ca10, 720.0) if _ca10 >= 0.0 else -1.0
		last_ca50 = fposmod(_ca50, 720.0) if _ca50 >= 0.0 else -1.0
		last_ca90 = fposmod(_ca90, 720.0) if _ca90 >= 0.0 else -1.0
		last_burn_10_90 = _ca90 - _ca10 if _ca10 >= 0.0 and _ca90 >= _ca10 else 0.0
	_cycle_work = 0.0
	_cycle_deg = 0.0
	_cycle_peak_p = 0.0
	_cycle_max_dp = 0.0
	_ca10 = -1.0
	_ca50 = -1.0
	_ca90 = -1.0


static func _crossed(a: float, b: float, at: float) -> bool:
	return floor((b - at) / 720.0) > floor((a - at) / 720.0)


static func _in_window(p: float, start: float, length: float) -> bool:
	var rel := fmod(p - start + 720.0, 720.0)
	return rel < length
