extends SceneTree

# The authored honda_cbr150r parts: they must import, sit on their anchors, and replace the generated seat and
# headlight only when present. Run: godot --headless --path . -s tests/unit/drivetrain/authored_body_test.gd
const DIR := "res://assets/models/honda_cbr150r/"
# Tank shell bounds from docs/custom_3d_parts.md (scene units, 10 cm each).
const TANK_SIZE := Vector3(2.3, 1.45, 3.6)
var _fails := 0


func _init() -> void:
	await process_frame
	for part in ["tank", "body", "headlight"]:
		_check(ResourceLoader.exists(DIR + part + ".glb", "PackedScene"), "%s.glb imports" % part)

	var tank := _instance("tank")
	var shell := tank.find_child("TankShell", true, false) as MeshInstance3D
	_check(shell != null, "tank has TankShell")
	if shell != null:
		var size := _bounds(tank, shell).size
		_check(size.is_equal_approx(TANK_SIZE) or (absf(size.x - TANK_SIZE.x) < 0.05 and absf(size.y - TANK_SIZE.y) < 0.05 and absf(size.z - TANK_SIZE.z) < 0.05), "tank shell is %s, want %s" % [str(size), str(TANK_SIZE)])
	tank.free()

	var body := _instance("body")
	var seat := body.find_child("Seat", true, false) as MeshInstance3D
	var tail := body.find_child("Tail", true, false) as MeshInstance3D
	_check(seat != null and tail != null, "body has Seat and Tail")
	if seat != null:
		var b := _bounds(body, seat)
		# the seat sits just above the tank outlet and runs rearward (-Z)
		_check(b.position.y > -0.2 and b.end.y < 1.0, "seat height above outlet: %s" % str(b))
		_check(b.position.z > -4.6 and b.end.z < -0.5, "seat runs rearward from the outlet: %s" % str(b))
	if tail != null:
		_check(_bounds(body, tail).end.z < -2.5, "tail is behind the seat")
	body.free()

	var headlight := _instance("headlight")
	var lamp := headlight.find_child("Headlight", true, false) as MeshInstance3D
	_check(lamp != null and _bounds(headlight, lamp).end.z > 0.5, "headlight sits ahead of the headstock (+Z)")
	headlight.free()

	# The drivetrain uses the authored body and headlight for this preset, and the generated seat for an unknown one.
	var spec := EngineSpec.new()
	for key in Presets.PRESETS["honda_cbr150r"]:
		spec.set(key, Presets.PRESETS["honda_cbr150r"][key])
	var authored := Drivetrain.new()
	root.add_child(authored)
	authored.build(0.0, Vector3(0.0, 3.5, -0.5), Vector3(0.0, 9.0, -1.0), 0.85, false, AABB(), spec, "honda_cbr150r")
	var chassis := authored.get_node("Chassis")
	_check(chassis.has_node("AuthoredBody"), "honda_cbr150r builds AuthoredBody")
	_check(chassis.has_node("AuthoredHeadlight"), "honda_cbr150r builds AuthoredHeadlight")
	_check(not chassis.has_node("Seat"), "authored body replaces the generated seat")
	_check(chassis.has_node("ShockBody"), "shock still builds with an authored body")

	var generated := Drivetrain.new()
	root.add_child(generated)
	generated.build(0.0, Vector3(0.0, 3.5, -0.5), Vector3(0.0, 9.0, -1.0), 0.85, false, AABB(), spec, "no_such_preset")
	var fallback := generated.get_node("Chassis")
	_check(fallback.has_node("Seat"), "unknown preset keeps the generated seat")
	_check(not fallback.has_node("AuthoredBody") and not fallback.has_node("AuthoredHeadlight"), "unknown preset builds no authored parts")

	authored.free()
	generated.free()
	print("authored_body_test: %s" % ("PASSED" if _fails == 0 else "FAILED (%d problems)" % _fails))
	quit(0 if _fails == 0 else 1)


func _instance(part: String) -> Node3D:
	var scene := load(DIR + part + ".glb") as PackedScene
	var node := scene.instantiate() as Node3D
	root.add_child(node)
	return node


# Bounds of a mesh in its scene root's space, so the numbers are the authored ones.
func _bounds(scene_root: Node3D, mesh_node: MeshInstance3D) -> AABB:
	var local := scene_root.global_transform.affine_inverse() * mesh_node.global_transform
	return local * mesh_node.mesh.get_aabb()


func _check(ok: bool, message: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + message)
