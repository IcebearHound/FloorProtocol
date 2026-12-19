extends SceneTree
## Check the same real survey, buffers and camera on the two sides of
## the swap. No photos are pasted into the rendered scene.
const Garden=preload("res://scripts/campaign/courtyard_sedge.gd")
const Plan=preload("res://scripts/campaign/huaiyin_courtyard.gd")
const Stability=preload("res://scripts/campaign/foliage_stability.gd")
var output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
var cam=Camera3D.new()
var faults=0
var checks=0

func _initialize(): examine.call_deferred()

func check(ok: bool,why: String):
	checks+=1
	if ok: print("PASS ",why)
	else:
		faults+=1
		push_error("FAIL "+why)

func photo(tag: String,eye: Vector3,to: Vector3):
	cam.global_position=eye
	cam.look_at(to)
	for i in 5: await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_webp(output.path_join(tag+".webp"),false,.96)==OK,tag)

func examine():
	if output.is_empty(): quit(2); return
	var air=Environment.new()
	air.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color=Color("a7b5d6")
	air.ambient_light_energy=.47
	air.background_mode=Environment.BG_COLOR
	air.background_color=Color("a4bed5")
	cam.environment=air
	cam.fov=52.
	root.add_child(cam)
	cam.current=true
	var sun=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-47,34,0)
	sun.light_color=Color("fff2d9")
	sun.light_energy=1.86
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=40.
	root.add_child(sun)
	var pack=load(Plan.ADDITION)
	var scene=pack.instantiate()
	root.add_child(scene)
	var garden=scene.get_node("GardenLandscape")
	var source={}
	var at=Vector3.ZERO
	var all=0
	var tile_root=garden.get_node("PlantBatches")
	var trunks=garden.find_children("*","CollisionShape3D",true,false)
	for tile in tile_root.get_children():
		if not str(tile.name).begins_with("Tree_Type2__1_"): continue
		source[tile]=tile.multimesh
		all+=tile.multimesh.instance_count
		if tile.name=="Tree_Type2__1_-1_3":
			var mesh=tile.multimesh.mesh
			var b=mesh.get_aabb()
			var origin=b.get_center()
			origin.y=b.position.y
			at=tile.global_transform*tile.multimesh.get_instance_transform(0)*origin
	check(at!=Vector3.ZERO and all>0,"south walk has a surveyed evergreen")
	var point=Vector3(-12.55,1.74,30.86)
	await photo("before",point,at+Vector3.UP*3.33)
	Garden.apply(garden)
	var result=Stability.apply(scene)
	check(int(garden.get_meta("sedge").conifers)==all,"all existing evergreen placements")
	check(trunks==garden.find_children("*","CollisionShape3D",true,false),"physical cylinders unchanged")
	var mesh: ArrayMesh=load(Garden.CEDAR)
	check(mesh.get("_surfaces")[0].lods.size()==6 and mesh.get_meta("shoots")>900,"native draw levels and complete sprays")
	for tile in source:
		var batch=tile.multimesh
		var old=source[tile]
		if tile.name=="Tree_Type2__1_-1_3":
			print("CROWN ",[batch!=old,batch.mesh==mesh,batch.buffer==old.buffer,batch.mesh.get_aabb(),old.mesh.get_aabb(),mesh.custom_aabb,Stability.is_foliage(mesh),tile.material_override is ShaderMaterial,tile.visibility_range_end,batch.get_aabb(),old.get_aabb()])
		check(batch!=old and batch.mesh==mesh and batch.buffer==old.buffer and mesh.custom_aabb.is_equal_approx(old.mesh.get_aabb()) and mesh.custom_aabb.grow(.001).encloses(mesh.get_aabb()) and batch.get_aabb().is_equal_approx(old.get_aabb()) and not Stability.is_foliage(mesh) and tile.material_override is ShaderMaterial and tile.visibility_range_end==0,"survey and one opaque mesh: "+str(tile.name))
	var once=source.keys()[0].multimesh
	Garden.apply(garden)
	check(source.keys()[0].multimesh==once and result==Stability.apply(scene),"same shared batch after retry")
	await photo("after",point,at+Vector3.UP*3.33)
	await photo("bark",at+Vector3(.46,1.57,-.89),at+Vector3.UP*1.08)
	await photo("spray",at+Vector3(.46,1.67,-1.81),at+Vector3.UP*2.21)
	await photo("crown",at+Vector3(-3.7,1.59,1.3),at+Vector3.UP*4.96)
	await photo("return",at+Vector3(-12.6,1.64,7.),at+Vector3.UP*3.59)
	print("CEDAR_TEST render=",RenderingServer.get_current_rendering_method()," checks=",checks," failures=",faults," tiles=",source.size()," trees=",all," foot=",at," mapping=",garden.get_meta("sedge"))
	quit(0 if faults==0 else 1)
