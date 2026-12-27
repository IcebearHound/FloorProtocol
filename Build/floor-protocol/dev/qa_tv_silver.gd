extends "res://dev/qa_five_day_continuous.gd"
## Use a real D1-01 bedroom. Moving just the inspection camera must move the
## sash across the set without ever turning it on or opening a new viewport.
var lens: Camera3D

func plate(at: Vector3,tag: String) -> Vector2:
	await process_frame; await process_frame
	await capture_endpoint(tag)
	var frame=root.get_texture().get_image()
	var total=0.; var centre=0.; var high=0.
	for y in range(-10,11):
		for x in range(-22,23):
			var point=lens.unproject_position(at+Vector3(0,.022*y,x*.022))
			var colour=frame.get_pixelv(Vector2i(point)).get_luminance()
			var energy=maxf(0.,colour-.067)
			total+=energy
			centre+=energy*x*.022
			high=maxf(high,colour)
	var moment=centre/maxf(total,.001)
	print("GLASS ",tag," centre=",moment," high=",high)
	return Vector2(moment,high)

func route():
	if not check(DisplayServer.get_name()!="headless","requires a renderer"): return
	var tv=c.five_day.tv
	var home=c.map.get_node("Buildings/HouseA")
	var lights=c.home_lighting
	var memory=lights.memory
	if not check(tv.bindings.size()==4 and tv.last_signal=="off" and is_instance_valid(memory),"four idle sets fitted"): return
	check(tv.viewport.render_target_update_mode==SubViewport.UPDATE_DISABLED,"off is not a live programme")
	for b in tv.bindings:
		var ink=b.material
		var key=tv.silver.ROOMS[b.node.name]
		var edge=memory.mirrors[key[1]]
		check(b.node.get_active_material(b.surface)==ink and not ink.get_shader_parameter("powered"),"physical idle glass: "+str(b.node.name))
		check(ink.get_shader_parameter("frame_a").is_equal_approx(edge.centre),"sash registration: "+key[1])
		check(ink.get_shader_parameter("wear")==tv.silver.WEAR and tv.silver.WEAR.get_image().has_mipmaps(),"minified print on "+str(b.node.name))
		check(ink.get_shader_parameter("lamplit")==bool(lights.fixtures[lights.PREFIX+key[0]].on),"observes switch "+key[0])
	var west=tv.screens.filter(func(s):return s.name=="TV_03_001")[0]
	var at=west.node.to_global(west.point)
	var uv=home.to_local(at)
	var rod=memory.mirrors.west.centre
	var slope=(uv.z-rod.z)/(uv.x-rod.x)
	var ui=c.ui.visible; var hud=game.hud.visible
	await capture_endpoint("first-look")
	lens=Camera3D.new(); c.map.add_child(lens)
	lens.cull_mask=p.camera.cull_mask & ~6; lens.current=true; lens.fov=45
	c.ui.hide(); game.hud.hide()
	var axis=home.global_basis*Vector3.BACK
	for screen in tv.screens:
		var focus=screen.node.to_global(screen.point)
		lens.global_position=focus+screen.front*1.49+Vector3.UP*.16
		lens.look_at(focus)
		await process_frame
		await capture_endpoint("shelf-"+screen.name)
	lens.global_position=at+1.29*(west.front+axis*(slope-.19))
	lens.look_at(at)
	var left=await plate(at,"silver-left")
	lens.global_position+=axis*(1.29*.38)
	lens.look_at(at)
	var right=await plate(at,"silver-right")
	if not c.Household.evening(c.public):
		check(left.y>.11 and right.y>.11,"moving highlights separate from dark blue glass")
		check(right.x-left.x>.13,"the same window slides on the pane as the eye crosses the room")
	check(tv.last_signal=="off" and tv.viewport.render_target_update_mode==SubViewport.UPDATE_DISABLED,"inspection never starts the programme")
	lens.queue_free(); p.camera.current=true
	c.ui.visible=ui; game.hud.visible=hud
	await step(3)
