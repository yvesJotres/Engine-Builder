class_name EngineAir
extends RefCounted

# Intake manifold: the throttle plate and idle bypass feed one lumped pressure, which the cylinders draw from.
# The cylinders themselves, with their valves, fuel and burn, are in Cylinder. The turbo and compressor are in Turbo.

const P0 := 101325.0 # atmosphere, Pa
const T0 := 300.0 # intake air temperature, K
const R_AIR := 287.0 # J/(kg·K)
const GAMMA := 1.4
const CD := 0.8 # discharge coefficient for plate and bypass orifices
const THROTTLE_BORE_MM := 30.0 # placeholder, not verified for the CBR150R, drawing uses the same value
const THROTTLE_AREA := PI * 0.015 * 0.015 # from THROTTLE_BORE_MM
const BYPASS_AREA := PI * 0.00087 * 0.00087 # idle bypass radius, 0.87 mm: about 0.45 g/s of idle air for a 150 cc engine (a rough physical estimate)
const MANIFOLD_VOLUME := 5e-4 # m³, manifold plus airbox
const MIN_PRESSURE := 5000.0 # Pa, a floor so the vacuum stays finite
# Ram-air: pressure recovery from dynamic pressure at speed. Typical recovery 0.1 to 0.3 for sport bike airboxes.
const RAM_AIR_RECOVERY := 0.15 # fraction of dynamic pressure recovered (0.15 = 15% efficient airbox)

var pressure := P0 # intake manifold pressure, Pa
var bypass_area := BYPASS_AREA # idle bypass for this engine, m²; the simulator scales it with displacement
var limiter_cut := false # true while the rev limiter has the spark cut, set by EngineSim
var boost_ratio := 1.0
var charge_temp_k := 300.0 # air temperature at the manifold inlet: compressor outlet, after the cooler, K
var compressor_charge := 1.0
var compressor_load := 0.0
var ram_air_boost := 1.0 # multiplicative boost from ram-air (speed dependent)
var plate_inflow := 0.0 # kg/s through the throttle in the last manifold_update (the carburettor's venturi air)
var bypass_inflow := 0.0 # kg/s through the idle bypass in the last manifold_update
var supply_pa := P0 # pressure in front of the throttle in the last manifold_update, Pa
var exhaust_pa := P0 # exhaust pressure at the turbine inlet, Pa; set by EngineSim from its exhaust model each step

# Compressor state, written by Turbo
var compressor_map: CompressorMap = null
var compressor_speed_rpm: float = 0.0
var compressor_pr: float = 1.0
var compressor_eff: float = 0.7
var surge_count: int = 0
var choke_count: int = 0
var node_pressure := PackedFloat64Array() # individual throttle bodies: the pressure after each cylinder's butterfly, Pa (empty for a shared manifold)
var node_drawn := PackedFloat64Array() # kg/s, the draw the last individual_update booked against each body (diagnostic; the conservation gate reads it)
var node_plate_area := 0.0 # m², plate opening area published by supply_update for the coupled ITB path (t_ca171b48)
var node_bypass_each := 0.0 # m², one body's share of the idle bypass, published by supply_update (coupled ITB path)
var total_drawn_kg_s := 0.0 # kg/s, total runner draw booked in the last individual_update / individual_book
var _each := PackedFloat64Array() # the air each cylinder drew in the last step, kg/s, set by individual_update for manifold_update to use
var compressor_flow_avg := 0.0 # the engine's air flow averaged over Turbo.FLOW_AVG_TIME, kg/s


# Spark advance before top dead centre, degrees: the advance that puts the burn centre (50% burnt) at CA50_TARGET degrees
# after TDC, which is where torque is best. It follows our own burn duration, so the burn centre stays put at every speed.
# (engine-sim's speed-only timing map was tried and dropped: it was tuned for that simulator's much slower burn at high
# speed, and in our burn model it pulls the burn centre to 40 degrees before TDC at 15,000 rpm.) The ECU adds its idle trim.
static func spark_advance_deg(rpm: float, offset := 0.0) -> float: # offset: the rider's advance (+) or retard (-), degrees
	return Cylinder.burn_duration_deg(rpm) * Cylinder.WIEBE_CA50 - Cylinder.CA50_TARGET + offset


