extends SceneTree

# Headless checks. Physics tests run EngineSim directly, with no scene, so they are fast and repeatable.
# Run: godot --headless -s tests/unit/test_engine.gd   (writes PASS/FAIL lines, exit code 1 on any failure)

const DT := 1.0 / 60.0
const VD := 149.2e-6 # swept volume of the CBR150R, m³

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL: " + msg)


func _run(sim: EngineSim, spec: EngineSpec, n: int, throttle: float, ignition: bool,
		starter: bool, clutch: bool, brake: bool) -> void:
	for i in n:
		sim.step(DT, spec, throttle, ignition, starter, clutch, brake, 1.0)


# Fuel the cylinder burns over about two crank revolutions at 3000 rpm, wide open. Returns kg used.
func _cycles_fuel(spec: EngineSpec, tank: FuelTank, lambda: float, firing: bool) -> float:
	var c := Cylinder.new()
	c.setup(spec.bore_mm, spec.stroke_mm, spec.compression_ratio, spec.reciprocating_kg(), spec.rod_over_crank_radius())
	var man := EngineAir.new()
	var dphi := 3000.0 * 6.0 * DT
	var ign := 720.0 - EngineAir.spark_advance_deg(3000.0)
	var used_from := tank.mass_kg
	for i in 300:
		var r := c.advance(dphi, DT, man.pressure, EngineAir.T0, ign, firing, tank, lambda)
		man.manifold_update(DT, 1.0, r.y / DT)
	return used_from - tank.mass_kg


