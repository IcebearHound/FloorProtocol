extends SceneTree
const Chest=preload("res://scripts/campaign/fitting_chest.gd")
const Metal=preload("res://scripts/campaign/workshop_metal.gd")
var checks=0
var failures=0
var output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
var eye: Camera3D
var chest: Node3D
var clicks=0
func spatial(key: String,at: Vector3,db: float):
	clicks+=1
	check(key=="case_clasp" and at.is_equal_approx(chest.global_position) and db<0.,"sound is at the case, not the player")

func check(ok: bool,title: String):
	checks+=1
	if not ok: failures+=1; push_error(title)

func photo(key: String,offset: Vector3,to: Vector3,fov: float):
	if output.is_empty() or DisplayServer.get_name()=="headless": return
	eye.global_position=chest.to_global(offset)
	eye.fov=fov
	eye.look_at(chest.to_global(to))
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_webp(output.path_join(key+".webp"),true,.94)==OK,key)

func _initialize(): call_deferred("run")
func run():
	var lot=Node3D.new(); lot.position=Vector3(3000,0,200)
	root.add_child(lot)
	var floor_body=StaticBody3D.new()
	var slab=CollisionShape3D.new(); slab.shape=BoxShape3D.new(); slab.shape.size=Vector3(3,.13,3)
	floor_body.add_child(slab)
	lot.add_child(floor_body); floor_body.position=Chest.DECK-Vector3.UP*.814
	var stamp=MeshInstance3D.new(); stamp.mesh=BoxMesh.new(); stamp.mesh.size=slab.shape.size
	var ground=StandardMaterial3D.new(); ground.albedo_color=Color("403d37"); stamp.material_override=ground
	floor_body.add_child(stamp)
	eye=Camera3D.new(); eye.environment=Environment.new(); eye.environment.background_mode=Environment.BG_COLOR
	eye.environment.background_color=Color("161b23")
	eye.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	eye.environment.ambient_light_color=Color("a0b1c9"); eye.environment.ambient_light_energy=.35
	lot.add_child(eye)
	var fill=DirectionalLight3D.new(); fill.rotation_degrees=Vector3(-47,39,0); fill.light_energy=.76; fill.shadow_enabled=true
	lot.add_child(fill)
	await physics_frame; await physics_frame
	chest=Chest.new(); chest.set_up(lot,Chest.DECK)
	chest.sync(false,520.); await physics_frame; await physics_frame
	var frame=chest.get_node("Trestle")
	var drawer=chest.parts.multimesh
	check(absf(frame.get_aabb().position.y+.749)<.001,"ferrules rest on site, not nominal floor")
	check(frame.mesh.get_surface_count()<=4 and not chest.work_light.shadow_enabled,"batched worn enamel, one local light")
	var span=0
	for mesh in [frame.mesh,chest.lid.get_node("Lid").mesh,drawer.mesh]:
		span+=mesh.get_faces().size()/3
	print("DOOR_MESH unique triangles=",span)
	check(span<18500,"shared workshop budget")
	check(drawer.instance_count==4 and drawer.mesh==Metal.build("repair_stock"),"four of the actual inventory parts, one set of solids")
	for i in drawer.instance_count:
		# The dummy renderer does not store instance buffers. Test the authored
		# transforms here and read back the submitted ones on a display.
		var tr=Chest.cradle(i)
		if DisplayServer.get_name()!="headless":
			check(drawer.get_instance_transform(i).is_equal_approx(tr),"instance in proper slot")
			tr=drawer.get_instance_transform(i)
		var sleeve=tr*drawer.mesh.get_aabb()
		check(absf(sleeve.position.y)<.0004 and sleeve.end.y<Chest.HINGE.y,"kit %d seated"%i)
		check(absf(sleeve.get_center().x)>.094 and absf(sleeve.get_center().z)>.057,"fits in own well")
		check(tr.basis.z.dot(Vector3.UP)>.99,"release springs face up")
	check(chest.parts.visible and chest.lid.rotation.x<-.3 and chest.work_light.visible,"unclaimed at first visit")
	check(chest.lid.get_node("Etching").material_override.albedo_texture==Chest.SCHEME,"printed copy is attached to lid")
	var p=chest.to_global(Vector3(0,-.18,.9))
	var hit=chest.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p,chest.global_position,1))
	check(hit.get("collider")==chest.blocker and chest.blocker.get_meta("campaign_target")=="five_repair_crate","can aim at the stand, cannot walk through it")
	await photo("ready",Vector3(.52,.85,1.04),Vector3(0,-.13,0),46)
	await photo("diagram",Vector3(-.14,.64,.43),Vector3(0,.099,-.055),31)
	chest.sync(true,520.13,self)
	check(not chest.parts.visible and not chest.work_light.visible and chest.lid.rotation.x>Chest.OPEN and chest.lid.rotation.x<PI/2.,"contents leave, lid follows")
	check(not chest.blocker.has_meta("campaign_target"),"no collection prompt on spent case")
	chest.sync(true,520.66,self)
	check(is_equal_approx(chest.lid.rotation.x,PI/2.),"lid rests shut")
	await photo("spent",Vector3(.29,.74,.72),Vector3(0,-.079,0),36)
	chest.sync(true,3.,self)
	check(chest.opening==0. and not chest.parts.visible,"reload after purchase never shows spare parts")
	chest.sync(false,2.,self)
	check(chest.parts.visible and chest.opening==1. and chest.work_light.visible,"earlier checkpoint restores original four")
	chest.sync(true,2.,self)
	chest.sync(true,3.,self)
	check(clicks==1,"no impact on pause, time jump or reloading a spent case")
	lot.free()
	print("DOOR_CASE checks=",checks," failures=",failures)
	quit(1 if failures else 0)
