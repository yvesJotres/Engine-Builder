class_name BikeBrakes
extends RefCounted

# The hydraulic hardware: discs with their carriers and ABS tone rings, radial calipers, master cylinders and lines.
# Every builder that adds nodes takes the node it draws into as `host`.

const ROTOR_THICKNESS := BikeMeshes.ROTOR_THICKNESS # the disc itself is drawn by the mesh module
const ROTOR_INNER := BikeMeshes.ROTOR_INNER
const TONE_RING_WINDOW_LO := BikeMeshes.TONE_RING_WINDOW_LO
const TONE_RING_WINDOW_HI := BikeMeshes.TONE_RING_WINDOW_HI
const LEVER_PIVOT_OFFSET := BikeCockpit.LEVER_PIVOT_OFFSET
const FRONT_DISC_RADIUS := 1.65 # 330 mm
const REAR_DISC_RADIUS := 1.10 # 220 mm
const CALIPER_ANGLE_DEG := 150.0 # trailing side of the fork leg, a little above the axle: where production bikes mount them
const TONE_RING_THICKNESS := 0.020 # scene units, 2 mm: the ABS sensor ring bolted to the carrier
const TONE_RING_TEETH := 48 # slots, so 48 pulses per wheel revolution (a real reluctor ring uses 44-52)
const TONE_RING_INNER := 0.34 # ring band, as a share of the disc radius
const TONE_RING_OUTER := 0.60
const TONE_RING_READ_SHARE := TONE_RING_INNER + (TONE_RING_OUTER - TONE_RING_INNER) * (TONE_RING_WINDOW_LO + TONE_RING_WINDOW_HI) * 0.5
const CARRIER_THICKNESS := 0.055 # scene units, 5.5 mm: the aluminium plate between hub and friction ring
const CARRIER_OFFSET := 0.025 # scene units: the carrier sits this far inboard of the disc plane
# Sizes and sources: docs/brake_references.md, "Hoses and banjo fittings".
const HOSE_RADIUS := 0.051 # 10.2 mm OD, SAE J1401 1/8 in hose
const BANJO_RADIUS := 0.105 # M10 eye, 21 mm OD
const BANJO_HEIGHT := 0.13 # 13 mm
const ARM_AIR := 0.1 # 10 mm the rear hose stands off the arm, so its bends do not dip into it (estimate)


