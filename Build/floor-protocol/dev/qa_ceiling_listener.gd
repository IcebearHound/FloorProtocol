extends "res://dev/qa_five_day_continuous.gd"
## Rendered regression for the five-day house. Run with the continuous rig,
## realtime, STOP=D1-02 and a private FLOOR_PROTOCOL_QA_DIR. The opening is
## playable end to end. The separate late-night checks use a frozen view,
## not campaign completion, and never write the host's tasks or inventory.
const Director=preload("res://scripts/campaign/ceiling_listener.gd")
const Dream=preload("res://scripts/campaign/listener_dream.gd")
var director: Director
var home: Node3D
var witnessed=false
var on_brass=false
var heard_above=false
var heard_reply=false
var saw_print=false
var pillow=false

func picture(tag: String):
	var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if folder.is_empty(): return
	await RenderingServer.frame_post_draw
	var im=root.get_texture().get_image()
	check(im!=null and im.save_png(folder.path_join(tag+".png"))==OK,"capture "+tag)
	print("ATTIC ",tag," shot=",director.shot," age=",director.age," eye=",home.to_local(root.get_camera_3d().global_position)," branch=",director.decision)

func wait_frame(which: int,t: float) -> bool:
	for i in 320:
		if director.shot==which and director.age>=t: return true
		if director.shot!=which and director.spent.has(which): break
		await process_frame
	return false

func visitor(task_id: String) -> bool:
	if task_id=="ask" and current_endpoint()=="D1-01" and not c.public.five_day.done.has("ask"):
		if not await walk("unanswered peep",point("visitor")): return false
		await aim(c.targets.home_door)
		key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false); await step(12)
		check(c.actions.talking=="visitor","左键 alone can inspect the visitor")
		await super.exit_dialogue()
		await step(28)
		check(director.shot==Director.QUIET and not director.spent.has(Director.LINTEL),"peeking without checking the ticket leaves the inside latch untouched")
	var ok=await super.visitor(task_id)
	if not ok or task_id!="ask" or c.public.five_day.event!="D1-01": return ok
	var lens=c.actions.lens
	for i in 180:
		if director.lens_time>=1.2 or not lens.visible: break
		await process_frame
	var coat=director.umbrella
	if not check(lens.visible and director.inspected and is_instance_valid(coat),"the first question opens the actual street view"): return false
	print("ATTIC porch from=",home.to_local(lens.camera.global_position)," far=",home.to_local(coat.far_step)," near=",home.to_local(coat.near_step)," fov=",lens.camera.fov)
	check(not "inner_face" in lens.frame.material.shader.code and not "inside_glass" in lens.frame.material.shader.code,"no second face in the peephole shader")
	check(coat.visible and not coat.moved and lens.camera.is_position_in_frustum(coat.head.global_position) and game.clear_line(lens.camera.global_position,coat.head.global_position),"an unobstructed figure stands in the street behind the work order")
	await picture("01-street")
	key(KEY_SHIFT)
	for i in 120:
		if lens.camera.fov<=23. and coat.moved: break
		await process_frame
	check(lens.zoom and coat.moved and coat.off_glass(lens.camera,coat.global_position),"it changes position out of sight while the visitor holds up the ticket")
	await picture("02-ticket")
	key(KEY_SHIFT,false)
	for i in 140:
		if lens.camera.fov>=lens.resting_fov-.05: break
		await process_frame
	var eye=lens.camera.global_position
	check(coat.global_position==coat.near_step and eye.distance_to(coat.global_position)>4. and eye.distance_to(coat.far_step)>eye.distance_to(coat.near_step)+3. and lens.camera.is_position_in_frustum(coat.head.global_position),"a second look finds the coat closer but never up against the glass")
	await picture("02b-closer")
	return true

