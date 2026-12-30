extends "res://dev/qa_five_day_continuous.gd"
## Start at the actual saved end of the first courier visit. No prop grants,
## pose assignments, invented deadlines or fabricated story transitions.
const Rhythm=preload("res://scripts/campaign/drum_rhythm.gd")
var strikes=[]
var replies=[]
var sightlines=[]
var voices={}
var heard=[0,0]
var emitted=0
var footsteps=[]
var tracking=false
var crossed=-1.
var first_noise=-1.
var sampled=[]
var saw_hand=false

func listen():
	var laundry=c.five_day.laundry
	var trace=laundry.stride
	if trace.left_shop and crossed<0.: crossed=float(c.public.total_time)
	if trace.stage==0 and trace.extra and first_noise<0.:
		for voice in game.sound.spatial_pool:
			if voice.playing and voice.stream==game.sound.samples["step_wet"] and voice.global_position.distance_to(trace.figure.global_position)<.3:
				first_noise=float(c.public.total_time)
	if c.public.five_day.event=="D2-03" and not c.public.five_day.done.has("register"):
		if trace.contacts.size()>0 and (footsteps.is_empty() or trace.contacts.back()[0]!=footsteps.back()[0]):
			footsteps.append(trace.contacts.back())
		if trace.echoed>emitted and trace.stage<2:
			emitted=trace.echoed
			var at=float(c.public.total_time)-trace.DELAYS[trace.stage]
			for hit in footsteps:
				if absf(at-float(hit[0]))>.1: continue
				for voice in game.sound.spatial_pool:
					if not voice.playing or voice.stream!=game.sound.samples[hit[2]]: continue
					if voice.global_position.distance_to(hit[1]+Vector3.UP*.1)<.03:
						heard[trace.stage]+=1; break
		return
	var audio=c.dialogue_audio
	var source=audio.current.get("source_key","")
	if not voices.has(source) and audio.current.get("text","")==laundry.Feedback.OWN_WORDS and is_instance_valid(audio.current_voice) and audio.current_voice.player.playing:
		voices[source]=[float(c.public.total_time),audio.current_voice.player.stream.resource_path]
		print("OWN_WORDS ",source," ",voices[source])
	var setpiece=laundry.fittings
	if not is_instance_valid(setpiece): return
	if setpiece.played>strikes.size() and setpiece.touch.playing:
		strikes.append(float(c.public.total_time))
		if strikes.size()==2: capture_endpoint("tap")
	if setpiece.knocked>replies.size() and setpiece.taps.playing:
		replies.append(float(c.public.total_time))
		if replies.size()==1: capture_endpoint("reply")
	if p.arm_motion.knock_at>=0. and p.held_arms.is_visible_in_tree() and p.arm_motion.grip_error<.004: saw_hand=true

func physical(task_id: String,move_to_station: bool=true) -> bool:
	var ok=await super.physical(task_id,move_to_station)
	if ok and task_id=="voice":
		var s=c.public.five_day.world.laundry
		if not check(voices.has("operator") and voices.operator[0]<s.ready_at,"played the original reply before early stop"): return false
		if not check(voices.has("five_laundry_back") and voices.five_laundry_back[1]==voices.operator[1] and float(c.public.total_time)-voices.five_laundry_back[0]>1.5,"voice answered at the door before the bolt unlocks"): return false
	if ok and task_id=="latch":
		for i in 140:
			if replies.size()==3: break
			await step()
	if not ok or task_id!="load": return ok
	c.request("five_knock","",Rhythm.GLASS)
	if not check(c.public.five_day.world.laundry.get("beats",[]).is_empty(),"wrong aim cannot tap from the washer"): return false
	if not await walk("laundry_dryer",point("laundry_dryer")): return false
	await aim(c.targets[Rhythm.GLASS])
	await step(9); await capture_endpoint("drum")
	if not check(c.aim()==Rhythm.GLASS and c.five_day.hint(c.aim()).contains("敲"),"unlocked physical knock before cycle ends"): return false
	if not check(not c.five_day.laundry.fittings.cloth.visible and not c.item_intro.recent.has("laundry_ticket") and not c.item_intro.recent.has("dirty_sheet"),"no linen through closed glass and no stale receipt after deposit"): return false
	for pause in [21,43,8]:
		key(KEY_E); key(KEY_E,false)
		# Duplicate requests on the same beat cannot accelerate the machine.
		c.request("five_knock","",Rhythm.GLASS)
		await step(pause)
	var state=c.public.five_day.world.laundry
	print("RHYTHM_PLAYED ",state," hand=",saw_hand," impacts=",strikes)
	if not check(state.get("beats",[]).size()==3 and not state.collected and float(state.ready_at)-float(state.loaded_at)<4.9,"three measured taps shorten the cycle without granting the canvas"): return false
	if not check(Rhythm.valid(JSON.parse_string(JSON.stringify(state))) and not Rhythm.valid({"beats":[2,4]}) and not Rhythm.valid({"beats":[0,300,640,900]}) and not Rhythm.valid({"beats":[0,7000]}),"saved rhythm round trips; duplicate, oversized and out-of-cycle scores rejected"): return false
	await step(60); await capture_endpoint("ready")
	return check(c.five_day.laundry.fittings.cloth.is_visible_in_tree(),"tagged bundle presented after stop")