static func add_brake_rotor(wheel: Node3D, x: float, radius: float, material: Material, dark: Material, has_abs: bool, rotor_scene: PackedScene = null, suffix: String = "", fitment: BikeRunningGear.Brake = null) -> void:
	if fitment != null and fitment.rotor == BikeRunningGear.Rotor.R1M:
		FrontR1M.add_disc(wheel, x, material, dark, suffix, has_abs)
		return
	if fitment != null and fitment.rotor == BikeRunningGear.Rotor.R1M_REAR:
		RearR1M.add_disc(wheel, x, material, dark, has_abs)
		return
	var stock := fitment != null and fitment.rotor != BikeRunningGear.Rotor.GENERIC
	var thickness := fitment.thickness if stock else ROTOR_THICKNESS
	var petals := fitment.petals if stock else 0
	var bolts := fitment.bolts if stock else 6
	var bobbins := fitment.bobbins if stock else 0
	var carrier_offset := fitment.carrier_offset() if stock else CARRIER_OFFSET
	var carrier_thickness := fitment.carrier_thickness() if stock else CARRIER_THICKNESS
	var side := signf(x) if not is_zero_approx(x) else -1.0
	var rotor := MeshInstance3D.new()
	rotor.name = "BrakeRotor" + suffix
	rotor.mesh = BikeMeshes.rotor_mesh(radius, thickness, petals, 2 if stock else 1)
	var rotor_material := material.duplicate() as StandardMaterial3D
	rotor_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	rotor_material.metallic = 0.6
	rotor.material_override = Materials.brake_track(material)
	rotor.position.x = x
	wheel.add_child(rotor)
	# the edges that make it a disc: without them the two perforated faces are separate sheets with nothing between
	# them, which is what a pair of flat discs glued back to back looks like
	var outer_edge := MeshInstance3D.new()
	outer_edge.name = "RotorEdgeOuter" + suffix
	outer_edge.mesh = BikeMeshes.band_mesh(radius, thickness, 1.0, petals, 64 if stock else 96)
	outer_edge.material_override = rotor_material
	rotor.add_child(outer_edge)
	var inner_edge := MeshInstance3D.new()
	inner_edge.name = "RotorEdgeInner" + suffix
	inner_edge.mesh = BikeMeshes.band_mesh(radius * ROTOR_INNER, thickness, -1.0, 0, 64 if stock else 96)
	inner_edge.material_override = rotor_material
	rotor.add_child(inner_edge)
	var carrier := MeshInstance3D.new()
	carrier.name = "RotorCarrier" + suffix
	carrier.mesh = BikeMeshes.carrier_mesh(radius * 0.28, radius * ROTOR_INNER, carrier_thickness, bolts)
	# the carrier is a plate too: close its inner and outer rims, or it is another pair of flat sheets
	for edge in [[radius * 0.70, 1.0, "CarrierEdgeOuter"], [radius * 0.28, -1.0, "CarrierEdgeInner"]]:
		var band := MeshInstance3D.new()
		band.name = str(edge[2]) + suffix
		band.mesh = BikeMeshes.band_mesh(edge[0], carrier_thickness, edge[1])
		band.material_override = dark
		carrier.add_child(band)
	var carrier_material := dark.duplicate() as StandardMaterial3D
	carrier_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	carrier.material_override = carrier_material
	carrier.position.x = x - side * carrier_offset
	wheel.add_child(carrier)
	if stock:
		var hub := wheel.get_node_or_null("Rim/RimHub") as MeshInstance3D
		if hub != null:
			# The carrier fastens to an outboard wheel flange. Close the space
			# between the cast hub and the carrier without filling the axle bore.
			var hub_width: float = (hub.mesh as CylinderMesh).height
			var bearing_face := side * hub_width * 0.5
			var mount_face := carrier.position.x - side * carrier_thickness * 0.5
			var flange := MeshInstance3D.new()
			flange.name = "HubMountFlange"
			flange.mesh = BikeMeshes.annulus_mesh(radius * 0.24, radius * 0.422,
				absf(mount_face - bearing_face) + 0.02)
			flange.material_override = carrier_material
			flange.position.x = (bearing_face + mount_face) * 0.5 - carrier.position.x
			carrier.add_child(flange)
	for i in bolts:
		var angle := TAU * i / bolts
		var pitch_radius := radius * (0.387 if stock else 0.58)
		var centre := Vector3(carrier.position.x if stock else x, pitch_radius * cos(angle), pitch_radius * sin(angle))
		var bolt_start := centre - Vector3(side * 0.045 if stock else 0.035, 0.0, 0.0)
		var bolt_end := centre + Vector3(side * 0.055 if stock else 0.055, 0.0, 0.0)
		BikeChassis.add_member(wheel, "RotorBolt%d%s" % [i, suffix], bolt_start, bolt_end, 0.052 if stock else 0.045, material)
	for i in bobbins:
		var angle := TAU * (i + 0.5) / bobbins
		var centre := Vector3(0.0, radius * ROTOR_INNER * cos(angle), radius * ROTOR_INNER * sin(angle))
		BikeChassis.add_member(rotor, "Bobbin%d" % i, centre - Vector3(0.058, 0.0, 0.0),
			centre + Vector3(0.048, 0.0, 0.0), 0.072, dark)
	var authored := rotor_scene.instantiate() if rotor_scene != null else null
	if authored is Node3D:
		authored.name = "AuthoredRotor"
		authored.position.x = x
		wheel.add_child(authored)
		rotor.visible = false
		carrier.visible = false
		for i in bolts:
			wheel.get_node("RotorBolt%d%s" % [i, suffix]).visible = false
	elif authored != null:
		authored.free()
		push_warning("Rotor scene must have a Node3D root")
	if has_abs:
		# An ABS disc carries the sensor's target ring: a toothed steel ring bolted to the carrier face, a real part with
		# its own thickness and walls. It turns with the wheel even if an imported rotor replaces the carrier.
		var tone := MeshInstance3D.new()
		tone.name = "ABSToneRing" + suffix
		tone.mesh = BikeMeshes.tone_ring_mesh(radius * TONE_RING_INNER, radius * TONE_RING_OUTER, TONE_RING_THICKNESS, TONE_RING_TEETH)
		tone.material_override = rotor_material
		# on the outboard face of the carrier, the side the fork leg and its pickup are on: a ring on the inboard face
		# would be hidden behind the disc, where no sensor could ever read it
		tone.position.x = side * (carrier_thickness + TONE_RING_THICKNESS) * 0.5
		if authored is Node3D:
			tone.position.x += carrier.position.x
			wheel.add_child(tone)
		else:
			carrier.add_child(tone)


# The hydraulic layout: calipers, master cylinders, reservoirs and lines. Nothing here turns with the wheel - the discs
# do, and the calipers hang off the fork legs or the rear bracket, straddling the disc.


