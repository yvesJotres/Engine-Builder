extends SceneTree

# The chambers and tubes inside a stock silencer reach the gas solver in order, and the preset default leaves the gas path alone.

var failed := false


func check(ok: bool, what: String) -> void:
	if not ok:
		failed = true
		print("FAIL ", what)


func litres(pipe: Dictionary) -> float:
	var r: float = pipe.radii[0] / ExhaustLayout.M
	return PI * r * r * pipe.pts[0].distance_to(pipe.pts[1]) / ExhaustLayout.M * 1000.0


func _init() -> void:
	await process_frame
	var spec := DynoRunner.spec_for("yamaha_mt07")
	spec.silencer_core = ""
	var plain := ExhaustLayout.build(spec)
	check(plain.to_native_dict().pipes.size() == plain.pipes.size(), "no inner layout, no extra pipes")
	spec.silencer_core = "three_chamber"
	var layout := ExhaustLayout.build(spec)
	var native: Array = layout.to_native_dict().pipes
	check(native.size() == plain.pipes.size() + 4, "five parts in the can")
	# walk upstream from the outlet: front chamber, long tube, rear chamber, baffle, middle chamber, mid pipe
	var at: int = plain.pipes.size() - 1
	var radii: Array[float] = []
	for i in 6:
		at = native[at].feeders[0]
		radii.append(native[at].radii[-1])
	check(radii[0] > radii[1] and radii[2] > radii[1] and radii[2] > radii[3] and radii[4] > radii[3], "wide and narrow parts alternate")
	check(at == plain.pipes.size() - 3, "the can is fed by the mid pipe")
	var shell := 0.0
	at = plain.pipes.size() - 1
	for i in 5: # the five parts of the can, upstream from the outlet
		at = native[at].feeders[0]
		if i % 2 == 0:
			shell += litres(native[at])
	var can := layout.pipes[-2]
	check(shell > 0.0 and shell < can.length_m() * PI * pow(can.shell_radii[2] / ExhaustLayout.M, 2.0) * 1000.0, "the chambers fit inside the can")
	print("silencer_core_test: ", "FAILED" if failed else "PASSED")
	quit(1 if failed else 0)
