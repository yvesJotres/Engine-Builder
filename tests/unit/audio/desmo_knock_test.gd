extends SceneTree

# A desmo valve knocks once across the rocker play on each flank; a sprung valve does not.


func _init() -> void:
	await process_frame
	var spec := EngineSpec.new()
	for key in Presets.PRESETS["ducati_panigale_v4"]:
		spec.set(key, Presets.PRESETS["ducati_panigale_v4"][key])
	var layer := ValvetrainLayer.new()
	layer.configure(spec)
	var desmo := layer._event_deg.size()
	var knocks := layer._desmo_transfers(spec, true)
	spec.desmo_play_mm = 0.0
	layer.configure(spec)
	var ok := desmo == 8 and layer._event_deg.size() == 4 and knocks.size() == 2
	print("PASS" if ok else "FAIL events desmo=%d sprung=%d intake=%s" % [desmo, layer._event_deg.size(), knocks])
	quit(0 if ok else 1)
