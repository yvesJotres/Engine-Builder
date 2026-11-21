extends SceneTree

# Screenshots of the tutorial card on each kind of step, in a real window (headless has no layout): where the card sits, the arrow, the cue.
#   godot --path . --windowed --resolution 1280x720 -s tools/diagnostics/tutorial_card_shots.gd -- OUT_DIR
# Writes OUT_DIR/card_<step>.png for a few steps. The flag file is a throwaway.

const Tutorial := preload("res://scripts/tutorial/tutorial.gd")
const STEPS := ["ignition", "throttle", "orbit", "cylinders", "first", "pull", "climb", "stop", "save", "closing"] # step ids


func _init() -> void:
	var out := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "user://card_shots"
	DirAccess.make_dir_recursive_absolute(out)
	Tutorial.FLAG_PATH = "user://tutorial_card_shots.cfg"
	Tutorial.VOICE_ENABLED = false
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 30:
		await process_frame
	main.start_tutorial()
	for i in 60:
		await process_frame
	var tut: Node = main._tutorial
	for i in 40:
		await process_frame
	get_root().get_viewport().get_texture().get_image().save_png("%s/card_welcome.png" % out)
	for id in STEPS:
		tut._go(tut._steps.find_custom(func(st: Dictionary) -> bool: return st["id"] == id))
		for i in 90: # the card glides to its place
			await process_frame
		get_root().get_viewport().get_texture().get_image().save_png("%s/card_%s.png" % [out, id])
	print("shots in ", out)
	tut._end(false)
	quit()
