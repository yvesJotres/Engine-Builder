class_name MechanicalLayer
extends SoundLayer

# Bottom-end sound: the reciprocating inertia force shaking the block, its structure resonance, the primary gear mesh whine, and
# a 2nd order torsional harmonic. The shaking is deterministic: each cylinder's piston and rod small end accelerate along the
# bore with F = m r w^2 (cos t + (r/l) cos 2t) (docs/engine_physics/04), t being that cylinder's own crank angle, so the sum
# carries the engine's real balance (an inline-4 cancels the 1st order and keeps the 2nd) and grows with rpm squared. It does
# not depend on load or on the fuel, so it is still there on a closed-throttle overrun. The whine is a tone at the gear mesh
# frequency, crank rpm / 60 times the tooth count.

const FORCE_REF_N := 5300.0 # one cylinder's 1st-order inertia force at 12,000 rpm on the ZX-25R (0.21 kg, 15.9 mm crank radius); sets the level
const RUMBLE_GAIN := 0.0182 # radiated level per reference force on the direct (mass-controlled) path. Estimate: this and the next are scaled so the ZX-25R's mean level over 4,000-16,000 rpm equals the old noise rumble's, an anchor to the old estimate, not a measured transfer
const RUMBLE_RESONANCE_GAIN := 0.034 # block structure mode response per reference force
const RUMBLE_RESONANCE_HZ := 400.0 # fixed bearing/structure mode, not a frequency that sweeps with rpm
const RESONANCE_BW_HZ := 80.0 # width of the bearing resonance band
const WHINE_GAIN := 0.005 # whine amplitude before the load factor
const WHINE_IDLE_FLOOR := 0.05 # share of the full whine left with no load (was 0.2); an estimate, see render()
const CRANK_GEAR_TEETH := 23.0 # default crank pinion teeth; configure() reads the per-engine value
const WHINE_MAX_HZ := 18000.0 # above this the mesh tone is halved until it is under, to keep clear of Nyquist
const SMOOTH_S := 0.02 # glide time for whine frequency and amplitude, so rpm and load steps do not click
const HARMONIC_2ND_GAIN := 0.08 # 2nd order torsional harmonic, relative to the whine

# Spec defaults until configure() reads the engine
var _recip_kg := 0.21 # piston plus the small-end share of the rod, kg
var _crank_r := 0.0289 # crank radius, m
var _lambda := 0.3125 # crank radius over rod length
var _crank := 0.0 # crank angle, rad, carried between blocks so the shake never jumps at a block edge
var _force_amp := 0.0 # smoothed m r w^2 over FORCE_REF_N, glided like the whine so rpm steps do not click
var _rumble_res := 0.0 # resonator state: last output
var _rumble_res2 := 0.0 # resonator state: output before that
var _phase := 0.0 # whine phase in cycles, carried between blocks
var _freq := 0.0 # smoothed whine frequency, Hz
var _amp := 0.0 # smoothed whine amplitude
var _teeth := CRANK_GEAR_TEETH # crank pinion teeth, from the engine spec when available


func _init() -> void:
	reset()


func configure(spec: EngineSpec) -> void:
	_teeth = maxf(spec.primary_crank_teeth, 1.0)
	_recip_kg = spec.reciprocating_kg()
	_crank_r = spec.stroke_mm * 0.0005
	_lambda = 1.0 / maxf(spec.rod_over_crank_radius(), 1.0)
	reset()


# Clears every state, for an engine restart. Nothing here is random, so a render is the same every time.
func reset() -> void:
	_force_amp = 0.0
	_crank = 0.0
	_rumble_res = 0.0
	_rumble_res2 = 0.0
	_phase = 0.0
	_freq = 0.0
	_amp = 0.0


