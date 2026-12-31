extends "res://dev/qa_five_day_continuous.gd"
## Play from the post-gate pause save. No inventory, world or pose patching.
func route():
	var parts=c.five_day.preparation.reserve.total(c.public,"parts")
	await fifth_day_refuge_route()
	if c.public.five_day.event!="D5-05": return
	var saved=OS.get_environment("FLOOR_PROTOCOL_SAVE_PARTS")=="1"
	var brace=c.public.five_day.world.hatch_brace
	check(brace.mode==("ready" if saved else "installed"),"only choosing the extra brace changes its state")
	check(c.five_day.preparation.reserve.total(c.public,"parts")==parts-(0 if saved else 1),"material balance follows the actual choice")

func aim(target: Node3D):
	await super.aim(target)
	var ref=c.five_day.refuge
	for door in ref.DOORS:
		if target!=c.targets[ref.targets[door]]: continue
		var s=ref.state().doors[door]
		check(ref.fittings[door].visible and c.aim()==ref.targets[door],"reticle reaches " + door)
		if s.uses==0:
			check(ref.fittings[door].state==0 and "重新" not in ref.hint(door),"untried stop is not labelled as knocked loose")
		await capture_endpoint("stop-"+door)
	if target==c.targets.five_fixed_alarm:
		print("ALARM_LINE ",p.camera.global_position-c.ORIGIN," aim=",c.aim())
		await capture_endpoint("beacon")
	if target==c.targets.five_brace_stock: await capture_endpoint("spare")

func seal_check(door: String):
	var ref=c.five_day.refuge
	var s=ref.state().doors[door]
	var used=s.uses; var charge=s.charge
	key(KEY_E); key(KEY_E,false); await step(2)
	check(c.aim()==ref.targets[door] and s.uses==used and s.charge<=charge and ref.fittings[door].was_down,"repeat E cannot refresh a seated "+door)
	var leaf=ref.DOORS[door]
	check(ref.stopped(leaf) and "[ E ]" not in c.actions.context_hints(leaf) and "[ E ]" not in c.five_day.hint(leaf) and "[ E ]" not in ref.hint(door),"neither the seated stop nor its door advertises opening: "+door)
	await capture_endpoint("set-"+door)
	if door=="front" and OS.get_environment("FLOOR_PROTOCOL_SLIP")=="1":
		var front=ref.fittings.front
		var sample=false
		for i in 3000:
			if not sample and front.taps>0 and s.hit_at<0:
				sample=true
				check(s.charge==charge and front.blows==0,"the borrowed rhythm makes no fictitious damage")
				await capture_endpoint("reply")
				if "[ 左键 ]" in ref.hint("front"):
					key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false); await step(28)
					if not check(c.actions.talking=="visitor" and c.actions.camera.current,"peek at the real source of the reply"): return
					await capture_endpoint("visitor")
					key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(5)
					if not check(not game.ui_block and c.actions.talking.is_empty(),"step back to the bolt after a peek"): return
			if s.charge<=0 and s.fraction<=.01: break
			await step()
		await process_frame
		await capture_endpoint("slip")
		var beats=ref.Echo.replies(c.public.five_day)
		print("KNOCK_SEQUENCE source=",c.public.five_day.world.laundry.get("beats",[])," answers=",beats," played=",front.taps," strikes=",front.blows)
		check(sample and front.taps==beats.size() and front.blows==15,"all borrowed knocks precede the fifteen loaded strikes")
		if not check(s.charge<=0 and s.strength>0 and ref.fittings.front.state==1 and "重新" in ref.hint("front"),"hits eject the front bolt and expose the reset gesture"): return
		key(KEY_E); key(KEY_E,false); await step(62)
		check(s.uses==used+1 and s.charge>0 and ref.fittings.front.was_down,"a fallen bolt really can be seated again")

func close_door(name: String) -> bool:
	if name=="garage_front": await seal_check("front")
	return await super.close_door(name)

func phone_monitor() -> bool:
	if OS.get_environment("FLOOR_PROTOCOL_ROOM_PHONE")=="1":
		return check(c.modal_key=="handbook" and c.handbook.page=="monitor","the handset stays on the live view after starting the speaker")
	if c.aim()=="five_refuge_garage":
		await seal_check("garage")
		print("GARAGE_LINK ",c.phone_power.household_link()," mains=",c.phone_power.mains(c.public)," wifi=",c.phone_power.wifi_connected()," garage=",c.five_day.preparation.boarding.garage_bounds.has_point(p.global_position))
		if not check(c.phone_power.household_link() and not c.phone_power.wifi_online() and not c.Household.camera_online(c.public,"garage"),"backup serves live household feeds in the garage without repairing the damaged lens or the internet"): return false
	else: await capture_endpoint("alarm")
	if OS.get_environment("FLOOR_PROTOCOL_ROOM_DIRECT")=="1":
		var key_name=c.aim()
		var target=c.five_day.refuge.monitor_at(key_name)
		if not check(target in ["entry","yard"] and "[ R ]" in c.five_day.hint(key_name),"the real powered station offers the correct live shortcut"): return false
		key(KEY_R); key(KEY_R,false); await step(4)
		return check(c.modal_key=="handbook" and c.handbook.page=="monitor" and c.channel==target,"normal R reaches the selected handset lens")
	return await super.phone_monitor()

