extends "res://dev/qa_five_day_continuous.gd"
## Inspect the fitted street from pavement height, then compare moving plates
## under a fixed lens so wind, actors and camera sway cannot pass as motion.
const Ads=preload("res://scripts/campaign/street_ads.gd")
const GLASS=["Umbrella","Laundry","Optician","Keys"]
const TRADE=["Noodles","Orange","Pizza","Parcel"]
const FILM=["Mirror","Portrait"]

func route():
	if not check(DisplayServer.get_name()!="headless","requires a live street render"): return
	await step(12)
	var map=c.map
	var host=map.get_node_or_null("StreetAds")
	if not check(host!=null and (GLASS+TRADE+FILM).all(func(k): return host.has_node(k+"/Enamel")),"ten local ads fitted"): return
	Ads.install(map)
	check(host.get_child_count()==10 and host.find_children("*","CollisionObject3D",true,false).is_empty(),"no extra targets or duplicate frames")
	var eye=Camera3D.new()
	map.add_child(eye)
	eye.cull_mask=p.camera.cull_mask & ~6
	eye.environment=p.camera.environment
	eye.current=true
	c.ui.hide(); game.hud.hide()
	var art={}
	for box in host.get_children():
		var face=box.get_node("Enamel")
		var key=str(box.name)
		art[key]=face.material_override
		var forward=box.global_basis.z
		var center=face.global_position
		var from=center+forward*.65
		var hit=map.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,center-forward*.18))
		if not hit.is_empty(): print("AD_BACKING ",key," ",map.get_path_to(hit.collider)," depth=",forward.dot(center-hit.position))
		check(not hit.is_empty() and forward.dot(center-hit.position)>.01 and forward.dot(center-hit.position)<.14,key+" secured to the surveyed facade")
		eye.global_position=center+forward*(4.1 if key!="Umbrella" else 5.8)+box.global_basis.x*.36
		eye.global_position.y=map.global_position.y+(2.14 if key=="Orange" else 1.71)
		eye.look_at(center)
		eye.fov=50.
		await process_frame; await process_frame
		await capture_endpoint(key)
	for key in GLASS+TRADE:
		var m=art[key]
		var sheet=Ads.GLASS_AFTER if key in GLASS else Ads.TRADE_AFTER
		check(m.shader==Ads.MOTION and m.get_shader_parameter("print_id")==(GLASS+TRADE).find(key) and m.get_shader_parameter("afterprint")==sheet,key+" matching alternate print")
		if key in GLASS: check(m.get_shader_parameter("ink")==Ads.INK,key+" second exposure")
	for key in FILM:
		check(art[key].get_shader_parameter("afterprint")==null,key+" still photograph")
	var saved=c.public
	c.public=saved.duplicate(true)
	c.public.five_day.event="D3-06"
	c.household_view.update()
	c.public=saved
	check(["Noodles","Pizza","Parcel"].all(func(k): return art[k].get_shader_parameter("backlight")==0.) and art.Orange.get_shader_parameter("backlight")>0.,"shop blackout respects the generator")
	check(art.Laundry.get_shader_parameter("backlight")==0. and art.Keys.get_shader_parameter("backlight")==0.,"unpowered plates lose light and motion")
	c.household_view.update()
	check(art.Laundry.get_shader_parameter("backlight")>0. and art.Keys.get_shader_parameter("backlight")>0.,"shop and hallway light restored")
	await press_check(eye,host)
	eye.queue_free(); p.camera.current=true
	c.ui.show(); game.hud.show()

func press_check(eye: Camera3D,host: Node3D):
	# Show the four live materials together. Take the extremes over a full
	# cycle, rather than depending on a particular shader clock at startup.
	eye.cull_mask=1<<18
	eye.position=Vector3(0,65,0)
	eye.rotation=Vector3.ZERO
	eye.projection=Camera3D.PROJECTION_ORTHOGONAL
	var span=root.get_texture().get_size()
	eye.environment=Environment.new()
	eye.environment.background_mode=Environment.BG_COLOR
	eye.environment.background_color=Color("111e20")
	eye.size=4.12*span.y/span.x
	for i in GLASS.size():
		var pane=MeshInstance3D.new()
		pane.mesh=QuadMesh.new()
		pane.mesh.size=Vector2(1.,1.5)
		pane.material_override=host.get_node(GLASS[i]+"/Enamel").material_override
		pane.layers=eye.cull_mask
		eye.add_child(pane)
		pane.position=Vector3(i-1.5,0,-2.)
	await process_frame; await process_frame
	var first: Image
	var change=[0,0,0,0]
	var elapsed=0.
	var sample=0
	while elapsed<13.:
		await RenderingServer.frame_post_draw
		var frame=root.get_texture().get_image()
		frame.resize(640,400,Image.INTERPOLATE_BILINEAR)
		if not first:
			first=frame
		else:
			for j in 4:
				var count=0
				for y in range(95,305):
					for x in range(j*155+15,j*155+160):
						var a=frame.get_pixel(x,y)
						var b=first.get_pixel(x,y)
						if absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)>.22: count+=1
				change[j]=maxi(change[j],count)
		if OS.get_environment("FLOOR_PROTOCOL_AD_PROOFS")=="1":
			var prefix=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_RESULT").get_basename()
			root.get_texture().get_image().save_webp(prefix+"-proof%02d.webp"%sample,true,.91)
		sample+=1
		var until=elapsed+.28
		while elapsed<until:
			await process_frame
			elapsed+=root.get_process_delta_time()
	for i in 4:
		check(change[i]>120,GLASS[i]+" visible movement: "+str(change[i]))
