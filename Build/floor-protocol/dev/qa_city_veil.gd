extends "res://dev/qa_field_instruments.gd"
## Measure one live camera, not two versions of the map. Save the exact
## pre-optical surfaces before the first StreetAir is bound. Compare the
## same furnished facades in both halves; only the veil should change.
const Budget=preload("res://scripts/campaign/huaiyin_render_budget.gd")
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
var rows=[]
var groups=[]
var enabled=true
var air: ShaderMaterial
var active_camera: Camera3D

func run():
	if DisplayServer.get_name()=="headless":
		quit(2)
		return
	node_added.connect(on_node)
	await super.run()

func on_node(n: Node):
	if n.name!="StreetAir" or not n is MeshInstance3D or not groups.is_empty(): return
	var map=n.get_parent().get_parent()
	groups=map.get_meta("city_air_groups",[])
	for group in groups:
		for mesh in group[1]:
			for s in mesh.get_surface_count(): rows.append([mesh,s,mesh.surface_get_material(s)])

func switch(on: bool):
	if on==enabled: return
	for r in rows: r[0].surface_set_material(r[1],r[3 if on else 2])
	air.set_shader_parameter("urban_veil",on)
	enabled=on

func read(tag: String,on: bool) -> Dictionary:
	switch(on)
	var cpu=[]; var gpu=[]
	var rid=root.get_viewport_rid()
	for i in 22:
		await process_frame
		if i<10: continue
		cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(rid))
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
	cpu.sort(); gpu.sort()
	var kind=Viewport.RENDER_INFO_TYPE_VISIBLE
	var calls=root.get_render_info(kind,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var triangles=root.get_render_info(kind,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
	await RenderingServer.frame_post_draw
	var image=root.get_texture().get_image()
	var name=tag+("-depth" if on else "-passes")
	print("OPTICS ",name," draws=",calls," primitives=",triangles," CPU=",cpu[6]," GPU=",gpu[6]," quality=",game.graphics_quality)
	if "--evidence" in OS.get_cmdline_user_args():
		check(image.save_webp(dir.path_join(name+".webp"),false,.97)==OK,"rendered "+name)
	return {"image":image,"draws":calls,"primitives":triangles}

func compare(tag: String,at: Vector3,toward: Vector3,fov: float):
	active_camera.global_position=c.ORIGIN+at
	active_camera.look_at(c.ORIGIN+toward)
	active_camera.fov=fov
	# Freeze shader TIME as well as gameplay: the wind moves the canopy
	# across the skyline between samples, including on an unchanged map.
	var scale_before=Engine.time_scale
	Engine.time_scale=0.
	var first=await read(tag,false)
	var second=await read(tag,true)
	Engine.time_scale=scale_before
	var a: Image=first.image; var b: Image=second.image
	var n=0; var total=0.; var outliers=0
	for x in range(0,a.get_width(),4):
		for y in range(0,a.get_height(),4):
			var d=a.get_pixel(x,y)-b.get_pixel(x,y)
			var error=maxf(absf(d.r),maxf(absf(d.g),absf(d.b)))
			n+=1; total+=error
			if error>.10: outliers+=1
	var mean=total/n; var tail=float(outliers)/n
	print("DIFF ",tag," mean=",mean," fraction over 0.1=",tail)
	check(mean<.012 and tail<.022,tag+" skyline, glass and haze")
	if tag=="street":
		check(second.draws<first.draws and second.primitives<first.primitives*.85,"street submits fewer calls and >15% less geometry")

func drill():
	node_added.disconnect(on_node)
	air=c.neighborhood_environment.air
	if not check(not rows.is_empty() and groups.size()==3 and air.get_shader_parameter("urban_veil")==true,"integrated veil on all three solid families"): return
	var mask: Texture2D=air.get_shader_parameter("urban_roofs")
	var image=mask.get_image()
	var equal=true; var good_order=true
	var elevations={}; var rooms={}
	for r in rows:
		var original=r[2]
		var m=r[0].surface_get_material(r[1]); r.append(m)
		equal=equal and original!=m and original.next_pass!=null and not m.next_pass
		if m is ShaderMaterial:
			equal=equal and m.shader==preload("res://shaders/walkup_brick.gdshader") and original.albedo_texture==m.get_shader_parameter("undercoat")
			equal=equal and original.normal_texture==m.get_shader_parameter("bedding") and original.uv1_scale==m.get_shader_parameter("uv_scale") and original.uv1_offset==m.get_shader_parameter("uv_offset")
			var key=m.get_shader_parameter("family")
			if m.get_shader_parameter("layer_kind")==1: rooms[key]=true
			else: elevations[key]=true
			# Retain this building's new albedo, curtains and UVs while
			# restoring the exact previous haze draw for the control view.
			var control=m.duplicate()
			control.next_pass=original.next_pass
			r[2]=control
		else:
			equal=equal and original.albedo_texture==m.albedo_texture and original.normal_texture==m.normal_texture and original.uv1_scale==m.uv1_scale
		if original.resource_name=="MI_Glass": good_order=good_order and m.render_priority<air.render_priority
	check(equal and good_order,"originals intact, UVs and textures shared, glazing before air")
	check([6,9,12].all(func(k):return rooms.has(k) and elevations.has(k)),"three native elevations and their actual room cards")
	var count=0; var covered=0
	for group in groups:
		var n=group[0]
		for i in n.multimesh.instance_count:
			var box: AABB=(c.map.global_transform.affine_inverse()*n.global_transform*n.multimesh.get_instance_transform(i))*group[2]
			var center=box.get_center()
			count+=1
			if image.get_pixel(int(center.x+1024.),int(center.z+1024.)).r*31.875>=box.end.y-.01: covered+=1
	print("ROOFS ",covered," / ",count)
	check(count==689 and covered==count,"complete city footprints")
	var old=game.graphics_quality
	for level in [0,1,2,old]:
		Budget.set_quality(c.map,level)
		check(rows.all(func(r):return r[0].surface_get_material(r[1])==r[3]),"quality changes cannot restore a duplicate pass: "+str(level))
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	await create_timer(.8).timeout
	active_camera=Camera3D.new()
	active_camera.environment=c.environment
	active_camera.far=p.camera.far; active_camera.near=p.camera.near
	active_camera.cull_mask=p.camera.cull_mask
	root.add_child(active_camera)
	var spot=c.Layout.home_point(c,"Visitor","HouseA")+Vector3(0,1.32,3.6)-c.ORIGIN
	var aim=c.targets.home_door.global_position+Vector3(2,0,16)-c.ORIGIN
	game.process_mode=Node.PROCESS_MODE_DISABLED
	active_camera.make_current()
	await compare("street",spot,aim,p.camera.fov)
	await compare("roofline",spot,aim+Vector3(0,2,0),26.)
	await compare("cross",spot+Vector3(0,.5,11),spot+Vector3(16,2,13),65.)
	await compare("high",Vector3(-61,26,-17),Vector3(60,4,98),64.)
	game.process_mode=Node.PROCESS_MODE_INHERIT
	c.model.data.five_day.history=Rules.catalog().keys().slice(0,Rules.catalog().keys().find("D2-04"))
	Rules.enter(c.model,"D2-04")
	c.five_day.initialize_event(); c.five_day.commit()
	await create_timer(.7).timeout
	game.process_mode=Node.PROCESS_MODE_DISABLED
	active_camera.make_current()
	await compare("rain",spot,aim,64.)
	active_camera.queue_free()
	p.camera.make_current()
	game.process_mode=Node.PROCESS_MODE_INHERIT
