extends SceneTree

# Samples the actual cam polygon against the finite tappet cylinders through a cycle.
# Exit 1 indicates penetration over 0.1 mm; this diagnostic currently exposes an unresolved lift-profile mismatch.
# Run with an optional preset id after --. Samples are not an exact triangle/cylinder collision proof.
func _init():
 var id="kawasaki_zx25r"
 var args=OS.get_cmdline_user_args()
 if args.size()>0: id=str(args[0])
 assert(Presets.PRESETS.has(id))
 var s=EngineSpec.new()
 for k in Presets.PRESETS[id]: s.set(k,Presets.PRESETS[id][k])
 var e=EngineModel.new(); root.add_child(e); e.build(s,id)
 await process_frame
 var worst=0.0; var hits=0
 for angle in range(0,720,3):
  e.update_crank(float(angle))
  for ci in e._cams.size():
   var cam:Node3D=e._cams[ci].node
   var lobes=cam.find_children("*","CSGPolygon3D",false,false)
   for side in 2:
    var v:Dictionary=e._valves[ci*2+side]
    var bucket:MeshInstance3D=v.node.get_node("ValveTappet")
    var lobe:CSGPolygon3D=lobes[side]
    var xf=bucket.global_transform.affine_inverse()*lobe.global_transform
    for point in lobe.polygon:
     for depth in [0.0,-lobe.depth]:
      var p:Vector3=xf*Vector3(point.x,point.y,depth)
      if Vector2(p.x,p.z).length()<bucket.mesh.top_radius and absf(p.y)<bucket.mesh.height*0.5:
       hits+=1
       worst=maxf(worst,bucket.mesh.height*0.5-p.y)
 print(id," finite tappet sampled collisions ",hits," max penetration mm ",worst/Units.MM_TO_SCENE)
 e.free()
 quit(1 if worst > 0.001 else 0)