static func build_brakes(host: Node3D, rear: Vector3, front: Vector3, countershaft: Vector3, half_width: float, has_abs: bool, steel: Material, dark: Material) -> void:
	var brakes := Node3D.new()
	brakes.name = "BrakeHardware"
	host.add_child(brakes)
	var parts: BikeRunningGear = host._running_gear
	var head: Vector3 = host._head
	var front_side: float = host._front_brake_side
	var rear_side: float = host._rear_brake_side
	var front_centre := front + Vector3(front_side * (host._front_half + 0.06), 0.0, 0.0)
	var rear_centre := rear + Vector3(rear_side * (host._rear_half + 0.06 - parts.rear.inset), 0.0, 0.0)
	var leg := BikeForks.leg(host, front_side)
	var r1m := parts.front.rotor == BikeRunningGear.Rotor.R1M
	if r1m:
		FrontR1M.add_caliper(brakes, "FrontCaliper", front_centre, front_side, parts.rake_deg, steel, dark)
	elif parts.front.caliper == BikeRunningGear.Caliper.GENERIC:
		add_radial_caliper(brakes, "FrontCaliper", front_centre, parts.front.radius, front_side, steel, dark)
		BikeCalipers.mount_to_fork(brakes.get_node("FrontCaliper") as Node3D, front_side, leg[0], leg[1], true, steel, dark)
	else:
		var caliper := BikeCalipers.add(brakes, "FrontCaliper", front_centre, front_side, parts.front, true, steel, dark)
		BikeCalipers.mount_to_fork(caliper, front_side, leg[0], leg[1],
			parts.front.caliper == BikeRunningGear.Caliper.RADIAL_FOUR_PISTON, steel, dark)
	if r1m:
		FrontR1M.add_caliper(brakes, "FrontCaliperLeft", front + Vector3(host._front_half + 0.06, 0.0, 0.0), 1.0, parts.rake_deg, steel, dark)
	elif not host._single_front_disc:
		# the second front disc is the world +X one, i.e. the rider's LEFT; the caliper names are rider words, as every
		# other side word on the bike is (the caliper above is on _front_brake_side = world -X = the rider's right)
		add_radial_caliper(brakes, "FrontCaliperLeft", front + Vector3(host._front_half + 0.06, 0.0, 0.0), host._front_disc_radius, 1.0, steel, dark)
		var left_leg := BikeForks.leg(host, 1.0)
		BikeCalipers.mount_to_fork(brakes.get_node("FrontCaliperLeft") as Node3D, 1.0, left_leg[0], left_leg[1], true, steel, dark)
	var r1m_rear := parts.rear.rotor == BikeRunningGear.Rotor.R1M_REAR
	if r1m_rear:
		RearR1M.add_caliper(brakes, "RearCaliper", rear_centre, rear_side, steel, dark)
	elif parts.rear.caliper == BikeRunningGear.Caliper.GENERIC:
		add_radial_caliper(brakes, "RearCaliper", rear_centre, parts.rear.radius, rear_side, steel, dark, false)
		var rear_caliper_node := brakes.get_node("RearCaliper") as Node3D
		var arm_from := rear_caliper_node.position + Vector3(0.0, -0.1, 0.1)
		BikeChassis.add_member(brakes, "RearTorqueArm", arm_from, arm_from + Vector3(0.0, 0.55, -0.75), 0.06, steel)
		BikeChassis.add_member(brakes, "RearCaliperBracket", rear_centre + Vector3(-rear_side * 0.10, 0.0, 0.0),
			rear + Vector3(-rear_side * 0.16, 0.0, 0.0), 0.05, dark)
	else:
		var caliper := BikeCalipers.add(brakes, "RearCaliper", rear_centre, rear_side, parts.rear, false, steel, dark)
		BikeCalipers.mount_to_rear_axle(caliper, rear_side, rear, dark)
	# master cylinders: one on the clip-on for the front, one above the pedal for the rear, each with its own reservoir
	# the front master cylinder clamps to the world -X clip-on (the rider's RIGHT bar end: this is the end BikeCockpit
	# builds with the front brake lever and the twist grip, and the side the front caliper is on), with its reservoir
	# standing above it: a reservoir buried inside the master body is invisible, and a master floating off the bar is worse
	var rider_right_bar := BikeCockpit.clip_on(host, head, -1.0)
	var front_master: Vector3 = (rider_right_bar[3] as Vector3) - (rider_right_bar[2] as Vector3) * 0.12
	# the rear master sits above the pedal, so it follows the PEDAL side (the rider's right), not the disc side: on a
	# single-sided bike the caliper is behind the arm on the other side and the hose crosses over to it, exactly as it does
	# on the real machine.
	var rear_master := countershaft + Vector3(BikeChassis.REAR_BRAKE_PEDAL_SIDE * (half_width + 0.18), 0.05, -1.15)
	var reservoir_mat := Materials.named("reservoir")
	var front_axis := Vector3.UP
	if r1m_rear: # its whole cockpit is its own
		const CockpitR1M := preload("res://scripts/model/bike/parts/cockpit_r1m.gd")
		front_master = CockpitR1M.add_master(brakes, host, steel, dark, reservoir_mat)
		front_axis = CockpitR1M.frame(host, -1.0).up # it leans with its bar
	elif parts.front_master == "cbr250rr_axial":
		front_master = FrontCBR250RR.add_master(brakes, rider_right_bar, steel, dark)
	elif not parts.integral_front_reservoir:
		front_master = add_front_master(brakes, rider_right_bar, steel, dark, reservoir_mat)
	else:
		front_master = add_axial_master(brakes, rider_right_bar, steel, dark)
	var rear_port := rear_master - Vector3(0.0, 0.10 + BANJO_HEIGHT * 0.5, 0.0)
	var rear_port_axis := Vector3.UP
	var pivot := Vector3.ZERO
	if r1m_rear:
		pivot = (host.get_node("Chassis/SwingarmPivot") as Node3D).position
		var port := RearR1M.add_master(brakes, pivot, BikeChassis.REAR_BRAKE_PEDAL_SIDE, steel, dark, reservoir_mat)
		rear_port = port[0]
		rear_port_axis = port[1]
	else:
		add_master_cylinder(brakes, "RearMasterCylinder", rear_master, steel)
		for item in [["RearReservoir", rear_master + Vector3(0, 0.45, 0)]]:
			var reservoir := MeshInstance3D.new()
			reservoir.name = item[0]
			var shape := CylinderMesh.new()
			shape.top_radius = 0.13
			shape.bottom_radius = 0.11
			shape.height = 0.25
			reservoir.mesh = shape
			reservoir.material_override = reservoir_mat
			reservoir.position = item[1]
			brakes.add_child(reservoir)
			BikeChassis.add_member(brakes, "%sCap" % item[0], item[1] + Vector3(0, 0.12, 0), item[1] + Vector3(0, 0.16, 0), 0.14, dark)
		var lug := rear_master + Vector3(-BikeChassis.REAR_BRAKE_PEDAL_SIDE * 0.12, 0.45, 0) # bolted to the heel guard
		BikeChassis.add_member(brakes, "RearReservoirBracket", rear_master + Vector3(0, 0.45, 0), lug, 0.045, dark)
		BikeChassis.add_member(brakes, "RearMasterBracket", rear_master, rear_master + Vector3(-BikeChassis.REAR_BRAKE_PEDAL_SIDE * 0.12, 0, 0), 0.05, dark)
		BikeChassis.add_member(brakes, "RearReservoirHose", rear_master, rear_master + Vector3(0, 0.34, 0), 0.025, dark)
	# Route (ESTIMATE, no routing diagram on file): down the back of the fork leg, and along the top of the swingarm.
	var behind := Vector3(0.0, 0.0, -parts.fork_stanchion_radius * 1.5 - 0.12) # clear of the seal collar, on the caliper's side
	var fork_top := BikeForks.at_height(leg[0], leg[1], front.y + 2.7) + behind
	var fork_mid := BikeForks.at_height(leg[0], leg[1], front.y + 1.7) + behind
	var rear_x: float = rear_side * (host._rear_half + 0.37)
	var pivot_guide := Vector3(rear_x, maxf(countershaft.y + 0.65, rear.y + 0.74), countershaft.z - 1.56)
	var rear_route: Array = [pivot_guide]
	if r1m_rear:
		rear_route = RearR1M.guides(pivot, RearR1M.REAR_HOSE)
		pivot_guide = pivot + Vector3(0.0, 0.0, RearR1M.ARM_START)
	var on_arm: Array = []
	var arm := host.get_node_or_null("Chassis/Swingarm%d" % int(rear_side)) as MeshInstance3D
	if arm != null:
		# the casting, its brace (a braced arm) and the axle block: the hose rides on whichever is highest
		var faces := PackedVector3Array()
		for part in ["Swingarm", "SwingarmRib", "AxleHousing"]:
			var casting := host.get_node_or_null("Chassis/%s%d" % [part, int(rear_side)]) as MeshInstance3D
			if casting != null:
				faces.append_array(casting.transform * casting.mesh.get_faces())
		for share: float in [0.14, 0.3, 0.5] if r1m_rear else [0.3, 0.45, 0.6, 0.75, 0.86]:
			var top := arm_top(faces, lerpf(pivot_guide.z, rear.z, share))
			if is_finite(top.y):
				on_arm.append(top)
				if not r1m_rear:
					rear_route.append(top + Vector3(0.0, HOSE_RADIUS + ARM_AIR, 0.0))
	if on_arm.is_empty() and not r1m_rear: # no arm on the disc's side (single-sided): guide it straight to the caliper
		rear_route.append(Vector3(rear_x, rear.y + 0.74, rear.z + 0.85))

	var master_port := front_master - front_axis * BANJO_HEIGHT * 0.5
	var front_caliper := caliper_port(brakes.get_node("FrontCaliper") as Node3D, front_side, fork_mid)
	var rear_caliper := caliper_port(brakes.get_node("RearCaliper") as Node3D, rear_side, rear_route[-1]) if not r1m_rear \
			else RearR1M.caliper_port(brakes.get_node("RearCaliper") as Node3D, rear_side)
	var front_port: Vector3 = front_caliper[0]
	var fork_run := [fork_mid]
	if r1m: # the crossover's eye lies under the main hose's, on the same bolt
		front_port += front_caliper[1] * BANJO_HEIGHT
		fork_run = RearR1M.guides(front, RearR1M.FRONT_HOSE_DOWN)
	var front_line: MeshInstance3D
	var rear_line: MeshInstance3D
	if has_abs:
		# the ring sits on the outboard face of the carrier, so the pickup's tip is placed from that face, not from the
		# disc plane: it has to stop a fraction of a millimetre short of the steel and read over the toothed band
		for item in [["FrontABSSensor", front_centre, front_side, parts.front], ["RearABSSensor", rear_centre, rear_side, parts.rear]]:
			var side: float = item[2]
			var brake: BikeRunningGear.Brake = item[3]
			var gap := (brake.carrier_thickness() + TONE_RING_THICKNESS) * 0.5 - brake.carrier_offset() + 0.007
			var sensor_pos: Vector3 = item[1] + Vector3(side * gap, brake.tone_read_radius(), 0.0)
			var sensor_from := sensor_pos + Vector3(side * 0.22, 0.08, 0)
			if brake.rotor == BikeRunningGear.Rotor.R1M: # its ring is on the left disc; the pickup comes out of the fork casting
				side = -side
				sensor_pos = front + Vector3(side * (host._front_half + 0.06 + gap), 0, 0) + BikeForks.leg_basis(leg).y * brake.tone_read_radius()
				sensor_from = sensor_pos + Vector3(side * 0.22, 0, 0)
			elif brake.rotor == BikeRunningGear.Rotor.R1M_REAR: # low on the caliper's bracket, which holds it
				sensor_pos = RearR1M.at(rear_centre, rear_centre.x + side * (ROTOR_THICKNESS * 0.5 + TONE_RING_THICKNESS + 0.007), RearR1M.PICKUP)
				sensor_from = sensor_pos + Vector3(side * 0.12, 0, 0)
			BikeChassis.add_member(brakes, item[0], sensor_from, sensor_pos, 0.055, dark)
		var module_pos := countershaft + Vector3(-half_width - 0.10, 0.65, -0.65)
		if r1m_rear: # inside the frame, on two stays from the shock's crossmember, with the front lines inside the spar
			module_pos = pivot + RearR1M.MODULE
			for i in 2:
				var stay := Vector3(module_pos.x + (i - 0.5) * 0.2, pivot.y + 2.24, 0.0)
				BikeChassis.add_member(brakes, "ABSModuleStay%d" % i, stay + Vector3(0, 0, module_pos.z + 0.2), stay + Vector3(0, 0, pivot.z), 0.035, dark)
		var module := MeshInstance3D.new()
		module.name = "ABSModule"
		var block := BoxMesh.new()
		block.size = Vector3(0.32, 0.36, 0.45)
		module.mesh = block
		module.material_override = steel
		module.position = module_pos
		brakes.add_child(module)
		var ports := {} # four banjos on the module's top face: in and out, front and rear
		for item in [["FrontIn", -0.07, 0.11], ["FrontOut", 0.07, 0.11], ["RearIn", -0.07, -0.11], ["RearOut", 0.07, -0.11]]:
			ports[item[0]] = module_pos + Vector3(item[1], 0.18 + BANJO_HEIGHT * 0.5, item[2])
		var rear_axis := Vector3.UP
		if r1m_rear: # spread to clear each other, the rear pair on the outer face because their lines come from below. ESTIMATE
			var face := 0.18 + BANJO_HEIGHT * 0.5
			rear_axis = Vector3.LEFT
			ports = {"FrontIn": module_pos + Vector3(-0.11, face, 0.11), "FrontOut": module_pos + Vector3(0.11, face, 0.11),
				"RearIn": module_pos + Vector3(-0.16 - BANJO_HEIGHT * 0.5, 0.0, 0.11), "RearOut": module_pos + Vector3(-0.16 - BANJO_HEIGHT * 0.5, 0.0, -0.11)}
		brake_line(brakes, "FrontFeed", master_port, front_axis, [fork_top] if not r1m_rear else RearR1M.guides(pivot, RearR1M.FRONT_FEED), ports.FrontIn, Vector3.UP, steel, r1m_rear, RearR1M.FEED_NECK if r1m_rear else Vector3.ZERO)
		front_line = brake_line(brakes, "FrontBrakeHose", ports.FrontOut, Vector3.UP, (RearR1M.guides(pivot, RearR1M.FRONT_HOSE) if r1m_rear else [fork_top]) + fork_run, front_port, front_caliper[1], steel, r1m_rear)
		brake_line(brakes, "RearFeed", rear_port, rear_port_axis, RearR1M.guides(pivot, RearR1M.REAR_FEED) if r1m_rear else [], ports.RearIn, rear_axis, steel, r1m_rear)
		if r1m_rear:
			for held: Vector3 in RearR1M.SPAR_CLIPS:
				# the feed is held at the rear clip only: a second one would pull it tight at full left lock
				for line: String in ["FrontFeed", "FrontBrakeHose"] if held == RearR1M.SPAR_CLIPS.keys()[0] else ["FrontBrakeHose"]:
					hose_clip(brakes, "%sClip%d" % [line, RearR1M.SPAR_CLIPS.keys().find(held)], brakes.get_node(line + "0") as MeshInstance3D, pivot + held, Vector3(RearR1M.SPAR_CLIPS[held], pivot.y + held.y, pivot.z + held.z), dark)
		rear_line = brake_line(brakes, "RearBrakeHose", ports.RearOut, rear_axis, rear_route, rear_caliper[0], rear_caliper[1], steel, r1m_rear)
	else:
		front_line = brake_line(brakes, "FrontBrakeHose", master_port, front_axis, [fork_top] + fork_run, front_port, front_caliper[1], steel)
		rear_line = brake_line(brakes, "RearBrakeHose", rear_port, rear_port_axis, rear_route, rear_caliper[0], rear_caliper[1], steel)
	if r1m:
		# the left caliper is fed from the right one's banjo bolt
		var left_caliper := caliper_port(brakes.get_node("FrontCaliperLeft") as Node3D, -front_side, fork_mid)
		var left_line := brake_line(brakes, "FrontBrakeHoseLeft", front_caliper[0], front_caliper[1],
			RearR1M.guides(front, RearR1M.FRONT_CROSSOVER), left_caliper[0], left_caliper[1], steel, true)
		# every holder rides with the wheel: a clip on the fork's sliding tube would be hit by the upper leg
		RearR1M.add_hose_holder(brakes, front, front_side, front_line, steel, dark)
		RearR1M.add_hose_holder(brakes, front, -front_side, left_line, steel, dark)
		hose_clip(brakes, "FrontHoseClipCrossover", left_line, front + Vector3(0.0, 2.7, -1.88), front + Vector3(0.0, 2.58, -1.86), dark) # onto the mudguard
	# clips hold the run: two to the fork leg, the rest down onto the swingarm
	var index := 0
	for height: float in [] if r1m else [2.7, 1.7]:
		var stay := BikeForks.at_height(leg[0], leg[1], front.y + height)
		hose_clip(brakes, "FrontHoseClip%d" % index, front_line, stay + behind, stay, dark)
		index += 1
	for i in [0, 2] if r1m_rear else [1, 3]:
		if i < on_arm.size():
			var top: Vector3 = on_arm[i]
			hose_clip(brakes, "RearHoseClip%d" % i, rear_line, top + Vector3(0.0, HOSE_RADIUS + ARM_AIR, 0.0), top + Vector3(0.0, 0.012, 0.0), dark) # the tab seats on the casting


