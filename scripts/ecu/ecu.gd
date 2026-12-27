class_name ECU
extends RefCounted

# Engine control unit. It holds the idle speed the way a real bike's ECU does: a PI loop trims the spark advance while
# the throttle is closed. Below the target it advances the spark (more torque), above it retards. Off the idle it lets go.
# Also handles launch control, quickshifter ignition cut, and power mode mapping.

const KP := 0.02 # degrees of advance per rpm below the target
const KI := 0.02 # degrees of advance per rpm of error per second, so a steady error slowly adds advance
const TRIM_MIN := -16.0 # degrees, the most the ECU retards the spark at idle
const TRIM_MAX := 15.0 # degrees, the most the ECU advances the spark at idle
const IDLE_THROTTLE := 0.02 # throttle fraction below which the ECU is in idle control
const ACTIVE_RPM := 300.0 # rpm above which the ECU takes over; just below the firing speed, so a just-fired engine is carried to idle
const RELEASE_RATE := 20.0 # degrees per second the trim fades when the ECU lets go

const KP_AIR := 0.8 # log units of air per unit of relative speed error below the target: the same response for a 700 rpm V6 and a 1500 rpm four
const KI_AIR := 0.6 # default; a bike's own idle_air_ki (EngineSpec) replaces it. log units of air per unit of relative error per second
const AIR_RELEASE_RATE := 2.0 # log units per second the idle valve returns to neutral when the ECU lets go
const START_BOOST_FRAC := 0.5 # below this share of the idle target the start air opens (half: 600 rpm on a 1200 rpm single): a cold engine cannot hold itself yet, and above it the idle loop has the authority
const START_BOOST_LOG := 1.5 # log units of extra air at the start boost, about 4.5 times the engine's own idle air
const AIR_BAND := 0.4 # relative error band the idle loops learn inside: a speed passing through outside it teaches them nothing
const LEARN_WAIT_S := 1.0 # s, ESTIMATE: a speed that stays outside the band this long is not passing through, so the loops learn it away
const AIR_LIMIT := 5.0 # log units either way: the idle valve can open or close a long way
const OVERRUN_CUT := 2.2 # closed throttle above this multiple of the idle target cuts the fuel: above a start overspeed, so the cut cannot fight the idle loop
const OVERRUN_RESUME := 1.25 # fuel returns here, still above the target, so the idle valve can catch it
const RESUME_LEAD_CYCLES := 2.0 # engine cycles between the fuel's return and its push: one to draw the charge in, one to burn it
const CATCH_RPM_FRAC := 0.25 # below this fraction of the target the valve opens wide with start air until the engine catches
# Launch control constants. The hold is a PI loop on the rpm error: the P term trims the throttle against a gust, the I
# term finds the throttle this engine actually needs to sit at the target. Without the integral the loop parks wherever
# its own output balances the engine - holding 8,000 rpm needs about 9% throttle, which is a 9% rpm error at a P gain of
# 10, so every bike held its launch speed ~9% high (measured 8,650 for an 8,000 target, 9,800 for 9,000).
const LAUNCH_HOLD_GAIN := 10.0 # throttle closed per unit of relative rpm error, proportional
const LAUNCH_HOLD_KI := 30.0 # throttle bias per unit of relative rpm error per second: nulls the proportional term's offset
const LAUNCH_BIAS_LIMIT := 1.0 # the bias may ask for the whole throttle either way
const LAUNCH_LOCK := 0.98 # clutch engagement at which the launch has done its job and hands the driveline back
# KLCM is a rev limiter at the launch rpm, not just a throttle trim. A supercharged engine at closed throttle still
# breathes enough (runner reversion pressurises the ITB node) to keep accelerating, so throttle-only cannot hold it:
# measured H2R 13,600 rpm against a 9,000 target with the throttle commanded shut. Above the target the ECU cuts fuel
# (the same fuel-only cut the decel overrun uses) and resumes below it, so the hold is bounded by the cut band.
const LAUNCH_CUT := 1.01 # cut fuel above this multiple of the launch target, unless launch_cut_rpm sets an absolute cut
const LAUNCH_RESUME := 0.99 # fuel returns below this multiple, unless launch_resume_rpm sets an absolute resume
const LAUNCH_LEARN_BAND := 0.06 # only learn the holding throttle near the target, so the climb cannot wind the bias up