func monitor_brass():
	# Inspect the pooled voice in its actual drawing frame, before audio
	# completion can recycle a short tap on a slower GL machine.
	if director.shot==Director.LINTEL and director.age<1.04:
		for voice in game.sound.spatial_pool:
			if voice.stream==game.sound.samples.rain_tap and voice.global_position.distance_to(director.anchor.origin)<.08: on_brass=true

func exit_dialogue():
	if current_endpoint()=="D1-01": RenderingServer.frame_pre_draw.connect(monitor_brass)
	await super.exit_dialogue()
	if current_endpoint()!="D1-01": return
	print("ATTIC returning eye=",home.to_local(p.camera.global_position)," gaze=",-p.camera.global_basis.z," panel=",game.ui_block," protagonist=",p.camera.current)
	var hearing=await wait_frame(Director.LINTEL,.75)
	RenderingServer.frame_pre_draw.disconnect(monitor_brass)
	if not check(hearing,"leaving the first peephole starts the double tap"):
		await picture("03-miss")
		return
	check(on_brass,"the first knock plays on the room-side brass")
	var pivot=c.door_pivot("home_door")
	check(not is_instance_valid(director.umbrella),"the umbrella does not cross the threshold")
	await picture("03-touch")
	check(await wait_frame(Director.LINTEL,1.84),"apparition descends on the room side")
	var face=director.puppet.head.global_position
	var screen=p.camera.unproject_position(face)/p.camera.get_viewport().get_visible_rect().size
	check(p.camera.is_position_in_frustum(face) and screen.y>.16 and screen.y<.8,"its eyes are visible at the unaltered door inspection angle")
	await picture("04-visitor")
	check(await wait_frame(Director.LINTEL,2.055),"its right hand reaches for the bolt")
	var latch=pivot.get_node("Latch")
	check(latch.short_press and director.puppet.hands[1].global_position.distance_to(latch.cord.global_position)<.21 and not c.public.flags.get("home_door_open",false),"fingers move the real latch, but the leaf stays locked")
	await picture("04a-grip")
	check(await wait_frame(Director.LINTEL,3.1),"the tenant retreats towards the ceiling")
	check(director.saw_drop and director.stain.visible and director.stain.get_parent()==pivot,"a wet handprint stays on the inside of the hinged door")
	await picture("04b-trace")
	await step(172)
	check(director.shot==Director.QUIET and not director.puppet.visible and not game.ui_block and p.camera.current,"withdrawal leaves the phone and door usable")

func wardrobe(room: String):
	var rig=c.wardrobe.cabinets.rig("cabinet_housea_"+room)
	var sign_z=1. if room=="foyer" else -1.
	var door=rig.leaves[0].node.get_node("DoorCollision").get_child(0)
	var sill=Vector3(rig.global_position.x,rig.global_position.y,door.global_position.z)
	p.global_position=sill+Vector3(0,.04,.82*sign_z)
	p.target_pos=p.position; p.last_safe=p.position; p.velocity=Vector3.ZERO
	p.yaw=0. if sign_z>0. else PI; p.pitch=0.; p.face_yaw(p.yaw); p.camera.rotation=Vector3.ZERO
	await step(12)
	if not check(c.aim()==rig.key,"the real "+room+" cupboard is in reach"): return
	key(KEY_E); key(KEY_E,false)
	if not check(p.hidden,"E enters the cupboard"): return
	var reached=await wait_frame(Director.SLIT,3.)
	check(reached and rig.reached_opening(rig.closed_gap()),"the cupboard is already shut before anything approaches")
	if reached:
		if room=="foyer": await picture("05-slit")
		check(await wait_frame(Director.SLIT,4.07),"a single eye looks in")
		var mask=director.puppet.head
		var outside: AABB=director.anchor.affine_inverse()*mask.global_transform*mask.mesh.get_aabb()
		check(outside.end.z<-.04,"the nose stays outside both projecting cupboard leaves")
		await picture("06-found-"+room)
	print("ATTIC cabinet ",p.hide_cabinet," eye=",home.to_local(p.camera.global_position)," front=",rig.global_basis.z," margin=",rig.closed_gap())
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(160)
	check(not p.hidden and p.collision_mask==9 and director.shot==Director.QUIET and not director.puppet.visible,"Esc still exits during the scare and restores collision")

