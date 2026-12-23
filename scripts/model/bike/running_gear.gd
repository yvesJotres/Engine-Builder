class_name BikeRunningGear
extends RefCounted

# Visual fitment only. OEM data and estimated dimensions are recorded in
# docs/custom_3d_parts.md. A new preset can combine the same fork and brake modules.
enum Fork { CONVENTIONAL, INVERTED }
enum Caliper { GENERIC, RADIAL_FOUR_PISTON, SLIDING_ONE_PISTON, SLIDING_TWO_PISTON }
enum Rotor { GENERIC, FIXED, SEMI_FLOATING }

class Brake:
	var radius: float
	var rotor := Rotor.GENERIC
	var thickness := 0.050
	var bolts := 6
	var petals := 0
	var bobbins := 0
	var caliper := Caliper.GENERIC
	var angle_deg := 150.0

	func _init(radius_at_edge: float) -> void:
		radius = radius_at_edge

	func carrier_offset() -> float:
		return 0.0 if rotor == Rotor.FIXED else 0.025

	func carrier_thickness() -> float:
		return thickness if rotor == Rotor.FIXED else 0.055

var fork := Fork.CONVENTIONAL
var fork_stanchion_radius := 0.185 # 37 mm across, an estimate where the preset gives no tube size
var fork_travel := 1.20 # estimate where the preset gives none
var fork_trail := 0.0 # 0: not known
var rake_deg := 25.0 # estimate where the preset gives none
var single_front_disc := false
var front := Brake.new(1.65)
var rear := Brake.new(1.10)
var front_rim_fit := Vector2.ZERO # Tyre section mm, rim width in scene units.
var rear_rim_fit := Vector2.ZERO
var split_spokes := false
var front_axle_radius := 0.125
var rear_axle_radius := 0.14
var box_section_swingarm := false
var braced_swingarm := false
var chain_slider_on_drive_side := false
var integral_front_reservoir := false
var rear_suspension := "link" # "link", "frame_rocker", "horizontal_back_link" or "twin_shock": see RearSuspension
var frame_style := "standard" # "standard" is the plain rails in BikeChassis; the rest are in frames.gd
var frame_color := Color.TRANSPARENT # transparent: the frame type's own
var pivot_plate_setback := 0.0 # the frame plates pass this far behind the pivot, above it, to clear an airbox
var spring_color := Color(0.14, 0.14, 0.16)


static func from_spec(spec: EngineSpec) -> BikeRunningGear:
	var parts := BikeRunningGear.new()
	if spec == null:
		return parts
	match spec.fork_model:
		"inverted_37":
			parts._set_fork(Fork.INVERTED, 24.2, 0.085)
		"conventional_37":
			parts._set_fork(Fork.CONVENTIONAL, 27.0, 0.075)
		"inverted_fork":
			parts.fork = Fork.INVERTED
			parts.fork_stanchion_radius = 0.215 # 43 mm, the usual large-bike size
	if spec.fork_tube_mm > 0.0 and spec.fork_model in ["standard_fork", "inverted_fork"]:
		parts.fork_stanchion_radius = spec.fork_tube_mm * 0.005
	if spec.rake_deg > 0.0:
		parts.rake_deg = spec.rake_deg
	if spec.fork_travel_mm > 0.0:
		parts.fork_travel = spec.fork_travel_mm * 0.01
	parts.fork_trail = spec.trail_mm * 0.01
	match spec.front_brake_model:
		"radial_310":
			parts._set_single_front_brake()
			parts.front.radius = 1.55
			parts.front.rotor = Rotor.SEMI_FLOATING
			parts.front.bobbins = 10
			parts.front.caliper = Caliper.RADIAL_FOUR_PISTON
			parts.front.angle_deg = 166.0
		"petal_290":
			parts._set_single_front_brake()
			parts.front.radius = 1.45
			parts.front.rotor = Rotor.FIXED
			parts.front.thickness = 0.045
			parts.front.petals = 16
			parts.front.caliper = Caliper.SLIDING_TWO_PISTON
			parts.front.angle_deg = 148.0
	match spec.rear_brake_model:
		"sliding_220":
			parts.rear.bolts = 4
			parts.rear.rotor = Rotor.FIXED
			parts.rear.caliper = Caliper.SLIDING_ONE_PISTON
			parts.rear.angle_deg = 109.0
		"petal_220":
			parts.rear.bolts = 3
			parts.rear.rotor = Rotor.FIXED
			parts.rear.petals = 12
			parts.rear.caliper = Caliper.SLIDING_TWO_PISTON
			parts.rear.angle_deg = 58.0
	match spec.wheel_model:
		"split_spoke", "narrow_split_spoke":
			parts.split_spokes = true
			parts.rear_axle_radius = 0.085
			if spec.wheel_model == "narrow_split_spoke":
				parts.front_rim_fit = Vector2(110.0, 2.75 * 0.254)
				parts.rear_rim_fit = Vector2(140.0, 4.00 * 0.254)
	parts.rear_suspension = spec.rear_suspension
	parts.frame_style = spec.frame_style
	parts.frame_color = Color.from_string(spec.frame_color, Color.TRANSPARENT)
	if spec.induction == "carburettor":
		parts.pivot_plate_setback = 0.34
	if spec.swingarm_style == "single_sided":
		parts.spring_color = Color(0.85, 0.66, 0.08) # the yellow of the Panigale's shock
	parts.box_section_swingarm = spec.swingarm_style == "double_sided_box"
	parts.braced_swingarm = spec.swingarm_style == "double_sided_braced"
	parts.chain_slider_on_drive_side = parts.split_spokes or parts.box_section_swingarm
	return parts


func _set_fork(layout: Fork, rake: float, axle_radius: float) -> void:
	fork = layout
	fork_stanchion_radius = 0.185 # 37 mm tube diameter.
	rake_deg = rake
	front_axle_radius = axle_radius


# 1.3 times the stanchion, scaled from a photo of a 43 mm fork.
func fork_outer_radius() -> float:
	return fork_stanchion_radius * 1.3


# The casting at the axle.
func fork_foot_radius() -> float:
	return fork_outer_radius() + (0.045 if fork == Fork.INVERTED else 0.0)


# The tube the yokes and the clip-ons clamp.
func fork_top_radius() -> float:
	return fork_outer_radius() if fork == Fork.INVERTED else fork_stanchion_radius


# Leg centre beyond the tyre's half width: disc plane, its carrier and tone ring, 3 mm of air, then the axle casting.
func fork_leg_offset() -> float:
	return 0.06 + 0.09 + 0.03 + maxf(fork_foot_radius(), BikeForks.BOSS_HALF)


func _set_single_front_brake() -> void:
	single_front_disc = true
	front.bolts = 5
	integral_front_reservoir = true


func stock_rim_width(section_mm: float, front_wheel: bool) -> float:
	var fit := front_rim_fit if front_wheel else rear_rim_fit
	return fit.y if is_equal_approx(section_mm, fit.x) else 0.0