# Returns target lambda for given throttle (0-1) and RPM, using the spec's lambda_target map.
static func get_target_lambda(spec: EngineSpec, throttle: float, rpm: float) -> float:
	return spec.get_target_lambda(throttle, rpm)


func uses_compressor_geometry(spec: EngineSpec) -> bool:
	return not spec.electric_compressor and not spec.mechanical_blower and spec.compressor_map_id == "" and spec.compressor_geometry_given()


func setup(spec: EngineSpec) -> void:
	if spec.compressor_map_id != "":
		compressor_map = CompressorMap.load_from_json("res://assets/compressor_maps/" + spec.compressor_map_id + ".json")
	if spec.compressor_map_id != "" or uses_compressor_geometry(spec):
		compressor_speed_rpm = 0.0
		compressor_pr = 1.0
		compressor_eff = 0.7
		surge_count = 0
		choke_count = 0


# A crank-driven centrifugal blower whose rated impeller speed is published.
static func geared_blower(spec: EngineSpec) -> bool:
	return spec.mechanical_blower and not spec.electric_compressor and spec.supercharger_rated_rpm > 0.0


# Pressure ratio of a geared centrifugal blower. Euler's work per kg grows with the tip speed squared, so the isentropic enthalpy rise is
# (speed / rated speed)^2 of the rated one, which is the published max_boost_ratio at supercharger_rated_rpm. Assumed held at that maximum above it.
# shortcut: constant work coefficient and efficiency (no flow dependence), upgrade when a compressor map or the blade angles are published.
static func blower_pressure_ratio(spec: EngineSpec, rpm: float) -> float:
	var k := (GAMMA - 1.0) / GAMMA
	var top := maxf(spec.max_boost_ratio, 1.0)
	var speed := maxf(rpm, 0.0) * spec.supercharger_drive_ratio / spec.supercharger_rated_rpm
	return minf(pow(1.0 + (pow(top, k) - 1.0) * speed * speed, 1.0 / k), top)


