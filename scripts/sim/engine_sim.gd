class_name EngineSim
extends RefCounted

const ThermalBalance = preload("res://scripts/sim/thermal_balance.gd")
const Cooling = preload("res://scripts/sim/cooling.gd")
const OilPressure = preload("res://scripts/sim/oil_pressure.gd")

# Whole-bike physics with no scene nodes, so tests can run it directly.
# Each cylinder is a crank-angle gas model (Cylinder) at its firing angle, sharing one intake manifold.
# Crank speed comes from torque balance; the clutch joins the crank to the bike through
# the gear and final drive; the brake and road resistance slow the bike.

const FRICTION_BASE := 0.18 # NÂ·m, rings, valve train and oil shear (pumping loss is in the cylinder model)
const MAIN_BEARING_FRICTION := 0.01 # NÂ·m per main bearing, two bearings, estimate
const BALANCER_FRICTION := 0.005 # NÂ·m, balancer shaft bearings and gear, estimate
const FRICTION_PER_CYLINDER := 0.1 # NÂ·m per cylinder at a 57.3 mm bore (the CBR150R), piston rings and bores; estimate, see the friction note in the plan
const FRICTION_PER_RPM := 0.00012 # NÂ·m per rpm, bearings and oil shear: about 1.2 NÂ·m at 7,000 rpm (about 1 bar FMEP for a 150 cc single), estimate
const SUBSTEPS := 1 # each fixed physics step is taken once
const MAX_ADVANCE_DT := 0.005 # s, ESTIMATE: a longer physics step is split. At 25 ms the ECU acts so late that a light crank dies after a blip (ZX-25R SE)
var physics_dt := 1.0 / 1200.0 # s per physics step, set from the pause menu: Fast 1/1200, Normal 1/2400, Accurate 1/3600, Ultra 1/7200, Extreme 1/10800, Insane 1/14400, Ludicrous 1/28800
const MAX_FRAME_TIME := 0.1 # s, the most real time one frame may add; a hitch must not make the sim run in fast-forward
var _accumulator := 0.0 # real time not yet simulated, s
var _native_clock: Object = null # EngineSimClock; null only while the extension is not built
var _native_clock_checked := false
const STARTER_TORQUE := 20.0 # NÂ·m per 150 cc at zero speed, fades to zero at CRANK_RPM; scaled from the CBR150R calibration, estimate
const CRANK_RPM := 900.0 # the starter's help fades to zero here, about the speed where the engine holds itself up
var last_starter_held := false # button state, independent of relay and clutch
var starter_motor := preload("res://scripts/sim/starter_motor.gd").new()
const FIRE_RPM := 400.0 # ignition catches the mixture above this speed
const STALL_RPM := 200.0 # below this the mixture no longer ignites
const LIMITER_CUT_TIME := 0.08 # s, spark held off per limiter hit, from engine-sim's ignition module
const DRAG_CDA := 0.40 # mÂ², drag coefficient times frontal area: a naked sport bike with rider, Cd about 0.65 on about 0.6 mÂ², estimate
const AIR_DENSITY := 1.2 # kg/mÂ³
const ROLLING_COEFF := 0.015
const GRAVITY := 9.81
const CLUTCH_STIFFNESS := 200.0 # NÂ·m per rad/s, how firmly the clutch grips; high so a locked clutch holds speed Ã— ratio (about 0.07 rad/s slip at cruise)
# Clutch pack: torque = friction coefficient Ã— spring force Ã— mean radius Ã— friction faces.
# Estimates for a 150 cc single: 5 friction plates, 10 faces, 600 N total spring force.
const CLUTCH_MU := 0.12 # friction coefficient, wet clutch, estimate
const CLUTCH_SPRING_N := 600.0 # N, all springs together, fully engaged, estimate
const CLUTCH_MEAN_R := 0.035 # m, mean radius of the friction faces, estimate
const CLUTCH_FACES := 10.0 # friction faces (5 plates, two faces each)
const CLUTCH_NM_PER_CC := 0.1 # NÂ·m of clutch capacity per cc, so big engines don't slip; estimate, 150 cc keeps the 25 NÂ·m default
const CLUTCH_SAFETY_FACTOR := 1.5 # a clutch holds more than the engine makes or it slips at full throttle; machine design service factors run 1.0 to 2.5 (doc 10), estimate
const CLUTCH_ENGAGE_TIME := 0.6 # s, the lever comes back in about half a second: slow enough to bite gently, quick enough for gear changes
const CLUTCH_RELEASE_TIME := 0.05 # s, pulling the clutch in is fast
const CLUTCH_LEVER_TIME := 0.03 # s, the plates follow the lever with only this much lag
const CLUTCH_BITE_START := 0.5 # lever pull where the plates start to slip, estimate: the friction zone begins here
const CLUTCH_BITE_END := 0.9 # lever pull where the plates are fully apart, estimate: the friction zone ends here
const LAUNCH_CLOSE_RATE := 0.60 # per second: the system closes the clutch in about 1.7 s, a launch, not a drop
const LAUNCH_CLUTCH_GAIN := 18.0 # per second per unit of relative rpm error: opens the clutch when the engine is dragged down
const LAUNCH_SAG_TOLERANCE := 0.02 # relative sag below the launch target the clutch may close through without backing off
const DRIVE_EFFICIENCY := 0.93 # crank to rear wheel, one value for every vehicle. The researched chain-driven bike range is 0.85 to 0.92 (docs/engine_physics/10); 0.93 is one point above it. It is kept because it also sets the clutch/driveline coupling, and moving it to 0.92 dropped the Bugatti's measured crank torque 8.7% (838 to 765 NÂ·m) with no evidence that the new figure is right. Per-vehicle efficiency is the fix, not a global number
const BRAKE_FORCE := 1800.0 # N, both brakes together, estimate (about 0.85 g on 215 kg); the legacy path, see _brake_force
const BRAKE_APPLY_TIME := 0.2 # s, brake lever pulls on over this time
const FRONT_STATIC_SHARE := 0.48 # share of the bike's weight on the front wheel at rest (GRAVITY is the 9.81 above)
const CG_HEIGHT := 0.62 # m, for load transfer under braking
const TC_SLIP_TARGET := 0.05 # driven-wheel slip traction control holds once the clutch is home, below the tyre's 0.12 peak
const TC_SLIP_CUT := 0.08 # past this the throttle alone is too slow and the spark is cut too, once the clutch is home
const TC_CLOSE_GAIN := 50.0 # throttle closed per second per unit of slip over the target, controller estimate
# During a launch the clutch is still slipping: keep the original, wider band so traction control does not fight the
# launch and stall the pull-away.
const TC_LAUNCH_SLIP_TARGET := 0.10 # original 10% slip target while the clutch is still closing or launch control is active
const TC_LAUNCH_SLIP_CUT := 0.20 # original spark-cut threshold during the launch
const TC_LAUNCH_GAIN := 25.0 # original close gain during the launch
const TC_OPEN_RATE := 1.5 # throttle handed back per second once the wheel grips, controller estimate
const REAR_BRAKE_SHARE := 0.35 # rear caliper capacity as a share of the front
# Slipper clutch: reduces clutch capacity during engine braking (negative gearbox load) to prevent rear wheel hop
# Fuel evaporating in the intake cools the air drawn in. Only part of the fuel evaporates before the valve shuts (estimate).
const CHARGE_EVAP_FRACTION := 0.1 # calibrated so E85 gains about 5% wide-open torque over petrol: its 3% more energy per kg of air plus the cooler charge, the top of the published range
# Knock: the stock ignition map is safe on any fuel. Advancing it by more than the limit knocks: higher octane and lower compression allow more (estimates).
const KNOCK_BASE_DEG := 4.0
const KNOCK_PER_OCTANE_DEG := 0.4
const KNOCK_PER_CR_DEG := 0.5
const KNOCK_TORQUE_LOSS := 0.3 # share of the gas torque lost when the advance is 5 degrees past the limit (estimate)

var rpm := 0.0 # engine speed
var omega := 0.0 # crank speed, rad/s
var gearbox_input_omega := 0.0 # clutch-driven input shaft speed, rad/s
var _input_gear_initialized := false
var _input_previous_gear := 0
var speed := 0.0 # bike speed, m/s
var running := false # the mixture is lit
var limiter_active := false # the rev limiter has the spark cut
var clutch_engage := 1.0 # 0 = clutch open, 1 = fully engaged
var clutch_pull := 0.0 # 0 to 1 from the clutch lever: 1 = pulled in, 0 = at rest (engaged unless Shift is held)
var brake := 0.0 # 0 = released, 1 = fully applied
# Brakes are modelled at the wheels, not as one force on the bike: each has its own speed, slip and grip (Wheel), and the
# ABS on an equipped bike modulates the caliper torque (AbsController).
var front_wheel := Wheel.new()
var rear_wheel := Wheel.new()
var _front_abs := AbsController.new()
var _rear_abs := AbsController.new()
var _abs_key := "" # the spec's ABS settings last configured, so the counters are not reset every frame
var _tc_throttle := 1.0 # share of the rider's throttle traction control is letting through
var _tc_cut := false # traction control has the spark cut
var _abs_on := false # spec.has_abs and spec.abs_enabled, refreshed by _sync_wheels
var _wheels_ready := false # the wheels have been put on the road at least once
var _accel_est := 0.0 # m/sÂ² from the last step, for the load transfer
# Dyno cell only: eddy-current brake force at the wheel, N, and the drum's equivalent mass, kg (0 = the bike's own settings)
var cell_load_n := 0.0
var cell_mass_kg := 0.0
# The driven axle of a rear-wheel-drive car that gives its load figures (EngineSpec.driven_axle_given): two wheels, the differential
# and the tyres' grip. surface_grip_* is the scenario input for each side (1 = the tyre curve as it is, lower = a slippery side).
var axle := DrivenAxle.new()
var surface_grip_left := 1.0
var surface_grip_right := 1.0
var rear_pedal := -1.0 # 0..1 where the rear pedal is worked on its own (explore mode); below 0 the one brake works both wheels
var corner_grip := 1.0 # share of the tyres' grip left for driving and braking while they also corner (friction circle)
var extra_rolling := 0.0 # rolling resistance coefficient added off the asphalt
# The chassis pitches on its springs before the load has moved: motorcycle pitch mode is about 3 Hz, ESTIMATE (Cossalter,
# Motorcycle Dynamics, in-plane modes). Without it each firing pulse threw the wheel loads about.
const PITCH_TAU := 0.053 # s
var fuel_flow := 0.0 # g/s, averaged over the last frame and smoothed over about two engine cycles
var torque := 0.0 # NÂ·m at the crank, shaft torque averaged over the last step
var gear := Gearbox.new()
# The spec of the last step(): the dog-ring engagement gate reads it (vehicle/transmission type, final drive,
# tyre radius) at shift-request time, which lands between steps. Weakly referenced from the gearbox, not owned.
var last_spec: EngineSpec = null
var intake := IntakeNative.new() # native C++ intake and turbo (gdextension/src/intake_native.cpp)
var fuel := FuelTank.new()
var _carb_air_kg_s := 0.0 # cycle-mean air draw of the cylinders, kg/s
var carb := Carburettor.new() # jet-metered mixture for induction == "carburettor" (scripts/fuel/carburettor.gd)
var _compression_ratio := 0.0 # the spec's ratio, kept so the accessors answer before the first build
var cylinders: Array[RefCounted] = [] # Cylinder (four-stroke) or TwoStrokeCylinder: they share the fields the sim reads
var exhaust: ExhaustNative # one column for every header; null until the cylinders are built. Native C++ solver (gdextension/src/exhaust_gas.cpp)
var _cyl_key := ""
var _intake_map_id := "" # the compressor map the intake last loaded
var _intake_loaded := false # the intake has had its full setup (spec and map) for this run
var _limiter_time := 0.0
var ecu := ECU.new()
var _ecu_binary_path := ""
var _ecu_limiter_rpm := 0.0
var _ecu_calibration_status := "No ECU calibration loaded"
var _ecu_calibration: Dictionary = {}
# Runtime-ready N04 values. The source maps remain in _ecu_calibration for
# diagnostics, while the physics loop reads these pre-blended tables.
var _ecu_rpm_axis: Array = []
var _ecu_tps_axis: Array = []
var _ecu_map_axis: Array = []
var _ecu_ignition_map: Array = []
var _ecu_fuel_lambda_map: Array = []
var _ecu_torque_caps: Array = []
var _ecu_tbw_maps: Array = []
var _ecu_speed_limit_kmh := 0.0
var _gas_torque := 0.0 # NÂ·m, the gas torque from the last physics step, used in the next crank kick
var _sync_remaining_deg := 0.0
var _start_air_active := false
var _start_air_log := 0.0
var _idle_speed := 0.0
var _idle_lead := 0.0
var _start_idle_rpm := 0.0
# Approximate closed-throttle release from the stock start (85 to 54 Hz
# in 3.75 s, two firings per turn). This limits the PI target, never rpm.
const START_IDLE_RELEASE_RPM_S := 250.0
var _rev_deg := 0.0 # crank degrees gathered toward one four-stroke cycle
var _rev_tq := 0.0 # shaft-torque Ã— degrees over that gather
var _rev_time := 0.0
var cycle_index := 0 # increases only when a new complete cycle is available
var cycle_mean_rpm := 0.0
var cycle_brake_torque := 0.0 # NÂ·m, mean shaft torque over the last closed cycle
var cycle_ready := false # true once one full cycle of shaft torque has been averaged
var oil_c := 100.0 # Â°C, warms toward the spec's operating temperature; cold oil raises friction
var oil_pressure_result: Dictionary = {} # Empty when disabled or outside the viscosity range.
var coolant_c := 90.0 # Â°C, a hot coolant trims the knock margin
var _fluids_set := false
const OilThermal := preload("res://scripts/sim/oil_thermal.gd")
var _friction_w := 0.0 # W, the friction power of the last step: the heat the oil takes in (oil_thermal.gd)
var _thermal: RefCounted
var _thermal_key := ""
var radiator_fan_on := false
var _prev_power_mode := "F" # track power mode changes for ECU sync
var audio_enabled := true # record intake and exhaust samples for the sound
# Transient fuel: a quick throttle opening richens the mixture, as the accelerator pump does on a carburettor and the
# fuel map does on injection, and the richness fades back to the steady mixture.
const ACCEL_ENRICH_PER_UNIT := 0.12 # richness added per unit of throttle opening: a full snap is about 12 percent
const ACCEL_ENRICH_MAX := 0.1
const ACCEL_ENRICH_TIME := 0.3 # s, how fast the extra fuel fades
var _throttle_prev := 0.0
var _accel_enrich := 0.0
static var _pipe_answers := ClassDB.class_has_method("ExhaustNative", "port_impedance") # an older native library has no valve boundary
var exhaust_solver := true # Four-stroke cylinders breathe against the pipe's own waves. Off, they feel only its mean resistance.
var monitor_ports := false # Audio lab only: listen upstream of the pipe solver.
var _intake_flow := PackedFloat32Array()
var _intake_audio_left := 0.0
var _blowdown := PackedFloat32Array()
var _blowdown_left := 0.0
var _audio_layout: ExhaustLayout
const SlipOnFlow := preload("res://scripts/exhaust/slip_on_flow.gd")
var _slip_on: SlipOnFlow
const ReversionWave := preload("res://scripts/exhaust/reversion_wave.gd")
var _reversion: ReversionWave
const AirboxAcoustics := preload("res://scripts/intake/airbox_acoustics.gd")
var _airbox_sound: AirboxAcoustics
# The exhaust flow is pulsed: a pipe's steady resistance responds to the MEAN flow, not to each blowdown spike, so the model
# is fed a filtered mass flow. BACKPRESSURE_TAU is a few pulse periods - fast enough to follow the throttle, slow enough to
# average the pulses out.
const BACKPRESSURE_TAU := 0.08 # s
var backpressure_gauge_pa := 0.0 # Pa above atmosphere at the exhaust valve, from the pipe geometry (Backpressure)
var turbine_gauge_pa := 0.0 # Pa above atmosphere the turbine adds ahead of the pipes (Turbine): the engine pumps against it
var turbine_pr := 1.0
var _turbine_t_k := 300.0 # mean exhaust gas temperature at the turbine inlet, smoothed
var backpressure_enabled := true # off: the exhaust pumps for free, for A/B runs and the conformance checks
var _exhaust_mdot_mean := 0.0 # kg/s, filtered mass flow through the system
var _runner_delays := PackedInt32Array()
var _runner_weights := PackedVector4Array()
var _runner_gain := PackedFloat32Array()
var _runner_history := PackedFloat32Array()
var _runner_stride := 0
var _runner_head := 0
var _runner_dt := 0.0
var _runner_count := 0
var _runner_relative := false
var _runner_delta := PackedFloat64Array()
var _gas_mean_x := 0.0
var _gas_mean_y := 0.0
var _clutch_slow_engage := false # true after a Shift pull-in, until the plates are back: then they come back slowly
var knock_count := 0 # knock events since the engine was made: each time the advance goes past the limit
var _knocking := false
var knock_excess := 0.0 # degrees the advance is past the knock limit now: 0 when the engine is not knocking
var backfire_count := 0 # backfires since the engine was made, for the sound to hear each one once
var last_backfire_j := 0.0 # J released by the latest backfire, for its loudness
var unlit_kg_total := 0.0 # cumulative unlit fresh charge handed to the exhaust since the engine was made, kg (backfire measurement)
var unlit_j_total := 0.0 # cumulative heat that charge can release, J (backfire measurement)
# Backfire trigger instrumentation (t_19310ef6): measurement only â€” no physics or synthesis change.
# When enabled, every trigger event is recorded at substep resolution (HC mass available, energy,
# inter-event interval), plus every unlit handoff even when the gate does not fire.
var backfire_log_enabled := false
var backfire_log: Array = [] # event dicts: t, gap_s, path, cyl, rpm, energy_j, hc_charge_kg, hc_heat_j, gate context
var backfire_hc_log: Array = [] # per-cycle unlit handoffs (HC available at the valve), fired or not
var backfire_log_t := 0.0 # s, sim clock for the log: advances with every cylinder substep
var _bf_last_event_t := -1.0 # log clock of the previous recorded event, for the interval
var _bf_open_episode: Dictionary = {} # the pipe-burn episode still accumulating energy
const BF_LOG_CAP := 8192 # entries per log; measurement windows are far below this
var gearbox_load := 0.0 # NÂ·m, cycle-mean torque through the clutch to the gearbox (positive = driving, negative = engine braking)
var _gearbox_transfer := 0.0 # NÂ·m, the clutch transfer of the last sub-step: it pulses with each firing event
var _clutch_load := CycleMean.new() # the torque the clutch really carries: gearbox_load
var _drive_demand := CycleMean.new() # the same against the road speed: what the wheelspin test asks for


