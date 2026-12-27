class_name BadungMap
extends Node3D

# The streets of Badung, Bali (assets/maps/badung.bin, built by tools/map/build_badung.py from OpenStreetMap).
# Map frame: metres, x east, z south. The bike never leaves the scene's origin: the streets move under it, so all
# the existing bike, camera and sound code is untouched and float precision holds 30 km from the start.

const PATH := "res://assets/maps/badung.bin"
const SCALE := 10.0 # scene units per metre, the bike's own scale
const TILE := 200.0 # m
const DRAW_RADIUS := 450.0 # m
const WIDTH := [10.0, 8.0, 7.0, 6.0, 5.0, 3.5] # m by road class, ESTIMATE: OSM rarely tags a width

var names: PackedStringArray = []
var points := PackedVector2Array() # junction-merged: one entry per distinct OSM node position
var links: Array[PackedInt32Array] = [] # per point, the points it connects to
var segments := PackedInt32Array() # a, b, class, name index
var _grid := {} # Vector2i tile -> PackedInt32Array of segment numbers
var _tiles := {} # Vector2i tile -> MeshInstance3D
var _material: ShaderMaterial


# Returns false when the file is missing or is not a map.
func load_map(path := PATH) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_buffer(4).get_string_from_ascii() != "BDG1":
		return false
	file.get_double() # origin latitude, longitude: the tool's business
	file.get_double()
	for i in file.get_32():
		names.append(file.get_buffer(file.get_16()).get_string_from_utf8())
	var ids := {}
	for road in file.get_32():
		var kind := file.get_8()
		file.get_8() # flags: a motorbike here filters through both ways
		var name_id := file.get_16()
		var count := file.get_16()
		var raw := file.get_buffer(count * 8).to_int32_array()
		if raw.size() != count * 2:
			return false # cut short
		var last := -1
		for i in count:
			var key := Vector2i(raw[i * 2], raw[i * 2 + 1])
			var id: int = ids.get(key, -1)
			if id < 0:
				id = points.size()
				ids[key] = id
				points.append(Vector2(key) / 10.0)
				links.append(PackedInt32Array())
			if last >= 0 and last != id:
				links[last].append(id) # indexed in place: links[x] is a reference to the packed array
				links[id].append(last)
				var cell := _cell((points[last] + points[id]) * 0.5)
				if not _grid.has(cell):
					_grid[cell] = PackedInt32Array()
				_grid[cell].append(segments.size() / 4)
				segments.append_array(PackedInt32Array([last, id, kind, name_id]))
			last = id
	return not segments.is_empty()


static func _cell(p: Vector2) -> Vector2i:
	return Vector2i((p / TILE).floor())


# The nearest street to p (m): {point, distance, half_width, name, a, b}; empty when none is within a tile.
func nearest(p: Vector2, max_class := 5) -> Dictionary:
	var best := {}
	var best_d := INF
	var home := _cell(p)
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			for s: int in _grid.get(home + Vector2i(dx, dz), PackedInt32Array()):
				var kind := segments[s * 4 + 2]
				if kind > max_class:
					continue
				var a := segments[s * 4]
				var b := segments[s * 4 + 1]
				var q := Geometry2D.get_closest_point_to_segment(p, points[a], points[b])
				var d := p.distance_to(q)
				if d < best_d:
					best_d = d
					var name_id := segments[s * 4 + 3]
					best = {"point": q, "distance": d, "half_width": WIDTH[kind] * 0.5, "a": a, "b": b,
						"name": names[name_id] if name_id < names.size() else ""}
	return best