func monitor_channel(camera: String) -> bool:
	if OS.get_environment("FLOOR_PROTOCOL_ROOM_DIRECT")=="1" and c.channel==camera:
		if not check(c.five_day.refuge.live_monitor_channel()==camera,"shortcut needs no second click to start watching: "+camera): return false
	elif not await super.monitor_channel(camera): return false
	await capture_endpoint("watch")
	if OS.get_environment("FLOOR_PROTOCOL_SLIP")=="1":
		var archive=c.optical_archive
		if not check(archive.slider.max_value>0 and archive.slider.value>0,"recorded frames available on the live entrance"): return false
		archive.slider.value=0
		await step(155)
		await capture_endpoint("rewound")
		if not check(c.five_day.refuge.receiver.mode=="" and archive.replay_mark.is_visible_in_tree() and archive.selected>=0 and c.five_day.refuge.live_monitor_channel()=="" and c.public.five_day.world.refuge_pressure.viewed.is_empty() and not c.public.five_day.done.has("delay"),"recorded pixels cannot count as a clear way out"): return false
		if not await actual_button("返回实时"): return false
		await step(61)
		var receiver=c.five_day.refuge.receiver
		if not check(not c.public.five_day.done.has("delay") and not archive.replay_mark.visible and receiver.mode=="watch" and receiver.fraction>0. and receiver.fraction<1.,"returning from replay starts a fresh live sample"): return false
		await capture_endpoint("listening")
	return true

func refuge_alarm() -> bool:
	if c.aim()=="five_refuge_garage": await seal_check("garage")
	if OS.get_environment("FLOOR_PROTOCOL_ROOM_PHONE")!="1": return await super.refuge_alarm()
	if not check(not c.Reach.accessible(p,c.targets.five_fixed_alarm) and c.phone_power.household_link() and not c.phone_power.wifi_online(),"operate from the garage on backup Wi-Fi, out of reach of the indoor alarm"): return false
	if not check(c.handbook.destination().is_empty() and "外墙喇叭" in c.goal_text(),"no compass detour to the indoor panel"): return false
	c.request("five_well_aid","phone_on","D5-03"); await step(3)
	if not check(not c.public.five_day.world.well_aid.alarm_on,"late alarm command cannot start a different encounter"): return false
	key(KEY_TAB); key(KEY_TAB,false); await step(4)
	if not await ready_phone(): return false
	if not check(c.modal_key=="handbook" and c.handbook.page=="monitor" and c.channel in ["entry","yard"] and is_instance_valid(c.switchboard.speaker) and c.switchboard.speaker.is_visible_in_tree(),"Tab opens a live entrance with a speaker control"): return false
	await capture_endpoint("garage-phone")
	key(KEY_E); key(KEY_E,false); await step(5)
	var world=c.public.five_day.world
	if not check(world.well_aid.alarm_on and not world.preparation.alarm_on and not c.switchboard.speaker.visible,"E starts only the exterior output"): return false
	c.request("five_well_aid","phone_on","D5-04"); await step(3)
	return check(c.public.five_day.world.well_aid.alarm_on and not c.public.five_day.done.has("delay"),"duplicate start neither toggles the siren nor certifies the live view")

func physical(task_id: String,move_to_station: bool=true) -> bool:
	match task_id:
		"delay":
			check(c.public.five_day.done.has("delay"),"live view completes delay without a separate confirmation")
		"cache":
			var jobs=c.five_day.tasks_for(c.five_day.physical_key("hatch"))
			check(not jobs.any(func(t): return t.id=="bar"),"unused brace never offers a hatch action")
			if OS.get_environment("FLOOR_PROTOCOL_RESERVE_LIST")=="1":
				check(c.public.five_day.done.has("cache") and not game.ui_block,"last guided physical deposit seals the box")
		"bar":
			await step(30)
			check(p.inventory.equipped=="hatch_brace" and not game.ui_block and p.held_arms.is_visible_in_tree(),"the spare is held without a pickup dialog")
			await capture_endpoint("held")
	return await super.physical(task_id,move_to_station)