# The top of a swingarm casting where it crosses the plane z: its mid-width and highest point. y is INF off the arm.
static func arm_top(faces: PackedVector3Array, z: float) -> Vector3:
	var low := INF
	var high := -INF
	var top := -INF
	for i in faces.size():
		var a := faces[i]
		var b := faces[i - 2 if i % 3 == 2 else i + 1]
		if (a.z - z) * (b.z - z) > 0.0 or is_equal_approx(a.z, b.z):
			continue
		var at := a.lerp(b, (z - a.z) / (b.z - a.z))
		low = minf(low, at.x)
		high = maxf(high, at.x)
		top = maxf(top, at.y)
	return Vector3((low + high) * 0.5, top, z) if top > -INF else Vector3(0.0, INF, z)


# Where the hose's banjo seats on a caliper: flat on the outboard jaw, at the end nearer the hose. Read off the jaws as
# built, so it follows whatever shape the caliper has. Returns [eye centre, bolt axis].
static func caliper_port(caliper: Node3D, side: float, from: Vector3) -> Array:
	var box := AABB()
	for child in caliper.get_children():
		if child is MeshInstance3D and (child.name.begins_with("Jaw") or child.name.begins_with("Half")):
			var part: AABB = child.transform * child.get_aabb()
			box = part if box.size == Vector3.ZERO else box.merge(part)
	var toward := signf((caliper.transform.affine_inverse() * from).z)
	var seat := Vector3(box.end.x if side > 0.0 else box.position.x, box.end.y - BANJO_RADIUS,
		box.get_center().z + toward * maxf(box.size.z * 0.5 - BANJO_RADIUS, 0.0))
	return [caliper.transform * (seat + Vector3(side * BANJO_HEIGHT * 0.5, 0.0, 0.0)), caliper.basis.x * side]