func look_from(feet: Vector3,at: Vector3):
	p.global_position=home.to_global(feet)
	var eye=p.global_position+Vector3.UP*1.64
	p.camera.global_transform=Transform3D(Basis.looking_at(home.to_global(at)-eye),eye)

func advance(t: float):
	for i in roundi(t*60.):
		director._process(1./60.)

func time_of_day(event: String):
	c.public.day=int(event[1])
	c.public.five_day.event=event
	c.public.five_day.done={}
	c.home_lighting.tick()

func stairs():
	time_of_day("D1-05")
	var face=Vector3(-1.51,3.35,.17)
	look_from(Vector3(2.28,.52,.17),face)
	advance(.35)
	check(director.shot==Director.QUIET,"no first climb before bringing the lamp home")
	c.public.five_day.done.store=true
	p.flashlight=false
	advance(1.32)
	var clear=game.clear_line(p.camera.global_position,home.to_global(face))
	print("ATTIC stair ray=",clear," shot=",director.shot," focus=",director.focus)
	check(director.shot==Director.STAIR and director.puppet.visible,"the first visible landing triggers the descent")
	await picture("07-stairs")
	c.paused=true
	var age=director.age
	advance(.21)
	check(director.age==age,"pause freezes sightline and charge")
	c.paused=false
	look_from(Vector3(.31,1.01,.17),face)
	advance(.2)
	# Use the real held-item contract including the hand transition.
	c.public.supplies.flashlight=1
	if c.public.has("physical_items"):
		var bag=c.public.physical_items
		bag.bags[bag.members[str(p.peer_id)]]["flashlight"]=1
	p.inventory.equipped="flashlight"
	p.held_item.update(p,1.); p.held_item.update(p,1.)
	p.flashlight=true
	p.lamp.visible=p.effective_flashlight()
	check(p.effective_flashlight(),"test beam belongs to the equipped lamp")
	advance(.43)
	check(director.charge>.5 and director.decision.is_empty(),"a glance does not resolve the encounter")
	await picture("08-light")
	advance(.34)
	check(director.decision=="light","holding the real beam sends it back")
	advance(1.5)
	check(director.shot==Director.QUIET and not director.puppet.visible,"the landing clears")
	director.rest=0.
	advance(.22)
	check(director.shot==Director.QUIET,"no replay on the second climb")
	p.flashlight=false; p.lamp.hide()

func button(down: bool):
	var e=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_RIGHT; e.pressed=down
	Input.parse_input_event(e); Input.flush_buffered_events()

func footsteps():
	time_of_day("D2-04")
	var start=Vector3(-1.54,.48,4.33)
	var ceiling=Vector3(1.56,3.594,2.99)
	look_from(start,ceiling)
	advance(.8)
	check(director.shot==Director.QUIET,"nothing competes with the alley pursuit")
	c.public.five_day.done.escape=true
	advance(.7)
	if not check(director.shot==Director.PACES,"the second set of steps waits for the player to come home"): return
	var shoes=p.soles
	p.soles=shoes.get_script().new()
	for i in 65:
		look_from(start+Vector3(.021*i,0,0),ceiling)
		p.soles.local(p,c,.021,0.,false)
		advance(1./60.)
		if p.soles.contacts: break
	var steps=director.footprints
	check(p.soles.contacts==1 and steps.foot==2 and not steps.rush,"a real shoe has landed, but the third wet step has not")
	advance(.15)
	check(steps.foot==3 and not steps.rush,"the next print answers the actual downstairs shoe")
	p.soles=shoes
	await picture("08a-counterpoint")
	advance(2.45)
	look_from(start+Vector3(1.03,0,0),Vector3(.65,3.59,3.34))
	check(steps.foot==steps.COUNT and steps.rush,"standing still lets the upstairs steps run on ahead")
	await picture("08b-overhead")
	advance(6.5)
	check(director.shot==Director.QUIET and director.footprints==null,"the wet trail dries completely")
	director.spent.erase(Director.PACES); director.rest=0.
	look_from(Vector3(3.03,.46,-6.13),Vector3(2.60,3.60,-3.94))
	advance(2.6)
	if check(director.shot==Director.PACES,"the back door has a separate return path"):
		var rear=director.footprints
		check(rear.foot==rear.COUNT and rear.marks[-1].position.z< -5.5,"the sound comes to the rear door, not the other side of the house")
		await picture("08c-kitchen")
	advance(7.)
	director.spent.erase(Director.PACES); director.rest=0.
	look_from(Vector3(-1.48,.46,-1.49),Vector3(.72,3.59,-1.35))
	advance(2.6)
	if check(director.shot==Director.PACES,"the short way home through the garage gets its own ceiling"):
		var hall=director.footprints
		check(hall.foot==hall.COUNT and hall.marks[-1].position.distance_to(Vector3(-1.82,3.59,-1.43))<.31,"the last footprint reaches the inner garage door")
		await picture("08d-passage")
	advance(7.)

