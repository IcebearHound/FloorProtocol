extends "res://dev/qa_five_day_continuous.gd"
## Run at real speed, D2-02 (before receiving the ticket) -> D2-03.
## Record streams on the live emitters, not just their catalogue entries.
var clips={}
var seen={}
var sounds={}
var knock_heights=[]
var origins=[]
var first_ticket=-1.
var turning=false
var empty=false
var printed=false
var clear=false
var stopped=false
var tracked=false
var worst_hinge_error=0.

func snapshot(tag: String):
	if seen.has(tag): return
	seen[tag]=true
	capture_endpoint(tag)

func observe():
	if c.public.five_day.event!="D2-02": return
	var laundry=c.five_day.laundry
	var hardware=laundry.fittings
	if not is_instance_valid(hardware): return
	for sound in ["motor","rail","detent","taps"]:
		var emitter=hardware.get(sound)
		if emitter.playing: sounds[sound]=true
	if hardware.taps.playing and hardware.taps.position.y not in knock_heights:
		knock_heights.append(hardware.taps.position.y)
	var machines=laundry.machines
	var at=float(machines.drive.get_shader_parameter("spin"))
	var active=float(machines.drive.get_shader_parameter("torque"))
	if not empty and hardware.loaded<0. and not machines.drive.get_shader_parameter("full") and hardware.dial.text=="待机": empty=true
	if not printed and hardware.motor.playing and hardware.dial.text.ends_with(" 秒") and machines.drive.get_shader_parameter("full"): printed=true
	if tracked and hardware.dial.text=="余 1 件" and not machines.swing.get_shader_parameter("full") and not machines.drive.get_shader_parameter("full"): clear=true
	if hardware.motor.playing and active>.37 and at>0. and at<4.*TAU:
		turning=true
		snapshot("dial")
	if turning and not hardware.motor.playing and is_equal_approx(at,TAU*4.) and is_zero_approx(active):
		stopped=true
	for row in machines.followers:
		var expected=row[0].global_transform*row[1]
		var shown=row[2].global_transform
		worst_hinge_error=maxf(worst_hinge_error,expected.origin.distance_to(shown.origin))
	if hardware.cloth.visible and not tracked and absf(laundry.panels.dryer.hinge.rotation.y)>1.1:
		tracked=true
		snapshot("open-dryer")
	if not seen.has("banks"):
		seen.banks=true
		print("LAUNDRY_BANK ",machines.fronts," ",machines.covers)
		check(machines.fronts==16 and machines.covers==32 and machines.followers.size()==2,"16 washer controls, 32 fitted portholes and only two moving fronts")
	var audio=c.dialogue_audio
	var row=audio.current
	var voice=audio.current_voice
	if row.is_empty() or not is_instance_valid(voice) or not voice.positional or not voice.player.playing: return
	var source=str(row.get("source_key",""))
	if row.text!=laundry.Feedback.OWN_WORDS: return
	if source=="five_laundry_back" and voice.player.get_playback_position()>.52: snapshot("answer")
	if clips.has(source): return
	var sender=voice.player.global_position
	var clip=voice.player.stream.resource_path
	var box=c.actions.textbox
	check(not clip.is_empty() and box.is_visible_in_tree() and box.identity==str(row.id),"real voiced line with matching live subtitle: "+source)
	check(box.speaker.text==("我" if source=="operator" else "门后"),"no early identification on source caption: "+box.speaker.text)
	if source=="operator":
		check(sender.distance_to(p.camera.global_position)<.75,"original line follows the person holding the ticket")
	else:
		check(sender.distance_to(c.targets.five_laundry_back.global_position)<.12,"reply is on the actual staff door")
	origins.append(sender)
	clips[source]=clip
	print("LAUNDRY_VOICE ",source," ",clip.get_file()," at ",sender-c.ORIGIN)