# One hydraulic line: a banjo eye at each end and the hose between their necks, through the guide points. `smooth` draws one
# curve through all of them, for a route whose guides were fitted to a bend radius.
# `neck` is for an angled first banjo: the way its neck points, instead of square to the bolt.
static func brake_line(parent: Node3D, line_name: String, from: Vector3, from_axis: Vector3, guides: Array,
		to: Vector3, to_axis: Vector3, steel: Material, smooth := false, neck := Vector3.ZERO) -> MeshInstance3D:
	var first := add_banjo(parent, line_name + "BanjoA", from, from_axis, guides[0] if not guides.is_empty() else to, steel, neck)
	var last := add_banjo(parent, line_name + "BanjoB", to, to_axis, guides[-1] if not guides.is_empty() else from, steel)
	var points: Array = [first[0], first[0] + first[1] * 0.12]
	points.append_array(guides)
	points.append_array([last[0] + last[1] * 0.12, last[0]])
	if smooth:
		var ends: Array = [first[0]] + guides + [last[0]]
		points = []
		for i in ends.size() - 1:
			for step in 3:
				points.append((ends[i] as Vector3).cubic_interpolate(ends[i + 1], ends[maxi(i - 1, 0)], ends[mini(i + 2, ends.size() - 1)], step / 3.0))
		points.append(last[0])
	return CableMesh.add(parent, line_name + "0", PackedVector3Array(points), HOSE_RADIUS, Materials.tyre())


