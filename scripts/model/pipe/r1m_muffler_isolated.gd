class_name R1MMufflerIsolated
extends RefCounted
# Just the R1M box muffler section, isolated from headers and collector.
# Built from ExhaustR1MModel._silencer and its components.

const MM := Units.MM_TO_SCENE
const CAN_AREA_R := 56.0 * MM  # 56 mm bore
const CAN_SKIN := 268.0 * MM   # front edge of sleeve to end cap joint
const TAIL_BORE := 25.0 * MM    # outlet diameter

# The box's half section, half width and height, bottom to top
const BOX := [
	[-206, [[80, -262], [126, -240], [150, -192], [146, -160], [116, -136], [50, -130]]],
	[-300, [[80, -262], [126, -238], [149, -190], [145, -156], [116, -126], [50, -118]]],
	[-405, [[80, -262], [124, -236], [145, -183], [141, -152], [112, -122], [50, -114]]],
	[-423, [[78, -258], [120, -232], [142, -181], [138, -152], [109, -123], [50, -115]]],
	[-446, [[70, -234], [108, -218], [132, -179], [128, -154], [100, -127], [48, -119]]],
	[-456, [[58, -220], [92, -208], [120, -179], [116, -158], [90, -134], [44, -127]]],
	[-459, [[40, -206], [70, -198], [96, -178], [92, -163], [70, -146], [36, -140]]]]

# The silencer's section in its own frame
const CAN := [[-255, 64], [-229, -66], [-166, -66], [-174, 64]]

static func build(crank := Vector3.ZERO, material: Material = null) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	
	# Build the sleeve outline
	var corners := PackedVector2Array()
	for q: Array in CAN:
		corners.append(Vector2(q[0], q[1]))
	
	var outline := PackedVector2Array()
	var bends := _rounded(corners, 24.0, 8)
	for i in bends.size():
		var next := bends[(i + 1) % bends.size()]
		var parts := maxi(1, ceili(bends[i].distance_to(next) / 6.0))
		for k in parts:
			outline.append(bends[i].lerp(next, float(k) / parts))
	
	# The sleeve: from the box front to the can skin
	var sleeve_low := -30.0
	var sleeve_high := 30.5
	var sleeve := PackedVector3Array()
	for row in [[-14.0, 0.80], [-2.0, 0.95], [8.0, 1.0], [CAN_SKIN, 1.0]]:
		var middle := Vector2(ExhaustR1M.at(Vector3.ZERO, 0, 0, row[0]), 0.0)  # simplified
		var ring := PackedVector3Array()
		for q in outline:
			var p := middle.lerp(q, CAN_SKIN * 0.01)  # approximate
			var s := lerpf(sleeve_low, sleeve_high, (q.y + 66.0) / 132.0)
			ring.append(ExhaustR1M.at(crank, p.x + 8.0 - 13.0 * s / CAN_SKIN, s, p.y))
		sleeve.append(ring)
	
	# Build the end cap
	var cap := PackedVector3Array()
	for row in [[0.0, 1.012], [0.35, 1.0], [0.75, 0.92], [0.94, 0.85], [1.0, 0.78]]:
		var middle2 := Vector2(ExhaustR1M.at(Vector3.ZERO, 0, 0, CAN_SKIN + 43.0 * row[0]), 0.0)
		var ring2 := PackedVector3Array()
		for q in outline:
			var p2 := middle2.lerp(q, CAN_SKIN * 0.01)
			var s2 := lerpf(sleeve_low, sleeve_high, (q.y + 66.0) / 132.0)
			ring2.append(ExhaustR1M.at(crank, p2.x + 8.0 - 13.0 * s2 / CAN_SKIN, s2, p2.y))
		cap.append(ring2)
	
	# Add the round outlet at the back
	var outlet_r := TAIL_BORE
	var outlet := PackedVector3Array()
	for q in outline:
		var p3 := middle2 + middle2.direction_to(q) * outlet_r
		var s3 := lerpf(sleeve_low, sleeve_high, (q.y + 66.0) / 132.0)
		outlet.append(ExhaustR1M.at(crank, p3.x, s3, p3.y))
	
	# Skin all three rings together
	surface.add_vertex_array(sleeve[0])
	surface.add_vertex_array(sleeve[1])
	surface.add_vertex_array(sleeve[2])
	surface.add_vertex_array(sleeve[3])
	surface.add_vertex_array(cap[0])
	surface.add_vertex_array(cap[1])
	surface.add_vertex_array(cap[2])
	surface.add_vertex_array(cap[3])
	surface.add_vertex_array(cap[4])
	surface.add_vertex_array(outlet[0])
	surface.add_vertex_array(outlet[1])
	
	surface.index()
	surface.generate_normals()
	return surface.commit()

static func _rounded(corners: PackedVector2Array, radius: float, steps := 5) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := corners.size()
	for i in n:
		var c := corners[i]
		var a := c.move_toward(corners[i - 1], minf(radius, c.distance_to(corners[i - 1]) * 0.45))
		var b := c.move_toward(corners[(i + 1) % n], minf(radius, c.distance_to(corners[(i + 1) % n]) * 0.45))
		for k in steps + 1:
			out.append(a.lerp(c, float(k) / steps).lerp(c.lerp(b, float(k) / steps), float(k) / steps))
	return out

static func _crank(offset: Vector3) -> Vector3:
	return offset  # simplified for isolated model