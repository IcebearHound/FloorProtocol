extends "res://dev/qa_five_day_continuous.gd"
## Exercise the walking camera, not a second preview viewport.
func reach_contact(gaze):
	# Wait for eligibility only. Inspect the very first tick with camera ownership.
	for i in 95:
		if gaze.active: break
		await step()

func route():
	if not check(DisplayServer.get_name()!="headless","requires a live street render"): return
	Engine.time_scale=1.
	Engine.physics_ticks_per_second=60
	var host=c.map.get_node("StreetAds")
	var gaze=p.advert
	check(gaze.REACH.keys().all(func(k): return gaze.CUTS.has(k) and game.sound.samples.has(gaze.CUTS[k].sound)),"every reachable print has a loaded contact sound")
	var glass=host.get_node("Orange/Enamel")
	var art=glass.material_override
	gaze.wait=10.
	p.global_position=c.map.to_global(Vector3(7.,.8,-66.))
	p.velocity=Vector3.ZERO
	p.yaw=0.; p.pitch=0.
	await step(55)
	var eye=p.camera
	var start=eye.basis
	var field=eye.fov
	var pose=Vector2(p.yaw,p.pitch)
	if not check(gaze.quiet(p) and gaze.visible(p,glass),"clear view from pavement"): return
	var before=c.public
	c.public=before.duplicate(true)
	c.public.five_day.world.actors["test_pursuer"]={"chasing":true}
	check(not gaze.quiet(p),"an active pursuit vetoes the sighting")
	c.public=before
	var barrier=StaticBody3D.new()
	var shape=CollisionShape3D.new()
	shape.shape=BoxShape3D.new()
	barrier.add_child(shape)
	c.map.add_child(barrier)
	barrier.global_position=eye.global_position.lerp(glass.global_position,.5)
	await physics_frame; await physics_frame
	check(not gaze.visible(p,glass),"no close-up through solid cover")
	barrier.queue_free()
	p.yaw=PI
	gaze.wait=0.
	await step(14)
	check(not gaze.active,"no turn from behind the player")
	p.yaw=pose.x
	var lamp=art.get_shader_parameter("backlight")
	art.set_shader_parameter("backlight",0.)
	await step(15)
	check(not gaze.active,"no turn for a dark sign")
	art.set_shader_parameter("backlight",lamp)
	gaze.wait=.4
	var record=OS.get_environment("FLOOR_PROTOCOL_AD_PROOFS")=="1"
	if record: RenderingServer.frame_post_draw.connect(snapshot)
	await reach_contact(gaze)
	if not check(gaze.active and gaze.face==glass,"soda sign takes the lens"): return
	var aim=eye.global_position.direction_to(glass.global_position)
	var impact_fov=eye.fov
	check(gaze.elapsed==0. and gaze.seen.has("Orange"),"first tick counts as contact")
	check(-eye.global_basis.z.dot(aim)>.999 and impact_fov<field*.4,"first tick centered and zoomed on actual panel")
	check(is_equal_approx(art.get_shader_parameter("cue"),gaze.CONTACT_CUE),"shutter open and lunge at peak on entry")
	var width=gaze.CUTS.Orange.crop.z if game.horror_fx else 1.
	check(is_equal_approx(art.get_shader_parameter("contact_crop").z,width),"first tick uses full contact crop unless effects are off")
	check(gaze.ended.get_connections().size()==3,"prop, thump and glass all start on the cut")
	p.apply_mouse_look(Vector2(720,400))
	check(Vector2(p.yaw,p.pitch)==pose,"no accumulated look input")
	var feet=p.position
	Input.action_press("forward")
	if not record: await capture_endpoint("soda")
	# Capturing a real frame can advance the player by several ticks.
	await step(maxi(0,18-roundi(gaze.elapsed/DT)))
	Input.action_release("forward")
	check(p.position.distance_to(feet)<.04,"walking input cannot carry the player into the sign")
	check(gaze.ended.get_connections().size()==4,"one close breath follows the hit without retriggering it")
	await step(12)
	check(gaze.active and art.get_shader_parameter("contact_crop")==gaze.FULL,"print recedes instead of winding up a second time")
	check((impact_fov<eye.fov*.8)==(game.head_bob and game.horror_fx),"first-tick lens kick respects motion and effects options")
	await step(ceili(gaze.END/DT))
	if record: RenderingServer.frame_post_draw.disconnect(snapshot)
	check(not gaze.active and eye.basis.is_equal_approx(start) and is_equal_approx(eye.fov,field),"lens and heading returned")
	check(art.get_shader_parameter("cue")==-1. and gaze.wait>0.,"ambient animation resumed with a cooldown")
	check(art.get_shader_parameter("contact_crop")==gaze.FULL and gaze.ended.get_connections().is_empty(),"print and sound ownership released")
	gaze.wait=0.
	await step(20)
	check(not gaze.active,"same passer-by is never seized twice")
	p.global_position=c.map.to_global(Vector3(-47.,.8,-62.))
	p.velocity=Vector3.ZERO
	await reach_contact(gaze)
	check(gaze.active and gaze.face==host.get_node("Laundry/Enamel"),"independent second close-up at laundry")
	var hit=game.sound.effect_pool.filter(func(v): return v.playing and v.get_meta("sfx_key","")=="strike_guywire")
	check(hit.size()==1,"drum glass strikes on the first frame")
	if not record: await capture_endpoint("drum")
	c.paused=true
	await physics_frame; await physics_frame
	check(not gaze.active and is_equal_approx(eye.fov,field),"pause interrupts a close-up without leaving zoom behind")
	check(host.get_node("Laundry/Enamel").material_override.get_shader_parameter("contact_crop")==gaze.FULL and gaze.ended.get_connections().is_empty(),"pause clears the contact crop and cancels the remaining breath")
	check(hit.all(func(v):return not v.playing or v.get_meta("sfx_key","")!="strike_guywire"),"pause cuts the drum transient")
	c.paused=false
	for key in ["Keys","Umbrella","Parcel","Optician"]:
		var board=host.get_node(key+"/Enamel")
		var normal=board.global_basis.z
		var point=board.global_position+normal*4.5
		point.y=c.map.global_position.y+.85
		p.global_position=point
		p.velocity=Vector3.ZERO
		p.yaw=atan2(normal.x,normal.z)
		gaze.wait=.78
		await reach_contact(gaze)
		check(gaze.active and gaze.face==board,key+" reachable from public side")
		c.paused=true
		await physics_frame; await physics_frame
		c.paused=false

var frames=0
func snapshot():
	var prefix=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_RESULT").get_basename()
	var frame=root.get_texture().get_image()
	frame.convert(Image.FORMAT_RGB8)
	frame.resize(896,560,Image.INTERPOLATE_BILINEAR)
	frame.save_webp(prefix+"-%03d.webp"%frames,true,.87)
	frames+=1
