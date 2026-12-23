extends SceneTree

# Header topology gate (t_6a7eb181). "stock" must resolve per cylinder count, and the V4 must pair
# cylinders WITHIN each bank, not adjacent indices (the Desmosedici's indices interleave the banks).
# Before the fix, every stock four-cylinder silently built a flat 4-1: four primaries into one
# collector. This test pins the resolution table, the bank pairing, and the gate that no shipped
# stock four can fall back to a single-collector merge again.
# Run: godot --headless --path . -s tests/unit/exhaust/header_topology_test.gd

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func spec_of(id: String) -> EngineSpec:
	var spec := EngineSpec.new()
	var p: Dictionary = Presets.PRESETS[id]
	for key in p.keys():
		spec.set(key, p[key])
	return spec


func census(layout: ExhaustLayout) -> Dictionary:
	var prim := 0
	var sec := 0
	var col := 0
	var sec_cyls: Array = []
	var col_feed := 0
	for pipe in layout.pipes:
		match pipe.kind:
			"primary":
				prim += 1
			"secondary":
				sec += 1
				var cyls: Array = []
				for f in pipe.feeders:
					cyls.append(layout.pipes[f].cyl)
				cyls.sort()
				sec_cyls.append(cyls)
			"collector":
				col += 1
				col_feed = pipe.feeders.size()
	return {"prim": prim, "sec": sec, "col": col, "sec_cyls": sec_cyls, "col_feed": col_feed}


func _init() -> void:
	await process_frame

	# 1. the resolution table: stock resolves by cylinder count, explicit tags pass through
	for n in [1, 2, 3]:
		var s := EngineSpec.new()
		s.cylinders = n
		s.header = "stock"
		check(ExhaustLayout.resolve_header(s) == "stock",
			"stock %d-cyl must stay a direct merge, got %s" % [n, ExhaustLayout.resolve_header(s)])
	for n in [4, 6, 8]:
		var s := EngineSpec.new()
		s.cylinders = n
		s.header = "stock"
		check(ExhaustLayout.resolve_header(s) == "4-2-1",
			"stock %d-cyl must resolve to 4-2-1, got %s" % [n, ExhaustLayout.resolve_header(s)])
	for tag in ["4-1", "4-2-1", "turbo", "twin_turbo", "expansion"]:
		var s := EngineSpec.new()
		s.cylinders = 4
		s.header = tag
		check(ExhaustLayout.resolve_header(s) == tag, "explicit %s must pass through untouched" % tag)

	# 2. the V4 pairs within banks: secondary feeders are {1,3} and {2,4} (0-based {0,2} / {1,3})
	var v4 := spec_of("ducati_panigale_v4")
	var v4c := census(ExhaustLayout.build(v4))
	check(v4c["prim"] == 4 and v4c["sec"] == 2 and v4c["col"] == 1,
		"V4 must be 4 primaries -> 2 secondaries -> 1 collector, got %s" % str(v4c))
	check(v4c["sec_cyls"] == [[0, 2], [1, 3]],
		"V4 secondaries must pair within banks {0,2}/{1,3}, got %s" % str(v4c["sec_cyls"]))
	check(v4c["col_feed"] == 2, "V4 collector must be fed by the two secondaries, got %d" % v4c["col_feed"])

	# 3. stock and explicit 4-2-1 are the same geometry for the V4 (the preset flip and the root
	#    fix must agree, so the quick fix and the root fix can never drift apart)
	var v4_stock := spec_of("ducati_panigale_v4")
	v4_stock.header = "stock"
	var a := ExhaustLayout.build(v4_stock)
	var b := ExhaustLayout.build(v4)
	var same := a.pipes.size() == b.pipes.size()
	if same:
		for i in a.pipes.size():
			if a.pipes[i].kind != b.pipes[i].kind or a.pipes[i].pts != b.pipes[i].pts \
					or a.pipes[i].radii != b.pipes[i].radii or a.pipes[i].feeders != b.pipes[i].feeders:
				same = false
				break
	check(same, "V4 stock and explicit 4-2-1 must build identical geometry")

	# 4. an inline-four stock pairs adjacent cylinders (no banks to interleave)
	var zx := census(ExhaustLayout.build(spec_of("kawasaki_zx25r")))
	check(zx["sec"] == 2 and zx["sec_cyls"] == [[0, 1], [2, 3]] and zx["col_feed"] == 2,
		"inline-4 stock must be adjacent-paired 4-2-1, got %s" % str(zx))

	# 5. a twin stays 2-1, a single stays 1-1, an explicit race 4-1 stays 4-1
	var twin := census(ExhaustLayout.build(spec_of("honda_cbr250rr_2020")))
	check(twin["sec"] == 0 and twin["col"] == 1 and twin["col_feed"] == 2,
		"twin stock must merge both primaries into one collector, got %s" % str(twin))
	var single := census(ExhaustLayout.build(spec_of("honda_cbr150r")))
	check(single["sec"] == 0 and single["col"] == 0,
		"single stock must have no secondary and no collector, got %s" % str(single))
	var race := census(ExhaustLayout.build(spec_of("kawasaki_h2r")))
	check(race["prim"] == 4 and race["sec"] == 0 and race["col_feed"] == 4,
		"explicit 4-1 must keep all four primaries on one collector, got %s" % str(race))

	# 6. the gate: no shipped stock four-cylinder four-stroke may build a single-collector merge
	for id in Presets.PRESETS.keys():
		var s: EngineSpec = spec_of(id)
		if s.cylinders < 4 or s.header != "stock" or s.stroke_type == "two_stroke":
			continue
		var c := census(ExhaustLayout.build(s))
		check(c["sec"] == 2 and c["col_feed"] == 2,
			"%s: stock %d-cyl fell back to a single-collector merge: %s" % [id, s.cylinders, str(c)])

	# 7. on the REAL V4 model ports, each secondary's primaries must sit on ONE side of the crank
	#    (a bank), and the two secondaries on opposite sides — no valley crossing inside a pair
	var model := EngineModel.new()
	root.add_child(model)
	model.build(v4, "ducati_panigale_v4")
	var ports: Array[Vector3] = []
	for p in model.exhaust_ports():
		ports.append(p)
	var crank := model.crank_position()
	model.free()
	var real := ExhaustLayout.build(v4, ports, crank)
	var sides: Array = []
	for pipe in real.pipes:
		if pipe.feeders.size() != 2 or real.pipes[pipe.feeders[0]].cyl < 0: # where a pair of headers joins
			continue
		var side := 0
		var ok := true
		for f in pipe.feeders:
			var z := ports[real.pipes[f].cyl].z - crank.z
			var sgn := 1 if z > 0.0 else -1
			if side == 0:
				side = sgn
			elif side != sgn:
				ok = false
		check(ok, "V4 real ports: a secondary mixes banks (valley crossing): %s" % str(pipe.feeders))
		sides.append(side)
	check(sides.size() == 2 and sides[0] != sides[1],
		"V4 real ports: the two secondaries must sit on opposite banks, got %s" % str(sides))

	print("header_topology_test: %s" % ("PASSED" if _fails == 0 else "FAILED (%d)" % _fails))
	quit(0 if _fails == 0 else 1)