func _init() -> void:
	# The dog-ring gate reads live torque/slip/clutch from this sim at shift time; a weak ref avoids a
	# RefCounted ownership cycle (sim owns gear, gear must not own sim).
	gear.attach(self)


# Advances the bike by delta seconds of real time, in fixed physics steps. The physics is the same at any frame rate: a
# slow frame runs more steps, not bigger ones.
func step(delta: float, spec: EngineSpec, throttle: float, ignition: bool, starter_held: bool,
		clutch_held: bool, brake_held: bool, lambda: float) -> void:
	if delta <= 0.0:
		return
	last_spec = spec # the engagement gate reads vehicle/transmission type and the driveline geometry from this
	last_starter_held = starter_held # the sound reads this: the starter motor is turning
	_sync_ecu_calibration(spec)
	_build_cylinders(spec)
	_prepare_thermal(spec)
	# the turbo's compressor map loads once per map id; without it the intake never boosts
	# the spec is refreshed every frame (the panel edits it in place); the map is only reloaded when its id changes
	if not _intake_loaded or spec.compressor_map_id != _intake_map_id:
		_intake_loaded = true
		_intake_map_id = spec.compressor_map_id
		intake.setup(_intake_spec_dict(spec), _intake_map_dict(spec.compressor_map_id))
	else:
		intake.set_spec(_intake_spec_dict(spec))
	if spec.induction == "carburettor":
		_configure_carb(spec)
	if omega == 0.0 and rpm == 0.0 and speed == 0.0 and gearbox_input_omega == 0.0 and not running and not starter_held and starter_motor.omega == 0.0 and absf(_gas_torque) < 0.0001 and absf(intake.pressure - Cylinder.P0) <= Cylinder.P0 * 0.01:
		starter_motor.reset()
		intake.boost_ratio = 1.0
		intake.compressor_load = 0.0
		_friction_w = 0.0 # the crank is at rest: no shear, no heat
		_update_controls(minf(delta, MAX_FRAME_TIME), clutch_held, brake_held)
		_warm_fluids(minf(delta, MAX_FRAME_TIME), spec)
		_update_oil_pressure(spec)
		_advance_thermal(minf(delta, MAX_FRAME_TIME), 0.0, spec)
		gear.gear_ratios = spec.gear_ratios
		_update_limiter(minf(delta, MAX_FRAME_TIME), effective_limiter_rpm(spec))
		limiter_active = intake.limiter_cut
		gearbox_load = 0.0
		_clutch_load = CycleMean.new()
		_drive_demand = CycleMean.new()
		_knocking = false
		_accumulator = 0.0
		if _native_clock != null:
			_native_clock.reset()
		torque = 0.0
		fuel_flow = 0.0
		return
	if not _native_clock_checked:
		_native_clock_checked = true
		if ClassDB.class_exists("EngineSimClock"):
			_native_clock = ClassDB.instantiate("EngineSimClock")
	var fuel_start := fuel.mass_kg
	var n := 0
	var parts := maxi(1, ceili(physics_dt / MAX_ADVANCE_DT))
	if _native_clock != null:
		_native_clock.configure(physics_dt, MAX_FRAME_TIME)
		n = int(_native_clock.consume(delta))
		_accumulator = float(_native_clock.accumulator())
		for i in n * parts:
			_advance(physics_dt / parts, spec, throttle, ignition, starter_held, clutch_held, brake_held, lambda)
	else:
		_accumulator = minf(_accumulator + delta, MAX_FRAME_TIME)
		while _accumulator >= physics_dt:
			for i in parts:
				_advance(physics_dt / parts, spec, throttle, ignition, starter_held, clutch_held, brake_held, lambda)
			_accumulator -= physics_dt
			n += 1
	# Fuel is injected once per engine cycle, so one physics step sees either all of it or none. The flow is the fuel used over
	# the whole frame, smoothed over about two engine cycles, so the sound and the readouts get a steady value.
	if n > 0:
		var instant := (fuel_start - fuel.mass_kg) * 1000.0 / (n * physics_dt)
		var tau := clampf(240.0 / maxf(rpm, 100.0), 0.05, 0.5)
		fuel_flow += (instant - fuel_flow) * (1.0 - exp(-n * physics_dt / tau))
	_update_oil_pressure(spec)


func _update_oil_pressure(spec: EngineSpec) -> void:
	oil_pressure_result = {}
	if not spec.oil_pressure_enabled or not is_finite(oil_c) or not is_finite(spec.oil_pump_ratio) or spec.oil_pump_ratio <= 0.0 or not is_finite(spec.oil_viscosity_min_c) or not is_finite(spec.oil_viscosity_max_c) or spec.oil_viscosity_min_c < -273.15 or oil_c < spec.oil_viscosity_min_c or oil_c > spec.oil_viscosity_max_c:
		return
	oil_pressure_result = OilPressure.solve(maxf(rpm, 0.0) * spec.oil_pump_ratio, spec.oil_pump_displacement_m3_rev, spec.oil_pump_efficiency, OilPressure.viscosity_pa_s(oil_c), spec.oil_viscosity_pa_s, spec.oil_gallery_conductance_m3_s_pa, spec.oil_relief_pressure_pa, spec.oil_relief_conductance_m3_s_pa)


func _update_controls(delta: float, clutch_held: bool, brake_held: bool) -> void:
	# the lever sets how far apart the plates are: engaged up to the bite point, slipping through the friction zone, open past it.
	# The Shift key pulls the clutch fully in, and when it lets go the plates come back slowly
	# while launch control is holding the engine, the clutch is set by the slip target in _advance_driveline, not by the lever
	if not ecu.is_launch_active():
		var grip_target := 0.0 if clutch_held else clutch_grip(clutch_pull)
		if clutch_held:
			_clutch_slow_engage = true
		var time := CLUTCH_LEVER_TIME
		if grip_target < clutch_engage:
			time = CLUTCH_RELEASE_TIME
		elif _clutch_slow_engage:
			time = CLUTCH_ENGAGE_TIME
		clutch_engage = move_toward(clutch_engage, grip_target, delta / time)
		if clutch_engage >= grip_target and not clutch_held:
			_clutch_slow_engage = false
	brake = move_toward(brake, 1.0 if brake_held else 0.0, delta / BRAKE_APPLY_TIME)


# One fixed physics step of delta seconds.
# Lambda multiplier for this physics step: below 1 while the throttle is opening, back to 1 once it has settled.
func _transient_lambda_mult(throttle: float, delta: float) -> float:
	# the pump delivers fuel in proportion to how far the throttle moved, however fast it moved
	var opened := throttle - _throttle_prev
	_throttle_prev = throttle
	if opened > 0.0:
		_accel_enrich = minf(_accel_enrich + opened * ACCEL_ENRICH_PER_UNIT, ACCEL_ENRICH_MAX)
	_accel_enrich *= exp(-delta / ACCEL_ENRICH_TIME)
	return 1.0 - _accel_enrich


# Lambda the fuel system delivers this step, before the rider's mixture trim. Injection follows the spec's lambda map with the transient
# enrichment; a carburettor has no map: its jets meter the cylinders' mean air draw.
func _fuel_lambda(spec: EngineSpec, throttle: float, delta: float) -> float:
	if spec.induction != "carburettor":
		return EngineAir.get_target_lambda(spec, throttle, rpm) * _transient_lambda_mult(throttle, delta)
	# the air through the jets is what the cylinders draw, kg/s: at wide open the manifold sits at atmosphere and the orifice flow reads
	# zero while the engine still breathes. The idle bypass takes its share, the rest passes the slide.
	var bypass := minf(intake.bypass_inflow, _carb_air_kg_s)
	return carb.step(delta, throttle, _carb_air_kg_s - bypass, bypass, intake.bypass_area, intake.pressure, intake.supply_pa, EngineAir.T0)


# The cylinders' air draw averaged over one engine cycle (revs_per_cycle crank revolutions): the carburettor sees the pulsed draw as its mean.
func _note_air_draw(rate_kg_s: float, dt: float, revs_per_cycle: float) -> void:
	_carb_air_kg_s += (rate_kg_s - _carb_air_kg_s) * clampf(dt * rpm / 60.0 / revs_per_cycle, 0.0, 1.0)


# The carburettor's jets and needle from the spec: bore and count set the venturi area, the lambda map at redline is the needle's jetting target.
func _configure_carb(spec: EngineSpec) -> void:
	var needle := PackedFloat64Array()
	for i in 11:
		needle.append(EngineAir.get_target_lambda(spec, float(i) / 10.0, spec.redline_rpm))
	var bore_m := maxf(spec.throttle_bore_mm, 1.0) * 0.001
	var area := PI / 4.0 * bore_m * bore_m * maxi(spec.throttle_count, 1) * maxf(spec.intake_area_scale, 0.01)
	carb.configure(area, fuel.afr, FuelTank.PROPERTIES[fuel.kind].density, spec.carb_float_level_mm * 0.001, spec.carb_pump_ml * 1.0e-6 * maxi(spec.throttle_count, 1), needle)


# At cranking speed the engine takes fewer charges per second. Meter the
# bypass accordingly instead of applying the idle PI's large stall recovery
# command to a runner already full of air. Slew back to the normal idle loop.
func _sequential_air(spec: EngineSpec, h: float, throttle: float) -> float:
	var target := maxf(spec.idle_target_rpm, 1.0)
	var demand := ecu.air_factor()
	if not running:
		_start_air_log = log(clampf(spec.starter_free_rpm / target, 0.01, 1.0))
		_start_air_active = true
		_idle_speed = 0.0
		_idle_lead = 0.0
		return exp(_start_air_log)
	if throttle > ECU.IDLE_THROTTLE or rpm >= ECU.OVERRUN_CUT * target:
		_idle_speed = 0.0
		_idle_lead = 0.0
		_start_air_active = false
		return demand
	# Two one-cycle filters estimate the speed change while a new charge
	# reaches the crank. Correct for their lag without chasing each stroke.
	var alpha := h / (120.0 / target + h)
	if _idle_speed == 0.0:
		_idle_speed = rpm
	_idle_speed += alpha * (rpm - _idle_speed)
	_idle_lead += alpha * (rpm - _idle_speed - _idle_lead)
	if _start_air_active:
		var requested := log(maxf(demand, 1.0e-6))
		_start_air_log = move_toward(_start_air_log, requested, ECU.AIR_RELEASE_RATE * h)
		_start_air_active = not is_equal_approx(_start_air_log, requested)
		if _start_air_active:
			return exp(_start_air_log)
	# The lead correction was set up on a warm engine; with cold-oil friction it pumps the idle until it stalls (W16, ZX-25R SE).
	if oil_friction_scale(oil_c, spec.oil_operating_c) > 1.0:
		return demand
	return demand * exp(-2.0 * ECU.KP_AIR * _idle_lead / target)


