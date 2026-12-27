class_name R1MMufflerIsolated
extends RefCounted
# Just the R1M box muffler section, isolated from headers and collector.
# Built from ExhaustR1MModel._silencer and its components.
# Scene units: 1 unit = 10 cm

const MM := Units.MM_TO_SCENE
const BOX_LENGTH := 203.0 * MM  # from -206 to -459 mm

static func build(material: Material = null) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	
	# The R1M box muffler: 6 stations from the front flange to the rear cap
	# Each station has 6 points (half the hexagonal-ish box)
	var stations := [
		# Station 0: Front face at -206 mm
		PackedVector3Array([
			ExhaustR1M.at(Vector3.ZERO, 80, -262, -206),
			ExhaustR1M.at(Vector3.ZERO, 126, -240, -206),
			ExhaustR1M.at(Vector3.ZERO, 150, -192, -206),
			ExhaustR1M.at(Vector3.ZERO, 146, -160, -206),
			ExhaustR1M.at(Vector3.ZERO, 116, -136, -206),
			ExhaustR1M.at(Vector3.ZERO, 50, -130, -206)
		]),
		# Station 1: At -300 mm
		PackedVector3Array([
			ExhaustR1M.at(Vector3.ZERO, 80, -262, -300),
			ExhaustR1M.at(Vector3.ZERO, 126, -238, -300),
			ExhaustR1M.at(Vector3.ZERO, 149, -190, -300),
			ExhaustR1M.at(Vector3.ZERO, 145, -156, -300),
			ExhaustR1M.at(Vector3.ZERO, 116, -126, -300),
			ExhaustR1M.at(Vector3.ZERO, 50, -118, -300)
		]),
		# Station 2: At -405 mm
		PackedVector3Array([
			ExhaustR1M.at(Vector3.ZERO, 80, -262, -405),
			ExhaustR1M.at(Vector3.ZERO, 124, -236, -405),
			ExhaustR1M.at(Vector3.ZERO, 145, -183, -405),
			ExhaustR1M.at(Vector3.ZERO, 141, -152, -405),
			ExhaustR1M.at(Vector3.ZERO, 112, -122, -405),
			ExhaustR1M.at(Vector3.ZERO, 50, -114, -405)
		]),
		# Station 3: At -423 mm
		PackedVector3Array([
			ExhaustR1M.at(Vector3.ZERO, 78, -258, -423),
			ExhaustR1M.at(Vector3.ZERO, 120, -232, -423),
			ExhaustR1M.at(Vector3.ZERO, 142, -181, -423),
			ExhaustR1M.at(Vector3.ZERO, 138, -152, -423),
			ExhaustR1M.at(Vector3.ZERO, 109, -123, -423),
			ExhaustR1M.at(Vector3.ZERO, 50, -115, -423)
		]),
		# Station 4: At -446 mm
		PackedVector3Array([
			ExhaustR1M.at(Vector3.ZERO, 70, -234, -446),
			ExhaustR1M.at(Vector3.ZERO, 108, -218, -446),
			ExhaustR1M.at(Vector3.ZERO, 132, -179, -446),
			ExhaustR1M.at(Vector3.ZERO, 128, -154, -446),
			ExhaustR1M.at(Vector3.ZERO, 100, -127, -446),
			ExhaustR1M.at(Vector3.ZERO, 48, -119, -446)
		]),
		# Station 5: At -456 mm (back of box)
		PackedVector3Array([
			ExhaustR1M.at(Vector3.ZERO, 58, -220, -456),
			ExhaustR1M.at(Vector3.ZERO, 92, -208, -456),
			ExhaustR1M.at(Vector3.ZERO, 120, -179, -456),
			ExhaustR1M.at(Vector3.ZERO, 116, -158, -456),
			ExhaustR1M.at(Vector3.ZERO, 90, -134, -456),
			ExhaustR1M.at(Vector3.ZERO, 44, -127, -456)
		]),
	]
	
	# Build 6 rings (half the hexagonal box)
	var rings := PackedVector3Array()
	for i in 6:
		rings.append_array(stations[i])
	
	# Add the mirrored half (left side)
	for i in 6:
		var points := stations[i]
		for j in 6:
			var p := points[j]
			rings.append(ExhaustR1M.at(Vector3.ZERO, -p.x, p.y, p.z))
	
	# Skin the 12 rings
	surface.add_vertex_array(rings[0])
	surface.add_vertex_array(rings[1])
	surface.add_vertex_array(rings[2])
	surface.add_vertex_array(rings[3])
	surface.add_vertex_array(rings[4])
	surface.add_vertex_array(rings[5])
	surface.add_vertex_array(rings[6])
	surface.add_vertex_array(rings[7])
	surface.add_vertex_array(rings[8])
	surface.add_vertex_array(rings[9])
	surface.add_vertex_array(rings[10])
	surface.add_vertex_array(rings[11])
	
	surface.index()
	surface.generate_normals()
	return surface.commit()

static func _crank(offset: Vector3) -> Vector3:
	return offset