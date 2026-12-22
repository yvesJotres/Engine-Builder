extends SceneTree

# The valvetrain layer: bounded and finite across the rpm sweep, silent when stopped or two-stroke, clicks follow rpm,
# repeatable, and no clipping at block edges. Exits 1 on any failure.
# Run: godot --headless --path . -s res://tests/unit/audio/valvetrain_layer_test.gd

const LAYER := preload("res://scripts/audio/layers/valvetrain_layer.gd")
const RATE := 44100

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func ctx(rpm: float) -> SoundContext:
	var c := SoundContext.new()
	c.rpm = rpm
	c.running = true
	c.four_stroke = true
	c.cylinders = 4
	c.valves_per_cylinder = 4
	return c


# Renders seconds of audio from a fresh layer, in blocks of block frames.
func render(c: SoundContext, seconds: float, block: int) -> PackedFloat32Array:
	var layer = LAYER.new()
	var total := int(seconds * RATE)
	var all := PackedFloat32Array()
	all.resize(total)
	var done := 0
	while done < total:
		var n := mini(block, total - done)
		var part: PackedFloat32Array = layer.render(n, c)
		for i in n:
			all[done + i] = part[i]
		done += n
	return all


# Renders seconds from a layer configured for spec, with the given cylinder phases held at a fixed crank speed (the phases advance
# with the crank, as the game does).
func render_phased(spec: EngineSpec, rpm: float, fire: PackedFloat32Array, seconds: float) -> PackedFloat32Array:
	var layer = LAYER.new()
	layer.configure(spec)
	var c := ctx(rpm)
	var out := PackedFloat32Array()
	var crank := 0.0
	for block in int(seconds * RATE / 441.0):
		var phases := PackedFloat32Array()
		for f in fire:
			phases.append(fposmod(crank + f, 720.0))
		c.cylinder_phase_deg = phases
		out.append_array(layer.render(441, c))
		crank = fposmod(crank + rpm * 6.0 / RATE * 441.0, 720.0)
	return out


func max_abs(s: PackedFloat32Array) -> float:
	var peak := 0.0
	for x in s:
		peak = maxf(peak, absf(x))
	return peak


func rms(s: PackedFloat32Array) -> float:
	var acc := 0.0
	for x in s:
		acc += x * x
	return sqrt(acc / maxf(float(s.size()), 1.0))


func count_over(s: PackedFloat32Array, level: float) -> int:
	var n := 0
	for x in s:
		if absf(x) > level:
			n += 1
	return n


# One game tick often drains as 512 + 223 frames. Both chunks must
# follow the same crank rotation as a single 735-frame render.
func _valves_only(chunks: Array[int], rpm := 12000.0) -> PackedVector2Array:
	var spec := EngineSpec.new()
	spec.cylinders = 4
	var player := EngineSound.new()
	player.setup(spec)
	player.drive = ctx(rpm)
	player.rpm = player.drive.rpm
	player.drive.cylinder_phase_deg = PackedFloat32Array([31.25, 211.25, 571.25, 391.25])
	for i in player._layers.layer_count():
		if player._layers._names[i] != "valvetrain":
			player._layers.set_gain(i, 0.0)
	var silence := PackedFloat32Array()
	silence.resize(735)
	player.push_flow(silence)
	var result := PackedVector2Array()
	for size in chunks:
		result.append_array(player.render(size))
	player.free()
	return result