# The eye round the banjo bolt, with its neck turned towards where the hose goes. Returns [neck end, neck direction].
# The bolt head and sealing washers are not drawn: no sourced size.
static func add_banjo(parent: Node3D, banjo_name: String, at: Vector3, axis: Vector3, towards: Vector3, steel: Material, neck := Vector3.ZERO) -> Array:
	var run := (towards - at).slide(axis.normalized())
	if run.length_squared() < 0.0001:
		run = axis.cross(Vector3.BACK)
	run = run.normalized() if neck == Vector3.ZERO else neck.normalized()
	add_tube(parent, banjo_name, at, axis, BANJO_RADIUS, BANJO_HEIGHT, steel)
	var end := at + run * (BANJO_RADIUS + HOSE_RADIUS * 2.0) # neck length is an estimate
	BikeChassis.add_member(parent, banjo_name + "Neck", at + run * BANJO_RADIUS * 0.8, end, HOSE_RADIUS * 1.15, steel)
	return [end, run]


# A clip round the hose where it passes nearest `near`, with its tab reaching the part that carries it.
static func hose_clip(parent: Node3D, clip_name: String, line: MeshInstance3D, near: Vector3, support: Vector3, material: Material) -> void:
	var route: PackedVector3Array = line.get_meta("route")
	var best := 1
	var at := route[0]
	var nearest := INF
	for i in range(1, route.size()):
		var point := Geometry3D.get_closest_point_to_segment(near, route[i - 1], route[i])
		if point.distance_squared_to(near) < nearest:
			nearest = point.distance_squared_to(near)
			at = point
			best = i
	var along := (route[best] - route[best - 1]).normalized()
	add_tube(parent, clip_name, at, along, HOSE_RADIUS * 1.25, 0.08, material) # band size is an estimate
	BikeChassis.add_member(parent, clip_name + "Tab", at, support, 0.025, material)