func squeeze(value: float):
	# This fixture freezes the SceneTree, so deliver the same device edge
	# at the game's input boundary without unpausing the story.
	var axis=InputEventJoypadMotion.new()
	axis.axis=JOY_AXIS_TRIGGER_LEFT; axis.axis_value=value; axis.device=13
	game._input(axis)

func night():
	var life=c.life_view
	var sample=c.State.new()
	sample.data=c.model.data.duplicate(true)
	var passage=preload("res://scripts/campaign/five_day_night.gd").new()
	passage.c={model=sample}
	c.State.FiveDay.enter(sample,"D3-06")
	sample.data.five_day.world.night={resting=false}
	passage.effect("D3-05","rest",{id=p.peer_id})
	c.public=sample.public_view()
	c.home_lighting.tick()
	var scene=c.public.sleep_scene
	check(scene.duration==7.2 and Dream.first_sleep(c.public,scene),"the real pre-breach sleep projects to the first-person shot")
	var bed=home.to_local(life.bed_point(p))
	look_from(bed+Vector3(1.7,-.46,0),bed)
	for pass_id in 4:
		var held_on=pass_id==1 or pass_id==3
		scene.serial+=1.
		life.start_sleep(scene)
		if not check(life.dream!=null,"only the first sleep has eyelids"): break
		for i in 145:
			var t=i*.05
			if pass_id==3:
				if i==34:
					squeeze(.44)
					check(game.field_pad and game.field_pad.mode=="sleep" and not game.field_pad.desk.active,"a soft trigger can change the hint without raising a pointer")
				if i==43: await picture("09-pad")
				if i==45: squeeze(.88)
				if i==80: squeeze(.38)
				if i==106:
					check(life.dream.covered and not life.dream.puppet.visible,"LT also keeps the visitor away")
					squeeze(0.)
				if i==112: check(life.dream.shut<.01 and not life.dream.puppet.visible,"LT release after the cloth leaves the room empty")
			elif i==45 and pass_id!=0: button(true)
			if i==85 and pass_id==2: button(false)
			life.sleep_frame(scene,t)
			if pass_id==0 and i in [43,65,83,109]: await picture("09-bed-%03d"%i)
			if i==82 and pass_id==1:
				check(life.dream.shut>.99 and life.dream.missed,"holding RMB keeps both lids closed")
				await picture("10-shut")
			if i==106 and pass_id==1:
				check(life.dream.covered and not life.dream.puppet.visible,"holding through the last sound sends the visitor away")
				button(false)
			if i==112 and pass_id==1:
				check(life.dream.shut<.01 and not life.dream.puppet.visible,"opening after the cloth rustles reveals an empty ceiling")
				await picture("10a-after")
			if i==94 and pass_id==2:
				check(life.dream.missed and life.dream.shut<.01 and life.dream.puppet.position.z>-.43,"opening early reveals it closer")
				await picture("11-open")
		check(life.dream.covered==held_on and life.dream.caught!=held_on,"sleep response follows the held button, pass "+str(pass_id))
		if pass_id==3:
			if game.field_pad: game.field_pad.connection(13,false)
		else: button(false)
		life.finish_sleep()
		await process_frame
		check(p.camera.current and not game.ui_block and not life.dream,"the normal camera and input return")
	passage.effect("D3-06","rest",{id=p.peer_id})
	var wake=sample.public_view()
	check(not Dream.first_sleep(wake,wake.sleep_scene),"post-repair sleep still belongs to the window")
	check(not Dream.first_sleep(c.public,{station="bed",nightmare=true}) and not Dream.first_sleep({},{station="safe07"}),"safe beds and legacy nightmares stay separate")

