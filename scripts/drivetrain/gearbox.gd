class_name Gearbox
extends RefCounted

# Six-speed gearbox, tooth counts from the Honda K45R parts catalogue (E-17 transmission).
# Gear ratio = countershaft teeth / mainshaft teeth, so 1st = 37 / 12 and 6th = 24 / 26.
#
# Constant-mesh dog box: every ratio pair is always in mesh; a dog slider on the mainshaft locks one pair at a
# time. Shifting moves the slider, it does not slide gears. Engagement is a force balance on the shift fork, not
# a rule (docs/engine_physics/22_dog_ring_engagement.md): the fork must unseat the dogs that carry the
# through-torque (their loaded flank wedges them in), then push the slider into the target dogs, whose chamfers
# clash against any speed mismatch while the clutch locks the slider side to the engine. One equation covers up
# and down; the asymmetry is physical: flank geometry (drive back-cut vs near-straight coast) plus the inertial
# loading direction (a downshift must spin the clutch-locked engine UP through the dogs and butts; an upshift
# decelerates it and rides the chamfers once torque is interrupted). A refused request latches a fork-pressure
# attempt that is re-evaluated every physics substep: a torque cut (quickshifter), a clutch pull or a matched-rpm
# blip lets the SAME attempt complete. Nothing is privileged.

const MAIN_TEETH := [12, 17, 20, 22, 24, 26] # mainshaft gears, 1st to 6th
const COUNTER_TEETH := [37, 33, 30, 27, 25, 24] # countershaft gears, 1st to 6th
const TOP_GEAR := 6

var _gear: int = 0 # 0 = neutral
var gear: int:
	get:
		return _gear
	set(value):
		_request_engagement(value)
var gear_ratios: Array = ratios() # set per engine by EngineSim, default K45R

# ---- dog-ring engagement constants (all ESTIMATE; one-line justifications, sensitivity in the doc) ----
# Dog pitch radius on the mainshaft: sportbike mainshafts run ~20-25 mm diameter, dogs sit just outside.
const DOG_RADIUS_M := 0.030
# Steel-on-steel tooth flank, oil-bathed boundary contact; same family as the wet-clutch mu (0.12), a touch lower.
const DOG_MU := 0.10
# Drive-flank back-cut: dog rings are cut 5-10 deg so drive torque wedges the slider IN (resists dropping out).
const DOG_DRIVE_ANGLE_DEG := 8.0
# Coast flank is near-straight (slight back-cut): the geometry asymmetry between drive and coast loading.
const DOG_COAST_ANGLE_DEG := 3.0
# Axial clash damping against a clutch-locked slider side, N per (m/s of tooth speed). Chamfer impacts transfer
# momentum proportional to tooth speed; the absolute scale is an ESTIMATE anchored to observable regimes: idle
# engagement from N must pass (~1.6 m/s -> 127 N), a ~4000 rpm clutchless downshift mismatch must refuse
# (~4.3 m/s -> 343 N > fork). The upshift/QS regime is carried by the inertial-direction factor K in dog_gate,
# not by this scale. One global constant, all bikes; sensitivity in docs/engine_physics/22_dog_ring_engagement.md.
const DOG_CLASH_DAMPING := 80.0
# Axial force one firm lever press delivers at the fork: rider foot ~150-200 N x pedal/fork linkage ~1.5-2.
const SHIFT_FORK_FORCE_N := 300.0
# One lever press holds the fork against the dogs ~0.2-0.5 s; a QS torque cut (50-80 ms) fits inside it.
const SHIFT_ATTEMPT_TIME := 0.5
# Dogs per ring, for the clash tooth-passing frequency (typical 3-6).
const DOG_COUNT := 4

# Test affordance for before/after evidence: false reproduces the legacy unconditional engagement.
var engagement_gate_enabled := true

# Fork-pressure attempt latched by a refused request: {target: int, ttl: float}. Re-evaluated in tick().
var _attempt: Dictionary = {}
# Engagement events for the sound/HUD to drain: {type: "engage"/"clash"/"held"/"refuse", from, to, slip_omega,
# torque_nm, f_req_n, f_avail_n, intensity}. Capped so an undrained queue cannot grow without bound.
var events: Array = []
const MAX_EVENTS := 64

# Weak, so the gearbox never owns the sim (a RefCounted cycle would leak both).
var _sim_ref: WeakRef = null


func attach(sim) -> void:
	_sim_ref = weakref(sim)


# Gearbox ratio for each gear, 1st to 6th, from the K45R tooth counts.
static func ratios() -> Array:
	var out := []
	for i in MAIN_TEETH.size():
		out.append(float(COUNTER_TEETH[i]) / MAIN_TEETH[i])
	return out


# Gearbox ratio for a gear index (0 = neutral), same convention as ratio().
func ratio_at(index: int) -> float:
	return gear_ratios[index - 1] if index > 0 and index <= gear_ratios.size() else 0.0


# Gearbox ratio for the selected gear, 0 in neutral.
func ratio() -> float:
	return ratio_at(gear)