# The airbox supply head: boost, intercooler, ram air. Shared by the shared-manifold step and the coupled ITB step
# (t_ca171b48). Sets supply_pa, charge_temp_k and the compressor state; returns {area_scale, volume_scale}.
func _supply_head(dt: float, throttle: float, drawn_kg_s: float, spec: EngineSpec, rpm: float, engine_running: bool, bike_speed_ms: float) -> Dictionary:
	# The mass leaving the manifold must equal what entered the cylinder runners.
	# Legacy ve_scale multipliers removed/created air without a matching flow.
	var drawn_scaled := drawn_kg_s
	var target_boost := 1.0
	var volume_scale := 1.0
	var area_scale := 1.0
	var supply_pressure := P0

	if spec != null:
		compressor_load = 0.0

		if spec.compressor_map_id != "":
			# Map-based compressor model
			Turbo.update_map(self, dt, spec, drawn_scaled, throttle, engine_running)
			target_boost = compressor_pr
		elif uses_compressor_geometry(spec):
			# Compressor from the preset's own geometry, on the shaft energy balance
			Turbo.update_geometry(self, dt, spec, drawn_scaled)
			target_boost = compressor_pr
		else:
			# Only a motor-driven compressor has a battery. Its pressure ratio is the configured one: it needs no shaft inertia,
			# the drive holds the pressure independent of engine speed, and the battery pays for the compression work. A turbo or a
			# crank-driven blower draws nothing from a battery, so nothing here may limit it (the charge used to gate every
			# map-less engine's boost: the H2R's blower lost all of it within two seconds).
			var available := 1.0
			if spec.electric_compressor:
				available = clampf(compressor_charge / 0.1, 0.0, 1.0)
				# Stopped, the motor is off. Running, it holds the configured pressure ratio until the battery runs low,
				# and then it can only hold what charge is left.
				if not engine_running:
					target_boost = 1.0
				else:
					target_boost = 1.0 + maxf(spec.max_boost_ratio - 1.0, 0.0) * available
			compressor_load = clampf(throttle, 0.0, 1.0) * available if engine_running else 0.0
			if spec.electric_compressor:
				# at full load the drive takes its rated electrical power; at part load it takes less
				var draw := compressor_load * maxf(spec.compressor_power_w, 0.0)
				var charging := maxf(spec.compressor_charge_w, 0.0) if engine_running else 0.0
				compressor_charge = clampf(compressor_charge + (charging - draw) * dt / (maxf(spec.compressor_battery_wh, 0.1) * 3600.0), 0.0, 1.0)

		if spec.compressor_map_id == "" and geared_blower(spec):
			# geared to the crank: no spool lag, and the throttle sits after it
			boost_ratio = blower_pressure_ratio(spec, rpm)
		elif spec.compressor_map_id == "" and not spec.electric_compressor and not uses_compressor_geometry(spec):
			# A turbo or blower without a compressor map has no spool model: it is at its configured boost whenever the engine runs
			# and the throttle is open, and follows the throttle with the configured time constant. (There was an engine-speed ramp
			# here, from 1,500 to 5,000 rpm, but it was overwritten for every engine and its two speeds were not sourced: removed.)
			var running := 1.0 if engine_running else 0.0
			target_boost += maxf(spec.max_boost_ratio - 1.0, 0.0) * running * clampf(throttle, 0.0, 1.0)
			boost_ratio += (target_boost - boost_ratio) * (1.0 - exp(-dt / maxf(spec.boost_spool_time, 0.01)))
		else:
			boost_ratio = target_boost

		volume_scale = maxf(spec.manifold_volume_scale, 0.01)
		area_scale = maxf(spec.intake_area_scale, 0.01)
	else:
		boost_ratio = 1.0

	# Ram-air: dynamic pressure recovery at speed. 0.5 * rho * v^2 * recovery_factor
	if spec != null and bike_speed_ms > 0.0:
		var dynamic_pressure := 0.5 * 1.2 * bike_speed_ms * bike_speed_ms # rho * v^2 / 2
		ram_air_boost = 1.0 + (dynamic_pressure * RAM_AIR_RECOVERY / P0)
	else:
		ram_air_boost = 1.0

	# the compressor heats the air (see intake_model.cpp): isentropic rise as the lower bound without an efficiency, then the cooler
	var effective_boost := boost_ratio
	charge_temp_k = T0
	if spec != null and boost_ratio > 1.0:
		var eta := spec.compressor_efficiency if (spec.compressor_efficiency > 0.0 and spec.compressor_efficiency <= 1.0) else 1.0
		charge_temp_k = T0 * (1.0 + (pow(boost_ratio, (GAMMA - 1.0) / GAMMA) - 1.0) / eta)
		if spec.intercooler_effectiveness > 0.0:
			charge_temp_k -= minf(spec.intercooler_effectiveness, 1.0) * (charge_temp_k - T0)
			effective_boost = 1.0 + (boost_ratio - 1.0) * (1.0 - clampf(spec.intercooler_pressure_drop, 0.0, 1.0))
	supply_pressure = P0 * effective_boost * ram_air_boost
	supply_pa = supply_pressure
	return {"area_scale": area_scale, "volume_scale": volume_scale}


# Moves the manifold for dt seconds: throttle and bypass inflow, drawn_kg_s out to the cylinders.
func manifold_update(dt: float, throttle: float, drawn_kg_s: float, spec: EngineSpec = null, rpm: float = 0.0, engine_running: bool = true, bike_speed_ms: float = 0.0) -> void:
	var scales := _supply_head(dt, throttle, drawn_kg_s, spec, rpm, engine_running, bike_speed_ms)
	var area_scale: float = scales.area_scale
	var volume_scale: float = scales.volume_scale
	var drawn_scaled := drawn_kg_s
	if _each.size() > 0 and spec != null:
		_step_throttle_bodies(dt, throttle, supply_pa, area_scale, spec)
		_each = PackedFloat64Array()
		return
	var inlet_area := THROTTLE_AREA
	if spec != null:
		inlet_area = PI * pow(maxf(spec.throttle_bore_mm, 1.0) * 0.0005, 2.0) * maxi(spec.throttle_count, 1)
	var plate_area := inlet_area * area_scale * (1.0 - cos(clampf(throttle, 0.0, 1.0) * PI / 2.0))
	plate_inflow = _orifice(plate_area, supply_pa)
	bypass_inflow = _orifice(bypass_area, supply_pa)
	var inflow := plate_inflow + bypass_inflow
	pressure = clampf(pressure + R_AIR * charge_temp_k / (MANIFOLD_VOLUME * volume_scale) * (inflow - drawn_scaled) * dt, MIN_PRESSURE, supply_pa)


