extends "res://dev/qa_eye_focus.gd"
## Begin at the actual fourth-night pause save with shutter, inside latch
## and windows taken care of. Look; don't dispatch any task or E actions.
const Trail=preload("res://scripts/campaign/water_stair.gd")
var wet

func route():
	if not check(c.public.five_day.event=="D4-04" and c.public.five_day.done.has("repair_inner") and not c.public.five_day.done.has("sweep_lower"),"house ready to search"): return
	wet=c.five_day.lure.recovery.trail
	if not check(is_instance_valid(wet) and wet.echo_minute==1402 and wet.marks[0].size()==5,"separate steps, actual clock + 2"): return
	for k in Trail.KEYS.slice(1):
		if not check(c.targets[k].collision_layer==0,"no premature bedroom action: "+k): return
	for i in 4:
		if not await inspect(i): return
	check(c.public.five_day.done.has("sweep_2") and not c.public.five_day.done.has("rest") and not c.public.five_day.done.has("cache"),"room check does not settle the supplies or put anyone to bed")

func inspect(i: int) -> bool:
	var task=Trail.TASKS[i]
	var key=Trail.KEYS[i]
	var target=c.targets[key]
	if not await walk_target("look at "+key,key,point(key)): return false
	var complete=c.public.five_day.done.has(task)
	var origin=p.position
	var prior=game.pointer
	game.pointer=LensPointer.new()
	game.pointer.game=game
	game.pointer.focused=true
	lens_button(true,MOUSE_BUTTON_LEFT); await step(2); lens_button(false,MOUSE_BUTTON_LEFT); await step(3)
	if i==0:
		p.pitch=.72
		await step(62)
		if not check(not c.public.five_day.done.has(task),"entering the room and looking away leaves stairs alone"): return false
	await aim(target)
	var hint=c.five_day.hint(key)
	print("WET_EYE ",task," at=",p.camera.global_position-c.ORIGIN," sight=",c.aim()," looking=",c.five_day.interaction.looking(p,target)," accessible=",c.Reach.accessible(p,target)," finished on arrival=",complete," hint=",hint)
	if not check(c.five_day.interaction.looking(p,target) and not hint.contains("按住 E"),"clear line of sight without key work: "+task): return false
	if i==0:
		await step(8)
		p.pitch=.72
		await step(18)
		var hold=c.public.five_day.holds.get(task,{})
		var amount=float(hold.get("progress",-1))
		await step(50)
		if not check(amount>0 and not c.public.five_day.done.has(task) and is_equal_approx(float(c.public.five_day.holds[task].progress),amount),"a partial look stays put when turned away"):return false
		await aim(target)
	await capture_endpoint(task+"-eye")
	if not p.effective_flashlight():
		dispatched_key(KEY_F); dispatched_key(KEY_F,false)
		await step(22)
	await aim(target)
	if i==1 or i==3:
		lens_button(true)
		await step(19)
		if not check(p.study.held and p.camera.fov<46.,"look closer through the real walking camera"):return false
	for j in 221:
		if wet.checked[i] and wet.timers[i]>.57: break
		await step()
	print("WET_PROOF ",task," ",wet.timers," hold=",c.public.five_day.holds.get(task,{})," time=",wet.echo_minute)
	if not check(c.public.five_day.done.has(task) and wet.checked[i] and target.collision_layer==0 and wet.marks[i][0].is_visible_in_tree(),"surveyed clue and one receipt: "+task):return false
	await capture_endpoint(task+"-reveal")
	if i==0:
		await step(71)
		if not check(wet.next_foot==5,"the other three steps advance without the observer"): return false
		await capture_endpoint("stairs")
	if i>=2:
		if not check(not c.prompt.text.contains("躺下") and c.furniture.hint("furniture_a02_bed_03").is_empty(),"no rest invitation over the water"):return false
	if i==3:
		var stain=wet.marks[3][0].material_override.get_shader_parameter("dent")
		print("WET_DENT ",stain-c.ORIGIN," pixel=",p.camera.unproject_position(stain))
		if not check(stain.distance_to(target.global_position)<.181 and p.camera.is_position_in_frustum(stain),"reading is on the actual pillow"):return false
		dispatched_key(MOUSE_BUTTON_LEFT);dispatched_key(MOUSE_BUTTON_LEFT,false);await step(5)
		if not check(c.furniture.session(p.peer_id).is_empty(),"no accidental 左键 recline during emergency search"):return false
		await step(260)
		if not check(wet.timers[i]>4.21,"digits recede before the bedroom is left"): return false
		await capture_endpoint("dent")
	if p.study.held:
		lens_button(false)
		await step(16)
	game.pointer=prior
	if not check(p.position.distance_to(origin)<.138 and not c.panel.visible and not c.game.ui_block and c.five_day.local_hold.is_empty(),"no camera takeover, extra menu or key hold"):return false
	if p.effective_flashlight():
		dispatched_key(KEY_F);dispatched_key(KEY_F,false)
		await step(18)
	return true
