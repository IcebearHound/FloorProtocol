extends "res://dev/qa_hallway_hud.gd"
## D1 shoulder check at real speed, then a frozen copy of the public view.
## Run in an isolated QA profile, never a resident's save.
const DT=1./60.
const HALL=Vector3(2.421,.51,1.724)
var rain
var clock
var house
var fx
var preview_count=0
var preview_view: WeakRef

func run():
	RenderingServer.frame_pre_draw.connect(arrival)
	await super.run()

func arrival():
	var lens=root.get_camera_3d()
	if lens and lens.has_node("DiningRoomTurn"):
		preview_count+=1
		preview_view=weakref(lens.get_node("DiningRoomTurn"))

func pose(at: Vector3,look: Vector3,fov=73.):
	p.global_position=house.to_global(at)
	p.camera.global_position=house.to_global(at+Vector3.UP*1.64)
	p.camera.look_at(look)
	p.camera.fov=fov

func frames(count: int):
	for i in count:
		rain._process(DT)
		fx._process(DT)

func torch(on: bool):
	p.flashlight=on
	p.arm_motion.conceal()
	for i in 8: p.arm_motion.update(DT)
	p.arm_motion.carry_hand(p.equipment,"flashlight",p.held_light)
	frames(22)

func until(t: float):
	if clock.stop_at>=0: frames(maxi(0,ceili((clock.stop_at+t-clock.time)/DT)))

func take(label: String):
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image=root.get_texture().get_image()
	check(image!=null and image.save_png(dir.path_join(label+".png"))==OK,"exposed "+label)

func wait_for_beat(t: float):
	var deadline=Time.get_ticks_msec()+14000
	while clock.stop_at>=0 and clock.time-clock.stop_at<t and Time.get_ticks_msec()<deadline:
		await process_frame

func glance():
	p.global_position=house.to_global(HALL)
	p.velocity=Vector3.ZERO
	await create_timer(.53).timeout
	var d=clock.dial-p.camera.global_position
	var yaw=atan2(-d.x,-d.z)
	var pitch=atan2(d.y,Vector2(d.x,d.z).length())
	p.apply_mouse_look(Vector2(wrapf(p.yaw-yaw,-PI,PI),p.pitch-pitch)/game.sensitivity)
	await create_timer(.32).timeout
	var facing=-p.camera.global_basis.z
	var deadline=Time.get_ticks_msec()+9000
	while clock.stop_at<0 and Time.get_ticks_msec()<deadline: await process_frame
	if not check(clock.stop_at>=0,"ordinary mouse look finds the actual dial"): return
	await wait_for_beat(2.62)
	check(facing.dot(-p.camera.global_basis.z)>.995,"no scripted camera turn")
	Input.action_press("shoulder_check")
	await wait_for_beat(3.87)
	check(clock.recognition>=0. and p.shoulder.amount>.98,"a normal shoulder check reaches the visitor")
	await take("over-shoulder")
	await wait_for_beat(5.84)
	Input.action_release("shoulder_check")
	await wait_for_beat(7.23)
	check(facing.dot(-p.camera.global_basis.z)>.995,"release returns to the same view")
	await wait_for_beat(12.)
	check(clock.stop_at<0 and clock.encountered,"the unassisted scene finishes")

func drill():
	RenderingServer.frame_pre_draw.disconnect(arrival)
	await process_frame
	await process_frame
	var gl=RenderingServer.get_current_rendering_method()=="gl_compatibility"
	check(preview_count==(1 if gl else 0) and (not preview_view or not preview_view.get_ref()),"the one-shot turn view exists only on GLES and is gone before play")
	rain=c.five_day.rain.weather
	if not check(is_instance_valid(rain) and c.public.five_day.event=="D1-01","five-day client at the beginning"): return
	fx=game.sound
	house=c.Layout.house_node(c,"HouseA")
	if c.panel.visible: c.close_panel()
	if OS.get_environment("FLOOR_PROTOCOL_QA_TIMING")=="realtime":
		clock=rain.clock
		if not check(is_instance_valid(clock),"live clock at the start of the investigation"): return
		await glance()
		clock.encountered=false; rain.wait=0.
	for n in [game,c,p,rain,fx]:
		n.set_process(false); n.set_physics_process(false)
	c.paused=false; game.ui_block=false; game.hud.hide(); c.ui.hide()
	p.avatar.hide(); p.velocity=Vector3.ZERO
	var saved=c.public
	c.public=saved.duplicate(true)
	rain._process(DT)
	clock=rain.clock
	if not check(is_instance_valid(clock) and rain.stable(p),"live director with clock"): return
	await examine()
	c.public=saved
	print("SECONDS ",floor_test.checks.size()," checks; ",floor_test.failed," failures")