# One step with a throttle body per cylinder. drawn_each is the air each cylinder took from its own body, kg/s (its length is the cylinder count). The boost,
# the cooler and the ram air are worked out as for the shared manifold (they act on the airbox upstream of the bodies); then each body is a small volume
# between its butterfly and its runner:  dp/dt = R T / V (inflow - drawn),  with the inflow through the butterfly and the idle air bypass (an equal share
# each), signed: a pulse that pushes back out of the runner flows out of the body to the airbox. Solved implicitly (one linearised step), because the body
# is far smaller than a plenum and an explicit step of the orifice flow would ring. `pressure` becomes the mean of the bodies, the value the ECU's MAP, the
# fuel flow and the sound read. Filling and emptying of a control volume: Heywood, Internal Combustion Engine Fundamentals, ch. 14 (filling and emptying models); the same node-and-orifice scheme as ATG engine-sim src/intake.cpp.
func individual_update(dt: float, throttle: float, drawn_each: PackedFloat64Array, spec: EngineSpec, rpm: float = 0.0, engine_running: bool = true, bike_speed_ms: float = 0.0) -> void:
	var total := 0.0
	for q in drawn_each:
		total += q
	_each = drawn_each
	node_drawn = drawn_each.duplicate()
	total_drawn_kg_s = total
	manifold_update(dt, throttle, total, spec, rpm, engine_running, bike_speed_ms)


# Supply side only for the coupled ITB path (t_ca171b48): the per-body node is solved inside the cylinder kernel,
# so the lead runs this before the cylinders advance to publish supply_pa, charge_temp_k, node_plate_area and
# node_bypass_each. drawn_kg_s is the previous step's total runner draw (the compressor's slow load).
func supply_update(dt: float, throttle: float, drawn_kg_s: float, spec: EngineSpec, rpm: float = 0.0, engine_running: bool = true, bike_speed_ms: float = 0.0) -> void:
	var scales := _supply_head(dt, throttle, drawn_kg_s, spec, rpm, engine_running, bike_speed_ms)
	var inlet_area := PI * pow(maxf(spec.throttle_bore_mm, 1.0) * 0.0005, 2.0) * maxi(spec.throttle_count, 1)
	node_plate_area = inlet_area * float(scales.area_scale) * (1.0 - cos(clampf(throttle, 0.0, 1.0) * PI / 2.0))
	node_bypass_each = maxf(bypass_area, 0.0) / float(maxi(spec.cylinders, 1))


# Book the mass the coupled ITB nodes took this step against the airbox (t_ca171b48). plate/bypass masses are the
# kernel's per-cylinder accumulators (kg this step); drawn is the net runner draw. No node pressure step happens here.
func individual_book(plate_masses: Array[float], bypass_masses: Array[float], drawn: Array[float], node_pressures: Array[float], dt: float) -> void:
	var n := maxi(plate_masses.size(), 1)
	var inv_dt := 1.0 / dt if dt > 1e-9 else 0.0
	var plate_kg := 0.0
	var bypass_kg := 0.0
	var sum := 0.0
	for ci in range(n):
		plate_kg += plate_masses[ci] if ci < plate_masses.size() else 0.0
		bypass_kg += bypass_masses[ci] if ci < bypass_masses.size() else 0.0
		sum += drawn[ci] if ci < drawn.size() else 0.0
	plate_inflow = plate_kg * inv_dt # kg/s: the kernel accumulators are kg over the step
	bypass_inflow = bypass_kg * inv_dt
	total_drawn_kg_s = sum # drawn is already kg/s
	node_drawn = PackedFloat64Array(drawn) # per-cylinder draw, for the conservation gate instrument (t_ca171b48)
	node_pressure = PackedFloat64Array(node_pressures) # the node lives in the kernel; publish it for diagnostics
	if node_pressures.size() > 0:
		var pmean := 0.0
		for p in node_pressures:
			pmean += p
		pressure = pmean / float(node_pressures.size()) # mean body pressure: the ECU MAP, fuel and sound read this