func _advance(delta: float, spec: EngineSpec, throttle: float, ignition: bool, starter_held: bool,
		clutch_held: bool, brake_held: bool, lambda: float) -> void:
	var use_airbox := audio_enabled and spec.sound_pressure_playback and spec.stroke_type == "four_stroke" and spec.resolved_intake_display() == "stock"
	if use_airbox and _airbox_sound == null:
		_airbox_sound = AirboxAcoustics.new()
		_airbox_sound.configure(spec)
	elif not use_airbox:
		_airbox_sound = null
	var is_two_stroke := spec.stroke_type == "two_stroke"
	ecu.cycle_degrees = 360.0 if is_two_stroke else 720.0
	throttle *= _tc_throttle # ride-by-wire: traction control closes the plate under the rider's hand
	if is_two_stroke:
		_reversion = null
		_advance_two_stroke(delta, spec, throttle, ignition, starter_held, clutch_held, brake_held, lambda)
		return
	
	_update_controls(delta, clutch_held, brake_held)

	# From rest allow a complete cam revolution to acquire phase. Count
	# actual rotation, including dry cranking. A rolling restart retains sync.
	if spec.sequential_start:
		if rpm < 1.0:
			_sync_remaining_deg = 720.0
		_sync_remaining_deg = maxf(0.0, _sync_remaining_deg - rpm * 6.0 * delta)
	if not ignition or rpm < STALL_RPM:
		running = false
	elif rpm >= FIRE_RPM and (not spec.sequential_start or _sync_remaining_deg <= 0.0):
		running = true

	var inertia := spec.rotating_inertia()
	gear.gear_ratios = spec.gear_ratios
	var ratio := spec.primary_ratio * gear.ratio() * spec.final_drive
	var radius := tire_radius_m(spec)
	var h := delta / SUBSTEPS
	var torque_sum := 0.0
	var pipe_active := _pipe_feedback()
	# The inserted silencer uses a separate one-way acoustic network.
	# Coupled valve feedback always needs the full gas grid.
	var use_insert := _slip_on != null and not monitor_ports and not pipe_active
	var propagate := pipe_active or (audio_enabled and not use_insert and uses_pipe_sound())
	var resolve_reversion := spec.exhaust_reversion_wave and propagate and not pipe_active and _runner_delays.size() == spec.cylinders
	if not resolve_reversion:
		_reversion = null
	# knock: the rider's advance past what the fuel and compression allow, which costs torque and counts as a knock
	_warm_fluids(delta, spec)
	var wall_loss_start := 0.0
	if _thermal != null:
		for cylinder in cylinders:
			cylinder.wall_temp_k = _thermal.wall_k
			wall_loss_start += cylinder.wall_loss_j
	var knock_limit := knock_limit_deg(fuel.octane, spec.compression_ratio) - coolant_knock_penalty_deg(coolant_c)
	knock_excess = maxf(spec.ignition_offset_deg - knock_limit, 0.0) if running else 0.0
	if running and knock_excess > 0.0 and not _knocking:
		knock_count += 1
	_knocking = running and knock_excess > 0.0
	var knock_loss := clampf(knock_excess / 5.0, 0.0, 1.0) * KNOCK_TORQUE_LOSS
	# the fuel evaporating in the intake cools the air drawn in, so E85 and petrol breathe differently
	# The N04 flash proves its rev limiter, but its fuel, torque, throttle and
	# ignition tables have no verified selector or engineering-unit schema yet.
	# Do not turn raw bytes into an unphysical power correction.  The cylinder
	# model remains driven by the rider command and its physical mixture target.
	var calibrated_throttle := throttle
	var target_lambda := _fuel_lambda(spec, calibrated_throttle, delta) * lambda
	var intake_temp: float = _intake_charge_k() - (charge_cooling_k(fuel.latent, fuel.afr, target_lambda) if running else 0.0)
	for _i in SUBSTEPS:
		_update_limiter(h, effective_limiter_rpm(spec))
		var friction := EngineFriction.fmep_pa(spec, rpm, intake.pressure) * (spec.displacement_cc * 1e-6) / (4.0 * PI)
		# constant crankshaft friction: full strength once the crank turns, fading to nothing as it stops
		friction += spec.crank_friction_nm * minf(rpm / 50.0, 1.0)
		friction *= oil_friction_scale(oil_c, spec.oil_operating_c)
		_friction_w = friction * rpm * TAU / 60.0
		if running:
			friction += EngineFriction.alternator_torque_nm(spec, rpm)
		# The exhaust's pumping work, from the mean backpressure the pipes generate (Backpressure). A four-stroke pushes one
		# displacement of gas out per cycle, and a cycle is two revolutions: P = dp * Vd * rpm / 120, so the torque it costs is
		# P / omega = dp * Vd / (4 * pi) - independent of speed, which is why a restrictive pipe hurts everywhere and not just
		# at the top. 18 kPa on a litre engine is about 1.4 N.m.
		friction += backpressure_gauge_pa * spec.displacement_cc * 1.0e-6 / (4.0 * PI)
		# the turbine sits ahead of the pipes whether or not the 1D solver runs, so its pumping work is always charged
		friction += turbine_gauge_pa * spec.displacement_cc * 1.0e-6 / (4.0 * PI)
		# a crank-driven blower takes its compression power straight from the crank. A library older than the blower model (a script patch can
		# reach one) lacks the marker and keeps its old, uncharged behaviour.
		if spec.mechanical_blower and not spec.electric_compressor and intake.has_method(&"has_geared_blower"):
			friction += _compressor_power_w(spec) / maxf(omega, 1.0)
		# kick first, as engine-sim's NSV solver does: the crank speed moves with the gas torque from the last step
		var net := _gas_torque
		if starter_held or (spec.sequential_start and starter_motor.active()):
			var starter := spec.starter_torque_nm if spec.starter_torque_nm > 0.0 else STARTER_TORQUE * spec.displacement_cc / 150.0
			if spec.sequential_start:
				net += starter_motor.step(h, starter_held, running, omega, inertia,
						net - friction, starter, spec.starter_free_rpm, spec.idle_target_rpm)
			else:
				net += starter * clampf(1.0 - rpm / maxf(spec.starter_free_rpm, 1.0), 0.0, 1.0)
		net -= friction

		_advance_driveline(h, spec, net, inertia, ratio, radius)

		# drift next: the cylinders and the intake see the crank step in smaller sub-steps (the intake fills and empties
		# fast, so one coarse step overshoots), and the average gas torque is used in the next kick
		# the ECU trims the spark advance at idle to hold the idle speed
		ecu.target_rpm = spec.idle_target_rpm
		if spec.sequential_start:
			# Capture the filtered speed reached under cranking air, then
			# return control gradually. Opening the throttle cancels fast idle.
			if not running or throttle > ECU.IDLE_THROTTLE:
				_start_idle_rpm = 0.0
			elif _start_air_active:
				_start_idle_rpm = _idle_speed
			else:
				_start_idle_rpm = maxf(0.0, _start_idle_rpm - h * START_IDLE_RELEASE_RPM_S)
			ecu.target_rpm = maxf(ecu.target_rpm, _start_idle_rpm)
		# Sync ECU power mode if changed
		if spec.power_mode != _prev_power_mode:
			ecu.set_power_mode(spec.power_mode)
			_prev_power_mode = spec.power_mode
		var base_advance := EngineAir.spark_advance_deg(rpm)
		var throttle_override := ecu.update(h, rpm, throttle, running, spec, speed, clutch_pull, gear.gear, clutch_engage)
		calibrated_throttle = throttle_override if throttle_override >= 0.0 else throttle
		var ecu_trim := ecu.trim
		var idle_air := _sequential_air(spec, h, throttle) if spec.sequential_start else ecu.air_factor()
		# Cold fast idle, as an ECU does it: extra idle air for the extra cold-oil friction. Exactly 1 once warm.
		idle_air *= oil_friction_scale(oil_c, spec.oil_operating_c)
		var ign := 720.0 - (base_advance + spec.ignition_offset_deg + ecu_trim)
		var gas := 0.0
		var step_deg := 0.0
		var sub := maxi(1, ceili(h / Cylinder.MAX_FLOW_DT))
		var sub_h := h / sub
		if resolve_reversion and _reversion == null:
			var wave := ReversionWave.new()
			if wave.configure(_audio_layout, spec.cylinders, sub_h):
				_reversion = wave
			else:
				resolve_reversion = false
		# Coarsening to 20 degrees above 8,000 rpm skipped part of the heat
		# release and made work depend on where the spark fell within a step.
		# Subdivide inside the cylinder kernel, keeping the crank and ECU clocks.
		var flow_step := Cylinder.LIVE_MULTI_STEP_DEG if pipe_active or cylinders.size() >= 4 else Cylinder.STEP_DEG
		_update_turbine(h, spec)
		# Backpressure the pipes generate, from the mean flow the last step carried: the engine breathes against this.
		if _audio_layout != null:
			_exhaust_mdot_mean += (exhaust_mass_flow() - _exhaust_mdot_mean) * clampf(h / BACKPRESSURE_TAU, 0.0, 1.0)
			backpressure_gauge_pa = Backpressure.mean_gauge_pa(_audio_layout, _exhaust_mdot_mean, exhaust_temp_c() + 273.15) if backpressure_enabled and not pipe_active else 0.0
			# SC82 end-can butterfly (ExhaustValve, ESTIMATE schedule): a series restriction while closed,
			# zero once open. The solver's pipes have no butterfly, so its drop is added there too.
			if backpressure_enabled:
				backpressure_gauge_pa += ExhaustValve.delta_p_pa(spec, rpm, throttle, _exhaust_mdot_mean, exhaust_temp_c() + 273.15)
		# Quickshifter: cut ignition and fuel during upshift
		var qs_cut := ecu.quickshifter_cut_active()
		var itb := _individual_throttles_active(spec)
		# Coupled ITB (t_ca171b48): the per-body node is solved inside the cylinder kernel, implicitly with the runner+port,
		# so it conserves mass at any throttle. Requires the rebuilt intake (supply_update) and kernel (node state slots).
		var coupled := itb and intake.has_method("supply_update") and Cylinder._native_state_size >= 150
		# The gas grid runs whenever the pipe carries the sound, with or without pressure feedback, so the pipe carries and burns the unlit charge in both
		# (its hot wall lights it, ExhaustGas). An older native library has no unlit-charge model: the older backfire rule applies.
		var pipe_burns := propagate and exhaust.has_method("mark_unlit")
		# Nothing below changes between the sub-steps or between cylinders, so it is worked out once per step, not per cylinder.
		# The limiter cuts FUEL, and only fuel: _fuel_charge() returns before injecting, so a cut cycle has no
		# fuel to leave unlit. Cutting the spark as well does not make the cut cleaner - intake.limiter_cut is a
		# per-frame flag and a cycle spans several frames, so a charge fuelled just before the cut gets its spark
		# pulled mid-cycle and pops the exhaust on every cycle of the stop (311 pops in 40 s, measured).
		var overrun := ecu.overrun() # a closed-throttle decel, above the cut's rpm and below its load
		# The limiter cuts FUEL, unless the bike is set up to cut the spark instead (limiter_spark_cut): then the fuel keeps
		# coming and the unlit charge bangs, which is what a rev bomb is. One or the other, never both.
		var limiter := intake.limiter_cut
		var cut := (limiter and not spec.limiter_spark_cut) or overrun
		# The overrun (decel) cut takes the fuel only, for the same reason. The quickshifter is the one that
		# intentionally cuts the spark after fuelling: that unlit charge is the pop we want.
		var spark_cut := qs_cut or _tc_cut or (limiter and spec.limiter_spark_cut)
		# Power mode lambda multiplier
		var mode_lambda := target_lambda * ecu.get_power_mode_lambda_mult()
		# The same sub-steps in C++ (StepLoop) when nothing here needs the script between them; the loop below is its reference.
		var script_subs := sub
		if use_native_loop and _has_step_loop and cylinders.size() >= NATIVE_LOOP_MIN_CYLINDERS and pipe_active and pipe_burns and not backfire_log_enabled and cylinders.all(func(cc: Cylinder) -> bool: return cc.can_run_native()):
			script_subs = 0
			var bypass_before := intake.bypass_area
			var bypass := EngineAir.BYPASS_AREA * spec.displacement_cc / 149.2 * spec.idle_air_scale * idle_air
			var states: Array = []
			var cfgs: Array = []
			var icurves: Array = []
			var ecurves: Array = []
			var port_temps := PackedFloat64Array()
			for cc: Cylinder in cylinders:
				cc.flow_step_deg = flow_step
				cc.pack_native()
				states.append(cc._st)
				cfgs.append(cc._cfg)
				icurves.append(cc._icurve)
				ecurves.append(cc._ecurve)
				port_temps.append(cc.port_gas_temp)
			var dphi := omega * sub_h * 180.0 / PI
			var out: Dictionary = ClassDB.class_call_static("StepLoop", "run", {
				"exhaust": exhaust, "intake": intake, "states": states, "cfgs": cfgs, "icurves": icurves, "ecurves": ecurves,
				"port_gas_temp": port_temps, "sub": sub, "sub_h": sub_h, "dphi": dphi, "ign": ign, "intake_temp": intake_temp,
				"afr": fuel.afr, "lhv": fuel.lhv, "mode_lambda": mode_lambda, "p0": Cylinder.P0, "flow_step": flow_step,
				"running": running, "spark_cut": spark_cut, "cut": cut, "pipe_active": pipe_active, "itb": itb, "coupled": coupled,
				"record_audio": audio_enabled, "use_airbox": use_airbox, "rpm": rpm, "throttle": calibrated_throttle,
				"ride_speed": _ram_speed(), "bypass_area": bypass, "turbine_gauge": turbine_gauge_pa,
				"backpressure_gauge": backpressure_gauge_pa, "enthalpy_zero": Cylinder.PIPE_ENTHALPY_ZERO,
				"throttle_count": spec.throttle_count, "tank_kg": fuel.mass_kg, "last_total_drawn": _last_total_drawn,
				"carb_air": _carb_air_kg_s, "unlit_kg_total": unlit_kg_total, "unlit_j_total": unlit_j_total})
			states = out.states
			for ci in cylinders.size():
				var cc: Cylinder = cylinders[ci]
				cc._st = states[ci]
				cc.unpack_native()
				cc.exhaust_z = cc._st[Cylinder.S_EXHAUST_Z]
				cc.port_gas_temp = out.port_gas_temp[ci]
				if coupled:
					cc.node_supply = cc._st[Cylinder.S_NODE_SUPPLY]
					cc.node_plate_area = cc._st[Cylinder.S_NODE_PLATE_AREA]
					cc.node_bypass_area = cc._st[Cylinder.S_NODE_BYPASS_AREA]
			gas = out.gas
			fuel.mass_kg = out.tank_kg
			_last_total_drawn = out.last_total_drawn
			_carb_air_kg_s = out.carb_air
			unlit_kg_total = out.unlit_kg_total
			unlit_j_total = out.unlit_j_total
			if itb:
				_drawn_each = out.drawn_each
			if coupled:
				_plate_mass = out.plate_mass
				_bypass_mass = out.bypass_mass
				_node_p = out.node_p
			for j in sub:
				backfire_log_t += sub_h
				step_deg += absf(dphi)
				_note_pipe_burn(out.burned[j], sub_h)
				if use_airbox:
					var demand: float = out.audio_flow[j] * Cylinder.R * Cylinder.T0 / Cylinder.P0
					_emit_intake(_airbox_sound.advance(demand, sub_h) / spec.cylinders, sub_h)
				elif audio_enabled:
					var rho := maxf(out.audio_pressure[j] / (Cylinder.R * maxf(intake_temp, 200.0)), 0.2)
					var area := bypass_before if j == 0 and not coupled else bypass
					_emit_intake((out.audio_flow[j] / rho) / spec.cylinders * intake_mouth_coupling(spec, calibrated_throttle, area), sub_h)
		for _j in script_subs:
			backfire_log_t += sub_h # instrumentation clock (t_19310ef6): one float add, feeds nothing back
			var dphi := omega * sub_h * 180.0 / PI
			step_deg += absf(dphi)
			var drawn := 0.0
			if itb:
				_drawn_each.resize(cylinders.size())
				_drawn_each.fill(0.0)
			if coupled:
				_plate_mass.resize(cylinders.size())
				_bypass_mass.resize(cylinders.size())
				_node_p.resize(cylinders.size())
				_plate_mass.fill(0.0)
				_bypass_mass.fill(0.0)
				_node_p.fill(0.0)
				# Supply head first (boost/cooler/ram), then push each body's supply + orifice areas into its cylinder.
				intake.bypass_area = EngineAir.BYPASS_AREA * spec.displacement_cc / 149.2 * spec.idle_air_scale * idle_air
				intake.supply_update(sub_h, calibrated_throttle, _last_total_drawn, rpm, running, _ram_speed())
				# supply_update reports the combined opening of throttle_count
				# butterflies. Each ITB node sees just one, as in individual_update.
				var plate_each := intake.node_plate_area / maxi(spec.throttle_count, 1)
				for ci in cylinders.size():
					var cc: Cylinder = cylinders[ci]
					cc.node_supply = intake.supply_pa
					cc.node_plate_area = plate_each
					cc.node_bypass_area = intake.node_bypass_each
			var reverse_kg_s := 0.0
			for ci in cylinders.size():
				var c: Cylinder = cylinders[ci]
				c.flow_step_deg = flow_step
				# What this valve blows into. The 1D solver has the pipe's own pressure at the valve; without it the valve sees
				# open air, because the mean backpressure is NOT a constant pressure on the piston - it is the pumping work the
				# pipe demands (applied below as friction), while the port pressure itself is set by waves the live path has no
				# solver for. Feeding the mean in here charged the piston 18 kPa for the whole exhaust stroke - a 72 % power
				# loss that no real exhaust has.
				var p_ex := Cylinder.P0
				var t_ex: float = c.port_gas_temp
				c.exhaust_z = 0.0
				if pipe_active:
					p_ex = exhaust.port_incident(ci)
					c.exhaust_z = exhaust.port_impedance(ci)
					t_ex = exhaust.port_temperature(ci)
				# a shared manifold gives every cylinder the same pressure; with a throttle body each its own, the one behind its own butterfly
				var pm: float = intake.node_pressure(ci) if itb else intake.pressure
				var res := c.advance(dphi, sub_h, pm, intake_temp, ign, running, fuel, mode_lambda, running and not spark_cut, cut, p_ex, t_ex)
				if c.exhaust_mdot > 0.0:
					c.port_gas_temp = c.temp
				gas += res.x / sub
				drawn += res.y
				if itb:
					_drawn_each[ci] = res.y / sub_h
				if coupled:
					_plate_mass[ci] = c.node_plate_mass
					_bypass_mass[ci] = c.node_bypass_mass
					_node_p[ci] = c.node_p
				if propagate:
					exhaust.apply_valve(ci, c.exhaust_mdot, c.pipe_power())
					if resolve_reversion:
						reverse_kg_s += minf(c.exhaust_mdot, 0.0)
				if pipe_burns:
					# The pipe solver carries the unlit charge and burns it (deflagration, ExhaustGas): the older rule, which turned it into energy at the valve, would count the same fuel twice.
					if c.unlit_charge_kg > 0.0:
						exhaust.mark_unlit(ci, c.unlit_charge_kg, c.unlit_heat_j / c.unlit_charge_kg)
					c.backfire_j = 0.0
				# Instrumentation (t_19310ef6): capture the unlit handoff before it is zeroed; measurement only.
				var bf_hc_kg := c.unlit_charge_kg if backfire_log_enabled else 0.0
				var bf_hc_j := c.unlit_heat_j if backfire_log_enabled else 0.0
				unlit_kg_total += c.unlit_charge_kg
				unlit_j_total += c.unlit_heat_j
				c.unlit_charge_kg = 0.0
				c.unlit_heat_j = 0.0
				if backfire_log_enabled and bf_hc_kg > 0.0:
					_bf_log_hc(ci, bf_hc_kg, bf_hc_j, c, c.backfire_j > 0.0, overrun, spark_cut, cut)
				if c.backfire_j > 0.0:
					backfire_count += 1
					last_backfire_j = c.backfire_j
					_bf_log_event("valve", ci, c.backfire_j, bf_hc_kg, bf_hc_j, {
						"port_heat_k": c._port_heat, "gate_k": Cylinder.AUTO_IGNITE_K,
						"mix_k": 0.5 * (c.temp + c.exhaust_temp), "charge_temp_k": c.temp, "exhaust_temp_k": c.exhaust_temp,
						"lambda": c.last_lambda, "overrun": overrun, "spark_cut": spark_cut, "fuel_cut": cut})
					if propagate:
						exhaust.add_energy(ci, c.backfire_j * 0.05)
					c.backfire_j = 0.0
			if propagate:
				exhaust.set_record_audio(audio_enabled)
				exhaust.advance(sub_h)
				if resolve_reversion:
					_reversion.advance(reverse_kg_s, sub_h)
				if pipe_burns:
					_note_pipe_burn(exhaust.burned_j(), sub_h)
			if audio_enabled:
				if not propagate:
					_emit_live_exhaust(spec, sub_h, dphi, flow_step, monitor_ports or use_insert)
				if not use_airbox:
					var intake_mdot := 0.0
					for c in cylinders:
						intake_mdot += c.runner_q
					var rho := maxf(intake.pressure / (Cylinder.R * maxf(intake_temp, 200.0)), 0.2)
					# The legacy path attenuates the runner flow through the throttle.
					_emit_intake((intake_mdot / rho) / spec.cylinders * intake_mouth_coupling(spec, calibrated_throttle, intake.bypass_area), sub_h)
			intake.bypass_area = EngineAir.BYPASS_AREA * spec.displacement_cc / 149.2 * spec.idle_air_scale * idle_air
			intake.exhaust_pa = backpressure_pa()
			_note_air_draw(drawn / sub_h, sub_h, 2.0)
			_last_total_drawn = drawn / sub_h
			if coupled:
				intake.individual_book(_plate_mass, _bypass_mass, _drawn_each, _node_p, sub_h)
			elif itb:
				intake.individual_update(sub_h, calibrated_throttle, _drawn_each, rpm, running, _ram_speed())
			else:
				intake.manifold_update(sub_h, calibrated_throttle, drawn / sub_h, rpm, running, _ram_speed())
			if use_airbox:
				# Port flows were just booked by the throttle model. Convert
				# their sum to volume at the upstream acoustic reservoir.
				var demand := (intake.plate_inflow + intake.bypass_inflow) * Cylinder.R * Cylinder.T0 / Cylinder.P0
				var mouth_flow := _airbox_sound.advance(demand, sub_h)
				_emit_intake(mouth_flow / spec.cylinders, sub_h)
		gas *= 1.0 - knock_loss
		_gas_torque = gas
		_accumulate_cycle(gas - friction, step_deg, h, 720.0)
		torque_sum += gas - friction # shaft torque, what the crank delivers
		rpm = omega * 60.0 / TAU
	limiter_active = intake.limiter_cut
	torque = torque_sum / SUBSTEPS
	if _thermal != null:
		var wall_loss_end := 0.0
		for cylinder in cylinders:
			wall_loss_end += cylinder.wall_loss_j
		_advance_thermal(delta, wall_loss_end - wall_loss_start, spec)


