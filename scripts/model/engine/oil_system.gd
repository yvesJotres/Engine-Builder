extends RefCounted

# Wet-sump oil parts: filter, strainer, pump with its chain drive, and the oil passages.
# Layout and proportions follow the Honda CBR250R/RR (MC14) manual: exploded view p. 65, lubrication diagram p. 66.
# ESTIMATES: every size is a ratio read off those drawings and scaled to the drawn sump. Other bikes reuse the MC14 layout.
# See docs/engine_block_references.md.

const EngineR1M := preload("res://scripts/model/engine/engine_r1m.gd")
const OilR1M := preload("res://scripts/model/engine/oil_r1m.gd")
const CAP_FEED_MM := 15.0 # off the camshaft axis: clear of the journal, inside the 18 mm half-width of the R1M cap
const CAP_DROP_MM := 42.0 # the run under a camshaft, clear of its lobes
const GearboxModel := preload("res://scripts/model/bike/gearbox_model.gd")

const FILTER_DIA_MM := 64.0 # element diameter; unverified listings run 64-69 mm
const FILTER_ASPECT := 0.65 # element height / diameter, p. 66
const COVER_DIA := 1.32 # filter cover diameter / element diameter, p. 66
const STRAINER_DIA := 1.0 # strainer bell diameter / element diameter, p. 65


