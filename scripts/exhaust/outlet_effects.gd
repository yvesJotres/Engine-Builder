extends Node3D

class Outlet:
	var flame := BackfireFlame.new()
	var fume := ExhaustFume.new()
	var index: int
	var fraction: float

var outlets: Array[Outlet] = []
var episode_j := 0.0

func configure(layout: ExhaustLayout, ambient_k: float) -> void:
	episode_j = 0.0
	var total := 0.0
	var count := 0
	for i in range(layout.pipes.size()-1, -1, -1):
		var pipe = layout.pipes[i]
		if pipe.kind != "tail" or pipe.pts.size() < 2 or pipe.radii.is_empty():
			continue
		var radius: float = pipe.radii[-1]
		if layout.insert_area_m2 > 0.0:
			radius = minf(radius, sqrt(layout.insert_area_m2 / PI) * Units.M_TO_SCENE)
		if radius <= 0.0:
			continue
		if count == outlets.size():
			var extra := Outlet.new()
			add_child(extra.flame)
			add_child(extra.fume)
			extra.flame.build()
			extra.fume.build()
			outlets.append(extra)
		var outlet := outlets[count]
		count += 1
		outlet.index = i
		outlet.fraction = radius * radius
		total += outlet.fraction
		var axis: Vector3 = pipe.pts[-1] - pipe.pts[-2]
		outlet.flame.configure(radius)
		outlet.flame.place(pipe.pts[-1], axis)
		outlet.fume.configure(radius, ambient_k)
		outlet.fume.place(pipe.pts[-1], axis)
	while outlets.size() > count:
		var old: Outlet = outlets.pop_back()
		old.flame.free()
		old.fume.free()
	# The solver reports aggregate volume flow and burn energy. Approximate
	# individual branches with equal exit velocity, conserving both totals.
	for outlet in outlets:
		outlet.fraction /= total

func advance(dt: float, sim: EngineSim, spec: EngineSpec, pipes: Exhaust, throttle: float, fan: bool, samples := PackedFloat32Array()) -> void:
	var mixture := sim.o2_lambda()
	var mass := sim._exhaust_mdot_mean
	if spec.stroke_type == "two_stroke":
		mass = sim.fuel_flow * 0.001 * (1.0 + sim.fuel.afr * clampf(mixture,0.0,1.5))
	if sim.rpm <= 0.0:
		mass = 0.0
	# A port monitor contains valve flow, not tail flow. NAN requests the
	# mass/density fallback. A measured zero or reverse pulse is a real stop.
	var pulse := NAN
	if sim.uses_pipe_sound() and not sim.monitor_ports:
		if not samples.is_empty():
			pulse = outward_flow(samples)
		elif sim._pipe_feedback() or sim._slip_on == null:
			pulse = sim.exhaust.tail_volume_flow()
	if sim.rpm <= 0.0:
		pulse = 0.0
	var firing := sim.running and mixture > 0.0 and mixture < 5.0
	var inlet := sim.exhaust_temp_c() + 273.15
	for outlet in outlets:
		outlet.fume.advance(dt, inlet, mass * outlet.fraction, pulse * outlet.fraction, mixture,
				pipes.part_wall_c(outlet.index)+273.15, spec.ambient_temp_k, spec.ambient_pressure_pa, firing, fan)
		outlet.flame.set_conditions(throttle, sim.rpm, spec.redline_rpm, outlet.fume._gas_k-273.15, outlet.fume._speed, mixture)
		if sim.last_backfire_j > episode_j and outlet.flame.visible_now():
			outlet.flame.set_energy(sim.last_backfire_j * outlet.fraction)
		outlet.flame.update(dt)
	episode_j = sim.last_backfire_j

# Integrate the outgoing part of the 44.1 kHz solver trace. Sampling only
# the final substep aliases the firing frequency against the render rate.
static func outward_flow(samples: PackedFloat32Array) -> float:
	var total := 0.0
	for q in samples:
		total += maxf(q, 0.0)
	return total / samples.size() if not samples.is_empty() else 0.0

func set_paused(paused: bool) -> void:
	for outlet in outlets:
		outlet.fume._particles.speed_scale = 0.0 if paused else 1.0
		for pool in outlet.flame._bursts:
			pool.speed_scale = 0.0 if paused else 1.0

func pop(joules: float) -> void:
	episode_j = joules
	for outlet in outlets:
		outlet.flame.pop(joules * outlet.fraction)
