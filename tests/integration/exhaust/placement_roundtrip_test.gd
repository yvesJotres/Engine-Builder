extends SceneTree

# Exhaust placement editor gate (t_3342ec92). The physics card (t_05f22338, doc 23) owns the anchor schema and
# the routing verdict; this test pins the EDITOR half:
#   1. placement model: volume/ground bounds clamp (and says when it clamps), mm snap, axis turns, default
#      axes stay omitted, and the first move seeds at the part's AUTOMATIC point instead of jumping to one
#   2. round-trip: place -> write_preset_json -> read_preset_json -> fresh spec: layout fingerprint identical
#   3. restore-default: empty anchors remove the JSON key; the build fingerprints exactly the automatic
#      dyno_args fixture hash — byte-identical, the physics contract
#   4. impossible placements: malformed anchors and unroutable legs are reported by name (verdict text),
#      the parts stay at the anchor (no teleport), and a malformed anchor keeps automatic geometry
#   5. the live app: F7 into placement mode, keys move the part, the scene re-routes without a restart,
#      ESC leaves; the stored placements come back on preset change
# Run: godot --headless --path . -s tests/integration/exhaust/placement_roundtrip_test.gd

const FIXTURE := "res://tests/unit/exhaust/fixtures/default_layout_hashes.json"
const V4 := "ducati_panigale_v4"
const TWIN := "honda_cbr250rr_2020"
# dyno frame (doc 23 §1): crank (0,2,0), Ground.Y, rear axle (0,3,-5.95) — the same one the physics tests use
const CRANK := Vector3(0.0, 2.0, 0.0)
const AXLE := Vector3(0.0, 3.0, -5.95)

var _fails := 0


func check(ok: bool, msg: String) -> void:
	print(("ok   " if ok else "FAIL ") + msg)
	if not ok:
		_fails += 1


func spec_of(id: String) -> EngineSpec:
	var spec := EngineSpec.new()
	var p: Dictionary = Presets.PRESETS[id]
	for key in p.keys():
		spec.set(key, p[key])
	return spec


func dyno_build(spec: EngineSpec) -> ExhaustLayout:
	return ExhaustLayout.build(spec, [], CRANK, Ground.Y, AXLE)


func _serialize(layout: ExhaustLayout) -> Array:
	var pipes := []
	for p in layout.pipes:
		var pts := []
		for v in p.pts:
			pts.append(["%.17f" % v.x, "%.17f" % v.y, "%.17f" % v.z])
		var radii := []
		for r in p.radii:
			radii.append("%.17f" % r)
		pipes.append({"name": p.name, "kind": p.kind, "cyl": p.cyl, "feeders": p.feeders,
			"loss": "%.17f" % p.loss, "pts": pts, "radii": radii})
	return pipes


func fp(layout: ExhaustLayout) -> String:
	return JSON.stringify(_serialize(layout)).sha256_text()


func key(code: int) -> InputEventKey:
	var k := InputEventKey.new()
	k.keycode = code
	k.pressed = true
	return k