# Two-stroke physics step: crankcase compression + cylinder combustion + expansion chamber
func _advance_two_stroke(delta: float, spec: EngineSpec, throttle: float, ignition: bool, starter_held: bool,
		clutch_held: bool, brake_held: bool, lambda: float) -> void:
	
	_update_controls(delta, clutch_held, brake_held)
	
	if not ignition or rpm < STALL_RPM:
		running = false
	elif rpm >= FIRE_RPM:
		running = true
	
	var inertia := spec.rotating_inertia()
	gear.gear_ratios = spec.gear_ratios
	var ratio := spec.primary_ratio * gear.ratio() * spec.final_drive
	var radius := tire_radius_m(spec)
	var h := delta / SUBSTEPS
	var torque_sum := 0.0
	
	_warm_fluids(delta, spec)
	var wall_loss_start := 0.0
	if _thermal != null:
		for cylinder in cylinders:
			cylinder.wall_temp_k = _thermal.wall_k
			wall_loss_start += cylinder.wall_loss_j
	var knock_limit := knock_limit_deg(fuel.octane, spec.compression_ratio) - coolant_knock_penalty_deg(coolant_c)
	knock_excess = maxf(spec.ignition_offset_deg - knock_limit, 0.0) if running else 0.0
	if running and knock_excess > 0.0 and not _knocking:
		knock_count += 1
	_knocking = running and knock_excess > 0.0
	var knock_loss := clampf(knock_excess / 5.0, 0.0, 1.0) * KNOCK_TORQUE_LOSS
	
	# Two-stroke: target lambda from spec map
	var calibrated_throttle := throttle
	var target_lambda := _fuel_lambda(spec, calibrated_throttle, delta) * lambda
	var intake_temp: float = _intake_charge_k() - (charge_cooling_k(fuel.latent, fuel.afr, target_lambda) if running else 0.0)
	
	# Friction: 2-stroke has less friction (no valve train) but more ring friction
	var friction := FRICTION_BASE * 0.7 + 2.0 * MAIN_BEARING_FRICTION + BALANCER_FRICTION + FRICTION_PER_RPM * rpm
	friction += spec.cylinders * FRICTION_PER_CYLINDER * (spec.bore_mm / 57.3) * 1.2
	friction += spec.crank_friction_nm * minf(rpm / 50.0, 1.0)
	friction *= oil_friction_scale(oil_c, spec.oil_operating_c)
	_friction_w = friction * rpm * TAU / 60.0

	# Ignition timing for 2-stroke: the same ECU idle loop as the four-stroke, so the engine holds its idle at a closed throttle
	var base_advance := EngineAir.spark_advance_deg(rpm)
	ecu.target_rpm = spec.idle_target_rpm
	ecu.update(h, rpm, throttle, running, spec, speed, clutch_pull, gear.gear, clutch_engage)
	var ign := 360.0 - (base_advance + spec.ignition_offset_deg + ecu.trim)
	
	for _i in SUBSTEPS:
		_update_limiter(h, effective_limiter_rpm(spec))
		# the ECU's closed-throttle overrun cut takes the fuel, as it does on the four-stroke: the idle loops hold what they learned
		# while it is on, on the assumption that the engine is not firing
		var fuel_cut := intake.limiter_cut or ecu.overrun()
		
		var net := _gas_torque
		if starter_held:
			var starter := spec.starter_torque_nm if spec.starter_torque_nm > 0.0 else STARTER_TORQUE * spec.displacement_cc / 150.0
			net += starter * clampf(1.0 - rpm / CRANK_RPM, 0.0, 1.0)
		net -= friction
		
		_advance_driveline(h, spec, net, inertia, ratio, radius)
		
		# Cylinder advance (360Â° cycle for 2-stroke)
		# Each cylinder fires every 360Â°
		var gas := 0.0
		var step_deg := 0.0
		var sub := maxi(1, ceili(h / TwoStrokeCylinder.STEP_DEG))
		var sub_h := h / sub
		
		var drawn: float = 0.0
		for _j in sub:
			backfire_log_t += sub_h # instrumentation clock (t_19310ef6)
			var dphi := omega * sub_h * 180.0 / PI
			step_deg += absf(dphi)
			for ci in cylinders.size():
				var c: RefCounted = cylinders[ci]
				# 2-stroke cylinder advance
				# the chamber (or pipe) this cylinder breathes into: its own pressure and temperature, as the four-stroke gets
				var ex_p := Cylinder.P0
				var ex_t := Cylinder.T0
				if exhaust != null:
					ex_p = exhaust.port_pressure(ci)
					ex_t = exhaust.port_temperature(ci)
				# the same rule as the four-stroke: the limiter cuts fuel at the ports, and the spark stays on so a
				# charge that was already fuelled is never left half-cut
				# the quickshifter and traction control cut the spark, as on the four-stroke
				var spark := running and not (ecu.quickshifter_cut_active() or _tc_cut)
				var res: Vector2 = c.advance(dphi, sub_h, intake.pressure, intake_temp, ign, running, fuel, target_lambda, spark, fuel_cut, ex_p, ex_t)
				# the two-stroke returns its work in J; the crank needs the mean torque, work per radian turned
				if dphi != 0.0:
					gas += res.x / deg_to_rad(absf(dphi)) / sub
				drawn += res.y
				
				if exhaust != null:
					exhaust.apply_valve(ci, c.exhaust_mdot, c.exhaust_power)
				# a two-stroke pops its chamber as well, and the pop is booked the same way
				if c.backfire_j > 0.0:
					backfire_count += 1
					last_backfire_j = c.backfire_j
					# Instrumentation (t_19310ef6): the two-stroke rule consumes its unlit fuel inside advance(),
					# so no handoff mass is exposed here; energy + gate state are recorded.
					_bf_log_event("two_stroke", ci, c.backfire_j, 0.0, 0.0, {
						"port_heat_k": c._port_heat, "gate_k": Cylinder.AUTO_IGNITE_K, "lambda": c.last_lambda})
					if exhaust != null:
						exhaust.add_energy(ci, c.backfire_j * 0.05)
					c.backfire_j = 0.0
			# the chambers and pipes move on one step, with every cylinder's flow in
			if exhaust != null:
				exhaust.set_record_audio(audio_enabled)
				exhaust.advance(sub_h)
		
		# Intake manifold update with 2-stroke crankcase pumping
		intake.bypass_area = EngineAir.BYPASS_AREA * spec.displacement_cc / 149.2 * spec.idle_air_scale * ecu.air_factor() * oil_friction_scale(oil_c, spec.oil_operating_c) # idle air, as the four-stroke
		intake.exhaust_pa = backpressure_pa()
		_note_air_draw(drawn / h, h, 1.0)
		intake.manifold_update(h, throttle, drawn / h, rpm, running, _ram_speed())
		
		gas *= 1.0 - knock_loss
		_gas_torque = gas
		_accumulate_cycle(gas - friction, step_deg, h, 360.0)
		torque_sum += gas - friction
	
	rpm = omega * 60.0 / TAU
	limiter_active = intake.limiter_cut
	torque = torque_sum / SUBSTEPS
	if _thermal != null:
		var wall_loss_end := 0.0
		for cylinder in cylinders:
			wall_loss_end += cylinder.wall_loss_j
		_advance_thermal(delta, wall_loss_end - wall_loss_start, spec)


# Volume flow into the intake valves since the last take, one sample per audio frame. The caller owns the array.
func take_intake_flow() -> PackedFloat32Array:
	var out := _intake_flow
	_intake_flow = PackedFloat32Array()
	return out


# One consumer per step. Only layout-free probes and the lab port monitor use raw flow.
func take_blowdown() -> PackedFloat32Array:
	if _pipe_feedback() or (_slip_on == null and uses_pipe_sound()):
		var tail: PackedFloat32Array = exhaust.take_flow()
		if _reversion != null and not _pipe_feedback():
			_reversion.add_to(tail)
		return tail
	var out := _blowdown
	_blowdown = PackedFloat32Array()
	return out


# Rebuild audio-only propagation paths without changing cylinder or exhaust physics.
func set_audio_layout(layout: ExhaustLayout, count: int) -> void:
	_audio_layout = layout
	_airbox_sound = null
	_slip_on = null
	if layout != null and layout.insert_area_m2 > 0.0:
		var silencer := SlipOnFlow.new()
		if silencer.configure(layout):
			_slip_on = silencer
	# the solver runs the same pipes the drawing shows, so the sound, the pressures and the picture agree
	if exhaust != null and layout != null:
		exhaust.build(layout.to_native_dict())
	_blowdown = PackedFloat32Array()
	_blowdown_left = 0.0
	_blowdown_last = 0.0
	_blowdown_x1 = 0.0
	_blowdown_y1 = 0.0
	var dt := physics_dt / maxi(1, ceili(physics_dt / Cylinder.MAX_FLOW_DT))
	_configure_runner_delays(dt, count)
	_reversion = null


