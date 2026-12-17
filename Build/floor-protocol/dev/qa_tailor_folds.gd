extends SceneTree
## Render the factory models at inspection range, including the underside.
const Factory=preload("res://scripts/held_prop_factory.gd")
const Hand=preload("res://scripts/field_hand.gd")
var checks=0
var failures=0
var dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")

func _initialize(): call_deferred("run")

func check(ok: bool,line: String):
	checks+=1
	if not ok:
		failures+=1
		push_error(line)

func run():
	if dir.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	var stage=Node3D.new(); root.add_child(stage)
	var camera=Camera3D.new(); stage.add_child(camera)
	camera.position=Vector3(0,.2,.64); camera.near=.015; camera.fov=35.
	camera.look_at(Vector3.ZERO)
	var room=Environment.new(); camera.environment=room
	room.background_mode=Environment.BG_COLOR; room.background_color=Color("252628")
	room.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	room.ambient_light_color=Color("ccdff0"); room.ambient_light_energy=.46
	var key=DirectionalLight3D.new();stage.add_child(key)
	key.light_color=Color("ffe2c6"); key.light_energy=1.85
	key.rotation=Vector3(-1.1,-.68,-.2)
	var items=[]
	for name in ["dirty_sheet","cloth"]:
		var model=Factory.create(name,null)
		stage.add_child(model);items.append(model)
		var body=model.get_child(0)
		check(body is MeshInstance3D and body.mesh.get_surface_count()==2,"woven item and fasteners")
		check(body.mesh.surface_get_material(0).albedo_texture.resource_path.ends_with("clinic_linen.png"),"cotton warp")
		check(body.mesh.surface_get_material(1).albedo_texture.resource_path.ends_with("old_brass.png"),"metal press studs")
		check(model.get_node("Washer04").material_override.albedo_texture.resource_path.ends_with("washer_stub.png"),"detachable claim print")
		var arrays=body.mesh.surface_get_arrays(0)
		var verts=arrays[Mesh.ARRAY_VERTEX]
		var uv=arrays[Mesh.ARRAY_TEX_UV]
		var finite=uv.size()==verts.size()
		var base=1.
		for i in verts.size():
			if not verts[i].is_finite() or not uv[i].is_finite() or uv[i].x>.43:finite=false;break
			if absf(verts[i].x)<.017 and absf(verts[i].z)<.017: base=minf(base,verts[i].y)
		check(finite,"all vertices use the unprinted area")
		var hand=Hand.SUPPORTS[name][0]
		print("SEAT ",name," support=",hand," actual=",base," size=",body.get_aabb()," points=",verts.size())
		check(absf(base-hand)<.002,"lower layer meets the grip")
		check(body.get_aabb().size.y<.117 and body.get_aabb().size.x<.327,"folds fit existing palm and tote")
		model.position.x=-.167 if name=="dirty_sheet" else .117
	for pose in ["top","side","under"]:
		for item in items:
			item.rotation=Vector3(1.03 if pose=="top" else .185 if pose=="side" else -1.65,.2 if pose=="top" else -.19,.02)
		for j in 6:await process_frame
		await RenderingServer.frame_post_draw
		var shot=root.get_texture().get_image()
		check(shot.save_webp(dir.path_join(pose+".webp"),false,.95)==OK,"save "+pose)
	print("FOLDS_END checks=",checks," failures=",failures)
	quit(1 if failures else 0)
