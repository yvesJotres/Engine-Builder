class_name DoorSound
extends RefCounted

# Deterministic synthesis of a hinged door opening and closing. One synth, two events:
#   open  - handle turn (two metal clicks), hinge creak while the leaf swings, soft check at full travel
#   close - latch tongue click, leaf hitting the frame stop (low thud + panel ring), striker click, seal settle
# No RNG: every sample is a function of time and the event fields, so renders are bit-identical across runs.
# Output is DC-free and peak-limited below 0 dBFS. This is evidence/feedback audio, not the exhaust solver's output.
# Model and estimates: docs/engine_physics/21_door_event_sound.md. Gate: tests/unit/audio/door_sound_test.gd.

const SAMPLE_RATE := 44100
const PEAK_LIMIT := 0.89

# Event timings, seconds from event start. ESTIMATE: hand-timed order of a domestic hinged door; no recording sourced.
const OPEN_HANDLE_1 := 0.05 # handle spindle takes up slack
const OPEN_HANDLE_2 := 0.13 # handle hits its stop
const OPEN_CREAK_START := 0.22
const OPEN_CREAK_END := 1.30
const OPEN_CHECK := 1.38 # leaf reaches full travel against the stay/check
const CLOSE_TONGUE := 0.02 # spring latch tongue starts riding the strike plate
const CLOSE_IMPACT := 0.10 # leaf meets the frame stop
const CLOSE_STRIKER := 0.145 # latch snaps into the strike box
const CLOSE_SEAL_END := 0.42 # compression seal stops relaxing

# Hinge creak: stick-slip friction in the pin/barrel. Each slip is a short damped ring; the slip rate rises as the
# leaf accelerates and falls as it eases into the check. Frequencies are ESTIMATES for a ~10 mm steel hinge pin.
const CREAK_F0 := 620.0
const CREAK_F1 := 880.0
const CREAK_RING_TAU := 0.012
const CREAK_SLIPS := 26

# Panel modes of the leaf struck at the stop: a ~0.8 x 2.0 m wood/composite slab on hinges. First bending mode and
# two higher partials, ESTIMATE (no modal test sourced). The close thud is the frame/stop structural response.
const PANEL_MODES := [95.0, 180.0, 340.0] # Hz
const PANEL_TAUS := [0.090, 0.055, 0.030] # s, decay per mode
const THUD_F := 70.0
const THUD_TAU := 0.045


static func render(event: Dictionary) -> PackedVector2Array:
	var type := str(event.get("type", "close"))
	var intensity := clampf(float(event.get("intensity", 0.6)), 0.0, 1.0)
	var duration := 1.70 if type == "open" else 0.60
	var n := int(duration * SAMPLE_RATE)
	var mono := PackedFloat64Array()
	mono.resize(n)
	if type == "open":
		_render_open(mono, intensity)
	else:
		_render_close(mono, intensity)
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
	# Final 5 ms fade: DC removal leaves a ~mean-sized step at the buffer edge; the fade kills that click.
	var fade_n := int(0.005 * SAMPLE_RATE)
	var out := PackedVector2Array()
	out.resize(n)
	for i in n:
		var tail := clampf(float(n - 1 - i) / float(fade_n), 0.0, 1.0)
		var s := float(mono[i] * gain * tail)
		out[i] = Vector2(s, s)
	return out


# A metal click: broadband attack (1 ms) into a damped inharmonic pair. Used for handle, tongue and striker.
static func _click(mono: PackedFloat64Array, t0: float, amp: float, f_a: float, f_b: float, tau: float) -> void:
	var n := mono.size()
	var i0 := int(t0 * SAMPLE_RATE)
	var span := int(6.0 * tau * SAMPLE_RATE)
	for i in range(i0, mini(i0 + span, n)):
		var t := float(i - i0) / SAMPLE_RATE
		var env := clampf(t / 0.001, 0.0, 1.0) * exp(-t / tau)
		mono[i] += amp * env * (sin(TAU * f_a * t) + 0.55 * sin(TAU * f_b * t + 0.7))


