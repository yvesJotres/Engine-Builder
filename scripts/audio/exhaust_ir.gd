class_name ExhaustIr
extends RefCounted

# Builds a per-engine exhaust body by modifying the recorded base impulse response with the engine's own pipe
# geometry. The recorded base keeps the diffuse texture; the early reflections, quarter-wave resonances and
# displacement-dependent damping make the effective body distinct for every engine. A measured per-bike IR can
# still replace this through EngineSpec.exhaust_ir_path.

const RATE := 44100.0
# Mean gas temperature along each kind of pipe, C. Estimates: the gas leaves the port at 600 to 900 C (Heywood, Internal Combustion Engine
# Fundamentals, ch. 6) and cools along the system. The sound speed in a pipe is sqrt(gamma R T) at its own temperature, with the
# exhaust solver's gamma and R, so a hot primary rings higher than a cooler can of the same length.
const GAS_C := {"primary": 700.0, "secondary": 650.0, "collector": 600.0, "catalyst": 600.0, "mid": 500.0, "muffler": 400.0, "tail": 300.0}
const PATH_ORDER := ["primary", "secondary", "collector", "catalyst", "mid", "muffler", "tail"] # valve to outlet
const MAX_TAPS := 16384
const MOD_GAIN := 0.5

static func sound_speed(kind: String) -> float:
	return sqrt(ExhaustGas.GAMMA * ExhaustGas.R * (float(GAS_C.get(kind, 500.0)) + 273.15))


# The two resonances the body carries, from the layout: the first primary pipe alone and the whole valve-to-outlet path (one pipe of each kind,
# not every cylinder's pipes added together). The valve end is closed between events and the outlet is open, so it is a quarter-wave
# tube, f = 1 / (4 t) with t the travel time along it, and it also rings at the odd multiples.
static func resonances(layout: ExhaustLayout) -> Dictionary:
	var kinds := _kinds(layout)
	var t_path := 0.0
	for kind in PATH_ORDER:
		if kinds.has(kind):
			t_path += float(kinds[kind]["length"]) / sound_speed(kind)
	var out := {"path_hz": 0.0, "primary_hz": 0.0}
	if t_path > 0.0:
		out["path_hz"] = 1.0 / (4.0 * t_path)
	if kinds.has("primary"):
		out["primary_hz"] = sound_speed("primary") / (4.0 * float(kinds["primary"]["length"]))
	return out


# Mean length, cross-section and amplitude loss of the pipes of each kind: {kind: {length, area, loss, count}}. A kind with several pipes
# (one primary per cylinder) counts once, at its mean.
static func _kinds(layout: ExhaustLayout) -> Dictionary:
	var kinds := {}
	for pipe in layout.pipes:
		var length: float = pipe.length_m()
		if length <= 0.0:
			continue
		var e: Dictionary = kinds.get(str(pipe.kind), {"length": 0.0, "area": 0.0, "loss": 0.0, "count": 0})
		e["length"] += length
		e["area"] += pipe.area_m2()
		e["loss"] += pipe.loss * length
		e["count"] += 1
		kinds[str(pipe.kind)] = e
	for kind in kinds:
		var n := float(kinds[kind]["count"])
		kinds[kind]["length"] /= n
		kinds[kind]["area"] /= n
		kinds[kind]["loss"] /= n
	return kinds


