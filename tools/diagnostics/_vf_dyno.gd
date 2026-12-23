extends SceneTree
# temporary: one full pull. args: <preset> <out.csv> [key=value ...]


func _init() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var spec := DynoRunner.spec_for(a[0])
	for i in range(2, a.size()):
		var kv := a[i].split("=")
		spec.set(kv[0], str_to_var(kv[1]))
	var res := DynoRunner.run(spec, a[0])
	var f := FileAccess.open(a[1], FileAccess.WRITE)
	f.store_line("rpm,torque_nm,hp")
	for p in res.curve:
		f.store_line("%.0f,%.2f,%.2f" % [p.rpm, p.torque, p.hp])
	quit()
