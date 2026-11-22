extends SceneTree

# Isolated backfire-voice probe (t_ff52f299). Renders EngineSound.backfire(energy_j) alone on a
# silent bed so the synthesis from last_backfire_j can be measured without the engine note:
# envelope, spectrum, energy scaling, saturation knee, and the 110 ms refractory / single-voice
# overwrite behaviour on a burst. No sim, no physics changes — audio layer only.
#
# Run: <godot_console> --headless --path . --quit-after 60000 -s res://tools/probe_pop_voice.gd
# Writes reports/backfire/voice_*.wav + voice_summary.log.

const ENGINE_SPEC := preload("res://scripts/sim/engine_spec.gd")
const PRESETS := preload("res://scripts/presets/presets.gd")
const WAV_WRITER := preload("res://scripts/audio/wav_writer.gd")

const RATE := 44100.0
const OUT_DIR := "res://reports/backfire/"
const BIKE := "honda_cbr1000rrr_sp"

var log_lines: Array = []


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var spec := ENGINE_SPEC.new()
	var preset: Dictionary = PRESETS.PRESETS[BIKE]
	var props := {}
	for p in spec.get_property_list():
		props[p.name] = true
	for key in preset:
		if props.has(key):
			spec.set(key, preset[key])
	spec.launch_control = false

	# silent bed: no flow pushed, drive not running
	var bed := make_sound(spec)
	var bed_frames := bed.render(int(RATE * 0.2))
	write_wav("voice_bed", bed_frames)
	say("bed 0.2 s: peak %.6f (silent bed check)" % peak_of(bed_frames))
	bed.free()

	# single events across the energy-scaling range
	for e in [10.0, 50.0, 268.0, 645.0]:
		var s := make_sound(spec)
		s.render(int(RATE * 0.05)) # settle
		s.backfire(e)
		var frames := s.render(int(RATE * 0.5))
		write_wav("voice_%dj" % int(e), frames)
		var amp: float = clampf(0.011 * sqrt(e), 0.0, 0.18)
		say("single %5.0f J: expected amp %.4f (0.011*sqrt(J), cap 0.18) | wav peak %.4f" % [e, amp, peak_of(frames)])
		s.free()

	# burst: 5 events, some inside the 110 ms refractory, some after it but inside the 180 ms ring
	var s := make_sound(spec)
	s.render(int(RATE * 0.05))
	var schedule := [[0.00, 80.0], [0.06, 150.0], [0.12, 60.0], [0.20, 300.0], [0.30, 120.0]]
	var frames := PackedVector2Array()
	var t := 0.0
	var next := 0
	var total := int(RATE * 0.8)
	var done := 0
	while done < total:
		if next < schedule.size() and t >= schedule[next][0] - 1.0e-9:
			var e: float = schedule[next][1]
			var dropped: bool = s._pop_gap > 0.0
			s.backfire(e)
			say("burst t=%.2f s %5.0f J: %s (gap left %.3f s)" % [t, e, "DROPPED by refractory" if dropped else "accepted", s._pop_gap])
			next += 1
		var chunk := mini(int(RATE / 60.0), total - done)
		frames.append_array(s.render(chunk))
		done += chunk
		t = float(done) / RATE
	write_wav("voice_burst", frames)
	say("burst wav peak %.4f" % peak_of(frames))
	s.free()

	var f := FileAccess.open(OUT_DIR + "voice_summary.log", FileAccess.WRITE)
	f.store_string("\n".join(log_lines) + "\n")
	f.close()
	quit(0)


func make_sound(spec: EngineSpec) -> EngineSound:
	var s := EngineSound.new()
	s.setup(spec, ExhaustLayout.build(spec))
	s.audio_enabled = true
	s.rpm = 9000.0
	return s


func write_wav(label: String, frames: PackedVector2Array) -> void:
	var w := WAV_WRITER.new()
	var err := w.open(OUT_DIR + label + ".wav", int(RATE), 2, 16)
	if err != "":
		say("WAV open failed: " + err)
		return
	w.write_header()
	w.store_samples(frames)
	w.finish()


func peak_of(frames: PackedVector2Array) -> float:
	var p := 0.0
	for f in frames:
		p = maxf(p, absf(f.x))
	return p


func say(s: String) -> void:
	print(s)
	log_lines.append(s)
