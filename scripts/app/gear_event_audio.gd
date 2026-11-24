extends RefCounted

# Turns one Gearbox engagement event (clash / refuse / engage) into a playable one-shot AudioStreamWAV.
# The synthesis itself is physics lane (scripts/audio/dog_clash_sound.gd); this is only the float -> 16-bit
# container the app's players need. The synth is DC-free and peak-limited to 0.89 full scale, so a 32767
# scale keeps every sample inside int16 with no clipping; the app adds further bus headroom with player gain.
# Preloaded, not class_name, so an OTA patch can add this file without touching the global class list.

const DogClash := preload("res://scripts/audio/dog_clash_sound.gd")

# Cache of built streams, keyed on a quantised event so the same clash/refuse/engage at
# effectively the same severity reuses one AudioStreamWAV instead of re-synthesising and
# re-encoding every occurrence. AudioStreamWAV is a stateless resource (playback position lives
# on the AudioStreamPlayer, not the resource), so sharing one instance across simultaneous voices
# is safe. Built once per key for the process's lifetime. (t_34481bf0: this also cuts how often
# AudioStreamWAV's native `data` setter runs on the main thread during gameplay -- that setter is
# where the intermittent engagement-time stall was isolated to; see reports/tutorial_freeze_diag/.)
static var _cache: Dictionary = {}


static func _key(event: Dictionary) -> String:
	var type := str(event.get("type", "clash"))
	var intensity := clampf(float(event.get("intensity", 0.5)), 0.0, 1.0)
	var slip := absf(float(event.get("slip_omega", 0.0)))
	# 0.02 intensity steps (51 buckets) and 0.5 rad/s slip steps: inaudible quantisation for
	# feedback audio, keeps the cache small and bounded.
	var qi := roundi(intensity / 0.02)
	var qs := roundi(slip / 0.5)
	return "%s:%d:%d" % [type, qi, qs]


static func stream(event: Dictionary) -> AudioStreamWAV:
	var key := _key(event)
	var cached: AudioStreamWAV = _cache.get(key)
	if cached != null:
		return cached
	var samples: PackedVector2Array = DogClash.render(event)
	var data := PackedByteArray()
	data.resize(samples.size() * 4) # stereo int16: 2 channels x 2 bytes
	for i in samples.size():
		data.encode_s16(i * 4, int(clampf(samples[i].x, -1.0, 1.0) * 32767.0))
		data.encode_s16(i * 4 + 2, int(clampf(samples[i].y, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	# Godot 4.7 names these FORMAT_16_BITS/FORMAT_8_BITS (no FORMAT_PCM16 / FORMAT_STEREO16): verified against
	# ClassDB.class_get_integer_constant_list("AudioStreamWAV") with tools/diagnostics/gear_event_audio_probe.gd.
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.stereo = true
	wav.mix_rate = DogClash.SAMPLE_RATE
	wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	wav.data = data
	_cache[key] = wav
	return wav
