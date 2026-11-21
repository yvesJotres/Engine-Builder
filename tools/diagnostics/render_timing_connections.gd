extends SceneTree
func _init():
 var w=Node3D.new(); root.add_child(w)
 var env=WorldEnvironment.new(); env.environment=Environment.new()
 env.environment.background_mode=Environment.BG_COLOR; env.environment.background_color=Color(0.15,0.16,0.18)
 env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color=Color.WHITE; env.environment.ambient_light_energy=0.8
 w.add_child(env)
 var light=DirectionalLight3D.new(); light.rotation_degrees=Vector3(-35,-45,0); light.light_energy=1.5; w.add_child(light)
 var id="honda_cbr250rr"
 var args=OS.get_cmdline_user_args()
 if args.size()>0: id=str(args[0])
 var spec=EngineSpec.new()
 for key in Presets.PRESETS[id]: spec.set(key,Presets.PRESETS[id][key])
 var e=EngineModel.new(); w.add_child(e); e.build(spec,id); e.set_assembled_view(false)
 e._flywheel.visible=false
 var bank:Node3D=e._banks[0]
 var cam=Camera3D.new(); w.add_child(cam); cam.projection=Camera3D.PROJECTION_ORTHOGONAL
 await process_frame
 var chain:Dictionary=e._timing_chains[0]
 var lo=1e10; var hi=-1e10
 for p in chain.path:
  lo=minf(lo,p.x); hi=maxf(hi,p.x)
 var target:Vector3=bank.to_global(Vector3(chain.x,(lo+hi)*0.5,0))
 cam.size=(hi-lo)*1.35
 var eye=target+bank.global_basis.x.normalized()*6.0
 cam.look_at_from_position(eye,target,bank.global_basis.y.normalized()); cam.current=true
 for i in 20: await process_frame
 root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://tools/diagnostics/out/timing_%s.png" % id))
 print("TIMING lo=",lo," hi=",hi," target=",target)
 quit()
