extends SceneTree

# Renders a scene the way the Samsung Galaxy A56 shows it: landscape 2340x1080, stretch canvas_items + aspect expand from the
# 1920x1080 design size (what project.godot sets for the mobile feature), then writes the frame and prints each Control's
# on-screen height in millimetres at the A56's ~385 ppi, so a touch target can be checked against the 7 mm guideline.
#   godot --path . --windowed --resolution 2340x1080 -s tools/diagnostics/a56_shot.gd -- <scene> <out.png> [content_scale_factor]
const PPI := 385.0


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var scene_path: String = args[0] if args.size() > 0 else "res://scenes/main_menu.tscn"
	var out: String = args[1] if args.size() > 1 else "user://a56.png"
	var factor := float(args[2]) if args.size() > 2 else 1.0
	# A SubViewport the size of the phone screen: the same scale 1.0 and 2340x1080 visible rect the A56 gives the 1920x1080 design,
	# whatever the size of this machine's screen.
	var sv := SubViewport.new()
	sv.size = Vector2i(roundi(2340.0 / factor), roundi(1080.0 / factor)) # a UI scale of f leaves the layout a screen of 2340/f x 1080/f
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.gui_embed_subwindows = true
	sv.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	root.add_child(sv)
	var node: Node = load(scene_path).instantiate()
	sv.add_child(node)
	for i in 120:
		await process_frame
	var img := sv.get_texture().get_image()
	img.resize(2340, 1080, Image.INTERPOLATE_BILINEAR)
	img.save_png(out)
	print("viewport=", sv.size, " (factor ", factor, ")")
	_measure(node, factor)
	quit()


func _measure(n: Node, s: float) -> void:
	if n is BaseButton and (n as Control).is_visible_in_tree():
		var c := n as Control
		var mm := c.size.y * s / PPI * 25.4
		print("%-34s %5.0fx%-4.0f px  -> %.1f mm tall  text=%s" % [str(n.name), c.size.x * s, c.size.y * s, mm, str(n.get("text"))])
	for child in n.get_children():
		_measure(child, s)
