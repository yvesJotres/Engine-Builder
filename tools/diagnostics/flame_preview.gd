extends SceneTree

# Controlled visual inputs exercise the live effects without injecting engine events.
var scene
var frame := 0
var start := 0
var times: Array[int] = []
var prefix: String
var gas := false
var test_speed := 0.0

class Driver extends Node:
	var tick: Callable
	func _process(_delta: float) -> void:
		tick.call()

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("Pass an output prefix after -- and optionally 'sequence'")
		quit(1)
		return
	prefix = args[0]
	gas = args.has("gas")
	if args.size() > 2:
		test_speed = args[2].to_float()
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	PanelPresets.select_preset(scene._panel, scene._panel._preset_ids.find("honda_cbr1000rrr_sp"), false)
	scene.flush_rebuild()
	scene._on_quality_changed(1)
	for layer in scene.find_children("*","CanvasLayer",true,false):
		if not scene._garage.is_ancestor_of(layer):
			layer.visible = false
	scene._orbit.target = scene._tail_tip + scene._tail_dir * 0.85
	scene._orbit.yaw = 1.83 if scene._tail_tip.x >= 0 else -1.83
	scene._orbit.pitch = 0.08
	scene._orbit.distance = 3.3
	print("tip ", scene._tail_tip, " axis ", scene._tail_dir, " size ", root.size)
	var driver := Driver.new()
	driver.tick = _burst
	driver.process_priority = 5
	root.add_child(driver)
	for i in 270:
		frame = i
		await RenderingServer.frame_post_draw
		if i in [48, 96, 98, 103, 129] or (gas and i in [185, 265]):
			root.get_texture().get_image().save_png(prefix + str(i) + ".png")
		if args.has("sequence") and i >= 92 and i < 120:
			var still := root.get_texture().get_image()
			still.resize(900, roundi(900.0 * still.get_height() / still.get_width()), Image.INTERPOLATE_LANCZOS)
			still.save_png(prefix + "-frame-%03d.png" % i)
		if i >= 150:
			var now := Time.get_ticks_usec()
			if start > 0:
				times.append(now-start)
			start = now
	times.sort()
	if not gas:
		print("Burst stress FPS ", times.size()*1000000.0/times.reduce(func(a,b): return a+b), " p95 ms ", times[int(times.size()*0.95)]/1000.0)
	driver.queue_free()
	quit()

func _burst() -> void:
	var flame: BackfireFlame = scene._backfire_flame
	if gas and frame > 2:
		scene.set_process(false)
		var cold := frame < 90 or test_speed > 0.0
		var rich := frame >= 190
		var plume: ExhaustFume = scene._exhaust_fume
		var flow := 0.006 if cold else 0.054
		if test_speed > 0.0:
			flow = PI*pow(plume._radius/Units.M_TO_SCENE,2.0)*test_speed
		plume.advance(1.0/60.0, 730 if cold else 1130, 0.006 if cold else 0.026, flow, 0.62 if rich else 1.0, 300 if cold else 580, 296, 101325, true, false)
		flame.set_conditions(0.97,12500,14000,810,plume._speed)
		flame.update(1.0/60.0)
		if frame == 98:
			print("m/s ",plume._speed," front travel (m) ",flame._travel/Units.M_TO_SCENE)
		if frame != 96:
			return
	var low := frame < 72
	flame.set_conditions(0.12 if low else 0.97, 2500 if low else 12500,14000,350 if low else 810, scene._exhaust_fume._speed if gas else (4.0 if low else 32.0))
	if frame % 24 == 0 or (frame >= 140 and frame % 3 == 0):
		flame.pop(300.0)
	elif flame.visible_now():
		# Reapply the diagnostic inputs after the live scene's idle update.
		flame.update(0.0)
	if frame in [48,96]:
		print("Volume ", flame._mesh.scale, " camera ", scene._orbit.camera.global_position)
