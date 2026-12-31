extends "res://dev/qa_five_day_continuous.gd"
## Play D3-02 from the real handoff with the normal clock and 3D audio.
const Items=preload("res://scripts/campaign/physical_items.gd")
var shots={}
var heard={}
var sounds={}
var prompts=false
var opened_bag=false
var job=""
var pen_error=-1.
var palms={}

func snap(tag: String):
	if not shots.has(tag):
		shots[tag]=true; capture_endpoint(tag)

func displayed():
	if c.public.five_day.event!="D3-02": return
	var ward=c.five_day.clinic; var rig=ward.fittings
	if job in ["trolley","wheelchair"] and is_instance_valid(p.equipment):
		var push_pose=p.equipment.push
		if push_pose.active and push_pose.grip>=1.:
			var thing=ward.cart if job=="trolley" else ward.chair
			if not palms.has(job): palms[job]={"samples":0,"reach":0.,"wrist":0.}
			var sample=palms[job]
			sample.samples+=1
			if job=="wheelchair" and rig.listener.turn>.98:
				snap("patient")
				var center=rig.shutter.global_position
				if absf(thing.global_position.x-center.x+.51)<.09 and not shots.has("pass"):
					print("DOORWAY ",center-c.ORIGIN," chair=",thing.global_position-c.ORIGIN," hand=",push_pose.targets.right-c.ORIGIN)
					snap("pass")
			if push_pose.error>maxf(.025,sample.reach):
				print("PUSH_REACH ",job," ",sample.samples," delta=",push_pose.error," stance=",thing.to_local(p.global_position)," heading=",thing.rotation.y)
			sample.reach=maxf(sample.reach,push_pose.error)
			for side in ["left","right"]:
				var arm=push_pose.parts.filter(func(row):return row.side==side and row.copy.is_visible_in_tree())
				if arm.is_empty():
					sample.wrist=INF
					continue
				var sleeve=arm[0].copy
				var rig_view=sleeve.get_node(sleeve.skeleton)
				var wrist=sleeve.global_transform*rig_view.get_bone_global_pose(p.equipment.chains[side].hand)
				sample.wrist=maxf(sample.wrist,wrist.origin.distance_to(push_pose.targets[side]))
			if sample.samples==20: snap(job+"-grasp")
			if sample.samples==145: snap(job+"-straight")

func watch():
	var f=c.public.five_day
	if f.event!="D3-02": return
	var ward=c.five_day.clinic; var rig=ward.fittings
	if c.modal_key=="item_intro" or not c.actions.talking.is_empty(): prompts=true
	if job in ["cargo","trolley"] and (p.inventory.bag_open or p.inventory.equipped=="clinic_crate" or int(Items.owned(c.public,p.peer_id).get("clinic_crate",0))!=0): opened_bag=true
	if rig.snap.playing: sounds.strap=true
	if rig.knock.playing and rig.relay.light_energy>.1: sounds.rap=true
	for i in rig.wheels.size():
		if rig.wheels[i][0].playing: sounds[i]=true
	if job=="label" and c.aim()=="five_medical_table": snap("receipt")
	var phase=ward.demo.phase
	if phase=="supplies" and ward.demo.progress>.59 and not shots.has("open"):
		check(ward.demo.hands.opening and ward.demo.hands.package_error<.035,"both nurse wrists track the folded pad and the seal")
		snap("open")
	if phase=="record" and ward.demo.progress>.1 and ward.demo.hands.wrist_error<INF:
		pen_error=maxf(pen_error,ward.demo.hands.wrist_error)
	if phase in ["surface","supplies","record"] and ward.demo.progress>.42: snap(phase)
	var audio=c.dialogue_audio; var src=audio.current.get("source_key","")
	if src not in ["clinic_patient","clinic_echo"] or heard.has(src) or not is_instance_valid(audio.current_voice): return
	var voice=audio.current_voice.player
	if not voice.playing: return
	var box=c.actions.textbox
	var gate=c.targets.five_medical_isolation.global_position
	var outside=src=="clinic_echo"
	var side=voice.global_position.x-gate.x
	check(voice is AudioStreamPlayer3D and (side>.5 if outside else side<-1.),"question placed on the correct side of door: "+src)
	check(box.is_visible_in_tree() and box.speaker.text==("隔离门外" if outside else "轮椅病人"),"physical speaker in subtitle: "+box.speaker.text)
	heard[src]={"clip":voice.stream.resource_path,"pitch":voice.pitch_scale,"text":audio.current.text}
	print("WARD_VOICE ",src," ",voice.global_position-c.ORIGIN," pitch=",voice.pitch_scale," ",voice.stream.resource_path.get_file())

