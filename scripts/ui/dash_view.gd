extends TextureRect

# A bike with a modelled dash is its own speedometer: the live cluster is drawn on the dash's screen, and this corner
# view is a camera on that dash. The nodes are found by name, so the builders that draw them stay untouched.

const Screen := preload("res://scripts/ui/dash_screen.gd")
const QUAD := "LiveScreen"
const MM := 0.01
const ASPECT := 1.6 # width over height of the corner view
const COVER_LAYER := 1 << 19 # bodywork the corner camera looks through
# node name: where the screen face is in that node (position, normal, up), its width
# and height from the builders, and how far the camera stands off so the whole instrument is in view
const DASHES := {
	# 4.2 in diagonal at 480 by 272; cockpit_r1m.gd
	"Dash": [Vector3(4.85, 0, 0) * MM, Vector3.RIGHT, Vector3.UP, Vector2(93, 52.6) * MM, 1.5, "r1m"],
	# the whole face over the gauge case, above its flat tach disc and ticks; bodywork_zx25r.gd
	"InstrumentCluster": [Vector3(0, 0.15, 0), Vector3.UP, Vector3.BACK, Vector2(1.75, 0.93), 1.9, "zx25r", "CockpitLiner"],
}

var screen: Control # the instrument face drawn on the dash; the HUD feeds it like its own
var _screen_port := SubViewport.new()
var _view_port := SubViewport.new()
var _camera := Camera3D.new()
var _dash: Node3D


func _init() -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen = Screen.new()
	_screen_port.transparent_bg = true # the letterbox round the cluster reads black on the opaque screen
	_screen_port.add_child(screen)
	_view_port.add_child(_camera)
	_camera.fov = 35.0
	_camera.near = 0.05
	_camera.cull_mask &= ~COVER_LAYER
	add_child(_screen_port)
	add_child(_view_port)


func _ready() -> void:
	texture = _view_port.get_texture()


# Looks for a visible modelled dash under `root` and makes its screen live. False: the bike has none.
func attach(root: Node) -> bool:
	if not (is_instance_valid(_dash) and _dash.is_inside_tree() and _dash.is_visible_in_tree()):
		_dash = null
		for key: String in DASHES:
			var found := root.find_child(key, true, false) as Node3D # built at run time, so not "owned"
			if found != null and found.is_visible_in_tree():
				_dash = found
				break
	_screen_port.render_target_update_mode = SubViewport.UPDATE_ALWAYS if _dash != null else SubViewport.UPDATE_DISABLED
	if _dash != null and not _dash.has_node(QUAD):
		_add_screen()
	return _dash != null


func _add_screen() -> void:
	var at: Array = DASHES[String(_dash.name)]
	var normal: Vector3 = at[1]
	var up: Vector3 = at[2]
	var size_3d: Vector2 = at[3]
	screen.face = at[5]
	_screen_port.size = Vector2i(roundi(600.0 * size_3d.x / size_3d.y), 600)
	screen.size = _screen_port.size
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED # a TFT lights itself
	material.albedo_texture = _screen_port.get_texture()
	var quad := MeshInstance3D.new()
	quad.name = QUAD
	quad.mesh = QuadMesh.new()
	(quad.mesh as QuadMesh).size = size_3d
	quad.material_override = material
	quad.transform = Transform3D(Basis(up.cross(normal), up, normal), at[0])
	_dash.add_child(quad)
	if at.size() > 6: # the ZX-25R's cockpit liner stands over the bottom of its gauges
		var cover := _dash.get_parent().find_child(at[6], true, false) as VisualInstance3D
		if cover != null:
			cover.layers = COVER_LAYER
	screen.queue_redraw()


func _process(_delta: float) -> void:
	var live := is_visible_in_tree() and is_instance_valid(_dash) and _dash.is_inside_tree()
	_view_port.render_target_update_mode = SubViewport.UPDATE_ALWAYS if live else SubViewport.UPDATE_DISABLED
	if not live:
		return
	_view_port.size = Vector2i(maxi(2, int(size.x)), maxi(2, int(size.y)))
	var quad := _dash.get_node(QUAD) as Node3D
	var at: Array = DASHES[String(_dash.name)]
	var up: Vector3 = (_dash.global_basis * (at[2] as Vector3)).normalized()
	# from a rider's eye: off the face and a little above it
	var way := (quad.global_basis.z.normalized() + Vector3.UP * 0.6).normalized()
	_camera.current = true
	_camera.look_at_from_position(_dash.global_position + way * float(at[4]), _dash.global_position, up)
