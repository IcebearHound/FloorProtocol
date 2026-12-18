extends "res://dev/qa_five_day_danger_continuous.gd"
## In contrast to the entry & attack probe, this is the quiet way back.
## Keep the camera, inventory and fixed steps live throughout the choice.

func _initialize():
	super._initialize()
	danger_choice="retreat"

func invitation_threshold() -> bool:
	if not await super.invitation_threshold(): return false
	var inv=c.five_day.invitation
	var carton=c.five_day.parcel
	if not check(carton.is_visible_in_tree() and c.five_day.carrying(c.public,p.peer_id),"still carrying the real parcel"): return false
	await step(4)
	var streams=game.sound.spatial_pool.filter(func(s):return s.playing and s.stream==game.sound.samples.dry_cup)
	check(streams.size()==1 and streams[0].global_position.distance_to(inv.tray.global_position)<.25,"one real sound from the tea service")
	check(inv.tray.is_visible_in_tree() and not inv.cup.get_meta("liquid",true) and inv.cup.global_basis.y.y<0. and int(inv.cup.get_meta("ear_faces",0))==168,"one inverted porcelain cup with the original handle and no water")
	check(c.milestone_receipt.is_visible_in_tree() and c.milestone_receipt.bearing=="threshold" and c.milestone_receipt.main.text.contains("倒扣"),"the readback reports only the witnessed contradiction")
	check("后退" in c.goal_text() and not is_instance_valid(c.icon_hints.wrist),"choice is still open without prematurely revealing the grip")
	var cup_at=c.targets[inv.CUP].global_position
	var focus=p.camera.unproject_position(cup_at)
	var edge=INF
	for i in 8:
		var corner=Vector3(.251,.152,.18)*Vector3(1-2*(i&1),1-2*((i>>1)&1),1-2*((i>>2)&1))
		edge=minf(edge,p.camera.unproject_position(carton.to_global(corner)).y)
	print("CUP_VIEW ",[p.pitch,focus,edge,inv.tray.global_position-c.ORIGIN,c.goal_text(),c.prompt.text])
	check(edge>focus.y+42.,"tilting down clears the entire view to the cup")
	check(c.handbook.destination().is_empty() and c.instrument.mode=="clock","no marker points back at the junction or prompts a phone task while deciding")
	check(c.aim().is_empty() and not c.prompt.text.contains("关门"),"the real cup takes focus from the open frame")
	await capture_endpoint("inverted")
	# Separate, labelled detail for material/contact inspection only.
	var probe=Camera3D.new()
	c.map.add_child(probe)
	probe.cull_mask=p.camera.cull_mask
	probe.environment=p.camera.environment
	probe.fov=46.
	probe.global_position=cup_at+Vector3(.478,.339,-.469)
	probe.look_at(cup_at+Vector3(-.149,.037,0.))
	probe.current=true
	var visible=c.ui.visible; c.ui.hide()
	await capture_endpoint("inlay")
	probe.queue_free()
	p.camera.current=true; c.ui.visible=visible
	await step(7)
	key(KEY_E); key(KEY_E,false); await step(12)
	check(inv.door_open() and c.public.flags.get(inv.DOOR+"_open",false),"pressing E over the cup does not close the door")
	await aim(c.targets[inv.DOOR])
	check(c.aim()==inv.DOOR and "关门" in c.prompt.text,"the real leaf remains independently selectable")
	await aim(c.targets[inv.CUP])
	check(game.sound.spatial_pool.filter(func(s):return s.playing and s.stream==game.sound.samples.dry_cup).size()<=1,"staring does not stack the pour")
	return true

func route():
	await super.route()
	if c and failures.is_empty():
		var story=c.public.five_day
		check(story.event=="D1-03" and story.items.parcel_stored and story.branches.get("invitation","")=="retreat","walking backwards out of the door keeps the parcel and avoids the attack")
		check(not c.five_day.invitation.tray.is_visible_in_tree() and not c.five_day.invitation.cup.is_visible_in_tree(),"no duplicate setup on the next day")
