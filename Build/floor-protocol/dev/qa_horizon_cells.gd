extends "res://dev/qa_field_instruments.gd"
## Compare the same live view with and without the distant geometry.
## Each shot waits for the renderer to receive the visibility hierarchy.
const Budget=preload("res://scripts/campaign/huaiyin_render_budget.gd")
const Far=preload("res://scripts/campaign/horizon_cells.gd")
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
var pairs=[]
var viewer: Camera3D
var estate: Node3D

func toggle(on: bool):
	for row in pairs:
		row[1].visible=on
		row[0].visibility_parent=row[2] if on else NodePath()

func shot_stats(tag: String) -> Dictionary:
	var cpu=[]; var gpu=[]
	var rid=root.get_viewport_rid()
	for tick in 24:
		await process_frame
		if tick<11: continue
		cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(rid))
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
	cpu.sort(); gpu.sort()
	var kind=Viewport.RENDER_INFO_TYPE_VISIBLE
	var draws=root.get_render_info(kind,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var faces=root.get_render_info(kind,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
	await RenderingServer.frame_post_draw
	var image=root.get_texture().get_image()
	print("HORIZON ",tag," draws=",draws," primitives=",faces," CPU=",cpu[6]," GPU=",gpu[6])
	if "--evidence" in OS.get_cmdline_user_args(): image.save_webp(dir.path_join(tag+".webp"),false,.95)
	return {"calls":draws,"faces":faces,"image":image}

func compare(tag: String,body: Vector3,toward: Vector3,angle: float):
	viewer.global_position=estate.to_global(body)
	viewer.look_at(estate.to_global(toward))
	viewer.fov=angle
	# Freeze shader TIME as well as gameplay: the wind moves the canopy
	# across the skyline between samples, including on an unchanged map.
	var scale_before=Engine.time_scale
	Engine.time_scale=0.
	toggle(false)
	var before=await shot_stats(tag+"-near")
	toggle(true)
	var after=await shot_stats(tag+"-ring")
	Engine.time_scale=scale_before
	var n=0; var total=0.; var tail=0
	for y in range(1,before.image.get_height(),4):
		for x in range(1,before.image.get_width(),4):
			var rgb=before.image.get_pixel(x,y)-after.image.get_pixel(x,y)
			var delta=maxf(absf(rgb.r),maxf(absf(rgb.g),absf(rgb.b)))
			n+=1; total+=delta
			if delta>.10: tail+=1
	print("SILHOUETTE ",tag," mean=",total/n," fraction over .1=",float(tail)/n)
	check(total/n<.012 and float(tail)/n<.022,tag+" roof lines and daylight survive")
	if tag=="street" or tag=="overview":
		check(after.faces<before.faces*.90 and after.calls<before.calls,tag+" sends fewer groups and over ten percent less geometry")

func drill():
	var street=c.map.get_node("Backdrop/ContinuousNeighborhood")
	var band=street.get_node_or_null("Horizon")
	if not check(is_instance_valid(band) and band.get_child_count()>0,"distance set mounted"): return
	var count=0; var matched=true; var aabb=true
	var fronts={}
	var clockwork=c.neighborhood_environment.lamps.brick_windows
	for proxy in band.get_children():
		var cell=street.get_node(NodePath(proxy.name))
		var route=cell.get_path_to(proxy)
		pairs.append([cell,proxy,route])
		var copy=proxy.multimesh
		var mesh=copy.mesh
		var facade=proxy.material_override
		var parent=c.map.get_node(cell.get_meta("spatial_chunk_source"))
		var family=Far.Brick.SERIES.get(str(parent.name))
		if facade and facade in clockwork and facade.get_shader_parameter("family")==family and facade.get_shader_parameter("layer_kind")==2:
			fronts[family]=fronts.get(family,0)+copy.instance_count
		count+=copy.instance_count
		matched=matched and cell.visibility_parent==route and copy.buffer==cell.multimesh.buffer and cell.global_transform==proxy.global_transform
		aabb=aabb and cell.get_aabb().is_equal_approx(proxy.get_aabb()) and mesh.surface_get_array_index_len(0)<=80
		aabb=aabb and proxy.visibility_range_begin-Far.MARGIN-cell.get_aabb().size.length()*.5>=Far.NEAREST-.1
	print("BLOCKS ",band.get_child_count()," cells ",count," sites")
	check(count==689 and matched,"every elevation uses the correct instance transforms")
	check(fronts=={6:233,9:223,12:233},"all 689 distant proxies share the street clock and their own facade layout")
	check(aabb,"culling volumes match, no near corners get a distant roof")
	var old=game.graphics_quality
	for quality in [0,1,2,old]:
		Budget.set_quality(c.map,quality)
		check(pairs.all(func(r): return r[0].visibility_parent==r[2] and r[0].multimesh.buffer==r[1].multimesh.buffer),"same cells after quality "+str(quality))
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	estate=c.map.get_node("Buildings/HouseA")
	viewer=Camera3D.new()
	viewer.environment=c.environment
	viewer.near=p.camera.near; viewer.far=p.camera.far; viewer.cull_mask=p.camera.cull_mask
	root.add_child(viewer)
	await create_timer(.55).timeout
	game.process_mode=Node.PROCESS_MODE_DISABLED
	viewer.make_current()
	await compare("street",Vector3(-1.65,1.84,8.93),Vector3(1,1.6,21),p.camera.fov)
	await compare("overview",Vector3(-55,27,11),Vector3(71,7,94),73.)
	await compare("narrow",Vector3(-55,21,11),Vector3(71,19,94),19.)
	await compare("glass",Vector3(2.,2.2,3.09),Vector3(.5,1.71,5.82),p.camera.fov)
	game.process_mode=Node.PROCESS_MODE_INHERIT
	c.model.data.five_day.history=Rules.catalog().keys().slice(0,Rules.catalog().keys().find("D2-04"))
	Rules.enter(c.model,"D2-04")
	c.five_day.initialize_event()
	c.five_day.commit()
	await create_timer(.67).timeout
	game.process_mode=Node.PROCESS_MODE_DISABLED
	viewer.make_current()
	await compare("night",Vector3(-5,12,17),Vector3(98,12,52),54.)
	viewer.queue_free()
	p.camera.make_current()
	game.process_mode=Node.PROCESS_MODE_INHERIT