func _init() -> void:
	await process_frame

	# ---- 1. placement model ----
	var r := ExhaustPlacement.clamp_position(Vector3(0.0, -0.5, 0.0), CRANK, Ground.Y, AXLE)
	check(bool(r[1]) and absf((r[0] as Vector3).y + 0.3) < 1e-6, "below ground clearance clamps to the floor line and admits it")
	r = ExhaustPlacement.clamp_position(Vector3(1.0, 0.0, 0.0), CRANK, Ground.Y, AXLE)
	check(bool(r[1]) and absf((r[0] as Vector3).x - 0.7) < 1e-6, "outside the bike's width clamps and admits it")
	r = ExhaustPlacement.clamp_position(Vector3(0.05, -0.22, -2.0), CRANK, Ground.Y, AXLE)
	check(bool(r[1]) and (r[0] as Vector3).z <= -0.94, "past the rear-axle limit clamps")
	# a 0.015000000000000001 accumulation (3 x 5 mm) must not be reported as a clamp
	r = ExhaustPlacement.clamp_position(Vector3(0.015000000000000001, -0.22, -0.16), CRANK, Ground.Y, AXLE)
	check(not bool(r[1]), "float accumulation inside the bounds is not a clamp")

	var anchors := {}
	ExhaustPlacement.set_anchor(anchors, "collector", Vector3(-0.06, -0.22, -0.16), Vector3(0.0, 0.0, -1.0))
	check(not anchors["collector"].has("outlet_axis"), "the default outlet axis is left out of the file (position-only anchor)")
	ExhaustPlacement.set_anchor(anchors, "collector", Vector3(0.0150000005960464, -0.22, -0.16), Vector3(0.0, 0.0, -1.0))
	check(float((anchors["collector"]["position_m"] as Array)[0]) == 0.015,
		"positions are stored as clean millimetres, not float32 dust")
	var yawed: Vector3 = Vector3(0.0, 0.0, -1.0).rotated(Vector3.UP, deg_to_rad(ExhaustPlacement.YAW_DEG))
	ExhaustPlacement.set_anchor(anchors, "collector", Vector3(-0.06, -0.22, -0.16), yawed)
	check(anchors["collector"].has("outlet_axis"), "a turned axis is stored")

	# seed: the first move of an unplaced part starts where the automatic layout has it
	var v4 := spec_of(V4)
	var auto := dyno_build(v4)
	var seed_col: Vector3 = ExhaustPlacement.auto_position_m(auto, "collector", CRANK)
	var seed_can: Vector3 = ExhaustPlacement.auto_position_m(auto, "muffler", CRANK)
	check(seed_col.distance_to(Vector3(-0.035, -0.208, -0.11)) < 0.02, "V4 auto collector seed matches the physics report (-0.035,-0.208,-0.11), got %s" % str(seed_col))
	check(ExhaustPlacement.clamp_position(seed_col, CRANK, Ground.Y, AXLE)[1] == false, "the automatic collector is inside the editor bounds")
	check(ExhaustPlacement.clamp_position(seed_can, CRANK, Ground.Y, AXLE)[1] == false, "the automatic muffler is inside the editor bounds")
	var twin_auto := dyno_build(spec_of(TWIN))
	check(ExhaustPlacement.clamp_position(ExhaustPlacement.auto_position_m(twin_auto, "collector", CRANK), CRANK, Ground.Y, AXLE)[1] == false, "twin auto collector inside bounds")
	check(ExhaustPlacement.clamp_position(ExhaustPlacement.auto_position_m(twin_auto, "muffler", CRANK), CRANK, Ground.Y, AXLE)[1] == false, "twin auto muffler inside bounds")

	# ---- 2/3. round-trip and restore-default through the preset JSON ----
	var fixture: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	for id in [V4, TWIN]:
		var spec := spec_of(id)
		# the editor's own stored form (doc 23 §2 keys) — sane placements the physics sweep already proved routable
		spec.exhaust_anchors = {
			"collector": {"position_m": [-0.06, -0.22, -0.16]},
			"muffler": {"position_m": [-0.23, -0.16, -0.50], "axis": [0.0, 0.14, -1.0]},
		} if id == V4 else {
			"collector": {"position_m": [-0.05, -0.21, -0.14]},
			"muffler": {"position_m": [-0.21, -0.15, -0.48], "axis": [0.0, 0.14, -1.0]},
		}
		var live := fp(dyno_build(spec))
		var tmp := "user://placement_rt_%s.json" % id
		var src := FileAccess.get_file_as_string("res://assets/engines/%s.json" % id)
		var w := FileAccess.open(tmp, FileAccess.WRITE)
		w.store_string(src)
		w.close()
		check(ExhaustPlacement.write_preset_json(tmp, spec.exhaust_anchors) == OK, "%s: save to preset JSON" % id)
		var loaded := ExhaustPlacement.read_preset_json(tmp)
		var spec2 := spec_of(id)
		spec2.exhaust_anchors = loaded
		check(loaded.has("collector") and loaded.has("muffler"), "%s: placements come back from the JSON" % id)
		check(fp(dyno_build(spec2)) == live, "%s: place -> save -> reload geometry identical" % id)
		check(ExhaustPlacement.write_preset_json(tmp, {}) == OK, "%s: restore-default saves" % id)
		check(ExhaustPlacement.read_preset_json(tmp).is_empty(), "%s: cleared save removes the key (absent = automatic)" % id)
		var spec3 := spec_of(id)
		check(fp(dyno_build(spec3)) == fixture[id]["dyno_args"], "%s: restored default fingerprints the automatic fixture hash" % id)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))

	# ---- 4. impossible placements: reported, never silently fixed ----
	var bad := spec_of(V4)
	bad.exhaust_anchors = {"collector": {"nope": 1}}
	var bad_layout := dyno_build(bad)
	var verdict := ExhaustPlacement.verdict_text(bad_layout.anchor_report)
	check(not bad_layout.anchor_report.is_empty() and verdict.contains("position_m"),
		"malformed anchor is reported by name: %s" % verdict)
	check(fp(bad_layout) == fixture[V4]["dyno_args"], "a malformed anchor keeps the automatic geometry byte-identical")

	# an inside-the-bounds but unroutable placement: the can pushed up and forward into the engine zone
	# (the sweep's extreme, with only the collector floor-clamped) — parts stay put, legs get named
	var impossible := spec_of(V4)
	impossible.exhaust_anchors = {
		"collector": {"position_m": [0.0, -0.3, -0.3]},
		"muffler": {"position_m": [-0.05, 0.5, 0.2]},
	}
	var imp := dyno_build(impossible)
	var imp_verdict := ExhaustPlacement.verdict_text(imp.anchor_report)
	check(not bool(imp.anchor_report.get("ok", true)) and imp_verdict.contains("UNROUTABLE"),
		"impossible placement fails named legs: %s" % imp_verdict)
	var can_pipe: ExhaustLayout.Pipe = ExhaustPlacement.pipe_of(imp, "muffler")
	check(can_pipe != null and can_pipe.pts[0].distance_to(CRANK + Vector3(-0.05, 0.5, 0.2) * Units.M_TO_SCENE) < 0.01,
		"failed parts stay exactly at the anchor (no teleport)")

	# ---- 5. the live app: placement mode, live re-route, exit ----
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	# a known bike, through the panel: the V4 test bed, and wait for the debounced rebuild it triggers
	var idx: int = main._panel._preset_ids.find(V4)
	check(idx >= 0, "the V4 test bed is on the panel dropdown")
	var before: int = main.rebuilds_done
	PanelPresets.select_preset(main._panel, idx)
	for i in 300:
		await process_frame
		if main.rebuilds_done > before:
			break
	check(main.rebuilds_done > before, "selecting the preset rebuilt the scene")
	check(str(main._selected_preset_id) == V4, "the app knows which preset file placements would save into")
	check(main._placement != null and not main._placement.active, "the app boots with the placement editor built, off")
	main._unhandled_input(key(KEY_F7))
	check(main._placement.active, "F7 enters placement mode")
	# selection starts on the muffler; three 5 mm moves outboard
	for i in 3:
		main._unhandled_input(key(KEY_A)) # three 5 mm moves outboard
	var placed: Dictionary = main.spec.exhaust_anchors
	check(placed.has("muffler") and not placed.has("collector"), "keys edit only the selected part")
	var moved: Array = placed["muffler"]["position_m"]
	var seed := ExhaustPlacement.auto_position_m(_app_layout(main, {}), "muffler", main._model.crank_position())
	check(absf(float(moved[0]) - (seed.x - 0.015)) < 0.001, "first moves walked from the automatic point, not a jump: x %.4f vs %.4f" % [float(moved[0]), seed.x - 0.015])
	# live re-route without a restart: the drawn muffler pipe follows the anchor
	var drawn: ExhaustLayout = main._reroute_exhaust()
	var dp: ExhaustLayout.Pipe = ExhaustPlacement.pipe_of(drawn, "muffler")
	check(dp != null and dp.pts[0].distance_to(main._model.crank_position() + Vector3(moved[0], moved[1], moved[2]) * Units.M_TO_SCENE) < 0.02,
		"the scene re-routed to the placed muffler without a restart")
	check(not drawn.anchor_report.is_empty(), "the re-routed layout carries the routing verdict")
	# preset change swaps the stored placements (deep copy: the library dict must not alias the editor's)
	var lib_anchor := {"position_m": [0.1, 0.1, 0.1]}
	main._placement.on_preset_changed({"exhaust_anchors": {"collector": lib_anchor}})
	main.spec.exhaust_anchors["collector"]["position_m"] = [0.9, 0.9, 0.9]
	check(absf(float((lib_anchor["position_m"] as Array)[0]) - 0.1) < 1e-9, "preset placements are copied, not aliased into the library")
	main._unhandled_input(key(KEY_ESCAPE))
	check(not main._placement.active, "ESC leaves placement mode (and the next ESC pauses)")
	# riding keys are dead while the mode is on
	main._unhandled_input(key(KEY_F7))
	check(main._placement.handle_key(KEY_W) and not main._placement.handle_key(KEY_UP), "W nudges the part; Up is left alone")

	print("RESULT: " + ("FAIL" if _fails > 0 else "PASS"))
	quit(1 if _fails > 0 else 0)


# The app's own build frame (real model ports, real axle) with the anchors the test asks for — the same
# call main._build_exhaust_layout makes, so the seed comparison is against the scene, not the dyno frame.
func _app_layout(main: Node, anchors: Dictionary) -> ExhaustLayout:
	var d: EngineSpec = main.spec.duplicate()
	d.exhaust_anchors = anchors
	return ExhaustLayout.build(d, main._model.exhaust_ports(), main._model.crank_position(), Ground.Y,
		main._drivetrain.rear_axle, main._model.exhaust_port_directions(), main._drivetrain._rear_axle_span)
