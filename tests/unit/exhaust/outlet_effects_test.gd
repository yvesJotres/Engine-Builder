extends SceneTree

const Scene := preload("res://tools/diagnostics/exhaust_scene.gd")
const Effects := preload("res://scripts/exhaust/outlet_effects.gd")
const DT := 1.0/60.0
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", message)

func _init() -> void:
	await process_frame
	var samples := PackedFloat32Array([0.04, -0.03, 0.0, 0.08])
	check(is_equal_approx(Effects.outward_flow(samples),0.03), "integrate outgoing pulses")
	var fx := Effects.new()
	root.add_child(fx)
	for id in ["harley_sportster_883", "honda_cbr1000rrr_sp"]:
		var built := await Scene.build(self,id)
		var spec: EngineSpec = built.spec
		for node in built.exhaust.get_children():
			if node.name.begins_with("MufflerStrap") or node.name.begins_with("MufflerClamp"):
				var faces: PackedVector3Array = node.mesh.get_faces()
				for k in range(0,faces.size(),3):
					var hit = Geometry3D.ray_intersects_triangle(Vector3.UP,Vector3.DOWN,faces[k],faces[k+1],faces[k+2])
					check(hit == null, "external band must leave its centre open")
			if node.name.begins_with("Pipe_tailpipe") and "_Bore" in node.name:
				check(node.material_override is ShaderMaterial, "depth-shaded tail liner")
		fx.configure(built.layout, spec.ambient_temp_k)
		check(fx.outlets.size() == (2 if id == "harley_sportster_883" else 1), id+" outlet count")
		var sum := 0.0
		for outlet in fx.outlets:
			var pipe = built.layout.pipes[outlet.index]
			var axis: Vector3 = (pipe.pts[-1]-pipe.pts[-2]).normalized()
			check((-outlet.fume.global_basis.z).is_equal_approx(axis), "exit axis")
			check(outlet.flame.global_position.distance_to(pipe.pts[-1]) < 0.02, "flame at lip")
			check(not outlet.fume.emitting_now() and not outlet.flame.visible_now(), "reroute clears effects")
			sum += outlet.fraction
		check(is_equal_approx(sum,1.0), "flow split")
		var sim := EngineSim.new()
		sim.set_audio_layout(built.layout, spec.cylinders)
		var peak := 0.0
		for i in 120:
			sim.step(DT,spec,0.02,true,i < 75,true,false,1.0)
			fx.advance(DT,sim,spec,built.exhaust,0.02,false,sim.take_blowdown())
			peak = maxf(peak, fx.outlets[0].fume.density())
		print(id, " rpm ", sim.rpm, " peak mist ", peak)
		check(peak > 0.002, "real cold start produces mist")
		fx.pop(300.0)
		fx.set_paused(true)
		check(fx.outlets[0].fume._particles.speed_scale == 0.0, "pause stops particle motion")
		fx.set_paused(false)
		for outlet in fx.outlets:
			check(outlet.flame.visible_now(), "flash at each outlet")
			var f := outlet.fume
			var area := PI * pow(f._radius/Units.M_TO_SCENE, 2.0)
			var last := 0.0
			for speed in [2.0, 10.0, 40.0]:
				f.advance(DT,730,0.006,area*speed,1,300,296,101325,true,false)
				var launch: float = f._motion.get_shader_parameter("jet_speed")
				check(is_equal_approx(launch,speed*Units.M_TO_SCENE), "exit velocity Q/A")
				outlet.flame.set_conditions(0.5,5000,12000,600,f._speed)
				outlet.flame.pop(300)
				outlet.flame.update(DT)
				var front := -outlet.flame._mesh.position.z+outlet.flame._mesh.scale.z
				check(front > last, "faster flame at equal RPM and throttle")
				last = front
			f.advance(DT,730,0.006,-area,1,300,296,101325,true,false)
			check(not f.emitting_now(), "reverse flow cannot eject fumes")
			for i in 120:
				f.advance(DT, 1100,0.03,0.01,1,580,300,101325,true,false)
			print("hot: ", f.vapour(), " soot ", f.soot(), " heat ", f._heat)
			check(not f.emitting_now() and f._haze.visible, "hot clean gas refracts without smoke")
			for i in 120:
				f.advance(DT, 1100,0.03,0.01,0.62,580,300,101325,true,false)
			check(f.emitting_now() and f.soot() > 0.4, "rich soot")
			for i in 60:
				f.advance(DT, 300,0,0,99,520,300,101325,false,false)
			check(not f.emitting_now() and not f._haze.visible, "shutdown")
		built.world.free()
	fx.configure(ExhaustLayout.new(),300)
	check(fx.get_child_count() == 0, "no orphan plumes")
	fx.free()
	print("outlet_effects_test: ", "PASS" if not failures else "FAIL")
	quit(1 if failures else 0)
