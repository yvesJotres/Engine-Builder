extends RefCounted

# Turns one Gearbox engagement event (clash / refuse / engage) into a playable one-shot AudioStreamWAV.
# The synthesis itself is physics lane (scripts/audio/dog_clash_sound.gd); this is only the float -> 16-bit
# container the app's players need. The synth is DC-free and peak-limited to 0.89 full scale, so a 32767
# scale keeps every sample inside int16 with no clipping; the app adds further bus headroom with player gain.
# Preloaded, not class_name, so an OTA patch can add this file without touching the global class list.

const DogClash := preload("res://scripts/audio/dog_clash_sound.gd")


static func _z(m: String) -> void: # TEMP t_34481bf0
	if OS.get_environment("RDG") == "stderr": # TEMP t_34481bf0
		printerr("Z ", m) # TEMP t_34481bf0


static func stream(event: Dictionary) -> AudioStreamWAV:
	_z("gea-start %s" % str(event)) # TEMP t_34481bf0
	var samples: PackedVector2Array = DogClash.render(event)
	_z("gea-rendered n=%d" % samples.size()) # TEMP t_34481bf0
	var data := PackedByteArray()
	data.resize(samples.size() * 4) # stereo int16: 2 channels x 2 bytes
	for i in samples.size():
		data.encode_s16(i * 4, int(clampf(samples[i].x, -1.0, 1.0) * 32767.0))
		data.encode_s16(i * 4 + 2, int(clampf(samples[i].y, -1.0, 1.0) * 32767.0))
	_z("gea-encoded") # TEMP t_34481bf0
	var wav := AudioStreamWAV.new()
	_z("gea-new") # TEMP t_34481bf0
	# Godot 4.7 names these FORMAT_16_BITS/FORMAT_8_BITS (no FORMAT_PCM16 / FORMAT_STEREO16): verified against
	# ClassDB.class_get_integer_constant_list("AudioStreamWAV") with tools/diagnostics/gear_event_audio_probe.gd.
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	_z("gea-format") # TEMP t_34481bf0
	wav.stereo = true
	wav.mix_rate = DogClash.SAMPLE_RATE
	wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	_z("gea-props") # TEMP t_34481bf0
	wav.data = data
	_z("gea-data-set") # TEMP t_34481bf0
	return wav
