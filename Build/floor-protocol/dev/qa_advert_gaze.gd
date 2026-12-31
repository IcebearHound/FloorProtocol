extends "res://dev/qa_five_day_continuous.gd"
## Exercise the walking camera, not a second preview viewport.
func approach_print(board: MeshInstance3D,distance: float=2.5):
	# Let the capsule settle before aiming the walking lens from eye height.
	p.advert.wait=2.
	var point=board.global_position+board.global_basis.z*distance
	point.y=c.map.global_position.y+.85
	p.global_position=point
	p.velocity=Vector3.ZERO
	await step(45)
	await aim(board)
	p.advert.wait=0.

func reach_contact(gaze):
	# Inspect the very first tick with camera ownership after a sustained look.
	for i in ceili((gaze.DWELL+.5)/DT):
		if gaze.active: break
		await step()

func route():
	if not check(DisplayServer.get_name()!="headless","requires a live street render"): return
	Engine.time_scale=1.
	Engine.physics_ticks_per_second=60
	var host=c.map.get_node("StreetAds")
	var gaze=p.advert
	check(gaze.CUTS.size()==11 and gaze.CUTS.values().all(func(cut): return game.sound.samples.has(cut.sound)),"all eleven prints have a loaded contact sound")
	var glass=host.get_node("Orange/Enamel")
	var art=glass.material_override
	var long_look=ceili((gaze.DWELL+.25)/DT)
	await approach_print(glass,5.)
	await step(long_look)
	check(not gaze.active and not gaze.seen.has("Orange") and not gaze.visible(p,glass),"even a centred stare from across the pavement is safe")
	await approach_print(glass)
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
	check(not gaze.visible(p,glass),"no turn through solid cover")
	barrier.queue_free()
	p.yaw=pose.x+PI
	gaze.wait=0.
	await step(14)
	check(not gaze.active and not gaze.visible(p,glass),"no turn from behind the player")
	p.yaw=pose.x
	var lamp=art.get_shader_parameter("backlight")
	art.set_shader_parameter("backlight",0.)
	await step(15)
	check(not gaze.active and not gaze.visible(p,glass),"no turn for a dark sign")
	art.set_shader_parameter("backlight",lamp)
	gaze.wait=0.
	var glance=ceili(gaze.DWELL*.65/DT)
	await step(glance)
	check(gaze.watching==glass and not gaze.active and not gaze.seen.has("Orange") and p.free_look_presented and eye.basis.is_equal_approx(start) and is_equal_approx(eye.fov,field),"a short look leaves the walking lens alone")
	check(gaze.ended.get_connections().is_empty() and art.get_shader_parameter("cue")==-1.,"no contact sound or shutter during the look")
	# Just outside the narrow print, still well inside the screen.
	p.apply_mouse_look(Vector2(-deg_to_rad(15.)/game.sensitivity,0.))
	await step(2)
	check(not gaze.visible(p,glass) and gaze.watching==null,"looking beside the frame breaks the gaze")
	p.yaw=pose.x
	await step(glance)
	check(not gaze.active and not gaze.seen.has("Orange") and gaze.ended.get_connections().is_empty(),"two short looks do not add up")
	p.global_position+=glass.global_basis.z*1.
	await step(2)
	check(gaze.watching==null,"leaving close range cancels the look")
	p.global_position-=glass.global_basis.z*1.
	# Aim inside the frame but away from its centre: a centred start would
	# also pass if the turn were missing or snapped straight to the print.
	p.yaw+=deg_to_rad(7.)
	pose=Vector2(p.yaw,p.pitch)
	await step(ceili(gaze.DWELL/DT)-1)
	check(not gaze.active and not gaze.seen.has("Orange") and gaze.ended.get_connections().is_empty(),"stepping away requires a fresh uninterrupted look")
	var origin=eye.global_position
	var facing=-eye.global_basis.z
	var towards=origin.direction_to(glass.global_position)
	var offset=facing.angle_to(towards)
	check(offset>deg_to_rad(5.) and gaze.watching==glass,"off-centre gaze still lands on the print")
	var record=OS.get_environment("FLOOR_PROTOCOL_AD_PROOFS")=="1"
	if record: RenderingServer.frame_post_draw.connect(snapshot)
	await reach_contact(gaze)
	if not check(gaze.active and gaze.face==glass,"soda sign takes the lens"): return
	check(gaze.elapsed==0. and gaze.seen.has("Orange"),"first tick counts as contact")
	check((-eye.global_basis.z).is_equal_approx(facing) and is_equal_approx(eye.fov,field),"no snap or zoom on entry")
	check(is_equal_approx(art.get_shader_parameter("cue"),gaze.CONTACT_CUE),"shutter opens on entry")
	check(gaze.ended.get_connections().size()==3,"prop, thump and glass all start on the cut")
	p.apply_mouse_look(Vector2(720,400))
	check(Vector2(p.yaw,p.pitch)==pose,"no accumulated look input")
	var feet=p.position
	Input.action_press("forward")
	await step(roundi(gaze.TURN*.5/DT))
	var remaining=(-eye.global_basis.z).angle_to(towards)
	check(remaining>offset*.25 and remaining<offset*.75 and is_equal_approx(eye.fov,field),"turn eases in at walking FOV")
	if not record: await capture_endpoint("soda")
	# Capturing a real frame can advance the player by several ticks.
	await step(maxi(0,18-roundi(gaze.elapsed/DT)))
	Input.action_release("forward")
	check(p.position.distance_to(feet)<.04,"walking input cannot carry the player into the sign")
	check(gaze.ended.get_connections().size()==4,"one close breath follows the hit without retriggering it")
	await step(12)
	check(gaze.active and (-eye.global_basis.z).angle_to(towards)<.002,"the turn settles on the sign")
	check(eye.global_position.distance_to(origin)<.005 and is_equal_approx(eye.fov,field),"no push-in or FOV change while centred")
	await step(maxi(0,roundi(((gaze.RELEASE+gaze.END)*.5-gaze.elapsed)/DT)))
	remaining=(-eye.global_basis.z).angle_to(towards)
	check(remaining>offset*.25 and remaining<offset*.75 and is_equal_approx(eye.fov,field),"turn eases back without zoom")
	await step(ceili((gaze.END-gaze.elapsed)/DT)+2)
	if record: RenderingServer.frame_post_draw.disconnect(snapshot)
	check(not gaze.active and (-eye.global_basis.z).is_equal_approx(facing) and is_equal_approx(eye.fov,field),"original view returned")
	check(art.get_shader_parameter("cue")==-1. and gaze.wait>0. and gaze.ended.get_connections().is_empty(),"ambient animation resumes with a cooldown and no lingering audio")
	gaze.wait=0.
	await step(long_look)
	check(not gaze.active,"same passer-by is never seized twice")
	c.model.finish_hand()
	var saved=c.State.new()
	if not check(saved.load_game(c.model.save_path),"read the actual contact save"): return
	var token=c.member_tokens[p.peer_id]
	if not check(saved.data.get("advert_seen",{}).get(token,{})=={"Orange":true} and not saved.public_view().has("advert_seen"),"only the owner's completed sighting persists"): return
	if not check(saved.restore_checkpoint(),"rewind the actual pre-contact checkpoint"): return
	if not check(saved.data.get("advert_seen",{}).get(token,{})=={"Orange":true},"retry remembers a sighting made after the checkpoint"): return
	gaze.reset(p,saved.data.advert_seen[token])
	await step(long_look)
	check(not gaze.active and gaze.ended.get_connections().is_empty() and gaze.watching==null,"no second lens or sound after restoring the same identity")
	await approach_print(host.get_node("Laundry/Enamel"))
	await reach_contact(gaze)
	check(gaze.active and gaze.face==host.get_node("Laundry/Enamel"),"independent second sighting at laundry")
	var hit=game.sound.effect_pool.filter(func(v): return v.playing and v.get_meta("sfx_key","")=="strike_guywire")
	check(hit.size()==1,"drum glass strikes on the first frame")
	if not record: await capture_endpoint("drum")
	c.paused=true
	await physics_frame; await physics_frame
	check(not gaze.active and is_equal_approx(eye.fov,field),"pause interrupts the turn at walking FOV")
	check(host.get_node("Laundry/Enamel").material_override.get_shader_parameter("cue")==-1. and gaze.ended.get_connections().is_empty(),"pause releases the print and cancels the remaining breath")
	check(hit.all(func(v):return not v.playing or v.get_meta("sfx_key","")!="strike_guywire"),"pause cuts the drum transient")
	c.paused=false
	for key in ["Keys","Umbrella","Parcel","Optician"]:
		var board=host.get_node(key+"/Enamel")
		await approach_print(board)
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