func _init() -> void:
	# firing order and crank angles
	check(FiringOrders.order_for(4) == [1, 3, 4, 2], "I4 firing order")
	check(FiringOrders.fire_angles(4) == [0.0, 540.0, 180.0, 360.0], "I4 fire angles")
	check(FiringOrders.fire_angles(2, 360.0) == [0.0, 360.0], "360 twin fires evenly")
	check(FiringOrders.fire_angles(2, 270.0) == [0.0, 270.0], "270 twin fires at its pin angle")
	check(FiringOrders.fire_angles(2, 180.0) == [0.0, 180.0], "180 twin fires at its pin angle")
	check(FiringOrders.fire_angles(4, 360.0, true) == [0.0, 450.0, 270.0, 540.0], "crossplane four fires 270/180/90/180 apart")
	check(FiringOrders.fire_angles(4, 360.0, false, true) == [0.0, 630.0, 480.0, 390.0], "Panigale V4 split-pin fires at 0/630/480/390 (engine-sim ignition wiring)")
	check(FiringOrders.fired_between(-1.0, 1.0, 0.0), "cylinder at 0 fires when crank passes 0")
	check(not FiringOrders.fired_between(100.0, 200.0, 0.0), "no fire mid-cycle")
	check(FiringOrders.fired_between(700.0, 730.0, 0.0), "fires again on 720 wrap")

	# bore x stroke against displacement
	var spec := EngineSpec.new()
	spec.cylinders = 4
	spec.bore_mm = 86.0
	spec.stroke_mm = 86.0
	spec.displacement_cc = 2000.0
	check(absf(spec.calc_displacement_cc() - 1998.2) < 1.0, "bore x stroke displacement")
	check(spec.validation_warning() == "", "no warning when bore x stroke matches")
	spec.displacement_cc = 1000.0
	check(spec.validation_warning() != "", "warning when bore x stroke mismatch")

	var cbr := EngineSpec.new() # defaults are the CBR150R
	check(cbr.validation_warning() == "", "CBR150R defaults agree with 149.2 cc")
	var geometry := Cylinder.new()
	geometry.setup(cbr.bore_mm, cbr.stroke_mm, cbr.compression_ratio, cbr.reciprocating_kg(), cbr.rod_over_crank_radius())
	var crank_radius := geometry.stroke * 0.5
	var rod_length := geometry.rod_ratio * crank_radius
	var mid_displacement := crank_radius + rod_length - sqrt(rod_length * rod_length - crank_radius * crank_radius)
	check(absf(geometry.mass * Cylinder.R * geometry.temp / geometry.volume(geometry.phi) - geometry.pressure) < 0.001, "initial cylinder state follows the ideal gas law")
	check(absf(geometry.volume(0.0) - geometry.clearance) < 1e-12, "cylinder volume at top dead center")
	check(absf(geometry.volume(180.0) - geometry.clearance - geometry.swept) < 1e-12, "cylinder volume at bottom dead center")
	check(absf(geometry.volume(90.0) - geometry.clearance - geometry.piston_area * mid_displacement) < 1e-12, "finite rod length affects mid-stroke volume")
	check(absf(geometry.volume(90.0) - geometry.volume(270.0)) < 1e-12, "slider-crank volume is symmetric about dead center")

	# presets agree with their own bore x stroke
	for name in Presets.PRESETS:
		var p: Dictionary = Presets.PRESETS[name]
		var pre := EngineSpec.new()
		pre.cylinders = p.cylinders
		pre.bore_mm = p.bore_mm
		pre.stroke_mm = p.stroke_mm
		pre.displacement_cc = p.displacement_cc
		check(pre.validation_warning() == "", "preset agrees with bore x stroke: " + name)

	# flywheel: ½·m·r² plus the rest of the rotating assembly
	var fly := EngineSpec.new()
	fly.bore_mm = 57.3
	fly.flywheel_radius_mm = 57.3 # pinned: the default radius is now 75 mm, see engine_spec.gd
	fly.flywheel_kg = 2.5
	check(absf(fly.rotating_inertia() - 0.00679) < 0.0002, "CBR total rotating inertia with 2.5 kg flywheel, got %.5f" % fly.rotating_inertia())
	# the flywheel's own ½·m·r² does not follow the bore; the crank does, because its counterweights are bore-sized
	var flywheel_term := 0.5 * fly.flywheel_kg * pow(fly.flywheel_radius_mm * 0.001, 2.0)
	var crank_before := fly.crank_inertia()
	fly.bore_mm = 80.0
	check(absf(0.5 * fly.flywheel_kg * pow(fly.flywheel_radius_mm * 0.001, 2.0) - flywheel_term) < 1e-12, "flywheel inertia no longer follows the bore")
	check(fly.crank_inertia() > crank_before, "a bigger bore carries bigger counterweights, so more crank inertia")
	fly.bore_mm = 57.3
	fly.flywheel_kg = 5.0
	check(absf(fly.rotating_inertia() - 0.01090) < 0.0002, "total rotating inertia with 5 kg flywheel, got %.5f" % fly.rotating_inertia())

	# connecting rod: piston and small end move with the piston; the rod's big end turns with the crank
	check(absf(cbr.reciprocating_kg() - 0.21) < 0.001, "reciprocating mass: piston plus rod small end, got %.3f" % cbr.reciprocating_kg())
	check(absf(cbr.crank_inertia() - 0.00250) < 0.00005, "crankshaft inertia from its parts, got %.5f" % cbr.crank_inertia())
	check(absf(cbr.rotating_inertia() - 0.00972) < 0.0002, "rotating inertia with crank, rod, reciprocating mass and balancer, got %.5f" % cbr.rotating_inertia())
	# the crank is its webs, pins, journals, flange and pulley; the flywheel is counted separately in flywheel_kg
	check(absf(cbr.rod_kg + cbr.crank_mass_kg() - 2.67) < 0.1, "crank and rod from their parts, got %.2f" % (cbr.rod_kg + cbr.crank_mass_kg()))
	check(cbr.main_journal_width_m() > 0.011 and cbr.crank_bay_m() < cbr.cylinder_pitch_m(), "the crank bay fits inside one cylinder pitch")
	check(cbr.counterweight_radius_m() > cbr.crank_throw_m() + EngineSpec.CRANK_PIN_RADIUS, "the counterweight reaches past the crank pin")

	# slant: the engine leans about the crankshaft, so the crank stays put for the chain and clutch
	var slant_upright := EngineSpec.new()
	slant_upright.slant_deg = 0.0
	var slant_model := EngineModel.new()
	get_root().add_child(slant_model)
	slant_model.build(slant_upright)
	var crank_upright := slant_model.crank_position()
	var slant_leaned := EngineSpec.new()
	slant_leaned.slant_deg = 20.0
	slant_model.build(slant_leaned)
	check((slant_model.crank_position() - crank_upright).length() < 0.0001, "crank stays in place when the engine leans")
	check(slant_model.transform.basis.y.z > 0.3, "cylinder leans toward the front")
	slant_model.queue_free()

	# clutch pack: friction × spring force × radius × faces, about 25 N·m
	var clutch_sim := EngineSim.new()
	var clutch_spec := EngineSpec.new()
	check(absf(clutch_sim.clutch_capacity(clutch_spec) - 25.2) < 0.5, "clutch capacity from plates and springs, got %.1f" % clutch_sim.clutch_capacity(clutch_spec))
	clutch_spec.displacement_cc = 998.0
	check(clutch_sim.clutch_capacity(clutch_spec) > 90.0, "a 1000 cc engine gets a bigger clutch than the 150 cc default")

	# drivetrain: 130/70-17 tyre, 15T and 45T sprockets at 5/8 inch pitch, 3:1 final drive
	check(absf(Drivetrain.tire_outer_radius() - 3.069) < 0.01, "130/70-17 outer radius, got %.3f" % Drivetrain.tire_outer_radius())
	check(absf(Drivetrain.sprocket_radius(15) - Sprocket.pitch_radius(15)) < 0.005, "15T sprocket pitch radius")
	check(absf(Drivetrain.sprocket_radius(45) - Sprocket.pitch_radius(45)) < 0.005, "45T sprocket pitch radius")
	var chain_len := Drivetrain.CHAIN_LINKS * Drivetrain.CHAIN_PITCH
	var rz := Drivetrain.rear_axle_z(2.0, Drivetrain.sprocket_radius(15), Drivetrain.sprocket_radius(45), chain_len)
	var c := sqrt(4.0 + rz * rz)
	check(absf(Drivetrain.loop_length(c, Drivetrain.sprocket_radius(15), Drivetrain.sprocket_radius(45)) - chain_len) < 0.001,
		"chain closes around both sprockets")
	check(absf(Drivetrain.FINAL_DRIVE - 3.0) < 0.001, "final drive 45/15")
	check(absf(Drivetrain.WHEELBASE - 13.1) < 0.0001, "wheelbase 1310 mm is 13.1 scene units")
	check(absf(Drivetrain.front_tire_outer_radius() - 2.959) < 0.01, "100/80-17 front tyre radius, got %.3f" % Drivetrain.front_tire_outer_radius())
	for t in [15, 45]:
		var pts := Sprocket.outline(t)
		check(pts.size() == (2 + Sprocket.SEAT_POINTS) * t, "sprocket %dT has tip and seat points per tooth" % t)
		var ok := true
		for p in pts:
			if p.length() > Sprocket.tip_radius(t) + 0.001 or p.length() < Sprocket.pitch_radius(t) - Sprocket.ROLLER_RADIUS * Sprocket.SEAT_SCALE - 0.002:
				ok = false
		check(ok, "sprocket %dT outline sits between the seat and the tip radius" % t)
	check(absf(Sprocket.tip_radius(15) - Drivetrain.CHAIN_PITCH * (0.6 + 1.0 / tan(PI / 15.0)) * 0.5) < 0.001, "15T tip radius from P·(0.6+cot(180/N))/2, got %.4f" % Sprocket.tip_radius(15))

	# units: conversions and calculations
	check(absf(Units.displacement_cc(57.3, 57.8, 1) - 149.05) < 0.1, "CBR displacement from bore and stroke")
	check(absf(Units.rpm_to_rad_s(60.0) - TAU) < 0.0001, "60 rpm is one revolution per second")
	check(absf(Units.c_to_k(0.0) - 273.15) < 0.0001, "0 °C is 273.15 K")
	check(absf(Units.kmh_to_ms(36.0) - 10.0) < 0.0001, "36 km/h is 10 m/s")
	check(absf(Units.km_per_litre(40.0, 0.0, 745.0)) < 0.0001, "no fuel flow gives 0 km/L")

	# gearbox: a STREET drum, N - 1 - 2 - 3 - 4 - 5 - 6. Neutral sits one click BELOW first and nothing sits above
	# neutral, so every click out of N finds first whether the pedal is pressed or lifted, and the click down from
	# first is the detent the rider is looking for. (A racing drum puts N between 1st and 2nd; no shipped preset is
	# a race bike, and the pedal on a street bike has a detent under first gear, not a stopper.)
	var gb := Gearbox.new()
	check(gb.gear == 0 and gb.label() == "N", "the bike starts in neutral")
	gb.shift_down()
	check(gb.gear == 1, "down from neutral is 1st")
	gb.shift_down()
	check(gb.gear == 0, "down from 1st is the neutral detent below first")
	gb.shift_up()
	check(gb.gear == 1, "up from neutral is 1st, never 2nd")
	gb.shift_up()
	check(gb.gear == 2, "up from 1st is 2nd")
	gb.shift_down()
	check(gb.gear == 1, "down from 2nd is 1st: a loaded downshift cannot land in neutral")
	gb.shift_down()
	check(gb.gear == 0, "and the next click down from 1st is neutral")
	gb.shift_down()
	check(gb.gear == 1, "nothing below neutral: the drum comes back to 1st")
	for i in 8:
		gb.shift_up()
	check(gb.gear == 6 and gb.label() == "6", "top gear stops at 6")
	var gear_ratios := Gearbox.ratios()
	check(absf(gear_ratios[0] - 37.0 / 12.0) < 0.001 and absf(gear_ratios[5] - 24.0 / 26.0) < 0.001, "gear ratios from the parts catalogue")
	check(absf(gear_ratios[1] - 33.0 / 17.0) < 0.001 and absf(gear_ratios[3] - 27.0 / 22.0) < 0.001, "2nd and 4th ratios from the catalogue")

	# single cylinder model builds and animates without errors
	var single := EngineSpec.new()
	single.cylinders = 1
	var model := EngineModel.new()
	get_root().add_child(model)
	model.build(single)
	model.update_crank(0.0)
	model.update_crank(180.0)
	model.update_crank(540.0)
	check(model.exhaust_ports().size() == 1 and model.highest_y() > model.crank_position().y, "single cylinder model builds with its port and a throttle body above the crank")
	model.queue_free()

	# every cylinder count uses the same unit design: build, animate, and check one rod per cylinder
	for count in [2, 4]:
		var multi := EngineSpec.new()
		multi.cylinders = count
		var multi_model := EngineModel.new()
		get_root().add_child(multi_model)
		multi_model.build(multi)
		multi_model.update_crank(90.0)
		check(multi_model._rods.size() == count and multi_model._pistons.size() == count, "%d-cylinder model has one rod and piston per cylinder" % count)
		multi_model.queue_free()

	# fuel: E85 burns 14.7/9.8 times the mass of petrol per kg of air; empty tank and lean misfire make no combustion
	var petrol := FuelTank.new()
	var e85 := FuelTank.new()
	e85.set_kind("e85")
	var p0 := petrol.mass_kg
	var e0 := e85.mass_kg
	var petrol_used := _cycles_fuel(cbr, petrol, 1.0, true)
	var e85_used := _cycles_fuel(cbr, e85, 1.0, true)
	var ratio := petrol_used / e85_used
	check(ratio > 0.6 and ratio < 0.73, "petrol uses 0.67x the E85 mass for the same air, got %.2f" % ratio)
	var empty := FuelTank.new()
	empty.mass_kg = 0.0
	check(_cycles_fuel(cbr, empty, 1.0, true) <= 0.0, "empty tank burns nothing")
	check(_cycles_fuel(cbr, FuelTank.new(), 1.4, true) <= 0.0, "lean misfire burns nothing")
	check(p0 > 0.0 and e0 > 0.0, "both tanks start with fuel")

	# engine: catch, idle, full throttle limiter, stop (neutral, no vehicle)
	var sim := EngineSim.new()
	_run(sim, cbr, 600, 0.0, true, true, true, false)
	check(sim.running, "engine catches and runs after cranking")
	_run(sim, cbr, 1200, 0.0, true, false, true, false)
	# no published idle speed for the K45 was found; the one owner report (xBHP) gives 1,100 to 1,200 warm and 1,300 to 1,600 cold
	check(sim.rpm > 1100.0 and sim.rpm < 1600.0, "idle in the owner-reported range (1,100 to 1,600), got %.0f" % sim.rpm)
	_run(sim, cbr, 2400, 1.0, true, false, true, false)
	var redline := cbr.redline_rpm
	check(sim.rpm <= redline * 1.01 and sim.rpm > redline * 0.88, "full throttle held at the fuel cut, got %.0f" % sim.rpm)
	_run(sim, cbr, 3600, 0.0, false, false, true, false)
	check(sim.rpm < 1.0 and not sim.running, "ignition off stops the engine")

	# spark advance grows with rpm, as the sweep expects
	check(EngineAir.spark_advance_deg(7000.0) > EngineAir.spark_advance_deg(1400.0), "spark advance grows with rpm")

	var torque_cyl := Cylinder.new()
	torque_cyl.setup(cbr.bore_mm, cbr.stroke_mm, cbr.compression_ratio)
	var man := EngineAir.new()
	var torque_tank := FuelTank.new()
	var dphi := 7000.0 * 6.0 * DT
	var ign := 720.0 - EngineAir.spark_advance_deg(7000.0)
	var torque_sum := 0.0
	var torque_n := 0
	for i in 300:
		var r := torque_cyl.advance(dphi, DT, man.pressure, EngineAir.T0, ign, true, torque_tank, 1.0)
		man.manifold_update(DT, 1.0, r.y / DT)
		if i >= 240:
			torque_sum += r.x
			torque_n += 1
	print("INFO: cylinder gas torque at 7000 rpm, wide open = %.2f N·m (not crank or wheel torque)" % (torque_sum / torque_n))


	# diagnostic: idle with the throttle closed, manifold settled
	var idle_cyl := Cylinder.new()
	idle_cyl.setup(cbr.bore_mm, cbr.stroke_mm, cbr.compression_ratio)
	var idle_man := EngineAir.new()
	var idle_tank := FuelTank.new()
	var idle_dphi := 1400.0 * 6.0 * DT
	var idle_ign := 720.0 - EngineAir.spark_advance_deg(1400.0)
	var idle_sum := 0.0
	var idle_n := 0
	for i in 600:
		var r := idle_cyl.advance(idle_dphi, DT, idle_man.pressure, EngineAir.T0, idle_ign, true, idle_tank, 1.0)
		idle_man.manifold_update(DT, 0.0, r.y / DT)
		if i >= 540:
			idle_sum += r.x
			idle_n += 1
	print("INFO: idle at 1400 rpm, throttle closed: torque %.3f N·m, manifold %.1f kPa" % [idle_sum / idle_n, idle_man.pressure / 1000.0])

	# vehicle: pulls away in first gear with the clutch feathered in
	var rider := EngineSim.new()
	_run(rider, cbr, 600, 0.0, true, true, true, false)
	rider.gear.gear = 1
	for i in 1200:
		var eng := minf(1.0, i / 60.0)
		rider.clutch_engage = eng
		rider.step(DT, cbr, 1.0, true, false, false, false, 1.0)
	check(rider.speed > 2.0, "bike pulls away in first gear, got %.2f m/s at %.0f rpm" % [rider.speed, rider.rpm])

	# wheels add a few percent to the mass that accelerates, and the driveline loses some of the torque
	var wheel_kg := cbr.wheel_equivalent_kg()
	check(wheel_kg > 8.0 and wheel_kg < 20.0, "wheel inertia adds 8 to 20 kg equivalent, got %.1f" % wheel_kg)
	var coast := EngineSim.new() # clutch locked in 2nd, ignition off: engine braking drags the bike down faster than the road alone
	coast.gear.gear = 2
	coast.speed = 15.0
	var free := EngineSim.new() # same bike in neutral
	free.speed = 15.0
	for i in 120:
		coast.step(DT, cbr, 0.0, false, false, false, false, 1.0)
		free.step(DT, cbr, 0.0, false, false, true, false, 1.0)
	check(coast.speed < free.speed, "engine braking slows the bike more than coasting in neutral")

	# brakes: 10 m/s comes to a stop within 1.5 s with the brake held
	var brk := EngineSim.new()
	brk.speed = 10.0
	brk.brake = 1.0
	for i in 90:
		brk.step(DT, cbr, 0.0, false, false, false, true, 1.0)
	check(brk.speed < 0.5, "brakes stop the bike, got %.2f m/s" % brk.speed)

	_test_exhaust(cbr)
	_test_layout(cbr)

	print("tests finished, failures: %d" % _fails)
	quit(1 if _fails > 0 else 0)