# The pure force balance. has_exit_dogs: a gear is currently engaged (its dogs carry T). has_entry_dogs: the
# target is a gear (neutral has no dogs to clash into). Static and context-free so the native twin can mirror
# it and a parity grid can feed both the same numbers.
#
# Entry-clash asymmetry (first order, derived from inertial loading direction — NOT a QS privilege):
# slip = w_slider - w_target, slider side clutch-locked to the engine.
#  - DOWNSHIFT (slip < 0): the target dogs spin FASTER; insertion must spin the clutch-locked engine UP through
#    the tooth contact. Engine inertia resists that acceleration, so at any large mismatch the teeth butt and
#    the fork cannot force them past: full clash. The way through is a smaller mismatch (blip) or an unlocked
#    clutch — which is exactly why a downshift quickshifter needs a blip.
#  - UPSHIFT (slip > 0): the target dogs spin SLOWER; insertion decelerates the engine side, which the engine is
#    already free to do once drive torque is interrupted. While torque still drives the teeth together the
#    mismatch butts (K -> 1); as T falls to zero the chamfers ride and the slider goes in with a bang scaled by
#    the residual slip (K -> 0). K = T / T_ref, T_ref the torque whose drive-flank wedge alone reaches the fork
#    budget — derived from the same constants, no free parameter. This is why production QS is up-only.
static func dog_gate(torque_nm: float, slip_omega: float, clutch_engage: float,
		has_exit_dogs: bool, has_entry_dogs: bool) -> Dictionary:
	var phi := atan(DOG_MU)
	var alpha := deg_to_rad(DOG_DRIVE_ANGLE_DEG if torque_nm > 0.0 else DOG_COAST_ANGLE_DEG)
	var f_wedge := 0.0
	if has_exit_dogs:
		f_wedge = absf(torque_nm) / DOG_RADIUS_M * tan(alpha + phi)
	var f_clash := 0.0
	if has_entry_dogs:
		var t_ref := SHIFT_FORK_FORCE_N * DOG_RADIUS_M / tan(deg_to_rad(DOG_DRIVE_ANGLE_DEG) + phi)
		var k_dir := 1.0 if slip_omega < 0.0 else clampf(torque_nm / t_ref, 0.0, 1.0)
		f_clash = DOG_CLASH_DAMPING * clampf(clutch_engage, 0.0, 1.0) * absf(slip_omega) * DOG_RADIUS_M * k_dir
	var f_req := f_wedge + f_clash
	return {
		"f_req": f_req,
		"f_wedge": f_wedge,
		"f_clash": f_clash,
		"f_avail": SHIFT_FORK_FORCE_N,
		"engages": f_req <= SHIFT_FORK_FORCE_N,
	}


func _request_engagement(value: int) -> void:
	_gear = _attempt.get("from", _gear) # a new press while the slider is in the gap starts from the old gear
	_attempt.erase("from")
	var ctx := _context()
	if not ctx.get("armed", false):
		# Unbound gearbox, engine not running, DCT or synchromesh car: no live dog physics to gate against.
		_gear = value
		_attempt = {}
		return
	if value == _gear:
		_attempt = {}
		return
	var gate := dog_gate(ctx["torque"], _slip_for(value, ctx), ctx["engage"], _gear != 0, value != 0)
	if gate["engages"]:
		_engage(value, gate, ctx)
	else:
		# The fork presses, the dogs refuse: latch the attempt and report the clash. The rider's lever is still
		# down; tick() keeps pressing until the torque/slip state lets it in or the press times out.
		# A wedged slider has not moved, so it cannot touch the target dogs: "held" (silent), not "clash".
		var contact: bool = gate["f_wedge"] <= gate["f_avail"]
		_attempt = {"target": value, "ttl": SHIFT_ATTEMPT_TIME, "contact": contact}
		_emit("clash" if contact else "held", _gear, value, gate, ctx, _clash_intensity(gate, value, ctx))


# The force balance as it stands RIGHT NOW (no attempt needed): what the fork would have to overcome to move
# the dogs at this instant. Diagnostics and rider feedback observe this — the app never decides from it.
func engagement_state() -> Dictionary:
	var ctx := _context()
	if not ctx.get("armed", false):
		return {"armed": false}
	var target := attempt_target() if not _attempt.is_empty() else _gear
	var slip := _slip_for(target, ctx)
	var gate := dog_gate(ctx["torque"], slip, ctx["engage"], _gear != 0, target != 0)
	return {
		"armed": true, "target": target, "torque_nm": ctx["torque"], "slip_omega": slip,
		"f_req": gate["f_req"], "f_wedge": gate["f_wedge"], "f_clash": gate["f_clash"],
		"f_avail": gate["f_avail"], "engages": gate["engages"],
	}