# own_pump false: the preset already draws its pump and strainer (CBR250RR twins), so only the filter and its feed are added.
static func build(model: Node3D, bore: float, own_pump: bool) -> void:
	var case_radius: float = model.crankcase_radius(model._spec)
	var traced: bool = model._oe_parts.get("oil_model") == "crossplane_inline_four" # its filter, pickup and drain have their places from photographs
	var pan := model.get_node("OilPan") as MeshInstance3D
	var pan_size: Vector3 = model.oil_pan_size(bore, case_radius, model._shaft_len) # the pump and galleries hang on the plain pan's size
	var pan_top: float = model._crank_y - case_radius
	var pan_bottom := pan_top - pan_size.y
	var alu: Material = pan.material_override
	var steel: Material = model._mat(Color(0.55, 0.57, 0.6), 0.45)
	var paper: Material = model._mat(Color(0.82, 0.74, 0.55), 0.85)
	var oil: Material = model._mat(Color(0.72, 0.49, 0.14), 0.5)
	var r := minf(FILTER_DIA_MM * 0.5 * Units.MM_TO_SCENE, pan_size.z * 0.16)
	var h := r * 2.0 * FILTER_ASPECT
	var pipe := bore * 0.022
	var filter: String = model._oe_parts.get("oil_filter", "left")
	var x: float = model._shaft_len * (0.16 if filter == "right" else -0.16)
	if filter == "center":
		x = 0.0
	var z := pan_size.z * (0.18 if filter == "center" else 0.28) # front half of the sump
	# Recessed up into the sump (p. 65), but never into the crank's sweep.
	var sweep: float = maxf(model._spec.counterweight_radius_m(), model._spec.web_arm_radius_m()) * Units.M_TO_SCENE
	var inner := maxf(z - r * 1.2, 0.0)
	var top: float = model._crank_y - sqrt(maxf(sweep * sweep - inner * inner, 0.0)) - 0.005
	top = maxf(top, pan_bottom)

	var has_filter: bool = filter != "omitted"
	var filter_at := Vector3(x, top - h * 0.5, z)
	if traced:
		filter_at = EngineR1M.build_filter(model)
	elif has_filter:
		_build_filter(model, filter_at, r, h, steel, paper)
	# Sump drain bolt beside the filter (p. 65).
	if not traced:
		var drain: MeshInstance3D = model._add_cyl(model, r * 0.22, pan_size.y * 0.35, Vector3(x + (r * 2.4 if x <= 0.0 else -r * 2.4), pan_bottom - pan_size.y * 0.1, -z), steel)
		drain.name = "SumpDrainBolt"
		drain.transform = pan.transform * Transform3D(Basis.IDENTITY, drain.position - Vector3(0, pan_top - pan_size.y * 0.5, 0)) # on the pan wherever it sits

	var filter_in := filter_at if traced else filter_at - Vector3(0, 0, r * 1.2 * 0.7)
	var pump_pos: Vector3
	if own_pump:
		# Strainer bell at the back of the sump, facing down, under the pump (p. 65, p. 66).
		var strainer_pos := Vector3(x, pan_bottom + pan_size.y * 0.3, -pan_size.z * 0.2)
		if traced: # down in the bowl
			strainer_pos = EngineR1M.point(model, EngineR1M.PICKUP)
		var bell: MeshInstance3D = model._add_cyl(model, r * STRAINER_DIA * 0.5, pan_size.y * 0.4, strainer_pos, steel)
		bell.name = "OilStrainer"
		(bell.mesh as CylinderMesh).bottom_radius = r * STRAINER_DIA
		model._inspection_shells.append(bell)
		pump_pos = Vector3(x, pan_top + bore * 0.08, -pan_size.z * 0.2)
		if traced:
			pump_pos = OilR1M.pump_position(model)
			OilR1M.build_pump_fittings(model, pump_pos, steel)
		var pump: MeshInstance3D = model._add_cyl(model, bore * 0.11, bore * 0.16, pump_pos, alu)
		pump.name = "OilPump"
		pump.rotation.z = PI / 2.0
		model._inspection_shells.append(pump)
		model._add_schematic_connection("OilStrainerPipe", strainer_pos, pump_pos, pipe * 1.6, steel)
		_build_pump_drive(model, bore, pump_pos, steel)
	else:
		pump_pos = (model.get_node("OilPumpHousing") as Node3D).position
	if has_filter:
		model._add_schematic_connection("OilPumpToFilter", pump_pos, filter_in, pipe, oil)

	# Filter centre to the main gallery under the crank, then up to every main bearing (p. 66).
	var gallery_y: float = model._crank_y - case_radius + pipe
	var gallery_z := z * 0.5
	if traced: # the gallery runs behind the cylinders and feeds the piston jets
		var at := OilR1M.gallery(model)
		gallery_y = at.x
		gallery_z = at.y
		OilR1M.build_jets(model, steel, oil)
	var up := Vector3(x, gallery_y, gallery_z)
	if traced: # filter to the cooler, and back from it to the gallery (parts/cooling_r1m.gd draws the lines outside)
		var castings: Transform3D = (model.get_node("R1MCastings") as Node3D).transform
		model._add_schematic_connection("OilToCooler", filter_at, castings * EngineR1M._at(EngineR1M.COOLER_OUT), pipe, oil)
		filter_at = castings * EngineR1M._at(EngineR1M.COOLER_BACK)
	if traced: # under the crank's sweep, then up behind it: a straight run crosses cylinder 2
		var low: float = model._crank_y - OilR1M.UNDER_CRANK_MM * Units.MM_TO_SCENE
		var run := [filter_at, Vector3(filter_at.x, low, filter_at.z * 0.5), Vector3(filter_at.x, low, gallery_z), Vector3(filter_at.x, gallery_y, gallery_z)]
		for i in 3:
			model._add_schematic_connection("OilFilterOutlet" if i == 0 else "OilFilterOutlet%d" % i, run[i], run[i + 1], pipe, oil)
	else:
		model._add_schematic_connection("OilFilterOutlet" if has_filter else "OilPumpToGallery", filter_at if has_filter else pump_pos, up, pipe, oil) # up the centre bolt
	if not own_pump:
		return
	var journals: Array = model._crank_node.journals
	var left := x
	var right := x
	for journal in journals:
		left = minf(left, journal.position.x)
		right = maxf(right, journal.position.x)
	if traced: # it passes all four cylinders
		left = minf(left, model._pin_x.min())
		right = maxf(right, model._pin_x.max())
	model._add_schematic_connection("OilMainGallery", Vector3(left, gallery_y, gallery_z), Vector3(right, gallery_y, gallery_z), OilR1M.GALLERY_DIA_MM * 0.5 * Units.MM_TO_SCENE if traced else pipe, oil)
	for i in journals.size():
		var journal: MeshInstance3D = journals[i]
		model._add_schematic_connection("OilMainFeed%d" % i, Vector3(journal.position.x, gallery_y, gallery_z),
			Vector3(journal.position.x, model._crank_y, -(journal.mesh as CylinderMesh).top_radius) if traced else Vector3(journal.position.x, model._crank_y - (journal.mesh as CylinderMesh).top_radius, 0.0), pipe, oil)
	# Head feed: along the crankcase wall and up the intake side of each bank (the exhaust is outboard) to the camshafts of its
	# first cylinder, so the pipe ends on a shaft (p. 66).
	var fed := {}
	var branch := Vector3.ZERO
	for i in model._cams.size():
		var cam: Node3D = model._cams[i].node
		var bank := cam.get_parent() as Node3D
		var key := [bank.transform.basis, model._cams[i].intake]
		if fed.has(key):
			continue
		fed[key] = true
		var cam_x: float = model._pin_x[model._cams[i].cyl]
		var intake_side := 1.0 if bank.transform.basis.get_euler().x < -0.001 else -1.0
		var base := Vector3(clampf(cam_x, left, right), gallery_y, gallery_z)
		var foot: Vector3 = bank.transform * Vector3(cam_x, model._crank_y, intake_side * case_radius)
		var riser: Vector3 = bank.transform * Vector3(cam_x, cam.position.y, intake_side * bore * 0.62)
		var at: Vector3 = bank.transform * Vector3(cam_x, cam.position.y, cam.position.z)
		if traced: # up into the foot of each cam's cap: a level run would cross the intake camshaft
			var rise: Vector3 = bank.transform.basis.y * Units.MM_TO_SCENE
			at = bank.transform * Vector3(cam_x, cam.position.y, cam.position.z + signf(cam.position.z) * CAP_FEED_MM * Units.MM_TO_SCENE)
			riser = at - rise * CAP_DROP_MM
			if cam.position.z < 0.0: # intake, behind: straight up from the gallery
				foot = bank.transform * Vector3(cam_x, model._crank_y, -case_radius)
				branch = riser
			else: # exhaust: off the intake riser and across between cylinders 1 and 2, under the intake camshaft
				var between: Vector3 = bank.transform.basis.x * (model._pin_x.max() - model._pin_x.min()) / 6.0 * (-1.0 if cam_x > 0.0 else 1.0)
				var run: Array[Vector3] = [branch, branch + between, riser + between, riser]
				for k in 3:
					model._add_schematic_connection("OilHeadGallery%d%s" % [i, ["", "b", "c"][k]], run[k], run[k + 1], pipe, oil)
				model._add_schematic_connection("OilCamFeed%d" % i, riser, at, pipe, oil)
				continue
		model._add_schematic_connection("OilHeadGallery%d" % i, base, foot, pipe, oil)
		model._add_schematic_connection("OilHeadRiser%d" % i, foot, riser, pipe, oil)
		model._add_schematic_connection("OilCamFeed%d" % i, riser, at, pipe, oil)


