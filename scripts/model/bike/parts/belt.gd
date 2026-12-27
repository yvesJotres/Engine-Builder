class_name BeltVisual
extends RefCounted


# The path is the belt's pitch line in the Y/Z plane; width runs along X.
static func build(path: PackedVector2Array, width: float, material: Material) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(path.size() - 1):
		var a := path[i]
		var b := path[i + 1]
		if a.distance_squared_to(b) < 0.00000001:
			continue
		var al := Vector3(-width * 0.5, a.x, a.y)
		var ar := Vector3(width * 0.5, a.x, a.y)
		var bl := Vector3(-width * 0.5, b.x, b.y)
		var br := Vector3(width * 0.5, b.x, b.y)
		var normal := Vector2(-(b - a).y, (b - a).x).normalized() * 0.03
		var offset := Vector3(0.0, normal.x, normal.y)
		_quad(surface, al, bl, ar, br)
		_quad(surface, al + offset, ar + offset, bl + offset, br + offset)
		_quad(surface, al, al + offset, bl, bl + offset)
		_quad(surface, ar, br, ar + offset, br + offset)
	var belt := MeshInstance3D.new()
	belt.mesh = preload("res://scripts/model/parts/mesh_finish.gd").commit(surface)
	belt.material_override = material
	return belt


static func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for v in [a, b, c, c, b, d, c, b, a, d, b, c]:
		surface.add_vertex(v)