func _emit_live_exhaust(spec: EngineSpec, sub_h: float, dphi: float, flow_step: float, port_flow: bool) -> void:
	# A 4,800 Hz stream of step averages loses the upper orders of a
	# 500 Hz firing pulse. Keep both halves for the port monitor.
	var split := port_flow and sub_h > 1.0 / 9600.0
	var audio_dt := sub_h * 0.5 if split else sub_h
	if _audio_layout != null and (_runner_dt != audio_dt or _runner_count != cylinders.size() or _runner_relative != port_flow):
		_configure_runner_delays(audio_dt, cylinders.size(), port_flow)
	var routed := _runner_delays.size() == cylinders.size()
	if routed and port_flow:
		if split:
			for ci in cylinders.size():
				var cylinder: Cylinder = cylinders[ci]
				_runner_delta[ci] = cylinder.exhaust_half_step_delta(dphi)
			var early := _route_exhaust_flow(-1) / spec.cylinders
			var late := _route_exhaust_flow(1) / spec.cylinders
			# At low speed both halves still carry the same valve
			# chatter at half the original gas rate. Retain its notch
			# until the kernel resolves independent half steps.
			var mean := 0.5 * (early + late)
			_gas_mean_y = _nyquist_notch(mean, _gas_mean_x, _gas_mean_y)
			_gas_mean_x = mean
			var correction := (_gas_mean_y - mean) * (1.0 - smoothstep(flow_step, 2.0 * flow_step, absf(dphi)))
			_emit_blowdown(early + correction, audio_dt)
			_emit_blowdown(late + correction, audio_dt)
		else:
			_emit_blowdown(_route_exhaust_flow() / spec.cylinders, audio_dt)
	else:
		var flow := _route_exhaust_flow() if routed else 0.0
		var blow_t := 0.0
		for c in cylinders:
			if not routed:
				flow += c.exhaust_mdot
			blow_t += c.exhaust_temp
		flow *= Cylinder.R * maxf(blow_t / maxf(cylinders.size(), 1), 250.0) / Cylinder.P0
		_emit_blowdown(flow / spec.cylinders, sub_h)


func _configure_runner_delays(dt: float, count: int, relative := false) -> void:
	_runner_relative = relative
	_gas_mean_x = 0.0
	_gas_mean_y = 0.0
	_runner_delays = PackedInt32Array()
	_runner_weights = PackedVector4Array()
	_runner_gain = PackedFloat32Array()
	_runner_history = PackedFloat32Array()
	_runner_head = 0
	_runner_dt = dt
	_runner_count = count
	if _audio_layout == null or count <= 0 or dt <= 0.0:
		return
	var pipes := _audio_layout.pipes
	var parents := PackedInt32Array()
	parents.resize(pipes.size())
	parents.fill(-1)
	for i in pipes.size():
		for feeder in pipes[i].feeders:
			if feeder < 0 or feeder >= i or parents[feeder] != -1:
				return
			parents[feeder] = i
	var primaries := PackedInt32Array()
	primaries.resize(count)
	primaries.fill(-1)
	for i in pipes.size():
		var pipe: ExhaustLayout.Pipe = pipes[i]
		if pipe.kind == "primary" and pipe.cyl >= 0 and pipe.cyl < count:
			if primaries[pipe.cyl] != -1:
				return
			primaries[pipe.cyl] = i
	var delays := PackedInt32Array()
	var weights := PackedVector4Array()
	var gains := PackedFloat32Array()
	var longest := 0
	var to_collector := relative and _slip_on != null and not monitor_ports
	for ci in count:
		var index := primaries[ci]
		if index < 0:
			return
		var length := 0.0
		var travel_s := 0.0
		var loss := 0.0
		var end_kind := ""
		while index >= 0:
			var pipe: ExhaustLayout.Pipe = pipes[index]
			end_kind = pipe.kind
			var segment := pipe.length_m()
			length += segment
			if not to_collector or pipe.kind in ["primary", "secondary"]:
				travel_s += segment / ExhaustIr.sound_speed(pipe.kind)
			if not to_collector and pipe.kind != "muffler" and pipe.kind != "catalyst":
				loss += segment * maxf(pipe.loss, 0.0)
			index = parents[index]
		if end_kind != "tail" or length <= 0.0 or length > 20.0:
			return
		# Rounding to a whole gas step collapsed all four ZX-25R paths to one
		# delay. Interpolate the history around the actual transit time with
		# four Lagrange taps. This preserves DC and the impulse time centroid.
		var steps := travel_s / dt
		var delay := maxi(0, floori(steps) - 1)
		var x := steps - delay
		weights.append(Vector4(
			-(x - 1.0) * (x - 2.0) * (x - 3.0) / 6.0,
			x * (x - 2.0) * (x - 3.0) / 2.0,
			-x * (x - 1.0) * (x - 3.0) / 2.0,
			x * (x - 1.0) * (x - 2.0) / 6.0))
		delays.append(delay)
		gains.append(exp(-0.2 * loss))
		longest = maxi(longest, delay)
	if relative and not to_collector:
		# The port monitor excludes common pipe travel and losses.
		# Keep just the differences, leaving one sample for the leading tap.
		var common: int = delays[0]
		var max_gain := 0.0
		for ci in count:
			common = mini(common, delays[ci])
			max_gain = maxf(max_gain, gains[ci])
		for ci in count:
			delays[ci] -= common
			gains[ci] /= maxf(max_gain, 1.0e-12)
		longest -= common
	_runner_stride = longest + 4
	_runner_delta.resize(count)
	_runner_history.resize(count * _runner_stride)
	_runner_delays = delays
	_runner_weights = weights
	_runner_gain = gains


func _route_exhaust_flow(half := 0) -> float:
	var flow := 0.0
	for ci in cylinders.size():
		var base := ci * _runner_stride
		var cylinder: Cylinder = cylinders[ci]
		var source := cylinder.exhaust_mdot
		if half != 0:
			source += half * _runner_delta[ci]
		if _runner_relative:
			# Q = mdot RT / p at the port. Use the upstream gas of this
			# valve step. The EGT sensor holds the last burn during fuel cut.
			var temp := cylinder.temp if source >= 0.0 else cylinder.port_gas_temp
			source *= Cylinder.R * temp / Cylinder.P0
		_runner_history[base + _runner_head] = source
		var read := _runner_head - _runner_delays[ci]
		if read < 0:
			read += _runner_stride
		var w := _runner_weights[ci]
		var q := 0.0
		for k in 4:
			q += _runner_history[base + read] * w[k]
			read -= 1
			if read < 0:
				read = _runner_stride - 1
		flow += q * _runner_gain[ci]
	_runner_head += 1
	if _runner_head == _runner_stride:
		_runner_head = 0
	return flow


func uses_pipe_sound() -> bool:
	return _pipe_feedback() or (exhaust != null and _audio_layout != null and not monitor_ports)


const NATIVE_LOOP_MIN_CYLINDERS := 4 # below this, packing the states into the loop costs more than it saves (singles 10% slower at 2400 Hz)
static var use_native_loop := true # tests switch this off to compare the C++ sub-step loop with the script one
static var _has_step_loop := ClassDB.class_exists("StepLoop") # an older library has none: the script loop runs


func _pipe_feedback() -> bool:
	return exhaust != null and not cylinders.is_empty() and ((exhaust_solver and _audio_layout != null and _pipe_answers) or cylinders[0] is TwoStrokeCylinder)


# The turbine's pressure ratio from the compressor's power per kilogram of exhaust (Turbine). Only a turbocharger has one: a blower, an electric
# compressor or an unboosted engine adds nothing, and below a boost of 1 the ratio is exactly 1 so those engines are unchanged.
func _update_turbine(h: float, spec: EngineSpec) -> void:
	var has_turbine := spec.max_boost_ratio > 1.0 and not spec.electric_compressor and not spec.mechanical_blower
	if not has_turbine or not running or intake.boost_ratio <= 1.0 or _carb_air_kg_s <= 0.0:
		turbine_pr = 1.0
		turbine_gauge_pa = 0.0
		return
	var hot := 0.0
	for c in cylinders:
		hot += c.exhaust_temp
	_turbine_t_k += (hot / maxf(cylinders.size(), 1) - _turbine_t_k) * clampf(h / BACKPRESSURE_TAU, 0.0, 1.0)
	var p_comp := _compressor_power_w(spec)
	var m_exh := _carb_air_kg_s * (1.0 + 1.0 / fuel.afr)
	turbine_pr = Turbine.pressure_ratio(p_comp, m_exh, maxf(_turbine_t_k, 400.0), spec.turbine_efficiency)
	turbine_gauge_pa = (turbine_pr - 1.0) * Cylinder.P0


# Shaft power that compresses the engine's air to the present boost. Without a stated efficiency it is the isentropic power, the least any compressor needs.
func _compressor_power_w(spec: EngineSpec) -> float:
	var eta_c := spec.compressor_efficiency if spec.compressor_efficiency > 0.0 and spec.compressor_efficiency <= 1.0 else 1.0
	var rise := Cylinder.T0 * (pow(maxf(intake.boost_ratio, 1.0), (EngineAir.GAMMA - 1.0) / EngineAir.GAMMA) - 1.0) / eta_c
	return maxf(_carb_air_kg_s, 0.0) * GasProperties.cp_air(Cylinder.T0) * rise


func backpressure_pa() -> float:
	if not _pipe_feedback():
		return Cylinder.P0 + backpressure_gauge_pa + turbine_gauge_pa
	var sum := 0.0
	for i in cylinders.size():
		sum += exhaust.port_pressure(i)
	return sum / cylinders.size() + turbine_gauge_pa


# Charge temperature leaving the compressor and intercooler. An older native library (the Android build is rebuilt separately) has no such property, and
# then the charge is ambient, as it was before the charge loop existed; the explicit type also keeps the script compiling against that library.
func _intake_charge_k() -> float:
	var charge: float = float(intake.get("charge_temp_k")) if "charge_temp_k" in intake else EngineAir.T0
	if last_spec != null and last_spec.effective_ram_air_recovery() > 0.0:
		var v := _ride_speed()
		charge += v * v / (2.0 * 1005.0) # air brought to rest against the bike warms: T0 = T + v^2 / 2cp
	return charge


# The speed of the air at the duct mouth: none on a dyno, where the bike stands still.
func _ride_speed() -> float:
	return speed if cell_mass_kg <= 0.0 else 0.0


# The intake models (script and native) recover a fixed share of 0.5*rho*v^2, so the spec's own share goes in as an equivalent speed.
# shortcut: needs no native rebuild; give the models a recovery argument when the native library is next rebuilt.
func _ram_speed() -> float:
	return 0.0 if last_spec == null else _ride_speed() * sqrt(last_spec.effective_ram_air_recovery() / EngineAir.RAM_AIR_RECOVERY)


# The share of the valve-side intake pulsation that reaches the intake mouth, where the intake sound is radiated: the open area of the
# throttle plates and the idle bypass over the throttle bore, so 1 wide open and about 0 closed (plate area follows the manifold model's
# 1 - cos law). The valve-side flow (what the runner carries) is the pulse source, but the mouth is separated from it by the throttle: a
# closed plate passes almost none of the pulsation out, so a runner that rings against a closed throttle is not heard. Before this
# the whole valve-side flow was played whatever the throttle, so the runner's resonance (about 440 Hz for the R1M's runner, with
# harmonics) was audible as a steady tone at every closed throttle.
static func intake_mouth_coupling(spec: EngineSpec, throttle: float, bypass_area_m2: float) -> float:
	var inlet := PI * pow(maxf(spec.throttle_bore_mm, 1.0) * 0.0005, 2.0) * maxi(spec.throttle_count, 1) * maxf(spec.intake_area_scale, 0.01)
	var plate := inlet * (1.0 - cos(clampf(throttle, 0.0, 1.0) * PI / 2.0))
	return clampf((plate + maxf(bypass_area_m2, 0.0)) / inlet, 0.0, 1.0)


var _intake_last := 0.0 # the previous step's flow, the start of the next ramp
var _blowdown_last := 0.0
var _intake_x1 := 0.0 # notch filter memory: the last input and output of each flow
var _intake_y1 := 0.0
var _blowdown_x1 := 0.0
var _blowdown_y1 := 0.0
# The exhaust (and intake) flow of a cylinder alternates from one emitted step to the next while a valve is open: a period-2 numerical chatter in
# the explicit valve-flow update, which sits at half the emission rate (2.4 kHz at 4,800 emitted steps/s) and plays as a cricket-like tone
# chirping at the firing rate. It moves up with the step rate (so it is inaudible at 28,800 steps/s) and is not an engine sound. This notch
# takes out exactly that frequency (zero at half the step rate, 150 Hz wide at 4,800 steps/s, unity gain elsewhere); the chatter itself is
# still in the solver.
const NYQUIST_NOTCH_RHO := 0.9


# y[n] = (1 + rho) / 2 x (x[n] + x[n-1]) - rho x y[n-1]: a zero at half the sampling rate, a pole just inside it, gain 1 at DC.
static func _nyquist_notch(x: float, x1: float, y1: float) -> float:
	return 0.5 * (1.0 + NYQUIST_NOTCH_RHO) * (x + x1) - NYQUIST_NOTCH_RHO * y1


func _emit_intake(volume_flow: float, dt: float) -> void:
	_intake_audio_left += dt
	var count := int(_intake_audio_left * ExhaustGas.AUDIO_RATE)
	if count <= 0:
		return
	count = mini(count, 4096)
	_intake_audio_left -= float(count) / ExhaustGas.AUDIO_RATE
	# ramp from the last step's flow to this one's instead of holding it: a held value is a staircase at the physics step rate, which
	# plays as a tone at that rate (2.4 kHz at 2,400 steps/s) chirping with every pulse
	var filtered := _nyquist_notch(volume_flow, _intake_x1, _intake_y1)
	_intake_x1 = volume_flow
	_intake_y1 = filtered
	var at := _intake_flow.size()
	_intake_flow.resize(at + count) # one growth instead of an append per audio sample
	for i in count:
		_intake_flow[at + i] = lerpf(_intake_last, filtered, float(i + 1) / float(count))
	_intake_last = filtered


func _emit_blowdown(volume_flow: float, dt: float) -> void:
	_blowdown_left += dt
	var count := int(_blowdown_left * ExhaustGas.AUDIO_RATE)
	if count <= 0:
		return
	count = mini(count, 4096)
	_blowdown_left -= float(count) / ExhaustGas.AUDIO_RATE
	# ramp from the last step's flow to this one's instead of holding it (see _emit_intake), after the Nyquist notch
	var filtered := _nyquist_notch(volume_flow, _blowdown_x1, _blowdown_y1)
	_blowdown_x1 = volume_flow
	_blowdown_y1 = filtered
	var use_insert := _slip_on != null and not monitor_ports
	for i in count:
		var flow := lerpf(_blowdown_last, filtered, float(i + 1) / float(count))
		if use_insert:
			# Runner monitor samples are means. Both valves feed one collector.
			flow = _slip_on.advance(flow * cylinders.size())
		_blowdown.append(flow)
	_blowdown_last = filtered


# The CBR250RR preset supplies its N04 flash through EngineSpec.  Only values
# whose layout and meaning are verified are allowed to affect live physics.
func _sync_ecu_calibration(spec: EngineSpec) -> void:
	var path := spec.ecu_binary
	if path == _ecu_binary_path:
		return
	_ecu_binary_path = path
	_ecu_limiter_rpm = 0.0
	_ecu_calibration = {}
	_clear_ecu_calibration_cache()
	_ecu_calibration_status = "No ECU calibration loaded" if path.is_empty() else "ECU calibration unavailable"
	if path.is_empty():
		return
	var parser := ECUBinaryParser.new()
	if not parser.load_binary(path):
		_ecu_calibration_status = parser.get_error()
		return
	var data := parser.parse_all()
	if data.is_empty():
		_ecu_calibration_status = "ECU calibration contains no decoded tables"
		return
	var limiter: Array = data.get("limiter_1", [])
	if limiter.is_empty() or int(limiter[0]) <= 0:
		_ecu_calibration_status = "ECU calibration has no verified primary limiter"
		return
	_ecu_limiter_rpm = float(limiter[0])
	_ecu_calibration = data
	_prepare_ecu_calibration_cache()
	_ecu_calibration_status = parser.get_layout() + ": verified limiter %.0f RPM (raw maps diagnostic only)" % _ecu_limiter_rpm