static func _build_filter(model: Node3D, at: Vector3, r: float, h: float, steel: Material, paper: Material) -> void:
	# Its own finish, so it reads against the grey sump: dark body like the R1M's can, bright fins (a colour choice, not sourced).
	var body: Material = Materials.named("dark")
	var bright: Material = Materials.named("alu")
	# Filter: a ribbed cup under the sump floor, the pleated element inside it, the centre bolt up through both (p. 65).
	var cup_r := r * 1.2
	var cup := Node3D.new()
	cup.name = "OilFilterHousing"
	cup.position = at
	model.add_child(cup)
	var wall: MeshInstance3D = model._add_cyl(cup, cup_r, h, Vector3.ZERO, body)
	wall.name = "OilFilterCup"
	model._covers.append(wall)
	var lid: MeshInstance3D = model._add_cyl(cup, r * COVER_DIA, h * 0.16, Vector3(0, -h * 0.58, 0), body)
	lid.name = "OilFilterCover"
	for i in 16:
		var a := TAU * i / 16.0
		var rib: MeshInstance3D = model._add_box(cup, Vector3(r * 0.75, h * 0.08, r * 0.09), Vector3(cos(a) * r * 0.9, -h * 0.68, -sin(a) * r * 0.9), bright)
		rib.name = "OilFilterFin%d" % i
		rib.rotation.y = a
	model._add_cyl(cup, r * 0.28, h * 0.18, Vector3(0, -h * 0.72, 0), bright).name = "OilFilterBolt"
	model._inspection_shells.append(model._add_cyl(cup, r * 0.2, h * 1.3, Vector3(0, h * 0.02, 0), steel)) # the hollow centre bolt, p. 65
	var element: MeshInstance3D = model._add_cyl(cup, r * 0.92, h * 0.86, Vector3.ZERO, paper)
	element.name = "OilFilterElement"
	model._inspection_shells.append(element)
	for i in 24:
		var a := TAU * i / 24.0
		var pleat: MeshInstance3D = model._add_box(element, Vector3(r * 0.1, h * 0.72, r * 0.06), Vector3(cos(a) * r * 0.93, 0, -sin(a) * r * 0.93), paper)
		pleat.name = "Pleat%d" % i
		pleat.rotation.y = a
	for end in [-1.0, 1.0]:
		model._add_cyl(element, r * 0.98, h * 0.07, Vector3(0, end * h * 0.43, 0), steel).name = "EndCap%d" % int(end)