func physical(task_id: String,move_to_station: bool=true) -> bool:
	if task_id=="load":
		await step(35)
		if not check(p.inventory.equipped=="dirty_sheet" and not p.inventory.bag_open and not c.panel.visible,"coat comes straight from the counter to the player's hands"): return false
		if not check(p.held_arms.is_visible_in_tree() and p.arm_motion.grip_error<.004,"folded coat lies on the live skinned palm"): return false
		await capture_endpoint("hands")
	if task_id=="latch":
		var hardware=c.five_day.laundry.fittings
		var unlocked=hardware.bolt.position.x
		var door=c.five_day.laundry.BACK
		var hint=c.five_day.hint(door)
		if not check(c.targets.five_laundry_back.collision_layer==0 and hint.count("[ E ]")==1 and hint.count("[ 按住 左键 ]")==1,"handle and bolt share one door prompt"): return false
		if not check(c.aim()==door and not c.public.five_day.world.laundry.latched,"watch the actual bolt before touching it"): return false
		key(MOUSE_BUTTON_LEFT,true,true)
		for i in 52:
			held_poll(MOUSE_BUTTON_LEFT); await step()
			if hardware.progress>.33: break
		if not check(hardware.fingers.visible and hardware.finger_at>.4,"the other hand reaches around the door during the pull"): return false
		if not check(p.arm_motion.work_grip(c)==hardware.grip and p.held_arms.is_visible_in_tree() and p.arm_motion.grip_error<.003,"the hand travels on the bolt before release"): return false
		await capture_endpoint("throw")
		key(MOUSE_BUTTON_LEFT,false,true); await step(8)
		if not check(p.arm_motion.work_reach==0.,"partly thrown bolt lets go"): return false
		var partial=hardware.bolt.position.x
		if not check(partial>unlocked and hardware.progress<.7,"first pull visibly moves the bolt partway"): return false
		var overlay
		for node in root.find_children("*","Control",true,false):
			if node.get_script()==preload("res://scripts/campaign/world_markers.gd"):
				overlay=node; break
		if not check(is_instance_valid(overlay) and overlay.visible and c.handbook.destination()=="five_laundry_back" and not c.interaction_indicator.visible and c.icon_hints.work.get("key","")=="左键" and c.icon_hints.work.progress>0.,"paused bolt progress stays beside 左键 on the original door"): return false
		var title=c.handbook.marker_title("five_laundry_back")
		if not check(not overlay.contact.is_finite() and not overlay.marker_labels.any(func(label): return label.text.begins_with(title)),"no destination text over the hand or the lock"): return false
		await capture_endpoint("slide")
		var yaw=p.yaw
		p.yaw+=PI/2; await step(7)
		if not check(overlay.marker_labels.any(func(label): return label.text.begins_with(title)),"looking away restores guidance without reopening the map"): return false
		p.yaw=yaw; await step(21)
		if not check(is_equal_approx(hardware.bolt.position.x,partial) and not c.public.five_day.world.laundry.latched,"release stops the bolt without awarding the lock"): return false
		if not await super.physical(task_id,move_to_station): return false
		if not check(c.five_day.hint("five_laundry_back").is_empty() and c.actions.hints(c.five_day.laundry.BACK).is_empty(),"neither collision target advertises reopening the locked door"): return false
		return check(hardware.bolt.position.x>partial and hardware.locked and not hardware.fingers.visible,"second pull seats it in the jamb")
	var ok=await super.physical(task_id,move_to_station)
	if task_id=="ticket": first_ticket=float(c.public.total_time)
	print("LAUNDRY_TIME ",task_id," ",float(c.public.total_time)-first_ticket)
	return ok

func route():
	if not check(current_endpoint()=="D2-02" and c.public.five_day.done.is_empty(),"unplayed laundry checkpoint"): return
	var bank=c.five_day.laundry.machines
	if not check(is_instance_valid(bank) and bank.is_inside_tree() and bank.covers==32 and not is_instance_valid(c.five_day.laundry.fittings),"all doors fitted before entering earshot"): return
	var shop=c.map.get_node("Buildings/B04")
	var kit=shop.get_node_or_null("Washhouse")
	if not check(is_instance_valid(kit) and kit.is_visible_in_tree() and kit.mesh.get_surface_count()==5 and kit.mesh.get_meta("shells").size()==6,"baskets and bins installed before entering the shop"): return
	process_frame.connect(observe)
	await super.route()
	process_frame.disconnect(observe)
	if not failures.is_empty(): return
	check(bank==c.five_day.laundry.machines,"spinning and opening keep the original doors")
	check(empty and printed and clear,"the dial reports a spare garment despite both empty machines")
	check(turning and stopped and tracked and worst_hinge_error<.0002,"spin comes to rest on host time, fitted lids follow both hinges under .2 mm: "+str(worst_hinge_error))
	check(clips.has("operator") and clips.operator==clips.get("five_laundry_back",""),"same played voice asset, not another actor reading the line")
	check(origins.size()==2 and origins[0].distance_to(origins[1])>1.5,"two different physical locations for that one voice")
	check(sounds.size()==4 and knock_heights.size()==3 and knock_heights[0]>knock_heights[1] and knock_heights[2]<.25,"motor, slide, detent, three descending knocks: "+str(sounds)+" "+str(knock_heights))
	check(c.public.five_day.items.get("cloth",false) and not c.public.five_day.items.get("wedge",false) and current_endpoint()=="D2-03","leave with the canvas, not the repair kit")