func render(frames: int, c: SoundContext) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(frames)
	if not c.running or c.rpm < 1.0:
		return out # silent; the state is kept so the next block carries on cleanly

	# Net inertia force along the bores. Cylinder i sits at the running crank angle plus its offset from cylinder 0, so the sum
	# is Re(S1 e^{j crank}) + (r/l) Re(S2 e^{j 2 crank}) with S1 and S2 the phasor sums of the offsets and doubled offsets. Only
	# the offsets come from the sim: the cancellation needs them, and a running angle keeps the shake continuous across blocks.
	# shortcut: the sum is scalar along one axis, so a V bank angle is not resolved, upgrade when a V engine's shake matters
	var s1 := Vector2.ZERO
	var s2 := Vector2.ZERO
	var first := c.cylinder_phase_deg[0] if c.cylinder_phase_deg.size() > 0 else 0.0
	for deg in c.cylinder_phase_deg:
		var t := deg_to_rad(deg - first)
		s1 += Vector2(cos(t), sin(t))
		s2 += Vector2(cos(2.0 * t), sin(2.0 * t))
	var omega := c.rpm * TAU / 60.0
	var dpsi := omega / SoundLayer.RATE
	var target_force := _recip_kg * _crank_r * omega * omega / FORCE_REF_N

	# Two-pole resonator at a fixed block structure mode. The engine orders sweep past it with rpm; the mode itself does not.
	var f_res := minf(RUMBLE_RESONANCE_HZ, SoundLayer.RATE * 0.45)
	var r := exp(-PI * RESONANCE_BW_HZ / SoundLayer.RATE)
	var res_c := 2.0 * r * cos(TAU * f_res / SoundLayer.RATE)
	var res_gain := RUMBLE_RESONANCE_GAIN * (1.0 - r)

	# The mesh tone is the crank gear's tooth-passing rate: crank rpm / 60 times the crank gear's teeth. The primary ratio is
	# already in the basket's speed, so it is not applied again. 23 teeth is an estimate for a crank pinion, not a measured value.
	var target_f := c.rpm / 60.0 * _teeth
	while target_f > WHINE_MAX_HZ:
		target_f *= 0.5
	# Gear whine is transmission error under tooth load, so it follows the torque through the mesh. At idle the primary only
	# spins the clutch basket against oil drag, a few percent of full torque, so what is left is a small floor (an estimate:
	# a recording of a Ninja 300 idle shows no steady mesh tone, where the old 0.2 floor put it 16 dB over its neighbours).
	var engine_load := clampf(c.engine_load, 0.0, 1.0)
	var load_factor := WHINE_IDLE_FLOOR + (1.0 - WHINE_IDLE_FLOOR) * engine_load * engine_load
	var target_amp := WHINE_GAIN * load_factor * c.gear_whine

	# Per-sample glide toward the targets; a one-pole with the 20 ms time constant.
	var k := 1.0 - exp(-1.0 / (SoundLayer.RATE * SMOOTH_S))
	for i in frames:
		_force_amp += (target_force - _force_amp) * k
		_crank = fmod(_crank + dpsi, TAU)
		var psi := _crank
		var c1 := cos(psi)
		var sn1 := sin(psi)
		var c2 := 2.0 * c1 * c1 - 1.0
		var sn2 := 2.0 * sn1 * c1
		var x := _force_amp * ((s1.x * c1 - s1.y * sn1) + _lambda * (s2.x * c2 - s2.y * sn2))
		var res := x * (1.0 - r) + res_c * _rumble_res - r * r * _rumble_res2
		_rumble_res2 = _rumble_res
		_rumble_res = res
		_freq += (target_f - _freq) * k
		_amp += (target_amp - _amp) * k
		_phase = fmod(_phase + _freq / SoundLayer.RATE, 1.0)
		# a gear mesh is periodic forcing at its tooth-passing rate (the transmission error repeats every tooth), so its sound
		# is that tone and its harmonics, here the 2nd from torsional twist. A noise burst on every tooth is not part of it.
		var tone := sin(TAU * _phase) + HARMONIC_2ND_GAIN * sin(TAU * 2.0 * _phase)
		out[i] = float(x * RUMBLE_GAIN + res * res_gain + tone * _amp)
	return out