func push(task_id: String) -> bool:
	var ward=c.five_day.clinic
	var freight=task_id=="trolley"
	var body=ward.cart if freight else ward.chair
	var station="hospital_trolley" if freight else "hospital_wheelchair"
	if not await walk(station,point(station)): return false
	await aim(c.five_day.station_target(station))
	if not check(c.aim()==c.five_day.physical_key(station) and Input.get_vector("left","right","forward","back").is_zero_approx(),"stationary at "+task_id): return false
	var start=p.global_position
	key(KEY_E,true,true); await step(78)
	if not check(c.icon_hints.work.get("id","")==task_id and c.icon_hints.work.progress>0. and c.prompt.text.count("[ 按住 E ]")==1 and not c.interaction_indicator.visible,"push distance and progress stay on one ordinary prompt: "+task_id): return false
	key(KEY_E,false,true); await step(15)
	var parked=body.global_position; var feet=p.global_position
	var hand=p.equipment.push
	if not check(not hand.active and (not is_instance_valid(hand.sleeves) or not hand.sleeves.visible),"release the bar with both hands: "+task_id): return false
	await step(20)
	if not check(feet.z-start.z>.72 and feet.distance_to(p.global_position)<.02 and parked.distance_to(body.global_position)<.02 and not c.public.five_day.holds.has(task_id),"E moves both; release parks both: "+task_id): return false
	key(KEY_E,true,true)
	for i in 1200:
		if c.public.five_day.done.has(task_id) or c.failure: break
		if body.rotation.y<-.95 and body.rotation.y> -1.36:
			snap(task_id+"-bend")
		await step()
	key(KEY_E,false,true); await step(5)
	var sweep=palms.get(task_id,{})
	print("PUSH_SWEEP ",task_id," ",sweep)
	if not check(sweep.get("samples",0)>30 and sweep.wrist<.01,"both visible sleeve wrists stay on the moving handles: "+task_id): return false
	if not check(sweep.reach<.025,"the full character also reaches the handles through the corner: "+task_id): return false
	if not freight and not check(shots.has("patient") and shots.has("pass"),"the passenger looks back and both grips cross the swinging door"): return false
	return check(c.public.five_day.done.has(task_id) and shots.has(task_id+"-bend") and start.x-p.global_position.x>2.7,"same grip steers around real corner without W, strafe or mouse correction: "+task_id)

# The campaign is 3 km from world zero. Checking only visibility flags
# missed a badge that could quantize behind its plate on an actual walk.
func ink_on_lid(kit: Node3D) -> bool:
	var plaque=kit.get_node("LowerHinge/ClinicStock")
	var printed=root.get_texture().get_image()
	var viewport=p.camera.get_viewport().get_visible_rect().size
	var red=0
	for x in 36:
		for y in 17:
			var pos=plaque.mesh.center_offset+Vector3((x-17.5)*.005,(y-8)*.005,0)
			var uv=p.camera.unproject_position(plaque.to_global(pos))/viewport
			if not Rect2(Vector2.ZERO,Vector2.ONE).has_point(uv):continue
			var ink=printed.get_pixelv(Vector2i(uv*Vector2(printed.get_size())))
			if ink.r>.10 and ink.r>ink.g*1.55 and ink.r>ink.b*1.4:red+=1
	print("VISIBLE_CASE_INK ",red)
	return red>24

