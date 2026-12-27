extends SceneTree
# temporary: one full pull. args: <preset> <out.csv> [key=value ...]


func _init() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	if OS.get_environment("OLD_EXH") != "":
		for n in [["exhaust_layout", "old_layout"], ["car_exhaust", "old_car"]]:
			var s: GDScript = load("res://scripts/exhaust/%s.gd" % n[0])
			s.source_code = FileAccess.get_file_as_string("res://tmp/exh_refs/%s.gd" % n[1])
			assert(s.reload() == OK)
	var runner = load("res://scripts/dyno/dyno_runner.gd") # loaded after the swap, so it compiles against the swapped classes
	var spec = runner.spec_for(a[0])
	for i in range(2, a.size()):
		var kv := a[i].split("=")
		spec.set(kv[0], str_to_var(kv[1]))
	var res = runner.run(spec, a[0])
	var f := FileAccess.open(a[1], FileAccess.WRITE)
	f.store_line("rpm,torque_nm,hp")
	for p in res.curve:
		f.store_line("%.0f,%.2f,%.2f" % [p.rpm, p.torque, p.hp])
	quit()
