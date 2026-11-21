extends SceneTree

# Parse sweep for the UI rewrite: load() every script the antislop card owns and every capture rig, so a half-finished
# edit (a stale identifier, a bad type inference) fails here in seconds instead of inside a 20 s test process.
#   godot --headless --path . -s res://tools/diagnostics/ui_parse_check.gd
# Exits 1 when anything fails to compile. Prints nothing for the healthy case beyond the count.
# Two caveats, both by design: a script that names an autoload (Patcher, ...) reports "Identifier not found" here
# because `-s` mode registers no autoloads, and a rig the card never touched (compare_live_exhaust.gd) is already
# broken at HEAD — the sweep reports, it does not adjudicate someone else's debt.

const ROOTS := ["res://scripts/ui", "res://scripts/dyno", "res://scripts/app", "res://tools/diagnostics", "res://tests/unit/ui", "res://tests/visual/ui"]


func _init() -> void:
	var checked := 0
	var bad: Array[String] = []
	for i in ROOTS.size():
		var root_path: String = ROOTS[i] # typed out of the untyped array so nothing downstream infers from a Variant
		var dir := DirAccess.open(root_path)
		if dir == null:
			continue
		dir.list_dir_begin()
		var name := dir.get_next()
		while name != "":
			if not dir.current_is_dir() and name.ends_with(".gd"):
				checked += 1
				var path: String = "%s/%s" % [root_path, name] # ROOTS is an untyped array: the string is built, not inferred
				# A rig or test that only fails at runtime still compiles here; load() reports parse errors on stderr.
				if load(path) == null:
					bad.append(path)
			name = dir.get_next()
		dir.list_dir_end()
	print("parsed %d script(s), %d failed to load" % [checked, bad.size()])
	for b in bad:
		print("FAIL load ", b)
	quit(1 if bad.size() > 0 else 0)
