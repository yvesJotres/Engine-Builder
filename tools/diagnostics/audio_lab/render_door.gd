extends SceneTree

# Renders the door open and close events to WAVs for the audio gate (spectrogram + stats via audio_lab.py).
# Run: godot --headless --path . -s res://tools/diagnostics/audio_lab/render_door.gd

const OUT_DIR := "res://tools/diagnostics/out/audio/"


func _save(frames: PackedVector2Array, name: String) -> void:
	var wav := WavWriter.new()
	var err := wav.open(OUT_DIR + name, DoorSound.SAMPLE_RATE, 2, 16)
	if err != "":
		push_error(err)
		return
	wav.write_header()
	wav.store_samples(frames)
	wav.finish()
	var peak := 0.0
	for v in frames:
		peak = maxf(peak, absf(v.x))
	print("%s: %d frames, %.2f s, peak %.3f" % [name, frames.size(), frames.size() / float(DoorSound.SAMPLE_RATE), peak])


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_save(DoorSound.render({"type": "open", "intensity": 0.6}), "door_open.wav")
	_save(DoorSound.render({"type": "close", "intensity": 0.8}), "door_close.wav")
	print("DOOR_RENDER_DONE")
	quit(0)