# Stick-slip creak: slips scheduled by integrating a rate that follows the swing speed (smoothstep in angle).
# Each slip rings at a frequency drifting with pin load; deterministic hash gives per-slip amplitude scatter.
static func _creak(mono: PackedFloat64Array, t_start: float, t_end: float, amp: float) -> void:
	var n := mono.size()
	var dur := t_end - t_start
	# Cumulative slip count: rate ~ swing speed, zero at both ends, peak mid-swing. Integral of sin^2 over [0,1] is 0.5,
	# so scale by 2*CREAK_SLIPS to land exactly CREAK_SLIPS slips.
	for k in CREAK_SLIPS:
		# Invert the cumulative by bisection on u in [0,1]: C(u) = u - sin(TAU*u)/TAU, normalized by 0.5.
		var target := (float(k) + 0.5) / float(CREAK_SLIPS)
		var lo := 0.0
		var hi := 1.0
		for _it in 40:
			var mid := 0.5 * (lo + hi)
			var c := (mid - sin(TAU * mid) / TAU) / 0.5
			if c < target:
				lo = mid
			else:
				hi = mid
		var u := 0.5 * (lo + hi)
		var ts := t_start + u * dur
		var i0 := int(ts * SAMPLE_RATE)
		if i0 >= n:
			continue
		# Per-slip deterministic scatter: hash of the slip index.
		var h := fmod(sin(float(k) * 12.9898) * 43758.5453, 1.0)
		var f := lerpf(CREAK_F0, CREAK_F1, u) * (0.92 + 0.16 * h)
		var a := amp * (0.55 + 0.45 * h) * (0.4 + 0.6 * sin(PI * u)) # louder mid-swing
		var span := int(5.0 * CREAK_RING_TAU * SAMPLE_RATE)
		for i in range(i0, mini(i0 + span, n)):
			var t := float(i - i0) / SAMPLE_RATE
			var env := clampf(t / 0.002, 0.0, 1.0) * exp(-t / CREAK_RING_TAU)
			# Ring plus a little friction hiss (hash noise), the scrape between slips.
			var hiss := fmod(sin(float(i) * 78.233) * 43758.5453, 1.0) * 2.0 - 1.0
			mono[i] += a * env * (0.85 * sin(TAU * f * t + 0.3 * sin(TAU * 2.0 * f * t)) + 0.15 * hiss)


static func _render_open(mono: PackedFloat64Array, intensity: float) -> void:
	var amp := 0.25 + 0.75 * intensity
	_click(mono, OPEN_HANDLE_1, 0.30 * amp, 2400.0, 3650.0, 0.006)
	_click(mono, OPEN_HANDLE_2, 0.42 * amp, 1900.0, 3100.0, 0.008)
	_creak(mono, OPEN_CREAK_START, OPEN_CREAK_END, 0.30 * amp)
	# Soft check at full travel: low, short, no panel ring (the stay absorbs it).
	var n := mono.size()
	var i0 := int(OPEN_CHECK * SAMPLE_RATE)
	for i in range(i0, mini(i0 + int(0.12 * SAMPLE_RATE), n)):
		var t := float(i - i0) / SAMPLE_RATE
		mono[i] += 0.22 * amp * exp(-t / 0.025) * sin(TAU * 140.0 * t)


static func _render_close(mono: PackedFloat64Array, intensity: float) -> void:
	var amp := 0.25 + 0.75 * intensity
	var n := mono.size()
	# Latch tongue riding the strike plate: a light tick before contact.
	_click(mono, CLOSE_TONGUE, 0.16 * amp, 2800.0, 4300.0, 0.004)
	# Impact: frame thud + panel modes. Severity scales the thud more than the ring (a slammed door excites the stop).
	var i0 := int(CLOSE_IMPACT * SAMPLE_RATE)
	var thud_amp := (0.35 + 0.65 * intensity) * amp
	var ring_amp := (0.55 + 0.45 * intensity) * amp
	for i in range(i0, n):
		var t := float(i - i0) / SAMPLE_RATE
		var env := clampf(t / 0.001, 0.0, 1.0)
		var s := thud_amp * sin(TAU * THUD_F * t + 0.4) * exp(-t / THUD_TAU)
		for k in PANEL_MODES.size():
			s += ring_amp * 0.45 / float(k + 1) * sin(TAU * PANEL_MODES[k] * t + float(k) * 0.9) * exp(-t / PANEL_TAUS[k])
		mono[i] += s * env
	# Striker snap: the latch seating, a bright double-frequency click just after impact.
	_click(mono, CLOSE_STRIKER, (0.30 + 0.40 * intensity) * amp, 2100.0, 3400.0, 0.007)
	# Seal settle: very low, slow relaxation of the compression seal, over by CLOSE_SEAL_END.
	var i1 := int(CLOSE_IMPACT * SAMPLE_RATE)
	var i2 := int(CLOSE_SEAL_END * SAMPLE_RATE)
	for i in range(i1, mini(i2, n)):
		var t := float(i - i1) / SAMPLE_RATE
		var u := t / (CLOSE_SEAL_END - CLOSE_IMPACT)
		mono[i] += 0.10 * amp * (1.0 - u) * exp(-t / 0.10) * sin(TAU * 55.0 * t)