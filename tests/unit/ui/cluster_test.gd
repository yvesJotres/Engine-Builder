extends SceneTree

# The instrument cluster's data model: the pages a bike gets and their values, the lamps, and the trip/average/range the Hud keeps.
#  1. Pages are ordered Range, Economy, Trip, Coolant and the Power/ABS page only for bikes that have those.
#  2. Economy: NOW is green at or above the average, amber under it, "--" with no figure; range turns amber under 40 km.
#  3. Lamps: N lit in neutral with the engine on, SHIFT amber then flashing at the limiter, FUEL under 15 percent, OIL by temperature.
#  4. Through Hud.update: the trip sums speed over time, the average is distance over fuel, the range is tank fuel times the average,
#     a refuel resets them, and a style change resizes the cluster.
# Run: godot --headless --path . -s res://tests/unit/ui/cluster_test.gd

const Cluster := preload("res://scripts/ui/cluster.gd")
var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _init() -> void:
	var c: Control = Cluster.new()
	root.add_child(c)
	check(c.pages() == ["range", "econ", "trip", "coolant"], "four pages without modes: %s" % [c.pages()])
	c.has_modes = true
	check(c.pages().size() == 5 and c.pages()[4] == "mode", "mode page last")
	c.cycle_page(); c.cycle_page(); c.cycle_page(); c.cycle_page()
	check(c.info_page == 4, "stepped to the last page")
	c.cycle_page()
	check(c.info_page == 0, "wraps to Range")

	c.econ_avg = 20.0
	c.econ_now = 25.0
	check(c.info_of("econ").c1 == Cluster.OK, "now above the average is green")
	c.econ_now = 15.0
	check(c.info_of("econ").c1 == Cluster.WARN, "now under the average is amber")
	c.econ_now = -1.0
	check(c.info_of("econ").v1 == "--" and c.info_of("econ").c1 == Cluster.TEXT, "no figure shows --")
	c.range_km = 39.0
	check(c.info_of("range").c1 == Cluster.WARN, "range under 40 km is amber")
	c.range_km = -1.0
	check(c.info_of("range").v1 == "--", "no average yet, no range")
	c.coolant_c = 106.0
	check(c.info_of("coolant").c1 == Cluster.WARN, "hot coolant is amber")

	c.on = true
	c.gear = "N"
	check(c.lamp_colour("n") == Cluster.OK, "N lamp in neutral")
	c.gear = "3"
	check(c.lamp_colour("n").a == 0.0, "N lamp dark in gear")
	c.redline = 10000.0
	c.rpm = 9000.0
	check(c.lamp_colour("shift") == Cluster.WARN, "SHIFT amber within 1500 rpm of the redline")
	c.rpm = 9900.0
	c.flash_phase = true
	check(c.lamp_colour("shift") == Cluster.FLASH, "SHIFT flashes white at the limiter")
	c.flash_phase = false
	check(c.lamp_colour("shift") == Cluster.KILL_LAMP, "and red in the other phase")
	c.fuel_fraction = 0.1
	check(c.lamp_colour("fuel") == Cluster.WARN, "FUEL lamp under 15 percent")
	c.oil_c = 136.0
	check(c.lamp_colour("oil") == Cluster.KILL_LAMP, "OIL red at 135 C")
	c.on = false
	check(c.lamp_colour("abs") == Cluster.WARN, "ABS self-test lamp while the engine is off")

	# every style draws without error at its own size
	for style in 4:
		c.set_style(style)
		c.size = Cluster.VIEW[style]
		c.queue_redraw()
		await process_frame
	c.free()

	# the Hud keeps the trip
	var hud := Hud.new()
	root.add_child(hud)
	await process_frame
	var spec := EngineSpec.new()
	var preset: Dictionary = Presets.PRESETS["kawasaki_zx25r"]
	for key in preset.keys():
		spec.set(key, preset[key])
	var sim := EngineSim.new()
	sim.speed = 20.0 # m/s = 72 km/h
	sim.fuel_flow = 0.74 # g/s
	var density: float = FuelTank.PROPERTIES[sim.fuel.kind].density
	hud.reset_trip()
	for i in 10:
		hud.update(sim, spec, false, 0.0, -100.0)
		await process_frame
	check(hud.trip_km > 0.0 and hud.trip_litres > 0.0, "trip accumulates")
	var avg := hud.trip_km / hud.trip_litres
	var expected := 72.0 / (0.74 / density * 3600.0) # km/h over litres per hour
	check(absf(avg - expected) < 0.01 * expected, "average is distance over fuel: %.2f vs %.2f" % [avg, expected])
	var cl: Control = hud._cluster
	check(absf(cl.econ_avg - avg) < 1e-6, "cluster shows the average")
	check(absf(cl.range_km - cl.fuel_fraction * FuelTank.TANK_LITRES * avg) < 1e-3, "range is fuel left times the average")
	check(cl.has_modes and cl.lamps == ["n", "qs", "shift", "fuel"], "ZX-25R (quickshifter, no ABS or launch control) lamp set: %s" % [cl.lamps])
	hud.reset_trip()
	check(hud.trip_km == 0.0 and hud.trip_litres == 0.0, "refuel resets the trip")
	hud.set_style(2)
	check(hud._cluster.custom_minimum_size.x > hud._cluster.custom_minimum_size.y * 1.5, "twin is wide")
	hud.set_mode(1)
	check(not hud._cluster.visible and hud._panel.visible, "engine mode shows the old panel")
	hud.set_mode(0)
	check(hud._cluster.visible and not hud._panel.visible, "drive mode shows the cluster")
	print("PASS cluster_test" if _fails == 0 else "FAIL cluster_test %d" % _fails)
	quit(1 if _fails > 0 else 0)