# A radial-mount caliper: two halves clamped either side of the disc, a bridge over its edge, and a mounting ear that
# reaches the fork leg (or the rear bracket). The whole thing is built in a frame whose X is the axle, Y points out from
# the axle and Z runs along the disc, so it can be placed on any disc by angle alone.
#   disc_centre  centre of the disc it clamps
#   disc_radius  radius of the disc, so the body sits on its edge
#   side         -1 for the disc on world -x (the rider's RIGHT-hand side), mount ear towards -x; +1 for +x (rider's left)


static func add_radial_caliper(parent: Node3D, caliper_name: String, disc_centre: Vector3, disc_radius: float, side: float,
		steel: Material, dark: Material, four_piston: bool = true) -> void:
	var angle := deg_to_rad(CALIPER_ANGLE_DEG)
	var radial := Vector3(0.0, sin(angle), cos(angle)) # trailing side, a little above the axle
	var axial := Vector3(1.0, 0.0, 0.0) # the disc's normal
	var mount := Node3D.new()
	mount.name = caliper_name
	mount.basis = Basis(axial, radial, axial.cross(radial))
	mount.position = disc_centre + radial * disc_radius
	parent.add_child(mount)
	# a four-piston radial caliper is a long body; the single-piston rear is shorter and narrower
	var body := Vector3(0.19, 0.58, 0.95) if four_piston else Vector3(0.15, 0.40, 0.62)
	var clearance := ROTOR_THICKNESS * 0.5 + 0.012 # the gap either side of the disc the pads live in
	for half in [-1.0, 1.0]:
		var piece := MeshInstance3D.new()
		piece.name = "Half%d" % (1 if half > 0.0 else 0)
		var shape := BoxMesh.new()
		shape.size = body
		piece.mesh = shape
		piece.material_override = steel
		piece.position = Vector3(half * (body.x * 0.5 + clearance), 0.0, 0.0)
		mount.add_child(piece)
	# the bridge that joins the two halves over the disc's edge: without it the halves read as separate blocks
	var bridge := MeshInstance3D.new()
	bridge.name = "Bridge"
	var shape_bridge := BoxMesh.new()
	shape_bridge.size = Vector3(body.x * 2.0 + clearance * 2.0, 0.13, body.z * 0.92)
	bridge.mesh = shape_bridge
	bridge.material_override = dark
	bridge.position = Vector3(0.0, body.y * 0.5 - 0.065, 0.0)
	mount.add_child(bridge)
	# the mounting ear, reaching out to the leg or bracket: radial calipers bolt straight into lugs on the fork
	var ear := MeshInstance3D.new()
	ear.name = "Mount"
	var shape_ear := BoxMesh.new()
	shape_ear.size = Vector3(0.26, 0.30, 0.34)
	ear.mesh = shape_ear
	ear.material_override = dark
	ear.position = Vector3(side * (body.x * 0.5 + clearance + 0.10), -0.06, 0.0)
	mount.add_child(ear)


# The front brake master cylinder: a radial unit clamped to the world -X clip-on (the rider's RIGHT bar end, the end that
# carries the front brake lever). A 19 mm bore body, a two-bolt clamp round the bar, the banjo the hose screws into, the
# lever pivot 20 mm off the bar (Brembo RCS19 runs 18-20 mm), and the fluid reservoir standing on its own bracket with a
# feed hose down to the body. The cockpit builds the bar from the same maths the brake hardware clamps to, so they share
# the points rather than each inventing a bar.
#   bar  [start, end, direction, grip_from] from BikeCockpit.clip_on(host, head, -1.0)


