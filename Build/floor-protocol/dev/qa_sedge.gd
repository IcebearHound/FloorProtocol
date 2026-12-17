extends SceneTree
## Compare the same authored island and sun before/after changing only
## the lawn. The walking route exercises the finished campaign scene.
const Garden=preload("res://scripts/campaign/courtyard_sedge.gd")
var cam=Camera3D.new()
var output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
var failures=0

func _initialize(): run.call_deferred()

func check(success: bool,what: String):
	if not success:
		push_error("FAIL "+what)
		failures+=1
	else: print("PASS ",what)

func capture(label: String,eye: Vector3,target: Vector3):
	cam.global_position=eye
	cam.look_at(target,Vector3.UP)
	for tick in 4: await process_frame
	await RenderingServer.frame_post_draw
	var image=root.get_texture().get_image()
	check(image.save_webp(output.path_join(label+".webp"),false,.96)==OK,"capture "+label)

func run():
	if output.is_empty(): quit(2); return
	DirAccess.make_dir_recursive_absolute(output)
	root.unfocusable=true
	var camera_env=Environment.new()
	camera_env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	camera_env.ambient_light_color=Color("a7b5d6")
	camera_env.ambient_light_energy=.47; camera_env.background_mode=Environment.BG_COLOR
	camera_env.background_color=Color("a4bed5")
	cam.environment=camera_env; cam.fov=65.
	root.add_child(cam); cam.current=true
	var sun=DirectionalLight3D.new(); sun.rotation_degrees=Vector3(-47,34,0)
	sun.light_color=Color("fff2d9"); sun.light_energy=1.86
	sun.shadow_enabled=true; sun.directional_shadow_max_distance=40.
	root.add_child(sun)
	var packed=load(preload("res://scripts/campaign/huaiyin_courtyard.gd").ADDITION)
	var scene=packed.instantiate()
	root.add_child(scene)
	var garden=scene.get_node("GardenLandscape")
	var records=garden.get_meta("plants")
	var before={}; var grass=0; var total=0; var leaves={}
	for row in records:
		if row.category=="grass": grass+=1
		leaves[row.category]=leaves.get(row.category,0)+1
	var batches=garden.get_node("PlantBatches")
	for tile in batches.get_children():
		if str(tile.name).get_slice("_",0) in ["Fern","Bush","Grass"]: before[tile]=tile.multimesh
		if str(tile.name).begins_with("Grass_1_"):
			total+=tile.multimesh.instance_count
	preload("res://scripts/campaign/foliage_stability.gd").apply(scene)
	scene.remove_meta("foliage_stability")
	var seat=garden.get_node("Bench_02")
	var at=seat.global_transform
	var solids=garden.find_children("*","CollisionObject3D",true,false)
	var eye=Vector3(-13.4,1.83,-.55)
	var beyond=Vector3(-13.34,.6,13.5)
	await capture("before",eye,beyond)
	await capture("iron-before",at*Vector3(1.2,1.5,-1.95),at*Vector3(0,.45,0))
	Garden.apply(garden)
	preload("res://scripts/campaign/foliage_stability.gd").apply(scene)
	var modified=garden.get_meta("sedge")
	check(modified.fans==total and modified.fans==grass*3 and total>100 and modified.banks>0,"all planting locations and soil beds converted")
	check(modified.ferns==leaves.fern and modified.hedges==leaves.shrub,"low canopy converted without losing plantings")
	var planters=preload("res://scripts/campaign/garden_plan.gd").ACCENTS.size()
	var potted=0; var filled=0
	for child in garden.get_children():
		if child is MeshInstance3D and child.mesh==Garden.shrub: potted+=1
		if child is MeshInstance3D and child.mesh is BoxMesh and child.mesh.size==Vector3(1.25,.25,1.25):
			if child.material_override is StandardMaterial3D and child.material_override.albedo_texture!=null: filled+=1
	check(filled==planters and potted==planters,"both isolated planters have soil and fronds (%d/%d)"%[filled,potted])
	var meshes={"Grass":Garden.fan,"Fern":Garden.fern,"Bush":Garden.shrub}
	var same=true; var lonely=false
	for tile in before:
		var old=before[tile]
		var batch=tile.multimesh
		if old==batch or old.mesh==batch.mesh or batch.mesh!=meshes[str(tile.name).get_slice("_",0)] or old.buffer!=batch.buffer: same=false
		if not is_zero_approx(old.get_instance_transform(0).origin.distance_to(batch.get_instance_transform(0).origin)): lonely=true
	check(same and not lonely,"per-instance transforms intact; original tile and mesh remain independently usable")
	check(Garden.fan.surface_get_array_len(0)==42,"14 opaque triangles per fan")
	check(garden.find_children("*","CollisionObject3D",true,false)==solids,"planters and seating retain surveyed collision")
	var units=garden.find_children("Casting","MeshInstance3D",true,false)
	check(units.size()==8 and seat.get_node("Casting").mesh==garden.get_node("Bench_05/Casting").mesh,"one shared assembly for six benches and another for both bins")
	await capture("iron",at*Vector3(1.2,1.5,-1.95),at*Vector3(0,.45,0))
	await capture("street",eye,beyond)
	await capture("edge",Vector3(-13.38,1.28,10.2),Vector3(-11.22,.26,11.7))
	await capture("close",Vector3(-12.36,1.04,10.42),Vector3(-11.8,.84,10.5))
	await capture("shrubs",Vector3(-12.85,1.18,10.39),Vector3(-11.5,.60,10.72))
	await capture("canopy",Vector3(-14.3,2.4,19.),Vector3(-31.4,.75,11.1))
	Garden.apply(garden)
	check(modified==garden.get_meta("sedge"),"repeat presentation reuses the same plot")
	print("SEDGE_QA ",modified," failures=",failures)
	quit(0 if failures==0 else 1)
