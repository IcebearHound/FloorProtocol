extends "res://dev/qa_bedside_relay.gd"
## Two real games from the saved desk. Rehouse to declared mark positions to
## isolate the phone, shared credentials, transport and reconnect (not walking).
const Trip=preload("res://dev/qa_night_trip.gd")
var e
var return_trip=false

func same_call() -> bool:
	if not s().has("line"): return false
	return e.Call.Fare.sent(s())==return_trip and s().line.invited!=return_trip

func expected_event(): return "E-02"

func s() -> Dictionary:
	return c.public.five_day.world.evacuation

func mark_player(id: int,at: Vector3):
	c.rehouse_player(id,at)
	c.public=c.model.public_view()
	c.sync_state()

func report(label):
	print("PLATFORM ",label," aim=",c.aim()," at=",p.position-c.ORIGIN," prompt=",c.prompt.text," notice=",c.notice.text)

func stage_task(id: String,station: String,target: String) -> bool:
	if id=="train":
		mark_player(1,c.ORIGIN+e.entry+Vector3(.12,0,4.42))
		p.yaw=0.; p.pitch=-.22
		await step(20)
		var ghost=e.route.phantom
		var trail=e.transfer.tracks.tiles.get_shader_parameter("trail")
		if return_trip:
			if not check(not ghost.is_visible_in_tree() and trail==0.,"no unlisted passenger crosses onto the boarding line"): return false
		elif not check(ghost.is_visible_in_tree() and ghost.position.distance_to(e.entry)<2. and trail==1.,"an invitation brings the caller and wet prints to the actual door"): return false
		await shot("boarding-line")
	mark_player(1,c.five_day.approach(station))
	await step(22)
	if id=="train":
		return check(await Trip.pass_impostors(c),"automatic stops do not collect anyone on the platform")
	if not await focus_on(target): return false
	await take()
	return await wait_for(func(): return c.public.five_day.done.has(id),"real action "+id,8.)

func phone_test() -> bool:
	var at=c.five_day.approach("station_phone")
	var point=at+Vector3(.52 if host else -.52,0,.12)
	if host:
		mark_player(1,point)
		mark_player(c.ready_peers.keys()[0],at+Vector3(-.52,0,.12))
		write("position")
	elif not await wait_for(func():return marked("position"),"declared phone positions"): return false
	# The file flags synchronize the test, not the game's reliable pose
	# channel. Wait for the actual local camera to reach the phone.
	if not await wait_for(func():return p.position.distance_to(point)<.23,"authoritative phone mark reached locally",12.): return false
	await step(12)
	report("phone-mark")
	if not await focus_on("five_evac_phone"): return false
	if not check(e.route.phantom.is_visible_in_tree() and e.route.phantom.position.distance_to(e.transfer.desk)<3.,"both clients see one caller before pickup"): return false
	await take()
	if not check(c.modal_key=="five_evac_record" and c.field_panel.keys[KEY_R].is_visible_in_tree(),"incoming visible to both"): return false
	var handset=c.field_panel.keys[KEY_R]
	if not await join_at("lift"): return false
	return_trip=e.Call.Fare.kept(c.public) and not "--invite" in OS.get_cmdline_user_args()
	if not host: await take(KEY_Q if return_trip else KEY_E)
	if not await wait_for(same_call,"guest's choice arrives on shared circuit",5.): return false
	if not check(s().live.size()==2 and not s().boarded,"two people, no third identity"): return false
	if not check(not e.route.phantom.visible,"the unlisted figure has left the phone on both clients"): return false
	await shot("returned" if return_trip else "invited")
	if not await join_at("invite"): return false
	if host: await take(KEY_R)
	if not await wait_for(func(): return e.Call.phase(c.public.five_day,c.public.total_time)=="reply","community answers both sets",6.): return false
	await step(10)
	var buttons=c.field_panel.keys
	if not check(is_instance_valid(handset) and handset==buttons.get(KEY_R),"same handset stays up from pickup to reply"): return false
	if not check(not buttons[KEY_E].is_visible_in_tree() and buttons[KEY_Q].is_visible_in_tree()!=host,"only missing guest gets registration, no early confirmation"): return false
	await shot("pending")
	if not await join_at("missing"): return false
	if not host: await take(KEY_Q)
	var clear=await wait_for(func(): return c.public.five_day.done.has_all(["answer","terminal"]) and not c.panel.visible,"guest registration completes the shared reply and clears both handsets",8.)
	if not clear:
		print("PLATFORM_CALL ",side," revision=",c.public.get("revision")," done=",c.public.five_day.done.keys(),
			" registered=",e.Checks.registered_here(s()),"/",s().live.size()," phase=",e.transfer.handset_phase,
			" panel=",c.modal_key," visible=",c.panel.visible," original_key=",is_instance_valid(handset))
		return false
	if not check(s().sources.callback.registry.size()==2 and same_call(),"stranger stays out of the verified roster"): return false
	return await join_at("line-clear")

