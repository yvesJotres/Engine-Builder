extends RefCounted

# Valvetrain data and rules for EngineModel: the per-preset hardware table, the SOHC and OHV dimensions, the architecture gates
# (finger, desmodromic, SOHC, OHV), the cam sizes and lever offsets they give, and the pure cam and valve helpers. Moved out of
# engine_model.gd unchanged (a pure move: same code, same results). Every rule takes the model as `m` and the state stays on the
# model (_spec, _sohc_hw, _preset_id, _rotation_direction), so nothing outside this file changes how it reaches them. Preloaded,
# not class_name, like the other model helpers, so an OTA patch can add it without touching the global class list.

const CamProfile = preload("res://scripts/model/engine/cam_profile.gd")

const CAM_BASE := 0.12 # scene units, cam base circle radius, 12 mm, estimate
const BUCKET_PITCH := 0.212 # ESTIMATE: room for the widest contact footprint of the small-valve presets, 20.5 mm
const LOBE_WIDTH := 0.08 # scene units, estimate
# SOHC (cam_layout "sohc"): one camshaft per bank on the bank centreline, a finger follower per valve pivoting OUTBOARD of the
# valve, so the lever is [pivot | valve | cam]. ESTIMATE: no source gives these dimensions; the pivot-to-valve length reuses the
# illustrative finger length, and the cam-to-pivot length follows from putting the cam on the centreline. Timing and lift are untouched.
const SOHC_PIVOT_VALVE := 0.24 # scene units, pivot to valve tip (CamProfile.FINGER_LENGTH)
# OHV (cam_layout "ohv"): a camshaft per valve group low in the block beside the barrel, a flat lifter on each lobe, a pushrod up the
# side of the barrel and a rocker over each valve. ESTIMATE: no source gives these dimensions or the rocker ratio. The lobe lift is
# the valve lift divided by the rocker ratio; the valve itself still follows the preset's lift, so timing and lift are untouched.
const OHV_RATIO := 1.5 # rocker ratio, valve arm / pushrod arm
const SIDE_CAM_BASE := 0.07 # ESTIMATE: four single-lobe cams share the space above the crank
const OHV_CAM_DROP := 0.40 # cam axis height as a fraction of the deck height
const OHV_CAM_SIDE := 0.42 # scene units, the lifter and pushrod line stands this far outside the bore wall