func glass():
	time_of_day("D4-04")
	c.public.five_day.done={repair_shutter=true,repair_inner=true,sweep_lower=true}
	var recovery=c.five_day.lure.recovery
	var trail=recovery.Trail.new()
	recovery.trail=trail
	trail.setup(c.five_day)
	var screen=trail.marks[1][0]
	var tv=home.to_local(screen.global_position)
	look_from(Vector3(-4.16,3.86,.92),tv)
	var eye=p.camera.global_position
	var clear=game.clear_line(eye,screen.global_position+screen.global_basis.z*.12)
	c.public.five_day.done.sweep_0=true
	for i in 109:
		trail._process(1./60.)
		director._process(1./60.)
	print("ATTIC pane ",tv," clear=",clear," shot=",director.shot," time=",trail.timers[1]," reflection=",director.reflection)
	check(director.shot==Director.RETURN and director.reflection,"the completed TV wipe catches a reflection")
	await picture("12-screen")
	var bed=Vector3(-5.48,5.39,.91)
	look_from(Vector3(-4.16,3.86,.92),bed)
	advance(.13)
	check(director.reflection,"turning at the first knock leaves time for the second")
	advance(1.01)
	await picture("13-behind")
	advance(.42)
	print("ATTIC bed branch=",director.decision," focus=",director.focus," age=",director.age)
	check(director.decision=="dart","turning to the bed in the dark commits the lunge")
	advance(.20)
	await picture("14-reach")
	advance(2.)
	check(director.shot==Director.QUIET and not director.puppet.visible and screen.material_override.get_shader_parameter("reflection")==0.,"both body and reflection clear")
	trail.queue_free(); recovery.trail=null

func frozen_views():
	# Isolate the visuals from the authority and restore all live references
	# before resuming. No synthesized view becomes a save or a network tick.
	paused=true
	var original=c.public
	var saved=p.global_transform
	var cam=p.camera.transform
	var hand=p.held_item
	var equipped=p.inventory.equipped
	var light=p.flashlight
	var lamp=p.lamp.visible
	var old_ui=c.ui.visible
	c.ui.hide()
	p.arm_motion.conceal()
	p.held_item=hand.get_script().new()
	c.public=original.duplicate(true)
	director.rest=0.
	await stairs()
	await footsteps()
	await night()
	director.rest=0.
	await glass()
	c.public=original
	c.home_lighting.tick()
	p.global_transform=saved; p.camera.transform=cam
	p.inventory.equipped=equipped; p.held_item=hand
	p.flashlight=light; p.lamp.visible=lamp; c.ui.visible=old_ui
	paused=false
	await step(4)

