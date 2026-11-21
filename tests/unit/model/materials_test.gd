extends SceneTree

# One palette for the model. This checks the palette is complete, that named materials are stable resources (the renderer
# can batch two parts only when they share a material), and that a fresh material is handed out only where a part has to
# differ - which is what stops a colour drifting in one module and not the others.
# Run: godot --headless --path . -s tests/unit/model/materials_test.gd

var _fails := 0
var _checks := 0


func check(ok: bool, msg: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _init() -> void:
	# every palette entry resolves to a material that matches its own description
	for entry_name in Materials.PALETTE.keys():
		var material := Materials.named(entry_name)
		check(material != null, "%s: resolves to a material" % entry_name)
		check(material.albedo_color.is_equal_approx(Materials.colour_of(entry_name)),
			"%s: albedo matches the palette (%s)" % [entry_name, material.albedo_color])
		check(absf(material.roughness - float(Materials.PALETTE[entry_name]["roughness"])) < 0.001,
			"%s: roughness matches the palette" % entry_name)

	# named materials are shared: the same resource every call, so parts batch together
	var first := Materials.steel()
	var second := Materials.named("steel")
	check(first == second, "named materials are cached, not rebuilt per call")

	# and a material a part needs to mutate must be its own
	var mine := Materials.custom(Color(0.2, 0.3, 0.4), 0.5)
	var theirs := Materials.custom(Color(0.2, 0.3, 0.4), 0.5)
	check(mine != theirs, "custom() hands out a fresh material, so a part can tint it")
	mine.albedo_color = Color.RED
	check(not mine.albedo_color.is_equal_approx(theirs.albedo_color), "mutating one custom material leaves the other alone")
	check(first != mine, "custom() is not the cached steel")

	# the convenience wrappers agree with the names they wrap
	check(Materials.steel() == Materials.named("steel"), "steel() is named(steel)")
	check(Materials.alu() == Materials.named("alu"), "alu() is named(alu)")
	check(Materials.tyre() == Materials.named("tyre"), "tyre() is named(tyre)")
	check(Materials.soot() == Materials.named("soot"), "soot() is named(soot)")

	# an unknown name is a bug, not a silent magenta part
	var bogus := Materials.named("no_such_material")
	check(bogus.albedo_color.is_equal_approx(Color.MAGENTA), "an unknown name is visibly wrong, not invisible")

	# the bike modules go through the palette too: no module owns a colour literal for a shared material any more
	var literals := _colour_literals("res://scripts/model/bike/")
	check(literals.is_empty(), "bike modules still carry their own colours: %s" % ", ".join(literals))

	print("palette: %d named materials" % Materials.PALETTE.size())
	print("RESULT: " + ("PASS" if _fails == 0 else "%d of %d failed" % [_fails, _checks]))
	quit(0 if _fails == 0 else 1)


# Any `_mat(Color(` / `make(Color(` left in a bike module means that module kept a private colour.
func _colour_literals(folder: String) -> Array:
	var out := []
	for file in DirAccess.get_files_at(folder):
		if not file.ends_with(".gd"):
			continue
		var source := FileAccess.get_file_as_string(folder + file)
		if "Color(" in source and ("_mat(Color(" in source or "make(Color(" in source):
			out.append(file)
	return out