func demonstrate() -> bool:
	if not await walk("nurse",point("nurse")): return false
	await aim(c.targets.five_medical_nurse)
	if not check(c.aim()=="five_medical_nurse","normal aim selects the card and nurse"): return false
	if not check("按住 左键" in c.five_day.hint(c.aim()),"the demonstration is separate from the E handoff"): return false
	key(MOUSE_BUTTON_LEFT,true,true); await step(38)
	if not check(c.icon_hints.work.get("id","")=="surface" and not c.interaction_indicator.visible,"demonstration uses the regular hold chip"): return false
	key(MOUSE_BUTTON_LEFT,false,true); await step(5)
	var kit=c.five_day.clinic.kit
	var facing=kit.global_basis.z.normalized().dot((p.camera.global_position-kit.global_position).normalized())
	if not check(kit.is_visible_in_tree() and facing>.46 and kit.has_node("LowerHinge/ClinicStock"),"reserve case label faces the player at the nurse's desk"):return false
	var paused=float(c.public.five_day.holds.get("surface",{}).get("progress",0))
	await step(18)
	if not check(paused>0 and paused==c.public.five_day.holds.surface.progress,"letting go leaves the demonstration at this exact point"): return false
	key(MOUSE_BUTTON_LEFT,true,true)
	for i in 540:
		if c.public.five_day.done.has("record") or c.failure: break
		await step()
	await step(18); key(MOUSE_BUTTON_LEFT,false,true); await step(2)
	await capture_endpoint("signed")
	if not check(ink_on_lid(kit),"printed red pulse and case label survive at the actual world offset"):return false
	var s=c.public.five_day.world.clinic
	if not check(s.surface and s.supplies and s.recorded and not s.kit and c.five_day.clinic.medical_card.demo_written,"one hold shows all three gestures and never takes the kit"): return false
	return check(shots.has("surface") and shots.has("supplies") and shots.has("record"),"all three physical phases rendered")

func physical(task_id: String,move_to_station: bool=true) -> bool:
	job=task_id
	if task_id in ["trolley","wheelchair"]: return await push(task_id)
	if task_id=="label" and not HospitalVisit.exclusive(self,"five_medical_table"): return false
	if task_id=="kit":
		if not HospitalVisit.exclusive(self,"five_medical_nurse"): return false
		if not await HospitalVisit.pharmacy(self): return false
		if not await demonstrate(): return false
	if not await super.physical(task_id,move_to_station): return false
	var ward=c.five_day.clinic
	match task_id:
		"cargo":
			await step(26)
			await capture_endpoint("strapped")
			if not check(ward.fittings.locked==1 and ward.fittings.latch>.96 and c.public.five_day.world.clinic.crate_loaded,"one tap closes the real buckles"): return false
		"label":
			# The ledger changes on a physics tick; the table is presented in
			# _process. Check the very first frame the player can see afterwards.
			if DisplayServer.get_name()=="headless":
				await process_frame
				await physics_frame
			else:
				await RenderingServer.frame_post_draw
			if not check(ward.fittings.stamp.is_visible_in_tree() and ward.fittings.cloth.is_visible_in_tree()==c.public.five_day.world.hospital_visit.donated,"observed receipt and visible linen match prior handoff"): return false
		"door":
			# Stop and listen like a player; hearing the echo is not a quest lock.
			for i in 720:
				if heard.has("clinic_echo"): break
				await step()
			await step(30); await capture_endpoint("echo")
			if not check(is_instance_valid(ward.fittings.shutter) and ward.fittings.shutter.is_visible_in_tree(),"06 is on the moving door"): return false
			if not check(heard.keys()==["clinic_patient","clinic_echo"],"first the man in the chair, then the empty corridor"): return false
			var first=heard.clinic_patient; var second=heard.clinic_echo
			if not check(not first.clip.is_empty() and first.clip==second.clip and first.text==second.text and first.pitch>second.pitch,"same recorded question with a slower copy on the far side"): return false
	return true

func route():
	if not check(native_route_scheduler and current_endpoint()=="D3-02" and c.public.five_day.done.is_empty(),"live third morning before touching the cart"): return
	process_frame.connect(watch)
	RenderingServer.frame_post_draw.connect(displayed)
	await super.route()
	RenderingServer.frame_post_draw.disconnect(displayed)
	process_frame.disconnect(watch)
	if not failures.is_empty(): return
	check(pen_error>=0 and pen_error<.035,"writing wrist follows the pen, peak error in metres: "+str(pen_error))
	check(not opened_bag and not prompts,"no crate in the backpack or blocking dialogue menu")
	check(sounds.size()==5,"buckles, three moving wheel sets and a knock with the light: "+str(sounds))
	var bag=Items.owned(c.public,p.peer_id)
	check(current_endpoint()=="D3-03" and int(bag.get("medical_kit",0))==1 and int(bag.get("medical_card",0))==1,"a separate handoff puts one kit and its original card in the bag")