func _init() -> void:
	var whole := _valves_only([735])
	check(whole == _valves_only([512, 223]) and whole.count(Vector2.ZERO) < 735, "splitting a block repeated or lost valve events")
	check(_valves_only([735], 1400.0) == _valves_only([512, 223], 1400.0), "splitting a block changed the chain at idle")
	# 1: finite and bounded across the rpm sweep
	for rpm in [600.0, 1500.0, 4000.0, 9000.0]:
		var s := render(ctx(rpm), 2.0, 441)
		var all_finite := true
		for x in s:
			if not is_finite(x):
				all_finite = false
		check(all_finite, "non-finite sample at %s rpm" % str(rpm))
		check(max_abs(s) <= 0.25, "peak %s at %s rpm is above 0.25" % [str(max_abs(s)), str(rpm)])

	# 2: silent when the engine is stopped, and for a two-stroke
	var stopped := ctx(3000.0)
	stopped.running = false
	check(max_abs(render(stopped, 0.5, 441)) == 0.0, "not silent when the engine is stopped")
	var two := ctx(3000.0)
	two.four_stroke = false
	check(max_abs(render(two, 0.5, 441)) == 0.0, "not silent for a two-stroke")

	# 3: there is sound at idle
	check(rms(render(ctx(1200.0), 1.0, 441)) > 0.0, "no sound at idle")

	# 4: more valve events at 6000 rpm than at 1200 rpm
	var fast := count_over(render(ctx(6000.0), 1.0, 441), 0.05)
	var slow := count_over(render(ctx(1200.0), 1.0, 441), 0.05)
	check(fast > slow, "6000 rpm has %d samples over 0.05, 1200 rpm has %d; expected more at 6000" % [fast, slow])

	# 5: same context, same output
	var first := render(ctx(2500.0), 1.0, 441)
	var second := render(ctx(2500.0), 1.0, 441)
	check(first == second, "two fresh instances give different output")

	# 6: block size does not change the level, so no clipping at block edges
	var small := render(ctx(3000.0), 1.0, 441)
	var big := render(ctx(3000.0), 1.0, 2205)
	check(max_abs(small) <= 0.25 and max_abs(big) <= 0.25, "block edges exceed 0.25 (441: %s, 2205: %s)" % [str(max_abs(small)), str(max_abs(big))])

	# 7: configured cam timing with live cylinder phases still renders cleanly
	var spec := EngineSpec.new()
	spec.cylinders = 4
	spec.valves_per_cylinder = 4
	var phased_layer = LAYER.new()
	phased_layer.configure(spec)
	var phased_ctx := ctx(1500.0)
	phased_ctx.cylinder_phase_deg = PackedFloat32Array([0.0, 180.0, 540.0, 360.0])
	var phased := PackedFloat32Array()
	for i in 100:
		phased.append_array(phased_layer.render(441, phased_ctx))
	check(max_abs(phased) <= 0.25, "phased valve events peak at %s, above 0.25" % str(max_abs(phased)))
	check(rms(phased) > 0.0, "phased valve events make no sound")

	# 8: an impact is an impulse into a fixed structure, so the sound is linear in the events: two events together sound as the two
	# sounded alone. Tiny lobes keep the clicks well inside the linear part of the soft ceiling.
	var lin_spec := EngineSpec.new()
	lin_spec.cylinders = 4
	lin_spec.valves_per_cylinder = 4
	lin_spec.intake_lift_mm = 0.6
	lin_spec.exhaust_lift_mm = 0.5
	var events_a := render_phased(lin_spec, 5000.0, PackedFloat32Array([0.0]), 0.5)
	var events_b := render_phased(lin_spec, 5000.0, PackedFloat32Array([180.0]), 0.5)
	var events_ab := render_phased(lin_spec, 5000.0, PackedFloat32Array([0.0, 180.0]), 0.5)
	var worst := 0.0
	for i in events_ab.size():
		worst = maxf(worst, absf(events_ab[i] - events_a[i] - events_b[i]))
	check(max_abs(events_ab) > 0.0, "the linearity test made no sound")
	# what is left is the soft ceiling's own curve, about (peak / 0.2)^2 / 3 of the peak; a noise-driven click would differ by far more
	check(worst < 5e-3 * max_abs(events_ab) + 1e-6, "two events together differ from the two alone by %s (peak %s)" % [str(worst), str(max_abs(events_ab))])

	# 9: the impact goes with the valve's speed, so with rpm: doubling the speed doubles the click and doubles how often it sounds,
	# a rise of about 9 dB in rms (clicks of one cylinder, far enough apart not to overlap, with the chain off above 5000 rpm)
	var slow_clicks := render_phased(lin_spec, 5000.0, PackedFloat32Array([0.0]), 1.0)
	var fast_clicks := render_phased(lin_spec, 10000.0, PackedFloat32Array([0.0]), 1.0)
	var ratio := rms(fast_clicks) / maxf(rms(slow_clicks), 1e-12)
	# 2.0 would be amplitude alone; the rate adds up to a further 1.41, less where the ringing of neighbouring clicks overlaps (measured 2.39)
	check(ratio > 2.0 and ratio < 3.3, "doubling rpm changed the rms by %s times; between 2.0 and 2.83 is expected" % str(ratio))

	# No chain above 5000 rpm. Only the valve's motion and moving mass should drive each click.
	var phase := PackedFloat32Array([0.0])
	spec.redline_rpm = 9000.0
	var normal := render_phased(spec, 6000.0, phase, 0.5)
	spec.redline_rpm = 18000.0
	check(normal == render_phased(spec, 6000.0, phase, 0.5), "changing the limiter changed valve impacts at fixed speed")
	var shallow := render_phased(lin_spec, 6000.0, phase, 0.5)
	check(rms(shallow) > 0.0 and rms(shallow) < rms(normal), "shallower lobes should transfer less momentum")
	spec.intake_valve_mm *= 0.5
	spec.exhaust_valve_mm *= 0.5
	var lighter := render_phased(spec, 6000.0, phase, 0.5)
	var mass_ratio := rms(lighter) / maxf(rms(normal), 1e-12)
	check(mass_ratio >= 0.24 and mass_ratio < 0.30, "halving valve diameter should roughly quarter the impulse, got %s" % mass_ratio)
	spec.intake_lift_mm = 0.0
	spec.exhaust_lift_mm = 0.0
	check(max_abs(render_phased(spec, 6000.0, phase, 0.5)) == 0.0, "a stationary valve clicked")

	print("valvetrain_layer_test: %s" % ("PASSED" if _fails == 0 else "FAILED"))
	quit(0 if _fails == 0 else 1)
