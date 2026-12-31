extends "res://dev/qa_safe07_transit.gd"
## Use the existing intake -> lobby -> 07 driver, including both meal choices,
## --unmarked, --from-intercom and --resume-car. No new save or network fields.
const Sight=preload("res://scripts/campaign/safe07_afterimage.gd")
const Glass=preload("res://scripts/campaign/safe07_silver.gd")

func check_roster():
	for count in range(1,9):
		var data={"stage":"intake","code":527,"five_day":{"injury":{"token":str(count).repeat(64),"part":"前臂"}}}
		var peers={}
		for i in range(1,count+1): peers[i]=str(i).repeat(64)
		var bands=Sight.Book.project(data,peers)
		var view={"stage":"morning","wristbands":bands,"replacement":Sight.Book.public_card(data),"safe07":{"live":{}}}
		for i in peers: view.safe07.live[str(i)]={"bed":i-1,"serial":bands[str(i)].serial}
		for i in peers:
			check(Sight.personal(view,i)==(i==count),"only the selected wrist sees the double")
			check(Glass.layers(view,i,false)==5 and Glass.layers(view,i,true)==(1 if i==count else 5),"hide no one but the local holder")
		check(Sight.bed(view)==count-1,"live mattress not historical stub")
		var stable=peers[count]
		peers[count]="9".repeat(64)
		view.wristbands=Sight.Book.project(data,peers)
		check(not Sight.personal(view,count) and Sight.bed(view)==-1,"reused slot does not inherit the impression")
		peers.erase(count); peers[87]=stable
		view.wristbands=Sight.Book.project(data,peers)
		view.safe07.live.erase(str(count))
		view.safe07.live["87"]={"bed":count-1,"serial":view.replacement.serial}
		check(Sight.personal(view,87) and Sight.bed(view)==count-1,"same wrist on a new peer")
		view.safe07.live["87"].ready=true
		check(Sight.bed(view)==-1,"a consenting sleeper never intersects a second body")
	check(not Sight.personal({"code":527},1),"an unprojected legacy view cannot guess from the story code")

func safe_intake_route():
	check_roster()
	await super.safe_intake_route()

func walk_line(label: String,to: Vector3,sprint: bool=false,precision: float=.18) -> bool:
	if not await super.walk_line(label,to,sprint,precision): return false
	if label=="actual SAFE-07 station: register":
		var eye=c.safe07.afterimage
		await aim(c.targets.register)
		for tick in 195:
			if eye.timed.is_empty(): break
			await step()
		var before=c.public.evidence.duplicate(true)
		key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false); await step(11)
		if not check(eye.recognized and eye.caption.text=="回来了呀。" and eye.number.text==c.public.replacement.serial,"the earlier greeting has the unissued number"): return false
		for tick in 120:
			if eye.caption.text=="到了就好。": break
			await step()
		if not check(eye.caption.text=="到了就好。" and not c.safe07.live_row(p.peer_id).register and before==c.public.evidence,"the clerk resumes; replay cannot sign or file anything"): return false
	return true

func capture_endpoint(tag: String="endpoint"):
	if tag=="safe07-own-bed":
		var eye=c.safe07.afterimage
		var cloth=eye.sheet.material_override
		if not check(eye.sheet.is_visible_in_tree() and eye.slot==c.safe07.live_row(p.peer_id).bed and c.safe07.hint(c.aim()).contains("按下被角"),"the lit bunk can be checked without consenting to sleep"): return
		key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false); await step(14)
		check(cloth.get_shader_parameter("touch")>.6,"dent begins at the near corner")
		for tick in 84:
			if cloth.get_shader_parameter("answer")>.78: break
			await step()
		check(cloth.get_shader_parameter("answer")>.78 and c.safe07.ready.is_empty(),"the opposite shoulder rises before bed consent")
	if tag=="thirteenth":
		var food=c.safe07.serving_bowls[0].get_node("RiceAndStew")
		check(is_equal_approx(food.scale.x*food.scale.x,.5) and c.safe07.afterimage.crumbs.is_visible_in_tree(),"the actual spare bowl is already half eaten")
		var before=c.public.evidence.duplicate(true)
		key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false); await step(27)
		check(food.scale.x*food.scale.x<.43 and before==c.public.evidence,"tap draws a reply without choosing either branch")
		await step(57)
	if tag in ["lift-descending","lift-extra"] and DisplayServer.get_name()!="headless":
		var mirror=c.safe07.transfer.cabin.mirror
		check(is_instance_valid(mirror.camera) and mirror.camera.cull_mask==(1 if tag=="lift-extra" else 5),"look back into the same car before and after the phantom relay")
		check(c.public.safe07_dispatch.aboard==1 and p.avatar.visible and (p.camera.cull_mask&4)==0,"one real occupant, no change to the original eye")
	await super.capture_endpoint(tag)

func check_watch_tape() -> bool:
	var box=c.safe07.fittings.intercom
	var original=box.tape
	var cursor=original.time
	var facts=c.public.evidence.duplicate(true)
	key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false)
	if not check(box.on_corridor() and box.corridor.personal and box.corridor.subject.appearance==original.double.appearance,"the extra feed borrows the recorded identity, not another actor"): return false
	var channel=box.corridor
	box.scrub(box.glass.position.x+box.SPAN*.5)
	key(KEY_E); key(KEY_E,false)
	await step(4)
	if not check(channel.frame==47 and not box.can_report() and original.time==cursor and c.public.evidence==facts,"a full corridor reel cannot authorise or move the original"): return false
	var blank=box.Corridor.new()
	root.add_child(blank); blank.prepare(c.public,87,null)
	blank.rolling=false; blank.seek(channel.frame)
	check(blank.mark.text==channel.mark.text and not is_instance_valid(blank.subject) and not channel.subject.is_in_group("dialogue_actors"),"two clocks agree; the observer sees an empty corridor")
	blank.free()
	await capture_endpoint("afterimage-corridor")
	key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false)
	if not check(not box.on_corridor() and not box.dragging and box.tape==original and original.time==cursor,"return to the exact source transport, not a replacement take"): return false
	return await super.check_watch_tape()
