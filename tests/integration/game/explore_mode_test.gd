extends SceneTree

# Explore mode through the real main scene: the map loads, the engine starts itself, throttle alone pulls away and
# shifts up, the brake stops without a stall, steering turns the heading, and a flag reached starts the next leg.

var failures := 0


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1


func _initialize() -> void:
	run.call_deferred()


func run_for(main: Node, seconds: float) -> void:
	for i in int(seconds * 60.0):
		main._process(1.0 / 60.0)
		main._explore._process(1.0 / 60.0)


func run() -> void:
	root.set_meta("start_mode", "explore")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.set_meta("staged_start", true) # as the loading screen does
	root.add_child(main)
	current_scene = main
	while main.has_meta("staged_start"):
		await process_frame
	var explore: Node = main._explore
	check(explore != null, "explore mode starts from the title screen's request")
	if explore == null:
		quit(1)
		return
	main.set_process(false) # stepped by hand below, at a fixed rate
	explore.set_process(false)
	main._sim.physics_dt = 1.0 / 2400.0 # not the saved setting
	var map: BadungMap = explore.map
	check(map.segments.size() / 4 > 100000, "the streets of Badung load (%d segments)" % (map.segments.size() / 4))
	check(map.nearest(explore.pos).distance < 0.5, "the bike starts on a street")
	check(explore.route.size() >= 2 and explore.time_left > 0.0, "a flag and a clock are set")

	run_for(main, 4.0)
	check(main._sim.running, "the engine starts by itself (%.0f rpm)" % main._sim.rpm)

	var from: Vector2 = explore.pos
	var turned: float = explore.heading
	main._touch_throttle = 1.0
	var worst := 0.0
	for i in 600:
		run_for(main, 1.0 / 60.0)
		worst = maxf(worst, DrivenAxle.slip(main._sim.rear_wheel_rpm(main.spec) * TAU / 60.0, main._sim.speed, EngineSim.tire_radius_m(main.spec)))
	main._touch_throttle = 0.6
	check(worst < 0.4, "a flat-out launch does not light up the rear (peak slip %.2f)" % worst)
	check(main._sim.speed > 8.0, "throttle alone pulls away (%.1f m/s in gear %d)" % [main._sim.speed, main._sim.gear.gear])
	check(main._sim.gear.gear > 1, "the assist shifts up")
	check(explore.pos.distance_to(from) > 10.0, "the bike moves along the map (%.0f m)" % explore.pos.distance_to(from))

	explore._touch_steer = 1.0
	turned = explore.heading
	run_for(main, 1.5)
	check(explore.lean > 0.3 and angle_difference(turned, explore.heading) > 0.05, "right stick leans right and turns right (%.0f deg)" % rad_to_deg(explore.lean))
	check(main._sim.corner_grip < 0.95, "cornering takes grip from drive and brakes (%.2f left)" % main._sim.corner_grip)
	explore._touch_steer = 0.0
	run_for(main, 1.5)
	check(absf(explore.lean) < 0.02, "the bike stands up again")

	main._touch_throttle = 0.0
	main._touch_brake = true
	var fast: float = main._sim.speed
	run_for(main, 1.0)
	check((fast - main._sim.speed) / 9.81 < 1.4, "braking stays within what two tyres and the air can do (%.2f g)" % ((fast - main._sim.speed) / 9.81))
	check(main._sim.front_wheel.brake_torque > 0.0 and main._sim.rear_wheel.brake_torque == 0.0, "the lever works the front brake alone")
	run_for(main, 11.0)
	check(main._sim.speed < 1.0 and main._sim.running, "brakes to a stop without stalling (%.2f m/s, %.0f rpm)" % [main._sim.speed, main._sim.rpm])
	main._touch_brake = false

	run_for(main, 0.5)
	main._sim.speed = 20.0
	explore._touch_rear = true
	run_for(main, 0.5)
	check(main._sim.rear_wheel.brake_torque > 0.0 and main._sim.front_wheel.brake_torque == 0.0 and main._sim.speed < 19.5, "the pedal works the rear brake alone (%.1f m/s)" % main._sim.speed)
	explore._touch_rear = false
	run_for(main, 0.5)
	check(main._sim.rear_wheel.brake_torque == 0.0, "letting go of the pedal frees the rear wheel")

	explore.pos = map.points[explore.target]
	explore.advance_clock(0.016)
	check(explore.flags == 1 and explore.metres > 300.0, "reaching the flag counts the leg (%.0f m)" % explore.metres)
	explore.time_left = 0.01
	explore.pos = explore.route[explore.route.size() - 1]
	explore.advance_clock(0.1)
	check(explore.over, "the run ends when the clock does")
	explore.restart()
	check(not explore.over and explore.flags == 0 and explore.time_left > 0.0, "ride again starts over")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(explore.SAVE))
	print("explore_mode_test: %d failures" % failures)
	quit(1 if failures > 0 else 0)
