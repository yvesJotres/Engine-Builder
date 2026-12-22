extends SceneTree

# The cam layout option (spec.cam_layout): dohc is today's drawing, sohc puts one camshaft per bank on the centreline.
# This checks the structure, not cam-to-follower contact: the SOHC lever dimensions are ESTIMATE (see SOHC_PIVOT_VALVE).
# Valve timing and lift must not depend on the layout, and a preset's sourced hardware (the V4's desmodromic dimensions) must
# not leak into a layout it was not sourced for.
# Run: godot --headless -s tests/unit/engine/cam_layout_test.gd (exit code 1 on failure)

const PRESETS := ["honda_cbr1000rrr_sp", "ducati_panigale_v4", "honda_cbr150r", "yamaha_mt07"]

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _build(id: String, layout: String) -> EngineModel:
	var spec := EngineSpec.new()
	var preset: Dictionary = Presets.PRESETS[id]
	for key in preset:
		spec.set(key, preset[key])
	spec.cam_layout = layout
	var model := EngineModel.new()
	root.add_child(model)
	model.build(spec, id)
	return model


func _count(model: Node, prefix: String) -> int:
	var n := 0
	var stack: Array = [model]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node.name.begins_with(prefix):
			n += 1
		stack.append_array(node.get_children())
	return n


func _init() -> void:
	await process_frame
	for id in PRESETS:
		var dohc := _build(id, "dohc")
		var sohc := _build(id, "sohc")
		await process_frame
		var cyl: int = dohc._spec.cylinders
		check(_count(dohc, "SharedCamshaft") == 0, "%s: dohc draws no shared shaft" % id)
		check(_count(sohc, "SharedCamshaft") == cyl, "%s: sohc draws one shared camshaft per cylinder (%d)" % [id, _count(sohc, "SharedCamshaft")])
		check(_count(dohc, "Camshaft") == 2 * cyl and _count(sohc, "Camshaft") == 2 * cyl, "%s: both layouts keep the intake/exhaust cam bookkeeping (2 per cylinder)" % id)
		check(_count(sohc, "CamBearing") == _count(dohc, "CamBearing") / 2, "%s: sohc draws half the cam bearings" % id)
		# every sohc cam node sits on the bank centreline; the exhaust lobes are level with the intake lobes
		for i in sohc._cams.size():
			check(is_zero_approx(sohc._cams[i].node.position.z), "%s: sohc cam %d is on the bank centreline" % [id, i])
		for i in range(0, sohc._cams.size(), 2):
			check(is_equal_approx(sohc._cams[i].node.position.y, sohc._cams[i + 1].node.position.y), "%s: sohc intake and exhaust cams share a height" % id)
		# a sohc engine uses rockers (finger followers) and never a desmodromic closer or a preset's sourced hardware
		check(not sohc._desmodromic(), "%s: sohc is not desmodromic" % id)
		check(sohc._finger_followers(), "%s: sohc uses finger/rocker followers" % id)
		check(is_equal_approx(sohc._valves.size(), dohc._valves.size()), "%s: the valve count does not depend on the layout" % id)
		# timing and lift are the preset's, not the layout's
		for lobe_check in [0.0, 120.0, 400.0]:
			check(is_equal_approx(Cylinder.valve_lift(dohc._spec, true, lobe_check), Cylinder.valve_lift(sohc._spec, true, lobe_check)), "%s: intake lift at %.0f deg does not depend on the layout" % [id, lobe_check])
		dohc.queue_free()
		sohc.queue_free()
		await process_frame
	# OHV: block cams, a lifter + pushrod + rocker per valve, no overhead cam, no bucket and no finger follower
	for id in PRESETS:
		var ohv := _build(id, "ohv")
		await process_frame
		var cyl: int = ohv._spec.cylinders
		var valves: int = ohv._valves.size()
		check(_count(ohv, "SharedCamshaft") == 0, "%s: ohv draws no shared head camshaft" % id)
		check(_count(ohv, "BlockCamshaft") == 2 * cyl, "%s: ohv draws a block camshaft per valve group (%d)" % [id, _count(ohv, "BlockCamshaft")])
		check(_count(ohv, "OhvLifter") == valves and _count(ohv, "OhvPushrod") == valves and _count(ohv, "OhvRocker") == valves, "%s: ohv has a lifter, pushrod and rocker per valve (%d valves)" % [id, valves])
		check(_count(ohv, "ValveTappet") == 0 and _count(ohv, "FingerFollower") == 0, "%s: ohv has no bucket tappet or finger follower" % id)
		check(_count(ohv, "CamBearingSupport") == 0, "%s: a block cam has no support post up to the head" % id)
		check(not ohv._desmodromic() and not ohv._finger_followers(), "%s: ohv is not desmodromic and uses no finger follower" % id)
		for c in ohv._cams:
			check(c.node.position.y < float(ohv._valves[0].seat), "%s: ohv cam %d is below the valve seats, in the block" % [id, ohv._cams.find(c)])
		# the valve travels the rocker ratio times as far as the lifter, at the crank angle of maximum lift
		var best_deg := 0.0
		var best_lift := -1.0
		for deg in range(0, 720, 10):
			var lift: float = Cylinder.valve_lift(ohv._spec, true, float(deg))
			if lift > best_lift:
				best_lift = lift
				best_deg = float(deg)
		ohv.update_crank(best_deg)
		var v: Dictionary = ohv._valves[0]
		var rise: float = v.ohv.lifter.position.y - float(v.ohv.lifter_y)
		var travel: float = (v.rest - v.node.position).length()
		check(rise > 0.0, "%s: the lifter rises at peak lift (%.4f)" % [id, rise])
		check(absf(travel - EngineModel.OHV_RATIO * rise) < 1e-4, "%s: the valve travels the rocker ratio times the lifter rise (%.4f vs %.4f)" % [id, travel, EngineModel.OHV_RATIO * rise])
		check(v.ohv.rocker.basis.get_rotation_quaternion().angle_to((v.ohv.get("frame", Basis.IDENTITY) as Basis).get_rotation_quaternion()) > 0.01, "%s: the rocker has turned at peak lift" % id)
		ohv.queue_free()
		await process_frame
	# the Panigale's desmodromic hardware belongs to its DOHC layout only
	var v4 := _build("ducati_panigale_v4", "dohc")
	check(v4._desmodromic(), "ducati_panigale_v4: dohc keeps its sourced desmodromic hardware")
	v4.queue_free()
	print("RESULT: " + ("FAIL" if _fails > 0 else "PASS"))
	quit(1 if _fails > 0 else 0)
