extends RefCounted

# Wet-sump oil parts: filter, strainer, pump with its chain drive, and the oil passages.
# Layout and proportions follow the Honda CBR250R/RR (MC14) manual: exploded view p. 65, lubrication diagram p. 66.
# ESTIMATES: every size is a ratio read off those drawings and scaled to the drawn sump. Other bikes reuse the MC14 layout.
# See docs/engine_block_references.md.

const GearboxModel := preload("res://scripts/model/bike/gearbox_model.gd")

const FILTER_DIA_MM := 64.0 # element diameter; unverified listings run 64-69 mm
const FILTER_ASPECT := 0.8 # element height / diameter, p. 65
const COVER_DIA := 1.5 # filter cover diameter / element diameter, p. 65
const STRAINER_DIA := 1.0 # strainer bell diameter / element diameter, p. 65


# own_pump false: the preset already draws its pump and strainer (CBR250RR twins), so only the filter and its feed are added.
static func build(model: Node3D, bore: float, own_pump: bool) -> void:
	var case_radius: float = model.crankcase_radius(model._spec)
	var pan := model.get_node("OilPan") as MeshInstance3D
	var pan_size := pan.get_aabb().size
	var pan_bottom := pan.position.y - pan_size.y * 0.5
	var alu: Material = pan.material_override
	var steel: Material = model._mat(Color(0.55, 0.57, 0.6), 0.45)
	var paper: Material = model._mat(Color(0.82, 0.74, 0.55), 0.85)
	var oil: Material = model._mat(Color(0.72, 0.49, 0.14), 0.5)
	var r := minf(FILTER_DIA_MM * 0.5 * Units.MM_TO_SCENE, pan_size.z * 0.2)
	var h := r * 2.0 * FILTER_ASPECT
	var pipe := bore * 0.022
	var x: float = -model._shaft_len * 0.16
	var z := pan_size.z * 0.28 # front half of the sump
	# Recessed up into the sump (p. 65), but never into the crank's sweep.
	var sweep: float = maxf(model._spec.counterweight_radius_m(), model._spec.web_arm_radius_m()) * Units.M_TO_SCENE
	var inner := maxf(z - r * 1.12, 0.0)
	var top: float = model._crank_y - sqrt(maxf(sweep * sweep - inner * inner, 0.0)) - 0.005
	top = maxf(top, pan_bottom)

	# Filter: a ribbed cup under the sump floor, the pleated element inside it, the centre bolt up through both (p. 65).
	var cup_r := r * 1.12
	var cup := Node3D.new()
	cup.name = "OilFilterHousing"
	cup.position = Vector3(x, top - h * 0.5, z)
	model.add_child(cup)
	var wall: MeshInstance3D = model._add_cyl(cup, cup_r, h, Vector3.ZERO, alu)
	wall.name = "OilFilterCup"
	model._covers.append(wall)
	var lid: MeshInstance3D = model._add_cyl(cup, r * COVER_DIA, h * 0.16, Vector3(0, -h * 0.58, 0), alu)
	lid.name = "OilFilterCover"
	for i in 16:
		var a := TAU * i / 16.0
		var rib: MeshInstance3D = model._add_box(cup, Vector3(r * 0.75, h * 0.08, r * 0.09), Vector3(cos(a) * r * 0.9, -h * 0.68, -sin(a) * r * 0.9), alu)
		rib.name = "OilFilterFin%d" % i
		rib.rotation.y = a
	model._add_cyl(cup, r * 0.28, h * 0.18, Vector3(0, -h * 0.72, 0), steel).name = "OilFilterBolt"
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
	# Sump drain bolt beside the filter (p. 65).
	var drain: MeshInstance3D = model._add_cyl(model, r * 0.22, pan_size.y * 0.35, Vector3(x + r * 2.4, pan_bottom - pan_size.y * 0.1, -z), steel)
	drain.name = "SumpDrainBolt"

	var filter_in := Vector3(x, top - h * 0.5, z - cup_r * 0.7)
	var pump_pos: Vector3
	if own_pump:
		# Strainer bell at the back of the sump, facing down, under the pump (p. 65, p. 66).
		var strainer_pos := Vector3(x, pan_bottom + pan_size.y * 0.3, -pan_size.z * 0.2)
		var bell: MeshInstance3D = model._add_cyl(model, r * STRAINER_DIA * 0.5, pan_size.y * 0.4, strainer_pos, steel)
		bell.name = "OilStrainer"
		(bell.mesh as CylinderMesh).bottom_radius = r * STRAINER_DIA
		model._inspection_shells.append(bell)
		pump_pos = Vector3(x, pan.position.y + pan_size.y * 0.5 + bore * 0.08, -pan_size.z * 0.2)
		var pump: MeshInstance3D = model._add_cyl(model, bore * 0.11, bore * 0.16, pump_pos, alu)
		pump.name = "OilPump"
		pump.rotation.z = PI / 2.0
		model._inspection_shells.append(pump)
		model._add_schematic_connection("OilStrainerPipe", strainer_pos, pump_pos, pipe * 1.6, steel)
		_build_pump_drive(model, bore, pump_pos, steel)
	else:
		pump_pos = (model.get_node("OilPumpHousing") as Node3D).position
	model._add_schematic_connection("OilPumpToFilter", pump_pos, filter_in, pipe, oil)

	# Filter centre to the main gallery under the crank, then up to every main bearing (p. 66).
	var gallery_y: float = model._crank_y - case_radius + pipe
	var gallery_z := z * 0.5
	var up := Vector3(x, gallery_y, gallery_z)
	model._add_schematic_connection("OilFilterOutlet", Vector3(x, top - h * 0.5, z), up, pipe, oil) # up the centre bolt
	if not own_pump:
		return
	var journals: Array = model._crank_node.journals
	var left := x
	var right := x
	for journal in journals:
		left = minf(left, journal.position.x)
		right = maxf(right, journal.position.x)
	model._add_schematic_connection("OilMainGallery", Vector3(left, gallery_y, gallery_z), Vector3(right, gallery_y, gallery_z), pipe, oil)
	for i in journals.size():
		var journal: MeshInstance3D = journals[i]
		model._add_schematic_connection("OilMainFeed%d" % i, Vector3(journal.position.x, gallery_y, gallery_z),
			Vector3(journal.position.x, model._crank_y - (journal.mesh as CylinderMesh).top_radius, 0.0), pipe, oil)
	# Head feed: from the gallery end up the front of each bank, then across to every camshaft (p. 66).
	for i in model._cams.size():
		var cam: Node3D = model._cams[i].node
		var bank := cam.get_parent() as Node3D
		var at: Vector3 = bank.transform * Vector3(right, cam.position.y, cam.position.z)
		var riser: Vector3 = bank.transform * Vector3(right, cam.position.y, bore * 0.62)
		model._add_schematic_connection("OilHeadRiser%d" % i, Vector3(right, gallery_y, gallery_z), riser, pipe, oil)
		model._add_schematic_connection("OilCamFeed%d" % i, riser, at, pipe, oil)


# The pump turns only through this chain, from a sprocket on the mainshaft (p. 66).
static func _build_pump_drive(model: Node3D, bore: float, pump_pos: Vector3, steel: Material) -> void:
	var main := GearboxModel.mainshaft_position(Vector3(0, model._crank_y, 0), model._spec)
	var x: float = GearboxModel.bearing_xs(model._spec).x
	var sprocket_r := bore * 0.16
	var width := bore * 0.05
	var ends := [Vector3(x, pump_pos.y, pump_pos.z), Vector3(x, main.y, main.z)]
	for i in 2:
		var wheel := Node3D.new()
		wheel.name = "OilDriveSprocket%d" % i
		wheel.position = ends[i]
		model.add_child(wheel)
		model._add_cyl(wheel, sprocket_r, width, Vector3.ZERO, steel).rotation.z = PI / 2.0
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