static func add_front_master(parent: Node3D, bar: Array, steel: Material, dark: Material, glass: Material) -> Vector3:
	var dir: Vector3 = bar[2]
	var on_bar: Vector3 = (bar[3] as Vector3) - dir * 0.30
	var at_pivot: Vector3 = (bar[3] as Vector3) - dir * BikeCockpit.LEVER_PIVOT_ALONG # beside the bolt the lever turns on
	# the body: bore, piston housing and the banjo boss, all lying along the bar
	add_tube(parent, "FrontMasterCylinder", on_bar, dir, 0.10, 0.85, steel)
	add_tube(parent, "FrontMasterPiston", on_bar + dir * 0.38, dir, 0.11, 0.20, dark)
	add_tube(parent, "FrontMasterClamp", on_bar - dir * 0.40, dir, 0.15, 0.16, steel)
	# the banjo, pointing down out of the body: this is where the brake line arrives
	var banjo := Vector3(0.0, -0.16, 0.0)
	BikeChassis.add_member(parent, "FrontMasterBanjo", on_bar + dir * 0.10, on_bar + dir * 0.10 + banjo, 0.06, steel)
	# the lever pivot bolt, 20 mm forward of the bar
	BikeChassis.add_member(parent, "FrontMasterPivot", at_pivot, at_pivot + LEVER_PIVOT_OFFSET, 0.045, steel)
	# the reservoir, standing clear on its bracket with a feed hose down to the cylinder
	var cup := on_bar + Vector3(0.0, 0.34, 0.06)
	var reservoir := MeshInstance3D.new()
	reservoir.name = "FrontReservoir"
	var shape := CylinderMesh.new()
	shape.top_radius = 0.12
	shape.bottom_radius = 0.11
	shape.height = 0.26
	reservoir.mesh = shape
	reservoir.material_override = glass
	reservoir.position = cup
	parent.add_child(reservoir)
	BikeChassis.add_member(parent, "FrontReservoirCap", cup + Vector3(0, 0.13, 0), cup + Vector3(0, 0.17, 0), 0.13, dark)
	BikeChassis.add_member(parent, "FrontReservoirBracket", on_bar + Vector3(0.0, 0.08, 0.0), cup + Vector3(0.0, -0.12, 0.0), 0.035, dark)
	BikeChassis.add_member(parent, "FrontReservoirHose", cup + Vector3(0.0, -0.13, 0.0), on_bar + Vector3(0.0, 0.09, 0.0), 0.03, dark)
	return on_bar + dir * 0.10 + banjo


static func add_axial_master(parent: Node3D, bar: Array, steel: Material, casting: Material) -> Vector3:
	var dir: Vector3 = bar[2]
	var clamp_position := (bar[3] as Vector3) - dir * 0.30
	var pivot := clamp_position + LEVER_PIVOT_OFFSET
	var at_pivot: Vector3 = (bar[3] as Vector3) - dir * BikeCockpit.LEVER_PIVOT_ALONG # beside the bolt the lever turns on
	var cylinder := pivot - dir * 0.39
	add_tube(parent, "FrontMasterCylinder", cylinder, dir, 0.13, 0.79, casting)
	add_tube(parent, "FrontMasterClamp", clamp_position - dir * 0.23, dir, 0.151, 0.26, casting)
	BikeChassis.add_member(parent, "FrontMasterPivot", at_pivot, at_pivot + LEVER_PIVOT_OFFSET, 0.062, steel)
	var cup := cylinder + Vector3(0.0, 0.19, 0.0)
	var forward := Vector3.UP.cross(dir).normalized()
	var basis := Basis(dir, forward.cross(dir), forward)
	for item in [
		["FrontReservoir", Vector3(0.57, 0.22, 0.37), cup],
		["FrontReservoirCap", Vector3(0.60, 0.044, 0.40), cup + Vector3.UP * 0.123],
	]:
		var reservoir := MeshInstance3D.new()
		reservoir.name = item[0]
		var box := BoxMesh.new()
		box.size = item[1]
		reservoir.mesh = box
		reservoir.material_override = casting
		reservoir.position = item[2]
		reservoir.basis = basis
		parent.add_child(reservoir)
	for side: float in [-1.0, 1.0]:
		var screw := cup + dir * (side * 0.218) + Vector3.UP * 0.145
		BikeChassis.add_member(parent, "ReservoirScrew%d" % (1 if side > 0.0 else 0),
			screw, screw + Vector3.UP * 0.016, 0.034, steel)
	var banjo := cylinder - dir * 0.32 - Vector3.UP * 0.18
	BikeChassis.add_member(parent, "FrontMasterBanjo", banjo, banjo + Vector3.UP * 0.10, 0.06, steel)
	return banjo


# A cylinder of the given radius and length, laid along dir and centred on at.


static func add_master_cylinder(parent: Node3D, master_name: String, at: Vector3, steel: Material) -> void:
	var master := MeshInstance3D.new()
	master.name = master_name
	var shape := CylinderMesh.new()
	shape.top_radius = 0.10
	shape.bottom_radius = 0.10
	shape.height = 0.34
	master.mesh = shape
	master.material_override = steel
	master.position = at
	master.rotation_degrees = Vector3(0.0, 0.0, 90.0) # the bore lies along the bar, as on a bike
	parent.add_child(master)


static func add_tube(parent: Node3D, tube_name: String, at: Vector3, dir: Vector3, radius: float, length: float, material: Material) -> void:
	var tube := MeshInstance3D.new()
	tube.name = tube_name
	var shape := CylinderMesh.new()
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.height = length
	tube.mesh = shape
	tube.material_override = material
	tube.position = at
	tube.quaternion = Quaternion(Vector3.UP, dir.normalized())
	parent.add_child(tube)


# A master cylinder: a body with a cap and a piston rod. A real one is a bore with a reservoir on top and a lever or a
# pedal pushing the piston - this is the drawn stand-in for that, sized to sit on a clip-on or above the rear pedal.


# The two perforated faces of the friction ring. The edge bands that close them into a solid are _band_mesh.