# Reach gates the E prompt. Both residents must be at the counter, but the
# companion holds the pen for two distinct applications, in that order.
func reception_desk(patient_here: bool) -> bool:
	var safe=c.safe07
	var other=c.ready_peers.keys()[0] if host else 1
	var patient=p.peer_id if patient_here else other
	var signer=other if patient_here else p.peer_id
	var band=safe.live_row(patient).serial
	var stop=c.map.to_global(preload("res://scripts/campaign/safe07_route.gd").APPROACH.register+Vector3.UP*.02)
	var offset=Vector3.RIGHT*.36
	if host:
		mark_player(1,stop-offset)
		mark_player(other,stop+offset)
	var point=stop-offset if host else stop+offset
	if not await wait_for(func():return p.global_position.distance_to(point)<.23,"authoritative reception mark reached locally",12.): return false
	if not await focus_on("register"): return false
	if not check(safe.in_reach(p,"register") and safe.live_row(patient).get("needs_signer",false) and not safe.live_row(signer).get("needs_signer",false),"both in reach and only the patient needs a helper"): return false
	if not await join_at("at-desk"): return false
	if safe.Roll.pending(c.public):
		if not patient_here:
			await take()
			if not check(c.panel.visible and c.modal_key==safe.Roll.KEY,"open the duplicate entry before signing"): return false
			await take(KEY_1)
		if not await wait_for(func():return c.public.evidence.has("line_verified") and not c.panel.visible,"line correction is visible to both",6.): return false
	for subject in [signer,patient]:
		var own=subject==signer
		var label="personal" if own else "assisted"
		var prompt=c.actions.context_hints("register")
		var expected="核对清单" if own else "替伤员 "+band
		var correct="[ 按住 E ]" in prompt and expected in prompt
		if patient_here: correct="等队友代签" in prompt and "按住 E" not in prompt
		if not check(correct and not safe.live_row(subject).register,"role-specific registration prompt before "+label+" signature"): return false
		await shot(label+"-prompt")
		if not await join_at(label+"-prompt"): return false
		if not patient_here: key(KEY_E)
		var writing=func():
			var job=c.public.safe07.activities.get(str(signer),{})
			return job.get("action","")=="register" and job.get("subject",0)==subject
		var started=await wait_for(writing,"the companion starts the "+label+" signature for the right applicant",4.)
		var signed=started and await wait_for(func():return safe.live_row(subject).get("register",false),"both peers receive the "+label+" signature",8.)
		if not patient_here: key(KEY_E,false)
		if not signed:
			report(label)
			print("PLATFORM_DESK ",side," signer=",signer," subject=",subject," live=",c.public.safe07.live," activities=",c.public.safe07.activities)
			return false
		var patient_signed=subject==patient
		if not check(safe.live_row(signer).register and safe.live_row(patient).register==patient_signed and safe.live_row(patient).serial==band,"signature belongs to the correct wristband: "+label): return false
	return check(c.handbook.destination()=="medical" and not safe.live_row(patient).get("needs_signer",false),"both residents can proceed to the doctor")

