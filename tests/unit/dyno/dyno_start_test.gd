extends SceneTree

# The dyno must not let go of the starter on one cylinder's first kick. The ZX-25R SE's light crank touches 1,000 rpm on that kick with
# its fitted exhaust and then dies: the next cylinders are too lean to light. The run must get from the starter to the first pull.
# Run: godot --headless --path . -s res://tests/unit/dyno/dyno_start_test.gd
const Scene := preload("res://tools/diagnostics/exhaust_scene.gd")


func _init() -> void:
	await process_frame
	var layout: ExhaustLayout = (await Scene.build(self, "kawasaki_zx25r_se")).layout
	var spec := DynoRunner.spec_for("kawasaki_zx25r_se")
	var sim := EngineSim.new()
	sim.fuel.set_kind(spec.fuel)
	sim.audio_enabled = false
	sim.set_audio_layout(layout, spec.cylinders)
	var dyno := DynoTest.new()
	dyno.start(spec, sim)
	var frames := 0
	while dyno.active() and dyno.phase != DynoTest.Phase.PULL and frames < 1200:
		dyno.advance(DynoRunner.DT, sim, spec, 1.0, true)
		frames += 1
	var ok := dyno.phase == DynoTest.Phase.PULL
	print("dyno_start_test: ", "PASS" if ok else "FAIL " + dyno.status_text())
	quit(0 if ok else 1)