const FLOW_PROBE_PA := 50.0 # Pa, the step of the finite difference that linearises the orifice flow


func _step_throttle_bodies(dt: float, throttle: float, supply: float, area_scale: float, spec: EngineSpec) -> void:
	var n := _each.size()
	var bore_r := maxf(spec.throttle_bore_mm, 1.0) * 0.0005
	var body_area := PI * bore_r * bore_r
	var plate_area := body_area * area_scale * (1.0 - cos(clampf(throttle, 0.0, 1.0) * PI / 2.0))
	var bypass_each := bypass_area / n
	var c := R_AIR * charge_temp_k / (body_area * maxf(spec.throttle_body_length_mm, 1.0) * 0.001)
	if node_pressure.size() != n:
		node_pressure.resize(n)
		node_pressure.fill(pressure)
	var plate_sum := 0.0
	var bypass_sum := 0.0
	var mean := 0.0
	for i in n:
		var p := node_pressure[i]
		var fp0 := _flow(plate_area, supply, p)
		var fb0 := _flow(bypass_each, supply, p)
		var fp1 := _flow(plate_area, supply, p + FLOW_PROBE_PA)
		var fb1 := _flow(bypass_each, supply, p + FLOW_PROBE_PA)
		var slope := (fp1 + fb1 - fp0 - fb0) / FLOW_PROBE_PA # negative: more pressure, less inflow
		var pn := maxf(p + dt * c * (fp0 + fb0 - _each[i]) / (1.0 - dt * c * slope), MIN_PRESSURE)
		var d := pn - p
		plate_sum += fp0 + (fp1 - fp0) / FLOW_PROBE_PA * d # the flow the step used, so inflow minus drawn is exactly the change in stored air
		bypass_sum += fb0 + (fb1 - fb0) / FLOW_PROBE_PA * d
		node_pressure[i] = pn
		mean += pn
	pressure = mean / n
	plate_inflow = plate_sum
	bypass_inflow = bypass_sum


# Signed mass flow through an orifice from the upstream to the downstream side, kg/s: negative when the downstream pressure is the higher.
func _flow(area: float, upstream: float, downstream: float) -> float:
	return _orifice_between(area, upstream, downstream) if downstream <= upstream else -_orifice_between(area, downstream, upstream)


func _orifice_between(area: float, up: float, down: float) -> float:
	var pr := down / up
	if pr >= 1.0 or area <= 0.0:
		return 0.0
	var k := CD * area * up / sqrt(R_AIR * charge_temp_k)
	var critical := pow(2.0 / (GAMMA + 1.0), GAMMA / (GAMMA - 1.0))
	if pr <= critical:
		return k * sqrt(GAMMA * pow(2.0 / (GAMMA + 1.0), (GAMMA + 1.0) / (GAMMA - 1.0)))
	return k * sqrt(2.0 * GAMMA / (GAMMA - 1.0) * (pow(pr, 2.0 / GAMMA) - pow(pr, (GAMMA + 1.0) / GAMMA)))


# Compressible mass flow through an orifice from atmosphere into the manifold, kg/s.
func _orifice(area: float, upstream_pressure: float = P0) -> float:
	var pr := pressure / upstream_pressure
	if pr >= 1.0 or area <= 0.0:
		return 0.0
	var k := CD * area * upstream_pressure / sqrt(R_AIR * charge_temp_k)
	var critical := pow(2.0 / (GAMMA + 1.0), GAMMA / (GAMMA - 1.0))
	if pr <= critical:
		return k * sqrt(GAMMA * pow(2.0 / (GAMMA + 1.0), (GAMMA + 1.0) / (GAMMA - 1.0)))
	return k * sqrt(2.0 * GAMMA / (GAMMA - 1.0) * (pow(pr, 2.0 / GAMMA) - pow(pr, (GAMMA + 1.0) / GAMMA)))