var target_rpm := 1200.0
var trim := 0.0 # degrees of spark advance added by the ECU right now
var _integral := 0.0
var _air_log := 0.0 # log of the idle-air multiplier: 0 = the engine's own idle air, positive = more air
var _air_integral := 0.0
var manual_air := -1.0 # diagnostics only: when above 0, the idle air is held at this factor
var cycle_degrees := 720.0 # crank degrees per firing cycle: 720 four-stroke, 360 two-stroke. The idle loop gains scale by this ratio
var _rpm_mean := 0.0 # crank speed averaged over one engine cycle
var _rpm_rate := 0.0 # rpm per second of that average
var _outside_s := 0.0 # s the idle speed has been outside AIR_BAND, counted back down inside it
var _falling_off_cut := false # the fuel is back but the speed is still falling from the overrun
var _overrun := false # closed-throttle fuel cut while the crank is well above idle
# Quickshifter state
var _qs_active := false # true during quickshifter cut
var _qs_timer := 0.0 # remaining cut time
var _speed_limited := false # the speed limiter has closed the throttle and not yet let go
# Quickshifter downshift blip state
var _blip_active := false
var _blip_timer := 0.0
# Launch control state
var _launch_active := false # true when launch control is armed and holding RPM
var _launch_target_rpm := 0.0 # current launch RPM target (ramps up with speed)
var _launch_throttle := 1.0 # throttle the launch holds the rpm with: wide open at the start, then trimmed to the target
var _launch_bias := 0.0 # integral part of that trim: the throttle the engine needs at the target, learned while held
var _launch_gear := 0 # the gear the launch was armed in: a launch is a first-gear manoeuvre
var _launch_cut_hold := 0.0 # s left of the minimum launch fuel cut, so a short cut cannot flicker the fuel back on
# Power mode multipliers
var _power_mode := "F" # "F", "M", "L"
var _power_mode_lambda_mult := 1.0 # lambda target multiplier for current mode
var _power_mode_timing_offset := 0.0 # ignition timing offset for current mode
# Current engine state for QS profile lookup
var _current_rpm: float = 0.0
var _current_gear: int = 0

const POWER_MODE_LAMBDA := {"F": 1.0, "M": 1.02, "L": 1.05} # M/L run slightly leaner for economy
const POWER_MODE_TIMING := {"F": 0.0, "M": -3.0, "L": -6.0} # M/L retard timing for softer delivery

func set_power_mode(mode: String) -> void:
	_power_mode = mode
	_power_mode_lambda_mult = POWER_MODE_LAMBDA.get(mode, 1.0)
	_power_mode_timing_offset = POWER_MODE_TIMING.get(mode, 0.0)

func get_power_mode_lambda_mult() -> float:
	return _power_mode_lambda_mult

func get_power_mode_timing_offset() -> float:
	return _power_mode_timing_offset

func is_quickshifter_active() -> bool:
	return _qs_active

func is_quickshifter_blip_active() -> bool:
	return _blip_active

func is_launch_active() -> bool:
	return _launch_active

func get_launch_target_rpm() -> float:
	return _launch_target_rpm

# Get quickshifter cut time for current RPM and gear (ms -> s)
func _get_qs_cut_time(spec: EngineSpec, gear: int) -> float:
	if spec.quickshifter_cut_profile.is_empty() or gear <= 0 or gear > spec.quickshifter_cut_profile.size():
		return spec.quickshifter_cut_time
	var profile = spec.quickshifter_cut_profile[gear - 1]
	if profile.is_empty():
		return spec.quickshifter_cut_time
	if _current_rpm <= profile[0][0]:
		return profile[0][1] / 1000.0 # below the table: its first cut, not the high-rpm one at its end
	# Linear interpolation between RPM points
	for i in range(profile.size() - 1):
		if _current_rpm >= profile[i][0] and _current_rpm <= profile[i + 1][0]:
			var t = (_current_rpm - profile[i][0]) / (profile[i + 1][0] - profile[i][0])
			return lerp(profile[i][1], profile[i + 1][1], t) / 1000.0
	return profile[-1][1] / 1000.0