static func modify(base: PackedFloat32Array, spec: EngineSpec, layout: ExhaustLayout) -> PackedFloat32Array:
	if base.is_empty() or layout == null or layout.pipes.is_empty():
		return base

	var kinds := _kinds(layout)
	var total_length := layout.total_length_m()
	if total_length <= 0.0:
		return base

	var primary_area: float = float(kinds["primary"]["area"]) if kinds.has("primary") else 0.0
	if primary_area <= 0.0:
		primary_area = 1.0
	var max_delay := 0
	for kind in kinds:
		max_delay = maxi(max_delay, int(round(2.0 * float(kinds[kind]["length"]) / sound_speed(str(kind)) * RATE)))

	var out := PackedFloat32Array()
	out.resize(mini(base.size() + max_delay, MAX_TAPS))
	for i in base.size():
		out[i] = base[i]

	# Early reflections at the pipe round-trip times, with the first open-end sign inversion.
	for kind in kinds:
		var delay := int(round(2.0 * float(kinds[kind]["length"]) / sound_speed(str(kind)) * RATE))
		var area_ratio := clampf(sqrt(float(kinds[kind]["area"]) / primary_area), 0.25, 2.0)
		var amp := exp(-float(kinds[kind]["loss"])) * area_ratio * MOD_GAIN
		_add_tap(out, base, delay, amp)
		_add_tap(out, base, delay * 2, -amp * 0.6)
		if kind == "muffler" and float(kinds[kind]["loss"]) > ExhaustLayout.BARE_LOSS: # an open cone or bare pipe is no box
			_add_tap(out, base, delay * 3, amp * 0.35)

	# Quarter-wave resonances of the primary and of the whole path, with their odd harmonics at 1/n strength. The frequencies are
	# physical (hot-gas sound speed, valve end closed and outlet open); the strengths (0.18, 0.12) and the 30 and 40 ms decays are estimates.
	var res := resonances(layout)
	for n in [1, 3, 5]:
		_add_resonance(out, float(res["primary_hz"]) * n, 0.18 / n, 0.03)
		_add_resonance(out, float(res["path_hz"]) * n, 0.12 / n, 0.04)

	# A short, deterministic diffuse tail. Larger engines breathe through a larger, darker canister.
	var displacement := clampf(spec.displacement_cc / 1000.0, 0.0, 1.0)
	var cutoff := clampf(2500.0 - 1500.0 * displacement, 700.0, 2500.0)
	var tau := clampf(0.02 + 0.00003 * spec.displacement_cc, 0.02, 0.08)
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed(spec, total_length)
	var alpha := 1.0 - exp(-TAU * cutoff / RATE)
	var low := 0.0
	for i in out.size():
		low += alpha * (rng.randf_range(-1.0, 1.0) - low)
		out[i] += low * exp(-float(i) / (tau * RATE)) * 0.12

	# Remove DC and normalize. The base kernel is normalized by sum-abs; keep this one peak-normalized because
	# the convolution stage expects an IR shape rather than an energy total.
	var mean := 0.0
	for v in out:
		mean += v
	mean /= maxf(float(out.size()), 1.0)
	var weight := 0.0
	for i in out.size():
		out[i] -= mean
		weight += absf(out[i])
	if weight <= 1e-9:
		return base
	# Match _kernel(): normalize by sum-abs, not by peak. The convolution stage expects the same IR gain as
	# the recorded base, or a peak-normalized body would be hundreds of times too loud.
	for i in out.size():
		out[i] /= weight
	return out


static func _add_tap(out: PackedFloat32Array, base: PackedFloat32Array, delay: int, amp: float) -> void:
	if delay <= 0 or delay >= out.size() or absf(amp) <= 1e-6:
		return
	var limit := mini(out.size(), base.size() + delay)
	for i in range(delay, limit):
		out[i] += base[i - delay] * amp


static func _add_resonance(out: PackedFloat32Array, hz: float, amp: float, decay_s: float) -> void:
	if hz <= 0.0:
		return
	var f := clampf(hz, 40.0, RATE * 0.45)
	for i in out.size():
		var env := exp(-float(i) / (decay_s * RATE))
		if env < 1e-4:
			break
		out[i] += sin(TAU * f * float(i) / RATE) * env * amp


static func _seed(spec: EngineSpec, total_length: float) -> int:
	var key := "%d|%.2f|%.2f|%.2f|%s|%.2f|%s|%.2f|%.3f" % [
		spec.cylinders, spec.displacement_cc, spec.bore_mm, spec.stroke_mm, spec.header,
		spec.header_primary_mm, spec.muffler_style, spec.redline_rpm, total_length,
	]
	return absi(hash(key))
