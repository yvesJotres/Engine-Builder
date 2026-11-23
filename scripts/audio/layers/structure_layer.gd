class_name StructureLayer
extends SoundLayer

# Structure-borne combustion noise: the cylinder-pressure force excites the block, and the block radiates a broadband,
# noise-like pressure in the low-order band (40-300 Hz). At idle the owner's Ninja 300 engine-mic low band is Gaussian
# (40-300 Hz excess kurtosis ~0), not a clean impulse train; the sim had no such source, so its engine-mic low band was
# spiky (texture low 67) and missing energy (overlap 60). This layer supplies that noise-like, firing-locked, load-scaled
# radiation on the engine-mic bus. Model + sources: docs/engine_physics/25_structure_borne_combustion_noise.md (Priede;
# Heywood). The band edges, depth, idle floor, rpm exponent and the level constant A are estimates anchored to one
# recording; they are not measured block transfer functions.

const ANCHOR := 0.16 # the one free level constant, anchored to the Ninja idle engine-mic (doc 25); bank gain scales it
const NOISE_SIZE := 32768
const NOISE_MASK := NOISE_SIZE - 1
const F_LP := 250.0 # block low-order radiation band top, Hz (3-pole -> 18 dB/oct)
const F_HP := 45.0 # band bottom, Hz (1-pole -> 6 dB/oct); below this the phone/mic rolls off anyway
const TAU_MS := 4.0 # combustion envelope decay, ms (matches the real idle pulse ring-down, doc 25)
const DEPTH := 0.35 # firing AM depth over the continuous floor; shallow keeps the band Gaussian (raw kurt ~3)
const IDLE_FLOOR := 0.40 # combustion force fraction at closed-throttle idle (idle IMEP vs friction); estimate
const RPM_REF := 1400.0
const RPM_EXP := 0.6 # combustion-noise amplitude rises with speed (Priede-like); estimate
const RPM_CAP := 3.0
const FADE_S := 1.5 # smooth-in after firing, no catch sweep
const LIMIT := 0.2 # layer contract: nominal peak at the loudest

var _rng := RandomNumberGenerator.new()
var _noise := PackedFloat32Array()
var _phase := 0
var _a_lp := 0.0 # one-pole lowpass coefficient at F_LP (cascaded three times -> 3-pole)
var _a_hp := 0.0 # one-pole highpass coefficient at F_HP
var _decay := 0.0 # combustion envelope per-sample decay
var _lp1 := 0.0
var _lp2 := 0.0
var _lp3 := 0.0
var _hp_y := 0.0
var _hp_x := 0.0
var _comb := 0.0 # combustion envelope state
var _fire_samples: Array[int] = []
var _sample_idx := 0


func configure(_spec: EngineSpec) -> void:
	_a_lp = _alpha(F_LP)
	# one-pole highpass pole is RC/(RC+dt) = 1 - alpha_lp, NOT alpha_lp (that would be a differentiator).
	_a_hp = 1.0 - _alpha(F_HP)
	_decay = exp(-1.0 / (TAU_MS * 0.001 * RATE))
	reset()


# one-pole lowpass coefficient a = dt/(RC+dt), RC = 1/(2 pi f); the same form ExhaustSound.alpha uses. TAU is the
# GDScript global constant 2 pi.
func _alpha(freq: float) -> float:
	var rc := 1.0 / (TAU * freq)
	var dt := 1.0 / RATE
	return dt / (rc + dt)


func reset() -> void:
	_rng.seed = 0x57C7B0E1
	_noise.resize(NOISE_SIZE)
	for i in NOISE_SIZE:
		_noise[i] = _rng.randf_range(-1.0, 1.0)
	_phase = 0
	_lp1 = 0.0
	_lp2 = 0.0
	_lp3 = 0.0
	_hp_y = 0.0
	_hp_x = 0.0
	_comb = 0.0
	_sample_idx = 0
	_fire_samples.clear()


func render(frames: int, c: SoundContext) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(frames)
	if not c.running or c.rpm < 1.0:
		_fire_samples.clear()
		return out
	# Firing events at combustion TDC (phi = 0 mod 720), placed from the live cylinder phases exactly as the valvetrain
	# layer places valve events. A fire excites the combustion envelope; between fires it decays to the continuous floor.
	var fire_rpm := maxf(c.rpm, 200.0)
	var samples_per_deg := RATE * 60.0 / (fire_rpm * 360.0)
	_fire_samples.clear()
	for phi in c.cylinder_phase_deg:
		var to_fire := fposmod(-phi, 720.0)
		var s := int(to_fire * samples_per_deg)
		while s < frames:
			_fire_samples.append(s)
			s += int(720.0 * samples_per_deg)
	_fire_samples.sort()
	var load := clampf(c.load, 0.0, 1.0)
	var force := IDLE_FLOOR + (1.0 - IDLE_FLOOR) * load
	var spd := minf(pow(maxf(c.rpm, 1.0) / RPM_REF, RPM_EXP), RPM_CAP)
	var fade := clampf(c.fire_time / FADE_S, 0.0, 1.0)
	var level := ANCHOR * force * spd * fade * fade
	var floor_amp := 1.0 - DEPTH
	var fi := 0
	var nf := _fire_samples.size()
	for i in frames:
		var idx := _sample_idx + i
		while fi < nf and _fire_samples[fi] <= idx:
			_comb += 1.0
			fi += 1
		_comb *= _decay
		var env := floor_amp + DEPTH * clampf(_comb, 0.0, 1.0)
		# band-shaped noise carrier: 1-pole HP at F_HP, then 3-pole LP at F_LP
		var x := _noise[_phase & NOISE_MASK]
		_phase += 1
		var hp := _a_hp * (_hp_y + x - _hp_x)
		_hp_x = x
		_hp_y = hp
		_lp1 += _a_lp * (hp - _lp1)
		_lp2 += _a_lp * (_lp1 - _lp2)
		_lp3 += _a_lp * (_lp2 - _lp3)
		var v := _lp3 * env * level
		out[i] = LIMIT * tanh(v / LIMIT)
	_sample_idx += frames
	return out