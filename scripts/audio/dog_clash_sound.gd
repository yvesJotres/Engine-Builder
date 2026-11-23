class_name DogClashSound
extends RefCounted

# Deterministic synthesis of a dog-ring engagement transient from a Gearbox event. One synth, three event types:
#   clash   - the fork pressing dogs that will not go in: tooth-passing grind against the chamfers
#   refuse  - the press giving up: a shorter, dying grind
#   engage  - the dogs going in: a clunk whose severity is the slip they took (clean match = soft tick)
# No RNG: every sample is a function of the event fields, so renders are bit-identical across runs. Output is
# DC-free and peak-limited below 0 dBFS. This is evidence/feedback audio, not the exhaust solver's output.

const SAMPLE_RATE := 44100
const PEAK_LIMIT := 0.89

# Metallic partials of a steel dog tooth struck axially (inharmonic cluster, Hz). ESTIMATE: order of the
# ring's bending modes for a ~30 mm radius steel slider; the exact spectrum is not sourced.
const PARTIALS := [1850.0, 2780.0, 4120.0, 5650.0]


static func render(event: Dictionary) -> PackedVector2Array:
	var type := str(event.get("type", "clash"))
	var intensity := clampf(float(event.get("intensity", 0.5)), 0.0, 1.0)
	var slip := absf(float(event.get("slip_omega", 0.0)))
	var duration := 0.30 if type == "clash" else (0.16 if type == "refuse" else 0.10)
	var n := int(duration * SAMPLE_RATE)
	var mono := PackedFloat64Array()
	mono.resize(n)
	if OS.get_environment("RDG") == "stderr": printerr("Z dcs-pre type=%s n=%d intensity=%s slip=%s" % [type, n, str(intensity), str(slip)]) # TEMP t_34481bf0
	if type == "engage":
		_render_engage(mono, intensity)
	else:
		_render_grind(mono, slip, intensity, type == "refuse")
	if OS.get_environment("RDG") == "stderr": printerr("Z dcs-synth-done") # TEMP t_34481bf0
	# DC removal, then peak limit: the audio gate requires no offset and no clipping at 0 dBFS.
	var mean := 0.0
	for v in mono:
		mean += v
	mean /= float(maxi(n, 1))
	var peak := 0.0
	for i in n:
		mono[i] -= mean
		peak = maxf(peak, absf(mono[i]))
	var gain := PEAK_LIMIT / maxf(peak, 1e-9) if peak > PEAK_LIMIT else 1.0
	var out := PackedVector2Array()
	out.resize(n)
	for i in n:
		var s := float(mono[i] * gain)
		out[i] = Vector2(s, s)
	return out


# Tooth-passing grind: the slider's chamfers ride over the target dogs at the slip speed. Each tooth strike is a
# decaying metallic burst; above ~1.2 kHz strike rate the discrete impacts are rendered as an amplitude-modulated
# buzz instead (the ear hears a buzz there anyway, and it keeps the render alias-free).
static func _render_grind(mono: PackedFloat64Array, slip: float, intensity: float, dying: bool) -> void:
	var n := mono.size()
	var duration := float(n) / SAMPLE_RATE
	var f_tooth := slip * float(Gearbox.DOG_COUNT) / TAU
	var amp := 0.25 + 0.75 * intensity
	var strike_cap := 1200.0
	var mod_freq := minf(f_tooth, strike_cap)
	for i in n:
		var t := float(i) / SAMPLE_RATE
		# Overall envelope: 3 ms attack, sustain, last 40 ms release; a refusal dies away exponentially instead.
		var env := clampf(t / 0.003, 0.0, 1.0) * clampf((duration - t) / 0.040, 0.0, 1.0)
		if dying:
			env *= exp(-t / (duration * 0.35))
		# Tooth-passing amplitude modulation: raised-cosine pulses, duty ~0.5.
		var phase := fmod(t * mod_freq, 1.0)
		var pulse := 0.5 + 0.5 * cos(TAU * phase) if phase < 0.5 else 0.0
		var mod := 0.35 + 0.65 * pulse
		var s := 0.0
		for k in PARTIALS.size():
			var f: float = PARTIALS[k]
			# Deterministic per-partial phase drift so the grind is not a pure tone.
			s += sin(TAU * f * t + float(k) * 1.7 + 0.4 * sin(TAU * 7.0 * t)) / float(k + 1)
		# Grit: deterministic hash noise, low level, band-shaped by the same envelope.
		var h := fmod(sin(float(i) * 12.9898) * 43758.5453, 1.0)
		s = s * 0.8 + (h * 2.0 - 1.0) * 0.2
		mono[i] = s * mod * env * amp * 0.5


# Engagement clunk: a low structural thud (the slider seating) plus a metallic tick. Severity scales with the
# slip the dogs took: a matched-rpm blip-down is a soft tick, a mismatched engagement is a bang.
static func _render_engage(mono: PackedFloat64Array, intensity: float) -> void:
	var n := mono.size()
	var amp := 0.15 + 0.85 * intensity
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var thud := (sin(TAU * 170.0 * t) + 0.6 * sin(TAU * 310.0 * t + 0.8)) * exp(-t / 0.022)
		var tick := sin(TAU * 2600.0 * t + 0.3) * exp(-t / 0.004)
		var env := clampf(t / 0.001, 0.0, 1.0)
		mono[i] = (thud * 0.8 + tick * (0.3 + 0.7 * intensity)) * env * amp