func _tube_layout(length_m: float) -> ExhaustLayout:
	var layout := ExhaustLayout.new()
	var pipe := ExhaustLayout.Pipe.new()
	pipe.kind = "primary"
	pipe.cyl = 0
	pipe.loss = 0.01
	pipe.pts = PackedVector3Array([Vector3.ZERO, Vector3(0.0, 0.0, -length_m * 10.0)])
	pipe.radii = PackedFloat32Array([0.2, 0.2])
	pipe.feeders = []
	layout.pipes.append(pipe)
	return layout


# Size of the tone at f Hz in a signal sampled at rate Hz (Hann-windowed single-bin DFT).
func _tone(x: PackedFloat32Array, f: float, rate: float) -> float:
	var re := 0.0
	var im := 0.0
	var n := x.size()
	for i in n:
		var w := TAU * f * i / rate
		var win := 0.5 - 0.5 * cos(TAU * i / n)
		re += x[i] * win * cos(w)
		im += x[i] * win * sin(w)
	return sqrt(re * re + im * im)


func _port_trace(layout: ExhaustLayout, seconds: float, rate: float) -> PackedFloat32Array:
	var gas := ExhaustGas.new()
	gas.build(layout)
	gas.add_energy(0, 2.0)
	var n := int(seconds * rate)
	var dt := 1.0 / rate
	var x := PackedFloat32Array()
	x.resize(n)
	for i in n:
		gas.advance(dt)
		x[i] = gas.port_pressure(0) - ExhaustGas.P0
	return x