func play_scene():
	p=game.local_player; game.pointer.engaged=true; e=c.five_day.evacuation
	if not host and not await wait_for(func():return c.arrival_epoch==c.session_clock_epoch,"lobby pose received",20.): return
	await step(36)
	if not await join_at("spawn") or not await phone_test(): return
	if host:
		if not check(c.handbook.destination()=="five_evac_medic","verified line goes straight to the nurse"): return
		if not await stage_task("medical","station_medic","five_evac_medic"): return
		if not await stage_task("train","train_door","five_evac_train"): return
		await step(65)
		var car=c.ORIGIN+Vector3(e.entry.x,e.entry.y,e.interior.get_center().z)
		mark_player(c.ready_peers.keys()[0],car+Vector3(-.75,.04,0))
		mark_player(1,car+Vector3(.42,.04,0))
	if not await wait_for(func():return e.ride.active(c.public),"party boards automatically",155.): return
	if not check(s().manifest.size()==2 and s().walkers.size()==2 and same_call(),"both people remain on foot as the doors close"): return
	if not check(await Trip.visit_doctor(c,step),"only the injured passenger takes the indicated seat"): return
	if not check(s().walkers.size()==1 and not s().walkers.has(s().card_return.token),"the companion remains free to walk"): return
	var index=e.ride.slot(c.public,p.peer_id)
	if not await wait_for(func():return s().ride_seconds>=6.,"card reaches patient",12.): return
	var received=is_instance_valid(e.ride.receiver) and e.ride.receiver.is_visible_in_tree()
	var patient_here=e.ride.patient(c.public)==p
	if not check(received==patient_here and e.ride.card.is_visible_in_tree(),"only the patient gets the first-person sleeve, both see the same returned card"): return
	await shot("handoff")
	if not await wait_for(func():return is_instance_valid(e.stranger) and e.route.phantom.visible,"both see the extra passenger",20.): return
	await shot("before")
	if not await join_at("ghost"): return
	if host:
		if not await wait_for(func():return s().waiting.size()==1,"disconnect freezes vehicle",7.): return
		var at=s().ride_seconds
		var near=s().watch.near
		await step(45); await shot("waiting")
		if not check(is_equal_approx(s().ride_seconds,at) and is_equal_approx(s().watch.near,near) and c.model.valid(c.model.data),"absence also freezes the approaching stranger"): return
		if not await wait_for(func():return c.ready_peers.size()==1 and s().waiting.is_empty(),"same guest returns to the moving train",170.): return
	else:
		game.return_menu()
		await game.campaign_loading.drain_requests()
		await step(90)
		game.join_game("127.0.0.1:"+str(port))
		if not await wait_for(ready,"rejoin train via lobby",155.): return
		p=game.local_player; game.pointer.engaged=true; e=c.five_day.evacuation
		await step(18)
	if not check(e.ride.slot(c.public,p.peer_id)==index and s().manifest.size()==2 and p.traversing and s().watch.gone<0.,"reconnected party keeps the same two seats and live stranger"): return
	if not check(not p.camera.get_cull_mask_value(3) and not p.arm_motion.overlay.visible and p.equipment.current_item.is_empty(),"seated view excludes local limbs and equipment even after reconnect"): return
	if not await join_at("back"): return
	if not check(same_call(),"the choice survives reconnect"): return
	if not host:
		for i in (142 if return_trip else 90):
			if s().watch.gone>=0.: break
			var face=c.ORIGIN+e.Stranger.feet(e,s())+Vector3.UP*1.56
			var sight=(face-p.camera.global_position).normalized()
			p.apply_mouse_look(Vector2(wrapf(p.yaw-atan2(-sight.x,-sight.z),-PI,PI),p.pitch-asin(sight.y))/game.sensitivity)
			await step(2)
			if i==20: await shot("watch")
	if not await wait_for(func():return s().watch.gone>=0. and not e.route.phantom.visible,"guest's mouse alone clears the aisle on both machines",7.): return
	if return_trip:
		if not check(s().watch.near==0. and e.stranger.returned,"the ticket clerk never approached the two seats"): return
	await shot("clear")
	var trip=preload("res://dev/qa_night_trip.gd").new()
	var arrival=func():
		trip.advance(c)
		return c.public.stage=="intake" and not p.traversing
	var reached=await wait_for(arrival,"both clients clear separate sidings, walk through the right gate and view the handoff",117.)
	trip.release()
	if not reached: return
	if not check(trip.turned and trip.unlatched and s().junction.turnback.passed.size()==2,"return, release and both station results survive rejoin"): return
	if not check(s().arrived and s().manifest.size()==2 and s().watch.gone>=0.,"arrival preserves the real passenger count and outcome"): return
	if not check(c.safe_guidance().key=="register" and c.handbook.destination()=="register" and not c.safe07.live_row(p.peer_id).get("register",true),"first reception packet directs each unregistered resident to the desk"): return
	if not await Trip.reception(self) or not await reception_desk(patient_here): return
	await join_at("end")