func step(count: int=1):
	await super.step(count)
	if not tracking or not is_instance_valid(c) or not is_instance_valid(p) or not c.active or game.ui_block: return
	var trace=c.five_day.laundry.stride
	if trace.left_shop: sampled.append(p.global_position)
	if c.public.five_day.event!="D2-03" or c.public.five_day.done.has("register"): return
	if not is_instance_valid(trace.figure) or not trace.figure.visible or trace.stage!=sightlines.size() or heard[trace.stage]<1: return
	if not game.clear_line(p.camera.global_position,trace.figure.global_position+Vector3.UP*1.4): return
	var who=trace.figure
	var held=Input.is_action_pressed("forward")
	var yaw=p.yaw; var pitch=p.pitch
	Input.action_release("forward")
	for frame in 8:
		var toward=who.global_position+Vector3.UP*1.35-p.camera.global_position
		p.yaw=lerp_angle(p.yaw,atan2(-toward.x,-toward.z),.55)
		p.pitch=atan2(toward.y,Vector2(toward.x,toward.z).length())
		await super.step()
	var rest=who.global_position
	var distance=p.global_position.distance_to(rest)
	sightlines.append(distance)
	var nearest=INF
	for at in sampled: nearest=minf(nearest,at.distance_to(rest))
	print("BACKTRACK ",trace.stage," at=",rest-c.ORIGIN," gap=",distance," path_error=",nearest," heard=",trace.echoed," streams=",heard)
	if not check(trace.seen_at>=0 and nearest<.24 and not who is CollisionObject3D,"the visitor is on the actual walked line without a hitbox"): return
	await super.step(71)
	check(rest.distance_to(who.global_position)<.01 and not who.moving and who.locomotion=="idle" and trace.played>0 and absf(trace.bend.tilt)>.4,"caught figure stops, tilts its head and answers")
	var receivers=c.map.get_node_or_null("MovableReceivers")
	if not check(who.is_in_group("silent_walkers") and not who.is_in_group("dialogue_actors") and is_instance_valid(receivers),"the double meets the road but cannot take over a conversation"): return
	var soles=0
	for k in receivers.used:
		var body_at=receivers.to_global(receivers.marks[k].origin)
		if receivers.shapes[k]==receivers.SOLE and body_at.distance_to(rest)<.36: soles+=1
	check(soles==2,"both actual shoes project onto the street")
	await capture_endpoint("turn-"+str(sightlines.size()))
	var ward=c.map.get_node("Buildings/B01/WardRails")
	if sightlines.size()==1:
		check(not is_instance_valid(trace.palm),"no early print on the first reply")
	elif rest.distance_to(c.ORIGIN+Vector3(-72.92,-.176,-25.295))<1.65:
		if not check(is_instance_valid(trace.palm) and trace.palm.get_parent()==ward and trace.palm.global_position.distance_to(rest+Vector3.UP*1.62)<2.5,"second reply leaves a mark on the physical ward window"): return
		var look=trace.palm.global_position-p.camera.global_position
		p.yaw=atan2(-look.x,-look.z)
		p.pitch=atan2(look.y,Vector2(look.x,look.z).length())
		await super.step(12)
		await capture_endpoint("ward-echo")
	p.yaw=yaw; p.pitch=pitch
	await super.step(26)
	check(not who.visible,"looking away clears the sighting")
	if held: Input.action_press("forward")

func route():
	if not check(current_endpoint() in ["D2-02","D2-03"] and c.public.five_day.done.is_empty(),"start from unplayed laundry scene or its street exit"): return
	var laundry=current_endpoint()=="D2-02"
	tracking=true
	process_frame.connect(listen)
	await super.route()
	process_frame.disconnect(listen)
	if current_endpoint()=="D2-04":
		check(crossed>=0. and first_noise>=crossed and first_noise-crossed<3.5,"actual spatial step just outside the shop")
		check(sightlines.size()==2 and sightlines[0]>sightlines[1] and heard.min()>0,"two actual spatial footsteps and sightings close the distance on the walk")
		check(not is_instance_valid(c.five_day.laundry.stride.palm) and not c.map.has_node("Buildings/B01/WardRails/ColdPalm"),"condensation has cleared from the actual pane")
		check(not is_instance_valid(c.five_day.laundry.stride.figure),"reflected figure released on reaching the fuel counter")
	if not laundry: return
	print("RHYTHM_REPLY ",replies," taps=",strikes)
	if not check(saw_hand,"actual local sleeve reaches the drum"): return
	if not check(replies.size()==3 and strikes.size()==3,"three glass strikes answered by three audible bolt impacts"): return
	for i in [1,2]:
		check(absf((strikes[i]-strikes[0])-(replies[i]-replies[0]))<.12,"door reproduces player's interval: "+str(i))
