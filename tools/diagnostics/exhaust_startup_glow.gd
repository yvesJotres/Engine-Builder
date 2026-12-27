extends SceneTree

# Controlled reenactment of the reported two-inner-header pattern. These
# boundary inputs are illustrative, not BMW temperature or ECU measurements.
const STEP := 1.0 / 60.0
const WARMUP_END_S := 25.0
const DURATION_S := 45.0
const OUTPUT := "res://.godot"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var layout := ExhaustLayout.build(DynoRunner.spec_for("honda_cbr1000rrr_sp"))
	var exhaust := Exhaust.new()
	root.add_child(exhaust)
	exhaust.build(layout)
	var runner_indices := PackedInt32Array([-1, -1, -1, -1])
	for index in layout.pipes.size():
		var cylinder := layout.pipes[index].cyl
		if cylinder >= 0 and cylinder < runner_indices.size():
			runner_indices[cylinder] = index
	if runner_indices.has(-1):
		push_error("Startup glow demo requires four identifiable header runners")
		quit(1)
		return

	var headless := DisplayServer.get_name() == "headless"
	var capture := "--capture" in OS.get_cmdline_user_args() and not headless
	var caption: Label
	if not headless:
		caption = _set_up_view(layout, runner_indices)
	var stills := [0, 17, 25, 37]
	var first_glow := -1.0
	var last_glow := -1.0
	var other_surfaces_glowed := false
	var start_ms := Time.get_ticks_msec()
	for frame in range(int(DURATION_S / STEP) + 1):
		var seconds := frame * STEP
		while not headless and not capture and Time.get_ticks_msec() - start_ms < seconds * 1000.0:
			await process_frame
		if frame > 0:
			var warmup := smoothstep(0.0, 2.0, seconds) * (1.0 - smoothstep(WARMUP_END_S - 0.5, WARMUP_END_S + 1.5, seconds))
			var inner_gas := lerpf(540.0, 1400.0, warmup)
			var outer_gas := lerpf(540.0, 690.0, warmup)
			var ports: Array[float] = [outer_gas, inner_gas, inner_gas, outer_gas]
			exhaust.update_heat((inner_gas + outer_gas) * 0.5, STEP,
				lerpf(0.005, 0.034, warmup), ExhaustHeat.AMBIENT_C, ports)
		if exhaust.part_glow(runner_indices[1]) > 0.001 and exhaust.part_glow(runner_indices[2]) > 0.001:
			if first_glow < 0.0:
				first_glow = seconds
			last_glow = seconds
		for index in layout.pipes.size():
			if index != runner_indices[1] and index != runner_indices[2] and exhaust.part_glow(index) > 0.0:
				other_surfaces_glowed = true
		if caption != null:
			caption.text = "Startup glow study   %04.1f s\nHeader walls: %s °C" % [seconds, _temperatures(exhaust, runner_indices)]
		if frame % 60 == 0 and int(seconds) in stills:
			print("t=%.0f s | header wall at engine outlet: %s C" % [seconds, _temperatures(exhaust, runner_indices)])
			if capture:
				await process_frame
				await RenderingServer.frame_post_draw
				var result := root.get_texture().get_image().save_png(OUTPUT.path_join("startup-glow-%02d.png" % int(seconds)))
				if result != OK:
					push_error("Could not save demo frame: " + error_string(result))
					quit(1)
					return
	var passed := (
		first_glow > 0.0 and last_glow - first_glow >= 10.0 and last_glow - first_glow <= 15.0
		and not other_surfaces_glowed and exhaust.part_glow(runner_indices[1]) == 0.0
	)
	print("Inner headers above the demo visibility threshold: %.1f–%.1f s. Other surfaces %s." % [
		first_glow, last_glow, "glowed" if other_surfaces_glowed else "stayed dark"])
	print("Startup glow study: " + ("PASS" if passed else "FAIL"))
	quit(0 if passed else 1)


func _temperatures(exhaust: Exhaust, runners: PackedInt32Array) -> String:
	var temperatures := PackedStringArray()
	for index in runners:
		temperatures.append("%d" % roundi(exhaust.part_wall_c(index)))
	return "  /  ".join(temperatures)


func _set_up_view(layout: ExhaustLayout, runners: PackedInt32Array) -> Label:
	var center := layout.pipes[runners[1]].pts[0].lerp(layout.pipes[runners[2]].pts[0], 0.5)
	center.y -= 1.7
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = center + Vector3(0.8, 1.5, 11.0)
	camera.look_at(center, Vector3.UP)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 6.6
	camera.current = true
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.018, 0.018, 0.021)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.56, 0.60, 0.72)
	world.environment.ambient_light_energy = 0.22
	root.add_child(world)
	var light := DirectionalLight3D.new()
	root.add_child(light)
	light.rotation_degrees = Vector3(-18, 135, 0)
	light.light_energy = 0.25
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var caption := Label.new()
	caption.position = Vector2(28, 22)
	caption.add_theme_font_size_override("font_size", 23)
	layer.add_child(caption)
	return caption