# Valvetrain accuracy hardware per preset (kanban t_14391e12), from
# research_notes/valvetrain_geometry_brief.md (t_45c3de4e) and
# research_notes/v4_desmo_rrr_geometry_note.md (t_2745327e). Labels are honest:
# the RR-R lever arms and every V4 desmo dimension are CONFIRMED UNOBTAINABLE from
# free sources, so they stay ESTIMATE; only the desmo ARCHITECTURE (finger opener +
# L-lever closer on the SAME camshaft, hairpin assist, no coil spring), the V4
# 12/13.5 deg per-side angles and the RR-R 9 deg intake angle are sourced.
# Preset lift/timing VALUES are unchanged (held for Yves's ruling).
# Engines not listed keep the illustrative class defaults CAM_BASE / LOBE_WIDTH.
const VALVETRAIN_HARDWARE := {
	"honda_cbr1000rrr_sp": {
		"archetype": "finger",
		"cam_base": 0.16, # ESTIMATE, brief 2.2 (15-17 mm mid): CAM_BASE 0.12 rejected
		"lobe_width": 0.12, # ESTIMATE, brief 2.2 (10-14 mm mid)
		"pivot_cam": 0.20, # ESTIMATE a, brief 2.2; t_2745327e could not upgrade it
		"pivot_valve": 0.34, # ESTIMATE b, same status; ratio 1.70 COMPUTED
		"dual_springs": true, # OEM parts catalogue: outer+inner 14751/2 + 14761/2-MKR-D11
		"intake_angle_deg": 9.0, # OEM, per-side from the cylinder axis (brief 2.1)
		"exhaust_angle_deg": 10.5, # ESTIMATE 10-11 (brief 2.2): only IN side announced
	},
	"ducati_panigale_v4": {
		"archetype": "desmo",
		"cam_base": 0.16, # ESTIMATE; opener ratio ~1 (note 1.2) so lobe lift ~ valve lift
		"lobe_width": 0.10, # ESTIMATE narrow: two lobes per valve on one shaft (brief 5)
		"pivot_cam": 0.20, # ESTIMATE: "almost directly above the valve stem" [C1]
		"pivot_valve": 0.22, # b/a = 1.1, upper end of the sourced qualitative range
		"closer_base": 0.26, # ESTIMATE: "large-diameter closing cam lobes" [14]
		"closer_pad_lat": 0.24, # ESTIMATE (R4 re-estimate, t_77ec4bec): pad contact 24 mm outboard of the cam
		# axis on the SAME 0.26 base circle (pad depth 10 mm below the axis instead of 16.6 - further around
		# the lobe's outboard flank, nothing grows: the drawn closing locus keeps its 26 mm max radius).
		# Why it had to move: the closing lever is a class-1 lever, so its pad arm is (pad line - pivot).
		# Buying REACH needs the pivot outboard (see closer_pivot), which eats that arm - and with the arm
		# eaten, the drawn closing lobe stops thinning at full lift, i.e. it fails [14][A5] and the permanent
		# accuracy assertion on it (r4_class1_grid2.gd: every pivot that clears reach >= 13.6 mm leaves the
		# locus range at 3.4-4.3 mm against a 5.246 mm floor). r4_padline_grid.gd prices the pad line back
		# to 24 mm: locus 9.81 mm, reach 14.35 mm, annulus margins +1.23/+0.34 mm, all four loads green.
		"closer_hook": 0.045, # ESTIMATE: bearing point 4.5 mm outboard of the stem axis, under the collar [C1][C2]
		"closer_pivot": 0.200, # ESTIMATE (R4 re-estimate, t_77ec4bec): lever pin between the fork line
		# (4.5) and the pad line (26 = cam-axis offset 2 + closer_pad_lat 24), pad side. The rigid class-1
		# arc can only track lift up to arm - pin_r with arm = sqrt((pivot - hook)^2 + pin_r^2): at 18 mm
		# that law SATURATES at 12.35 mm, short of the sourced 12.4 mm intake peak, and its lateral swing
		# reaches 11.15 mm off the stem axis. 20 mm gives arm 15.546 -> track_max 14.35 mm of lift AND
		# shortens the swing to 9.75 mm IN / 8.54 mm EX - both halves of the same re-estimate.
		"closer_roller": 0.012, # ESTIMATE: hardened pin in the fork, its top tangent to the collar underside
		"closer_collar_ratio": 0.95, # ESTIMATE (R4 re-estimate): the closing collar is sized just under THAT
		# PORT'S retainer disc - Ø ~23 mm intake, Ø ~17.8 mm exhaust on this preset - replacing the flat Ø16
		# estimate, which was fitted when the preset still carried the placeholder 6.0/5.0 mm lift and cannot
		# keep the bearing pin under its rim at the sourced 12.4/10.8 mm. Per-port sizing is not decoration:
		# the exhaust row's retainer is only Ø18.7 mm, so no single absolute collar is both big enough for the
		# 12.4 mm intake swing and still the smaller fitting the accuracy test requires. r4_collar_reestimate_probe.gd.
		"closer_collar_h": 0.020, # ESTIMATE: 2 mm collar - the shoulder the fork pulls under [C1][C2]
		"closer_arm_drop": 0.032, # ESTIMATE layout (R4 re-sweep, t_77ec4bec): the fork ARM is terminated
		# 3.2 mm below the bearing-pin CENTRE, so its 1.1 mm body never reaches the collar rim band.
		# Re-swept because OPTION A widened the collar, and a wider rim band is a wider arm target:
		# r4_collar_reestimate_probe.gd section D, all 16 valves 0-720 deg, exact arm-axis SDF -
		# drop 1.6 mm -0.8844 (the old value now interpenetrates), 2.4 -0.2982, 2.8 -0.0027,
		# 3.2 +0.2929 mm clearance with zero inside samples - the first value with real margin.
		# Pure layout: the pin, its tracking law and therefore the R2 bearing tangency cannot move.
		"intake_angle_deg": 12.0, # MEASURED [14]: 25.5 deg included = 12 + 13.5
		"exhaust_angle_deg": 13.5, # MEASURED [14]
	},
	"yamaha_yzf_r1m": {
		"archetype": "finger", # Yamaha: "compact rocker-arm valve actuation" (docs/valvetrain_references.md)
		"cam_base": 0.16, "lobe_width": 0.12, "pivot_cam": 0.20, "pivot_valve": 0.34, # ESTIMATE: the RR-R's class figures, no R1 source
	},
	"honda_cbr250rr": {"bucket_radius": 0.10}, # Ø ~20 mm ESTIMATE (brief 5, MC22 analogy)
	"honda_cbr250rr_2020": {"bucket_radius": 0.10},
	"honda_cbr250rr_sp_qs": {"bucket_radius": 0.10},
}


# The architecture gate: sourced per preset (VALVETRAIN_HARDWARE). RR-R and the V4's
# opener are finger followers; the V4 additionally gets its closing levers in the bake.
static func finger_followers(m: Node3D) -> bool:
	return archetype(m) in ["finger", "desmo"]


static func desmodromic(m: Node3D) -> bool:
	return archetype(m) == "desmo"


static func sohc(m: Node3D) -> bool:
	return m._spec != null and m._spec.cam_layout == "sohc"


static func ohv(m: Node3D) -> bool:
	return m._spec != null and m._spec.cam_layout == "ohv"


# Every pushrod on the rider's right and the rockers across the head, as on a Sportster. It needs one cylinder per bank;
# any other pushrod engine keeps the older fore-and-aft arrangement.
static func side_pushrods(m: Node3D) -> bool:
	return ohv(m) and (m._spec.cylinders == 1 or (m._spec.cylinders == 2 and m._spec.layout == "V"))


