extends SceneTree

# Prints what the Sound tab's exhaust IR picker offers, and proves every entry round-trips label -> path -> label
# and points at a file that exists. Run: godot --headless --path . -s res://tools/diagnostics/ir_library_probe.gd

const IrLibrary := preload("res://scripts/audio/ir_library.gd")


func _init() -> void:
	var items := IrLibrary.items()
	var bad := 0
	for label in items:
		var path := IrLibrary.path_of(label)
		if IrLibrary.label_of(path) != label:
			bad += 1
			print("ROUNDTRIP FAIL  %s -> %s -> %s" % [label, path, IrLibrary.label_of(path)])
		if path != "" and not FileAccess.file_exists(path):
			bad += 1
			print("MISSING FILE    %s -> %s" % [label, path])
	var labels: Array = items
	var atg := labels.filter(func(l): return String(l).begins_with("atg "))
	print("items offered: %d  (1 Automatic + %d responses, %d of them from assets/ir/atg)" % [items.size(), items.size() - 1, atg.size()])
	print("first 5:")
	for label in labels.slice(0, 5):
		print("  %-34s %s" % [label, IrLibrary.path_of(label)])
	print("last 3:")
	for label in labels.slice(labels.size() - 3, labels.size()):
		print("  %-34s %s" % [label, IrLibrary.path_of(label)])
	print("sfx excluded: %s" % ("yes" if labels.filter(func(l): return String(l).begins_with("sfx ")).is_empty() else "NO"))
	print("RESULT: %s" % ("PASS" if bad == 0 else "FAIL %d" % bad))
	quit(1 if bad > 0 else 0)