func phone_photos():
	# Exercise the real thread and photo switch with a copy of this QA
	# save. Keep the authority (and thus the checkpoint) at D1-02.
	var sample=c.State.new()
	sample.data=c.model.data.duplicate(true)
	var visitors=preload("res://scripts/campaign/five_day_visitors.gd").new()
	visitors.w=c.five_day
	visitors.c={game=game,model=sample}
	var f=sample.data.five_day
	var initial=f.get("messages",[]).size()
	for event in ["D1-05","D5-02"]:
		f.event=event
		sample.data.day=1 if event=="D1-05" else 5
		for i in 2:
			visitors.effect(event,"store" if event=="D1-05" else "folder",{id=p.peer_id})
	check(f.messages.size()==initial+2 and f.messages[-1].message_id=="D5-02/other_flat" and f.messages[-1].text.contains(str(f.codes.repair)),"the two texts keep the original ticket number, even if a task repeats")
	var restored=c.State.new()
	var path="user://qa-upstairs-sms.json"
	if not check(sample.save_game(path) and restored.load_game(path),"story messages survive a private save and restore"): return
	var messages=restored.public_view().five_day.messages
	check(messages.size()==initial+2 and messages[-1].text==f.messages[-1].text,"the phone receives the same message after reloading")
	var original=c.public
	var previous=c.handbook.phone.apps.contact
	game.set_physics_process(false); game.set_process(false); c.set_process(false)
	c.public=original.duplicate(true)
	c.public.five_day.messages=messages
	c.public.five_day.event="D5-02"
	check(c.services.notifications.open_notification("messages",f.messages[-1].from,c.five_day.phone_intro.CONTACT),"the SMS notification opens Zhou's chat")
	await step(43)
	var viewer=c.panel.find_child("UpstairsPrints",true,false)
	if check(is_instance_valid(viewer) and viewer.is_visible_in_tree(),"the attachment is in Zhou's conversation"):
		var scroll=c.handbook.phone.apps.chat_scroll
		scroll.ensure_control_visible(viewer)
		await step(6)
		await picture("15-first")
		if await opening_click(viewer,"second living room"):
			check(viewer.page==1 and viewer.answered,"a real click reveals the other occupant")
			await picture("16-second")
			if await opening_click(viewer,"back to the first frame"):
				check(viewer.page==0,"the two prints can be compared")
	c.handbook.phone.apps.contact="notice"
	c.handbook.phone.apps.refresh_chat()
	await step(4)
	check(c.handbook.phone.apps.chat_body.find_child("UpstairsPrints",true,false)!=null,"the combined message feed includes the same attachments")
	c.close_panel()
	c.handbook.phone.apps.contact=previous
	c.public=original
	c.set_process(true); game.set_process(true); game.set_physics_process(native_route_scheduler)
	await step(5)

func alley_route():
	if not await boundary_checkpoint("D2-04"): return
	await super.alley_route()

func physical(task_id: String,move_to_station: bool=true) -> bool:
	var watching=current_endpoint()=="D4-04" and task_id=="sweep_0" and not c.public.five_day.done.has(task_id)
	var ok=await super.physical(task_id,move_to_station)
	if not ok or not watching: return ok
	# Stay where the real TV search put us. After the knock, turn around
	# without changing our position, pitch, torch or the room lighting.
	if not check(await wait_frame(Director.RETURN,1.75) and director.reflection,"looking at the unpowered western TV uncovers the face"): return ok
	await picture("19-television")
	p.yaw+=PI
	for i in 160:
		if not director.reflection or director.shot==Director.QUIET: break
		await step()
	if not check(await wait_frame(Director.RETURN,.96),"the second knock comes from behind the viewer"): return ok
	var face=director.puppet.head.global_position
	check(director.puppet.is_visible_in_tree() and p.camera.is_position_in_frustum(face) and game.clear_line(p.camera.global_position,face),"a half-turn finds the visitor by the actual bed")
	await picture("20-half-turn")
	return ok

