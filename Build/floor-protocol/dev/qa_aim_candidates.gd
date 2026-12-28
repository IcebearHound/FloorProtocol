extends SceneTree
## Exercise the HUD broad phase against a real physics space. No campaign save.
var checks=0
var failures=0

func _initialize(): call_deferred("run")

func check(ok: bool,label: String):
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",label)

func area(key: String,point: Vector3) -> Area3D:
	var node=Area3D.new()
	node.collision_layer=4; node.collision_mask=0
	node.set_meta("campaign_target",key)
	var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new()
	node.add_child(shape); node.position=point
	root.add_child(node)
	return node

func run():
	var chapter=preload("res://scripts/campaign/chapter_director.gd").new()
	var camera=Camera3D.new(); root.add_child(camera)
	var a=area("door",Vector3(12,0,0))
	var b=area("seat",Vector3.ZERO)
	var leaf=area("door",Vector3.ZERO)
	var hidden=area("hidden",Vector3.ZERO); hidden.collision_layer=0
	var far=area("shelf",Vector3(8,0,0))
	area("unregistered",Vector3.ZERO)
	area("seat",Vector3.ZERO)
	chapter.targets={"door":a,"seat":b,"shelf":far,"hidden":hidden}
	await physics_frame; await physics_frame
	check(chapter.nearby_aim_keys(camera,2.)==["door","seat"],"a moving leaf contributes its key, duplicates and inactive areas do not")
	var resizes=[0]
	chapter.aim_near_shape.changed.connect(func(): resizes[0]+=1)
	chapter.nearby_aim_keys(camera,4.6)
	var changed=resizes[0]
	for draw in 8: chapter.nearby_aim_keys(camera,4.6)
	check(changed>0 and resizes[0]==changed,"identical fractional reach does not resize the physics shape every draw")
	a.set_meta("interaction_peers",[a.get_path_to(leaf)])
	var eye=Vector3(2,0,0)
	check(chapter.Reach.may_be_near(a,eye,2.) and chapter.Reach.nearest(a,eye)==Vector3(.5,0,0),"the nearby leaf beats its distant fixed frame")
	var extra=Node3D.new(); leaf.add_child(extra); leaf.move_child(extra,0)
	leaf.get_child(1).shape.size=Vector3(2,1,1)
	check(chapter.Reach.nearest(a,eye)==Vector3(1,0,0),"live box size and child order are not cached")
	chapter.targets.erase("door"); chapter.targets.door=a
	check(chapter.nearby_aim_keys(camera,2.)==["seat","door"],"coincident surfaces follow the live registration order")
	check(chapter.nearby_aim_keys(camera,9.)==["seat","shelf","door"],"growing the query includes the far shelf in order")
	camera.position=Vector3(8,0,0)
	check(chapter.nearby_aim_keys(camera,2.)==["shelf"],"both pose and radius update on the same frame")
	camera.position=Vector3(20,0,0)
	check(chapter.nearby_aim_keys(camera,2.).is_empty(),"empty results do not keep prior hits")
	leaf.position=Vector3(12,0,0); camera.position=Vector3.ZERO
	await physics_frame; await physics_frame
	check(chapter.nearby_aim_keys(camera,2.)==["seat"],"a moving leaf leaves the selection without re-registration")
	check(not chapter.Reach.may_be_near(a,eye,2.) and chapter.Reach.nearest(a,eye)==Vector3(11,0,0),"the moved peer and its frame are both outside reach")
	for i in 132: area("extra",Vector3.ZERO)
	await physics_frame; await physics_frame
	check(chapter.nearby_aim_keys(camera,2.)==chapter.targets.keys(),"a saturated overlap query falls back to all targets")
	var knob=area("knob",Vector3(0.,1.3,-2.5))
	var cap=chapter.Reach.first_box(knob)
	cap.shape.size=Vector3(.8,.14,.2)
	knob.scale=Vector3(.5,1.,2.)
	knob.rotation.y=.76
	var left=-knob.global_basis.x.normalized()
	var along=knob.global_basis.z.normalized()
	var center=cap.global_position
	var axis=center+left*.275
	check(chapter.Reach.brushes(knob,axis+along*2.,axis-along,.078),"small miss is forgiven in real metres")
	check(not chapter.Reach.brushes(knob,axis+along*2.,axis-along,.059),"thin live box does not attract beyond its tolerance")
	check(not chapter.Reach.brushes(knob,center+along*2.,center+along*.46,.078),"a surface in front shortens the gesture")
	cap.shape.size.x=1.28
	check(chapter.Reach.brushes(knob,axis+along*2.,axis-along,.01),"a resized surface works without re-registration")
	cap.disabled=true
	check(not chapter.Reach.brushes(knob,axis+along*2.,axis-along,.078),"no invisible pull after pickup")
	chapter.free()
	print("AIM_CANDIDATES ",checks," checks ",failures," failures")
	quit(1 if failures else 0)