# The pump turns only through this chain, from a sprocket on the mainshaft (p. 66).
static func _build_pump_drive(model: Node3D, bore: float, pump_pos: Vector3, steel: Material) -> void:
	# the gearbox stands upright while this model leans about the crank
	var crank := Vector3(0, model._crank_y, 0)
	var main := crank + Basis(Vector3.RIGHT, -deg_to_rad(model._spec.slant_deg)) * (GearboxModel.mainshaft_position(crank, model._spec) - crank)
	# Outboard of the gearbox end wall, on the clutch side, where p. 66 puts the pump chain.
	var x: float = GearboxModel.bearing_xs(model._spec).x - GearboxModel.BEARING_LENGTH * 0.5 - GearboxModel.CASE_WALL - bore * 0.06
	var sprocket_r := bore * 0.16
	var width := bore * 0.05
	var ends := [Vector3(x, pump_pos.y, pump_pos.z), Vector3(x, main.y, main.z)]
	for i in 2:
		var wheel := Node3D.new()
		wheel.name = "OilDriveSprocket%d" % i
		wheel.position = ends[i]
		model.add_child(wheel)
		if i == 0:
			model._add_cyl(wheel, sprocket_r, width, Vector3.ZERO, steel).rotation.z = PI / 2.0
		else: # rides on the mainshaft, which the clutch's pushrod runs through
			model._add_rod_eye(wheel, sprocket_r, GearboxModel.SHAFT_RADIUS, width, steel).rotation.z = PI / 2.0
		for t in 18:
			var a := TAU * t / 18.0
			var tooth: MeshInstance3D = model._add_box(wheel, Vector3(width, sprocket_r * 0.22, sprocket_r * 0.14),
				Vector3(0, cos(a), sin(a)) * sprocket_r * 1.06, steel)
			tooth.rotation.x = a
		model._oil_drive.append(wheel)
	model._add_schematic_connection("OilPumpShaft", pump_pos, ends[0], bore * 0.035, steel)
	var run: Vector3 = ends[1] - ends[0]
	var side := Vector3(0, -run.z, run.y).normalized() * sprocket_r * 1.1
	for s in [-1.0, 1.0]:
		model._add_schematic_connection("OilDriveChain%d" % int(s), ends[0] + side * s, ends[1] + side * s, bore * 0.018, steel)