func watch_house():
	if director.shot==Director.PACES and director.footprints.foot>0:
		var trail=director.footprints
		var mark=trail.marks[0]
		if not heard_above:
			heard_above=mark.is_visible_in_tree() and game.sound.spatial_pool.any(func(voice): return voice.stream==game.sound.samples.step_wet and voice.global_position.distance_to(mark.global_position)<.02)
			if heard_above: print("ATTIC wet foot on ceiling at ",home.to_local(mark.global_position)," listener at ",home.to_local(p.camera.global_position))
		if not heard_reply and trail.taps==2:
			var last=trail.marks[-1].global_position
			heard_reply=game.sound.spatial_pool.any(func(v): return v.stream==game.sound.samples.rain_tap and v.global_position.distance_to(last)<.02 and is_equal_approx(v.volume_db,-13.))
			if heard_reply: print("ATTIC final knock ",home.to_local(last)," listener at ",home.to_local(p.camera.global_position)," prints=",trail.foot)
		if not saw_print and director.age>.52 and p.camera.is_position_in_frustum(mark.global_position) and game.clear_line(p.camera.global_position,mark.global_position-Vector3.UP*.02):
			saw_print=true
			await picture("17b-passage")
	if not pillow and c.life_view.dream and c.life_view.dream.puppet.visible and c.life_view.dream.last>4.:
		pillow=true
		await picture("18-night")
	if witnessed or director.shot!=Director.STAIR or director.age<.96 or not director.puppet.visible: return
	var face=director.puppet.head.global_position
	if p.camera.is_position_in_frustum(face) and game.clear_line(p.camera.global_position,face):
		witnessed=true
		await picture("17-climb")

func route():
	director=c.five_day.root.get_node_or_null("Upstairs")
	if not check(is_instance_valid(director),"a rendered five-day house has a local director"): return
	home=director.house
	check(director.puppet.find_children("*","CollisionObject3D",true,false).is_empty(),"no new target, collider or trigger")
	if wants_after("D1-02"):
		var start=ENDPOINTS.find(current_endpoint())
		process_frame.connect(watch_house)
		await super.route()
		var finish=ENDPOINTS.find(current_endpoint())
		if current_endpoint()=="D3-06" and start<finish:
			for frame in 480:
				if pillow or c.failure: break
				await step()
		process_frame.disconnect(watch_house)
		if start<=ENDPOINTS.find("D1-05") and finish>=ENDPOINTS.find("D2-01"):
			check(witnessed,"the first night's unaltered walk upstairs has a clear sighting")
			check(c.public.five_day.messages.any(func(m): return m.get("message_id","")=="D1-05/zhou_upstairs"),"the warning arrived on the real return from the shop")
		if start<=ENDPOINTS.find("D2-04") and finish>=ENDPOINTS.find("D3-01"):
			check(heard_above,"the actual homecoming after the alley pursuit plays a footfall on the ceiling")
			check(heard_reply,"continuing upstairs lets the full trail and double knock finish")
		if start<=ENDPOINTS.find("D3-05") and finish>=ENDPOINTS.find("D3-06"):
			check(pillow,"the first real seven-second sleep after reinforcement shows the visitor")
		if start<=ENDPOINTS.find("D5-02") and finish>=ENDPOINTS.find("D5-03"):
			var story=c.public.five_day
			var delivered=story.messages.filter(func(m): return m.get("message_id","")=="D5-02/other_flat")
			check(delivered.size()==1 and delivered[0].text.contains(str(story.codes.repair)),"taking the blueprint delivers the pictures with the first morning's work order number")
		return
	if wants_after("D1-01"):
		await super.route()
		if not failures.is_empty(): return
	game.set_process(true)
	c.close_panel(); c.actions.finish(true); game.ui_block=false; c.paused=false; game.pointer.engaged=true
	await wardrobe("foyer")
	if not p.hidden:
		# Rearm only this one local fixture to repeat on the opposite hinge.
		director.spent.erase(Director.SLIT)
		director.rest=0.
		await wardrobe("upper")
	process_frame.disconnect(trace_experience)
	await frozen_views()
	if current_endpoint()=="D1-02": await phone_photos()
	process_frame.connect(trace_experience)
	print("ATTIC complete checks=",checks," failures=",failures)