func examine():
	var f=c.public.five_day
	var air=clock.air
	var room=clock.room
	var still=c.public.duplicate(true)
	var player=HALL
	var window=clock.glass.global_position
	var dial=clock.dial
	var original=Vector2(room.hour_hand.rotation.z,room.minute_hand.rotation.z)
	var lamp_pitch=fx.drone.pitch_scale
	var front=Vector3(2.65,.51,1.474)
	pose(front,dial,33.)
	check(c.aim().is_empty(),"the switch beside the phone cannot capture the clock face")
	pose(front,c.Reach.nearest(c.targets.home_light_living,p.camera.global_position))
	check(c.aim()=="home_light_living","the same position can still operate the living room switch")
	pose(front,dial-Vector3.UP*.492+Vector3.BACK*.054)
	check(c.aim()=="phone","looking below the clock still reaches the phone shortcut")
	# The physical handset is inside the shortcut's broad trigger.
	# The authored second ray gives the extension the direct hit.
	pose(front,c.targets.five_hall_set.global_position)
	check(c.aim()=="five_hall_set","a direct look at the handset still selects the extension")
	pose(Vector3(-4.6,3.781,.85),dial)
	frames(180)
	check(clock.focus==0. and air.muted and not air.fan.playing,"no downstairs loop or stare through the bedroom floor")
	pose(player,window)
	frames(75)
	check(clock.stop_at<0 and air.open_air and air.draft>.86 and air.fan.bus==&"SFX","ordinary powered fan has a clear path to the hall")
	check(air.fan.global_position.is_equal_approx(air.rotor.global_position) and air.fan.stream.loop_mode==AudioStreamWAV.LOOP_FORWARD,"loop belongs to the actual flywheel")
	check(air.fan.stream.loop_end>190000 and air.fan.stream.mix_rate==24000 and not air.fan.stream.stereo,"the whole mono motor loop plays before wrapping")
	pose(player,dial)
	clock.time=10.01; clock.normal()
	frames(75)
	check(clock.stop_at<0 and room.second_hand.rotation.z<0. and not is_instance_valid(fx.bearings),"normal ticks, no icon storm")
	await take("day")
	pose(player,window)
	frames(3)
	check(clock.focus<.06 and clock.stop_at<0,"a glance cannot carry over to a different object")
	pose(player,dial)
	frames(124)
	print("SECONDS focus=",clock.focus," stop=",clock.stop_at," day=",f.event," seen=",air.clear," open=",air.open_air," quiet=",clock.quiet(f)," voice=",clock.Voice.active_players," duck=",fx.music_duck_left)
	if not check(clock.stop_at>=0,"watching the real clock triggers without zoom or a task"): return
	check(c.paper_ghost.local_scare(c.five_day.rain),"the resident is unavailable for multiplayer pranks")
	until(.12)
	var pin=room.second_hand.rotation.z
	var before=clock.time
	c.paused=true; frames(72)
	check(air.muted and clock.time==before and not air.fan.playing,"pause silences queued audio and stops private time")
	c.paused=false
	var previous=dial
	var mark=clock.stop_at
	for i in range(1,8):
		until(i-.022)
		var flex: Vector4=room.enamel.get_shader_parameter("flex")
		check(flex[absi(i-4)]>.97 and flex.length()<=1.,"one knuckle anticipates beat %d"%i)
		if i==3: await take("counting")
		until(i+.073)
		var voice=air.ticks[(mark+i)%2]
		var shadow=room.enamel.get_shader_parameter("shadow_angle")
		check(voice.global_position.x>previous.x and voice.bus==&"SFX","stray beat %d advances across the room"%i)
		check(is_equal_approx(pin,room.second_hand.rotation.z) and is_equal_approx(shadow,-TAU*(mark+i)/60.),"only the shadow counted beat %d"%i)
		previous=voice.global_position
		if i==4:
			check(fx.hush>.95 and fx.drone.volume_db< -38. and air.draft<.01,"the two beds recede and the motor falls away")
			check(fx.music_a.volume_db<fx.music_selection().db-13.,"the main score leaves room for the travelling sound")
			await take("separation")
			p.camera.fov=36.
			await take("close")
			p.camera.fov=73.
	check(previous.distance_to(window)<.01 and clock.recognition<0.,"the last sound is at the pane, even if never seen")
	until(7.88)
	check(clock.returned==7 and is_equal_approx(room.second_hand.rotation.z,-TAU*(mark+7)/60.),"the hand pays back exactly seven detents")
	until(11.8)
	check(rain.wait>26. and clock.stop_at<0 and not clock.glass.visible,"shares recovery and leaves a dry pane")
	check(not c.paper_ghost.local_scare(c.five_day.rain),"pranks are available again after the pane dries")
	frames(1900)
	check(clock.stop_at<0 and clock.encountered and fx.hush<.001 and fx.drone.pitch_scale==lamp_pitch and is_equal_approx(fx.music_a.volume_db,fx.music_selection().db),"no repeat on a continuous stare or stranded mix")
	check(still==c.public and original==Vector2(room.hour_hand.rotation.z,room.minute_hand.rotation.z),"no story, evidence, inventory, or phone time writes")
	# A fresh visit. Follow the travelling beat instead of the hand.
	clock.encountered=false
	clock.time=33.; clock.normal()
	p.study.phase=1.; frames(85); p.study.phase=0.
	if not check(clock.stop_at>=0,"studying the dial shortens the opening"): return
	until(2.9)
	await take("other-side")
	c.ui.show(); game.noise_cues=true
	until(3.13)
	check(is_instance_valid(fx.bearings) and fx.bearings.marks.any(func(m):return m.icon==fx.Hearing.VOICE),"the optional ring hears the displaced tick")
	c.ui.hide(); game.noise_cues=false
	pose(player,window)
	until(3.51)
	check(clock.recognition>0. and clock.glass.visible,"the silhouette waits for an actual return look")
	await take("turn")
	until(4.33)
	pose(Vector3(3.83,.51,1.26),window,43.)
	await take("visitor")
	until(5.98)
	check(clock.film.get_shader_parameter("away")>.99 and clock.film.get_shader_parameter("wet")>.96,"the body retreats before the moisture")
	await take("moisture")
	var drops: Vector2=clock.film.get_shader_parameter("trails")
	until(7.12)
	var low: Vector2=clock.film.get_shader_parameter("trails")
	check(low.x>drops.x and low.y>drops.y and drops.y>0.,"both trails initially run down the glass")
	for i in clock.RETURN.size():
		until(clock.RETURN[i]+.079)
		drops=clock.film.get_shader_parameter("trails")
		check(clock.returned==i+1 and drops.x<low.x and drops.y>low.y,"only the index trail rewinds on detent %d"%(i+1))
		low=drops
	check(is_zero_approx(drops.x) and drops.y>.08 and not clock.visitor.visible,"the pane answers after the room is empty")
	await take("repaid")
	pose(player,dial)
	var interrupted=f.duplicate(true)
	f.world.rain={"mode":"closing"}
	frames(1)
	check(clock.stop_at<0 and air.muted and not clock.glass.visible and room.enamel.get_shader_parameter("touch")==Vector3.ZERO,"pursuit dismisses both receivers immediately")
	c.public.five_day=interrupted
	f=interrupted
	clock.encountered=false; rain.wait=0.
	game.ui_block=true; frames(145)
	check(clock.focus==0. and air.muted,"no stare through the phone")
	game.ui_block=false
	var ghost=c.paper_ghost
	var play=ghost.play
	ghost.play={"actor":2,"mark":p.peer_id}
	check(not clock.quiet(f),"a prank already aimed here gets the room first")
	ghost.play={"actor":2,"mark":3}
	check(clock.quiet(f),"a prank between other residents stays private")
	ghost.play=play
	f.done.ask=true
	frames(164)
	check(clock.stop_at<0,"yield to the caller at the door")
	f.done.erase("ask")
	var screen=c.five_day.preparation.boarding.boards.east
	var opened=screen.last
	screen.draw_to(.45,false); frames(150)
	check(clock.focus==0. and clock.stop_at<0,"a partly lowered screen owns this pane")
	screen.draw_to(1.,true); frames(150)
	check(clock.focus==0. and clock.stop_at<0,"no event through a sealed window")
	screen.draw_to(opened,false)
	var actors=f.world.get("actors",{})
	f.world.actors={"elsewhere":{"phase":"pursuit","chasing":true}}
	frames(160)
	check(clock.focus==0. and clock.stop_at<0 and air.draft>.85 and not air.muted,"an unseen pursuit does not turn off ordinary room sound")
	f.world.actors=actors
	var mains=c.public.power
	var ordinary=air.fan.pitch_scale
	var marks=room.dial_marks
	pose(player,window)
	c.public.day=4; f.event="D4-04"; c.public.power=0
	c.home_lighting.tick()
	for i in 46:
		c.Domestic.update(c,.1); frames(6)
		if i==17: check(air.fan.pitch_scale<ordinary and air.draft>.2 and air.draft<.9,"motor winds down with the unpowered blades")
	check(not air.fan.playing and not air.muted and air.clear and room.dial_marks!=marks,"the cell keeps time through the outage")
	c.public.power=mains
	c.public.day=3; f.event="D3-05"
	c.home_lighting.tick()
	for i in 20:
		c.Domestic.update(c,.1); frames(6)
	check(air.draft>.95 and is_equal_approx(air.fan.pitch_scale,ordinary),"the same rotor comes back up to speed")
	rain.spent=true
	pose(player,dial); frames(280)
	check(clock.stop_at>=0,"later quiet intervals are eligible without a reshuffle")
	var dealt=rain.deal_count
	f.elapsed=rain.slot*rain.Score.PERIOD+rain.window.x+.1
	rain.spent=false; rain.scan=0.
	until(3.1)
	check(not rain.active and rain.deal_count==dealt and not rain.spent and rain.scan==0.,"the rain deck waits without spending or replacing a card")
	await take("night")
	var equipped=p.inventory.equipped
	c.public.supplies.flashlight=1
	if c.public.has("physical_items"):
		var bag=c.public.physical_items
		bag.bags[bag.members[str(p.peer_id)]]["flashlight"]=1
	p.inventory.equipped="flashlight"
	p.held_item.update(p,1.); p.held_item.update(p,1.)
	torch(true)
	check(clock.beam>.99 and clock.case_shadow.get_shader_parameter("pressure")<.2 and room.enamel.get_shader_parameter("touch").x>.99,"the torch washes out the sleeve but not the fingers under the glass")
	await take("under-glass")
	torch(false)
	pose(player,window); until(4.97)
	await take("night-glass")
	torch(true)
	check(clock.window_beam>.99 and clock.beam<.01,"the beam moves from the dial to the pane")
	await take("caught")
	torch(false)
	p.inventory.equipped=equipped
	p.held_item.update(p,1.); p.held_item.update(p,1.)
	p.arm_motion.conceal()
	f.event="D4-04"; frames(1)
	check(clock.stop_at<0 and not clock.glass.visible,"a change of episode cannot leave an old visitor in the window")
	clock.encountered=false; rain.wait=0.; f.event="D1-01"
	frames(180)
	check(clock.stop_at>=0 and clock.subject==clock.PANE,"the sound path can also be discovered from the window")
	until(1.05)
	game.ui_block=true
	frames(1)
	check(clock.stop_at<0 and air.muted and not clock.wall.visible and not clock.glass.visible,"opening a real UI cancels all local traces")
	c.public.erase("five_day")
	c.public.total_time=36059.2; c.home_lighting.tick()
	check(is_equal_approx(room.enamel.get_shader_parameter("shadow_angle"),-TAU*59./60.),"old households without a director still tick")
	c.public.total_time=36060.2; c.home_lighting.tick()
	check(is_zero_approx(room.second_hand.rotation.z) and is_zero_approx(room.enamel.get_shader_parameter("shadow_angle")),"the ordinary second hand crosses twelve in step")
