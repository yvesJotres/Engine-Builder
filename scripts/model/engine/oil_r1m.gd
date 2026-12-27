extends RefCounted

# R1M oil parts that have their own reference: the main gallery behind the cylinders and the piston oil jets under it
# (Yamaha engine cutaway, Cycle World picture 16), and the oil pump on the water pump's axis.
# SOURCED from the photo: that they exist, the gallery behind the cylinders on the intake side, a sprung bolt under it holding a bent
# nozzle. ESTIMATE: every size and place, read off the photo against the 79 mm bore. INFERENCE: the pump shares the water pump's
# axis; no photo shows it. See docs/engine_block_references.md.

const EngineR1M := preload("res://scripts/model/engine/engine_r1m.gd")

const GALLERY_DIA_MM := 17.0
const GALLERY_BACK_MM := 66.0 # gallery centre, behind the cylinder axis
const GALLERY_BELOW_DECK_MM := 65.0
const JET_TIP_BACK_MM := 30.0
const UNDER_CRANK_MM := 82.0 # ESTIMATE: clears the counterweights' sweep
const PUMP_ACROSS_MM := -103.0 # just inboard of the water pump housing, which starts at -121


# The gallery's height above the crank and its z, in the engine model's frame. The jets' tips pass under the pistons at BDC.
static func gallery(model: Node3D) -> Vector2:
	var bore: float = model._spec.bore_mm * Units.MM_TO_SCENE
	var stroke: float = model._spec.stroke_mm * Units.MM_TO_SCENE
	var deck: float = model._crank_y + model._rod_len + stroke * 0.5 + model.PISTON_CROWN * bore
	return Vector2(deck - GALLERY_BELOW_DECK_MM * Units.MM_TO_SCENE, -GALLERY_BACK_MM * Units.MM_TO_SCENE)


static func _jet_tip_y(model: Node3D) -> float:
	var bore: float = model._spec.bore_mm * Units.MM_TO_SCENE
	var stroke: float = model._spec.stroke_mm * Units.MM_TO_SCENE
	return model._crank_y + model._rod_len - stroke * 0.5 - model.PISTON_SKIRT * bore - 8.0 * Units.MM_TO_SCENE


static func pump_position(model: Node3D) -> Vector3:
	var at: Vector3 = EngineR1M.point(model, EngineR1M.PUMP)
	at.x = PUMP_ACROSS_MM * Units.MM_TO_SCENE
	return at


static func build_jets(model: Node3D, steel: Material, oil: Material) -> void:
	var mm := Units.MM_TO_SCENE
	var g := gallery(model)
	var tip_y := _jet_tip_y(model)
	for i in model._pin_x.size():
		var x: float = model._pin_x[i]
		var seat := Vector3(x, g.x - 16.0 * mm, g.y) # the bolt under the gallery
		model._add_schematic_connection("OilJetFeed%d" % i, Vector3(x, g.x, g.y), seat, 3.0 * mm, oil)
		var bolt: MeshInstance3D = model._add_cyl(model, 6.5 * mm, 5.0 * mm, seat, steel)
		bolt.name = "OilJetBolt%d" % i
		model._inspection_shells.append(bolt)
		var elbow := Vector3(x, tip_y - 3.0 * mm, -44.0 * mm)
		model._add_schematic_connection("OilJetNozzle%d" % i, seat, elbow, 3.0 * mm, steel)
		model._add_schematic_connection("OilJetTip%d" % i, elbow, Vector3(x, tip_y, -JET_TIP_BACK_MM * mm), 2.0 * mm, steel)


# The relief valve on the pump body, and the shaft that carries on from the pump into the water pump.
static func build_pump_fittings(model: Node3D, pump_pos: Vector3, steel: Material) -> void:
	var mm := Units.MM_TO_SCENE
	var relief: MeshInstance3D = model._add_cyl(model, 7.0 * mm, 26.0 * mm, pump_pos + Vector3(0, -20.0 * mm, 0), steel) # its top seats in the pump body
	relief.name = "OilReliefValve"
	model._inspection_shells.append(relief)
	model._add_schematic_connection("WaterPumpDriveShaft", pump_pos, pump_pos + Vector3(-24.0 * mm, 0, 0), 5.0 * mm, steel)