# A user-selected lower redline remains a valid safety limit.  The verified
# ECU value prevents the CBR250RR from revving past the flash's fuel/spark cut.
func effective_limiter_rpm(spec: EngineSpec) -> float:
	if _ecu_limiter_rpm > 0.0:
		return minf(spec.redline_rpm, _ecu_limiter_rpm)
	return spec.redline_rpm


func ecu_calibration_status() -> String:
	return _ecu_calibration_status


func _clear_ecu_calibration_cache() -> void:
	_ecu_rpm_axis = []
	_ecu_tps_axis = []
	_ecu_map_axis = []
	_ecu_ignition_map = []
	_ecu_fuel_lambda_map = []
	_ecu_torque_caps = []
	_ecu_tbw_maps = []
	_ecu_speed_limit_kmh = 0.0


# The source dump has 10 ignition maps and several raw limiter tables. Their
# values do not change while a binary is selected, so blend/normalize once at
# load time instead of re-scanning them in every 1/1200-second physics step.
func _prepare_ecu_calibration_cache() -> void:
	_ecu_rpm_axis = _ecu_calibration.get("rpm_axis", [])
	_ecu_tps_axis = _ecu_calibration.get("tps_axis", [])
	_ecu_map_axis = _ecu_calibration.get("map_axis", [])
	if _ecu_rpm_axis.is_empty() or _ecu_tps_axis.is_empty() or _ecu_map_axis.is_empty():
		return
	for gear_number in range(1, 7):
		var raw_tbw: Array = _ecu_calibration.get("tbw_sport_" + str(gear_number), [])
		var normalized_tbw: Array = []
		if not raw_tbw.is_empty():
			var full := maxf(float(raw_tbw[raw_tbw.size() - 1]), 0.001)
			for value in raw_tbw:
				normalized_tbw.append(clampf(float(value) / full, 0.0, 1.0))
		_ecu_tbw_maps.append(normalized_tbw)
	var raw_torque: Array = _ecu_calibration.get("torque_limiter_gear", [])
	for gear_index in range(6):
		var cap: Array = []
		var maximum := 0.0
		for row in raw_torque:
			if row is Array and row.size() > gear_index:
				var value := float(row[gear_index])
				cap.append(value)
				maximum = maxf(maximum, value)
		for index in cap.size():
			cap[index] = cap[index] / maxf(maximum, 0.001)
		_ecu_torque_caps.append(cap)
	var source_fuel: Array = _ecu_calibration.get("fuel_5_tps_rpm", [])
	if not source_fuel.is_empty():
		var full_fuel_row: Array = source_fuel[source_fuel.size() - 1]
		for row in source_fuel:
			var lambda_row: Array = []
			for column in row.size():
				var pulse := float(row[column])
				var full_pulse := float(full_fuel_row[column])
				lambda_row.append(clampf(full_pulse / maxf(pulse, 0.001), 0.85, 1.20))
			_ecu_fuel_lambda_map.append(lambda_row)
	var map_rows := _ecu_map_axis.size()
	var map_columns := _ecu_rpm_axis.size()
	for row_index in map_rows:
		var average_row: Array = []
		for column_index in map_columns:
			var sum := 0.0
			var count := 0
			for map_id in range(1, 6):
				for cylinder in range(1, 3):
					var map: Array = _ecu_calibration.get("ign_%d_cyl%d" % [map_id, cylinder], [])
					if map.size() > row_index and map[row_index].size() > column_index:
						sum += float(map[row_index][column_index])
						count += 1
			average_row.append(sum / count if count > 0 else 0.0)
		_ecu_ignition_map.append(average_row)
	for key in ["speed_limiter_1", "speed_limiter_2"]:
		for value in _ecu_calibration.get(key, []):
			if float(value) > 0.0:
				_ecu_speed_limit_kmh = float(value) if _ecu_speed_limit_kmh <= 0.0 else minf(_ecu_speed_limit_kmh, float(value))


# The verified K64 maps use a 0..661 throttle sensor and a roughly 0..594
# intake-pressure sensor. The tables' selecting conditions are not documented,
# so the five available maps are blended instead of claiming a false factory
# map-switch rule. Every output is clamped to a safe physical range.
func ecu_throttle(throttle: float) -> float:
	if _ecu_tbw_maps.is_empty() or gear.gear < 1 or gear.gear > 6:
		return clampf(throttle, 0.0, 1.0)
	var table: Array = _ecu_tbw_maps[gear.gear - 1]
	if table.is_empty():
		return clampf(throttle, 0.0, 1.0)
	return _interpolate_index(table, throttle)


func ecu_torque_throttle_cap() -> float:
	if _ecu_torque_caps.is_empty() or gear.gear < 1 or gear.gear > 6:
		return 1.0
	var values: Array = _ecu_torque_caps[gear.gear - 1]
	if values.is_empty() or values.size() != _ecu_rpm_axis.size():
		return 1.0
	return clampf(_interpolate_axis(values, _ecu_rpm_axis, rpm), 0.0, 1.0)


func ecu_fuel_lambda_multiplier(throttle: float) -> float:
	if _ecu_fuel_lambda_map.is_empty() or _ecu_tps_axis.is_empty() or _ecu_rpm_axis.is_empty():
		return 1.0
	var tps := clampf(throttle, 0.0, 1.0) * float(_ecu_tps_axis[_ecu_tps_axis.size() - 1])
	return _interpolate_2d(_ecu_fuel_lambda_map, _ecu_rpm_axis, _ecu_tps_axis, rpm, tps)


func ecu_ignition_advance_deg(base_advance: float) -> float:
	if _ecu_ignition_map.is_empty() or _ecu_map_axis.is_empty() or _ecu_rpm_axis.is_empty():
		return base_advance
	var map_raw := clampf(intake.pressure / Cylinder.P0 * float(_ecu_map_axis[_ecu_map_axis.size() - 1]), float(_ecu_map_axis[0]), float(_ecu_map_axis[_ecu_map_axis.size() - 1]))
	return clampf(_interpolate_2d(_ecu_ignition_map, _ecu_rpm_axis, _ecu_map_axis, rpm, map_raw), -10.0, 55.0)


func ecu_speed_limited() -> bool:
	return _ecu_speed_limit_kmh > 0.0 and speed * 3.6 >= _ecu_speed_limit_kmh


static func _interpolate_index(values: Array, fraction: float) -> float:
	if values.is_empty():
		return 0.0
	var position := clampf(fraction, 0.0, 1.0) * float(values.size() - 1)
	var left := int(floor(position))
	var right := mini(left + 1, values.size() - 1)
	return lerpf(float(values[left]), float(values[right]), position - left)


static func _interpolate_axis(values: Array, axis: Array, value: float) -> float:
	if values.is_empty() or values.size() != axis.size():
		return 0.0
	if value <= float(axis[0]):
		return float(values[0])
	if value >= float(axis[axis.size() - 1]):
		return float(values[values.size() - 1])
	for i in range(axis.size() - 1):
		var lo := float(axis[i])
		var hi := float(axis[i + 1])
		if value <= hi:
			return lerpf(float(values[i]), float(values[i + 1]), (value - lo) / (hi - lo))
	return float(values[values.size() - 1])


static func _interpolate_2d(table: Array, x_axis: Array, y_axis: Array, x: float, y: float) -> float:
	if table.is_empty() or x_axis.is_empty() or y_axis.is_empty():
		return 0.0
	var x_left := _axis_lower_index(x_axis, x)
	var y_lower := _axis_lower_index(y_axis, y)
	var x_right := mini(x_left + 1, x_axis.size() - 1)
	var y_upper := mini(y_lower + 1, y_axis.size() - 1)
	var x0 := float(x_axis[x_left])
	var x1 := float(x_axis[x_right])
	var y0 := float(y_axis[y_lower])
	var y1 := float(y_axis[y_upper])
	var fx := 0.0 if x1 == x0 else clampf((x - x0) / (x1 - x0), 0.0, 1.0)
	var fy := 0.0 if y1 == y0 else clampf((y - y0) / (y1 - y0), 0.0, 1.0)
	var v00 := float(table[y_lower][x_left])
	var v01 := float(table[y_lower][x_right])
	var v10 := float(table[y_upper][x_left])
	var v11 := float(table[y_upper][x_right])
	return lerpf(lerpf(v00, v01, fx), lerpf(v10, v11, fx), fy)


static func _axis_lower_index(axis: Array, value: float) -> int:
	if value <= float(axis[0]):
		return 0
	var last := axis.size() - 1
	if value >= float(axis[last]):
		return maxi(last - 1, 0)
	for index in range(last):
		if value <= float(axis[index + 1]):
			return index
	return maxi(last - 1, 0)


# Timed ignition cut: at the redline the spark is held off for LIMITER_CUT_TIME, then tried again.
func _update_limiter(dt: float, redline: float) -> void:
	if _limiter_time > 0.0:
		_limiter_time -= dt
	elif rpm >= redline:
		_limiter_time = LIMITER_CUT_TIME
	intake.limiter_cut = _limiter_time > 0.0


# Builds one Cylinder per cylinder, each started at its own firing angle. Rebuilt only when the geometry changes.
func _build_cylinders(spec: EngineSpec) -> void:
	var is_two_stroke := spec.stroke_type == "two_stroke"
	var key := "%s|%d|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s" % [is_two_stroke, spec.cylinders, spec.bore_mm, spec.stroke_mm, spec.compression_ratio, spec.twin_pin_deg, spec.crossplane, spec.rod_ratio, spec.header, str(FiringOrders.for_spec(spec)), str([spec.intake_centre_deg, spec.intake_duration_deg, spec.intake_lift_mm, spec.exhaust_centre_deg, spec.exhaust_duration_deg, spec.exhaust_lift_mm, spec.cam_lobe_profile, spec.intake_lobe_profile, spec.exhaust_lobe_profile, spec.intake_open_ramp_deg, spec.intake_close_ramp_deg, spec.exhaust_open_ramp_deg, spec.exhaust_close_ramp_deg, spec.intake_duration_050_deg, spec.exhaust_duration_050_deg]), str([spec.intake_valve_mm, spec.exhaust_valve_mm, spec.intake_seat_mm, spec.exhaust_seat_mm, spec.runner_length_m, spec.runner_bore_mm, spec.wall_heat_scale, spec.valve_cd, spec.valves_per_cylinder])]
	key += "|%s" % spec.sequential_start
	key += "|" + spec.layout
	if key == _cyl_key:
		return
	_cyl_key = key
	starter_motor.reset()
	_start_idle_rpm = 0.0
	_sync_remaining_deg = 0.0
	_start_air_active = false
	_idle_speed = 0.0
	_idle_lead = 0.0
	var fire := FiringOrders.for_spec(spec)
	cylinders.clear()
	_compression_ratio = spec.compression_ratio
	for i in spec.cylinders:
		if is_two_stroke:
			var c := TwoStrokeCylinder.new()
			c.setup(spec)
			c.start_at(-fire[i])
			cylinders.append(c)
		else:
			var c := Cylinder.new()
			# Deterministic replays, independent combustion draws per cylinder.
			c.ccv_seed = (Cylinder.CCV_SEED_DEFAULT + i * 0x9E3779B9) & 0xffffffff
			c.setup(spec.bore_mm, spec.stroke_mm, spec.compression_ratio, spec.reciprocating_kg(), spec.rod_over_crank_radius())
			c.set_cams(spec)
			c.start_at(-fire[i])
			cylinders.append(c)
	exhaust = ExhaustNative.new()
	exhaust.build((_audio_layout if _audio_layout != null else ExhaustLayout.build(spec)).to_native_dict())


# Cold oil shears harder. At and above the operating temperature the scale is 1, which is the friction the dyno was calibrated with.
static func oil_friction_scale(oil_temp_c: float, operating_c: float) -> float:
	if oil_temp_c >= operating_c - 0.5:
		return 1.0
	return 1.0 + 0.8 * (operating_c - oil_temp_c) / maxf(operating_c - 20.0, 1.0)


# Degrees the knock margin loses once the coolant is hotter than 95 Â°C. None at a normal 90 Â°C operating point.
static func coolant_knock_penalty_deg(coolant_temp_c: float) -> float:
	return maxf(coolant_temp_c - 95.0, 0.0) * 0.04


# Sets the oil temperature by hand: ambient for a cold start in the game, operating for a dyno pull.
func set_oil_temperature(temp_c: float, spec: EngineSpec) -> void:
	coolant_c = minf(temp_c, spec.coolant_temp_c)
	_thermal = null # rebuilt from these temperatures
	_thermal_key = ""
	radiator_fan_on = false
	_fluids_set = true
	oil_c = temp_c


# First-order warm-up. Combustion heat only counts while the fluid is still below its operating temperature, so a hot start stays put.
func _warm_fluids(dt: float, spec: EngineSpec) -> void:
	if not _fluids_set:
		oil_c = spec.oil_temp_c
		coolant_c = spec.coolant_temp_c
		_fluids_set = true
	var burn_w := fuel_flow * 0.001 * fuel.lhv
	if spec.oil_thermal_enabled():
		var oil_g := spec.oil_cooler_conductance_w_k
		if spec.oil_flow_lpm > 0.0:
			# 850 kg/m3 and 2000 J/(kg K) for the oil; its film in the cooler is about the flow's own capacity rate over 10 (ESTIMATE)
			var oil_w_k := spec.oil_flow_lpm / 60000.0 * 850.0 * 2000.0 * clampf(rpm / spec.redline_rpm, 0.0, 1.0)
			oil_g += Cooling.core_conductance(spec.oil_cooler_core_mm, Cooling.face_speed(_cooling_air_ms(), false), oil_w_k, 0.1 * oil_w_k)
		oil_c = OilThermal.step(oil_c, _friction_w * (1.0 - Cooling.PISTON_FRICTION_SHARE if _thermal != null else 1.0), spec.oil_heat_capacity_j_k, oil_g, spec.ambient_temp_k - 273.15, dt)
	else:
		var oil_gap := maxf(spec.oil_operating_c - oil_c, 0.0)
		oil_c = minf(oil_c + (oil_gap / 80.0 + (burn_w * 0.000015 if oil_gap > 0.0 else 0.0)) * dt, spec.oil_operating_c)
	if _thermal == null:
		var cool_gap := maxf(spec.coolant_operating_c - coolant_c, 0.0)
		coolant_c = minf(coolant_c + (cool_gap / 50.0 + (burn_w * 0.00002 if cool_gap > 0.0 else 0.0)) * dt, spec.coolant_operating_c)


func _prepare_thermal(spec: EngineSpec) -> void:
	var values := [spec.wall_heat_capacity_j_k, spec.coolant_heat_capacity_j_k, spec.wall_coolant_conductance_w_k, spec.radiator_conductance_w_k]
	if not spec.thermal_balance_enabled():
		if _thermal != null:
			for cylinder in cylinders:
				if cylinder is Cylinder:
					cylinder.wall_temp_k = Cylinder.WALL_TEMP
				elif cylinder is TwoStrokeCylinder:
					cylinder.wall_temp_k = TwoStrokeCylinder.WALL_TEMP
		_thermal = null
		_thermal_key = ""
		return
	var key := str(values)
	if _thermal == null or key != _thermal_key:
		var coolant_k := (coolant_c if _fluids_set else spec.coolant_temp_c) + 273.15
		var wall_k: float = _thermal.wall_k if _thermal != null else coolant_k
		_thermal = ThermalBalance.new(values[0], values[1], wall_k, coolant_k)
		_thermal_key = key