# Called once per physics step. Returns throttle override (-1 = no override, 0 = cut, >0 = blip throttle)
func update(dt: float, rpm: float, throttle: float, running: bool, spec: EngineSpec = null, speed_ms: float = 0.0, clutch_pull: float = 0.0, gear: int = 0, clutch_engage: float = 0.0) -> float:
	_current_rpm = rpm
	_current_gear = gear
	# Disabling an aid must cancel any in-flight intervention on this step.
	if spec == null or not spec.quickshifter or not running:
		_qs_active = false
		_qs_timer = 0.0
		_blip_active = false
		_blip_timer = 0.0
	if spec == null or not spec.launch_control or not running:
		_launch_active = false
		_launch_target_rpm = 0.0
		_launch_bias = 0.0
		_launch_cut_hold = 0.0
	
	# Quickshifter upshift cut
	if _qs_active:
		_qs_timer -= dt
		if _qs_timer <= 0.0:
			_qs_active = false
		# the ignition and fuel are cut in the sim; the throttle closes, unless flat shift keeps it cracked
		return spec.flat_shift_throttle if spec != null and spec.quickshifter_flat_shift else 0.0
	
	# Quickshifter downshift blip
	if _blip_active:
		_blip_timer -= dt
		if _blip_timer <= 0.0:
			_blip_active = false
		_overrun = false # the blip has to burn fuel: lift a latched closed-throttle cut
		return maxf(throttle, spec.quickshifter_blip_throttle) # a blip only ever adds throttle
	
	# Speed limiter: closes the throttle at the limit and lets go 2 km/h under it, so the bike holds the limit without chattering
	if spec != null and spec.speed_limit_enabled and running:
		var kmh := speed_ms * 3.6
		if kmh >= spec.speed_limit_kmh:
			_speed_limited = true
		elif kmh < spec.speed_limit_kmh - 2.0:
			_speed_limited = false
		if _speed_limited:
			return 0.0
	else:
		_speed_limited = false

	# Launch control: check if conditions are met to arm/disarm
	if spec != null and spec.launch_control and running:
		var speed_kmh := speed_ms * 3.6
		var launch_armed := throttle >= spec.launch_throttle and clutch_pull > 0.5 and speed_kmh < spec.launch_speed_kmh and rpm < spec.launch_rpm * 1.1
		if launch_armed and not _launch_active:
			_launch_active = true
			_launch_target_rpm = minf(spec.launch_rpm, spec.redline_rpm * 0.95)
			_launch_throttle = 1.0
			_launch_bias = 0.0
			_launch_gear = gear
			_launch_cut_hold = 0.0
			# Hand idle authority to launch cleanly. The latched decel cut and the idle-learned spark
			# retard / air belong to closed-throttle idle, not a fueled WOT hold. Carrying them in cuts
			# the fuel for the whole hold (measured: H2R held 2,990 rpm against a 9,000 target, burn 0 J).
			_overrun = false
			_integral = 0.0
			trim = 0.0
			_air_integral = 0.0
			_air_log = 0.0
		elif _launch_active and (clutch_engage >= LAUNCH_LOCK or gear != _launch_gear or throttle < spec.launch_throttle * 0.5):
			# A launch ends when the clutch is home or the rider shifts, not at a speed. Ending it while the clutch is
			# still slipping dumps the engine onto the wheel: the H2R's first gear at 9,000 rpm is about 115 km/h, so
			# cutting the launch at its 40 km/h window dragged the engine from 8,600 to 4,100 rpm in a quarter second.
			# The speed is only the arming gate now (speed_kmh < launch_speed_kmh above), which is what it names.
			_launch_active = false
			_launch_bias = 0.0
			_launch_cut_hold = 0.0
		if _launch_active:
			# The target stays at launch_rpm for the whole launch. It is not ramped with speed: on these bikes the
			# hand-over speed in first gear is already below launch_rpm (30 km/h in the ZX-25R's first is 7,540 rpm), so a
			# target climbing above the gearing only keeps the clutch slipping past the point the road could take over.
			# The panel is live, though: retuning launch_rpm while the launch is held moves the hold at once.
			_launch_target_rpm = minf(spec.launch_rpm, spec.redline_rpm * 0.95)
			var err := (rpm - _launch_target_rpm) / maxf(_launch_target_rpm, 1.0)
			# Anti-windup: learn the holding throttle only near the target. Integrating through the climb saturates the
			# bias at +1 (wide open), which is the opposite of the small throttle the hold needs, and unwinding it takes
			# seconds the hold does not have.
			if absf(err) < LAUNCH_LEARN_BAND:
				_launch_bias = clampf(_launch_bias - LAUNCH_HOLD_KI * err * dt, -LAUNCH_BIAS_LIMIT, LAUNCH_BIAS_LIMIT)
			# the throttle opens while the engine is under the target and closes above it
			_launch_throttle = clampf(1.0 - LAUNCH_HOLD_GAIN * err + _launch_bias, 0.0, 1.0)
			# Over-target fuel cut: the limiter authority that bounds the hold on an engine that breathes at closed
			# throttle. Throttle trim alone cannot stop it (see LAUNCH_CUT). A positive launch_cut_rpm / launch_resume_rpm
			# replaces the 1% band with the rider's own RPMs.
			var cut_rpm := spec.launch_cut_rpm if spec.launch_cut_rpm > 0.0 else _launch_target_rpm * LAUNCH_CUT
			var resume_rpm := spec.launch_resume_rpm if spec.launch_resume_rpm > 0.0 else _launch_target_rpm * LAUNCH_RESUME
			if rpm > cut_rpm:
				if not _overrun:
					_launch_cut_hold = maxf(spec.launch_cut_time, 0.0)
				_overrun = true
			elif rpm < resume_rpm and _launch_cut_hold <= 0.0:
				_overrun = false
			if _launch_cut_hold > 0.0:
				_launch_cut_hold = maxf(_launch_cut_hold - dt, 0.0)
			return _launch_throttle
	
	var cycle_s := cycle_degrees / 6.0 / maxf(rpm, ACTIVE_RPM)
	_rpm_rate = (rpm - _rpm_mean) / maxf(cycle_s, dt)
	_rpm_mean += _rpm_rate * dt
	# the ECU stays out of the way while the engine is starting and climbing, and only holds the idle once it is running
	if not running or throttle > IDLE_THROTTLE or rpm < ACTIVE_RPM:
		_overrun = false
		_outside_s = 0.0
		if throttle > IDLE_THROTTLE:
			_integral = 0.0 # the idle trim only belongs at a closed throttle: with it left on, a big engine stalls as the throttle opens
		else:
			_integral = move_toward(_integral, 0.0, RELEASE_RATE * dt)
		# A stalled engine or an open throttle releases the idle valve to neutral, because the engine is no longer being
		# idled. An engine that is still turning below the active rpm (cranking up to catch) keeps the air the idle loop
		# learned: releasing it there starves the last bit of a start and the engine dies instead of catching.
		if not running or throttle > IDLE_THROTTLE:
			_air_integral = move_toward(_air_integral, 0.0, AIR_RELEASE_RATE * dt)
		_air_log = _air_integral
		trim = _integral
		return -1.0
	
	# A shut throttle still burns enough to hold a larger engine several thousand rpm up. Cut the fuel until it
	# is near idle. The rpm error while cutting is huge, so the valve and the spark stay at a normal idle
	# instead of slamming shut, and the engine can catch when the fuel returns.
	# decel_cut is a per-bike setting; a bike whose ECU does not cut on decel keeps injecting and firing on overrun
	var cut_on_overrun := spec == null or spec.decel_cut
	if cut_on_overrun and rpm > target_rpm * OVERRUN_CUT:
		_overrun = true
	# The fuel returns early enough to burn before the speed is gone: a light crank off a blip can lose 1,000 rpm in two cycles, while a
	# bike slowing in gear loses almost nothing and keeps its cut down to OVERRUN_RESUME.
	elif rpm < target_rpm * OVERRUN_RESUME + maxf(-_rpm_rate, 0.0) * cycle_s * RESUME_LEAD_CYCLES or not cut_on_overrun:
		_overrun = false
	if _overrun:
		# The fuel is cut, so the idle loops hold what they have learned. The proportional term would slam the valve shut
		# against the huge overrun error; keep the valve where the idle loop left it so the engine can catch when the fuel
		# returns instead of hunting between the cut and the catch.
		_falling_off_cut = true
		_air_log = _air_integral
		trim = _integral
		return -1.0
	
	# Launch control overrides idle target when active
	var effective_target := target_rpm
	if _launch_active:
		effective_target = _launch_target_rpm
	
	var error := effective_target - rpm
	# A two-stroke fires every 360 deg instead of 720, so the same spark advance and idle air produce about twice the
	# torque per revolution. Scale the idle loop's gains by the firing-interval ratio so the loop responds the same way
	# on a 700 rpm V6, a 1500 rpm four, and a two-stroke, instead of oscillating on the faster-firing engine.
	var gain := clampf(cycle_degrees, 1.0, 720.0) / 720.0
	# Coming down off a blip the speed is still above the target but already bound to fall through it before a new charge can push.
	# Shutting the valve and retarding the spark there puts out a charge the closed throttle has already half filled with burnt gas,
	# so the loops hold what they have learned until the fall is caught. The valve opens for the speed the crank is about to reach:
	# air that arrives with the undershoot is too late for a light crank. Honda US4700674A raises bypass air with the rate of fall.
	_falling_off_cut = _falling_off_cut and error < 0.0
	var ahead := rpm + minf(_rpm_rate, 0.0) * cycle_s * RESUME_LEAD_CYCLES
	if _falling_off_cut and ahead < effective_target:
		_air_log = clampf(KP_AIR * gain * (effective_target - ahead) / maxf(effective_target, 1.0) + _air_integral, -AIR_LIMIT, AIR_LIMIT)
		trim = _integral
		return -1.0
	# the idle-air valve: below the target it opens, above it closes. The error is relative to the target, so the loop gains
	# the same response at a 700 rpm V6 idle and a 1500 rpm four.
	var error_frac := error / maxf(effective_target, 1.0)
	var ki_air := KI_AIR if spec == null else spec.idle_air_ki
	# Learning from the second the revs hang after a small blip winds the valve shut and the spark fully back, and the engine dies as it
	# reaches idle. The proportional terms catch it; the loops keep what they learned at idle. Two-strokes are left out: they never stalled this way, and waiting only slows their settling.
	var outside := cycle_degrees > 360.0 and absf(error_frac) > AIR_BAND
	_outside_s = clampf(_outside_s + (dt if outside else -dt), 0.0, LEARN_WAIT_S)
	var learn_dt := dt if not outside or _outside_s >= LEARN_WAIT_S else 0.0
	_air_integral = clampf(_air_integral + ki_air * gain * error_frac * learn_dt, -AIR_LIMIT, AIR_LIMIT)
	_air_log = clampf(KP_AIR * gain * error_frac + _air_integral, -AIR_LIMIT, AIR_LIMIT)
	# start boost: a just-fired engine is well below the idle speed, so the valve opens wide at once, as an ECU's start air does.
	# It is held to a crank speed the engine cannot sustain on its own: above that the idle loop must do the work, or the boost
	# and the idle loop fight and the speed hunts between them.
	if rpm < effective_target * START_BOOST_FRAC:
		_air_log = maxf(_air_log, START_BOOST_LOG)
	# catch: an engine that has fallen well under the target is about to stop firing altogether, and in that state the idle
	# loop is measuring a speed it can no longer control. Open the valve all the way until the charge lights again.
	if rpm < effective_target * CATCH_RPM_FRAC:
		_air_log = AIR_LIMIT
	_integral = clampf(_integral + KI * gain * error * learn_dt, TRIM_MIN, TRIM_MAX) # clamped so it cannot wind up
	trim = clampf(KP * gain * error + _integral, TRIM_MIN, TRIM_MAX)
	# Add power mode timing offset
	trim += _power_mode_timing_offset
	return -1.0