func _coupled_torque(spec: EngineSpec, length_m: float) -> float:
	var cyl := Cylinder.new()
	cyl.setup(spec.bore_mm, spec.stroke_mm, spec.compression_ratio)
	cyl.set_cams(spec)
	var gas := ExhaustGas.new()
	gas.build(_tube_layout(length_m))
	var tank := FuelTank.new()
	var rpm := 6000.0
	var dt := Cylinder.MAX_FLOW_DT
	var dphi := rpm * 6.0 * dt
	var ign := 720.0 - EngineAir.spark_advance_deg(rpm)
	var sum := 0.0
	var n := 0
	var steps := int(720.0 * 12.0 / dphi)
	for i in steps:
		var res := cyl.advance(dphi, dt, Cylinder.P0, Cylinder.T0, ign, true, tank, 1.0, true, false, gas.port_pressure(0), gas.port_temperature(0))
		gas.apply_valve(0, cyl.exhaust_mdot, cyl.pipe_power())
		gas.advance(dt)
		if i > steps / 2:
			sum += res.x
			n += 1
	return sum / maxf(n, 1.0)


func _test_exhaust(cbr: EngineSpec) -> void:
	# layout: each header type routes real pipes that end in one open tail.
	# 4-cyl "stock" resolves to 4-2-1 (resolve_header, docs/engine_physics/20_header_topology.md):
	# 4 primaries + 2 secondaries + collector + catalyst + mid + muffler + tail = 11 pipes.
	var tails := {}
	for cfg in [[1, "stock", 5], [1, "4-1", 5], [4, "stock", 11], [4, "4-1", 9], [4, "4-2-1", 11]]:
		var sp := EngineSpec.new()
		sp.cylinders = cfg[0]
		sp.displacement_cc = 150.0 * cfg[0]
		sp.header = cfg[1]
		var lay := ExhaustLayout.build(sp)
		check(lay.pipes.size() == cfg[2], "%d cyl %s exhaust has %d pipes, got %d" % [cfg[0], cfg[1], cfg[2], lay.pipes.size()])
		var primaries := 0
		for i in lay.pipes.size():
			var pipe := lay.pipes[i]
			check(pipe.length_m() > 0.02 and pipe.area_m2() > 0.0, "%s has a length and a bore" % pipe.name)
			for f in pipe.feeders:
				check(f < i, "pipes are listed upstream first")
			if pipe.kind == "primary":
				primaries += 1
				check(pipe.length_m() > 0.2 and pipe.length_m() < 0.8, "%s primary is %.2f m, expected 0.2 to 0.8 m" % [cfg[1], pipe.length_m()])
		check(primaries == cfg[0], "one primary per cylinder")
		check(lay.pipes[-1].kind == "tail", "the last pipe is the tailpipe")
		var muffler: ExhaustLayout.Pipe = lay.pipes[-2]
		check(muffler.area_m2(muffler.outer_radii()) > 4.0 * lay.pipes[-3].area_m2(), "the muffler is much wider than the pipe feeding it")
		tails[cfg[1] + str(cfg[0])] = lay.total_length_m()
		# what the eye checks: nothing inside the rear tyre or the ground, and the muffler does not stick out behind the tyre
		var tyre_r := Drivetrain.tire_outer_radius()
		var axle := Vector3(0.0, Ground.Y + tyre_r, -5.95)
		var clearance := 99.0
		var intrusion := 0.0
		for pipe in lay.pipes:
			for k in pipe.pts.size():
				var q: Vector3 = pipe.pts[k]
				clearance = minf(clearance, q.y - pipe.outer_radii()[k] - Ground.Y)
				var rad := Vector2(q.y - axle.y, q.z - axle.z).length()
				if absf(q.x) < ExhaustLayout.TYRE_HALF_WIDTH + pipe.outer_radii()[k]:
					intrusion = maxf(intrusion, tyre_r + pipe.outer_radii()[k] - rad)
		check(clearance > 0.1, "%d cyl %s exhaust clears the ground, got %.2f units" % [cfg[0], cfg[1], clearance])
		check(intrusion <= 0.0, "%d cyl %s exhaust stays out of the rear tyre, got %.2f units inside" % [cfg[0], cfg[1], intrusion])
		check(lay.pipes[-1].pts[-1].z > axle.z - tyre_r - 0.35, "%d cyl %s muffler ends within the tyre's rear edge, at z %.2f" % [cfg[0], cfg[1], lay.pipes[-1].pts[-1].z])
	check(tails["4-14"] > tails["stock4"], "a 4-1 header is longer than the stock manifold")
	check(tails["4-14"] > 0.8 and tails["4-14"] < 3.5, "total exhaust length is plausible, got %.2f m" % tails["4-14"])

	# a closed-open tube rings near c/4L. The gas solver is lossy, so the peak may sit a little off the ideal.
	var trace_rate := 4000.0
	for length_m: float in [0.5, 0.8]:
		var x := _port_trace(_tube_layout(length_m), 0.2, trace_rate)
		var c := ExhaustGas.ambient_sound_speed()
		var f1 := c / (4.0 * length_m)
		var mag1 := 0.0
		var peak_f := f1
		for k in 17:
			var f := f1 * (0.7 + 0.0375 * k)
			var mag := _tone(x, f, trace_rate)
			if mag > mag1:
				mag1 = mag
				peak_f = f
		var mag2 := _tone(x, 2.0 * f1, trace_rate)
		print("DEBUG: length=%.1f f1=%.0f peak=%.0f mag1=%.1f mag2=%.1f" % [length_m, f1, peak_f, mag1, mag2])
		check(absf(peak_f / f1 - 1.0) < 0.25, "%.1f m pipe rings near c/4L = %.0f Hz, peak %.0f" % [length_m, f1, peak_f])
		check(mag1 > mag2, "%.1f m pipe quarter-wave is stronger than the even harmonic (%.1f vs %.1f)" % [length_m, mag1, mag2])

	# a sudden area increase transmits into the wide pipe and does not leave the port looking like a plain tube
	var straight := _port_trace(_tube_layout(0.8), 0.03, trace_rate)
	var step_layout := ExhaustLayout.new()
	var narrow := ExhaustLayout.Pipe.new()
	narrow.kind = "primary"
	narrow.cyl = 0
	narrow.loss = 0.01
	narrow.pts = PackedVector3Array([Vector3.ZERO, Vector3(0.0, 0.0, -4.0)])
	narrow.radii = PackedFloat32Array([0.15, 0.15])
	step_layout.pipes.append(narrow)
	var wide := ExhaustLayout.Pipe.new()
	wide.kind = "tail"
	wide.loss = 0.01
	wide.feeders = [0]
	wide.pts = PackedVector3Array([Vector3(0.0, 0.0, -4.0), Vector3(0.0, 0.0, -8.0)])
	wide.radii = PackedFloat32Array([0.45, 0.45])
	step_layout.pipes.append(wide)
	var stepped := ExhaustGas.new()
	stepped.build(step_layout)
	stepped.add_energy(0, 2.0)
	var step_port := PackedFloat32Array()
	var transmitted := 0.0
	var n := int(0.03 * trace_rate)
	for i in n:
		stepped.advance(1.0 / trace_rate)
		step_port.append(stepped.port_pressure(0) - ExhaustGas.P0)
		transmitted = maxf(transmitted, absf(stepped.station_pressure(1) - ExhaustGas.P0))
	var port_gap := 0.0
	for i in mini(straight.size(), step_port.size()):
		port_gap = maxf(port_gap, absf(straight[i] - step_port[i]))
	print("DEBUG: area step transmitted %.0f Pa, port difference %.0f Pa" % [transmitted, port_gap])
	check(transmitted > 200.0, "area increase transmits a wave, got %.0f Pa" % transmitted)
	check(port_gap > 200.0, "area increase reflects at the port, difference %.0f Pa" % port_gap)

	var short_tq := _coupled_torque(cbr, 0.25)
	var long_tq := _coupled_torque(cbr, 1.6)
	print("DEBUG: coupled torque short %.3f long %.3f" % [short_tq, long_tq])
	# The present finite-volume model keeps the reflected-wave torque effect deliberately modest,
	# but the two lengths must still produce measurably different, finite results.
	check(absf(short_tq - long_tq) > 0.001, "header length changes gas torque (short %.3f, long %.3f N·m)" % [short_tq, long_tq])

	# wide-open tail flow stays finite, and two headers do not make the same note.
	# stock resolves to 4-2-1 for a four (doc 20), so the distinct pair is 4-1 vs 4-2-1.
	var rendered := {}
	for header in ["4-1", "4-2-1"]:
		var sp := EngineSpec.new()
		sp.cylinders = 4
		sp.displacement_cc = 600.0
		sp.header = header
		var flow_sim := EngineSim.new()
		flow_sim.exhaust_solver = true
		flow_sim.set_audio_layout(ExhaustLayout.build(sp), sp.cylinders)
		var snd := EngineSound.new()
		snd.setup(sp)
		var dt := 1.0 / 400.0
		for i in 160:
			flow_sim.rpm = 8000.0
			flow_sim.omega = 8000.0 * TAU / 60.0
			flow_sim.running = true
			flow_sim.step(dt, sp, 1.0, true, false, true, false, 1.0)
			if i >= 80 and flow_sim.exhaust != null:
				snd.push_flow(flow_sim.exhaust.take_flow())
			elif flow_sim.exhaust != null:
				flow_sim.exhaust.take_flow()
		var peak := 0.0
		var energy := 0.0
		var bad := 0
		for fr in snd.render(int(0.2 * EngineSound.RATE)):
			if is_nan(fr.x) or is_inf(fr.x):
				bad += 1
			peak = maxf(peak, absf(fr.x))
			energy += fr.x * fr.x
		print("DEBUG: header=%s peak=%.4f energy=%.4f" % [header, peak, energy])
		check(bad == 0 and peak <= 1.0, "%s header sound is finite and bounded, peak %.2f" % [header, peak])
		check(energy > 0.1, "%s header makes sound at 8,000 rpm (energy %.4f)" % [header, energy])
		rendered[header] = energy
		snd.free()
	check(absf(rendered["4-1"] - rendered["4-2-1"]) > 0.001 * maxf(rendered["4-1"], 0.001), "4-1 and 4-2-1 headers do not sound the same (energies %.2f and %.2f)" % [rendered["4-1"], rendered["4-2-1"]])

	# AMG M276 V6 preset: load and run a few simulation steps
	if Presets.PRESETS.has("amg_m276_v6"):
		var amg: Dictionary = Presets.PRESETS["amg_m276_v6"]
		var amg_spec := EngineSpec.new()
		for key in amg:
			if key in amg_spec:
				amg_spec.set(key, amg[key])
		check(amg_spec.validation_warning() == "", "AMG M276 preset validates: " + amg_spec.validation_warning())
		if not amg_spec.ecu_binary.is_empty():
			var ecu_parser := ECUBinaryParser.new()
			check(ecu_parser.load_binary(amg_spec.ecu_binary), "ECU binary failed to load: " + ecu_parser.get_error())
		var sim := EngineSim.new()
		sim.exhaust_solver = true
		sim.rpm = 3000.0
		sim.omega = 3000.0 * TAU / 60.0
		sim.running = true
		for i in 60:
			sim.step(DT, amg_spec, 1.0, true, false, true, false, 1.0)
		check(sim.rpm > 0.0, "AMG M276 sim runs and produces RPM: %.1f" % sim.rpm)

	# Sizes and positions of the drawn parts against the simulation and the real bike.
