extends SceneTree

# A chain link's side plate is a waisted figure-of-eight, not a box: two pin bosses joined by concave flanks that clear the
# sprocket teeth. This checks the outline has that shape, that the extruded solid is a solid (a rim per outline segment),
# and that the plates in the chain are built from it at the right size for the rollers.
# Run: godot --headless --path . -s tests/unit/drivetrain/chain_link_test.gd

const PITCH := 12.7 * 0.01 # 12.7 mm in scene units
const BOSS := 0.0388 * 1.55
const THICK := 0.03

var _fails := 0
var _checks := 0


func check(ok: bool, msg: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _init() -> void:
	var outline := ChainLink.plate_outline(PITCH, BOSS)

	# length: the plate reaches past both pins by the boss radius
	var z_min := INF
	var z_max := -INF
	for p in outline:
		z_min = minf(z_min, p.y)
		z_max = maxf(z_max, p.y)
	check(absf((z_max - z_min) - (PITCH + BOSS * 2.0)) < 0.002,
		"the plate is one pitch plus two bosses long (%.3f)" % (z_max - z_min))

	# bosses: full radius at each pin
	var at_pin := 0.0
	for p in outline:
		if absf(p.y - PITCH * 0.5) < 0.002 or absf(p.y + PITCH * 0.5) < 0.002:
			at_pin = maxf(at_pin, absf(p.x))
	check(absf(at_pin - BOSS) < 0.002, "the plate is %.1f mm round each pin" % [BOSS * 100.0])

	# waist: the flanks pull in between the pins, which is what makes it clear the teeth
	var at_waist := 0.0
	for p in outline:
		if absf(p.y) < PITCH * 0.10:
			at_waist = maxf(at_waist, absf(p.x))
	check(at_waist < BOSS * 0.90, "the plate is waisted between the pins (%.1f mm against %.1f at the boss)" % [
		at_waist * 100.0, BOSS * 100.0])
	check(at_waist > BOSS * 0.40, "the waist is not pinched shut (%.1f mm)" % [at_waist * 100.0])

	# the solid: two faces and a rim, and the rim is what gives the plate an edge
	var mesh := ChainLink.plate_mesh(PITCH, THICK, BOSS)
	var arrays: Array = mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	check(verts.size() > outline.size() * 4, "the plate is an extruded solid (%d vertices)" % verts.size())
	var x_min := INF
	var x_max := -INF
	for v in verts:
		x_min = minf(x_min, v.x)
		x_max = maxf(x_max, v.x)
	check(absf((x_max - x_min) - THICK) < 0.002, "the plate is as thick as asked (%.2f mm)" % ((x_max - x_min) * 100.0))
	var rim_normals := 0
	for n in normals:
		if absf(n.x) < 0.5:
			rim_normals += 1
	check(rim_normals > 0, "the plate has a rim, not two loose faces")

	# and the chain uses it: the plate meshes on the chain are these solids, not boxes
	var spec := EngineSpec.new()
	for key in Presets.PRESETS["honda_cbr1000rrr_sp"].keys():
		spec.set(key, Presets.PRESETS["honda_cbr1000rrr_sp"][key])
	var dt := Drivetrain.new()
	root.add_child(dt)
	dt.build(Ground.Y, Vector3(0.0, 0.9, -0.5), Vector3(0.0, 4.0, -1.0), 1.1, true, AABB(), spec, "honda_cbr1000rrr_sp")
	await process_frame
	for item in [["ChainInnerPlates", 0.85], ["ChainOuterPlates", 1.10]]:
		var node := dt.get_node_or_null(str(item[0])) as MultiMeshInstance3D
		check(node != null, "%s exists" % item[0])
		if node == null:
			continue
		check(node.multimesh.mesh is ArrayMesh, "%s is an extruded plate, not a box" % item[0])
		check(not (node.multimesh.mesh is BoxMesh), "%s is not a BoxMesh" % item[0])
		var plate_verts: PackedVector3Array = (node.multimesh.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var plate_y := 0.0
		for v in plate_verts:
			plate_y = maxf(plate_y, absf(v.y))
		check(plate_y > Drivetrain.ROLLER_RADIUS, "%s covers the roller (%.1f mm against %.1f)" % [
			item[0], plate_y * 100.0, Drivetrain.ROLLER_RADIUS * 100.0])
	check(dt.get_node_or_null("ChainPinBosses") != null, "the pins have washer heads on the outer plates")

	print("plate: %.1f mm long, %.1f mm at the boss, %.1f mm at the waist, %.1f mm thick" % [
		(z_max - z_min) * 100.0, BOSS * 100.0, at_waist * 100.0, THICK * 100.0])
	print("RESULT: " + ("PASS" if _fails == 0 else "%d of %d failed" % [_fails, _checks]))
	quit(0 if _fails == 0 else 1)
