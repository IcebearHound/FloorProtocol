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
	for i in 132: area("extra",Vector3.ZERO)
	await physics_frame; await physics_frame
	check(chapter.nearby_aim_keys(camera,2.)==chapter.targets.keys(),"a saturated overlap query falls back to all targets")
	chapter.free()
	print("AIM_CANDIDATES ",checks," checks ",failures," failures")
	quit(1 if failures else 0)