func _advance_thermal(dt: float, gas_heat_j: float, spec: EngineSpec) -> void:
	if _thermal == null:
		return
	if spec.oil_thermal_enabled():
		gas_heat_j += _friction_w * Cooling.PISTON_FRICTION_SHARE * dt
	_thermal.advance(dt, gas_heat_j, spec.wall_coolant_conductance_w_k, _radiator_w_k(spec), spec.ambient_temp_k)
	if spec.oil_coolant_conductance_w_k > 0.0 and spec.oil_thermal_enabled():
		var oil_j := Cooling.exchange_j(oil_c, spec.oil_heat_capacity_j_k, _thermal.coolant_k - 273.15, spec.coolant_heat_capacity_j_k, spec.oil_coolant_conductance_w_k, dt)
		oil_c -= oil_j / spec.oil_heat_capacity_j_k
		_thermal.coolant_k += oil_j / spec.coolant_heat_capacity_j_k
	coolant_c = _thermal.coolant_k - 273.15


# Thermostat, pump and air together: the radiator's conductance this step, W/K.
func _radiator_w_k(spec: EngineSpec) -> float:
	if not spec.radiator_sized():
		return spec.radiator_conductance_w_k
	radiator_fan_on = coolant_c > float(spec.radiator_fan_c[0 if radiator_fan_on else 1])
	var opening := clampf(inverse_lerp(float(spec.thermostat_c[0]), float(spec.thermostat_c[1]), coolant_c), 0.0, 1.0)
	# 1040 kg/m3 and 3600 J/(kg K) for a half glycol mix; a stopped pump still leaves a little thermosiphon flow (ESTIMATE)
	var water_w_k := spec.coolant_flow_lpm / 60000.0 * 1040.0 * 3600.0 * clampf(rpm / spec.redline_rpm, 0.02, 1.0) * opening
	return Cooling.core_conductance(spec.radiator_core_mm, Cooling.face_speed(_cooling_air_ms(), radiator_fan_on), water_w_k)


# The air meeting the radiator: the ride, or the cell's fan on the dyno.
func _cooling_air_ms() -> float:
	return Cooling.CELL_FAN_MS if cell_mass_kg > 0.0 else absf(speed)


# How far the ignition can be advanced past the stock map before the engine knocks, degrees.
static func knock_limit_deg(octane: float, compression_ratio: float) -> float:
	return KNOCK_BASE_DEG + KNOCK_PER_OCTANE_DEG * (octane - 95.0) - KNOCK_PER_CR_DEG * (compression_ratio - 10.0)


# Kelvin the intake air cools by when fuel evaporates in it, at this mixture.
static func charge_cooling_k(latent: float, afr: float, lambda: float) -> float:
	return CHARGE_EVAP_FRACTION * latent / (afr * lambda) / Cylinder.CP


static func clutch_grip(pull: float) -> float:
	return clampf((CLUTCH_BITE_END - pull) / (CLUTCH_BITE_END - CLUTCH_BITE_START), 0.0, 1.0)


# Most torque the clutch pack can carry when fully engaged, NÂ·m. About 25 NÂ·m with the estimates above.
# If gearbox_load is negative (engine braking), apply slipper clutch reduction.
func clutch_capacity(spec: EngineSpec, drive_load: float = 0.0) -> float:
	var base := maxf(CLUTCH_MU * CLUTCH_SPRING_N * CLUTCH_MEAN_R * CLUTCH_FACES, spec.displacement_cc * CLUTCH_NM_PER_CC * CLUTCH_SAFETY_FACTOR)
	if spec.clutch_capacity_nm > 0.0:
		base = spec.clutch_capacity_nm
	if drive_load < 0.0 and spec.slipper_clutch:
		return base * clampf(spec.slipper_ramp, 0.0, 1.0)
	return base


# A trailing one-cycle mean of a torque: the clutch hands over pulses that swing sign with every firing. Over fixed back-to-back
# cycles a short ignition cut can straddle two and never show as a full one, so the window moves in eighths of a cycle.
class CycleMean:
	var value := 0.0
	var _sum := 0.0
	var _deg := 0.0
	var _bins: Array[Vector2] = [] # x = N·m·deg, y = deg

	func add(torque_nm: float, degrees: float, cycle_degrees: float) -> void:
		if degrees <= 0.0:
			value = torque_nm
			return
		_sum += torque_nm * degrees
		_deg += degrees
		if _deg < cycle_degrees / 72.0:
			return
		_bins.push_back(Vector2(_sum, _deg))
		_sum = 0.0
		_deg = 0.0
		var total := Vector2.ZERO
		for bin in _bins:
			total += bin
		while total.y - _bins[0].y >= cycle_degrees:
			total -= _bins.pop_front()
		if total.y >= cycle_degrees:
			value = (total.x - _bins[0].x * (total.y - cycle_degrees) / _bins[0].y) / cycle_degrees # of the oldest bin, only the part inside the cycle


static func clutch_transfer_torque(free_omega: float, free_speed: float, inertia: float, vehicle_mass: float,
		ratio: float, radius: float, capacity: float, dt: float, stiffness: float = INF) -> float:
	if ratio <= 0.0 or capacity <= 0.0 or dt <= 0.0:
		return 0.0
	var drive := ratio / radius
	var slip := free_omega - free_speed * drive
	var efficiency := DRIVE_EFFICIENCY if slip >= 0.0 else 1.0 / DRIVE_EFFICIENCY
	var inverse_inertia := 1.0 / inertia + drive * drive * efficiency / vehicle_mass
	return clampf(slip / (dt * inverse_inertia + (1.0 / stiffness if is_finite(stiffness) and stiffness > 0.0 else 0.0)), -capacity, capacity)


func _advance_driveline(dt: float, spec: EngineSpec, net: float, inertia: float, ratio: float, radius: float) -> void:
	var mass := cell_mass_kg if cell_mass_kg > 0.0 else spec.road_mass_kg()
	var effective_mass := mass + spec.wheel_equivalent_kg()
	var shaft_inertia := maxf(spec.gearbox_input_inertia_kgm2, 0.000001)
	var shaft_drive := spec.final_drive * gear.ratio() / radius if gear.gear > 0 and radius > 0.0 else 0.0
	if not _input_gear_initialized:
		if shaft_drive > 0.0:
			gearbox_input_omega = speed * shaft_drive
		_input_gear_initialized = true
	elif gear.gear != _input_previous_gear and shaft_drive > 0.0:
		# Dog engagement shares momentum between the input shaft and the wheel; the lost energy is shift impact.
		speed = maxf((effective_mass * speed + shaft_inertia * shaft_drive * gearbox_input_omega) / (effective_mass + shaft_inertia * shaft_drive * shaft_drive), 0.0)
		gearbox_input_omega = speed * shaft_drive
	_input_previous_gear = gear.gear
	if shaft_drive > 0.0:
		effective_mass += shaft_inertia * shaft_drive * shaft_drive
	var road_load := 0.0 if cell_mass_kg > 0.0 else road_resistance(speed, mass, spec.drag_area_m2) + extra_rolling * mass * GRAVITY
	var brake_force := _brake_force(dt, spec, radius)
	var free_speed := maxf(speed - (road_load + brake_force + cell_load_n) * dt / effective_mass, 0.0)
	var free_omega := maxf(omega + net / inertia * dt, 0.0)
	if ecu.is_launch_active() and ratio > 0.0:
		if clutch_pull > 0.5:
			clutch_engage = 0.0
		else:
			# The system closes the clutch itself: a steady rate for the engagement, plus a term that opens it again the
			# moment the engine falls below the launch target. With the error term alone the clutch only closed while the
			# engine sat above the target, so a launch that actually holds the target would never get the clutch home.
			var target_omega := ecu.get_launch_target_rpm() * TAU / 60.0
			var rpm_err := (omega - target_omega) / maxf(target_omega, 1.0)
			# close steadily; back off only if the engine is dragged well under the target
			var rate := LAUNCH_CLOSE_RATE
			if rpm_err < -LAUNCH_SAG_TOLERANCE:
				rate = LAUNCH_CLUTCH_GAIN * (rpm_err + LAUNCH_SAG_TOLERANCE)
			clutch_engage = clampf(clutch_engage + rate * dt, 0.0, 1.0)
	var cap := clutch_capacity(spec, gearbox_load) * clutch_engage * clutch_engage
	var transfer := clutch_transfer_torque(free_omega, free_speed, inertia, effective_mass, ratio, radius, cap, dt, CLUTCH_STIFFNESS)
	if gear.gear == 0 and spec.primary_ratio > 0.0 and dt > 0.0:
		var primary := spec.primary_ratio
		gearbox_input_omega = move_toward(gearbox_input_omega, 0.0, maxf(spec.gearbox_input_drag_nm, 0.0) * dt / shaft_inertia)
		var slip := free_omega - gearbox_input_omega * primary
		var inverse_inertia := 1.0 / inertia + primary * primary / shaft_inertia
		transfer = clampf(slip / (dt * inverse_inertia + 1.0 / CLUTCH_STIFFNESS), -cap, cap)
		transfer = clampf(transfer, -gearbox_input_omega * shaft_inertia / (primary * dt), free_omega * inertia / dt)
		gearbox_input_omega = maxf(gearbox_input_omega + transfer * primary * dt / shaft_inertia, 0.0)
	_gearbox_transfer = transfer
	# The clutch hands over a torque that swings sign with every firing event, so the sub-step value is not a load
	# anybody could shift against: at 4,270 rpm it reads +62, -87, -5 NÂ·m on three consecutive steps of one frame.
	# What the rider and the slipper feel is the mean over one engine cycle, so that is what gearbox_load publishes,
	# accumulated over the same 720 deg (360 deg two-stroke) window _accumulate_cycle uses for the crank torque.
	var degrees := dt * maxf(rpm, 0.0) * 6.0
	var cycle_degrees := 360.0 if spec.stroke_type == "two_stroke" else 720.0
	# what the drive would push into a gripping tyre; it decides wheelspin, and is not what the dogs feel once the wheel spins
	_drive_demand.add(transfer, degrees, cycle_degrees)
	var efficiency := DRIVE_EFFICIENCY if transfer >= 0.0 else 1.0 / DRIVE_EFFICIENCY
	var speed_before := speed
	# the decision uses the cycle-mean clutch torque (gearbox_load), not this step's firing pulse: the wheels and the vehicle's inertia
	# filter the pulses, so the tyre carries the mean
	var demand := _drive_demand.value
	var mean_force := demand * ratio / radius * (DRIVE_EFFICIENCY if demand >= 0.0 else 1.0 / DRIVE_EFFICIENCY)
	if _axle_slipping(spec, gear.gear > 0, mean_force, mass, radius):
		# the tyres cannot carry the drive: the wheels run at their own speeds and the clutch works against the carrier, not the road
		var wheel_mass := 2.0 * axle.inertia_kgm2 / (radius * radius) + shaft_inertia * shaft_drive * shaft_drive
		var carrier_speed := axle.carrier_omega() * radius
		transfer = clutch_transfer_torque(free_omega, carrier_speed, inertia, wheel_mass, ratio, radius, cap, dt, CLUTCH_STIFFNESS)
		efficiency = DRIVE_EFFICIENCY if transfer >= 0.0 else 1.0 / DRIVE_EFFICIENCY
		var tyre_force := axle.advance(dt, speed, transfer * ratio * efficiency)
		omega = maxf(free_omega - transfer * dt / inertia, 0.0)
		speed = maxf(free_speed + tyre_force * dt / effective_mass, 0.0)
		gearbox_input_omega = axle.carrier_omega() * spec.final_drive * gear.ratio()
	else:
		omega = maxf(free_omega - transfer * dt / inertia, 0.0)
		speed = maxf(free_speed + transfer * ratio / radius * efficiency * dt / effective_mass, 0.0)
		if gear.gear > 0:
			gearbox_input_omega = speed / radius * spec.final_drive * gear.ratio()
	_clutch_load.add(transfer, degrees, cycle_degrees)
	gearbox_load = _clutch_load.value
	_update_traction_control(dt, spec, radius)
	_accel_est += ((speed - speed_before) / maxf(dt, 1e-6) - _accel_est) * dt / (PITCH_TAU + dt) # the load transfer reads this
	# A refused shift latched a fork-pressure attempt: re-press it against this substep's fresh torque/slip. A
	# quickshifter's cut, a clutch pull or a blip match collapses the force balance and the SAME attempt goes in.
	gear.tick(dt)
	if gear.attempt_target() > gear.gear:
		ecu.hold_quickshifter_cut(dt) # the upshift is not in yet


# Traction control: the driven wheel's speed against the road's, answered with less throttle and, on a big spike, no spark.
func _update_traction_control(dt: float, spec: EngineSpec, radius: float) -> void:
	var slip := 0.0
	# an engine dragged near idle has no torque to spare: cutting it there stalls the launch
	if spec.traction_control_enabled and not axle.all_stuck() and rpm > spec.idle_target_rpm * 2.0:
		slip = DrivenAxle.slip(axle.carrier_omega(), speed, radius)
	var launching := clutch_engage < 0.98 or ecu.is_launch_active()
	var target := TC_LAUNCH_SLIP_TARGET if launching else TC_SLIP_TARGET
	var cut_limit := TC_LAUNCH_SLIP_CUT if launching else TC_SLIP_CUT
	var gain := TC_LAUNCH_GAIN if launching else TC_CLOSE_GAIN
	_tc_cut = slip > cut_limit
	var rate := (target - slip) * gain if slip > target else TC_OPEN_RATE
	_tc_throttle = clampf(_tc_throttle + rate * dt, 0.0, 1.0)


# The driven wheel's own speed: it spins under power and stops when its brake locks it, and the chain, both sprockets
# and the countershaft turn with it.
func rear_wheel_rpm(spec: EngineSpec) -> float:
	var omega_rear := speed / tire_radius_m(spec)
	if rear_wheel.brake_torque > 0.0:
		omega_rear = rear_wheel.omega
	elif not axle.all_stuck():
		omega_rear = axle.carrier_omega()
	return omega_rear * 60.0 / TAU


func traction_control_active() -> bool:
	return _tc_cut or _tc_throttle < 0.99


# True while the driven axle is running its own wheel speeds. It starts when the drive force the rigid driveline would push into the road
# is more than the tyres can carry (the axle's limit, from the wheel loads including the load transfer of last step's acceleration) and
# ends when both wheels roll with the road again. Inactive for a spec that does not give its load figures, so every other vehicle
# keeps the rigid driveline exactly.
func _axle_slipping(spec: EngineSpec, in_gear: bool, demand_force: float, mass: float, radius: float) -> bool:
	# a motorcycle's one rear wheel is the same model as a locked axle carrying half of it on each side; never on the dyno drum
	var bike := spec.vehicle_type == "motorcycle" and cell_mass_kg <= 0.0
	if not (bike or spec.driven_axle_given()) or not in_gear:
		axle.resync(speed)
		return false
	axle.kind = "locked" if bike else spec.differential_type
	axle.radius_m = radius
	axle.inertia_kgm2 = spec.wheel_inertia_kgm2 * 0.5 if bike else spec.wheel_equivalent_kg() * radius * radius
	var weight := mass * GRAVITY
	var cg_height := CG_HEIGHT if bike else spec.cg_height_m
	var share := 1.0 - FRONT_STATIC_SHARE if bike else spec.rear_load_share
	var shift := _accel_est * mass * cg_height / maxf(spec.wheelbase_m(), 0.5) # accelerating loads the rear
	# the rear can carry no more than the whole machine: past that the front is in the air
	# shortcut: no wheelie pitch model, so a short bike drives at up to tyre grip instead of lifting its front first
	var rear_load := clampf(weight * share + shift, 0.0, weight)
	axle.load_n = [rear_load * 0.5, rear_load * 0.5]
	axle.grip = [surface_grip_left * corner_grip, surface_grip_right * corner_grip]
	if not axle.all_stuck() or absf(demand_force) > axle.capacity():
		return true
	axle.resync(speed)
	return false