# The idle-air multiplier the valve is set to right now.
func air_factor() -> float:
	return manual_air if manual_air > 0.0 else exp(_air_log)

# True while a closed throttle is cutting the fuel because the crank is well above idle.
func overrun() -> bool:
	return _overrun

# Quickshifter upshift: call when rider requests upshift with quickshifter enabled
# Returns true if cut was initiated
func trigger_quickshifter(spec: EngineSpec) -> bool:
	if not spec.quickshifter:
		return false
	_qs_active = true
	# every cylinder has to miss once for the drive torque to come off, so the cut never ends inside one engine cycle
	_qs_timer = maxf(_get_qs_cut_time(spec, _current_gear), cycle_degrees / 6.0 / maxf(_current_rpm, ACTIVE_RPM))
	return true

# The gear-engagement sensor: a running cut is not ended while the dogs still refuse the new gear (KTM Quickshifter+ restores
# injection on a second sensor, ktm.com/tech-guide/quickshifter). The lever press running out ends the attempt, and so the cut.
func hold_quickshifter_cut(dt: float) -> void:
	if _qs_active:
		_qs_timer = maxf(_qs_timer, 2.0 * dt)

# Quickshifter downshift: call when rider requests downshift with quickshifter enabled
# Returns true if blip was initiated
func trigger_quickshifter_downshift(spec: EngineSpec) -> bool:
	if not spec.quickshifter:
		return false
	_blip_active = true
	_blip_timer = spec.quickshifter_blip_time
	return true

# Check if quickshifter upshift cut is active (for EngineSim to cut spark+fuel)
func quickshifter_cut_active() -> bool:
	return _qs_active

# Check if quickshifter downshift blip is active
func quickshifter_blip_active() -> bool:
	return _blip_active