# Called by EngineSim every physics substep with fresh torque/slip: a latched attempt completes the moment the
# force balance passes (torque cut, clutch pull, blip match) — the quickshifter earns its shift here, not by rule.
func tick(delta: float) -> void:
	if _attempt.is_empty():
		return
	var ctx := _context()
	if not ctx.get("armed", false):
		_gear = _attempt.get("from", _gear)
		_attempt = {}
		return
	var target: int = _attempt["target"]
	var gate := dog_gate(ctx["torque"], _slip_for(target, ctx), ctx["engage"], _gear != 0, target != 0)
	if gate["engages"]:
		_engage(target, gate, ctx)
		return
	if not _attempt["contact"] and gate["f_wedge"] <= gate["f_avail"]:
		# The load came off and the slider travelled into mismatched dogs: they butt now.
		_attempt["contact"] = true
		_emit("clash", _gear, target, gate, ctx, _clash_intensity(gate, target, ctx))
	# Auto-blip downshift: the free slider leaves the old gear and waits in the gap between the two, so the blip can
	# spin the input shaft up to the lower gear. Held in the old gear, the road speed would pin the revs.
	if _gear > target and target > 0 and ctx["sim"].ecu.quickshifter_blip_active() and gate["f_wedge"] <= gate["f_avail"]:
		_attempt["from"] = _gear
		_gear = 0
	_attempt["ttl"] = float(_attempt["ttl"]) - delta
	if float(_attempt["ttl"]) <= 0.0:
		_gear = _attempt.get("from", _gear) # never matched: the lever is released and the old gear taken up again
		_attempt = {}
		_emit("refuse", _gear, target, gate, ctx, _clash_intensity(gate, target, ctx))


func attempt_target() -> int:
	return int(_attempt.get("target", -1))


func drain_events() -> Array:
	var out := events
	events = []
	return out


func _engage(value: int, gate: Dictionary, ctx: Dictionary) -> void:
	var from: int = _attempt.get("from", _gear)
	_gear = value
	_attempt = {}
	# Engagement severity is the slip the dogs take at the moment they go in (0 = clean, 1 = bang).
	var intensity := clampf(absf(_slip_for(value, ctx)) / 300.0, 0.0, 1.0)
	_emit("engage", from, value, gate, ctx, intensity)


func _emit(type: String, from: int, to: int, gate: Dictionary, ctx: Dictionary, intensity: float) -> void:
	events.push_back({
		"type": type,
		"from": from,
		"to": to,
		"slip_omega": _slip_for(to, ctx),
		"torque_nm": ctx.get("torque", 0.0),
		"f_req_n": gate["f_req"],
		"f_wedge_n": gate["f_wedge"],
		"f_clash_n": gate["f_clash"],
		"f_avail_n": gate["f_avail"],
		"intensity": intensity,
	})
	if events.size() > MAX_EVENTS:
		events.pop_front()


func _clash_intensity(gate: Dictionary, target: int, ctx: Dictionary) -> float:
	var over := maxf(0.0, (float(gate["f_req"]) - float(gate["f_avail"])) / float(gate["f_avail"]))
	return clampf(over + absf(_slip_for(target, ctx)) / 300.0, 0.1, 1.0)


# Live gate context from the sim, or {armed:false} when there is no live dog-box state. Motorcycle manual only:
# DCTs shift clutch-to-clutch and cars use synchromesh — neither is a rider-forced dog slider (documented gap).
func _context() -> Dictionary:
	if not engagement_gate_enabled or _sim_ref == null:
		return {"armed": false}
	var sim = _sim_ref.get_ref()
	if sim == null or not sim.running:
		return {"armed": false}
	var spec = sim.last_spec
	if spec == null or spec.vehicle_type != "motorcycle" or spec.transmission_type != "manual":
		return {"armed": false}
	# The dogs are on the mainshaft, behind the primary reduction: they carry clutch torque times that ratio.
	return {"armed": true, "torque": sim.gearbox_load * spec.primary_ratio, "engage": sim.clutch_engage, "sim": sim, "spec": spec}


# Circumferential slip across the target dogs, rad/s at the mainshaft: slider side (input shaft) minus the
# target gear's free-spinning speed. Neutral has no target dogs: zero slip.
func _slip_for(target: int, ctx: Dictionary) -> float:
	if target == 0 or not ctx.get("armed", false):
		return 0.0
	var sim = ctx["sim"]
	var spec = ctx["spec"]
	var omega_target: float = sim.speed / maxf(EngineSim.tire_radius_m(spec), 0.05) * spec.final_drive * ratio_at(target)
	return sim.gearbox_input_omega - omega_target


# Like a real street motorcycle drum: N - 1st - 2nd - 3rd - ... Neutral sits one click BELOW first and there is
# nothing above neutral, so one click down from first finds N, and either click out of N — pedal down or pedal up —
# finds first again. A racing drum has N between first and second; no preset this project ships is a race bike, and
# on a street bike the rider expects a detent under first gear, not a dead stopper. main.gd's _update_shift_request
# puts the rider's own limits on top of this pattern: N only with the clutch pulled or the bike stopped.
func shift_up() -> void:
	gear = mini(1, gear_ratios.size()) if gear == 0 else mini(gear + 1, gear_ratios.size())


func shift_down() -> void:
	gear = mini(1, gear_ratios.size()) if gear == 0 else gear - 1


func label() -> String:
	if _attempt.has("from"):
		return "-" # between gears, mid auto-blip
	return "N" if gear == 0 else str(gear)