func _test_layout(cbr: EngineSpec) -> void:
	var model := EngineModel.new()
	get_root().add_child(model)
	model.build(cbr)
	var crank := model.crank_position()
	var height_cm := (crank.y - Ground.Y) * 10.0
	check(height_cm > 25.0 and height_cm < 33.0, "crank sits 25 to 33 cm above the ground, got %.1f cm" % height_cm)
	check(crank.y - EngineModel.ENGINE_LOW > Ground.Y + ExhaustLayout.GROUND_CLEARANCE + 2.0 * ExhaustLayout.COLLECTOR_R, "the engine sits above the exhaust, which keeps the ground clearance")

	# primary drive: the teeth give the spec reduction, and the clutch sits a gear-centre-distance behind the crank
	var teeth := GearboxModel.primary_teeth(cbr)
	var ratio := float(teeth.y) / teeth.x
	check(absf(ratio / cbr.primary_ratio - 1.0) < 0.01, "primary gears give the spec ratio %.2f, got %.3f" % [cbr.primary_ratio, ratio])
	var main := GearboxModel.mainshaft_position(crank, cbr)
	var counter := GearboxModel.countershaft_position(crank, cbr)
	check(absf((crank.z - main.z) - GearboxModel.primary_distance(cbr)) < 0.001, "mainshaft is the primary centre distance behind the crank")
	# the estimated 1.5 mm module is the least the distance can be; the gear stack must also stand behind the crankcase
	check(crank.z - main.z >= GearboxModel.MODULE * (teeth.x + teeth.y) * 0.5 - 0.001, "the primary distance is at least the estimated-module distance")
	check(crank.z - main.z >= EngineModel.crankcase_reach(cbr) + GearboxModel.main_tip_radius(cbr), "the mainshaft's biggest gear clears the crankcase, %.3f behind the crank" % (crank.z - main.z))
	check(absf(GearboxModel.primary_module(cbr) * (teeth.x + teeth.y) * 0.5 - GearboxModel.primary_distance(cbr)) < 1e-6, "the primary gears mesh at the primary distance")
	check(counter.z < main.z, "the front sprocket sits behind the clutch, so the chain leaves toward the rear wheel")
	for i in Gearbox.MAIN_TEETH.size():
		var centre: float = GearboxModel.MODULE * (Gearbox.MAIN_TEETH[i] + Gearbox.COUNTER_TEETH[i]) * 0.5
		check(absf(centre - GearboxModel.SHAFT_GAP) < 0.03, "gear pair %d meshes at the shaft spacing, centre distance %.3f" % [i + 1, centre])

	# the chain runs outside the tyre, and the tank holds the simulated fuel
	check(Drivetrain.CHAIN_X > ExhaustLayout.TYRE_HALF_WIDTH + 0.1, "the chain plane is outside the rear tyre")

	# valves open by the Cylinder lift at the Cylinder timing: shut at firing TDC, intake open mid-intake, exhaust open mid-exhaust
	model.update_crank(0.0)
	check(absf(model.valve_lift(0)) < 0.0001 and absf(model.valve_lift(2)) < 0.0001, "valves are shut at firing top dead centre")
	model.update_crank(0.5 * (Cylinder.INTAKE_OPEN + Cylinder.INTAKE_CLOSE))
	check(absf(model.valve_lift(0) - Cylinder.INTAKE_LIFT * 10.0) < 0.001 and absf(model.valve_lift(2)) < 0.0001, "intake valves reach their peak lift mid-intake, exhaust shut")
	model.update_crank(0.5 * (Cylinder.EXHAUST_OPEN + Cylinder.EXHAUST_CLOSE))
	check(absf(model.valve_lift(2) - Cylinder.EXHAUST_LIFT * 10.0) < 0.001 and absf(model.valve_lift(0)) < 0.0001, "exhaust valves reach their peak lift mid-exhaust, intake shut")
	# A flat follower measures support, not the polar radius of a lobe vertex.
	for intake in [true, false]:
		var lobe_spec := EngineSpec.new()
		lobe_spec.cam_lobe_profile = EngineSpec.CamLobeProfile.HALF_SINE
		lobe_spec.intake_lobe_profile = -1
		lobe_spec.exhaust_lobe_profile = -1
		var lobe := EngineModel._lobe_outline(intake, lobe_spec)
		var max_error := 0.0
		for phi in range(0,720,10):
			var normal := Vector2.UP.rotated(deg_to_rad(phi * 0.5))
			var support := -INF
			for point in lobe:
				support = maxf(support, point.dot(normal))
			max_error = maxf(max_error,absf(support - EngineModel.CAM_BASE - Cylinder.valve_lift(lobe_spec,intake,phi)*Units.M_TO_SCENE))
		check(max_error < 0.00001, "flat follower reconstructs %s lift" % ("intake" if intake else "exhaust"))
	var tank := FuelTankModel.new()
	var litres := tank.size.x * tank.size.y * tank.size.z # bounding box, not the shaped tank's internal volume
	check(absf(litres - FuelTank.TANK_LITRES) < 0.3, "the tank's reference bounding volume scales with capacity")
	tank.free()
	model.queue_free()