# How many valves the drawing shows. A side pushrod head has room for one of each.
static func drawn_valves(m: Node3D) -> int:
	return 2 if side_pushrods(m) else maxi(2, m._spec.valves_per_cylinder)


# The drawn head diameter, scene units. One valve standing for a port's pair has the pair's total area.
static func valve_head(m: Node3D, intake: bool) -> float:
	var one: float = (m._spec.intake_valve_mm if intake else m._spec.exhaust_valve_mm) * Units.MM_TO_SCENE
	return one * sqrt(maxi(2, m._spec.valves_per_cylinder) * 0.5) if side_pushrods(m) else one


# The lobe envelope for a flat lifter in the block: the preset's valve lift divided by the rocker ratio.
static func ohv_profile(m: Node3D, intake: bool, base: float, direction: float) -> Dictionary:
	var lifts := PackedFloat64Array()
	for i in CamProfile.SAMPLES:
		lifts.append(Cylinder.valve_lift(m._spec, intake, 720.0 * i / CamProfile.SAMPLES) * Units.M_TO_SCENE / OHV_RATIO)
	return CamProfile.synthesize(lifts, base, direction, 0.0)


# The hardware table that applies to THIS build. The per-preset table (sourced dimensions for a DOHC engine) applies only to the
# layout it was sourced for: a preset switched to SOHC must not inherit another layout's dimensions, so it gets the SOHC table
# (or the class defaults for any other layout) instead.
static func hw(m: Node3D) -> Dictionary:
	if sohc(m):
		return m._sohc_hw
	if m._spec != null and m._spec.cam_layout != "dohc":
		return {}
	return VALVETRAIN_HARDWARE.get(m._preset_id, {})


static func archetype(m: Node3D) -> String:
	return String(hw(m).get("archetype", "bucket"))


static func cam_base(m: Node3D) -> float:
	return SIDE_CAM_BASE if side_pushrods(m) else float(hw(m).get("cam_base", CAM_BASE))


static func lobe_width(m: Node3D) -> float:
	return 0.07 if side_pushrods(m) else float(hw(m).get("lobe_width", LOBE_WIDTH))


static func lever_finger(m: Node3D) -> bool:
	var h: Dictionary = hw(m)
	return h.has("pivot_cam") and h.has("pivot_valve")


static func cam_lateral(m: Node3D) -> float:
	# the lever law's cam-axis offset from the valve axis, b - a, scene units. Signed: positive puts the cam outboard of the
	# valve ([valve | cam | pivot], the RR-R and V4 fingers), negative puts it inboard ([pivot | valve | cam], the SOHC rocker).
	if not lever_finger(m):
		return 0.0
	var h: Dictionary = hw(m)
	return float(h.pivot_valve) - float(h.pivot_cam)


static func valve_offsets(count: int, d: float) -> Array:
	# Valves of one port, spaced along the shaft: 1.2 heads apart, or far enough for two buckets where the heads are small.
	var out: Array = []
	for j in count:
		out.append((j - (count - 1) * 0.5) * maxf(d * 1.2, BUCKET_PITCH))
	return out


static func support(pts: PackedVector2Array, n: Vector2, hint: Array) -> Array:
	# Support of the convex polygon along unit n, walked from the previous hit: the sample normals
	# advance steadily, so the pointer amortises to a full turn of steps over the whole cycle.
	# The vertices are float32: steps smaller than the dot noise must not stop the walk mid-slope.
	var m := pts.size()
	var idx: int = hint[0]
	var best := pts[idx].dot(n)
	var eps := 1e-10
	for guard in 2 * m:
		var nxt := pts[(idx + 1) % m].dot(n)
		var prv := pts[(idx - 1 + m) % m].dot(n)
		if nxt >= best - eps and nxt >= prv:
			idx = (idx + 1) % m
			best = nxt
			continue
		if prv > best + eps:
			idx = (idx - 1 + m) % m
			best = prv
			continue
		break
	hint[0] = idx
	return [best, pts[idx]]


static func ride_at(arr: PackedFloat64Array, phi: float) -> float:
	# Sampled once per crank degree; linear between samples.
	var n := arr.size() - 1
	var i0 := int(phi) % n
	var frac: float = phi - floor(phi)
	return arr[i0] + (arr[(i0 + 1) % n] - arr[i0]) * frac


static func radial(p: Vector3, cam: Node3D) -> Vector3:
	# p measured from the cam axis LINE (the shaft's x is the lobe plane, not a distance)
	var to := p - cam.position
	# Both the pad and cam.position are in the bank's local coordinates.
	var axis := cam.basis.x.normalized()
	return to - axis * to.dot(axis)


# Flat translating follower; callers needing finite-face validation use the cached build result.
static func lobe_outline(intake: bool, spec: EngineSpec, direction := -1.0) -> PackedVector2Array:
	return CamProfile.from_spec(spec, intake, CAM_BASE, direction).polygon