# Puts the wheels on the road at the current speed and configures the ABS from the spec. Called while braking, so the
# wheels are resynced on the step the lever is first pulled - before that they were free rolling.
func _sync_wheels(spec: EngineSpec) -> void:
	var radius := tire_radius_m(spec)
	for w in [front_wheel, rear_wheel]:
		w.radius_m = radius
		w.inertia_kgm2 = spec.wheel_inertia_kgm2
	var key := "%f|%f|%f" % [spec.abs_slip_target, spec.abs_cycle_hz, spec.abs_min_speed_kmh]
	if key != _abs_key:
		_abs_key = key
		_front_abs.configure(spec.abs_slip_target, spec.abs_cycle_hz, spec.abs_min_speed_kmh)
		_rear_abs.configure(spec.abs_slip_target, spec.abs_cycle_hz, spec.abs_min_speed_kmh)
	# the switch is what decides whether the system works: a factory ABS bike with the switch off still carries the
	# hardware (EngineSpec.abs_hardware() is what draws it) but brakes like a bike without ABS, which is what the
	# rider asked for
	_abs_on = spec.abs_enabled


# Retardation from the brakes, N. Returns 0 before touching the wheels when nothing is applied, so an unbraked coast is
# exactly the arithmetic the simulator did before the wheel model existed (the golden trace depends on it).
func _brake_force(dt: float, spec: EngineSpec, radius: float) -> float:
	if brake <= 0.0 and rear_pedal <= 0.0 and front_wheel.brake_torque <= 0.0 and rear_wheel.brake_torque <= 0.0:
		return 0.0
	_sync_wheels(spec)
	if not _wheels_ready or (front_wheel.brake_torque <= 0.0 and rear_wheel.brake_torque <= 0.0):
		# the lever was released since the last step: the wheels were free rolling until now, so put them back in step
		front_wheel.resync(speed)
		rear_wheel.resync(speed)
		_wheels_ready = true
	var mass := cell_mass_kg if cell_mass_kg > 0.0 else spec.road_mass_kg()
	var weight := mass * GRAVITY
	var transfer := -_accel_est * mass * CG_HEIGHT / maxf(spec.wheelbase_m(), 0.5) # braking loads the front
	# the two wheels carry the machine and no more: with the rear in the air the front has all of it
	front_wheel.load_n = clampf(weight * FRONT_STATIC_SHARE + transfer, 0.0, weight)
	rear_wheel.load_n = weight - front_wheel.load_n
	front_wheel.grip = corner_grip
	rear_wheel.grip = corner_grip
	var front_capacity := brake * spec.brake_torque_nm
	var rear_capacity := (brake if rear_pedal < 0.0 else rear_pedal) * spec.brake_torque_nm * REAR_BRAKE_SHARE
	if speed < Wheel.MIN_SPEED:
		# too slow to measure slip: the discs still hold the wheels, up to what the tyres can carry
		front_wheel.resync(speed)
		rear_wheel.resync(speed)
		front_wheel.brake_torque = 0.0
		return minf((front_capacity + rear_capacity) / maxf(radius, 1e-6), Wheel.TYRE_MU_PEAK * corner_grip * weight)
	var front_torque := front_capacity
	var rear_torque := rear_capacity
	if _abs_on:
		front_torque = _front_abs.step(dt, Wheel.slip_ratio(front_wheel.omega, speed, radius), speed, front_wheel.brake_torque, front_capacity)
		rear_torque = _rear_abs.step(dt, Wheel.slip_ratio(rear_wheel.omega, speed, radius), speed, rear_wheel.brake_torque, rear_capacity)
	front_wheel.advance(dt, speed, front_torque)
	rear_wheel.advance(dt, speed, rear_torque)
	return front_wheel.grip_force() + rear_wheel.grip_force()


# Wheel slip, negative while braking; -1.0 is a locked wheel.
func front_slip() -> float:
	return front_wheel.slip()


func rear_slip() -> float:
	return rear_wheel.slip()


# Modulation cycles the ABS has made, for the HUD and the tests.
func abs_cycles() -> int:
	return _front_abs.cycles + _rear_abs.cycles


# True while the ABS is holding a wheel near its slip peak. The lever has to be on: an ABS with nothing applied is not
# doing anything, even though its controller still reports itself ready.
func abs_active() -> bool:
	return _abs_on and brake > 0.0 and (_front_abs.active or _rear_abs.active)


func _accumulate_cycle(shaft_torque: float, degrees: float, dt: float, cycle_degrees: float) -> void:
	if degrees <= 0.0:
		return
	var left := degrees
	while left > 0.0000001:
		var part := minf(left, cycle_degrees - _rev_deg)
		_rev_tq += shaft_torque * part
		_rev_time += dt * part / degrees
		_rev_deg += part
		left -= part
		if _rev_deg >= cycle_degrees - 0.0000001:
			cycle_brake_torque = _rev_tq / cycle_degrees
			cycle_mean_rpm = cycle_degrees / (6.0 * _rev_time)
			cycle_index += 1
			cycle_ready = true
			_rev_deg = 0.0
			_rev_tq = 0.0
			_rev_time = 0.0


# Aero drag plus rolling resistance, newtons, opposing the bike's motion.
func road_resistance(v: float, mass: float, drag_area: float = DRAG_CDA) -> float:
	return 0.5 * AIR_DENSITY * drag_area * v * v + ROLLING_COEFF * mass * GRAVITY


static func tire_radius_m(spec: EngineSpec = null) -> float:
	if spec != null and spec.vehicle_type != "car" and spec.rear_tire_width_mm > 0.0:
		return (spec.rear_rim_in * 25.4 * 0.5 + spec.rear_tire_width_mm * spec.rear_tire_aspect) * 0.001
	return spec.wheel_radius_m if spec != null and spec.wheel_radius_m > 0.0 else Drivetrain.tire_outer_radius() * 0.1


# Figures from the EngineMetrics module, kept under the old names.
# The compression ratio of this engine: geometric (from the piston and the chamber) and effective (the charge, from intake
# closing). They are the same number on a dyno sheet only while the cam is short-duration.
func compression_ratio_geometric() -> float:
	if cylinders.is_empty():
		return _compression_ratio
	return cylinders[0].compression_ratio_geometric()


func compression_ratio_effective() -> float:
	if cylinders.is_empty():
		return _compression_ratio
	var total := 0.0
	for c in cylinders:
		if c.has_method("compression_ratio_effective"):
			total += c.compression_ratio_effective()
		else:
			total += c.compression_ratio_geometric()
	return total / float(cylinders.size())


# kg/s leaving the cylinders right now, summed over all of them: what the pipe is carrying, which is what the plume and the
# smoke are scaled by. A stopped engine is zero, so nothing is drawn out of a dead pipe.
func exhaust_mass_flow() -> float:
	var total := 0.0
	for c in cylinders:
		total += c.exhaust_mdot
	return total


func exhaust_temp_c() -> float:
	return EngineMetrics.exhaust_temp_c(self)

func chamber_peak_c() -> float:
	return EngineMetrics.chamber_peak_c(self)

func port_temps_c() -> Array:
	return EngineMetrics.port_temps_c(self)

func o2_lambda() -> float:
	return EngineMetrics.o2_lambda(self)

func swept_m3() -> float:
	return EngineMetrics.swept_m3(self)

func imep_pa() -> float:
	return EngineMetrics.imep_pa(self)

func bmep_pa() -> float:
	return EngineMetrics.bmep_pa(self)

func fmep_pa() -> float:
	return EngineMetrics.fmep_pa(self)

func indicated_power_w() -> float:
	return EngineMetrics.indicated_power_w(self)

func brake_power_w() -> float:
	return EngineMetrics.brake_power_w(self)

func bsfc_g_kwh() -> float:
	return EngineMetrics.bsfc_g_kwh(self)

func isfc_g_kwh() -> float:
	return EngineMetrics.isfc_g_kwh(self)

func brake_thermal_efficiency() -> float:
	return EngineMetrics.brake_thermal_efficiency(self)

func indicated_thermal_efficiency() -> float:
	return EngineMetrics.indicated_thermal_efficiency(self)

func _thermal_efficiency(power_w: float) -> float:
	return EngineMetrics._thermal_efficiency(self, power_w)

func volumetric_efficiency() -> float:
	return EngineMetrics.volumetric_efficiency(self)

func mechanical_efficiency() -> float:
	return EngineMetrics.mechanical_efficiency(self)

func peak_pressure_pa() -> float:
	return EngineMetrics.peak_pressure_pa(self)

func peak_dp_dtheta() -> float:
	return EngineMetrics.peak_dp_dtheta(self)

func ca50_deg() -> float:
	return EngineMetrics.ca50_deg(self)

func burn_10_90_deg() -> float:
	return EngineMetrics.burn_10_90_deg(self)

func ivc_temp_c() -> float:
	return EngineMetrics.ivc_temp_c(self)

func residual_fraction() -> float:
	return EngineMetrics.residual_fraction(self)

func _mean_angle(pick: Callable) -> float:
	return EngineMetrics._mean_angle(self, pick)


# The IntakeSpec fields the native intake reads, from the engine spec. Keys match IntakeSpec in gdextension/src/intake_native.cpp.
var _burned_seen := 0.0 # the exhaust solver's burned_j at the last substep
var _burn_quiet := 1.0 # s since the pipe last burned anything
var _burn_episode_j := 0.0 # heat released in the current burst of burning


# Counts a backfire for each burst of burning in the pipe (the sound hears the pressure wave itself; the count and the energy are for the flame at the pipe mouth).
func _note_pipe_burn(burned_total: float, dt: float) -> void:
	var released := burned_total - _burned_seen
	_burned_seen = burned_total
	if released > 0.0:
		if _burn_quiet > 0.03:
			backfire_count += 1
			_burn_episode_j = 0.0
			# Instrumentation (t_19310ef6): one record per burn episode; energy_j/t_end are updated in place
			# as the episode accumulates (Dictionary is a reference), gap_s is the inter-episode interval.
			_bf_open_episode = _bf_log_event("pipe", -1, 0.0, 0.0, 0.0, {"episode": backfire_count})
		_burn_quiet = 0.0
		_burn_episode_j += released
		last_backfire_j = _burn_episode_j
		if not _bf_open_episode.is_empty():
			_bf_open_episode["energy_j"] = _burn_episode_j
			_bf_open_episode["t_end"] = backfire_log_t
	else:
		_burn_quiet += dt


# Instrumentation (t_19310ef6): measurement-only event record. Returns the dict (empty when not logging
# or the cap is reached) so the pipe path can keep updating the open episode's energy.
func _bf_log_event(path: String, ci: int, energy_j: float, hc_kg: float, hc_j: float, extra: Dictionary) -> Dictionary:
	if not backfire_log_enabled or backfire_log.size() >= BF_LOG_CAP:
		return {}
	var gap := -1.0 if _bf_last_event_t < 0.0 else backfire_log_t - _bf_last_event_t
	_bf_last_event_t = backfire_log_t
	var e := {
		"t": backfire_log_t, "gap_s": gap, "path": path, "cyl": ci, "rpm": rpm,
		"energy_j": energy_j, "hc_charge_kg": hc_kg, "hc_heat_j": hc_j,
		"unlit_kg_total": unlit_kg_total, "unlit_j_total": unlit_j_total,
	}
	e.merge(extra)
	backfire_log.append(e)
	return e


# Instrumentation (t_19310ef6): every unlit handoff at the exhaust valve, fired or not â€” the HC mass
# available to the trigger rule, with the gate state that decided its fate.
func _bf_log_hc(ci: int, hc_kg: float, hc_j: float, c: Cylinder, ignited: bool, overrun: bool, spark_cut: bool, fuel_cut: bool) -> void:
	if backfire_hc_log.size() >= BF_LOG_CAP:
		return
	backfire_hc_log.append({
		"t": backfire_log_t, "cyl": ci, "rpm": rpm,
		"hc_charge_kg": hc_kg, "hc_heat_j": hc_j, "ignited": ignited,
		"port_heat_k": c._port_heat, "gate_k": Cylinder.AUTO_IGNITE_K,
		"mix_k": 0.5 * (c.temp + c.exhaust_temp), "charge_temp_k": c.temp, "exhaust_temp_k": c.exhaust_temp,
		"lambda": c.last_lambda,
		"overrun": overrun, "spark_cut": spark_cut, "fuel_cut": fuel_cut,
	})


# Instrumentation (t_19310ef6): drop the records (the clock keeps running: absolute sim time).
func backfire_log_clear() -> void:
	backfire_log.clear()
	backfire_hc_log.clear()
	_bf_last_event_t = -1.0
	_bf_open_episode = {}


var _drawn_each := PackedFloat64Array() # the air each cylinder took in the last substep, kg/s (individual throttle bodies only)
var _plate_mass := PackedFloat64Array() # kg through each ITB plate this substep (coupled path, t_ca171b48)
var _bypass_mass := PackedFloat64Array() # kg through each ITB bypass this substep (coupled path)
var _node_p := PackedFloat64Array() # Pa, each ITB node pressure this substep (coupled path); published as the ECU MAP
var _last_total_drawn := 0.0 # kg/s, previous substep's total runner draw: the compressor's slow load for the coupled supply head


# One throttle body per cylinder is for a four-stroke fuel-injected engine, and needs the native intake that models it (an installed app's older native
# library does not have it: then the engine runs on the shared manifold, as before).
func _individual_throttles_active(spec: EngineSpec) -> bool:
	return spec.individual_throttles and spec.induction != "carburettor" and spec.stroke_type == "four_stroke" and spec.cylinders > 0 and intake.has_method("individual_update")


func _intake_spec_dict(s: EngineSpec) -> Dictionary:
	return {
		"electric_compressor": s.electric_compressor, "mechanical_blower": s.mechanical_blower, "compressor_map_id": s.compressor_map_id,
		"max_boost_ratio": s.max_boost_ratio, "compressor_battery_wh": s.compressor_battery_wh,
		"compressor_power_w": s.compressor_power_w, "compressor_charge_w": s.compressor_charge_w,
		"supercharger_drive_ratio": s.supercharger_drive_ratio, "supercharger_rated_rpm": s.supercharger_rated_rpm,
		"boost_spool_time": s.boost_spool_time, "compressor_inertia_kgm2": s.compressor_inertia_kgm2,
		"wastegate_type": s.wastegate_type, "wastegate_pressure_ratio": s.wastegate_pressure_ratio,
		"turbine_efficiency": s.turbine_efficiency, "intake_area_scale": s.intake_area_scale,
		"throttle_bore_mm": s.throttle_bore_mm, "throttle_count": s.throttle_count,
		"individual_throttles": s.individual_throttles, "throttle_body_length_mm": s.throttle_body_length_mm, "cylinders": s.cylinders,
		"manifold_volume_scale": s.manifold_volume_scale,
		"compressor_exducer_mm": s.compressor_exducer_mm, "compressor_exit_blade_height_mm": s.compressor_exit_blade_height_mm,
		"compressor_backsweep_deg": s.compressor_backsweep_deg, "compressor_slip_factor": s.compressor_slip_factor,
		"compressor_efficiency": s.compressor_efficiency, "compressor_inducer_area_mm2": s.compressor_inducer_area_mm2,
		"compressor_count": s.compressor_count,
		"intercooler_effectiveness": s.intercooler_effectiveness, "intercooler_pressure_drop": s.intercooler_pressure_drop,
	}


# The compressor map JSON as a dictionary (the layout IntakeNative.setup reads). Empty when the engine has no map.
func _intake_map_dict(map_id: String) -> Dictionary:
	if map_id == "":
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://assets/compressor_maps/%s.json" % map_id))
	return parsed if parsed is Dictionary else {}
