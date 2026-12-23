extends RefCounted

# Which parts of the model are drawn, by group. Hidden parts are taken off every render layer rather than made
# invisible: `visible` already carries the car/bike switch, the authored tank shell and the cover toggle.

const GROUPS := {"engine": "Engine", "exhaust": "Exhaust", "frame": "Frame", "bodywork": "Seat and body",
	"fuel": "Fuel tank", "wheels": "Wheels and brakes", "suspension": "Suspension", "controls": "Bars and pedals",
	"driveline": "Chain and gearbox"}

# chassis and bodywork names by their start; anything else in the chassis is frame
const CHASSIS := {"bodywork": ["Seat", "PillionSeat", "TailCowl", "RearFender", "FrontFender", "FenderStay", "Body", "Headlight"],
	"suspension": ["Fork", "Swingarm", "Shock", "Rocker", "Link", "Axle", "ChainSlider"], "controls": ["Handlebar"]}


static func chassis_group(part: String) -> String:
	if part.begins_with("SeatRail"):
		return "frame"
	for group: String in CHASSIS:
		for start: String in CHASSIS[group]:
			if part.begins_with(start):
				return group
	return "frame"


static func set_shown(node: Node, shown: bool) -> void:
	if node == null:
		return
	var all := node.find_children("*", "GeometryInstance3D", true, false)
	if node is GeometryInstance3D:
		all.append(node)
	for part: GeometryInstance3D in all:
		if shown and part.has_meta("shown_layers"):
			part.layers = part.get_meta("shown_layers")
			part.remove_meta("shown_layers")
		elif not shown and part.layers != 0:
			part.set_meta("shown_layers", part.layers)
			part.layers = 0


# roots: group -> the nodes that belong to it wholly. drivetrain is sorted part by part.
static func apply(hidden: Dictionary, roots: Dictionary, drivetrain: Node) -> void:
	for group: String in roots:
		for node: Node in roots[group]:
			set_shown(node, not hidden.has(group))
	for child in drivetrain.get_children():
		var part := str(child.name)
		if part == "Chassis":
			for piece in child.get_children():
				set_shown(piece, not hidden.has(chassis_group(str(piece.name))))
			continue
		var group := "frame"
		if part in ["RearWheel", "FrontWheel", "Axles", "BrakeHardware"]:
			group = "wheels"
		elif part in ["Cockpit", "FootControls", "ControlLines"]:
			group = "controls"
		elif part.begins_with("Chain") or part.begins_with("FrontSprocket") or part.begins_with("Belt"):
			group = "driveline"
		elif part == "V3RBodywork" or part.contains("Body") or part.contains("Headlight"):
			group = "bodywork"
		set_shown(child, not hidden.has(group))
