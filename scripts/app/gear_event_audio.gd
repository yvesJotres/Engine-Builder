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
# is safe. Built once per key for the process's lifetime.
#
# t_34481bf0 (round 2): a cache MISS used to build (synthesise + encode + AudioStreamWAV.new +
# the native `data` setter) inline on the main thread. That native `data` setter is the isolated
# stall site (reports/tutorial_freeze_diag/HANDOFF.md) -- it intermittently blocks for >1 s, almost
# certainly contention with the audio mixer thread. The cache alone (round 1, cd621b1) only cuts
# how OFTEN the setter runs; it does not stop it running mid-frame on a miss. Fix: on a miss, kick
# the build to WorkerThreadPool and return null for this occurrence (that one voice drops, same as
# a stolen voice slot in _play_gear_event) instead of calling the native setter from the main thread.
# Once the background task finishes the entry is cached for every later occurrence of that bucket.
static var _cache: Dictionary = {}
static var _pending: Dictionary = {} # key -> true while a background build is in flight
static var _mutex := Mutex.new()


static func _key(event: Dictionary) -> String:
	var type := str(event.get("type", "clash"))
	var intensity := clampf(float(event.get("intensity", 0.5)), 0.0, 1.0)
	var slip := absf(float(event.get("slip_omega", 0.0)))
	# 0.02 intensity steps (51 buckets) and 0.5 rad/s slip steps: inaudible quantisation for
	# feedback audio, keeps the cache small and bounded.
	var qi := roundi(intensity / 0.02)
	var qs := roundi(slip / 0.5)
	return "%s:%d:%d" % [type, qi, qs]


static func _build(event: Dictionary, key: String) -> void:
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
	wav.data = data # the isolated stall site -- now off the main thread.
	_mutex.lock()
	_cache[key] = wav
	_pending.erase(key)
	_mutex.unlock()


# Returns the cached stream for this event, or null if none is built yet. Never blocks: a miss
# starts a background build and returns null immediately, so the caller must tolerate a dropped
# voice on the very first occurrence of a given quantised bucket.
static func stream(event: Dictionary) -> AudioStreamWAV:
	var key := _key(event)
	_mutex.lock()
	var cached: AudioStreamWAV = _cache.get(key)
	var already_pending: bool = _pending.get(key, false)
	if cached == null and not already_pending:
		_pending[key] = true
	_mutex.unlock()
	if cached != null:
		return cached
	if not already_pending:
		WorkerThreadPool.add_task(_build.bind(event.duplicate(), key))
	return null
