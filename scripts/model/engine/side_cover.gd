extends RefCounted

# Engine side cover: a shell standing on the end face of the crankcase and closing over what sits outboard of it (the primary gear and
# clutch on one side, the flywheel and stator on the other). The outline is the convex hull of two circles in the Y/Z plane, grown by a
# margin, so one function draws a round cover (both circles the same) and the obround clutch cover (crank gear circle plus basket circle).
# It is extruded along X from the case face to the outer plate, with a mounting flange at the case face and a stepped outer plate.
# Shapes and sizes are illustrative: they follow the parts they cover, not a measured casting (docs/engine_block_references.md).

const SEGMENTS := 96


# Outline points (Y, Z) of the hull of circle 1 (centre c1, radius r1) and circle 2, grown by `margin`, counter-clockwise.
static func outline(c1: Vector2, r1: float, c2: Vector2, r2: float, margin: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in SEGMENTS:
		var d := Vector2.from_angle(TAU * float(i) / SEGMENTS)
		var p1 := c1 + d * (r1 + margin)
		var p2 := c2 + d * (r2 + margin)
		points.append(p1 if p1.dot(d) >= p2.dot(d) else p2)
	return points


# A cover shell along X from x_in (the case face) to x_out. `out` is +1 when the cover is on the +X side, -1 on -X.
# Returns a MeshInstance3D named "SideCover" with the given material (double sided).
static func build(c1: Vector2, r1: float, c2: Vector2, r2: float, x_in: float, x_out: float, margin: float, flange: float, material: Material) -> MeshInstance3D:
	var wall := outline(c1, r1, c2, r2, margin)
	var rim := outline(c1, r1, c2, r2, margin + flange)
	var step := outline(c1, r1, c2, r2, margin * 0.55)
	var centre := (c1 + c2) * 0.5
	var lip := (x_out - x_in) * 0.12 # the outer plate steps in and out by this much
	var x_step := x_out + signf(x_out - x_in) * lip
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := wall.size()
	for i in n:
		var j := (i + 1) % n
		# outer wall
		_quad(surface, Vector3(x_in, wall[i].x, wall[i].y), Vector3(x_in, wall[j].x, wall[j].y), Vector3(x_out, wall[j].x, wall[j].y), Vector3(x_out, wall[i].x, wall[i].y))
		# mounting flange: a ring on the case face, a little proud of the wall
		var flange_x := x_in + signf(x_out - x_in) * flange
		_quad(surface, Vector3(x_in, rim[i].x, rim[i].y), Vector3(x_in, rim[j].x, rim[j].y), Vector3(flange_x, rim[j].x, rim[j].y), Vector3(flange_x, rim[i].x, rim[i].y))
		_quad(surface, Vector3(flange_x, rim[i].x, rim[i].y), Vector3(flange_x, rim[j].x, rim[j].y), Vector3(flange_x, wall[j].x, wall[j].y), Vector3(flange_x, wall[i].x, wall[i].y))
		# outer plate, the rim of it flat, then a step raised over the middle
		_quad(surface, Vector3(x_out, wall[i].x, wall[i].y), Vector3(x_out, wall[j].x, wall[j].y), Vector3(x_out, step[j].x, step[j].y), Vector3(x_out, step[i].x, step[i].y))
		_quad(surface, Vector3(x_out, step[i].x, step[i].y), Vector3(x_out, step[j].x, step[j].y), Vector3(x_step, step[j].x, step[j].y), Vector3(x_step, step[i].x, step[i].y))
		_tri(surface, Vector3(x_step, step[i].x, step[i].y), Vector3(x_step, step[j].x, step[j].y), Vector3(x_step, centre.x, centre.y))
	var mesh := surface.commit()
	var node := MeshInstance3D.new()
	node.name = "SideCover"
	node.mesh = mesh
	node.material_override = material
	return node


static func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_tri(surface, a, b, c)
	_tri(surface, a, c, d)


static func _tri(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var normal := (b - a).cross(c - a).normalized()
	for v in [a, b, c]:
		surface.set_normal(normal)
		surface.add_vertex(v)
