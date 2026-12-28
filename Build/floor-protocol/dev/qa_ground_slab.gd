extends "res://dev/qa_field_instruments.gd"
## Every shot comes from the same game instance, including all live target
## collisions and shadow casters. Only the five-face tile mesh changes.
const Stamp=preload("res://scripts/campaign/ground_slab.gd")
const Batches=preload("res://scripts/campaign/city_detail_batches.gd")
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
var pairs=[]
var saved_faces=0
var estate: Node3D
var viewer: Camera3D

func survey() -> bool:
	var nodes=c.map.get_node("Ground").find_children("*","MultiMeshInstance3D",true,false)
	var total=0
	var target=0
	var surfaces={}
	var exact=true
	for n in nodes:
		if not n.is_visible_in_tree() or not n.multimesh: continue
		var mass: MultiMesh=n.multimesh
		var path=str(n.get_meta("spatial_chunk_source",str(c.map.get_path_to(n))))
		if not path.begins_with("Ground/Ground_"): continue
		if not n.material_override is ShaderMaterial or n.material_override.shader!=Stamp.COAT: continue
		target+=mass.instance_count
		var mesh=mass.mesh
		if not mesh.has_meta("source_tile"): continue
		var source=mesh.get_meta("source_tile")
		surfaces[n.material_override]=true
		var run=Batches.variant(mass,source,mass.buffer)
		total+=mass.instance_count
		pairs.append([n,run,mass])
		exact=exact and Stamp.matches(source) and Stamp.matches(mesh)==false
		exact=exact and run.buffer==mass.buffer and run.instance_count==mass.instance_count
		exact=exact and mesh.surface_get_array_index_len(0)==30 and mesh.get_aabb().is_equal_approx(source.get_aabb())
	print("GROUND_MODULES ",total," / ",target," sheets=",surfaces.size()," groups=",pairs.size())
	check(exact,"top, skirts, bounds, all original transforms and no second replacement")
	return check(total>12000 and total==target and surfaces.size()>=6,"apply only to all visible v6 plots")

func shot(tag: String,on: bool) -> Dictionary:
	for pair in pairs: pair[0].multimesh=pair[2] if on else pair[1]
	var rid=root.get_viewport_rid()
	var cpu=[]; var gpu=[]
	for k in 30:
		await process_frame
		if k<15: continue
		cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(rid))
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
	cpu.sort(); gpu.sort()
	var faces=0; var calls=0
	for kind in [Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_TYPE_SHADOW]:
		faces+=root.get_render_info(kind,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		calls+=root.get_render_info(kind,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	await RenderingServer.frame_post_draw
	var image=root.get_texture().get_image()
	print("SLAB ",tag," on=",on," calls=",calls," faces=",faces," CPU=",cpu[7]," GPU=",gpu[7])
	if "--evidence" in OS.get_cmdline_user_args():
		image.save_webp(dir.path_join(tag+("-slabs" if on else "-survey")+".webp"),false,.97)
	return {"faces":faces,"calls":calls,"image":image}

func difference(tag: String,before: Dictionary,after: Dictionary) -> bool:
	var n=0; var total=0.; var tail=0
	for y in range(1,before.image.get_height(),4):
		for x in range(1,before.image.get_width(),4):
			var rgb=before.image.get_pixel(x,y)-after.image.get_pixel(x,y)
			var delta=maxf(absf(rgb.r),maxf(absf(rgb.g),absf(rgb.b)))
			n+=1; total+=delta
			if delta>.10: tail+=1
	print("GROUND_DIFF ",tag," mean=",total/n," over .1=",float(tail)/n," fewer faces=",before.faces-after.faces)
	return total/n<.004 and float(tail)/n<.006

func compare(tag: String,at: Vector3,toward: Vector3):
	viewer.global_position=estate.to_global(at)
	viewer.look_at(estate.to_global(toward))
	var before=await shot(tag,false)
	var after=await shot(tag,true)
	check(difference(tag,before,after),"preserve shading, extent, apertures: "+tag)
	check(after.calls<=before.calls+4,"no new batches: "+tag)
	saved_faces+=before.faces-after.faces

func drill():
	if not survey(): return
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	estate=c.map.get_node("Buildings/HouseA")
	viewer=Camera3D.new(); viewer.environment=c.environment
	viewer.near=p.camera.near; viewer.far=p.camera.far; viewer.fov=p.camera.fov; viewer.cull_mask=p.camera.cull_mask
	root.add_child(viewer)
	await create_timer(.55).timeout
	game.process_mode=Node.PROCESS_MODE_DISABLED
	viewer.make_current()
	var old=Engine.time_scale
	Engine.time_scale=0.
	var resolve=root.scaling_3d_mode
	var scale=root.scaling_3d_scale
	var temporal=root.use_taa
	if resolve==Viewport.SCALING_3D_MODE_FSR2 or temporal:
		# Do not mistake the temporal sample sequence for a mesh change.
		# Record the same-camera A/A delta, then compare native samples.
		viewer.global_position=estate.to_global(Vector3(2.,2.2,3.09))
		viewer.look_at(estate.to_global(Vector3(3.32,1.71,6.18)))
		var original=await shot("resolve-a",false)
		var same=await shot("resolve-b",false)
		difference("unchanged-resolve",original,same)
		var fitted=await shot("resolve-c",true)
		difference("replacement-resolve",same,fitted)
		root.use_taa=false
		root.scaling_3d_mode=Viewport.SCALING_3D_MODE_BILINEAR
		root.scaling_3d_scale=1.
	await compare("glazing",Vector3(2.,2.2,3.09),Vector3(3.32,1.71,6.18))
	await compare("threshold",Vector3(-1.65,1.85,8.93),Vector3(-.3,.04,14.))
	await compare("low",Vector3(10.28,.52,12.45),Vector3(15.92,.06,6.52))
	await compare("compound",Vector3(-53,91,42),Vector3(2,.02,8))
	Engine.time_scale=old
	game.process_mode=Node.PROCESS_MODE_INHERIT
	c.model.data.five_day.history=Rules.catalog().keys().slice(0,Rules.catalog().keys().find("D2-04"))
	Rules.enter(c.model,"D2-04")
	c.five_day.initialize_event()
	c.five_day.commit()
	await create_timer(.73).timeout
	game.process_mode=Node.PROCESS_MODE_DISABLED
	viewer.make_current()
	Engine.time_scale=0.
	await compare("rain",Vector3(-4,3.8,16),Vector3(18,.11,19))
	Engine.time_scale=old
	check(saved_faces>160000,"reduce visible and shadow geometry across the five shots")
	root.scaling_3d_mode=resolve
	root.scaling_3d_scale=scale
	root.use_taa=temporal
	viewer.queue_free(); p.camera.make_current()
	game.process_mode=Node.PROCESS_MODE_INHERIT