# Shortest road distance from `start` to every point within `reach` metres: {"dist": {id: m}, "from": {id: id}}.
func routes(start: int, reach: float) -> Dictionary:
	var dist := {start: 0.0}
	var from := {}
	var buckets: Array = [] # 10 m bands, near first: Dijkstra without a heap
	buckets.resize(int(reach / 10.0) + 2)
	for i in buckets.size():
		buckets[i] = []
	buckets[0].append(start)
	for band: Array in buckets:
		var i := 0
		while i < band.size():
			var id: int = band[i]
			i += 1
			for n: int in links[id]:
				var d: float = dist[id] + points[id].distance_to(points[n])
				if d < dist.get(n, INF) and d <= reach:
					dist[n] = d
					from[n] = id
					buckets[int(d / 10.0)].append(n)
	return {"dist": dist, "from": from}


# World transform for a bike leaning right by `lean`: a turn about the contact line under the bike (scene Z).
static func roll(lean: float) -> Transform3D:
	var pivot := Vector3(0.0, Ground.Y, 0.0)
	var turn := Basis(Vector3.BACK, -lean)
	return Transform3D(turn, pivot - turn * pivot)


# Where the bike is (m) and where it points (compass radians, 0 = north, clockwise). Draws what is near.
func place(bike: Vector2, heading: float, lean := 0.0) -> void:
	var tilt := roll(lean)
	var turn := Basis(Vector3(-cos(heading), 0.0, sin(heading)), Vector3.UP, Vector3(-sin(heading), 0.0, -cos(heading)))
	var home := _cell(bike)
	var span := int(ceil(DRAW_RADIUS / TILE))
	for dx in range(-span, span + 1):
		for dz in range(-span, span + 1):
			var cell := home + Vector2i(dx, dz)
			if _grid.has(cell) and not _tiles.has(cell):
				_tiles[cell] = _build_tile(cell)
				add_child(_tiles[cell])
	for cell: Vector2i in _tiles.keys():
		if maxi(absi(cell.x - home.x), absi(cell.y - home.y)) > span + 1:
			_tiles[cell].queue_free()
			_tiles.erase(cell)
			continue
		var offset := Vector2(cell) * TILE - bike
		_tiles[cell].transform = tilt * Transform3D(turn, turn * Vector3(offset.x * SCALE, Ground.Y, offset.y * SCALE))


func _build_tile(cell: Vector2i) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corner := Vector2(cell) * TILE
	for s: int in _grid[cell]:
		var a := points[segments[s * 4]] - corner
		var b := points[segments[s * 4 + 1]] - corner
		var kind := segments[s * 4 + 2]
		var half: float = WIDTH[kind] * 0.5
		var along := (b - a).normalized()
		var side := along.orthogonal() * half
		var length := a.distance_to(b)
		a -= along * half # overrun both ends so bends and junctions have no gaps
		b += along * half
		var height := 0.01 * (5 - kind) # the bigger road lies on top: no flicker at junctions
		var lined := 1.0 if kind <= 3 else 0.0
		var quad := [[a - side, -1.0, -half], [a + side, 1.0, -half], [b + side, 1.0, length + half],
			[a - side, -1.0, -half], [b + side, 1.0, length + half], [b - side, -1.0, length + half]]
		for v: Array in quad:
			st.set_uv(Vector2(v[1], v[2]))
			st.set_color(Color(lined, 0, 0))
			st.add_vertex(Vector3(v[0].x * SCALE, height * SCALE - 0.02, v[0].y * SCALE))
	var tile := MeshInstance3D.new()
	tile.mesh = st.commit()
	tile.material_override = _road_material()
	tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return tile


func _road_material() -> ShaderMaterial:
	if _material == null:
		var shader := Shader.new()
		shader.code = """
shader_type spatial;
render_mode cull_disabled;
void fragment() {
	float dash = step(abs(UV.x), 0.025) * step(fract(UV.y / 6.0), 0.5) * COLOR.r;
	float edge = step(0.93, abs(UV.x)) * COLOR.r;
	ALBEDO = mix(vec3(0.045, 0.047, 0.055), vec3(0.6), max(dash, edge));
	ROUGHNESS = 0.95;
}
"""
		_material = ShaderMaterial.new()
		_material.shader = shader
	return _material
