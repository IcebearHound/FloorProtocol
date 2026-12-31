extends SceneTree
## Fresh-save route: no event/item prefill, player teleport, or forced-open doors.
## Desktop focus is isolated; movement/collision, task keys, and menus are real.
const HospitalVisit=preload("res://dev/qa_clinic_visit.gd")
class ReviewPointer extends "res://scripts/pointer_policy.gd":
	func gameplay(): return true
	func owns_focus(): return true
	func _desktop_capture_allowed(): return false
var game
var c
var p
var checks=0
var failures=[]
var journeys=[]
var steps=0
var qa_timing="accelerated"
const NATIVE_5X="native_5x"
var native_route_scheduler=false
var manual_game_steps=0
var suspended_game_ticks=0
var alley_return={}
var updraft_checked=false
var native_scheduler_start={}
var case_trace_rows=[]
var case_trace_mode=""
var safe07_evidence={}
var safe07_serving_id=0
var safe07_voice_trace=[]
var safe07_voice_signature=""
var survival_receipts=[]
var experience_timeline=[]
var experience_started_ms=0
var experience_signature=""
var phone_open_count=0
var phone_was_open=false
var call_timings=[]
var call_skip_inputs=[]
var saved_junction={}
const Survival=preload("res://dev/qa_survival_inputs.gd")
const DT=1.0/60.0
const ENDPOINTS=["D1-01","D1-02","D1-03","D1-04","D1-05","D2-01","D2-02","D2-03","D2-04","D3-01","D3-02","D3-03","D3-04","D3-05","D3-06","D4-01","D4-02","D4-03","D4-04","D5-01","D5-02","D5-03","D5-04","D5-05","D5-06","D5-07","E-01","E-02","intake","safe_night","morning","facility"]
func current_endpoint() -> String:
	return str(c.public.stage) if c.public.stage in ["intake","safe_night","morning","facility"] else str(c.public.five_day.event)
func wants_after(event: String) -> bool:
	return ENDPOINTS.find(OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_STOP"))>ENDPOINTS.find(event)
func _initialize(): call_deferred("run")
func check(ok: bool,title: String) -> bool:
	checks+=1; print("PASS " if ok else "FAIL ",title)
	if not ok: failures.append(title)
	return ok
func step(count: int=1):
	for i in count:
		if native_route_scheduler:
			steps+=1; await physics_frame; continue
		# Match the game's complete campaign physics dispatch, including vitals.
		manual_game_steps+=1
		game._physics_process(DT); steps+=1
		await physics_frame
func audit_native_tick():
	if not game.is_physics_processing() or not c.is_processing(): suspended_game_ticks+=1

func begin_route_scheduler():
	if qa_timing in ["realtime",NATIVE_5X]:
		native_route_scheduler=true; game.set_physics_process(true); c.set_process(true)
		native_scheduler_start={"wall_msec":Time.get_ticks_msec(),"engine_physics_frame":Engine.get_physics_frames(),"model_total_time":float(c.model.data.total_time)}
		if qa_timing==NATIVE_5X: physics_frame.connect(audit_native_tick)
		physics_frame.connect(trace_case_before_tick)
		physics_frame.connect(trace_safe07_voice)
	print("CONTINUOUS_SCHEDULER ",scheduler_diagnostic())
func trace_safe07_voice():
	if not is_instance_valid(c) or not c.active or c.map_kind!="intake": return
	var audio=c.dialogue_audio; var voice=audio.current_voice
	var current=audio.current
	if current.is_empty(): return
	var present=is_instance_valid(voice) and is_instance_valid(voice.player)
	var playing=present and voice.player.playing
	var stream=voice.player.stream if present else null
	var signature=str(current.get("id",0))+str(playing)+str(present and voice.active)
	if signature==safe07_voice_signature: return
	safe07_voice_signature=signature
	var clip=preload("res://scripts/dialogue/qwen_voice.gd").lookup(str(current.speaker),str(current.text))
	var row={"entry":current.duplicate(true),"model_time":float(c.model.data.total_time),"wall_msec":Time.get_ticks_msec(),"physics_frame":Engine.get_physics_frames(),"process_frame":Engine.get_process_frames(),"has_voice":present,"active":present and voice.active,"playing":playing,"positional":present and voice.positional,"stream_class":stream.get_class() if stream!=null else "","stream_count":stream.stream_count if stream is AudioStreamPlaylist else 1 if stream!=null else 0,"stream_seconds":stream.get_length() if stream!=null else 0.0,"catalog_entry":clip,"caption_until":audio.caption_until}
	safe07_voice_trace.append(row)
	print("SAFE07_VOICE_TRANSITION ",JSON.stringify(row))
func trace_experience():
	if not is_instance_valid(c) or not c.active or not c.public.has("five_day"): return
	var open=c.panel.visible and c.modal_key=="handbook"
	if open and not phone_was_open: phone_open_count+=1
	phone_was_open=open
	var view=c.public; var f=view.five_day
	var repair=f.get("world",{}).get("repair_tool",{})
	var repair_phase=str(repair.get("mode",""))+"/"+str(repair.get("work_line",0))
	var replay=c.dialogue_audio.replay if c.get("dialogue_audio")!=null else null
	var replay_active=replay.active if replay!=null else false
	var signature=str(view.stage)+str(f.event)+JSON.stringify(f.done)+str(view.get("funds",0))+c.modal_key+str(p.inventory.equipped)+repair_phase+str(replay_active)
	if signature==experience_signature: return
	experience_signature=signature
	var at=p.position-c.ORIGIN
	var row={"wall_seconds":(Time.get_ticks_msec()-experience_started_ms)/1000.0,"model_seconds":float(view.get("total_time",0)),"physics_frame":Engine.get_physics_frames(),"render_frame":Engine.get_process_frames(),"paused":c.paused,"ui_block":game.ui_block,"modal":c.modal_key,"held":p.inventory.equipped,"stage":view.stage,"event":f.event,"done":f.done.keys(),"history":f.history.duplicate(),"funds":view.get("funds",0),"position":[at.x,at.y,at.z],"phone_openings":phone_open_count}
	row["repair_phase"]=repair_phase
	row["repair_elapsed"]=float(repair.get("elapsed",0))
	row["replay_active"]=replay_active
	experience_timeline.append(row)
	print("EXPERIENCE_MILESTONE ",JSON.stringify(row))

func opening_click(control: Control,label: String,refresh: Callable=Callable()) -> bool:
	if not check(is_instance_valid(control) and control.is_visible_in_tree() and control is BaseButton and not control.disabled,"opening exposes enabled real control: "+label): return false
	# Simulated physics can run several times between layout passes.
	# Let the actual handset animation and scroll settle before hit testing.
	var raising=c.handbook.phone.device.motion
	if is_instance_valid(raising):
		for frame in 60:
			if not raising.is_running(): break
			await process_frame
	if refresh.is_valid(): control=refresh.call()
	if not is_instance_valid(control) or not control.is_inside_tree(): return check(false,"missing target after raising phone: "+label)
	var ancestor=control.get_parent()
	while ancestor!=null and not ancestor is ScrollContainer: ancestor=ancestor.get_parent()
	if ancestor is ScrollContainer: ancestor.ensure_control_visible(control)
	await process_frame; await process_frame
	await step(3)
	# A normal phone page refresh can replace controls while scrolling settles.
	# Observe its current guided target before deriving actual click coordinates.
	if refresh.is_valid(): control=refresh.call()
	if not check(is_instance_valid(control) and control.is_visible_in_tree() and control is BaseButton and not control.disabled,"opening click target remains current after layout settles: "+label): return false
	var at=control.get_global_transform_with_canvas()*(control.size*.5)
	var motion=InputEventMouseMotion.new(); motion.position=at; motion.global_position=at; root.push_input(motion,true)
	for down in [true,false]:
		var input=InputEventMouseButton.new(); input.position=at; input.global_position=at; input.button_index=MOUSE_BUTTON_LEFT; input.pressed=down; root.push_input(input,true)
	await step(15)
	return true

func phone_opening() -> bool:
	var intro=c.five_day.phone_intro
	if intro.current(c.public).is_empty(): return true
	if not c.panel.visible: key(KEY_TAB); key(KEY_TAB,false); await step(6)
	if not await ready_phone(): return false
	var needs_pack=not c.public.five_day.done.has("data_pack")
	var before=c.social.cents()
	for attempt in 28:
		var current=intro.current(c.public)
		if current.is_empty(): break
		var overlay=intro.overlay
		if not is_instance_valid(overlay) or not is_instance_valid(overlay.target): await step(30); continue
		if overlay.target is BaseButton:
			if not await opening_click(overlay.target,str(overlay.target.name),func(): return intro.overlay.target if is_instance_valid(intro.overlay) else null): return false
		else: await step(30)
	if not check(intro.STEPS.all(func(id): return c.public.five_day.done.has(id)),"real connection, purchase and SMS controls complete current opening"): return false
	if needs_pack and not check(c.social.cents()==before-100,"opening data pack charges exactly the real one-yuan purchase"): return false
	if not check(c.public.five_day.branches.get("repair_sms_sent",false) and c.public.five_day.world.actors.has("repair"),"actual SMS summons the booked repair visitor"): return false
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(6)
	return check(not game.ui_block,"opening phone closes and returns control")

func draw_pickup(key_name: String) -> bool:
	for i in 100:
		var cue=c.item_intro.grip
		if is_instance_valid(cue) and cue.visible and cue.item==key_name: break
		await step()
	await step(12)
	await capture_endpoint("hand-"+key_name)
	if key_name=="window_boards":
		var boards=c.five_day.window.emergency
		if not check(c.aim()!=boards.KEY and boards.hint(boards.KEY).is_empty() and not c.prompt.text.contains("拿起应急板"),"no ghost plank pickup on a solid stack or in occupied hands: "+key_name): return false
	var grip=c.item_intro.grip
	if not check(not game.ui_block and not c.panel.visible and p.inventory.equipped!=key_name and p.inventory.available(key_name,p) and is_instance_valid(grip) and grip.visible and grip.item==key_name,"single pickup keeps movement and offers only the owned item: "+key_name):
		print("GRIP_MISSING pending=",c.item_intro.pending," ui=",c.modal_key," gear=",p.inventory.equipped," shown=",c.item_intro.shown," cue=",grip.item if is_instance_valid(grip) else "absent")
		return false
	key(KEY_T); key(KEY_T,false); await step(10)
	if not check(grip.raised and p.inventory.equipped==key_name and not game.ui_block,"T raises the real item in the world: "+key_name): return false
	await step(30)
	if key_name=="parcel":
		return check(c.five_day.carrying(c.public,p.peer_id) and is_instance_valid(c.five_day.parcel) and c.five_day.parcel.visible,"same unique parcel remains in actual custody and has its world model")
	return true

func take_out_owned(key_name: String) -> bool:
	if p.inventory.equipped==key_name: return await acknowledge_items()
	if c.modal_key=="item_intro":
		var direct=c.panel_body.find_child("TakeOut_"+key_name,true,false)
		if is_instance_valid(direct):
			await capture_endpoint("take-out-"+key_name)
			if not await opening_click(direct,"take out "+key_name): return false
			await step(40)
			return check(p.inventory.equipped==key_name,"explicit acquisition control equips already-owned item: "+key_name)
	if not await acknowledge_items(): return false
	var quick=c.campaign_inventory.quick.find(key_name)
	if quick>=0:
		key(KEY_1+quick); key(KEY_1+quick,false); await step(40)
	else:
		key(KEY_B); key(KEY_B,false); await step(6)
		if not check(c.modal_key=="handbook" and c.handbook.page=="inventory","B opens real backpack for owned item"): return false
		var selected: Button
		for slot in c.campaign_inventory.bag_buttons:
			if slot.item==key_name: selected=slot; break
		await capture_endpoint("backpack-"+key_name)
		if not await opening_click(selected,"backpack item "+key_name): return false
		var handset=c.handbook.phone
		if not check(handset.selected_item==key_name,"real bag selects the requested item"): return false
		var take=handset.inventory_use if c.campaign_inventory.use_places_in_hand(key_name) else handset.inventory_equip
		if not await opening_click(take,"equip selected backpack item"): return false
		await step(40)
	if not check(p.inventory.equipped==key_name,"actual backpack/quickbar equips already-owned item: "+key_name): return false
	if not check(not game.ui_block,"equipping returns control to the player"): return false
	if key_name=="parcel":
		return check(c.five_day.carrying(c.public,p.peer_id) and is_instance_valid(c.five_day.parcel) and c.five_day.parcel.visible,"same unique parcel remains in actual custody and has its world model")
	return true
func trace_case_before_tick():
	if not is_instance_valid(c) or not is_instance_valid(p) or not c.active or c.map_kind!="home" or c.public.get("five_day",{}).get("event","") not in ["E-01","E-02"]: return
	var route=c.five_day.evacuation.route
	if route.e==null: return
	var cargo=route.state().get("cargo",{})
	var mode=str(cargo.get("mode",""))
	if mode=="held":
		var hands=route.hand_rigs.get(1)
		var inventory=p.inventory
		case_trace_rows.append({"wall":Time.get_ticks_msec(),"physics":Engine.get_physics_frames(),"process":Engine.get_process_frames(),"position":p.position-c.ORIGIN,"live":route.live_player(p,true),"downed":p.downed,"hidden":p.hidden,"captured":p.captured,"traversing":p.traversing,"ladder":c.access.riders.has(1),"bag":inventory.bag_open,"busy":inventory.busy(p),"monitor":p.monitor,"hold":p.hold_progress,"contact":route.case_contact.duplicate(true),"acquire":route.cargo_acquire,"skin_ticks":hands.snapshot.get("ticks",-1) if is_instance_valid(hands) else -1,"skin_hands":hands.snapshot.get("hands",{}).duplicate(true) if is_instance_valid(hands) else {},"usable":hands.usable() if is_instance_valid(hands) else false})
		if case_trace_rows.size()>8: case_trace_rows.pop_front()
	if mode!=case_trace_mode:
		print("CARGO_MODE_CHANGE wall=",Time.get_ticks_msec()," physics=",Engine.get_physics_frames()," process=",Engine.get_process_frames()," mode=",mode," cargo=",cargo)
		if case_trace_mode=="held" and mode=="ground": print("CARGO_BEFORE_DROP ",case_trace_rows)
		case_trace_mode=mode
func scheduler_diagnostic() -> Dictionary:
	var mode="native_5x_from_entry" if qa_timing==NATIVE_5X else "native_realtime_after_route_ready"
	var data={"mode":mode if native_route_scheduler else "manual_accelerated_or_initialization",
		"game_physics_enabled":game.is_physics_processing(),"chapter_process_enabled":c.is_processing(),
		"manual_game_steps":manual_game_steps,"suspended_game_ticks":suspended_game_ticks,
		"steps_meaning":"route frame waits; native ticks also continue during captures" if native_route_scheduler else "manual Game physics dispatches"}
	if native_route_scheduler:
		data["wall_seconds_since_switch"]=(Time.get_ticks_msec()-int(native_scheduler_start.wall_msec))/1000.0
		data["engine_physics_frames_since_switch"]=Engine.get_physics_frames()-int(native_scheduler_start.engine_physics_frame)
		data["model_seconds_since_switch"]=float(c.model.data.total_time)-float(native_scheduler_start.model_total_time)
	return data
func key(code: int,pressed: bool=true,poll: bool=false):
	var event=preload("res://dev/pointer_phone_input.gd").field_event(code,pressed)
	# ReviewPointer never captures the desktop; refresh() clears engagement
	# every frame. Simulate a field click in its already focused gameplay
	# session, not a click to reacquire the desktop after Alt+Tab.
	if pressed and event is InputEventMouseButton and game.pointer is ReviewPointer and not game.pointer.blocked():
		game.pointer.engaged=true
	if poll:
		Input.parse_input_event(event); Input.flush_buffered_events()
	if pressed: print("ROUTE_KEY ",code," ui=",game.ui_block," modal=",c.modal_key," aim=",c.aim()," focus=",game.pointer.focused," talking=",c.actions.talking," gear=",p.inventory.equipped)
	game._input(event)
func abandon_downed():
	if not p.downed or c.failure: return
	if not p.fully_dead():
		await step(105)
		key(KEY_X,true,true)
		for i in 150:
			if p.fully_dead(): break
			held_poll(KEY_X)
			await step()
		key(KEY_X,false,true)
	await step(100)

func held_poll(code: int):
	if code==MOUSE_BUTTON_LEFT: return # Mouse buttons do not auto-repeat.
	# Offscreen rendered windows can lose a synthetic held-key state when
	# desktop focus changes. Maintain the intended hardware hold through echo
	# events, without re-running the initial interaction or changing timers.
	var event=InputEventKey.new(); event.physical_keycode=code; event.keycode=code; event.pressed=true; event.echo=true
	Input.parse_input_event(event); Input.flush_buffered_events()
func dispatched_key(code: int,pressed: bool=true):
	# Equipment switches live in Player._unhandled_input. Re-enable the normal
	# Game -> GUI -> unhandled chain for this event instead of stopping at _input.
	var event=preload("res://dev/pointer_phone_input.gd").field_event(code,pressed)
	print("ROUTE_DISPATCHED_KEY ",code," pressed=",pressed," ui=",game.ui_block," gear=",p.inventory.equipped)
	game.set_process_input(true)
	Input.parse_input_event(event); Input.flush_buffered_events()
	game.set_process_input(false)
func point(station: String) -> Vector3: return c.five_day.approach(station)
func walk_target(label: String,key_name: String,to: Vector3) -> bool:
	var boarding=c.five_day.preparation.boarding
	if boarding.garage_to_home(p.position,to):
		if not await walk("garage side of original hall doorway",boarding.hallway_entry()): return false
		await aim(c.targets.hall_door)
		if not check(c.aim()=="hall_door","normal ray selects garage-to-house hall door"): return false
		if not c.model.flag("hall_door_open"): key(KEY_E); key(KEY_E,false); await step(120)
		if not check(c.model.flag("hall_door_open"),"normal E opens garage-to-house hall passage"): return false
		if not await walk_line("cross original garage hall doorway centre",point("garage_inner")): return false
	elif boarding.home_to_garage(p.position,to):
		if not await walk("house side of original garage hall doorway",point("garage_inner")): return false
		await aim(c.targets.hall_door)
		if not check(c.aim()=="hall_door","normal ray selects house-to-garage hall door"): return false
		if not c.model.flag("hall_door_open"): key(KEY_E); key(KEY_E,false); await step(120)
		if not check(c.model.flag("hall_door_open"),"normal E opens house-to-garage hall passage"): return false
		if not await walk_line("cross original hall doorway into garage",boarding.hallway_entry()): return false
	for at in c.five_day.route_waypoints(key_name,p.position):
		if not await walk("physical doorway guidance before "+label,at): return false
	return await walk(label,to)
func ready_phone() -> bool:
	if c.handbook.page=="setup" and c.panel.visible:
		# Current setup commits once the sixth digit arrives, then shows the
		# optional face page. Follow the production PIN input handler instead
		# of submitting an obsolete second PIN field or emitting twice.
		if c.handbook.phone.lock.phase=="pin":
			var field=c.panel_body.find_child("PhonePasscode",true,false) as LineEdit
			if not check(is_instance_valid(field) and field.is_visible_in_tree() and field.editable,"phone enrollment exposes real passcode field"): return false
			for digit in "261410":
				key(KEY_0+int(digit)); key(KEY_0+int(digit),false); await step()
			await step(3)
		if not check(c.handbook.phone.lock.configured and c.handbook.phone.lock.phase=="face","six PIN input events reach the actual optional face-enrollment page"): return false
		if not await actual_button("稍后设置"): return false
		for i in 2400:
			if c.handbook.page!="setup": break
			await step()
		if not check(c.handbook.phone.lock.configured,"phone enrollment stores the entered passcode and skips optional face setup through its real control"): return false
	if c.handbook.page=="lock" and c.panel.visible:
		var field=c.panel_body.find_child("PhonePasscode",true,false) as LineEdit
		# Accounts without enrolled face recognition open directly on the PIN
		# field; the alternative-mode button belongs to the face-lock view.
		if not is_instance_valid(field) or not field.is_visible_in_tree():
			if not await actual_button("使用密码解锁"): return false
			field=c.panel_body.find_child("PhonePasscode",true,false) as LineEdit
		if not check(is_instance_valid(field) and field.is_visible_in_tree() and field.editable,"phone unlock exposes real passcode field"): return false
		for digit in "261410":
			key(KEY_0+int(digit)); key(KEY_0+int(digit),false); await step()
		await step(3)
	return check(c.handbook.page not in ["setup","lock"],"actual phone security permits requested app")
func acknowledge_items() -> bool:
	# Acquisitions use the production introduction queue. Read/acknowledge each
	# real panel instead of clearing the modal flag or deleting pending entries.
	for i in 24:
		await step(3)
		if c.modal_key!="item_intro": return true
		print("CONTINUOUS_ITEM_INTRO ",c.item_intro.current)
		var continue_button=c.panel_body.find_child("ItemIntroDismiss",true,false) as Button
		if not check(is_instance_valid(continue_button) and continue_button.is_visible_in_tree() and not continue_button.disabled and continue_button.text in ["继续","收进背包"],"item introduction exposes its actual enabled dismissal control"): return false
		continue_button.pressed.emit()
	return check(false,"item introduction queue drains")
func physical_route_path(label: String,parameters: NavigationPathQueryParameters3D) -> PackedVector3Array:
	var native_path=c.five_day.underground.well.navigation_path(parameters)
	# D3's original isolation leaf cannot be re-opened after closing it.
	# Follow the same corridor as the player's actual phone/world guidance.
	if label=="hospital_phone": return c.handbook.extension_navigation_path(parameters,"five_medical_phone",native_path)
	return native_path

func extension_guidance(opening: Node3D,goal: Vector3) -> bool:
	# Read the live map again on the public side, not just the path we
	# started walking. The lock and landing are unchanged across the jamb.
	var route: Dictionary=c.handbook.navigation_route()
	var points: PackedVector3Array=route.path
	var inside:=opening.to_local(p.global_position).z<0
	print("CONTINUOUS_CLINIC_RETURN ward=",inside," at=",p.global_position-c.ORIGIN," key=",route.get("key","")," status=",route.status," bends=",Array(points).map(func(v):return v-c.ORIGIN))
	if not check(route.get("key","")=="five_medical_phone" and route.status=="ready" and not points.is_empty() and points[-1].distance_to(goal)<.65,"live hospital map reaches the actual telephone landing"): return false
	if inside: return check(not route.get("detour",{}).is_empty(),"live hospital map leads through the pharmacy side passage")
	for at in points:
		if opening.to_local(at).z<0: return check(false,"telephone route turns back into the ward")
	return check(route.get("detour",{}).is_empty(),"the lobby route retires the side passage after crossing")

var night_view_checked=false

func night_view_sample(night) -> Dictionary:
	var scene=float(c.model.data.five_day.world.night.scene)
	return {"wall_ms":Time.get_ticks_msec(),"model_s":c.model.data.total_time,"scene_s":scene,
		"protected":night.protected_scene(),"natural_end":scene>=3. and not night.skip_camera,
		"owned":night.saved_cameras.has(p.peer_id),"skipped":night.skip_camera,"caption":c.notice_kind=="door_view",
		"player_camera":root.get_camera_3d()==p.camera,"ui_block":game.ui_block,"jump":p.jump_buffer,
		"yaw":p.yaw,"camera_yaw":p.camera.rotation.y}

func capture_night_entry(shot: Dictionary,started: int):
	# Keep the lit crossing in frame without making the key-up wait for WebP.
	while c.five_day.night.protected_scene() and float(c.public.five_day.world.night.scene)<1.5 and Time.get_ticks_msec()-started<750:
		await physics_frame
	await capture_endpoint("night-chicken-entry")
	shot.done=true

func check_night_hold(night,at: Vector3,eye: Vector3,trace: Dictionary) -> bool:
	# The door has three simulation seconds. MediaSkip measures real time,
	# accepts both edges and can complete in _process before the key-up.
	dispatched_key(KEY_SPACE)
	var cue=night.skip_hold
	var started=cue.started if is_instance_valid(cue) else -1
	trace.hold=night_view_sample(night)
	if started<0:
		dispatched_key(KEY_SPACE,false)
		print("D3_06_QA_DOOR ",JSON.stringify(trace))
		return check(false,"the door camera receives the fresh Space hold")
	var shot={"done":false}
	capture_night_entry(shot,started)
	var saw_caption=false
	while night.protected_scene() and not night.skip_camera and is_instance_valid(cue) and cue.started==started and Time.get_ticks_msec()-started<cue.HOLD_MS:
		if not saw_caption and c.notice_kind=="door_view" and c.notice.is_visible_in_tree():
			saw_caption=c.notice.text.contains("长按空格自由转头") and c.prompt.text.is_empty() and not c.objective_hud.visible
		await step()
	trace.held_ms=Time.get_ticks_msec()-started
	dispatched_key(KEY_SPACE,false)
	trace.release=night_view_sample(night)
	trace.saw_caption=saw_caption
	check(saw_caption,"the lit crossing shows the Space hold caption without use prompt or objective")
	var released=check(trace.held_ms>=1000 and night.protected_scene() and night.skip_camera and night.saved_cameras.is_empty()
		and not is_instance_valid(night.skip_hold),"one real second of Space releases the camera before door protection ends")
	if released:
		while night.protected_scene() and c.notice_kind=="door_view": await step()
		released=check(night.protected_scene() and not c.notice.text.contains("自由转头") and p.camera.current
			and p.camera.position.is_equal_approx(eye) and not game.ui_block,"the held key restores the player's eye and clears the caption mid-crossing")
	if released:
		# ReviewPointer never grabs the desktop; pass unconsumed screen motion
		# to the same player look path as the captured mouse.
		var before=p.yaw
		var motion=InputEventMouseMotion.new()
		motion.screen_relative=Vector2(.18/(game.sensitivity*p.study.scale),0)
		if not c.input(motion): p.screen_look(motion.screen_relative)
		await step()
		released=check(night.protected_scene() and absf(angle_difference(before,p.yaw)+.18)<.001
			and absf(angle_difference(p.camera.rotation.y,p.yaw-p.rotation.y))<.001
			and p.position.distance_to(at)<.002 and p.velocity.is_zero_approx() and p.jump_buffer==0.,
			"the camera follows actual free look while the crossing still holds the body")
	trace.control=night_view_sample(night)
	print("D3_06_QA_DOOR ",JSON.stringify(trace))
	while not shot.done: await process_frame
	return released and saw_caption

func check_night_view() -> bool:
	var night=c.five_day.night
	if night_view_checked or not night.saved_cameras.has(p.peer_id): return true
	if not check(p.lamp.visible==p.effective_flashlight(),"actual short night view preserves the player's flashlight state"): return false
	if not check(night.door_intercept(p.peer_id,"hall_door"),"the inner leaf cannot close on the crossing body"): return false
	if not check(night.protected_scene() and not night.skip_camera and is_instance_valid(night.skip_hold) and night.skip_hold.focused(),
		"the protected door camera owns focused input before Space"): return false
	var at=p.position
	var eye=night.saved_cameras[p.peer_id][0].origin
	# Do not pre-arm Space. Once the live camera owns it, dispatch a complete
	# tap and the next down edge without spending a render frame between them.
	var trace={"scale":Engine.time_scale,"tap":night_view_sample(night)}
	dispatched_key(KEY_SPACE)
	var started=night.skip_hold.started if is_instance_valid(night.skip_hold) else -1
	dispatched_key(KEY_SPACE,false)
	trace.tap_ms=Time.get_ticks_msec()-started if started>=0 else -1
	trace.tap_release=night_view_sample(night)
	if not check(started>=0 and is_instance_valid(night.skip_hold) and trace.tap_ms<=night.skip_hold.TAP_MS and night.skip_hold.started<0
		and night.protected_scene() and not night.skip_camera and night.saved_cameras.has(p.peer_id)
		and p.jump_buffer==0. and p.velocity.is_zero_approx(),"a real Space tap resets the hold without skipping or jumping"):
		print("D3_06_QA_DOOR ",JSON.stringify(trace))
		return false
	night_view_checked=await check_night_hold(night,at,eye,trace)
	return night_view_checked

func watch_advert() -> bool:
	# The street lens brakes the body for longer than a real walking stall.
	# Stop steering; the advert must release the actual controller itself.
	Input.action_release("forward"); Input.action_release("sprint")
	var panel=p.advert.face.get_parent().name
	for i in ceili(p.advert.END/DT)+3:
		if not p.advert.active: break
		await step()
	return check(not p.advert.active and not c.failure and not p.downed,"sighting returns control: "+str(panel))

func observe_updraft(front: Dictionary,trace: Dictionary):
	# Native physics keeps running while capture_endpoint encodes the image.
	# Measure the hit on the contact frame, before passive recovery resumes.
	var lifting=not p.wind_lift.is_empty()
	if front.gust==0: trace.crouched=p.crouching
	if lifting:
		if not trace.lifting: trace.lifts+=1
		if front.gust==1 and not p.grounded and p.restrained():
			var height=p.position.y-p.wind_lift.foot.y
			trace.peak=maxf(trace.peak,height)
			if height>0. and height<trace.peak*.8: trace.falling=true
	if trace.impact.is_empty() and p.peer_id in front.taken:
		trace.impact={"time":front.t,"gust":front.gust,"before":trace.hp,"after":p.health,
			"contact":trace.lifting and p.grounded and not p.restrained(),"hurt":p.hurt_until>trace.hurt_until}
	elif p.health<trace.hp or p.hurt_until>trace.hurt_until:
		trace.other_hits+=1
	trace.lifting=lifting; trace.hp=p.health; trace.hurt_until=p.hurt_until

func check_updraft(front: Dictionary,trace: Dictionary) -> bool:
	var hit=trace.impact
	print("CONTINUOUS_UPDRAFT ",trace," gusts=",front.gust," taken=",front.taken)
	if not check(trace.crouched and trace.peak>.04 and trace.falling,"crouch before the first gust, then physically rise and fall"): return false
	if not check(not hit.is_empty() and hit.gust==1 and hit.contact and hit.hurt
		and hit.before>=1. and hit.after==maxf(1.,hit.before-11.),
		"first street landing restores control and costs exactly min(11, HP - 1)"): return false
	if not check(front.gust==3 and front.taken==[p.peer_id] and trace.lifts==1 and trace.other_hits==0,
		"three gusts, one lift, no early or repeat damage"): return false
	return check(p.grounded and not p.restrained() and not p.downed and not p.crouching
		and c.model.data.five_day.world.get("updraft","")=="taken" and c.model.data.evidence.has("five_rain_backwards"),
		"releasing crouch restores standing control and the landing is recorded")

func yield_the_road() -> bool:
	# Stop steering for both hazards. Unlike the crossing, crouching in
	# reversed rain cannot prevent the first gust from lifting the player.
	Input.action_release("forward"); Input.action_release("sprint")
	var air=c.five_day.air
	var hp=p.health
	var front=air.weather(c)
	var rain=not front.is_empty()
	var number=air.procession(c).get("n",0)
	var trace={}
	var observe: Callable
	if rain:
		trace={"crouched":false,"lifting":false,"lifts":0,"peak":0.,"falling":false,
			"hp":hp,"hurt_until":p.hurt_until,"impact":{},"other_hits":0}
		observe=observe_updraft.bind(front,trace)
		physics_frame.connect(observe)
		Input.action_press("crouch")
	for i in 1120:
		if air.weather(c).is_empty() and air.procession(c).is_empty(): break
		if i==116 and (rain or number==1):
			await capture_endpoint("reversed-rain" if rain else "opposite-queue")
		await step()
	if rain: Input.action_release("crouch")
	await step(3)
	if rain: physics_frame.disconnect(observe)
	if not check(air.weather(c).is_empty() and air.procession(c).is_empty(),"the weather or crossing clears on the campaign clock"): return false
	if rain:
		updraft_checked=check_updraft(front,trace)
		return updraft_checked
	return check(not p.restrained() and p.health>=hp,"let group %d pass on foot without injury"%number)

func walk(label: String,to: Vector3) -> bool:
	if not await acknowledge_items(): return false
	if game.ui_block: print("CONTINUOUS_UI_BLOCK modal=",c.modal_key," paused=",c.paused," failure=",c.failure," talking=",c.actions.talking," hud=",game.hud.modal)
	if not check(not game.ui_block,"can walk: "+label): return false
	var nav=c.map.get_node("Navigation").neighborhood_map
	var parameters=NavigationPathQueryParameters3D.new(); parameters.map=nav
	parameters.start_position=p.position; parameters.target_position=to; parameters.path_search_max_polygons=32768
	var path=physical_route_path(label,parameters)
	# A newly opened real door needs to finish its animation before its
	# passage link becomes available. Match the HUD's bounded re-planning;
	# waiting never moves the player or overrides the door/collision state.
	for retry in 12:
		if not path.is_empty() and path[-1].distance_to(to)<.65: break
		print("CONTINUOUS_NAV_WAIT ",label," attempt=",retry+1," tail=",path[-1]-c.ORIGIN if not path.is_empty() else Vector3.ZERO)
		await step(15); parameters.start_position=p.position
		path=physical_route_path(label,parameters)
	if path.is_empty() or path[-1].distance_to(to)>=.65:
		print("CONTINUOUS_NAV_ENDPOINT goal=",to-c.ORIGIN," tail=",path[-1]-c.ORIGIN if not path.is_empty() else Vector3.INF)
		for link in c.map.find_children("*","NavigationLink3D",true,false):
			if link.get_global_start_position().distance_to(to)>15 and link.get_global_start_position().distance_to(p.position)>15: continue
			print("CONTINUOUS_NAV_LINK path=",link.get_path()," enabled=",link.enabled," correct_map=",link.get_navigation_map()==nav," start=",link.get_global_start_position()-c.ORIGIN," end=",link.get_global_end_position()-c.ORIGIN)
	if not check(not path.is_empty() and path[-1].distance_to(to)<.65,"navigation: "+label): return false
	if label=="hospital_phone" and c.handbook.extension_isolation_locked("five_medical_phone"):
		var opening: Node3D=c.handbook.extension_opening("five_medical_phone")
		if not check(is_instance_valid(opening),"original pharmacy passage is loaded"): return false
		if not extension_guidance(opening,to): return false
		var in_ward:=opening.to_local(p.global_position).z<0
		# Follow the phone's real bypass bends with the physical controller. The
		# generic .5 m door probe can overshoot a .24 m exit bend and mistake
		# the correctly locked leaf for a door that the player should operate.
		for i in range(1,path.size()):
			var at: Vector3=path[i]
			if Vector2(p.position.x-at.x,p.position.z-at.z).length()<.10: continue
			if not await walk_line("actual displayed extension map point "+str(i),at,false,.09): return false
			if in_ward and opening.to_local(p.global_position).z>=0:
				if not extension_guidance(opening,to): return false
				in_ward=false
		return check(not in_ward and c.five_day.interaction.closed(c.five_day.clinic.DOOR),"walked out to the telephone with the original isolation leaf still closed")
	var index=1; var still=0; var previous=p.position; var count=0
	while index<path.size() and count<12000:
		if p.lost:
			if not await preload("res://dev/lost_walk.gd").solve(self): return false
			still=0; previous=p.position; continue
		if p.advert.active:
			if not await watch_advert(): return false
			still=0; previous=p.position; continue
		if not c.five_day.air.weather(c).is_empty() or not c.five_day.air.procession(c).is_empty():
			if not await yield_the_road(): return false
			still=0; previous=p.position; continue
		if c.five_day.night.protected_scene():
			# Looking toward the inner door can naturally start its safe three-
			# second view before reaching this surveyed destination. Respect that
			# actual movement lock rather than counting it as a navigation stall.
			Input.action_release("forward")
			if not await check_night_view(): return false
			await step(); count+=1; still=0; previous=p.position; continue
		var delta=path[index]-p.position; delta.y=0
		if delta.length()<.16:
			# The legacy outdoor bake sits beneath the shop's sloped verge.
			# Retain floor separation checks while permitting that real 0.51 m
			# bake/support mismatch; movement still follows physical ground.
			if absf(path[index].y-p.position.y)>.75: break
			index+=1; continue
		p.yaw=atan2(-delta.x,-delta.z); Input.action_press("forward")
		var hit=KinematicCollision3D.new()
		if p.test_move(p.global_transform,delta.normalized()*.5,hit):
			var collider=hit.get_collider(); var door=str(collider.get_meta("campaign_target",""))
			# A lobby guest only sees the replicated door state, never the host save.
			if door in c.door_keys() and not bool(c.public.flags.get(door+"_open",false)):
				Input.action_release("forward"); await aim(c.targets[door])
				if not check(c.aim()==door,"normal ray can operate closed door: "+door): return false
				key(KEY_E); key(KEY_E,false); await step(120)
				if not check(bool(c.public.flags.get(door+"_open",false)),"normal E opens door: "+door): return false
				p.pitch=0; continue
		if OS.get_environment("FLOOR_PROTOCOL_WALK_TRACE")=="1" and c.public.five_day.event=="E-02" and count%15==0:
			var ground=p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p.position+Vector3.UP*.3,p.position-Vector3.UP*2,9))
			print("WALK_TRACE frame=",count," at=",p.position-c.ORIGIN," lower=",c.residential_space.bounds(c).position.y," margin=",c.boundary.margin(p.position)," ground=",ground.position-c.ORIGIN if not ground.is_empty() else Vector3.INF," collider=",ground.collider.get_path() if not ground.is_empty() else "none"," supported=",p.has_floor_support())
		await step(); count+=1
		if OS.get_environment("FLOOR_PROTOCOL_WALK_TRACE")=="1" and p.position.distance_to(previous)>2: print("WALK_DISPLACEMENT before=",previous-c.ORIGIN," after=",p.position-c.ORIGIN)
		still=still+1 if p.position.distance_to(previous)<.001 else 0; previous=p.position
		if still>90 or c.failure or p.downed: break
	Input.action_release("forward"); await step(2)
	var reached=Vector2(p.position.x-to.x,p.position.z-to.z).length()<.65 and absf(p.position.y-to.y)<.45
	journeys.append({"label":label,"reached":reached,"frames":count,"from_path":path.size(),"end":str(p.position-c.ORIGIN),"goal":str(to-c.ORIGIN)})
	print("CONTINUOUS_WALK ",journeys[-1])
	if not reached:
		print("WALK_PLAYER_STATE downed=",p.downed," health=",p.health," nutrition=",c.Nutrition.state(c.model.data,1)," physics=",p.is_physics_processing()," ui=",game.ui_block," input=",Input.get_vector("left","right","forward","back"))
		inspect_step(to)
		for i in range(maxi(0,index-2),mini(path.size(),index+4)): print("WAYPOINT ",i," ",path[i]-c.ORIGIN)
		for i in p.get_slide_collision_count():
			var hit=p.get_slide_collision(i); var collider=hit.get_collider()
			if is_instance_valid(collider): print("BLOCKER ",collider.get_path()," normal=",hit.get_normal()," at=",hit.get_position()-c.ORIGIN)
		var hit=KinematicCollision3D.new(); var motion=path[index]-p.position if index<path.size() else to-p.position; motion.y=0
		if p.test_move(p.global_transform,motion.normalized()*.6,hit): print("AHEAD ",hit.get_collider().get_path()," normal=",hit.get_normal()," at=",hit.get_position()-c.ORIGIN)
		for door in c.door_keys():
			if c.targets[door].global_position.distance_to(p.position+Vector3.UP)<3: print("NEAR_DOOR ",door," ",c.targets[door].global_position-c.ORIGIN," approach=",c.targets[door].get_meta("approach",Vector3.ZERO))
	return check(reached,"controller walk: "+label)
func inspect_step(to: Vector3):
	var pose=p.global_transform; var hit=KinematicCollision3D.new(); var motion=to-p.position; motion.y=0; motion=motion.normalized()*.0475
	var up=p.test_move(pose,Vector3.UP*.38,hit)
	print("WALK_STEP up=",up," grounded=",p.has_floor_support()," at=",p.position-c.ORIGIN," velocity=",p.velocity)
	if up: print("WALK_STEP_UP body=",hit.get_collider().get_path()," normal=",hit.get_normal()," contact=",hit.get_position()-c.ORIGIN)
	pose.origin.y+=.38
	var across=p.test_move(pose,motion,hit)
	print("WALK_STEP across=",across)
	if across: print("WALK_STEP_ACROSS body=",hit.get_collider().get_path()," normal=",hit.get_normal()," contact=",hit.get_position()-c.ORIGIN)
	pose.origin+=motion
	if p.test_move(pose,Vector3.DOWN*.42,hit):
		var landing=pose.origin+hit.get_travel()+Vector3.UP*.002
		print("WALK_STEP_LANDING at=",landing-c.ORIGIN," body=",hit.get_collider().get_path()," normal=",hit.get_normal()," rise=",landing.y-p.position.y," walkable=",p.motion_guard.walkable_contact(p,landing,hit))
		for row in p.get_world_3d().direct_space_state.intersect_shape(p.motion_guard.query(landing,p),8): print("WALK_STEP_OVERLAP body=",row.collider.get_path())
func aim(target: Node3D):
	# Native movement decelerates and the first-person camera settles after
	# releasing WASD. Recompute the intended mouse direction from that actual
	# camera instead of carrying the walking frame's stale origin into a hold.
	for pass_index in 3:
		var delta=target.global_position-p.camera.global_position
		p.yaw=atan2(-delta.x,-delta.z); p.pitch=atan2(delta.y,Vector2(delta.x,delta.z).length())
		await step(2)
func aim_receiver_surface() -> bool:
	# The nearby wired speaker owns a distinct small area. Its centre lies
	# behind part of the original receiver interaction; select an exposed part
	# of that original surface with the ordinary ray, keeping both areas solid.
	var target=c.targets.pipe
	await aim(target)
	if c.aim()=="pipe": return check(true,"normal ray selects independent battery receiver")
	for shape in target.get_children():
		if not shape is CollisionShape3D or not shape.shape is BoxShape3D: continue
		for x in [-.4,0.0,.4]:
			for y in [-.4,0.0,.4]:
				for z in [-.4,0.0,.4]:
					var at=shape.to_global(Vector3(x,y,z)*shape.shape.size)
					for pass_index in 3:
						var delta=at-p.camera.global_position
						p.yaw=atan2(-delta.x,-delta.z); p.pitch=atan2(delta.y,Vector2(delta.x,delta.z).length())
						await step(2)
					print("REFUGE_RECEIVER_SURFACE at=",at-c.ORIGIN," aim=",c.aim())
					if c.aim()=="pipe": return check(true,"normal ray selects exposed original battery receiver surface")
	return check(false,"normal ray selects independent battery receiver")
func walk_line(label: String,to: Vector3,sprint: bool=false,precision: float=.18) -> bool:
	# Traverse an authored open lane with the actual player controller; no
	# path teleport or collision override when the old navmesh omits the lane.
	if not check(not game.ui_block,"can physically traverse: "+label): return false
	var count=0; var still=0; var previous=p.position; var ran=false
	var bridge_sample=-1
	while count<1800:
		if p.lost:
			if not await preload("res://dev/lost_walk.gd").solve(self): return false
			still=0; previous=p.position; continue
		if p.advert.active:
			if not await watch_advert(): return false
			still=0; previous=p.position; continue
		if not c.five_day.air.weather(c).is_empty() or not c.five_day.air.procession(c).is_empty():
			if not await yield_the_road(): return false
			still=0; previous=p.position; continue
		if label=="actual original carriage entry" and c.public.five_day.world.evacuation.boarded: break
		var delta=to-p.position; delta.y=0
		if delta.length()<precision: break
		p.yaw=atan2(-delta.x,-delta.z); p.pitch=0
		Input.action_press("forward")
		if sprint: Input.action_press("sprint")
		if label=="actual injured crossing with tool case":
			var route=c.five_day.evacuation.route
			var hands=route.hand_rigs.get(1)
			var stamp=int(hands.snapshot.get("ticks",-1)) if is_instance_valid(hands) else -1
			if count<80 and stamp!=bridge_sample:
				bridge_sample=stamp
				print("BRIDGE_CONTACT_FRAME frame=",count," at=",p.position-c.ORIGIN," crouch=",p.crouching," cargo_mode=",route.state().cargo.mode," support=",route.state().support," supported=",route.supported()," grace=",route.support_acquire," skin_age=",Time.get_ticks_msec()-stamp," targets=",route.support_targets(p)," skin_hands=",hands.snapshot.get("hands",{}) if is_instance_valid(hands) else {})
		await step(); count+=1; ran=ran or p.view_running
		still=still+1 if p.position.distance_to(previous)<.001 else 0; previous=p.position
		if still>90 or c.failure or p.downed: break
	Input.action_release("forward"); Input.action_release("sprint"); await step(2)
	var reached=(label=="actual original carriage entry" and c.public.five_day.world.evacuation.boarded) or (Vector2(p.position.x-to.x,p.position.z-to.z).length()<.3 and absf(p.position.y-to.y)<.5)
	journeys.append({"label":label,"reached":reached,"frames":count,"end":str(p.position-c.ORIGIN),"goal":str(to-c.ORIGIN),"sprint":sprint,"actual_running":ran,"navigation":"authored physical lane"})
	print("CONTINUOUS_LANE ",journeys[-1])
	if not reached:
		for i in p.get_slide_collision_count():
			var hit=p.get_slide_collision(i); print("LANE_BLOCKER ",hit.get_collider().get_path()," normal=",hit.get_normal()," at=",hit.get_position()-c.ORIGIN)
		var space=p.get_world_3d().direct_space_state
		for row in space.intersect_shape(p.motion_guard.query(p.position,p),8): print("LANE_OVERLAP ",row.collider.get_path())
		var motion=(to-p.position).normalized()*.0475; motion.y=0
		var raised=p.global_transform; var hit=KinematicCollision3D.new()
		print("LANE_STEP up=",p.test_move(raised,Vector3.UP*.38,hit)," supported=",p.has_floor_support()," grounded=",p.grounded," velocity=",p.velocity)
		raised.origin.y+=.38
		print("LANE_STEP across=",p.test_move(raised,motion,hit))
		if hit.get_collision_count()>0: print("LANE_STEP across_body=",hit.get_collider().get_path()," normal=",hit.get_normal()," position=",hit.get_position()-c.ORIGIN," raised=",raised.origin-c.ORIGIN)
		raised.origin+=motion
		if p.test_move(raised,Vector3.DOWN*.42,hit):
			var at=raised.origin+hit.get_travel()+Vector3.UP*.002
			print("LANE_STEP landing=",at-c.ORIGIN," normal=",hit.get_normal()," travel=",hit.get_travel()," rise=",at.y-p.position.y," contact=",p.motion_guard.walkable_contact(p,at,hit))
			for row in space.intersect_shape(p.motion_guard.query(at,p),8): print("LANE_LANDING_OVERLAP ",row.collider.get_path())
		print("ALLEY_DIAGNOSTIC ",c.public.five_day.world.get("alley",{})," actor=",c.public.five_day.world.actors.get("alley_figure",{})," stamina=",p.stamina," health=",p.health)
	if sprint and not check(ran,"normal sprint input runs through lane: "+label): return false
	return check(reached,"controller physical lane: "+label)
func route_phone_button(title: String, by_name: bool) -> Button:
	for button in c.panel.find_children("*", "Button", true, false):
		if button.is_visible_in_tree() and (button.name == title if by_name else button.text == title): return button
	return null

func fuel_map_click(title: String, by_name: bool = false) -> bool:
	var resolve = route_phone_button.bind(title, by_name)
	return await opening_click(resolve.call(), title, resolve)

func phone_back_home() -> bool:
	# TAB may follow a payment into receipt -> wallet -> profile. The Juxin
	# header sits outside the scroller and replaces itself on every Back.
	for _depth in 8:
		if not c.panel.visible or c.modal_key!="handbook": break
		if c.handbook.page=="home": return true
		var target="JuxinBack" if c.handbook.page=="juxin" else "PhoneBack"
		var resolve=route_phone_button.bind(target,true)
		var back=resolve.call()
		if not check(is_instance_valid(back),"actual phone exposes Back from nested app"): return false
		if not await opening_click(back,target,resolve): return false
	return check(c.panel.visible and c.modal_key=="handbook" and c.handbook.page=="home",
		"real Back controls reach phone home, current page: "+str(c.handbook.page))

func fuel_follow_public_map() -> bool:
	var visited = []
	var window = c.five_day.station_target("fuel_counter")
	for leg in 4:
		key(KEY_TAB); key(KEY_TAB, false); await step(3)
		if not check(c.panel.visible and c.modal_key == "handbook", "fuel leg opens the actual carried phone"): return false
		if not await ready_phone(): return false
		if not await phone_back_home(): return false
		if not await fuel_map_click("地图"): return false
		if not await fuel_map_click("导航当前任务"): return false
		var map_view: Control
		for control in c.panel_body.find_children("*", "Control", true, false):
			if control.get_script() == preload("res://scripts/campaign/phone_map.gd"): map_view = control; break
		if not check(is_instance_valid(map_view) and map_view.is_visible_in_tree(), "actual fuel map shows the route layer"): return false
		map_view.update_route()
		var route: Dictionary = c.handbook.navigation_route()
		if not check(c.handbook.destination() == "five_fuel_counter" and route.get("status") == "ready"
			and not map_view.route_points.is_empty() and not map_view.route_text.contains("无可行"),
			"actual fuel map preserves a reachable route to the public collection window"): return false
		var goal: Vector3 = route.goal
		var rendered_end: Vector3 = c.map.to_global(map_view.route_points[-1])
		var is_staged: bool = route.get("staged", false)
		if not check(rendered_end.distance_to(goal) < .65 and map_view.route_text.contains("先走这一段") == is_staged,
			"drawn leg ends at the currently advertised approach, and is labelled as a leg when incomplete"): return false
		if not check(not visited.any(func(old: Vector3): return old.distance_to(goal) < .4),
			"moving to the marked approach advances the map, not a dead-end loop"): return false
		if not is_staged and not check(goal.distance_to(point("fuel_counter")) < .65,
			"the final map leg ends at the actual public counter approach"): return false
		var origin: Vector3 = c.ORIGIN
		var window_reachable: bool = c.Reach.accessible(p, window)
		var row = {"leg": leg + 1, "start": str(p.global_position - origin), "goal": str(goal - origin),
			"drawn_end": str(rendered_end - origin), "staged": is_staged, "text": map_view.route_text,
			"window_in_reach_before_walk": window_reachable}
		print("FUEL_STAGED_LEG ", JSON.stringify(row))
		await capture_endpoint("fuel-leg-%s-map" % (leg + 1))
		key(KEY_ESCAPE); key(KEY_ESCAPE, false); await step(3)
		if not check(not game.ui_block, "closing the map restores walking for the displayed leg"): return false
		if not is_staged:
			for bend in c.five_day.fuel.route_waypoints("five_fuel_counter",p.global_position):
				if not check(Array(route.path).any(func(vertex): return vertex.distance_to(bend)<.65),"full route includes each live forecourt bend"): return false
				if not await walk("follow drawn public-side bend",bend): return false
		if not await walk("walk advertised fuel leg %s" % (leg + 1), goal): return false
		await aim(window)
		await capture_endpoint("fuel-leg-%s-world" % (leg + 1))
		print("FUEL_STAGED_ARRIVAL ", JSON.stringify({"leg": leg + 1, "at": str(p.global_position - origin),
			"aim": c.aim(), "prompt": c.five_day.hint(c.aim()), "reachable": c.Reach.accessible(p, window)}))
		if not is_staged:
			return check(c.aim() == "five_fuel_counter" and c.Reach.accessible(p, window),
				"final mapped approach exposes the original window to the real interaction ray")
		visited.append(goal)
	return check(false, "fuel map did not finish its staged path to the collection window")

func fuel_guidance(task_id: String) -> bool:
	if task_id=="power": return await fuel_follow_public_map()
	# Inspect the actual carried-phone map and HUD route before physically
	# walking the independently surveyed detours below.
	key(KEY_TAB); key(KEY_TAB,false); await step(3)
	if not check(c.panel.visible and c.modal_key=="handbook","fuel guidance opens actual phone"): return false
	if not await ready_phone(): return false
	if not await phone_back_home(): return false
	var map_button: Button
	for button in c.panel_body.find_children("*","Button",true,false):
		if button.text=="地图": map_button=button; break
	if not check(is_instance_valid(map_button) and not map_button.disabled,"fuel phone exposes Map app"): return false
	map_button.pressed.emit(); await step(3)
	print("FUEL_MAP_BEFORE_TASK_SELECTION mode=",c.handbook.map_route_mode," destination=",c.handbook.destination()," pins=",c.map_pins)
	# Day1 explicitly creates a player map pin. Select the map's existing task
	# navigation control before checking the later task route.
	if not await actual_button("导航当前任务"): return false
	var map_view
	for control in c.panel_body.find_children("*","Control",true,false):
		if control.get_script()==preload("res://scripts/campaign/phone_map.gd"): map_view=control; break
	if not check(is_instance_valid(map_view),"fuel map app contains actual route renderer"): return false
	map_view.update_route()
	print("FUEL_MAP_TASK_ROUTE task=",task_id," mode=",c.handbook.map_route_mode," destination=",c.handbook.destination()," points=",map_view.route_points," text=",map_view.route_text)
	await capture_endpoint("fuel-map-"+task_id)
	if task_id=="charge":
		var route: Dictionary=c.handbook.navigation_route()
		var charge: Dictionary=c.State.FiveDay.find_task(c.public,task_id)
		var key: String=c.five_day.physical_key(str(charge.station))
		if not check(route.status=="ready" and route.key==key and not map_view.route_points.is_empty()
			and c.map.to_global(map_view.route_points[-1]).distance_to(route.goal)<.65,
			"actual charge map reaches its displayed goal on the existing route"): return false
		var waypoints=c.five_day.fuel.route_waypoints(key,p.global_position)
		if route.staged:
			if not check(not waypoints.is_empty() and route.goal.distance_to(waypoints[0])<.1 and map_view.route_text.contains("先走这一段"),
				"charge map shows the surveyed first doorway stage and labels it as such"): return false
		else:
			for at in waypoints:
				if not check(Array(map_view.route_points).any(func(point): return c.map.to_global(point).distance_to(at)<.65),
					"full charge route includes the surveyed doorway approach"): return false
		key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
		return check(not game.ui_block,"closing the charge map restores walking")
	var expected=[]
	if task_id=="cart":
		# A checkpoint already behind the public handle has a direct approach.
		# The side detour is required only when arriving across the crate.
		var cart=c.five_day.fuel.cart.global_position
		if p.global_position.z<cart.z+.7:
			var x=-1.35 if p.global_position.x<cart.x and cart.z-p.global_position.z<5. else 1.35
			expected.append(cart+Vector3(x,0,1.3))
	if task_id=="rollcall" and c.handbook.destination()==c.five_day.fuel.Shift.CLAIM:
		# Leaving the plug, the driver is across the docked cart. The route
		# on the phone and the first step in the HUD must take the same bend.
		expected=c.five_day.fuel.route_waypoints(c.handbook.destination(),p.global_position)
	if not check(not map_view.route_points.is_empty() and not map_view.route_text.contains("无可行"),"actual fuel phone map finds public route"): return false
	for at in expected:
		if not check(Array(map_view.route_points).any(func(point):return c.map.to_global(point).distance_to(at)<.65),"actual fuel map passes surveyed side waypoint: "+str(at-c.ORIGIN)): return false
	var destination=c.handbook.destination(); var navigation=c.handbook.navigation
	navigation.waypoint(c,destination,c.map.to_local(p.global_position),c.targets[destination].global_position-c.ORIGIN)
	var call="fuel_clock" if destination==c.five_day.fuel.Shift.CLOCK_FACE else "fuel_call"
	if destination==c.five_day.fuel.Shift.CLAIM: call="fuel_owner"
	var next_approach=expected[0] if not expected.is_empty() else point(call if task_id=="rollcall" else "fuel_cart")
	if not check(navigation.native_reachable and c.map.to_global(navigation.last_goal).distance_to(next_approach)<.1,"actual HUD navigation directs to the next public approach"): return false
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
	return check(not game.ui_block,"close fuel map restores movement")

func fuel_dial() -> bool:
	var store=c.five_day.fuel
	var sheet=store.Shift
	var console=store.stage.dispatch
	var f=c.public.five_day
	if not check(sheet.calling(f) and not c.State.FiveDay.available(c.public,c.State.FiveDay.find_task(c.public,"isolate")),"both observations lead to the phone before the gate"): return false
	# Read the actual printed extension and select the matching physical key.
	# Do not send an action directly or assume an invariant left/right answer.
	if not check(console.paper.is_visible_in_tree() and sheet.crew(f) in console.extension.text,"paper work order at 02"): return false
	var index=-1
	for i in 2:
		if console.keys[i].number.text in console.extension.text: index=i
	if not check(index>=0 and console.keys[1-index].number.text=="101","one key matches the work order and one matches the price"): return false
	await aim(c.targets[sheet.KEYS[index]])
	if not check(c.aim()==sheet.KEYS[index] and sheet.crew(f) in c.five_day.hint(c.aim()),"ray selects the printed number"): return false
	key(KEY_E); key(KEY_E,false)
	for frame in 160:
		if c.public.five_day.done.has("rollcall"): break
		await step()
	await step(49)
	return check(c.public.five_day.done.has("rollcall") and c.public.evidence.has("five_crew_return") and console.slip.is_visible_in_tree() and console.slip.scale.y>.92 and not c.public.five_day.done.has("isolate"),"signed paper dispenses before the lever can move")
func d1_tool_diagnostic(repair,rig,label: String):
	var camera=p.camera; var eye=p.global_position+Vector3(0,1.5,0)
	var query=PhysicsRayQueryParameters3D.create(camera.global_position,camera.global_position-camera.global_basis.z*c.Reach.RANGE,13)
	query.collide_with_areas=true; query.exclude=[p.get_rid()]
	var hit=p.get_world_3d().direct_space_state.intersect_ray(query); var collider=hit.get("collider")
	var data={"label":label,"raw_path":str(collider.get_path()) if is_instance_valid(collider) else "","raw_key":str(collider.get_meta("campaign_target",collider.get_meta("door_target",""))) if is_instance_valid(collider) else "","raw_position":str(hit.get("position",Vector3.ZERO)),"aim":c.aim(),"host_reach2_2":c.Reach.accessible(p,c.targets[repair.WORKER],2.2),"camera":str(camera.global_transform),"host_eye":str(eye),"player":str(p.global_position),"cabinet":str(rig.global_transform),"opening":rig.opening,"cabinet_area_layer":rig.get_node("Interaction").collision_layer,"boxes":{}}
	for target_key in ["five_router",repair.WORKER]:
		var target=c.targets[target_key]; var box=target.get_child(0)
		data.boxes[target_key]={"target":str(target.global_transform),"box":str(box.global_transform),"size":str(box.shape.size),"layer":target.collision_layer}
	print("D1_TOOL_DIAGNOSTIC ",data)
func d1_repair_tool() -> bool:
	if c.public.five_day.done.has("pliers"): return true
	var repair=c.five_day.repair_tool
	var rig=c.wardrobe.cabinets.rig(repair.CABINET)
	if not check(is_instance_valid(rig),"D1 real weak-current cabinet exists for repair"): return false
	if not await wait_actor("repair","repairing"): return false
	if repair.state().mode!="repairing":
		if not await walk("D1 actual weak-current cabinet approach",rig.exit_position()+rig.global_basis*Vector3(.50,0,.15)): return false
		if rig.opening<.92:
			await aim(rig.get_node("Interaction"))
			if not check(c.aim()==repair.CABINET,"normal ray selects original cabinet door for repair"): return false
			key(KEY_E); key(KEY_E,false); await step(180)
		if not check(rig.opening>.92,"ordinary E opens the cabinet for the technician"): return false
		if not check(not c.targets.has("five_repair_pliers") and not repair.visual.visible,"no pickup or pliers on the shelf"): return false
		if not check(p.inventory.amount("repair_pliers",p)==1,"one pair of pliers starts in the backpack"): return false
		await aim(c.targets[repair.WORKER])
		if c.aim()!=repair.WORKER: d1_tool_diagnostic(repair,rig,"worker approach failed")
		if not check(c.aim()==repair.WORKER,"normal ray selects actual repairer for handoff"): return false
		if p.inventory.equipped!="repair_pliers":
			key(KEY_E); key(KEY_E,false); await step(42)
		if not check(p.held_item.shows("repair_pliers"),"worker E draws actual pliers from backpack"): return false
		await capture_endpoint("hand-repair_pliers")
		key(KEY_E); key(KEY_E,false); await step(2)
		if not check(repair.state().mode=="repairing" and repair.state().holder==0,"ordinary E hands personal tool to actual repairer"): return false
	# On resume the NPC may already hold the tool; his saved work still needs
	# the original cabinet open, and completion remains a timed world outcome.
	elif rig.opening<.92:
		if not await walk("D1 reopen original cabinet for saved connector work",rig.exit_position()+rig.global_basis*Vector3(.50,0,.15)): return false
		await aim(rig.get_node("Interaction"))
		if not check(c.aim()==repair.CABINET,"normal ray selects original cabinet for saved repair"): return false
		key(KEY_E); key(KEY_E,false); await step(180)
	for i in ceili(repair.SECONDS/DT)+180:
		if c.public.five_day.done.has("pliers") or c.failure: break
		await step()
	if not check(p.inventory.amount("repair_pliers",p)==1,"personal pliers return to the backpack"): return false
	return check(c.public.five_day.done.has("pliers") and repair.state().mode=="finished" and c.public.five_day.branches.get("network_repaired",false),"actual repairer finishes connector work before phone network check")

func d1_emergency_boards() -> bool:
	var emergency=c.five_day.window.emergency
	if emergency.carrying(c.public,p.peer_id): return true
	var rig=c.wardrobe.cabinets.rig(emergency.CABINET)
	if not check(is_instance_valid(rig),"D1 original cabinet contains the only emergency board kit"): return false
	if emergency.state().mode=="cabinet":
		if not await walk("D1 emergency board cabinet approach",rig.exit_position()+rig.global_basis*Vector3(.50,0,.15)): return false
		if rig.opening<.92:
			await aim(rig.get_node("Interaction"))
			if not check(c.aim()==emergency.CABINET,"normal ray selects original cabinet before board pickup"): return false
			key(KEY_E); key(KEY_E,false); await step(180)
		if not check(rig.opening>.92,"ordinary E opens original cabinet for emergency boards"): return false
	else:
		var target=c.targets[emergency.KEY]
		if not await walk("recover actual dropped emergency board kit",target.global_position-Vector3(0,.145,0)): return false
	await aim(c.targets[emergency.KEY])
	if c.aim()!=emergency.KEY and emergency.state().mode=="cabinet":
		if not await walk("D1 board cabinet outward clearance",rig.exit_position()+rig.global_basis*Vector3(.50,0,.55)): return false
		if not await walk("D1 board cabinet side approach",rig.exit_position()+rig.global_basis*Vector3(0,0,.55)): return false
		await aim(c.targets[emergency.KEY])
	if not check(c.aim()==emergency.KEY and emergency.hint(emergency.KEY).contains("拿起应急板"),"normal ray selects actual emergency boards"): return false
	key(KEY_E); key(KEY_E,false); await step(40)
	if not await draw_pickup("window_boards"): return false
	return check(emergency.carrying(c.public,p.peer_id) and int(emergency.last_contact.get("holder",0))==p.peer_id and emergency.bundle.get_child_count()==emergency.COUNT,"ordinary E takes the same six boards and binds them to actual hands")

func station_callback() -> bool:
	var e=c.five_day.evacuation
	var f=c.public.five_day
	var line=e.Call.phase(f,c.public.total_time)
	var roster=e.state().sources.callback.registry.duplicate(true)
	if line=="incoming":
		var q=c.field_panel.keys[KEY_Q]
		if not check(q.is_visible_in_tree()==e.Call.Fare.kept(c.public) and (not q.is_visible_in_tree() or q.caption=="递返程票"),"only an actual fare grants the third response; never registration"): return false
		if not check(c.field_panel.keys[KEY_E].caption=="算他一个" and c.field_panel.keys[KEY_R].is_visible_in_tree(),"count and callback always available on unverified line"): return false
		await capture_endpoint("incoming")
		if "--invite" in OS.get_cmdline_user_args():
			key(KEY_E); key(KEY_E,false); await step(6)
			if not check(e.state().line.invited and not c.field_panel.keys[KEY_E].is_visible_in_tree() and e.state().sources.callback.registry==roster,"invitation persists without adding a real passenger"): return false
			await capture_endpoint("invited")
			key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(4)
			key(KEY_E); key(KEY_E,false); await step(5)
			if not check(c.panel.visible and c.field_panel.keys[KEY_R].is_visible_in_tree() and not c.field_panel.keys[KEY_E].is_visible_in_tree(),"hanging up never silently uninvites the stranger"): return false
	if line in ["incoming","accepted","returned"]:
		key(KEY_R); key(KEY_R,false)
		if not check(e.Call.phase(c.public.five_day,c.public.total_time)=="redial","authority commits the callback at button press"): return false
		if not check(not c.field_panel.keys[KEY_E].is_visible_in_tree() and not c.field_panel.keys[KEY_R].is_visible_in_tree() and not c.field_panel.keys[KEY_Q].is_visible_in_tree(),"no premature confirmation, re-dial or registration at dial tone"): return false
		await capture_endpoint("dial")
	var heard=false
	for i in 600:
		if c.public.five_day.done.has("answer"): break
		if not heard and e.Call.phase(c.public.five_day,c.public.total_time)=="reply":
			await step(2)
			if not check(c.panel.visible and not c.field_panel.keys[KEY_E].is_visible_in_tree() and not c.field_panel.keys[KEY_R].is_visible_in_tree(),"the real reply never asks for another confirmation"): return false
			heard=true
			await capture_endpoint("source-answer")
			if c.panel.visible and c.field_panel.keys[KEY_Q].is_visible_in_tree():
				key(KEY_Q); key(KEY_Q,false)
		await step()
	var done=c.public.five_day.done
	return check(heard and not c.panel.visible and done.has_all(["answer","terminal"]) and not done.has("medical") and c.public.evidence.has_all(["five_evac_answer","five_evac_terminal"]),"hearing the callback records both sources and leaves the physical card to the player")

func sample_glazing(frame: int) -> bool:
	if frame in [35,82,161,205]: await capture_endpoint("pane-work-"+str(frame))
	return true

func ward_select() -> bool:
	key(KEY_6); key(KEY_6,false)
	for i in 90:
		if not is_instance_valid(c.five_day.clinic.extension_view): break
		await step()
	return check(not is_instance_valid(c.five_day.clinic.extension_view) and not game.ui_block and root.get_camera_3d()==p.camera,"06 releases the desk before the nurse answers")

func rite_press(key_name: String) -> bool:
	await aim(c.targets[key_name])
	if not check(c.aim()==key_name and c.five_day.hint(key_name).begins_with("[ E ]"),"real sight line to "+key_name): return false
	key(KEY_E); key(KEY_E,false); await step(5)
	return true

func seventh_door() -> bool:
	var hall=c.five_day.seventh; var rite=hall.Rite
	var f=c.public.five_day
	if f.done.has("seventh") or f.done.has("rest"): return true
	var night=rite.NIGHTS[f.event]
	if not check(hall.night==night,"landing waits for the preceding work"): return false
	if not hall.inside(p.position):
		if not await walk_target("half-landing",rite.DOOR,point(rite.DOOR)): return false
		await aim(c.targets[rite.DOOR])
		for frame in 330:
			if hall.closed(): break
			await step()
		if not await rite_press(rite.DOOR): return false
	if not check(hall.inside(p.position),"through the original west wall"): return false
	await step(26); await capture_endpoint("seventh-"+str(night)+"-threshold")
	var base=c.ORIGIN+rite.ORIGIN
	if hall.local_beat()<rite.RELEASED:
		match night:
			2:
				if not await walk_line("embroidered cushion",base+rite.CUSHION): return false
				p.yaw=0.; p.pitch=-.1; await step(71)
				if not check(hall.local_beat()>=rite.ANSWER,"watch the first bow"): return false
				p.pitch=-.94; await step(38)
				if not check(hall.local_beat()==rite.CLAIM,"return the bow"): return false
				if not await rite_press(rite.KNOT): return false
			3:
				if hall.local_beat()==rite.ARRIVED:
					if not await walk_line("two rice bowls",base+Vector3(0,0,-7.853)): return false
					if not await rite_press(rite.BOWLS[rite.hot_side(f)]): return false
				if not await walk_line("empty seat",base+rite.PLACE_STEP): return false
				if not await rite_press(rite.REST): return false
			4:
				if hall.local_beat()!=rite.CLAIM:
					if not await walk_line("stage centre",base+rite.LIGHT): return false
					p.yaw=0.; p.pitch=0.; await step(23)
					if not await walk_line("match the stencil",base+rite.LIGHT+Vector3.RIGHT*rite.mark(f),false,.1): return false
					p.yaw=0.; p.pitch=0.; await step(55)
				if not check(hall.local_beat()==rite.CLAIM,"the shadow stayed on the silk"): return false
				if not await walk_line("stage cord",base+Vector3(0,0,-8.58)): return false
				if not await rite_press(rite.STRING): return false
	if not check(hall.local_beat()==rite.RELEASED,"the resident personally replied"): return false
	if not await walk_line("walk back to the leaves",base+rite.RETURN_STEP): return false
	if not await rite_press(rite.EXIT): return false
	await step(25)
	return check(c.public.five_day.done.has("seventh") and not hall.inside(p.position),"back on the stair before sleep")

func physical(task_id: String,move_to_station: bool=true) -> bool:
	if c.public.five_day.done.has(task_id): return true
	if task_id=="seventh": return await seventh_door()
	if c.public.five_day.event=="D3-03" and task_id=="window":
		# Hands off, still facing the counter. No path, aiming, clicks or
		# client acknowledgements are necessary to finish the transmission.
		for frame in 2100:
			if c.public.five_day.event!="D3-03" or c.failure: break
			await step()
		await step(3)
		return check(not c.failure and c.public.five_day.event=="D3-04" and c.public.five_day.gate_remaining<0,"the broadcast returns control before the gate countdown")
	if c.public.five_day.event=="D3-03" and task_id=="share" and c.five_day.pizza.seated(p.peer_id):
		# The authority starts the meal when everyone sits. Do not interact
		# with the booth a second time or walk while the camera is seated.
		for frame in 600:
			if c.public.five_day.done.has("share") or c.failure: break
			await step()
		return check(c.public.five_day.done.has("share") and not c.five_day.pizza.seated(p.peer_id),"one E seats us and completes dinner without a second confirmation")
	if c.public.five_day.event=="D1-01" and task_id=="network": return await phone(task_id)
	if c.public.five_day.event=="D1-01" and task_id=="pliers": return await d1_repair_tool()
	var task=c.State.FiveDay.find_task(c.public,task_id); var event=str(c.public.five_day.event)
	var original_injury_token=str(c.public.five_day.get("injury",{}).get("token",""))
	if not check(not task.is_empty(),"task exists: "+event+"/"+task_id): return false
	if event=="E-01" and task_id=="radio":
		if not await walk("original independent dawn radio",point("portable_radio")): return false
		if not await aim_receiver_surface(): return false
		if not check(c.five_day.hint(c.aim()).contains("[ E ]"),"actual dawn radio prompt advertises a single record key"): return false
		await capture_endpoint("dawn-radio-prompt")
		key(KEY_E); key(KEY_E,false); await step(3)
		if not check(c.modal_key=="five_evac_record" and c.five_day.evacuation.record_key=="pipe" and c.Domestic.radio_location(c.public)=="bathroom","normal E opens dawn record and preserves placed receiver"): return false
		await step(180); await capture_endpoint("dawn-radio-record")
		var receiver=c.five_day.refuge_radio.deck
		if not check(is_instance_valid(receiver) and receiver.page=="dawn" and receiver.shortcuts.has(KEY_E),"morning receiver has an explicit copy binding"): return false
		key(KEY_E); key(KEY_E,false); await step(3)
		if not check(receiver.dispatch_note.visible and not receiver.shortcuts[KEY_E].visible,"copy leaves a readable slip and retires the action"): return false
		await capture_endpoint("dawn-radio-slip")
		if c.panel.visible: key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
		return check(c.public.five_day.done.has("radio") and c.Domestic.radio_location(c.public)=="bathroom","deliberate original dawn record confirms batch, section and answer without packing radio")
	if event=="D3-02" and task_id=="trolley" and not c.public.five_day.world.clinic.get("crate_loaded",false):
		if not await take_out_owned("clinic_crate"): return false
		if not await walk("original medical crate loading point",point("hospital_trolley")): return false
		await aim(c.five_day.station_target("hospital_trolley"))
		if not check(c.aim()=="five_medical_trolley","normal ray selects actual trolley before original crate loading"): return false
		key(KEY_E); key(KEY_E,false); await step(8)
		var owned=preload("res://scripts/campaign/physical_items.gd").owned(c.public,p.peer_id)
		if not check(c.public.five_day.world.clinic.get("crate_loaded",false) and int(owned.get("clinic_crate",0))==0 and p.inventory.equipped=="none","ordinary E moves the one original medical crate from hands onto actual trolley"): return false
		await capture_endpoint("clinic-crate-loaded")
	if event=="D2-01" and task_id in ["entry_camera","side_camera","glass"] and not await acknowledge_items(): return false
	if (event=="D2-02" and task_id=="load") or (event=="D3-01" and task_id=="place") or (event=="D3-06" and task_id=="dispose") or (event=="D4-02" and task_id in ["power","alarm"]):
		var needed=preload("res://scripts/campaign/physical_items.gd").REQUIRED[event+"/"+task_id]
		if not await take_out_owned(needed): return false
	if event=="D4-04" and task_id in ["patch_back","patch_side"] and c.five_day.lure.recovery.patch_needed(task_id.trim_prefix("patch_")):
		if not await take_out_owned("parts"): return false
	if event=="D1-03" and task_id=="board" and not await d1_emergency_boards(): return false
	if (event=="D5-04" and task_id=="bar") or (event=="D5-06" and task_id=="pin"):
		var brace_item=preload("res://scripts/campaign/physical_items.gd").REQUIRED[event+"/"+task_id]
		if not await take_out_owned(brace_item): return false
	if event=="D5-07" and task_id=="record":
		var physical_items=preload("res://scripts/campaign/physical_items.gd")
		if OS.get_environment("FLOOR_PROTOCOL_CARE_DRAWER")!="1" and c.five_day.medical_care.wants_card():
			if not await walk_target("card on the first aid bench","five_medical_surface",point("medical_card")): return false
			await aim(c.targets.five_medical_surface)
			if not check(c.aim()=="five_medical_surface" and "拿起图示卡" in c.five_day.hint(c.aim()),"the bench offers the original card after treatment"): return false
			key(KEY_E); key(KEY_E,false); await step(4)
			if not check(p.inventory.equipped=="medical_card" and not c.panel.visible and not c.public.five_day.done.has("record") and not c.public.five_day.world.reserve.gear.get("medical_card",false),"E takes original card without opening storage or auto-writing"): return false
			for i in 60:
				if not p.inventory.busy(p): break
				await step()
		elif int(physical_items.owned(c.public,p.peer_id).get("medical_card",0))==0:
			# The injured body follows this actual player. Use the authored shelf
			# work position, not a steep down-ray through their own patient area.
			if not await walk_target("original stored medical card","five_lower_stock",c.five_day.approach("five_medical_surface")): return false
			await aim(c.targets.five_lower_stock)
			if not check(c.aim()=="five_lower_stock","normal ray selects reserve from original medical work position"): return false
			key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false); await step(3)
			if not check(c.modal_key=="five_lower_stock","normal 左键 opens reserve for original medical card"): return false
			if not await actual_button("取回医疗图示卡"): return false
			if not check(not c.panel.visible and c.get_meta("physical_pickup","")=="gear_take:medical_card","reserve selection waits for original card handoff"): return false
			await aim(c.targets.five_lower_stock); key(KEY_E); key(KEY_E,false); await step(3)
			if not check(int(physical_items.owned(c.public,p.peer_id).get("medical_card",0))==1 and not c.public.five_day.world.reserve.gear.get("medical_card",false),"normal E transfers the one original medical card out of reserve"): return false
		if not await take_out_owned("medical_card"): return false
	if event=="D3-02" and task_id=="trolley":
		# A physics ray can go straight through a stale visual. Inspect the
		# rendered stock independently of being able to complete the demo.
		for jar_name in ["Med_9","Med_18"]:
			var jar=c.map.get_node("Buildings/B01/HospitalUpper/"+jar_name)
			if not check(jar.has_node("Held_medicine/AmberAndIvory") and not jar.has_node(jar_name),"clinic keeps the replacement prescription bottle only: "+jar_name): return false
			for model in jar.find_children("*","MeshInstance3D",true,false):
				var bounds=model.global_transform*model.get_aabb()
				if not check(bounds.size[bounds.size.max_axis_index()]<.16,"no oversized imported mesh obscures the nurse: "+jar_name+"/"+str(model.name)): return false
		var cart=c.five_day.clinic.cart; var shape=cart.get_child(0)
		var query=PhysicsShapeQueryParameters3D.new(); query.shape=shape.shape; query.collision_mask=cart.collision_mask; query.exclude=[cart.get_rid(),p.get_rid()]
		query.transform=cart.global_transform; query.transform.origin=c.ORIGIN+Vector3(-86,.04,-42.6)+cart.global_basis*shape.position
		print("CLINIC_OLD_CART_DESTINATION_OVERLAPS ",cart.get_world_3d().direct_space_state.intersect_shape(query,8).map(func(row):return str(row.collider.get_path())))
	if event=="D2-03" and task_id=="cart":
		if not await fuel_guidance(task_id): return false
		# The cart itself is a dynamic obstacle absent from the baked navmesh.
		# Approach its rear handle by walking around its actual collision box.
		for stop in c.five_day.fuel.route_waypoints("five_fuel_cart",p.global_position):
			if not await walk("fuel cart side approach",stop): return false
	if event=="D2-03" and task_id=="rollcall":
		if not await fuel_guidance(task_id): return false
		if move_to_station and not await walk_target(task.station,c.five_day.physical_key(task.station),point(task.station)): return false
		return await fuel_dial()
	if event=="D2-03" and task_id=="empty": return await cross_bay()
	if event=="D2-03" and move_to_station and task_id in ["register","manager","isolate"]:
		# A route can advance to a second corner while passing the lane.
		for leg in 4:
			var stops=c.five_day.fuel.route_waypoints(c.five_day.physical_key(task.station),p.global_position)
			if stops.is_empty(): break
			if not await walk("surveyed forecourt bend before "+task_id,stops[0]): return false
	if event=="D2-03" and task_id=="power":
		if not await fuel_guidance(task_id): return false
	if event=="D2-03" and task_id=="charge":
		if not await fuel_guidance(task_id): return false
		# Enter along the door centre until past the real open leaf. The baked
		# corner-cutting path can otherwise turn into the still-solid door leaf.
		if not await walk("home entry before charging",point("home_door")): return false
		if not await walk("past open home door leaf",point("home_door")+Vector3(0,0,-1.3)): return false
	if event=="D3-02" and task_id=="lane":
		if not await clinic_guidance(): return false
		for at in c.five_day.clinic.route_waypoints(c.five_day.physical_key(task.station),p.position):
			if not await walk_line("public side of delivered medical trolley",at): return false
	if move_to_station and event=="D3-06" and task_id=="dispose" and c.Layout.contains_home(c,p.position) and not c.model.flag("home_door_open"):
		if not await walk("carry the bundle to the front entrance",point("home_door")): return false
		await aim(c.targets.home_door)
		if not check(c.aim()=="home_door","ordinary entrance remains usable with the parcel"): return false
		key(KEY_E); key(KEY_E,false); await step(110)
		if not check(c.model.flag("home_door_open"),"open the original front door on the way out"): return false
	if move_to_station and event=="D4-02" and task_id=="board_bath":
		# Prepared scenes retain an instance-relative NodePath, not a Node.
		var doorway=preload("res://scripts/campaign/huaiyin_doors.gd").passage_link(c.door_pivot("interior_Door_005"))
		if not check(is_instance_valid(doorway),"upper bathroom passage resolves inside the actual loaded scene"): return false
		if not c.model.flag("interior_Door_005_open") and not await bathroom_guidance(doorway.to_global(doorway.start_position)): return false
		if not await walk("upper bathroom actual hallway entry",doorway.to_global(doorway.start_position)): return false
		await aim(c.targets.interior_Door_005)
		if not check(c.aim()=="interior_Door_005","normal ray selects original upper bathroom door"): return false
		if not c.model.flag("interior_Door_005_open"): key(KEY_E); key(KEY_E,false); await step(120)
		if not check(c.model.flag("interior_Door_005_open") and doorway.enabled,"normal E opens upper bathroom leaf and actual passage"): return false
	if event=="D4-02" and task_id=="board_release":
		var stops=c.five_day.preparation.boarding.route_waypoints("five_board_release",p.position)
		if not stops.is_empty() and not await exterior_cover_guidance(): return false
		for at in stops:
			if not await walk("front doorway centre before exterior cover",at): return false
	if event=="D3-05" and task_id.ends_with("_fit"):
		if not await acknowledge_items(): return false
		# Follow the frame inspection's actual access requirement. The closed
		# shutter/door physically hides its fitting surface; a task request must
		# never substitute for first operating the original door handle.
		var frame=task_id.get_slice("_",0)
		var reinforcement=c.five_day.reinforcement
		if not reinforcement.fit_access(frame).is_empty():
			var door=reinforcement.DOORS[frame]
			var handle=c.targets[door]
			# The indexed handle's centre can lie inside the closed door plane.
			# Use the surveyed standing point retained by the frame inspection.
			var approach=c.ORIGIN+reinforcement.stations[frame].approach
			if not await walk_target("original door operation before fitting "+frame,door,approach): return false
			await aim(handle)
			if not check(c.aim()==door,"normal ray selects original handle before fitting: "+door): return false
			var should_open=frame in ["back","shutter"]
			if c.model.flag(door+"_open")!=should_open:
				key(KEY_E); key(KEY_E,false)
			for i in 600:
				if reinforcement.fit_access(frame).is_empty(): break
				await step()
			if not check(reinforcement.fit_access(frame).is_empty(),"original door motion exposes actual fitting surface: "+frame): return false
	if move_to_station:
		if event in c.five_day.preparation.boarding.HOUSE_ROUTE_EVENTS or event=="E-02":
			if not await walk_target(task.station,c.five_day.physical_key(task.station),point(task.station)): return false
		elif not await walk(task.station,point(task.station)): return false
	if event=="D2-03" and task_id=="power":
		for frame in 150:
			if c.five_day.fuel.drawer.ready(c.public): break
			await step()
		if not check(c.five_day.fuel.drawer.ready(c.public),"the host releases the pack when the tray reaches the resident"): return false
	if event=="D2-03" and task_id=="charge":
		# The map equips the phone. Take the real item out after closing it
		# and crossing the doorway, before aiming and using the original E.
		var items=preload("res://scripts/campaign/physical_items.gd")
		var needed=items.REQUIRED[event+"/"+task_id]
		if not await take_out_owned(needed): return false
		if not check(items.held(c,p.peer_id,needed),"charge task starts with its original owned item in hand"): return false
	if event=="D1-02" and task_id=="store":
		var escape=c.five_day.Rules.find_task(c.public,"escape")
		check(c.notice.text not in [escape.title,c.five_day.Rules.task_receipt(event,escape)],"return trip no longer prompts the player to flee inside the house")
		# A saved route can own cargo while its hands are empty. Use the actual
		# backpack if needed, retaining the same custody for the real handoff.
		if not await take_out_owned("parcel"): return false
	if event=="D3-02" and task_id=="lane":
		for i in 1200:
			if c.public.five_day.world.clinic.bed_clear: break
			await step()
		if not check(c.public.five_day.world.clinic.bed_clear,"actual emergency bed crosses while player stands in side lane"): return false
	if event=="D2-02" and task_id=="admin":
		var actor=c.five_day.actors.get("laundry_admin")
		if not check(is_instance_valid(actor),"actual laundry administrator remains at the counter"): return false
		var delta=actor.global_position+Vector3.UP*1.5-p.camera.global_position
		p.yaw=atan2(-delta.x,-delta.z); p.pitch=atan2(delta.y,Vector2(delta.x,delta.z).length())
		await step(2)
	else: await aim(c.five_day.action_target(task.station))
	if event=="D3-06" and task_id in ["shutter","glass","bolt"]:
		return await night_door(task)
	if event=="D1-02" and task_id in ["parcel","store"]:
		var item_hint=c.five_day.hint(c.aim())
		var expected_hint="[ E ] 把 101 的包裹放在餐桌上" if task_id=="store" else "[ 按住 E ] 核对取件码，签交接单"
		if not check(item_hint==expected_hint,"actual parcel hint shows only the action that works now: "+task_id): return false
		# ReviewPointer deliberately never captures the desktop. Its disengaged
		# HUD has the ordinary resume-click prompt, so compare the production hint
		# above rather than treating that isolated HUD state as a gameplay fault.
		print("PARCEL_HINT_REVIEW ",JSON.stringify({"task":task_id,"hint":item_hint,"hud":c.prompt.text,"pointer_engaged":game.pointer.engaged,"scope":"Production hint at actual native ray target; offscreen ReviewPointer does not certify foreground HUD/input."}))
	if event=="E-02" and task_id=="train":
		var trip=preload("res://dev/qa_night_trip.gd")
		if not check(await trip.pass_impostors(c,capture_endpoint,step,saved_junction),"wait for the open reception train at door 07"): return false
		return await train_checkpoint("E-02-train")
	if event=="E-02" and task_id in ["batch","route","answer","terminal","medical"]:
		var target_id=c.aim()
		if task_id=="batch":
			if not check(int(c.five_day.evacuation.receiver.state().get("phase",0))>0,"normal approach behind the stripe triggers the actual staff greeting"): return false
		if task_id=="answer":
			key(KEY_E); key(KEY_E,false); await step(6)
			if not check(c.panel.visible and c.modal_key=="five_evac_record" and c.five_day.evacuation.record_key=="five_evac_phone","E lifts the actual handset"): return false
			return await station_callback()
		if task_id in ["batch","terminal"]:
			await capture_endpoint("checkpoint-"+task_id)
			key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false); await step(6)
			if not check(c.panel.visible and c.modal_key=="five_evac_record" and c.field_panel.has_dock and c.five_day.evacuation.record_key==target_id,"左键 shows just this physical source: "+task_id): return false
			await capture_endpoint("source-"+task_id)
			if task_id=="batch" and OS.get_environment("FLOOR_PROTOCOL_COUNTER_PASS")=="1":
				var desk=c.five_day.evacuation.receiver
				for tick in 440:
					if desk.card.is_visible_in_tree(): break
					await step()
				if not check(desk.card.is_visible_in_tree(),"attendant lifts the actual badge while we read"): return false
				await step(42)
				if not check(desk.credential.is_visible_in_tree() and desk.credential.text==c.public.five_day.world.evacuation.sources.staff.credential and c.modal_key=="five_evac_record","readable credential shares the source without auto-accepting"): return false
				await capture_endpoint("counter-pass")
			key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
			if not check(not c.panel.visible and c.aim()==target_id,"closing the source returns to the same world target"): return false
		if task_id in ["batch","route","medical"]:
			if task_id=="medical": await capture_endpoint("checkpoint-medical")
			var document=c.five_day.evacuation.transfer.document(task_id)
			for i in 60:
				if not p.inventory.busy(p): break
				await step()
			if task_id=="batch":
				if not check(c.five_day.evacuation.transfer.hint(c.aim())=="[ E ] 出示检修图" and not c.public.five_day.done.has("batch"),"reading the credential does not submit the drawing"): return false
			if not c.public.five_day.done.has(task_id) and c.five_day.evacuation.transfer.handing.is_empty():
				key(KEY_E); key(KEY_E,false)
			if not await packed_evacuation_document(document): return false
			var receipt="route" if task_id=="batch" else task_id
			for i in 120:
				if c.public.five_day.done.has(receipt): break
				await step()
			return check(c.public.five_day.done.has_all([task_id,receipt]) and not c.panel.visible,"one gesture shows the original "+document)
	if c.five_day.interaction.automatic(event,task):
		if event=="D3-02" and task_id=="door":
			var door=c.five_day.clinic.DOOR
			if not check(task.mode=="interact" and c.targets.five_medical_isolation.collision_layer==0 and c.aim()==door,"only the native isolation door is targetable"): return false
			var hint=c.five_day.hint(door)
			if not check(hint=="[ E ] 关门" and not c.public.five_day.done.has("door"),"one ordinary close prompt, no second hold"): return false
			key(KEY_E); key(KEY_E,false)
			if not check(not c.model.flag(door+"_open") and not c.model.data.five_day.holds.has("door"),"one tap moves the real leaf without creating a story hold"): return false
		elif event=="D3-05" and task_id.ends_with("_test"):
			var frame=task_id.get_slice("_",0)
			var door=c.five_day.reinforcement.DOORS[frame]
			if c.model.flag(door+"_open"):
				await step(40)
				if not check(not c.public.five_day.done.has(frame) and c.five_day.reinforcement.opening(frame)>.85,"open door cannot latch: "+frame): return false
				await aim(c.targets[door]); key(KEY_E); key(KEY_E,false)
				await step(6)
				if not check(not c.public.five_day.done.has(frame),"closing command alone is not a latched leaf: "+frame): return false
		elif ((event=="D1-01" and task_id=="close") or (event=="D1-05" and task_id=="store")) and c.model.flag("home_door_open"):
			if event=="D1-05" and not await walk_line("inside home with flashlight before closing",point("home_door")+Vector3(0,0,-.9)): return false
			await aim(c.targets.home_door); key(KEY_E); key(KEY_E,false)
		for i in 1800:
			if c.public.five_day.event!=event or c.public.five_day.done.has(task_id) or c.failure: break
			if event=="D3-06" and task_id=="chicken" and c.five_day.night.protected_scene():
				if not await check_night_view(): return false
			await step()
		if event=="D3-02" and task_id=="door":
			if not check(c.five_day.interaction.closed(c.five_day.clinic.DOOR) and c.public.five_day.world.clinic.isolated and not c.public.five_day.holds.has("door"),"wheelchair delivered and door seated, isolation follows without another press"): return false
		return check(c.public.five_day.event!=event or c.public.five_day.done.has(task_id),"scene observation/outcome completed: "+event+"/"+task_id)
	var aimed=c.aim(); var tasks=c.five_day.tasks_for(aimed); var index=-1
	for i in tasks.size():
		if tasks[i].id==task_id: index=i; break
	if not check(index>=0 and index<4,"aim exposes task: "+event+"/"+task_id+" at "+aimed): return false
	if event=="D3-02" and task_id=="extension":
		if not check(aimed=="five_medical_phone" and c.Reach.accessible(p,c.targets.five_medical_phone),"normal ray and reach select the original hospital phone before E"): return false
	if event=="D5-07" and task.station=="bath_power":
		var choices=tasks.map(func(row): return row.id)
		if not check(aimed=="five_medical_surface" and "分配剩余电力" in c.five_day.hint(aimed) and "power_light" in choices and "power_camera" in choices,"the bench offers both power choices after recording"): return false
	var work_key=KEY_E
	if event=="D4-01" and task_id=="camera":
		work_key=MOUSE_BUTTON_LEFT
		var commands=c.five_day.hint(aimed)
		if not check(aimed=="computer" and commands.count("[ E ]")==1 and commands.count("[ 左键 ]")==1,"monitor and saved recording have separate keys on the same terminal"): return false
		key(KEY_E); key(KEY_E,false); await step(3)
		if not check(c.panel.visible and c.modal_key=="handbook" and not c.public.five_day.done.has("camera"),"computer E still opens the household terminal, not the story replay"): return false
		key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
	elif aimed in c.door_keys() and not c.five_day.interaction.door_action(event,task):
		work_key=KEY_R if aimed=="home_door" else MOUSE_BUTTON_LEFT
		var legend="[ "+("按住 " if task.mode=="hold" else "")+preload("res://scripts/field_mouse.gd").caption(work_key)+" ]"
		var commands=c.five_day.hint(aimed)
		var site=c.five_day.station_target(task.station)
		if not check(aimed==c.five_day.action_key(task.station) and site.collision_layer==0 and commands.count("[ E ]")==1 and commands.count(legend)==1 and not "[ 按住 E ]" in commands,"one door, one ordinary E and one work key: "+task_id+" "+commands): return false
	if event=="D2-02" and task_id=="coat":
		if not check(aimed=="five_laundry_washer" and not p.submerged,"dryer pickup did not take the resident"): return false
		await step(24)
		if DisplayServer.get_name()!="headless":
			var fittings=c.five_day.laundry.fittings
			if not check(fittings.mouth.is_visible_in_tree() and fittings.coat.get_node("Owner").text==p.name_tag.strip_edges().left(16),"my name is on the real 04 collar"): return false
		await capture_endpoint("laundry-collar")
		key(KEY_E); key(KEY_E,false)
		await step(4)
		return check(p.submerged and not c.public.five_day.done.has("coat"),"washer grabs this resident before any garment is issued")
	var bread_batch={}
	if event=="D4-02" and task_id in ["food","water","pickup"]:
		await step(16)
		var gear=c.five_day.preparation
		if task_id=="food":
			if not check(is_instance_valid(gear.sack) and gear.sack.is_visible_in_tree() and gear.sack.wrist>=0,"bread travels with the baker's hand"): return false
			var bill=c.State.FiveDay.Run.quote(c.public,"food",game.players.size(),int(c.social.money()))
			if not check(c.five_day.hint(aimed).contains(bill.price),"the E prompt quotes the real split before taking the sack"): return false
		if task_id=="pickup":
			if not check(gear.stock.is_visible_in_tree() and gear.stock.ticket.text==str(c.public.five_day.local_order.number).trim_prefix("LOCAL-"),"the open case bears this household's pickup number"): return false
			var dispatch=c.five_day.dispatch
			var owed=c.State.FiveDay.Run.at_desk(c.public,game.players.size())
			var bag=dispatch.gift
			var ready=is_instance_valid(bag) and bag.is_visible_in_tree()
			if not check(ready==(owed>0),"bread is on the desk only for an outstanding H03-17 reservation"): return false
			if not check(c.five_day.hint(aimed).contains("面包")==ready,"the pickup label matches the actual bag on the pan"): return false
			if ready:
				var charge=dispatch.balance
				var tag=bag.find_children("*","Label3D",true,false)
				var extra=c.five_day.delivery.station_parcel
				var base=dispatch.counter.to_local(extra.global_position).y+extra.get_meta("contact_size").y+.003 if is_instance_valid(extra) and extra.visible else .24
				if not check(tag.size()==1 and tag[0].text=="H03-17" and dispatch.second.visible==(owed>1),"paper label and loaves match this order"): return false
				if not check(absf(bag.position.y-base-.344)<.001 and charge.reading>.1 and charge.pan.position.y==0.,"paper sack rests on the loaded scale, above any other parcel"): return false
				bread_batch={"bag":bag,"balance":charge,"order":c.public.five_day.local_order.number,"owed":owed}
		await capture_endpoint("counter-"+task_id)
	if event=="D3-06" and task_id=="face" and OS.get_environment("FLOOR_PROTOCOL_WINDOW_E")!="1":
		if not check(p.effective_flashlight() and not c.public.five_day.world.night.face_started,"first glance alone cannot reveal the window"): return false
		for i in 55:
			if c.public.five_day.world.night.face_started: break
			await step()
		if not check(c.public.five_day.world.night.face_started,"sustained torch gaze initiates the reveal without an E request"): return false
		await step(108)
		if not check(c.five_day.night.mist.is_visible_in_tree() and c.prompt.text.is_empty() and not c.objective_hud.visible,"no work prompts over the breathing pane"): return false
		await capture_endpoint("night-window-face")
		if not check(p.held_arms.is_visible_in_tree() and p.arm_motion.grip_error<.004,"close-up hand holds the torch without moving its lens"): return false
		await step(154)
		return check(c.public.five_day.event=="D4-01" and c.public.five_day.world.night.trace,"mist clears into the same persistent morning trace")
	if event=="D2-01" and task_id in ["entry_camera","side_camera","glass"]:
		var part=preload("res://scripts/campaign/physical_items.gd").REQUIRED[event+"/"+task_id]
		if p.inventory.equipped!=part:
			var stock=p.inventory.amount(part,p)
			if not check(c.five_day.hint(aimed).begins_with("[ E ] 拿出"),"mount offers the owned part without reopening inventory: "+part): return false
			key(KEY_E); key(KEY_E,false); await step(38)
			if not check(p.inventory.equipped==part and p.inventory.amount(part,p)==stock and not game.ui_block and not c.public.five_day.done.has(task_id),"first E readies but never installs or spends "+part): return false
	if event=="D4-02" and task_id in ["board_east","board_south","board_west_front"]:
		await capture_endpoint("release-"+task_id)
	var signing=event+"/"+task_id in c.signatures.PICKUPS
	key(work_key,true,task.mode=="hold" or signing); await step()
	if signing:
		await step(35)
		var writing=p.arm_motion.signature
		if not check(not c.public.five_day.done.has(task_id) and is_instance_valid(writing) and writing.sheet.visible and writing.pen.visible and writing.ink.get_surface_count()>0,"real signature precedes the handoff"): return false
		var marked=c.signatures.poses[p.peer_id][2]
		key(work_key,false,true); await step(4)
		if not check(not c.signatures.jobs.has(p.peer_id) and not c.public.five_day.done.has(task_id),"lift without taking the package"): return false
		key(work_key,true,true); await step(2)
		if not check(c.signatures.poses[p.peer_id][2]>=marked,"same signer resumes the same waybill"): return false
		for i in 170:
			if c.public.five_day.done.has(task_id): break
			if i%6==0: held_poll(work_key)
			await step()
	if event=="D3-02" and task_id in ["visit_note","visit_line"]:
		key(KEY_E,false)
		if not HospitalVisit.exclusive(self,aimed): return false
		if task_id=="visit_note": return await HospitalVisit.at_window(self)
		return await HospitalVisit.at_relay(self)
	if event=="D3-02" and task_id=="extension":
		key(KEY_E,false)
		if not HospitalVisit.exclusive(self,"five_medical_phone"): return false
		if not check(is_instance_valid(c.five_day.clinic.extension_view) and game.ui_block and not c.public.five_day.done.has("extension"),"E inspects the actual nurses' switch without approving any line"): return false
		await step(20)
		await capture_endpoint("observation-panel")
		if not await ward_select(): return false
	if event=="D5-07" and task_id in ["power_light","power_camera"]:
		if not check(c.panel.visible and c.modal_key=="five_medical_power","normal E opens actual medical power choice"): return false
		await step(4); await capture_endpoint("medical-selector")
		var toggle=KEY_1 if task_id=="power_light" else KEY_2
		key(toggle); key(toggle,false); await step(4)
		if not check(not c.panel.visible and c.public.five_day.branches.get("power_priority","")==task_id,"selector routes power on the original target and returns control"): return false
		if not check(c.five_day.medical_care.spill.visible and (c.five_day.medical_care.spill.light_energy>.4)==(task_id=="power_light") and c.Household.cameras_online(c.model.data)==(task_id=="power_camera"),"room fill and camera bus follow opposite sides of the selector"): return false
		await capture_endpoint("medical-breaker-set")
		if c.panel.visible: key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
	if not c.actions.talking.is_empty():
		var rows=c.actions.textbox.choices.rows; var choice=-1
		for i in rows.size():
			if str(rows[i].id).contains(event+"/"+task_id): choice=i; break
		if not check(choice>=0,"actual character offers choice: "+event+"/"+task_id): return false
		if event=="D4-02" and task_id=="water":
			var quote=c.State.FiveDay.Run.quote(c.public,task_id,game.players.size(),int(c.social.money()))
			if not check(rows[choice].text.contains(quote.items) and rows[choice].text.contains(quote.price),"counter quotes shortage and credit before Enter"): return false
			await step(25); await capture_endpoint("counter-quote")
		for i in rows.size():
			if c.actions.textbox.choices.selected==choice: break
			key(KEY_DOWN); key(KEY_DOWN,false)
		key(KEY_ENTER); key(KEY_ENTER,false); await step(3)
		await exit_dialogue()
	if task_id in ["entry_camera","side_camera"]:
		var lens=c.camera_install
		if not check(lens.key==task.station and is_instance_valid(lens.preview),"camera installation opens live angle preview"): return false
		key(KEY_E,false); await step(8)
		var fixed=task_id=="entry_camera"
		var start=lens.preview.global_basis
		key(KEY_Q); key(KEY_Q,false); await step(5)
		if not check(lens.hint.locked==fixed and lens.angle==(0 if fixed else 5) and lens.preview.global_basis.is_equal_approx(start)==fixed,"only the adjustable lens responds to Q"): return false
		if not check(not c.objective_hud.visible and not c.campaign_inventory.slots.visible and c.prompt.text.is_empty(),"lens clears field HUD without hiding speech"): return false
		print("LENS_TEST ",lens.key," lens=",lens.preview.global_position-c.ORIGIN," at=",c.targets[task.station].global_position-c.ORIGIN," facing=",-lens.preview.global_basis.z)
		await capture_endpoint("finder-"+task_id)
		var original_pose=lens.preview.global_transform if fixed else Transform3D.IDENTITY
		if fixed:
			var stock=p.inventory.amount("camera",p)
			key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(5)
			if not check(not game.ui_block and p.camera.current and lens.key.is_empty() and p.inventory.amount("camera",p)==stock,"cancel restores the actual room and keeps the camera"): return false
			key(KEY_E); key(KEY_E,false); await step(6)
			if not check(is_instance_valid(lens.hint) and lens.key==task.station,"E reopens the same installation"): return false
			key(KEY_ENTER); key(KEY_ENTER,false)
		else:
			key(KEY_E); key(KEY_E,false); await step(3)
			if not check(lens.angle==0 and lens.preview.global_basis.is_equal_approx(start),"E returns to original sight line"): return false
			original_pose=lens.preview.global_transform
			var at=lens.hint.get_global_transform_with_canvas()*lens.hint.rect_for(KEY_ENTER).get_center()
			var was_listening=game.is_processing_input()
			game.set_process_input(true)
			var motion=InputEventMouseMotion.new(); motion.position=at; motion.global_position=at; root.push_input(motion,true)
			print("LENS_POINTER ",at," viewport=",root.get_visible_rect()," hovered=",lens.hint.hover," before=",was_listening)
			for state in [true,false]:
				var click=InputEventMouseButton.new()
				click.button_index=MOUSE_BUTTON_LEFT; click.position=at; click.global_position=at; click.pressed=state
				root.push_input(click,true); await process_frame
			game.set_process_input(was_listening)
		await step(3)
		if not check(lens.key.is_empty() and p.camera.current and not game.ui_block,"confirm restores camera and control: "+task_id): return false
		var channel=str(task.station).trim_prefix("camera_")
		for frame in 50:
			if c.optical_views.has(channel): break
			await step()
		if not check(c.optical_views.has(channel),"installed camera becomes an optical feed"): return false
		var actual=c.optical_views[channel].get_node("OpticalCamera")
		if not check(actual.global_position.distance_to(original_pose.origin)<.002 and actual.global_basis.z.dot(original_pose.basis.z)>.99999,"installed sensor reproduces preview origin and angle: "+channel): return false
	if task.mode=="hold":
		if not check(preload("res://scripts/field_mouse.gd").held(work_key),"physical held-key polling works"): return false
		if event=="D3-02" and task_id in ["trolley","wheelchair"]:
			# The player holds E only. Re-aiming or steering in the driver would
			# conceal a dropped grip as the trolley turns or passes the door.
			for i in 1500:
				if c.public.five_day.event!=event or c.public.five_day.done.has(task_id) or c.failure: break
				await step()
			if not c.public.five_day.done.has(task_id):
				print("CLINIC_GRIP_DIAGNOSTIC aim=",c.aim()," local_hold=",c.five_day.local_hold," held=",c.public.five_day.holds," pose=",p.position-c.ORIGIN," yaw=",p.yaw," pitch=",p.pitch," state=",c.public.five_day.world.clinic," context=",c.five_day.request_context(1,task.station))
				inspect_clinic_grip()
		elif event=="D2-03" and task_id=="cart":
			for i in 1200:
				if c.public.five_day.event!=event or c.public.five_day.done.has(task_id) or c.failure: break
				var target=c.five_day.station_target(task.station)
				var delta=target.global_position-p.camera.global_position
				p.yaw=atan2(-delta.x,-delta.z); p.pitch=atan2(delta.y,Vector2(delta.x,delta.z).length())
				var distance=Vector2(p.global_position.x-target.global_position.x,p.global_position.z-target.global_position.z).length()
				if distance>1.15: Input.action_press("forward")
				else: Input.action_release("forward")
				await step()
			for action in ["forward","back","left","right"]: Input.action_release(action)
			print("CONTINUOUS_CART ",c.public.five_day.world.get("fuel",{})," player=",p.position-c.ORIGIN)
		else:
			# Opening/closing a physical door can take longer than its minimum
			# work timer. Keep the actual key held until the real guard accepts.
			var medical_captured=false
			var clinic_captured=false
			var screen_captured=false
			var tested_beacon=false
			var fitting=event=="D3-05" and task_id.ends_with("_fit")
			var fitting_stage=int(c.public.five_day.world.reinforcement.doors[task_id.get_slice("_",0)].get("work",{}).get("stage",0)) if fitting else 0
			var fitting_captured=false
			var repairing=event=="D4-04" and task_id in ["repair_shutter","repair_inner"]
			var repair_key=task_id.get_slice("_",1) if repairing else ""
			var repair_stage=int(c.five_day.lure.recovery.work.state(repair_key).stage) if repairing else 0
			for i in 1800:
				if c.public.five_day.event!=event or c.public.five_day.done.has(task_id) or c.failure: break
				if event=="D4-01" and task_id=="slit" and c.public.five_day.world.group_visit.slit:
					key(KEY_E,false,true); await step(3)
					if not check(not Input.is_physical_key_pressed(KEY_E) and not c.public.five_day.done.has("slit") and not c.five_day.group_visit.all_phase("left"),"actual closed slit permits key release while real visitors are still departing"): return false
					await capture_endpoint("closed-observation-slit")
					if not await walk("move freely away from closed observation slit",point("home_door")+Vector3(0,0,-.9)): return false
					if not check(not c.Reach.accessible(p,c.targets.five_side_window),"actual player leaves window interaction reach after closing slit"): return false
					return await wait_for_departure(false)
				if event=="D4-02" and task_id=="alarm" and not tested_beacon:
					var kit=c.five_day.preparation
					if kit.alarm_model.powered and kit.alarm_model.flash_level>.55 and float(c.public.five_day.holds.get("alarm",{}).get("progress",0))>.35:
						if not check(kit.alarm_sound.playing and kit.alarm_model.is_visible_in_tree() and not c.public.five_day.world.preparation.alarm_tested,"real test lights and plays before receipt"): return false
						tested_beacon=true
						await capture_endpoint("alarm-live")
				if event=="D5-06" and task_id in ["bar","pin","latch"] and not screen_captured and c.five_day.hatch_struggle.fraction(task_id)>=.47:
					screen_captured=true
					if DisplayServer.get_name()!="headless":
						var h=c.five_day.hatch_struggle
						var contact=h.grip(p)
						var part=h.fittings.catch_handle if task_id=="latch" else h.fittings.stem
						if not check(contact.get("part")==part and p.held_arms.is_visible_in_tree() and p.arm_motion.shown_item=="none" and p.arm_motion.grip_error<.003,"operator follows the actual moving hatch grip: "+task_id): return false
						await capture_endpoint("hand-"+task_id)
						if task_id=="pin" and has_method("pause_insertion") and not await call("pause_insertion"): return false
				if event=="D5-04" and task_id=="bar" and not screen_captured and float(c.public.five_day.holds.get("bar",{}).get("progress",0))>=1.5:
					screen_captured=true
					if DisplayServer.get_name()!="headless":
						var contact=c.five_day.refuge.grip(p)
						if not check(not contact.is_empty() and contact.part==c.five_day.underground.brace.body and p.held_arms.is_visible_in_tree() and p.arm_motion.grip_error<.003,"the carrier grips the actual descending spare"): return false
						await capture_endpoint("seating-brace")
				if event=="D5-03" and task_id=="crank" and not screen_captured and float(c.public.five_day.holds.get("crank",{}).get("progress",0))>=1.7:
					screen_captured=true
					if DisplayServer.get_name()!="headless":
						var repair=c.five_day.underground.repair
						if not check(repair.local_grip(p)==repair.grip and p.held_arms.is_visible_in_tree() and p.arm_motion.shown_item=="none" and p.arm_motion.grip_error<.003,"operator grips the red wheel during the real latch stroke"): return false
						await capture_endpoint("gate-handwheel")
				if event=="D4-02" and task_id.begins_with("board_") and not screen_captured:
					var work=c.public.five_day.holds.get(task_id,{})
					var fraction=float(work.get("progress",0))/float(task.seconds)
					if fraction>=.46:
						var site=task_id.trim_prefix("board_")
						var fitting_view=c.five_day.preparation.boarding
						print("SLAT_CONTACT ",site," f=",fraction," item=",p.held_item.current," sleeve=",p.held_arms.visible," error=",p.arm_motion.grip_error," work=",fitting_view.local_work(p))
						if DisplayServer.get_name()!="headless" and not check(p.held_item.current=="none" and p.held_arms.is_visible_in_tree() and p.arm_motion.hand.visible() and p.arm_motion.grip_error<.004,"free hand stays on the fitting: "+site): return false
						if site in ["east","entry_side","bath","release","latch"]:
							await capture_endpoint("grip-"+site)
						if site=="east":
							var stock=c.public.five_day.world.preparation.board_kits
							key(KEY_E,false,true); await step(6)
							var stopped=fitting_view.boards.east.last
							await step(19)
							print("SLAT_PAUSE f=",stopped," end=",fitting_view.boards.east.last," held=",p.held_item.current)
							if not check(stopped>0 and stopped<1 and stopped==fitting_view.boards.east.last and stock==c.public.five_day.world.preparation.board_kits,"releasing a half-drawn screen holds the fold without spending material"): return false
							for peer in ["north","entry_side"]:
								var shade=fitting_view.boards[peer]
								if not check(shade.last>0 and shade.last<stopped and shade.rows.all(func(row):return row.get_child(1).collision_layer==0),"the paired spring takes up slack without arming a partial screen: "+peer): return false
							if not check(p.held_item.current==p.held_item.desired(p) and fitting_view.boards.east.rows.all(func(row): return row.get_child(1).collision_layer==0),"release restores equipment; partial wood cannot block the player"): return false
							await capture_endpoint("paused-east")
							key(KEY_E,true,true); await step(3)
						screen_captured=true
				if event=="D2-01" and task_id=="glass" and not await sample_glazing(i): return false
				if event=="D1-03" and task_id=="board" and i==60:
					await capture_endpoint("original-six-board-work")
					var title=c.interaction_indicator.title_label
					if not check(title.is_visible_in_tree() and title.text==c.objective.text and not c.objective.visible and c.title.is_visible_in_tree(),"board action shown once without hiding the day and time"): return false
				if repairing:
					var current_repair_stage=int(c.five_day.lure.recovery.work.state(repair_key).stage)
					if current_repair_stage!=repair_stage and current_repair_stage<c.five_day.lure.recovery.work.STEPS:
						if not check(c.aim()==aimed and c.five_day.local_hold==task_id,"repair advances without a second target: "+repair_key): return false
						repair_stage=current_repair_stage
				if fitting:
					var frame=task_id.get_slice("_",0)
					var current_stage=int(c.public.five_day.world.reinforcement.doors[frame].get("work",{}).get("stage",0))
					if current_stage!=fitting_stage and current_stage<int(c.five_day.reinforcement.WORK_COUNTS[frame]):
						if not check(c.aim()==aimed and c.five_day.local_hold==task_id,"next fitting stays on the same door: "+frame): return false
						fitting_stage=current_stage
				if i%6==0: held_poll(work_key)
				var needle=c.five_day.skill_checks.local_state()
				if needle.get("phase","")=="active" and float(needle.clock)/c.five_day.skill_checks.Check.PERIOD>=float(needle.start)+c.five_day.skill_checks.Check.WIDTH*.5 and c.five_day.skill_checks.submitted_round!=needle.round:
					key(KEY_SPACE); key(KEY_SPACE,false)
				if i in [60,180,600]:
					print("CONTINUOUS_HOLD_DIAGNOSTIC event=",event," task=",task_id," actual_aim=",c.aim()," displayed=",c.presentation_aim()," held_key=",preload("res://scripts/field_mouse.gd").held(work_key)," local_hold=",c.five_day.local_hold," progress=",c.public.five_day.holds.get(task_id,{})," position=",p.position-c.ORIGIN," ui_block=",game.ui_block," downed=",p.downed)
				await step()
				if fitting and not fitting_captured and float(c.public.five_day.holds.get(task_id,{}).get("progress",0))>=.5:
					fitting_captured=true
					var held_kit=p.arm_motion.item_models.get("repair_stock")
					if not check(not c.panel.visible and p.inventory.equipped=="repair_stock" and is_instance_valid(held_kit) and held_kit.is_visible_in_tree() and held_kit.has_node("SpringKit"),"the work key fits with real stock visible and no backpack: "+task_id): return false
					if task_id=="shutter_fit" and not c.public.five_day.done.has(task_id):
						key(work_key,false,true); await step(2)
						var stopped=c.public.five_day.world.reinforcement.doors.shutter.work.duplicate()
						await step(24)
						if not check(stopped==c.public.five_day.world.reinforcement.doors.shutter.work and not c.public.five_day.done.has(task_id),"releasing the clamp mid-turn stops all work without consuming stock"): return false
						key(work_key,true,true); await step(4)
					await capture_endpoint("door-fitting-"+task_id.get_slice("_",0))
					if not check(p.held_arms.is_visible_in_tree() and p.arm_motion.hand.visible() and p.arm_motion.grip_error<.004,"skinned wrist stays on fitting through presentation: "+task_id): return false
				if event=="D3-02" and task_id in ["surface","supplies","record"] and not clinic_captured and float(c.public.five_day.holds.get(task_id,{}).get("progress",0))>=.8:
					clinic_captured=true
					print("CLINIC_DEMONSTRATION_FRAME task=",task_id," phase=",c.five_day.clinic.demo.phase," progress=",c.five_day.clinic.demo.progress," card_visible=",c.five_day.clinic.card.is_visible_in_tree()," nurse=",c.five_day.clinic.nurse.global_transform)
					await capture_endpoint("hospital-demo-"+task_id)
				if event=="D5-07" and task_id=="record" and not medical_captured and float(c.public.five_day.holds.get("record",{}).get("progress",0))>=1.05:
					medical_captured=true
					if not check(c.public.five_day.world.medical_care.record.is_empty() and p.inventory.equipped=="medical_card","writing is unfinished with the original sheet still equipped"): return false
					if DisplayServer.get_name()!="headless":
						var sheet=p.arm_motion.item_models.medical_card
						var ink=sheet.get_node("BedsideWriting")
						if not check(ink.is_visible_in_tree() and ink.pen.is_visible_in_tree() and ink.ink.get_surface_count()>0 and ink.minute==int(c.public.five_day.injury.time) and p.arm_motion.hand.visible() and p.arm_motion.driver_hand.visible(),"visible ink, pen and two hands follow the actual injury time"): return false
						var first_tip=ink.pen.position
						await capture_endpoint("card-time")
						await step(12)
						if not check(first_tip.distance_to(ink.pen.position)>.001 and ink.pen.position.is_equal_approx(ink.nib),"the pen travels along the ink path"): return false
					key(work_key,false,true); await step(5)
					var written=c.public.five_day.holds.record.progress
					await step(20)
					if not check(written==c.public.five_day.holds.record.progress and c.public.five_day.holds.record.released and not c.public.five_day.done.has("record"),"release stops writing without completing the card"): return false
					await capture_endpoint("card-paused")
					key(work_key,true,true); await step()
				if event=="D5-07" and task_id=="dress" and not medical_captured and float(c.public.five_day.holds.get("dress",{}).get("progress",0))>=3.0:
					medical_captured=true
					if not await capture_medical_processing(original_injury_token):
						key(KEY_E,false,true); return false
					if c.five_day.medical_care.state().get("guidance","")=="nurse":
						var on_release=float(c.model.data.five_day.holds.dress.progress)
						key(KEY_E,false,true); await step(3)
						if not check(not c.five_day.inputs.has(p.peer_id) and absf(float(c.model.data.five_day.holds.dress.progress)-on_release)<.001,"releasing E stops the current hold immediately"): return false
						if not await medical_guidance_fallback(): return false
						if not await walk("return to same injured patient after card consultation",point("injured_player")): return false
						await aim(c.targets.five_patient)
						if not check(c.aim()=="five_patient","normal ray selects same patient to resume paused dressing"): return false
						key(KEY_E,true,true); await step()
			if event=="D4-02" and task_id=="alarm" and not check(tested_beacon,"alarm gave physical feedback during the hold"): return false
			if event=="D5-07" and task_id=="dress" and not check(medical_captured,"actual dressing captures an unfinished treatment frame"): return false
			if event=="D5-07" and task_id=="record" and not check(medical_captured,"partial writing was visible before completion"): return false
	elif event=="D3-03" and task_id=="share":
		await step(8*60)
	elif event in ["D1-05","D2-04","D4-02","D4-04"] and task_id=="rest":
		await step(9*60)
	elif event=="D3-06" and task_id=="face":
		await step(90)
		if c.public.five_day.world.night.face_started and not c.public.five_day.world.night.face_finished:
			var night=c.five_day.night; var face_bounds=preload("res://scripts/cast.gd").posed_bounds(night.face.model,night.face)
			print("NIGHT_FACE_REVEAL at=",night.face.global_position-c.ORIGIN," local_bounds=",face_bounds," height=",night.face_height," camera=",p.camera.global_transform," torch=",p.effective_flashlight()," light_visible=",p.lamp.visible," phase=",c.public.five_day.world.night.face_time)
			await capture_endpoint("night-window-face")
		await step(5*60-90)
	elif event=="D4-01" and task_id=="camera":
		if not check(c.panel.visible and c.modal_key=="five_group_replay","computer 左键 opens actual stored optical replay"): return false
		if not await inspect_motion(): return false
		if c.panel.visible: key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
	key(work_key,false,task.mode=="hold" or signing); await step(3)
	if event=="D3-02" and task_id in ["trolley","wheelchair"] and not c.public.five_day.done.has(task_id):
		var body=c.five_day.clinic.cart if task_id=="trolley" else c.five_day.clinic.chair
		for i in body.get_slide_collision_count():
			var collision=body.get_slide_collision(i); print("CLINIC_MOVING_BLOCKER ",collision.get_collider().get_path()," normal=",collision.get_normal()," at=",collision.get_position()-c.ORIGIN)
	var completed=check(c.public.five_day.event!=event or c.public.five_day.done.has(task_id),"input completed: "+event+"/"+task_id+" notice="+c.notice.text)
	if completed and not bread_batch.is_empty(): return await check_bread_handoff(bread_batch)
	if completed and event=="D4-02" and task_id.begins_with("board_"):
		var site=task_id.trim_prefix("board_")
		# All physics ticks in a slow frame may finish before the
		# presentation pass installs the new solid and retires the hint.
		await process_frame
		await process_frame
		var screens=c.five_day.preparation.boarding.boards
		if screens.has(site) and not check(screens[site].secured and screens[site].rows.all(func(row): return row.visible and row.get_child(1).collision_layer==1),"only the secured screen blocks passage: "+site): return false
		for peer in c.State.FiveDay.Work.circuit(task_id):
			var pane=screens[peer.trim_prefix("board_")]
			if not check(c.public.five_day.done.has(peer) and not c.public.five_day.holds.has(peer) and c.targets["five_"+peer].collision_layer==0 and pane.secured and pane.rows.all(func(row):return row.visible and row.get_child(1).collision_layer==1),"the same pull secures the entire circuit and retires its work points: "+peer): return false
		if site=="latch":
			if not check(c.aim()=="garden_door_left" and c.five_day.interaction.primary(c.aim()).is_empty(),"lock fitted: only the native door remains"): return false
		elif site in ["bath","release"]:
			await step(12)
			if not check(c.aim()=="" and c.prompt.text=="","no through-wall door or switch action on finished "+site+": "+c.aim()): return false
	if completed and event=="D1-02" and task_id=="parcel": return await draw_pickup("parcel")
	return completed
func visitor(task_id: String) -> bool:
	if c.public.five_day.done.has(task_id): return true
	var event=str(c.public.five_day.event)
	if c.actions.talking.is_empty():
		if not await walk("door mirror",point("visitor")): return false
		await aim(c.targets.home_door)
		key(MOUSE_BUTTON_LEFT); await step(3)
	if not check(c.actions.talking=="visitor","左键 opens real visitor choices (aim="+c.aim()+", notice="+c.notice.text+")"): return false
	var task=c.five_day.Rules.find_task(c.public,task_id)
	if c.five_day.interaction.automatic(event,task):
		if not check(is_instance_valid(c.actions.camera) and c.actions.camera.current,"actual peephole camera is active for parcel observation"): return false
		for i in 1800:
			if c.public.five_day.event!=event or c.public.five_day.done.has(task_id) or c.failure: break
			await step()
		return check(c.public.five_day.event!=event or c.public.five_day.done.has(task_id),"actual peephole observation completes without a choice: "+event+"/"+task_id)
	# The next answer is selectable only after the preceding turn. A physical
	# observation above is still live while the visitor is speaking.
	for frame in 1800:
		if not c.actions.textbox.choices.rows.any(func(row): return row.get("disabled",false)): break
		await step()
	var rows=c.actions.textbox.choices.rows; var index=-1
	for i in rows.size():
		if str(rows[i].id).contains(event+"/"+task_id): index=i; break
	if not check(index>=0,"visitor choice: "+event+"/"+task_id): return false
	if not check(not rows[index].get("disabled",false),"previous doorstep turn has finished"): return false
	var before=int(c.public.get("dialogue_serial",0))
	for i in rows.size():
		if c.actions.textbox.choices.selected==index: break
		key(KEY_DOWN); key(KEY_DOWN,false)
	key(KEY_ENTER); key(KEY_ENTER,false); await step(3)
	if task_id=="ask":
		var spoken=c.public.dialogue_log.filter(func(line): return int(line.id)>before and line.station=="visitor" and line.kind=="dialogue")
		if not check(spoken.size()==2 and spoken[0].get("voice_source")=="player" and spoken[0].text==rows[index].text and spoken[1].get("voice_source")=="actor","one resident question and one visitor response: "+event): return false
	if event=="D1-01" and task_id=="ask":
		check(c.notice.text not in [task.title,c.five_day.Rules.task_receipt(event,task)],"doorstep reply leaves no stale instruction under the next call")
	return check(c.public.five_day.event!=event or c.public.five_day.done.has(task_id),"dialogue completed: "+event+"/"+task_id)
func wait_actor(actor: String,phase: String,limit: int=2400) -> bool:
	for i in limit:
		if c.public.five_day.world.actors.get(actor,{}).get("phase","")==phase: break
		await step()
	var reached=c.public.five_day.world.actors.get(actor,{}).get("phase","")==phase
	if not reached:
		var body=c.five_day.actors.get(actor)
		print("ACTOR_STATE ",c.public.five_day.world.actors.get(actor,{})," flags=",c.public.flags)
		if is_instance_valid(body):
			print("ACTOR_NAV ",body.navigator.native_reachable," goal=",body.navigator.last_goal," route=",body.navigator.route," at=",body.global_position-c.ORIGIN," velocity=",body.velocity)
			for i in body.get_slide_collision_count():
				var hit=body.get_slide_collision(i); print("ACTOR_BLOCKER ",hit.get_collider().get_path()," normal=",hit.get_normal()," at=",hit.get_position()-c.ORIGIN)
	return check(reached,"actor: "+actor+"/"+phase)
func visible_phone_button(text: String) -> Button:
	for button in c.panel_body.find_children("*","Button",true,false):
		if button.text==text and button.is_visible_in_tree(): return button
	return null
const AUNT_SMS_CONTACT = "npc:张阿姨 · 通讯录"

func sms_aunt_open() -> bool:
	var phone_ui = c.handbook.phone
	return c.modal_key == "handbook" and c.panel.visible and c.handbook.page == "juxin" and phone_ui.juxin.tab == "chat" \
		and phone_ui.apps.contact == AUNT_SMS_CONTACT and is_instance_valid(phone_ui.apps.chat_body) \
		and phone_ui.apps.chat_body.is_visible_in_tree()

func sms_real_click(label: String, by_name: bool = true) -> bool:
	var resolve = route_phone_button.bind(label, by_name)
	return await opening_click(resolve.call(), label, resolve)

func read_aunt_sms() -> bool:
	if not await charge_phone_if_low(): return false
	if not c.panel.visible:
		key(KEY_TAB); key(KEY_TAB, false); await step(3)
	if not check(c.panel.visible and c.modal_key == "handbook", "Tab opens the actual carried phone for the aunt SMS"): return false
	if not await ready_phone(): return false
	var from_notification = sms_aunt_open()
	if not from_notification:
		if c.handbook.page != "juxin":
			if not await phone_back_home(): return false
			if not await sms_real_click("巨信", false): return false
		var phone_ui = c.handbook.phone
		if phone_ui.juxin.tab != "chat" and not await sms_real_click("JuxinTab_chat"): return false
		if not sms_aunt_open():
			if is_instance_valid(phone_ui.apps.chat_body) and not await sms_real_click("JuxinBack"): return false
			var aunt_row = ("JuxinConversation_" + AUNT_SMS_CONTACT).validate_node_name()
			if not await sms_real_click(aunt_row):
				print("SMS_ROUTE ",phone_ui.juxin.tab," ",phone_ui.apps.contact," ",c.handbook.page)
				await capture_endpoint("missing-conversation")
				return false
	if not check(sms_aunt_open(), "real phone exposes the aunt's actual conversation via " + ("notification" if from_notification else "chat list")): return false
	var authored = c.public.five_day.messages.filter(func(row): return "npc:" + str(row.from) == AUNT_SMS_CONTACT)
	var messages = c.handbook.phone.apps.chat_body
	if not check(authored.size() == 3 and messages.get_child_count() == 3, "three distinct actual aunt SMS rows are present"): return false
	for i in authored.size():
		var row = messages.get_child(i)
		var labels = row.find_children("*", "Label", true, false).map(func(label): return label.text if label.is_visible_in_tree() else "")
		if not check(labels.has(str(authored[i].time)) and labels.has(str(authored[i].text)),
			"actual SMS bubble shows its timestamp and full authored content: " + str(authored[i].time)): return false
	print("D1_SMS_PROOF ", JSON.stringify({"route": "notification" if from_notification else "chat-list", "shown": authored, "event": c.public.five_day.event}))
	await capture_endpoint("aunt-sms")
	await step(6)
	if not check(c.public.five_day.done.has("sms") and c.public.evidence.has("five_aunt_sms"),
		"opening the real three-message chat records the original story evidence"): return false
	key(KEY_ESCAPE); key(KEY_ESCAPE, false); await step(3)
	return check(not c.panel.visible, "closing the read chat restores ordinary campaign control")

func hold_skip():
	key(KEY_SPACE)
	await create_timer(1.10,true,false,true).timeout
	key(KEY_SPACE,false)
	await step(3)

# On accelerated runs 101 playback can overlap either the phone check
# or the return to the door. Exit through the same control in both cases.
func leave_landing_footage() -> bool:
	if not c.dialogue_audio.replay.active: return true
	await hold_skip()
	return check(not c.dialogue_audio.replay.active and not game.ui_block,"leaving 101 footage restores control")

func phone(task_id: String) -> bool:
	if c.public.five_day.done.has(task_id): return true
	if not await acknowledge_items(): return false
	var event=str(c.public.five_day.event); var task=c.State.FiveDay.find_task(c.public,task_id)
	if not check(not task.is_empty(),"phone task exists: "+event+"/"+task_id): return false
	# The complete spoken calls consume ordinary survival time. Prepare with
	# original carried supplies before dialing, without interrupting speech.
	if event=="D1-04" and task_id in ["incoming","callback"]:
		if not await Survival.bottle(self,"original bottle before full community call",70,false): return false
		if not await preparation_meal(): return false
	# Complete ordinary charging while the residential grid is still on.
	# The following checkout advances into the scripted blackout.
	if event=="D1-04" and task_id=="checkout":
		if not await charge_phone_if_low(50): return false
	if event=="D1-05" and task_id=="map":
		if not await phone_app("地图"): return false
		var map_view
		for control in c.panel_body.find_children("*","Control",true,false):
			if control.get_script()==preload("res://scripts/campaign/phone_map.gd"): map_view=control; break
		if not check(is_instance_valid(map_view),"actual map supports native landmark pinning"): return false
		for place in ["home_door","shop"]:
			var point=c.map.to_local(c.targets[place].global_position)
			if place=="home_door": point.z-=2
			map_view.center=Vector2(point.x,point.z); map_view.persist(); await step(120)
			for pressed in [true,false]:
				var click=InputEventMouseButton.new(); click.button_index=MOUSE_BUTTON_LEFT; click.position=map_view.screen_point(Vector2(point.x,point.z)); click.pressed=pressed
				map_view._gui_input(click)
			await step(120)
		if not await wait_story_fact(event,task_id): return false
		key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
		return true
	if event=="D1-02" and task_id=="sms": return await read_aunt_sms()
	if event=="D1-01" and task_id=="network":
		if not await leave_landing_footage(): return false
		if not await phone_app("设置"): return false
		var link: Button
		for button in c.panel_body.find_children("*","Button",true,false):
			if button.get_meta("setting_title","")=="网络与连接": link=button; break
		if not check(is_instance_valid(link) and not link.disabled,"actual network settings link is available"): return false
		link.pressed.emit(); await step(60)
		key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
		return check(c.public.five_day.done.has("network"),"actual House Wi-Fi settings confirm repaired connection")
	# A callback from the optical view can already have raised this phone.
	if not (c.panel.visible and c.modal_key=="handbook"):
		key(KEY_TAB); key(KEY_TAB,false); await step(3)
	if not check(c.panel.visible and c.modal_key=="handbook","Tab opens carried phone"): return false
	if not await ready_phone(): return false
	var page={"phone":"records","phone_shop":"shop","phone_map":"map"}.get(task.station,"")
	var title={"records":"记录与核验","shop":"商店","map":"地图"}.get(page,"")
	if not await phone_back_home(): return false
	var quick=event=="D4-02" and task_id=="order" and OS.get_environment("FLOOR_PROTOCOL_ORDER_SHOP")!="1"
	var via_home=quick or (page=="records" and OS.get_environment("FLOOR_PROTOCOL_CALL_RECORDS")!="1")
	var app_button: Button
	for button in c.panel_body.find_children("*","Button",true,false):
		if button.text==title: app_button=button; break
	if not check(is_instance_valid(app_button) and not app_button.disabled,"phone app visible: "+title): return false
	if event=="D1-04" and task_id=="checkout" and page=="shop":
		if not await opening_click(app_button,title,visible_phone_button.bind(title)): return false
		# The opening tutorial leaves this app on the cellular tab.
		var checkout_control=func() -> Button:
			return c.panel_body.find_child("StoryFirstOrderCheckout",true,false) as Button
		if not is_instance_valid(checkout_control.call()):
			if not await opening_click(visible_phone_button("商城"),"商城",visible_phone_button.bind("商城")): return false
		var with_glass=c.public.five_day.branches.get("broken_window",false)
		var funds=c.social.money()
		var ticket=c.panel_body.find_child("EquipmentTicket",true,false)
		if not check(is_instance_valid(ticket) and ticket.goods.size()==(3 if with_glass else 2) and ticket.goods[0][0]=="camera" and ticket.goods[1][0]=="camera","the first cart shows the real camera pair"): return false
		if with_glass:
			var dims=c.public.five_day.world.window.measurement
			if not check(ticket.goods[2][0]=="replacement_glass" and ("%.2f × %.2f"%dims) in ticket.footer,"the replacement pane uses both measured dimensions"): return false
		await capture_endpoint("first-cart")
		if not await opening_click(checkout_control.call(),"first order checkout",checkout_control): return false
		key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
		var receipt=c.public.five_day.get("order",{})
		return check(c.public.five_day.event=="D1-05" and receipt.get("status","")=="paid" and receipt.glass==with_glass and c.social.money()==funds-(518 if with_glass else 338),"real first order reaches D1-05 with one correct paid delivery")
	if not via_home:
		app_button.pressed.emit(); await step(3)
		if page=="records" and not await actual_button("回拨与资料"): return false
	var find_task=func():
		for button in c.panel_body.find_children("*","Button",true,false):
			if button.text==task.title or button.accessibility_name==task.title: return button
		return null
	var task_button=find_task.call()
	if not check(is_instance_valid(task_button) and not task_button.disabled,"phone action visible: "+task.title): return false
	if page=="shop":
		await step(22); await process_frame
		await capture_endpoint("order-"+event+"-"+task_id)
		task_button=find_task.call()
	if page=="records":
		await step(22); await process_frame
		await capture_endpoint("contact-"+event+"-"+task_id)
		task_button=find_task.call()
	var call_started=Time.get_ticks_msec(); var call_started_model=float(c.model.data.total_time)
	if page=="records":
		if not await opening_click(task_button,event+"/"+task_id,find_task): return false
		if event!="D1-04":
			if not check(not c.panel.visible and not game.ui_block,"raising the receiver leaves the room in view"): return false
			if event=="D1-02":
				var boxed=c.actions.textbox
				for frame in 180:
					if c.dialogue_audio.current.get("speaker","")=="张阿姨 · 原号码" and boxed.is_visible_in_tree(): break
					await step()
				if not check(c.dialogue_audio.current.get("speaker","")=="张阿姨 · 原号码" and boxed.is_visible_in_tree() and boxed.source_text==c.dialogue_audio.current.text,"the real aunt is heard while looking at the visitor"): return false
				if not check(not c.services.notifications.pending.any(func(row):return row[2]=="evidence" and "张阿姨在城西" in row[1]) and c.public.evidence.has("five_aunt_callback"),"the aunt's reply is recorded but not revealed ahead of her voice"): return false
				await step(27)
			await capture_endpoint("receiver-"+event+"-"+task_id)
		elif not check(c.handbook.page=="call" and c.handbook.phone.device.raised,"a live conversation stays on the physical phone"): return false
	elif page=="shop":
		var cash=c.social.money()
		if quick and not check(task_button.name=="ReserveToday" and c.handbook.page=="home","patrol contact turns into a reservation on home"): return false
		if not await opening_click(task_button,event+"/"+task_id,find_task): return false
		if quick:
			if not await wait_story_fact(event,task_id): return false
			await step(35)
			if not check(c.social.money()==cash and c.public.five_day.local_order.status=="reserved","reservation spends nothing and grants no pickup"): return false
			await capture_endpoint("supply-stops")
			if not await pin_supply_stop(): return false
	else:
		task_button.pressed.emit(); await step(3)
	if event=="D1-04" and task_id in ["incoming","callback"]:
		var caption_seen=false
		var last_skip=-1
		for i in 180*60:
			if c.public.five_day.event!=event or c.public.five_day.done.has(task_id) or c.failure: break
			var current=c.dialogue_audio.current
			if not caption_seen and c.five_day.community_call.caption_allowed(c,current) and c.actions.textbox.is_visible_in_tree() and c.actions.textbox.source_text==current.get("text",""):
				caption_seen=true
				if not check(c.actions.textbox.z_index>c.panel.z_index,"actual community call caption renders above open phone"): return false
				await capture_endpoint("community-"+task_id+"-caption")
				if not check(c.actions.textbox.get_global_rect().end.x<c.panel.get_global_rect().position.x,"the caller and caption have separate screen space"): return false
			if OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_CALL_SKIP")=="1" and c.five_day.community_call.caption_allowed(c,current) and c.actions.textbox.is_visible_in_tree() and c.actions.textbox.source_text==current.get("text","") and int(current.get("id",0))!=last_skip:
				last_skip=int(current.id); var call_before=c.public.five_day.world.community_call.duplicate(true)
				await step(15)
				key(KEY_BACKSPACE); key(KEY_BACKSPACE,false); await step(6)
				var call_after=c.public.five_day.world.community_call
				var advanced=int(call_after.get("dialogue",0))!=last_skip or call_after.phase!=call_before.phase
				call_skip_inputs.append({"task":task_id,"serial":last_skip,"line_before":call_before.line,"line_after":call_after.line,"phase_after":call_after.phase,"advanced":advanced})
				if not check(advanced,"actual Backspace advances only the displayed community line: "+str(last_skip)): return false
			await step()
		if not check(caption_seen,"community call speaks through original visible caption box"): return false
		await step(20); await process_frame
		var status=c.panel_body.find_child("HandsetCall",true,false)
		if not check(is_instance_valid(status) and status.incident==c.public.five_day.world.community_call.incident and status.button.visible,"actual issued incident and next voluntary action on the handset"): return false
		await capture_endpoint("community-"+task_id+"-end")
		call_timings.append({"task":task_id,"wall_seconds":(Time.get_ticks_msec()-call_started)/1000.0,"model_seconds":float(c.model.data.total_time)-call_started_model,"skip_controls":OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_CALL_SKIP")=="1","line_count":c.public.five_day.world.community_call.lines.size(),"done":c.public.five_day.done.has(task_id)})
	if c.panel.visible:
		key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
	return check(c.public.five_day.event!=event or c.public.five_day.done.has(task_id),"phone completed: "+event+"/"+task_id)
func close_door(door: String) -> bool:
	var binding=c.five_day.reinforcement.DOORS.find_key(door)
	if binding!=null and not c.model.flag(door+"_open"):
		for i in 600:
			if c.five_day.reinforcement.opening(binding)<.025: break
			await step()
		return check(c.five_day.reinforcement.opening(binding)<.025,"actual entrance already physically closed: "+door)
	var station={"garage_front":"garage_shutter","garden_door_left":"back_door","hall_door":"garage_inner"}.get(door,door)
	if not await walk_target("close "+door,c.five_day.physical_key(station),point(station)): return false
	await aim(c.targets[door])
	if c.model.flag(door+"_open"): key(KEY_E); key(KEY_E,false); await step(120)
	if binding!=null:
		for i in 600:
			if c.five_day.reinforcement.opening(binding)<.025: break
			await step()
		if not check(c.five_day.reinforcement.opening(binding)<.025,"normal closure completes actual leaf/slide/shutter travel: "+door): return false
	return check(not c.model.flag(door+"_open"),"physical door closed: "+door)
func exit_dialogue():
	# The final local choice can already have closed an empty visitor menu.
	# Sending Escape then would correctly open the game's pause panel.
	if not c.actions.talking.is_empty(): key(KEY_ESCAPE); key(KEY_ESCAPE,false)
	await step(3)
func boundary_checkpoint(event: String) -> bool:
	var selected=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_CHECKPOINTS").split(",",false)
	if event not in selected and "all" not in selected: return true
	if not check(current_endpoint()==event,"optional real checkpoint is at natural boundary: "+event): return false
	var saved=await save_checkpoint(event)
	if not check(saved,"requested route checkpoint exists: "+event): return false
	return check(not c.paused and not game.ui_block and not c.failure,"actual pause save returns to playable boundary: "+event)
func save_checkpoint(tag: String="") -> bool:
	if current_endpoint()=="safe_night": return copy_safe_night(tag)
	# Use the real pause menu so partial route recovery retains the actual pose
	# and personal inventory, as well as the task progress already autosaved.
	if not await acknowledge_items(): return false
	# Preparation sleep immediately starts the next night's visible dream.
	# Let that real scene finish before requesting a playable pause save.
	for i in 600:
		if not c.life_view.sleeping: break
		await step()
	if c.five_day.tv.cinema.active:
		await hold_skip()
	if c.panel.visible and c.modal_key!="pause" and not c.failure:
		key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
	if c.failure or not c.actions.talking.is_empty(): return false
	if game.ui_block and not (c.panel.visible and c.modal_key=="pause"): return false
	if not (c.panel.visible and c.modal_key=="pause"):
		key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
	if not check(c.panel.visible and c.modal_key=="pause","normal pause menu opens for route checkpoint"): return false
	var save_button: Button
	for button in c.panel_body.find_children("*","Button",true,false):
		if button.text=="保存进度": save_button=button; break
	if not check(is_instance_valid(save_button) and not save_button.disabled,"actual pause menu exposes Save"): return false
	save_button.pressed.emit(); await step(3)
	var data=JSON.parse_string(FileAccess.get_file_as_string(c.model.save_path))
	var token=c.member_tokens.get(1,"")
	check(data is Dictionary and data.get("members",{}).has(token) and data.five_day.event==c.public.five_day.event,"actual saved route contains host identity, pose and current event")
	var wrote=false
	if data is Dictionary:
		var prefix="continuous-checkpoint-" if failures.is_empty() else "continuous-failed-checkpoint-"
		var own_result=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_RESULT")
		var path="res://qa/"+prefix+current_endpoint()+".json" if own_result.is_empty() else own_result.get_basename()+("-"+tag if not tag.is_empty() else "")+"-save.json"
		var snapshot=FileAccess.open(path,FileAccess.WRITE)
		if check(snapshot!=null,"can open route checkpoint: "+path):
			wrote=snapshot.store_string(JSON.stringify(data))
			snapshot.close()
			check(wrote,"wrote real route checkpoint: "+path)
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
	return wrote

# The sleep shot owns input. Preserve the host's committed file, not a
# pause save made seven seconds later or a synthesized checkpoint.
func copy_safe_night(tag: String) -> bool:
	var result=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_RESULT")
	var path="res://qa/continuous-checkpoint-safe_night.json" if result.is_empty() else result.get_basename()+("-"+tag if not tag.is_empty() else "")+"-save.json"
	var bytes=FileAccess.get_file_as_bytes(c.model.save_path)
	if not check(not bytes.is_empty() and c.model.deposit.get("ok",false),"host committed the night autosave"): return false
	var snapshot=FileAccess.open(path,FileAccess.WRITE)
	if not check(snapshot!=null,"can open night checkpoint: "+path): return false
	var wrote=snapshot.store_buffer(bytes)
	snapshot.close()
	var saved=c.State.new()
	if not check(wrote and saved.load_game(path) and not saved.loaded_backup and saved.data.stage=="safe_night","the original night autosave loads directly: "+path): return false
	var token=c.member_tokens[p.peer_id]
	var member=saved.data.get("members",{}).get(token,{})
	var resident=saved.data.get("safe07",{}).get("profiles",{}).get(token,{})
	var original=safe07_read_profile(token)
	var scene=saved.data.get("sleep_scene",{})
	if c.life_view.sleeping and not check(scene.get("safe07_points",{}).has(str(p.peer_id)) and is_equal_approx(float(scene.started),float(c.public.sleep_scene.started)),"autosave belongs to this sleep shot"): return false
	var matches=["register","medical","meal_taken","meal","bed","rested_sticks"].all(func(field):return resident.get(field)==original.get(field))
	return check(member.has("position") and member.has("personal_inventory") and matches and resident.get("meal",false),"night checkpoint preserves this resident's care, bed and inventory")

func capture_endpoint(tag: String="endpoint"):
	if DisplayServer.get_name()=="headless": return
	var result_path=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_RESULT")
	if result_path.is_empty(): return
	await process_frame; await RenderingServer.frame_post_draw
	var pixels=root.get_texture().get_image()
	if pixels==null or pixels.is_empty():
		print("CONTINUOUS_ENDPOINT_CAPTURE unavailable"); return
	# Image encoding must not stall the real simulation and expire a live
	# palm/held-input receipt. This isolated image belongs only to the worker.
	var encoding=WorkerThreadPool.add_task(func():
		pixels.save_webp(result_path.get_basename()+"-"+tag+"-detail.webp",true,.85)
		var ratio=512.0/mini(pixels.get_width(),pixels.get_height())
		if ratio<1: pixels.resize(roundi(pixels.get_width()*ratio),roundi(pixels.get_height()*ratio),Image.INTERPOLATE_LANCZOS)
		pixels.save_webp(result_path.get_basename()+"-"+tag+".webp",true,.8))
	while not WorkerThreadPool.is_task_completed(encoding): await process_frame
	WorkerThreadPool.wait_for_task_completion(encoding)
	print("CONTINUOUS_ENDPOINT_CAPTURE ",result_path.get_basename()+"-"+tag+".webp")
func textbox_after_action(tag: String) -> bool:
	var textbox=c.actions.textbox
	if not is_instance_valid(textbox): return check(false,tag+" exposes actual dialogue textbox for visibility check")
	var visible=textbox.is_visible_in_tree()
	print("CONTINUOUS_TEXTBOX ",{"after":tag,"visible":visible,"identity":textbox.identity,"speaker":textbox.speaker.text,"source_text":textbox.source_text})
	if not visible: return check(true,tag+" leaves dialogue textbox hidden")
	# A real speaker may speak while an action finishes. Keep that transcript;
	# only exact source records qualify, never a task-title keyword guess.
	for entry in c.public.get("dialogue_log",[]):
		if str(entry.get("id",""))!=str(textbox.identity): continue
		if entry.get("kind","")=="dialogue" and not c.five_day.Rules.procedural_history(entry) and str(entry.get("text",""))==textbox.source_text and str(entry.get("speaker",""))==textbox.speaker.text:
			return check(true,tag+" preserves an independently recorded genuine NPC transcript: "+str(entry.id))
	return check(false,tag+" must leave dialogue textbox hidden when no genuine NPC transcript exists")
func capture_medical_processing(original_token: String) -> bool:
	# Observe the ongoing ordinary E hold without changing aim, timers or pose.
	await process_frame
	if DisplayServer.get_name()!="headless": await RenderingServer.frame_post_draw
	var f=c.public.five_day; var hold=f.holds.get("dress",{}); var injury=f.injury
	var care=c.five_day.medical_care; var s=care.state(); var visuals=c.five_day.wound_visuals
	var progress=float(hold.get("progress",0)); var patient_id=care.injured_id()
	var forearm_valid=is_instance_valid(visuals.forearm); var dressing_valid=is_instance_valid(visuals.dressing)
	var wound=visuals.forearm.get_node_or_null("Wound") if forearm_valid else null
	var forearm_visible=forearm_valid and visuals.forearm.is_visible_in_tree()
	var dressing_visible=dressing_valid and visuals.dressing.is_visible_in_tree()
	var wound_visible=is_instance_valid(wound) and wound.is_visible_in_tree()
	var forearm_in_view=forearm_valid and p.camera.is_position_in_frustum(visuals.forearm.global_position)
	var dressing_in_view=dressing_valid and p.camera.is_position_in_frustum(visuals.dressing.global_position)
	var actual={"event":str(f.event),"steps":steps,"hold":hold.duplicate(true),"injury":injury.duplicate(true),"original_injury_token":original_token,"patient_id":patient_id,"patient_token":str(c.member_tokens.get(patient_id,"")),"medical_care":s.duplicate(true),"held_e":Input.is_physical_key_pressed(KEY_E),"actual_aim":c.aim(),"local_hold":c.five_day.local_hold,"player_transform":str(p.global_transform),"camera_transform":str(p.camera.global_transform),"avatar_locomotion":str(p.avatar.locomotion),"forearm_visible":forearm_visible,"wound_visible":wound_visible,"dressing_visible":dressing_visible,"forearm_in_camera_frustum":forearm_in_view,"dressing_in_camera_frustum":dressing_in_view,"forearm_transform":str(visuals.forearm.global_transform) if forearm_valid else "missing","dressing_transform":str(visuals.dressing.global_transform) if dressing_valid else "missing","dressing_scale":str(visuals.dressing.scale) if dressing_valid else "missing","lamp_visible":is_instance_valid(care.lamp) and care.lamp.is_visible_in_tree()}
	var result_path=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_RESULT")
	if not result_path.is_empty(): FileAccess.open(result_path.get_basename()+"-medical-processing-state.json",FileAccess.WRITE).store_string(JSON.stringify(actual,"\t"))
	print("CONTINUOUS_MEDICAL_PROCESSING ",actual)
	var ok=check(f.event=="D5-07" and progress>=3 and progress<6 and not f.done.has("dress") and not injury.get("treated",false),"mid-treatment remains unfinished at actual 3-to-6-second progress")
	ok=check(not original_token.is_empty() and injury.get("token","")==original_token and patient_id>0 and c.member_tokens.get(patient_id,"!")==original_token,"mid-treatment preserves the original injured player's identity") and ok
	ok=check(s.get("clean",false) and s.get("dirty_separated",false) and s.get("opened",false) and not s.get("consumed",false) and care.ready_light() and actual.lamp_visible,"mid-treatment uses actual fixed light and opened unconsumed sealed supplies") and ok
	ok=check(actual.held_e and c.aim()=="five_patient" and str(c.five_day.local_hold)=="dress" and not hold.has("skill_check"),"mid-treatment follows ordinary held E at original patient without a random needle") and ok
	ok=check(forearm_visible and wound_visible and dressing_visible and forearm_in_view and dressing_in_view and visuals.dressing.scale.y>0 and visuals.dressing.scale.y<1,"mid-treatment shows actual wounded forearm and incomplete dressing in player's camera") and ok
	ok=textbox_after_action("mid-treatment") and ok
	var indicator=c.interaction_indicator
	if wound_visible and is_instance_valid(indicator):
		# Camera projection is in viewport coordinates; the HUD's canvas may
		# scale independently. Test the visible wound in the panel's local space.
		await process_frame; await RenderingServer.frame_post_draw
		var projected=p.camera.unproject_position(wound.global_position)
		var panel_point=indicator.get_global_transform_with_canvas().affine_inverse()*projected
		print("MEDICAL_INDICATOR_VISIBILITY ",{"projected_wound":projected,"panel_point":panel_point,"size":indicator.size,"canvas_transform":indicator.get_global_transform_with_canvas(),"current":indicator.current,"beside_care":indicator.wrap_cue.is_visible_in_tree()})
		ok=check(indicator.wrap_cue.is_visible_in_tree() and not Rect2(Vector2.ZERO,indicator.size).has_point(panel_point),"six-wrap cue leaves the actual visible wound clear") and ok
		if game.players.size()==1:
			ok=check(not indicator.current.get("wrap",{}).get("handoff",true) and not c.objective_hud.visible,"no solo handoff or duplicate objective while wrapping") and ok
		ok=check(indicator.current.get("status","")=="active","a held E shows active cloth, not the paused cue") and ok
		if game.players.size()==1:
			var viewport=p.camera.get_viewport().get_visible_rect()
			ok=check(visuals.inspection>=1. and projected.distance_to(viewport.get_center())<viewport.size.y*.11 and not visuals.dressing.get_node("SealedPad").visible,"fit the bite and the six laps at the reticle, without a white box on the sleeve") and ok
			ok=check(c.prompt.text.is_empty(),"no second command over the pressing hand") and ok
			var aide=visuals.press_arm
			if not check(is_instance_valid(aide) and aide.visible and aide.cuff[0].is_visible_in_tree(),"both clothed arms in view during self care"): return false
			var palm=aide.solver.world_pose(aide.solver.chains.left.hand).origin
			var nails=aide.solver.world_pose(aide.solver.chains.left.hand).basis.orthonormalized()*aide.dorsal
			var facing=nails.dot((p.camera.global_position-palm).normalized())
			var basis=visuals.forearm.global_basis
			var touch=palm+basis*aide.solver.palm_contact("left",basis,2,-1.)
			var gap=touch.distance_to(aide.mark)
			print("ROLL dorsal_to_eye=",facing," sign=",aide.roll," seam_mm=",1000*gap)
			check(gap<.0025,"the actual palm surface touches the outer seam")
			check(facing>.22,"the palm, not the back of the left hand, presses the gauze")
			var sleeve_gap=palm.distance_to(aide.cuff[0].global_position)
			check(sleeve_gap<.002 and aide.cuff[0].layers==2 and visuals.rolled[0].is_visible_in_tree(),"full sleeve meets the left wrist when the right is rolled")
			check(visuals.local_cloth.material_override.get_shader_parameter("weave")!=null,"opening the field pack reveals its real gauze")
		await capture_endpoint("medical-wrapping")
	# Pause through the actual key release before consulting the backup card.
	# Encoding a screenshot must not finish the remaining care hold first.
	if s.guidance=="nurse": key(KEY_E,false,true); await step(3)
	await capture_endpoint("medical-processing")
	return ok
func train_checkpoint(tag: String) -> bool:
	# Explicit probes only: a boundary-only run must not pause mid-journey.
	if tag not in OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_CHECKPOINTS").split(",",false): return true
	var saved=await save_checkpoint(tag)
	return check(saved and not c.paused and not game.ui_block and not c.failure,"real E-02 pause save returns to the journey: "+tag)
func train_ride_assertions(with_card: bool=false) -> bool:
	await process_frame
	var e=c.five_day.evacuation; var ride=e.ride; var s=c.public.five_day.world.evacuation
	var gear=e.keepsake
	if not check(is_instance_valid(gear.umbrella) and gear.umbrella.get_parent()==e.train_frame and gear.umbrella.is_visible_in_tree(),"the red umbrella moves with the occupied train, not the decoy on the platform"): return false
	if with_card and not check(not gear.lamp.emission_enabled and e.door_open==0.,"release lamp is out once both real leaves have closed"): return false
	var ok=check(ride.seats.size()==ride.PLACES and s.get("seats",{}).size()==s.manifest.size(),"all long and short cushions available to the manifest")
	for id in game.players:
		var passenger=game.players[id]; var index=ride.slot(c.public,int(id))
		var token=e.identity(c.public,id)
		if token!=s.card_return.token and s.get("walkers",{}).has(token): continue
		var placed=index>=0 and index<ride.seats.size() and passenger.position.distance_to(ride.point(index,float(s.ride_seconds)))<.08
		ok=check(placed and passenger.avatar.locomotion=="seated" and passenger.traversing,"actual boarded passenger remains seated on original moving cushion: "+str(id)) and ok
	if with_card:
		var patient=ride.patient(c.public); var ret=s.get("card_return",{})
		ok=check(ret.get("returned",false) and ret.get("token","")==c.public.five_day.injury.token and is_instance_valid(patient),"actual ride automatically returns medical card to original injured identity") and ok
		ok=check(is_instance_valid(ride.card) and ride.card==c.five_day.preparation.reserve.documents.medical_card and ride.card.is_visible_in_tree() and ride.card.get_parent()==e.train_frame and is_instance_valid(ride.card_label) and ride.card_label.is_visible_in_tree(),"actual original Day3 card and readable record face are present in carriage") and ok
		if is_instance_valid(patient) and is_instance_valid(ride.card): ok=check(ride.card.global_position.distance_to(patient.global_position)<1.1,"actual returned card rests beside original injured passenger") and ok
		ok=textbox_after_action("train-card-return") and ok
	return ok
func prepare_medical_supplies() -> bool:
	var care=c.five_day.medical_care; var supplies=care.supplies
	var separate=OS.get_environment("FLOOR_PROTOCOL_CARE_SEPARATE")=="1"
	for item in ["dirty_canvas","medical_kit","dressing","water"]:
		if item=="water" and not separate: continue
		if not supplies.available(item): continue
		var row=care.state().get("supplies",{}).get(item,{})
		if row.get("mode","") in ["clean","dirty"]: continue
		var target_key=supplies.pickup_target(supplies.KEYS[item]); var target=c.targets[target_key]
		if row.get("mode","")!="held":
			if not await walk_target("take original bedside "+item,target_key,c.five_day.approach(target_key)): return false
			await aim(target)
			if not check(c.aim()==target_key,"normal ray selects actual stored medical object: "+item): return false
			var pickup=MOUSE_BUTTON_LEFT if separate and item=="medical_kit" and supplies.together(care.state().supplies) else KEY_E
			key(pickup); key(pickup,false); await step(3)
			if care.state().supplies[item].mode!="held":
				print("CARE_PICKUP_DIAGNOSTIC item=",item," state=",care.state().supplies[item]," accessible=",c.Reach.accessible(p,target)," physical_aimed=",preload("res://scripts/campaign/physical_items.gd").aimed(p,target,4.6)," aim=",c.aim()," notice=",c.notice.text," token=",c.member_tokens[p.peer_id]," carried=",supplies.carried(c.member_tokens[p.peer_id])," target_at=",target.global_position-c.ORIGIN," eye=",p.camera.global_position-c.ORIGIN," gear=",p.inventory.equipped," downed=",p.downed," hidden=",p.hidden," traversing=",p.traversing)
			if not check(p.inventory.equipped==supplies.Physical.CARE[item] and not c.panel.visible,"picked up directly without an item prompt: "+item): return false
			for i in 60:
				if not p.inventory.busy(p): break
				await step()
		if not check(care.state().supplies[item].mode=="held" and care.state().supplies[item].holder==c.member_tokens[p.peer_id],"take original medical object: "+item): return false
		if not await take_out_owned(str(preload("res://scripts/campaign/physical_items.gd").CARE[item])): return false
		var destination="five_care_dirty" if item=="dirty_canvas" else "five_medical_surface"
		if not await walk_target("place bedside "+item,destination,c.five_day.approach(destination)): return false
		await aim(c.targets[destination])
		if not check(c.aim()==destination,"normal ray selects actual clean/dirty destination: "+item): return false
		key(KEY_E); key(KEY_E,false); await step(3)
		if care.state().supplies[item].mode!=("dirty" if item=="dirty_canvas" else "clean"):
			print("CARE_PLACE_DIAGNOSTIC item=",item," state=",care.state().supplies[item]," accessible=",c.Reach.accessible(p,c.targets[destination])," physical_aimed=",preload("res://scripts/campaign/physical_items.gd").aimed(p,c.targets[destination],4.6)," held=",preload("res://scripts/campaign/physical_items.gd").held(c,p.peer_id,str(preload("res://scripts/campaign/physical_items.gd").CARE[item]))," aim=",c.aim()," notice=",c.notice.text," gear=",p.inventory.equipped," busy=",p.inventory.busy(p))
		if not check(care.state().supplies[item].mode==("dirty" if item=="dirty_canvas" else "clean"),"normal E places medical object in actual separate zone: "+item): return false
	return check(care.models.medical_kit==c.five_day.preparation.reserve.kit and care.state().clean and care.state().dirty_separated and supplies.ready(),"original reserve kit and individual sealed supplies are on clean shelf; original canvas is separated")
func route():
	if OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_REVIEW_SCENE")=="clinic_seat":
		if not check(current_endpoint()=="D3-03","clinic scene inspection begins from unchanged real D3-03 save"): return
		var clinic=c.five_day.clinic; var actor=clinic.patient
		if not check(is_instance_valid(actor) and is_instance_valid(clinic.chair),"actual clinic patient and original wheelchair exist"): return
		var bones={}; var rigs=[]
		preload("res://scripts/actor_motion.gd").find_rigs(actor.model,rigs)
		for rig in rigs:
			for i in rig.get_bone_count():
				var role=preload("res://scripts/actor_motion.gd").tag(rig.get_bone_name(i))
				if role in ["hips","head","left_thigh","left_shin","left_foot","right_thigh","right_shin","right_foot"]: bones[role]=clinic.chair.to_local(rig.global_transform*rig.get_bone_global_pose(i).origin)
		var nearby=[]
		var original: Node3D
		for other in get_nodes_in_group("dialogue_actors"):
			if other is Node3D and other.global_position.distance_to(clinic.chair.global_position)<3:
				var record={"path":str(other.get_path()),"appearance":other.get("appearance"),"at":str(clinic.chair.to_local(other.global_position)),"pose":other.get("locomotion"),"scale":str(other.scale),"global_scale":str(other.global_basis.get_scale()),"parent_transform":str(other.get_parent().global_transform)}
				if is_instance_valid(other.get("model")):
					record["bounds"]=str(preload("res://scripts/cast.gd").posed_bounds(other.model,c.map)); record["model_transform"]=str(other.model.transform); record["rest_transform"]=str(other.model.get_meta("equipment_rest_transform",Transform3D.IDENTITY)); record["motion_revision"]=other.animation.get_meta("motion_revision",-1)
					var keys={}
					for action in ["idle","seated"]:
						var clip=other.animation.get_animation("motion/"+action)
						for track in clip.get_track_count():
							if clip.track_get_type(track)==Animation.TYPE_VALUE and str(clip.track_get_path(track)).ends_with(":position") and clip.track_get_key_count(track)>0: keys[action]=str(clip.track_get_key_value(track,0))
					record["root_clip_keys"]=keys
				nearby.append(record)
				if str(other.get_path()).contains("Hospital/药师陈姐/"): original=other
		var row={"appearance":actor.appearance,"pose":actor.locomotion,"animation":actor.animation.current_animation,"position":str(actor.position),"model_transform":str(actor.model.transform),"chair_transform":str(clinic.chair.global_transform),"bounds":str(preload("res://scripts/cast.gd").posed_bounds(actor.model,clinic.chair)),"bones":bones,"nearby":nearby}
		print("CLINIC_SEAT_WORLD ",JSON.stringify(row))
		FileAccess.open(OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_RESULT").replace(".json","-seat.json"),FileAccess.WRITE).store_string(JSON.stringify(row,"\t"))
		var actual_bounds=preload("res://scripts/cast.gd").posed_bounds(actor.model,clinic.chair)
		check(actual_bounds.position.y>=-.02 and float(bones.get("hips",Vector3.ZERO).y)>.60,"actual wheelchair patient clears the floor and sits above measured 0.57m cushion")
		if is_instance_valid(original):
			var original_bounds=preload("res://scripts/cast.gd").posed_bounds(original.model,c.map)
			check(original_bounds.position.y>=-.02 and original_bounds.end.y>1.3,"actual original seated pharmacist keeps full body above the floor")
		for subject in [original,actor]:
			if not is_instance_valid(subject): continue
			var direction=subject.global_position+Vector3.UP*.8-p.camera.global_position
			p.yaw=atan2(-direction.x,-direction.z); p.pitch=atan2(direction.y,Vector2(direction.x,direction.z).length()); await step(3)
			await capture_endpoint("clinic-original-pharmacist" if subject==original else "clinic-quest-patient")
		check(current_endpoint()=="D3-03","actual clinic wheelchair pose inspected from original save")
		return
	var review_item=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_REVIEW_ITEM")
	if not review_item.is_empty():
		if not check(review_item=="strap" and current_endpoint()=="D2-04","owned item review begins from unchanged real D2-04 save"): return
		var stock=preload("res://scripts/campaign/physical_items.gd").owned(c.public,p.peer_id).duplicate(true)
		if not check(int(stock.get(review_item,0))>0,"review uses an actually received original item"): return
		if not await take_out_owned(review_item): return
		await step(20)
		var model=p.arm_motion.item_models.get(review_item)
		if not check(p.held_item.current==review_item and is_instance_valid(model) and model.is_visible_in_tree(),"actual backpack item reaches visible first-person pose"): return
		var camera=p.arm_motion.view_camera
		var bounds=game.world.library.bounds(model)
		var screen=camera.get_viewport().get_visible_rect().grow(-3)
		var points=[]
		for i in 8: points.append(camera.unproject_position(bounds.get_endpoint(i)))
		print("OWNED_ITEM_PROJECTION ",review_item," screen=",screen," corners=",points)
		await capture_endpoint("owned-item-"+review_item)
		if not check(points.all(func(point): return screen.has_point(point)),"actual owned item stays wholly within the first-person viewport: "+review_item): return
		check(preload("res://scripts/campaign/physical_items.gd").owned(c.public,p.peer_id)==stock,"actual item review preserves the original supplies")
		return
	if current_endpoint()==OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_STOP"):
		check(true,"already-reached endpoint stops before later tasks, including natural save recovery")
		return
	if c.public.stage=="morning": return
	if c.public.stage=="safe_night":
		if not check(not c.life_view.sleeping and not c.public.get("sleep_scene",{}).has("safe07_points") and c.safe07.ready.is_empty(),"night reload requires fresh consent, not a restored camera"): return
		safe07_evidence={"schema":1,"arrival_stage":"safe_night","id":p.peer_id,"token":c.member_tokens[p.peer_id]}
		await safe07_bed_route(p.peer_id,c.member_tokens[p.peer_id])
		return
	if c.public.stage=="intake":
		await safe_intake_route(); return
	if str(c.public.five_day.event) in ["E-01","E-02"]:
		await dawn_evacuation_route(); return
	if str(c.public.five_day.event) in ["D5-04","D5-05","D5-06","D5-07"]:
		await fifth_day_refuge_route(); return
	if str(c.public.five_day.event)=="D5-03":
		await fifth_day_gate_route(); return
	if str(c.public.five_day.event) in ["D5-01","D5-02"]:
		await fifth_day_blueprint_route(); return
	if str(c.public.five_day.event)=="D4-04":
		await fourth_day_lure_route(); return
	if str(c.public.five_day.event)=="D4-03":
		await fourth_day_intrusion_route(); return
	if str(c.public.five_day.event)=="D4-02":
		await fourth_day_procurement_route(); return
	if str(c.public.five_day.event)=="D4-01":
		await fourth_day_visit_route(); return
	if str(c.public.five_day.event) in ["D3-03","D3-04","D3-05","D3-06"]:
		await third_day_route(); return
	if str(c.public.five_day.event) in ["D3-01","D3-02"]:
		await hospital_route(); return
	if str(c.public.five_day.event)=="D2-03":
		await fuel_route(); return
	if str(c.public.five_day.event)=="D2-04":
		await alley_route(); return
	if c.public.five_day.event=="D1-01":
		if not await phone_opening(): return
		if not c.public.five_day.done.has("admit"):
			if not await wait_actor("repair","waiting"): return
			if not await visitor("ask"): return
			if not await visitor("slip"): return
			await exit_dialogue()
			if not check(c.actions.talking.is_empty() and not game.ui_block,"five-day visitor can exit to carried-phone callback"): return
			if not await phone("callback"): return
			if not await physical("admit"): return
		# Leave the entrance clear while the real repair actor enters and walks.
		if not c.public.five_day.done.has("network"):
			if not await walk("router waiting position",point("router")): return
			if not await wait_actor("repair","repairing"): return
		if not await d1_repair_tool(): return
		if not await physical("network"): return
		if not await wait_actor("repair","left"): return
		if not await leave_landing_footage(): return
		if c.public.five_day.event=="D1-01" and not await physical("close"): return
		check(c.public.five_day.event=="D1-02","continuous repair event reaches parcel story")
		if not await boundary_checkpoint("D1-02"): return
	if OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_STOP")=="D1-02": return
	if c.public.five_day.event=="D1-02":
		if not await phone("sms"): return
		if not await physical("parcel"): return
		if not await physical("pressure"): return
		if not await physical("question"): return
		if not await phone("private_call"): return
		if not check(p.inventory.equipped=="parcel" and c.five_day.carrying(c.public,p.peer_id) and c.five_day.parcel.visible,"after calling 101 the same physical box returns without reopening the bag"): return
		if not await physical("excuse"): return
		if not await close_door("home_door"): return
		if not await physical("escape"): return
		if not await physical("store"): return
	if OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_STOP")=="D1-03":
		check(c.public.five_day.event=="D1-03","continuous repair/parcel route completes without task or station fixtures")
		return
	if c.public.five_day.event=="D1-03":
		if not c.public.five_day.done.has("refuse"):
			if not await wait_actor("aunt","waiting"): return
			if not await visitor("ask"): return
			if not await visitor("refuse"): return
			await exit_dialogue()
		if not c.public.five_day.done.has("window"):
			if not await walk("broken window observation",point("side_window")): return
			if not await wait_actor("aunt","crouched"): return
			if not await physical("window"): return
		if not await wait_actor("aunt","leaving"): return
		if not await physical("board"): return
		if not await physical("measure"): return
	if OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_STOP")=="D1-04" and OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_TASK_STOP")!="community_callback": return
	if c.public.five_day.event=="D1-04":
		for task in ["incoming","callback","checkout"]:
			if not await phone(task): return
			if task=="callback" and OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_TASK_STOP")=="community_callback":
				check(c.public.five_day.done.has("incoming") and c.public.five_day.done.has("callback") and not c.public.five_day.done.has("checkout") and c.public.five_day.world.community_call.phase=="complete","actual calls finish before independent checkout")
				return
		if not await boundary_checkpoint("D1-05"): return
	if OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_STOP")=="D1-05": return
	if c.public.five_day.event=="D1-05":
		if not await phone("map"): return
		if not await physical("flashlight"): return
		await exit_dialogue()
		if not await walk("shop counter for manual flashlight trial",point("shop")): return
		if not p.flashlight:
			dispatched_key(KEY_F); dispatched_key(KEY_F,false); await step(3)
		if not check(p.flashlight and p.inventory.equipped=="flashlight","existing F switch tries the delivered lamp at the shop"): return
		if not await wait_actor("shop_customer","trading"): return
		for task in ["bag","receipt","refuse"]:
			if not await physical(task): return
		if not await wait_actor("shop_customer","departed"): return
		for task in ["paper_map","store","rest"]:
			if not await physical(task): return
		if not check(c.public.five_day.event=="D2-01","fresh route completes all first-day events"): return
	if OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_STOP")=="D2-01": return
	if c.public.five_day.event=="D2-01":
		if not c.public.five_day.done.has("reject"):
			if not await wait_actor("fake_courier","waiting"): return
			for task in ["ask","label"]:
				if not await visitor(task): return
			await exit_dialogue()
			if not await phone("station"): return
			if not await visitor("reject"): return
			await exit_dialogue()
		if not c.public.five_day.done.has("receive"):
			if not await wait_actor("fake_courier","left"): return
			if not await wait_actor("real_courier","waiting"): return
			if not await visitor("real_label"): return
			await exit_dialogue()
			if not await physical("receive"): return
		var broken=c.public.five_day.branches.get("broken_window",false)
		for task in ["entry_camera","side_camera"]:
			if c.public.five_day.done.has(task): continue
			if not await physical(task): return
		if broken:
			for task in ["shards","glass"]:
				if c.public.five_day.done.has(task): continue
				if not await physical(task): return
			if not check(c.public.five_day.branches.get("glass_repaired",false),"a broken side window must be repaired before leaving"): return
		elif not check(not c.public.five_day.branches.get("glass_repaired",false),"the intact window needs no shards or replacement glass"): return
		if not check(c.public.five_day.event=="D2-02","continuous route reaches laundry after actual delivery and angle-preview installation"): return
		if not await boundary_checkpoint("D2-02"): return
	if OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_STOP")=="D2-02": return
	# The normal walk to Laundry can be long after the original courier work.
	# Use carried rations and water via the existing backpack, before departure.
	if not await preparation_meal(): return
	if not await drink_water(45): return
	for task in ["ticket","load"]:
		if not await physical(task): return
	for i in 540:
		if float(c.public.total_time)>=float(c.public.five_day.world.laundry.ready_at): break
		await step()
	if not check(float(c.public.total_time)>=float(c.public.five_day.world.laundry.ready_at),"actual number 04 cycle stops before collection"): return
	for task in ["cloth","coat","admin","voice","latch"]:
		if not await physical(task): return
		if task=="cloth" and not check(not p.submerged and p.inventory.amount("cloth",p)==1,"exactly one canvas from the dryer"): return
		if task=="coat":
			var air=c.five_day.air
			if not check(p.submerged and air.dip.id==p.peer_id,"04 pulls the operator through the door"): return
			var here=p.global_position
			await step(38)
			await capture_endpoint("laundry-grab")
			await step(54)
			await capture_endpoint("laundry-face")
			for i in 300:
				if air.dip.t>=air.Stage.FALL+.72: break
				await step()
			var select_key=KEY_A if air.dip.dry==0 else KEY_D
			if air.dip.dry!=1:
				key(select_key); key(select_key,false)
			await step(18)
			await capture_endpoint("laundry-return")
			if DisplayServer.get_name()!="headless":
				var drum=air.stage
				if not check(is_instance_valid(drum) and drum.visible and drum.hatches.size()==3 and is_instance_valid(drum.water),"04 shows all three doors and the water after collection"): return
				if not check(is_instance_valid(drum.keys) and not drum.keys.text.is_empty() and drum.keys.modulate.a>0.,"04 displays the door controls before the first push"): return
			key(KEY_E); key(KEY_E,false)
			await step(85)
			if not check(not p.restrained() and p.global_position.distance_to(here)<.18 and c.public.five_day.world.get("backwash")=="dry","the silent door returns us to the washer without moving the capsule"): return
			if not check(c.public.five_day.done.has("coat") and p.inventory.amount("returned_coat",p)==1 and p.inventory.amount("cloth",p)==1,"one personal coat plus one shared canvas"): return
		if task in ["admin","voice","latch"]: await capture_endpoint("laundry-"+task)
	var attendant=c.five_day.actors.laundry_admin
	var counter=attendant.global_position
	if not check(c.five_day.interaction.primary("five_laundry_exit").is_empty() and c.targets.five_laundry_exit.collision_layer==0,"no exit prompt or interaction area"): return
	if not await walk("laundry front public area",point("laundry_exit")): return
	await step(4)
	if not check(c.public.five_day.event=="D2-03" and p.inventory.amount("wedge",p)==0,"walking through the front door advances without dispensing wedges"): return
	if not check(not attendant.moving and attendant.avatar.locomotion=="idle" and attendant.global_position.distance_to(counter)<.01,"real attendant stays by the till"): return
	if not await boundary_checkpoint("D2-03"): return
	if OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_STOP")=="D2-03": return
	await fuel_route()
func cross_bay() -> bool:
	var passage=c.five_day.fuel.passage
	var fuel=c.public.five_day.world.fuel
	if not fuel.has("road"):
		var delta=c.five_day.fuel.inspection_point()-p.camera.global_position
		p.yaw=atan2(-delta.x,-delta.z); p.pitch=atan2(delta.y,Vector2(delta.x,delta.z).length())
		for i in 120:
			await step()
			if passage.inside(p.global_position): break
		if not check(passage.inside(p.global_position),"a look from the yellow handle admits us without E or a return to the counter"): return false
		await step(95)
		if not check(c.public.five_day.world.fuel.road.wave<0.,"the wave waits for feet, not the first look"): return false
		await capture_endpoint("fuel-alone")
	for i in 100:
		if passage.inside(p.global_position) or c.public.five_day.done.has("empty"): break
		await step()
	fuel=c.public.five_day.world.fuel
	if not fuel.has("road"): return c.public.five_day.done.has("empty")
	if fuel.road.wave<0.:
		if not await walk_line("approach the first inverted car",passage.centre+Vector3(-3.46,0.,-.58)): return false
		await step(12)
		if not check(c.public.five_day.world.fuel.road.wave>=0.,"footfall, not looking time, begins the procession"): return false
	var tracked=passage.inside(p.global_position)
	var offset=p.global_position-passage.centre
	var bearing=p.yaw
	var onset=c.public.five_day.world.fuel.road.wave
	for i in 1150:
		if c.public.five_day.done.has("empty"): break
		if not check(c.public.five_day.world.fuel.road.wave==onset,"one common wavefront"): return false
		if i==118: await capture_endpoint("fuel-crest")
		if i==469: await capture_endpoint("fuel-horizon")
		await step()
	if not check(c.public.five_day.done.has("empty") and not passage.inside(p.global_position),"shop voice returns us to the station"): return false
	if tracked:
		var delta=p.global_position-passage.bay-offset
		if not check(Vector2(delta.x,delta.z).length()<.19 and absf(angle_difference(bearing,p.yaw))<.03,"safe open ground retains the last position and heading from the road"): return false
	return check(c.handbook.destination()=="five_fuel_counter","ask the manager before desk or driver")

func fuel_route():
	if not await drink_water(): return
	for task in ["register","cart"]:
		if c.public.five_day.done.has(task): continue
		if not await physical(task): return
		if task=="cart": await capture_endpoint("fuel-cart")
	for task in ["empty","manager","rollcall","isolate","power","charge"]:
		if c.public.five_day.done.has(task): continue
		if task=="rollcall" and c.five_day.fuel.Shift.precleared(c.public.five_day): continue
		var physical_items=preload("res://scripts/campaign/physical_items.gd")
		var before_pickup=physical_items.owned(c.public,p.peer_id).duplicate(true) if task=="power" else {}
		var grants=physical_items.grants(c.public,"D2-03/power") if task=="power" else {}
		if not await physical(task): return
		await capture_endpoint("fuel-"+task)
		if task=="power":
			var owned_before=physical_items.owned(c.public,p.peer_id).duplicate(true)
			if not check(owned_before.get("wedge",0)==2,"two stops for the alley, with no legacy duplication"): return
			if not check(c.public.five_day.world.fuel.collected and not c.public.five_day.world.fuel.charged
				and grants.keys().all(func(item): return int(owned_before.get(item,0))==int(before_pickup.get(item,0))+int(grants[item])),
				"actual E at the fuel counter grants the original uncharged kit, including tester, exactly once"): return
			if not await take_out_owned("strap"): return
			await step(12)
			var model=p.arm_motion.item_models.get("strap")
			if not check(p.held_item.current=="strap" and is_instance_valid(model) and model.is_visible_in_tree() and model.has_node("FoldedFixedStrap/FoldedWovenBand"),"actual received strap equips the folded band and steel buckle in first person"): return
			if not check(preload("res://scripts/campaign/physical_items.gd").owned(c.public,p.peer_id)==owned_before,"inspecting received strap preserves all original fuel supplies"): return
			if not check(model.has_node("FoldedFixedStrap/ShortFreeEnd") and p.arm_motion.hand.visible() and p.arm_motion.grip_error<.002,"loose end passes through the buckle and the rolled band rests on a palm"): return
			await capture_endpoint("fuel-held-strap")
	if not check(c.public.five_day.event=="D2-04","continuous fuel route moves returns, verifies crew, seals lane and charges the separate loan pack"): return
	if not await boundary_checkpoint("D2-04"): return
	if OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_STOP")!="D2-04": await alley_route()
func secure_alley() -> bool:
	return await physical("wedge",false)

func run_home() -> bool:
	Input.action_press("sprint")
	var reached=await walk("sprint home from the road",c.Layout.home_point(c,"Visitor"))
	Input.action_release("sprint")
	if not reached: return false
	if not c.model.flag("home_door_open"):
		await aim(c.targets.home_door)
		if not check(c.aim()=="home_door","ordinary handle on the outside"): return false
		key(KEY_E); key(KEY_E,false); await step(48)
	return await walk_line("clear the front leaf",point("home_door")+c.five_day.alley.inward()*.75)

# The 120 bootstrap ticks can already take a restored pursuer around
# the porch. Observe that walk from the restored pose, not just its end.
func observe_alley_return():
	var body=c.five_day.actors.get("alley_figure")
	if not is_instance_valid(body): return
	var at=body.global_position-c.ORIGIN
	var stride=at-alley_return.last
	stride.y=0.
	alley_return.longest=maxf(alley_return.longest,stride.length())
	alley_return.front=maxf(alley_return.front,at.z)
	alley_return.last=at

func resume_alley_return():
	var f=c.model.data.five_day
	var row=f.world.actors.get("alley_figure",{})
	if not f.done.has("wedge") or f.done.has("escape"): return
	if not row.get("street",false) or row.get("phase","") not in ["pursuit","pounding"] or not c.five_day.alley.household_inside(): return
	var at=Vector3(row.position[0],row.position[1],row.position[2])
	var porch=c.Layout.home_point(c,"Visitor")-c.ORIGIN
	var flank=absf(at.x-porch.x)>.85 and at.y<porch.y-.24 and absf(at.z-porch.z)<2.
	alley_return={"host":p.global_position,"last":at,"longest":0.,"front":at.z,"flank":flank,"porch":porch}
	physics_frame.connect(observe_alley_return)

func alley_route():
	if not alley_return.is_empty():
		if not check(c.public.five_day.world.alley.lamps==3 and c.five_day.alley.safe_team(),"wedged escape resumes inside the shut front door after the three lamps"):
			physics_frame.disconnect(observe_alley_return)
			return
		await alley_at_home()
		return
	if not await drink_water(): return
	if not c.public.five_day.done.has("call"):
		if not await phone("call"): return
		if not await walk("house inside before alley departure",point("home_door")+Vector3(0,0,-1.3)): return
		if not await walk_line("house front threshold to alley",point("home_door")+Vector3(0,0,1.2)): return
		if not await alley_guidance(): return
	for task in ["isolate","module","cover","light"]:
		if c.public.five_day.done.has(task): continue
		if not await physical(task): return
	if not await wait_actor("alley_figure","pursuit",600): return
	if not check(c.public.five_day.world.alley.lamps==3,"three actual lamps reveal the turning pursuer before escape"): return
	if not await walk_line("run through lit alley gate",point("alley_gate"),true): return
	if not await secure_alley(): return
	for at in [Vector3(25,.16,-74.5),Vector3(24,.16,-62),Vector3(24,.16,-58.7)]:
		if not await walk_line("escape along surveyed shop lane",c.ORIGIN+at,true): return
	if not check(not c.public.five_day.done.has("escape") and c.handbook.destination()=="home_door","street still dangerous; route home"): return
	if not await run_home(): return
	await alley_at_home()

func alley_at_home():
	await aim(c.targets.home_door)
	var arrived=await wait_actor("alley_figure","pounding",1500)
	if not alley_return.is_empty():
		physics_frame.disconnect(observe_alley_return)
		print("ALLEY_RETURN ",alley_return)
		if not check(p.global_position.distance_to(alley_return.host)<.35,"host waits at the restored indoor pose"): return
		if alley_return.flank:
			if not check(alley_return.front>alley_return.porch.z+3.2 and alley_return.longest<.13,"pursuer rounds the porch on foot before climbing the front steps"): return
	if not arrived: return
	if not check(c.five_day.alley.at_door(c.five_day.actors.alley_figure),"pursuer reaches the actual outside of the front door"): return
	if not check(c.five_day.alley.safe_team() and not c.public.five_day.done.has("escape"),"door shuts behind the last runner before pounding"): return
	await capture_endpoint("alley-front-door")
	if not await wait_actor("alley_figure","left",300): return
	await step(2)
	var a=c.five_day.alley
	if not check(c.public.five_day.done.has("escape") and not c.five_day.actors.alley_figure.visible and not a.fittings.wail.playing,"last blow cuts the pursuit, body and voice together"): return
	if not await seventh_door(): return
	if not await physical("rest"): return
	if not check(c.public.five_day.event=="D3-01","actual repair, reveal, sprint home and pounding lead into third day"): return
	if not await boundary_checkpoint("D3-01"): return
	if OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_STOP")!="D3-01": await hospital_route()
func hospital_route():
	if c.public.five_day.event=="D3-01":
		if not c.public.five_day.done.has("ask"):
			if not await walk("inside front door before hospital visit",point("home_door")+Vector3(0,0,-.9)): return
			await aim(c.targets.home_door)
			if c.model.flag("home_door_open"): key(KEY_E); key(KEY_E,false); await step(120)
			if not check(not c.model.flag("home_door_open"),"real front door closes before hospital visitor verification"): return
			if not await wait_actor("hospital_logistics","waiting"): return
			if not await visitor("ask"): return
			await exit_dialogue()
		if not c.public.five_day.done.has("hospital") and not await phone("hospital"): return
		if not c.public.five_day.done.has("donate"):
			if not await visitor("donate"): return
			await exit_dialogue()
		if not c.public.five_day.done.has("place"):
			if not await wait_actor("hospital_logistics","backed_off"): return
			if not await physical("place"): return
		if not await walk("front entry after linen handover",point("home_door")): return
		if not await walk_line("return indoors after actual linen donation",point("home_door")+Vector3(0,0,-.9)): return
		await aim(c.targets.home_door)
		if c.model.flag("home_door_open"): key(KEY_E); key(KEY_E,false); await step(120)
		if not check(not c.model.flag("home_door_open"),"real door closes with donating player indoors"): return
		if c.public.five_day.event=="D3-01" and not await physical("close",false): return
		if not check(c.public.five_day.event=="D3-02","actual hospital callback and canvas handover start hospital supply story"): return
		if not await boundary_checkpoint("D3-02"): return
		if OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_STOP")=="D3-02": return
	# A save after landing must not replay the storm. A fresh walk must see it.
	var rain_due=not c.model.data.five_day.world.has("updraft")
	if not await drink_water(): return
	for task in ["cargo","trolley","lane","label","wheelchair","door","extension","visit_note","visit_line","kit"]:
		if c.public.five_day.done.has(task): continue
		if task in ["visit_note","visit_line"] and c.five_day.Rules.prior_lesson(c.public.five_day): continue
		if task=="kit" and not await Survival.hospital_fill(self): return
		if not await physical(task): return
		if task=="cargo" and rain_due and not check(updraft_checked,"the walk to the community crate includes the full storm"): return
	if not check(c.public.five_day.event=="D3-03","actual supply trolley, wheelchair, isolation, family visit and bag handoff finish the hospital without a required lesson"): return
	if not await boundary_checkpoint("D3-03"): return
	if OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_STOP")!="D3-03": await third_day_route()
func switch_on_workroom(room: String,standing: Vector3) -> bool:
	var lighting=c.home_lighting; var key_name=lighting.PREFIX+room
	print("WORKROOM_LIGHTING_DIAGNOSTIC room=",room," layout=",c.map.get_meta("layout_revision","")," map_kind=",c.map_kind," map_id=",c.map.get_instance_id()," lighting_map_id=",lighting.map_id," same_controller=",lighting.c==c," fixtures=",lighting.fixtures.keys()," registered=",c.targets.has(key_name))
	for target in c.map.find_children("*","Area3D",true,false):
		if str(target.get_meta("campaign_target","")).begins_with(lighting.PREFIX): print("WORKROOM_ORIGINAL_PANEL path=",target.get_path()," key=",target.get_meta("campaign_target")," registered=",c.targets.get(target.get_meta("campaign_target"))==target," queued=",target.is_queued_for_deletion())
	if not check(lighting.operable(key_name) and c.targets.has(key_name),"actual original wall circuit is available: "+room): return false
	if lighting.switched(c.public,key_name): return true
	if not await walk_target("original "+room+" light switch",key_name,c.ORIGIN+standing): return false
	await aim(c.targets[key_name])
	if not check(c.aim()==key_name,"normal ray selects actual "+room+" wall switch"): return false
	key(KEY_E); key(KEY_E,false); await step(6)
	return check(lighting.switched(c.public,key_name) and lighting.fixtures[key_name].on,"normal E turns on original "+room+" bulbs before taking out materials")

func night_door(task: Dictionary) -> bool:
	var w=c.five_day
	var door=w.physical_key(task.station)
	var proxy=c.targets[w.reinforcement.BINDINGS[task.station]]
	if not check(proxy.collision_layer==0 and c.aim()==door,"one normal door target, no second work area: "+door): return false
	if c.model.flag(door+"_open"):
		key(KEY_E); key(KEY_E,false)
	for i in 300:
		if w.interaction.closed(door): break
		await step()
	if not check(w.interaction.closed(door),"normal E closes "+door): return false
	if task.id=="shutter":
		await step(3)
		return check(c.public.five_day.done.has("shutter") and not c.public.five_day.holds.has("shutter"),"one shutter operation; no second story command")
	await aim(c.targets[door])
	var hint=w.hint(c.aim())
	if not check(c.aim()==door and "[ E ] 开门" in hint and "[ 按住 左键 ]" in hint and not c.public.five_day.done.has(task.id),"ordinary and secondary actions share the leaf"): return false
	var latch=w.reinforcement.hardware.inner[0]
	var poses=[]
	key(MOUSE_BUTTON_LEFT,true,true)
	for i in 260:
		if c.public.five_day.done.has(task.id): break
		if i%6==0: held_poll(MOUSE_BUTTON_LEFT)
		await step()
		var fraction=w.night.progress(task.id)
		if poses.size()<3 and fraction>=[.1,.44,.86][poses.size()]:
			var grip=w.night.work_grip(task.id)
			if is_instance_valid(grip) and grip.is_visible_in_tree():
				poses.append(grip.transform)
				await capture_endpoint("night-"+str(task.id)+"-"+str(poses.size()))
	key(MOUSE_BUTTON_LEFT,false,true); await step(3)
	if not check(poses.size()==3 and w.interaction.closed(door) and c.public.five_day.done.has(task.id),"左键 animates the work without reopening the leaf: "+door): return false
	if task.id=="glass": return check(w.night.boards.get_children().all(func(b): return b.visible and b.get_child(1).collision_layer==1),"all seven boards seated")
	return check(poses[0].origin.distance_to(poses[1].origin)>.12 and absf(poses[1].origin.x-poses[2].origin.x)>.09 and not poses[2].basis.is_equal_approx(latch.get_node("ReleaseHandle").basis),"bolt offered, slid into keeper and handle turned down")

func d3_06_wake_controls(expect_own_sleep: bool) -> bool:
	# The story event changes before the original bed camera (7.2s) yields
	# input. Do not send B through, recreate or bypass that presentation.
	var saw_sleep_capture=false
	for i in 1200:
		var sleep=c.public.get("sleep_scene",{})
		var live_scene=not sleep.is_empty() and float(c.public.total_time)<float(sleep.get("started",0))+float(sleep.get("duration",0))
		if current_endpoint()!="D3-06" or c.failure: break
		if live_scene and c.life_view.sleeping and game.ui_block and is_instance_valid(c.life_view.sleep_camera) and root.get_camera_3d()==c.life_view.sleep_camera:
			saw_sleep_capture=true
		if not live_scene and not c.life_view.sleeping and not game.ui_block and c.ui.visible and root.get_camera_3d()==p.camera:
			print("D3_06_QA_WAKE ",JSON.stringify({"recorded_duration":sleep.get("duration",0),"waited_ticks":i,
				"observed_sleep_camera_and_input_block":saw_sleep_capture,"expected_live_transition":expect_own_sleep,
				"model_time":c.public.total_time,"owner_restored":p.camera.current,"night_age":c.public.five_day.world.night.age}))
			return check(not expect_own_sleep or saw_sleep_capture,"original sleep releases the player's camera and ordinary controls")
		await step()
	return check(false,"original sleep releases the player's camera and ordinary controls")

func third_day_route():
	var crossed_d3_sleep=false
	if c.public.five_day.event=="D3-03":
		for task in ["gather","share","pack","window"]:
			if c.public.five_day.event!="D3-03": break
			if c.public.five_day.done.has(task): continue
			if not await physical(task): return
		if not check(c.public.five_day.event=="D3-04","real shared meal, packed food and window lead to camp retreat"): return
		if OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_STOP")=="D3-04": return
	if c.public.five_day.event=="D3-04":
		if not await drink_water(): return
		if not c.public.five_day.done.has("survivor") and not await physical("survivor"): return
		if not await walk("east gate retreat",point("compound_gate")): return
		for i in 2400:
			if c.public.five_day.done.has("arrive") or c.failure: break
			await step()
		if not check(c.public.five_day.done.has("arrive") and not c.failure,"actual pursuers cross warning line while team reaches gate"): return
		for task in ["track","close","lock"]:
			if c.public.five_day.done.has(task): continue
			if not await physical(task): return
		if not check(c.public.five_day.event=="D3-05","real track clearance, sliding gate and inner-side lock finish retreat"): return
		if OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_STOP")=="D3-05": return
	if c.public.five_day.event=="D3-05":
		if not c.public.five_day.done.has("materials") and not await physical("materials"): return
		if not await switch_on_workroom("garage",Vector3(-14.6,.35,-24.76)): return
		if not await switch_on_workroom("living",Vector3(-12.02,.57,-20.05)): return
		if not await switch_on_workroom("kitchen",Vector3(-9.62,.57,-29.95)): return
		var physical_items=preload("res://scripts/campaign/physical_items.gd")
		var remaining=0
		for frame in c.five_day.reinforcement.DOORS:
			if not c.public.five_day.world.reinforcement.doors[frame].fitted: remaining+=1
		if not check(int(physical_items.owned(c.public,p.peer_id).get("repair_stock",0))==remaining,"original four-door stock matches unfinished fittings"): return
		for door in ["shutter","inner","back","front"]:
			for suffix in ["_check","_fit","_test"]:
				var task=door+suffix
				if c.public.five_day.done.has(task): continue
				if not await physical(task): return
				if suffix=="_fit":
					remaining-=1
					if not check(int(physical_items.owned(c.public,p.peer_id).get("repair_stock",0))==remaining,"actual fitting consumes exactly one original set: "+door): return
			var status=c.public.five_day.world.reinforcement.doors[door]
			if not check(c.public.five_day.done.has(door) and status.tested and status.locked and c.public.five_day.doors[door].reinforced and c.five_day.reinforcement.opening(door)<.025,"spring latch engages on first physical closure without a second E hold: "+door): return
		for task in ["weakness","release","rest"]:
			if c.public.five_day.done.has(task): continue
			if task=="rest":
				if not await walk("return through reinforced front entry",point("home_door")): return
				if not await walk_line("step inside before relatching reinforced front door",point("home_door")+Vector3(0,0,-.9)): return
				await aim(c.targets.home_door)
				if c.model.flag("home_door_open"): key(KEY_E); key(KEY_E,false); await step(120)
				if not check(not c.model.flag("home_door_open") and c.public.five_day.world.reinforcement.doors.front.locked,"actual reinforced front door re-latches after outside inspection"): return
			if not await physical(task): return
		if not check(c.public.five_day.event=="D3-06","four actual doors fitted, tested and locked before sleep"): return
		crossed_d3_sleep=true
		if OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_STOP")=="D3-06": return
	if c.public.five_day.event=="D3-06":
		var crossing_due=not c.model.data.five_day.world.night.started
		if not await d3_06_wake_controls(crossed_d3_sleep): return
		if not await take_out_owned("flashlight"): return
		if not p.flashlight: dispatched_key(KEY_F); dispatched_key(KEY_F,false); await step(3)
		if not check(p.inventory.equipped=="flashlight" and p.flashlight,"after natural sleep, actual backpack and F put a lit flashlight in hand"): return
		var bed=c.five_day.preparation.sleep.target(p.peer_id)
		var mattress=str(bed.get_meta("campaign_target","bed"))
		if not check(c.furniture.furniture.has(mattress) and c.furniture.hint(mattress).is_empty() and not "躺下" in c.prompt.text,"the wake-up search owns the mattress"): return
		await capture_endpoint("d3-06-after-wake-flashlight")
		key(KEY_E); key(KEY_E,false); await step(4)
		c.request("furniture","rest",mattress); await step(4)
		if not check(c.furniture.session(p.peer_id).is_empty() and p.camera.current,"E and a delayed nap request leave the player upright"): return
		for task in ["breach","chicken","wrap","dispose","shutter","glass","bolt","seventh","rest","face"]:
			if c.public.five_day.done.has(task): continue
			if task=="wrap":
				for i in 900:
					if c.public.five_day.world.night.fallen: break
					await step()
			if task=="face":
				await step(8*60)
				if OS.get_environment("FLOOR_PROTOCOL_WINDOW_E")=="1":
					if p.effective_flashlight(): dispatched_key(KEY_F); dispatched_key(KEY_F,false); await step(3)
					if not check(not p.effective_flashlight(),"manual window visit starts in the dark"): return
				else:
					if not await take_out_owned("flashlight"): return
					if not p.flashlight: dispatched_key(KEY_F); dispatched_key(KEY_F,false); await step(3)
			if not await physical(task): return
			if task=="chicken" and crossing_due and not check(night_view_checked,"the fresh door crossing exercised both Space gestures before settling"): return
		if not check(c.public.five_day.event=="D4-01","actual night breach, wrapped cargo, repairs, sleep and window reveal reach fourth day"): return
		if not await boundary_checkpoint("D4-01"): return
		if OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_STOP")!="D4-01": await fourth_day_visit_route()
func wait_for_departure(resumed: bool) -> bool:
	# Keep the resident at the actual saved position. Visiting the window
	# again would mask any dependency on interaction reach after restoring.
	var initial=p.global_position
	var rows=c.model.data.five_day.world.actors
	var trail={}
	for key in c.five_day.group_visit.members():
		var xyz=rows[key].position
		trail[key]={"start":xyz.duplicate(),"last":Vector2(xyz[0],xyz[2]),"max_step":0.,"metres":0.}
	var held=false
	var before=steps
	for remaining_tick in 1800:
		if c.public.five_day.event!="D4-01" or c.public.five_day.done.has("slit") or c.failure: break
		held=held or Input.is_physical_key_pressed(KEY_E)
		await step()
		for key in trail:
			var xyz=rows[key].position
			var at=Vector2(xyz[0],xyz[2])
			var moved=at.distance_to(trail[key].last)
			trail[key].max_step=maxf(trail[key].max_step,moved)
			trail[key].metres+=moved
			trail[key].last=at
			trail[key].phase=rows[key].phase
	print("CONTINUOUS_DEPARTURE resumed=",resumed," ticks=",steps-before," actors=",trail)
	if not check(c.public.five_day.event=="D4-02" and c.public.five_day.world.group_visit.slit and c.five_day.group_visit.all_phase("left"),"actual departure completes after key release and movement without reopening slit"): return false
	if not check(not held and initial.distance_to(p.global_position)<.35,"no input or return to the window needed while waiting for departure"): return false
	for i in 3:
		var key="group_"+str(i)
		var goal=c.five_day.Space.point(c,"A02",Vector3(-22+(i-1)*.65,.2,-13+i*.4))
		var xyz=rows[key].position
		if not check(Vector3(xyz[0],xyz[1],xyz[2]).distance_to(goal)<.55 and trail[key].max_step<.15,key+" walks to the actual street exit without a jump"): return false
	return true

func fourth_day_visit_route():
	if not check(DisplayServer.get_name()!="headless","fourth-day independent camera evidence requires actual rendering"): return
	if not c.public.five_day.done.has("ask"):
		for actor in ["group_0","group_1","group_2"]:
			if not await wait_actor(actor,"waiting"): return
		if not await visitor("ask"): return
		await exit_dialogue()
	if not c.public.five_day.done.has("callback") and not await phone("callback"): return
	if not c.public.five_day.done.has("camera"):
		if OS.get_environment("FLOOR_PROTOCOL_MOTION_PHONE")=="1":
			if not await charge_phone_if_low(): return
			if c.panel.visible:
				key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(4)
			key(KEY_TAB); key(KEY_TAB,false); await step(5)
			if not await ready_phone(): return
			if not check(c.panel.visible and c.modal_key=="handbook" and c.handbook.page=="monitor" and is_instance_valid(c.switchboard) and c.channel=="entry","Tab after the interrupted call opens the original entry monitor"): return
			var find=func(): return c.switchboard.motion
			if not await opening_click(find.call(),"运动物体识别",find): return
			if not check(is_instance_valid(c.switchboard.tape) and c.switchboard.tape==c.five_day.group_visit.replay_deck and not c.camera_feed.is_visible_in_tree(),"the original phone monitor becomes a time viewer"): return
			if not await inspect_motion(): return
			key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(4)
			if not check(not is_instance_valid(c.switchboard.tape) and c.switchboard.motion.is_visible_in_tree() and c.camera_feed.is_visible_in_tree() and c.channel=="entry","Esc restores the original live camera"): return
			key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(4)
		elif not await physical("camera"): return
		if OS.get_environment("FLOOR_PROTOCOL_INSPECT_TAPE")=="1":
			if not await phone_app("记录与核验"): return
			if not await actual_button("回拨与资料"): return
			if not await open_record_print(true,true): return
			var saved=c.five_day.group_visit.replay_deck
			if not check(saved.credited and not saved.playing and saved.scan==c.public.five_day.world.group_visit.scan and saved.index==saved.scan[0],"the phone archive reopens the exact filed frame"): return
			key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(4)
	if not c.public.five_day.done.has("reject"):
		if not await visitor("reject"): return
		await exit_dialogue()
	if c.public.five_day.world.group_visit.slit:
		if not await wait_for_departure(true): return
	elif not await physical("slit"): return
	check(c.public.five_day.event=="D4-02","actual group callback, stored optical replay, rejection and physical departure unlock procurement")
	if not await boundary_checkpoint("D4-02"): return
	if wants_after("D4-02"): await fourth_day_procurement_route()
func pin_supply_stop() -> bool:
	var f=c.public.five_day
	var first=""
	for stop in ["food","water","pickup"]:
		var button=c.panel_body.find_child("Supply_"+stop,true,false)
		var included=stop=="food" and c.State.FiveDay.Run.covers_food(c.public,game.players.size())
		var open=not f.done.has(stop) and not included
		if not check(is_instance_valid(button)==open,"home shows only outstanding stop: "+stop): return false
		if first.is_empty() and open: first=stop
	var target=func(): return c.panel_body.find_child("Supply_"+first,true,false)
	var station=c.five_day.physical_key(c.State.FiveDay.find_task(c.public,first).station)
	if not await opening_click(target.call(),"pin "+first,target): return false
	await step(15)
	if not check(c.handbook.page=="map" and c.handbook.tracked_place==station and c.task_focus.current(c).id==first and not f.done.has(first),"stop pin routes to a real counter without shopping"): return false
	var distance=c.panel_body.find_child("MapRouteDistance",true,false)
	var note=c.panel_body.find_child("MapRouteStatus",true,false)
	var route=c.handbook.navigation_route()
	if route.get("staged",false) and route.status=="ready" and not check(distance.text.begins_with("直线") and note.text.contains("%d m"%roundi(route.distance)),"distance to the first door does not label the whole trip"): return false
	await capture_endpoint("supply-map")
	return true

func after_campaign_presentation():
	# process_frame runs before ChapterDirector._process. Observe that pass,
	# even when several fixed steps share one frame or no GPU is present.
	await process_frame
	if DisplayServer.get_name()=="headless": await process_frame
	else: await RenderingServer.frame_post_draw

func check_bread_handoff(batch: Dictionary) -> bool:
	# Signing commits in physics. CounterHandover hides the bag and unloads
	# the balance in ChapterDirector._process, after the process_frame signal.
	var dispatch=c.five_day.dispatch
	var visible_before=is_instance_valid(batch.bag) and batch.bag.visible
	var signed_frame=Engine.get_process_frames()
	await after_campaign_presentation()
	var order=c.public.five_day.local_order
	var balance=batch.balance
	var same=is_instance_valid(batch.bag) and batch.bag==dispatch.gift and balance==dispatch.balance
	var unloaded=same and not batch.bag.visible
	print("D4_02_QA_PICKUP ",JSON.stringify({"order":order.get("number",""),"expected_order":batch.order,
		"status":order.get("status",""),"owed":batch.owed,"received":order.get("loaves_received",-1),
		"signed_frame":signed_frame,"presented_frame":Engine.get_process_frames(),"same_batch":same,
		"visible_before_draw":visible_before,"unloaded":unloaded,"load_kind":balance.load_kind,"elapsed":balance.elapsed}))
	if not check(unloaded and order.get("number","")==batch.order and order.get("status","")=="received"
		and order.get("loaves_received",-1)==batch.owed,"parcel and receipt agree after E"): return false
	if c.five_day.delivery.station_parcel.visible: return true
	if not check(balance.load_kind==dispatch.Balance.EMPTY,"the same scale unloads on the first presentation after collection"): return false
	for i in 63:
		if balance.elapsed>=balance.DAMP: break
		await step()
	print("D4_02_QA_SPRING ",{"elapsed":balance.elapsed,"reading":balance.reading,"pan":balance.pan.position.y,"rest":balance.REST})
	if not check(balance.elapsed>=balance.DAMP and is_zero_approx(balance.reading) and is_equal_approx(balance.pan.position.y,balance.REST),
		"empty scale and spring return to zero after the bread pickup"): return false
	await capture_endpoint("bread-removed")
	return true

func fourth_day_procurement_route():
	if c.public.five_day.done.has("lure") and c.five_day.preparation.robot.completed(c.public.five_day.world.preparation):
		await fourth_day_storage_and_sleep(); return
	if not c.public.five_day.done.has("route") and not await phone("route"): return
	var gate=c.public.five_day.world.get("camp",{})
	if not check(gate.get("daylight_route",false) and float(gate.door_angle)<.01 and float(c.compound_gates.state(c.five_day.camp.KEY).opening)<.01,"daytime patrol opens separate pedestrian leaf while main folding gate remains closed"): return
	if OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_TASK_STOP")=="passage":
		await daylight_passage(); return
	if not c.public.five_day.done.has("order"):
		# Reserve on the caller's handset before setting out. A checkpoint
		# already on the street may need the original Wi-Fi fallback.
		if not c.phone_power.online():
			if not await walk("home entry before community reservation",point("home_door")): return
			if not await walk_line("inside House Wi-Fi range for community reservation",point("home_door")+Vector3(0,0,-.9)): return
		if not check(c.phone_power.online(),"actual network permits community reservation"): return
		if not await phone("order"): return
	var delivered=c.State.FiveDay.Run.covers_food(c.public,game.players.size()) and OS.get_environment("FLOOR_PROTOCOL_BAKERY_ONLY")!="1"
	if delivered:
		for source in c.targets:
			if str(source).begins_with("water_HouseA_") and not c.Nutrition.drawn(c.model.data,p.peer_id,source):
				if not await Survival.fill(self,source,"household bottle before taking the short route to dispatch"): return
				break
	elif not c.public.five_day.done.has("food"):
		if not await physical("food"): return
		if not await Survival.diner_fill(self): return
	if not await Survival.bottle(self,"original bottle before community equipment collection",45,false): return
	if not c.public.five_day.done.has("water") and not await physical("water"): return
	if not c.public.five_day.done.has("pickup"):
		var gift=c.State.FiveDay.Run.at_desk(c.public,game.players.size())
		var paid=c.social.money()
		var packed=int(c.model.data.supplies.get("bread",0))
		var refill=c.public.five_day.world.preparation.has("supplement")
		var serial=int(c.model.data.get("dialogue_serial",0))
		if not await physical("pickup"): return
		var counter_lines=c.model.data.dialogue_log.filter(func(row): return int(row.get("id",0))>serial and row.speaker=="驿站员" and row.kind=="dialogue")
		if not check(counter_lines.size()==int(not refill),"the equipment introduction plays once, not on camera refills"): return
		if refill and not check(c.public.five_day.local_order.description.contains("已补领"),"the reservation no longer sends anyone back for cameras"): return
		if not check(int(c.model.data.supplies.get("bread",0))==packed+gift and c.social.money()==paid,"hardware counter hands over reserved bread exactly once at no charge"): return
		if gift>0 and not check(c.public.five_day.local_order.get("loaves_received",-1)==gift,"the receipt covers the original reservation"): return
	if OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_TASK_STOP")=="pickup":
		check(c.public.five_day.world.preparation.stock_received,"actual community procurement and same-day pickup completed"); return
	if int(c.model.data.supplies.get("food",0))>0 and not await preparation_meal(): return
	if not await drink_water(25): return
	var areas=preload("res://scripts/campaign/five_day_workflow.gd").BOARD_ZONES
	for task in areas["一楼"]+areas["二楼"]+areas["锁件"]+["windows"]:
		if c.public.five_day.done.has(task): continue
		if not await physical(task): return
		if int(c.model.data.supplies.get("food",0))>0 and not await preparation_meal(): return
	if OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_TASK_STOP")=="windows":
		var fitted=c.public.five_day.world.preparation
		check(c.public.five_day.done.has("windows"),"actual full-house window and both lock-cover reinforcement completed")
		check(fitted.board_kits==0 and fitted.boarding.size()==10 and fitted.boarding.values().all(func(done): return done),"eight panes and two lock fittings consume exactly one set each")
		return
	# The repair walk consumes real time and hydration. Eat existing food
	# before camera work rather than waiting until after a depletion failure.
	if not await preparation_meal(): return
	var needed=c.five_day.preparation.surveillance.required()
	for i in needed.size():
		var missing=needed.filter(func(site): return not c.public.cameras.has(site))
		if missing.is_empty(): break
		var socket=c.handbook.destination()
		var camera=socket.trim_prefix("camera_")
		if not check(socket.begins_with("camera_") and camera in missing,"objective leads directly to an empty mount: "+socket): return
		if not await acknowledge_items(): return
		var target=c.targets["camera_"+camera]
		var at=target.get_parent().to_global(target.get_meta("approach",target.position))
		if not await walk_target("indoor camera mount "+camera,"camera_"+camera,at): return
		await aim(target)
		if not check(c.aim()=="camera_"+camera,"normal ray selects camera mount: "+camera): return
		var ring=c.five_day.preparation.surveillance.rings[camera]
		if not check(ring.is_visible_in_tree(),"vacant mount has a visible amber seat: "+camera): return
		if p.inventory.equipped!="camera":
			key(KEY_E); key(KEY_E,false); await step(40)
			if not check(p.inventory.equipped=="camera" and c.camera_install.key.is_empty() and not c.panel.visible,"E takes the camera directly to hand without opening the bag"): return
		var unit=p.arm_motion.item_models.get("camera")
		if not check(is_instance_valid(unit) and unit.is_visible_in_tree() and unit.get_meta("asset_key","")=="home/cctv" and unit.find_child("WeatherSeal",true,false)!=null,"hand holds the actual camera head: "+camera): return
		key(KEY_E); key(KEY_E,false); await step(3)
		if not check(c.camera_install.key=="camera_"+camera and is_instance_valid(c.camera_install.preview),"actual indoor camera angle preview opens: "+camera): return
		key(KEY_ENTER); key(KEY_ENTER,false); await step(3)
		if not check(c.public.cameras.has(camera),"actual confirmation installs physical indoor camera: "+camera): return
		await process_frame; await process_frame
		if not check(not ring.visible and c.handbook.destination()!=socket,"installed socket releases the route and removes only its guide: "+camera): return
	for i in 60:
		if c.public.five_day.done.has("cameras"): break
		await step()
	if not check(c.public.five_day.done.has("cameras"),"installed camera coverage naturally completes without console registration"): return
	for task in ["power","alarm"]:
		if c.public.five_day.done.has(task): continue
		if not await physical(task): return
	check(c.public.five_day.done.has("alarm"),"actual installed camera coverage, backup power and fixed alarm test completed")
	if OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_TASK_STOP")=="alarm": return
	if not await alarm_coverage_map("fixed"): return
	if not check(c.five_day.preparation.surveillance.guard("cache").is_empty(),"powered camera array self-checks before opening any feed"): return
	if OS.get_environment("FLOOR_PROTOCOL_INSPECT_DAY_LENSES")=="1" and not await preparation_camera_views(): return
	if not await preparation_meal(): return
	if not await preparation_robot_route(): return
	if not await alarm_coverage_map("fixed-and-robot"): return
	if OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_TASK_STOP")=="lure": return
	await fourth_day_storage_and_sleep()

func fourth_day_storage_and_sleep():
	if not c.public.five_day.done.has("cache"):
		if not await preparation_stock(): return
		if not await physical("cache",false): return
	for door in ["back","shutter","inner","front"]:
		if not await close_door(c.five_day.reinforcement.DOORS[door]): return
	if not await home_dispenser_drink(): return
	if not await walk("assigned bed before preparation sleep",point("bed")): return
	for door in ["bedroom_door",c.five_day.intrusion.DOORS[0]]:
		if not c.model.flag(door+"_open"): continue
		var target=c.targets[door]; var bedside=point("bed")
		var inward=bedside-target.global_position; inward.y=0
		var at=target.global_position+inward.normalized()*.85; at.y=bedside.y
		if not await walk("close bedroom from inside "+door,at): return
		await aim(target); key(KEY_E); key(KEY_E,false); await step(120)
		if not check(not c.model.flag(door+"_open"),"actual bedroom door closes from inside: "+door): return
	if not await physical("rest"): return
	check(c.public.five_day.event=="D4-03","full actual procurement, protection, optics, robot practice and sleep lead to fourth night")
	check(c.public.spiderbot.battery>=60.,"the robot is ready for the fourth night without waiting at the charger")
	if c.public.five_day.event=="D4-03" and wants_after("D4-03"): await fourth_day_intrusion_route()

func charge_phone_if_low(minimum_level: float=25) -> bool:
	# Once sound has transferred, leaving a running siren for a full recharge
	# loses the diversion. Use the live charge until the pursuit ends.
	if c.public.five_day.event=="D4-04" and c.public.five_day.done.has("fixed") and not c.public.five_day.done.has("signal"):
		minimum_level=minf(minimum_level,8.0)
	if c.phone_power.level()>minimum_level: return true
	if not check(c.public.stage=="home" and c.map_kind=="home" and c.phone_power.chargers_powered(c.public),"low phone has a genuinely powered residential charger"): return false
	if c.panel.visible:
		if not check(c.modal_key=="handbook","low-phone charging can close actual phone panel"): return false
		key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
	if not check(not game.ui_block,"low-phone charging restores normal character control"): return false
	var nav=c.map.get_node("Navigation").neighborhood_map
	var night=c.public.five_day.event in ["D4-03","D4-04"]
	var bedroom_charge=night and absf(p.position.y-point("bed").y)<.75
	var chosen=""; var destination=Vector3.ZERO; var best_length=INF
	for charger_key in c.targets:
		if not str(charger_key).begins_with("charger_"): continue
		var charger=c.targets[charger_key] as Node3D
		if not is_instance_valid(charger): continue
		# Prefer a pad already reachable in the bedroom, without opening a door.
		if c.Layout.contains_home(c,p.global_position) and p.global_position.distance_to(charger.global_position)<2.7 and c.Reach.accessible(p,charger,2.4):
			await aim(charger)
			if c.aim()==str(charger_key):
				var length: float=p.global_position.distance_to(charger.global_position)*.001
				if length<best_length: chosen=str(charger_key); destination=p.position; best_length=length
				continue
		for radius in [.8,1.3,1.8]:
			for side in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK,Vector3(1,0,1),Vector3(-1,0,1),Vector3(1,0,-1),Vector3(-1,0,-1)]:
				var sample=Vector3(charger.global_position.x,p.global_position.y,charger.global_position.z)+side.normalized()*radius
				var at=NavigationServer3D.map_get_closest_point(nav,sample)
				if at.distance_to(sample)>.75 or absf(at.y-p.global_position.y)>.75 or not c.Layout.contains_home(c,at): continue
				if bedroom_charge and at.distance_to(point("bed"))>4.5: continue
				if not p.get_world_3d().direct_space_state.intersect_shape(p.motion_guard.query(at,p),1).is_empty(): continue
				var eye=at+Vector3(0,1.5,0); var surface=c.Reach.nearest(charger,eye)
				if eye.distance_to(surface)>2.4: continue
				# Match the ordinary camera ray, including furniture interaction areas.
				var sight=PhysicsRayQueryParameters3D.create(eye,charger.global_position,13); sight.exclude=[p.get_rid()]; sight.collide_with_areas=true
				var sight_hit=p.get_world_3d().direct_space_state.intersect_ray(sight)
				if sight_hit.is_empty() or str(sight_hit.collider.get_meta("campaign_target",""))!=str(charger_key): continue
				var parameters=NavigationPathQueryParameters3D.new(); parameters.map=nav; parameters.start_position=p.position; parameters.target_position=at; parameters.path_search_max_polygons=32768
				var path=c.five_day.underground.well.navigation_path(parameters)
				if path.is_empty() or path[-1].distance_to(at)>.3: continue
				var night_route_safe=true
				if night:
					for where in path:
						if not c.Layout.contains_home(c,where) or absf(where.y-p.position.y)>.75 or (bedroom_charge and where.distance_to(point("bed"))>4.5): night_route_safe=false; break
				if not night_route_safe: continue
				var length=0.0
				for i in range(1,path.size()): length+=path[i-1].distance_to(path[i])
				if length<best_length: chosen=str(charger_key); destination=at; best_length=length
	if not check(not chosen.is_empty(),"low phone finds reachable real charger without leaving bedroom at night"): return false
	if not await walk("actual wireless charger for low phone: "+chosen,destination): return false
	await aim(c.targets[chosen])
	if not check(c.aim()==chosen,"normal ray selects actual wireless charger: "+chosen): return false
	key(KEY_E); key(KEY_E,false); await step(3)
	if not check(c.phone_power.state().get("source","")==chosen,"normal E places actual phone on powered charger"): return false
	var before: float=c.phone_power.level()
	var fast=c.phone_power.rapid_limit(c.public,c.phone_power.state())>=85.
	if fast:
		key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false); await step(4)
		if not check(c.phone_power.state().get("rapid",false),"左键 transfers reserve power at the actual pad"):return false
		await capture_endpoint("emergency-charge")
	for frame in 60*600:
		if c.phone_power.level()>=85 or c.failure or p.downed or not c.phone_power.chargers_powered(c.public) or c.phone_power.state().get("source","")!=chosen: break
		# Waiting beside the pad still spends real survival time. Use the
		# carried stew through the ordinary backpack, without moving the phone.
		if frame%60==0:
			var needs=c.Nutrition.state(c.model.data,1)
			if (float(needs.hunger)<=55 or float(needs.hydration)<=45) and int(c.model.data.supplies.get("food",0))>0:
				if not await preparation_meal(): return false
			if not await Survival.bottle(self,"original phone-charge waiting",40,false): return false
			# Inventory use genuinely retrieves the phone. Restore the same pad
			# through ordinary E after either a real meal or a real bottle.
			if c.phone_power.state().get("source","")=="":
				await aim(c.targets[chosen])
				if not check(c.aim()==chosen,"normal ray selects charger after using actual carried supplies"): return false
				key(KEY_E); key(KEY_E,false); await step(3)
				if not check(c.phone_power.state().get("source","")==chosen,"normal E replaces retrieved phone on charger after real supplies"): return false
		await step()
		if frame%1800==0: print("CONTINUOUS_PHONE_CHARGE charger=",chosen," level=",c.phone_power.level()," backup=",c.public.five_day.world.get("preparation",{}).get("backup_seconds",0))
	print("CONTINUOUS_PHONE_CHARGE_END charger=",chosen," level=",c.phone_power.level()," source=",c.phone_power.state().get("source","")," powered=",c.phone_power.chargers_powered(c.public)," downed=",p.downed," failure=",c.failure)
	if not check(c.phone_power.level()>=85 and c.phone_power.level()>before,"actual powered charger raises phone battery to at least 85 percent"): return false
	await aim(c.targets[chosen])
	if not check(c.aim()==chosen,"normal ray still selects charger for phone pickup"): return false
	key(KEY_E); key(KEY_E,false); await step(3)
	return check(c.phone_power.state().get("source","")=="" and c.phone_power.level()>84,"normal E retrieves genuinely charged phone")

func phone_app(title: String) -> bool:
	if not await charge_phone_if_low(): return false
	return await open_carried_app(title)

func open_carried_app(title: String) -> bool:
	if not c.panel.visible: key(KEY_TAB); key(KEY_TAB,false); await step(3)
	if not check(c.panel.visible and c.modal_key=="handbook","actual carried phone opens app: "+title): return false
	if not await ready_phone(): return false
	if not await phone_back_home(): return false
	return await actual_button(title)

func alarm_coverage_map(label: String) -> bool:
	# View the normal phone map after real device rehearsal, using its existing
	# locate control. Coverage is judged from the captured playable map.
	if not await phone_app("地图"): return false
	if not await actual_button("定位"): return false
	if not check(c.targets.has("five_fixed_alarm") and c.public.five_day.done.has("alarm"),"actual rehearsed fixed alarm remains available for map inspection"): return false
	print("ALARM_COVERAGE_MAP ",label," fixed=",c.targets.five_fixed_alarm.global_position-c.ORIGIN," fixed_radius=",c.five_day.preparation.ALARM_RADIUS," preparation=",c.public.five_day.world.preparation," robot=",c.public.spiderbot," robot_radius=",c.five_day.preparation.robot.ALARM_RADIUS)
	await capture_endpoint("preparation-alarm-coverage-map-"+label)
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
	return check(not game.ui_block,"closing coverage map restores ordinary device interaction")

func phone_monitor() -> bool:
	if not await phone_app("家庭"): return false
	return await actual_button("打开实时画面")

func wait_story_fact(event: String,task: String,frames: int=600) -> bool:
	var listening=[]
	for i in frames:
		if c.public.five_day.event!=event or c.public.five_day.done.has(task) or c.failure: break
		if event=="D4-04" and task=="clear":
			var lure=c.five_day.lure
			listening.append({"wall_ms":Time.get_ticks_msec(),"process_frame":Engine.get_process_frames(),"physics_frame":Engine.get_physics_frames(),"model_time":c.public.total_time,"can_hear":lure.can_hear(1),"bedroom":lure.bedroom(1),"downstairs":lure.downstairs(),"distance":p.global_position.distance_to(c.ORIGIN+c.five_day.preparation.ALARM),"range":c.five_day.preparation.ALARM_RADIUS,"hearing":lure.hearing.duplicate(true),"lure":c.public.five_day.world.lure.duplicate(true)})
		await step()
	if not listening.is_empty():
		var result_path=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_RESULT")
		FileAccess.open(result_path.get_basename()+"-lower-listening.json",FileAccess.WRITE).store_string(JSON.stringify(listening,"\t"))
		print("LOWER_LISTENING_DIAGNOSTIC first=",listening[0]," last=",listening[-1])
	return check(c.public.five_day.event!=event or c.public.five_day.done.has(task),"actual scene completes without confirmation: "+event+"/"+task)

func monitor_channel(camera: String) -> bool:
	var selector=c.panel_body.find_child("Lens_"+camera,true,false)
	if not check(selector is Button and selector.is_visible_in_tree(),"actual monitor offers channel: "+camera): return false
	selector.pressed.emit(); await step(3)
	return check(c.channel==camera and is_instance_valid(c.camera_feed) and c.Household.camera_online(c.public,camera),"actual live monitor channel: "+camera)

func open_record_print(group: bool,filed: bool) -> bool:
	var name="StoryArchiveDoor" if group else "StoryArchiveEntrance"
	var find=func():return c.panel_body.find_child(name,true,false)
	await step(20); await process_frame
	var button=find.call()
	if not check(is_instance_valid(button) and button.still is ImageTexture and (button.identified if group else button.paired)==filed,"phone shows the original still with its corresponding receipt"): return false
	await capture_endpoint(name+("-marked" if filed else "-first"))
	return await opening_click(button,name,find)

static func mouse(root_view,at: Vector2,down: bool,button=MOUSE_BUTTON_LEFT):
	var input=InputEventMouseButton.new()
	input.position=at; input.global_position=at; input.button_index=button; input.pressed=down
	root_view.push_input(input,true)

func tape_frame(deck,i: int) -> Vector2:
	return deck.track.get_global_transform_with_canvas()*Vector2(deck.track.size.x*(i+.5)/deck.images.size(),deck.track.size.y*.5)

func tap_image(deck,px: Vector2):
	# Pixel coordinates measured on the recorded image, never actor transforms.
	var frame=deck.image_rect()
	var at=deck.glass.get_global_transform_with_canvas()*(frame.position+frame.size*px/Vector2(384,216))
	var motion=InputEventMouseMotion.new(); motion.position=at; motion.global_position=at
	root.push_input(motion,true)
	mouse(root,at,true); mouse(root,at,false)
	await step(4)

func motion_point(deck,i: int) -> Vector2:
	var next=deck.stamps[i+1] if i+1<deck.stamps.size() else deck.duration
	var ratio=(deck.stamps[i]+next)*.5/deck.duration
	var x=deck.PAD+(deck.track.size.x-2.*deck.PAD)*ratio
	return deck.track.get_global_transform_with_canvas()*Vector2(x,52.)

func inspect_motion() -> bool:
	var deck=c.five_day.group_visit.replay_deck
	await process_frame; await process_frame
	if not check(is_instance_valid(deck) and deck.ready_to_mark and deck.feed.is_visible_in_tree() and deck.feed.texture!=null,"visible continuous entry recording, no pre-award"): return false
	var before=-1; var peak=-1; var restored=-1
	for i in deck.rows.size():
		var row=deck.rows[i]
		if deck.Motion.abnormal(row):
			if peak<0 or row.extension>deck.rows[peak].extension: peak=i
		elif row.get("subjects",[]).size()==3 and row.get("extension",0.)<.05:
			if peak<0: before=i
			else: restored=i
	if not check(before>=0 and peak>before and restored>peak,"all three bodies extend together on the way in and return to normal"): return false
	if not check(deck.duration>3. and deck.stamps.size()>6 and not c.public.five_day.done.has("camera"),"recorded motion is not the old six stills"): return false
	var start=motion_point(deck,before)
	mouse(root,start,true); mouse(root,start,false); await step(3)
	if not check(deck.index==before and not deck.playing and not deck.anomaly(),"ruler selects a normal exposure"): return false
	await capture_endpoint("group-approach-replay")
	await tap_image(deck,(deck.boxes()[0].get_center()-deck.window.position)/deck.window.size*deck.Evidence.SIZE)
	if not check(not c.public.five_day.done.has("camera"),"the same people in a normal exposure are not evidence"): return false
	var stop=motion_point(deck,peak)
	mouse(root,start,true)
	var move=InputEventMouseMotion.new(); move.button_mask=MOUSE_BUTTON_MASK_LEFT
	move.position=stop; move.global_position=stop; move.relative=stop-start
	root.push_input(move,true); mouse(root,stop,false); await step(4)
	if not check(not deck.dragging and deck.index==peak and deck.anomaly() and not c.public.five_day.done.has("camera"),"seeking to the abnormal frame does not certify it"): return false
	await capture_endpoint("group-abnormal-before-click")
	var pixel=deck.boxes()[1].get_center()
	var subject=deck.Evidence.hit_box(deck.boxes(),pixel.floor())
	await tap_image(deck,(pixel-deck.window.position)/deck.window.size*deck.Evidence.SIZE)
	if not await wait_story_fact("D4-01","camera",150): return false
	await step(3)
	await capture_endpoint("group-abnormal-filed")
	return check(deck.credited and not deck.playing and deck.index==peak and deck.scan==[peak,subject] and not c.public.five_day.world.group_visit.has("pair"),"a single hit saves the displayed person and frame without a comparison")

func inspect_garage_recording() -> bool:
	var deck=c.five_day.intrusion.replay_deck
	var task="record"
	var slot="intrusion"
	var label="shutter"
	await process_frame; await process_frame
	if not check(deck.can_pair and deck.ready_to_mark,"actual recording has two independently selectable positions: "+label): return false
	key(KEY_SPACE); key(KEY_SPACE,false); await step(4)
	var at=deck.index; var age=deck.watched
	await step(95)
	if not check(not deck.playing and deck.index==at and deck.watched==age,"pause stops evidence time while the house still runs"): return false
	key(KEY_RIGHT); key(KEY_RIGHT,false); await step(2)
	if not check(deck.index==at+1 and not c.public.five_day.done.has(task),"arrow advances one still, not the story"): return false
	await tap_image(deck,Vector2(314,80))
	if not check(deck.marks.is_empty() and not c.public.five_day.done.has(task),"aiming at an empty wall or courtyard is not evidence"): return false
	var first=0
	var second=deck.Evidence.entry_index(deck.rows)
	if not check(second>=0,"entry still is present in the filmstrip"): return false
	key(KEY_R); key(KEY_R,false); await step(4)
	if not check(deck.playing and deck.index==0,"restart from a missed mark"): return false
	# Drag the actual filmstrip from the end to the first subject.
	var start=tape_frame(deck,deck.images.size()-1); var stop=tape_frame(deck,first)
	mouse(root,start,true)
	var move=InputEventMouseMotion.new(); move.button_mask=MOUSE_BUTTON_MASK_LEFT
	move.position=stop; move.global_position=stop; move.relative=stop-start
	root.push_input(move,true); mouse(root,stop,false); await step(3)
	if not check(not deck.playing and deck.index==first and not deck.dragging,"dragging back across the strip selects and releases a still"): return false
	var boxes=deck.Evidence.still_boxes(deck.rows[first],false)
	if not check(not boxes.is_empty(),"the first occupied still has a clickable silhouette: "+label): return false
	await tap_image(deck,boxes[0].get_center())
	await capture_endpoint(label+"-focus")
	if not check(deck.marks.size()==1 and not c.public.five_day.done.has(task),"the yard alone is not a garage crossing"): return false
	var pos=tape_frame(deck,second); mouse(root,pos,true); mouse(root,pos,false); await step(4)
	if not check(deck.index==second,"pointer selects a second contact sheet frame"): return false
	if not check(c.public.five_day.done.has("record") and not deck.comparing and deck.watched<1.0,"seeking to the crossing earns credit before the second mark"): return false
	boxes=deck.Evidence.still_boxes(deck.rows[second],false)
	if not check(not boxes.is_empty(),"the second occupied still has a clickable silhouette: "+label): return false
	await tap_image(deck,boxes[0].get_center())
	await step(5)
	await capture_endpoint(label+"-compare")
	var pair=c.public.five_day.world[slot].get("pair",[])
	if not check(deck.comparing and deck.credited and c.public.five_day.done.has(task) and pair.size()==2 and deck.watched<1.0,"two visible hits, not passive time, saved the comparison: "+label): return false
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(4)
	if not check(not c.panel.visible,"closing the clip releases ordinary control"): return false
	if not await phone_app("记录与核验"): return false
	if not await actual_button("回拨与资料"): return false
	if not await open_record_print(false,true): return false
	var again=c.five_day.intrusion.replay_deck
	return check(again!=deck and again.comparing and again.marks==pair,"phone archive restores both on-site marks: "+label)

func credited_at_crossing(deck) -> bool:
	if not check(is_instance_valid(deck),"entry remains visible for the handoff"): return false
	var index=deck.source_index()
	return check(index>=0 and deck.rows[index].phase=="garage" and deck.watched<maxf(6.,deck.period*deck.rows.size()) and not c.public.five_day.done.has("live"),"entry is credited on the crossing, before the end and before the bedroom")

func recognized_at_door(camera: String) -> bool:
	# These residents are already at the door. Allow a UI refresh, not
	# the old 2.5 second dwell or the subsequent pounding animation.
	for i in 18:
		var box=c.switchboard.markers.front() if not c.switchboard.markers.is_empty() else null
		if is_instance_valid(box) and box.is_visible_in_tree() and box.confirmed and box.channel==camera: break
		await step()
	var s=c.public.five_day.world.intrusion
	if not check(s.viewed.count(camera)==1 and s.activated.count(camera)==1,"one visible visitor immediately registers once: "+camera): return false
	# The last sighting advances to D4-04 during physics. As in remote_robot(),
	# inspect the live overlay after the resulting handset layout has drawn.
	await process_frame; await process_frame
	var target=c.switchboard.markers.front() if not c.switchboard.markers.is_empty() else null
	var ready=is_instance_valid(target) and target.channel==camera and target.is_visible_in_tree() and target.confirmed and not target.disabled
	if not ready:
		print("DOOR_OPTICS event=",c.public.five_day.event," live=",c.five_day.preparation.surveillance.live_channel(c)," size=",c.camera_feed.size," markers=",c.switchboard.markers.size()," first=",[target.channel,target.subject,target.is_visible_in_tree(),target.confirmed,target.disabled] if is_instance_valid(target) else [])
		await capture_endpoint("door-optics-"+camera)
	return check(ready,"the target has an acknowledged, still clickable marker: "+camera)

# FLOOR_PROTOCOL_INSPECT_TAPE=monitor: the player returns after the line
# was cut, without a co-op watch or a trip through the records app.
func solo_garage_monitor() -> bool:
	if not await charge_phone_if_low(): return false
	key(KEY_TAB); key(KEY_TAB,false); await step(5)
	if not await ready_phone(): return false
	if not check(c.handbook.page=="monitor" and is_instance_valid(c.switchboard) and c.channel=="garage" and not c.public.cameras.garage.online,"Tab selects the severed garage feed"): return false
	var board=c.switchboard
	for i in 180:
		if is_instance_valid(board.tape) and board.tape.watched>.25: break
		await step()
	if not check(is_instance_valid(board.tape) and board.tape.images.size()>=3 and not c.camera_feed.is_visible_in_tree(),"captured entry plays on the monitor, not as a live feed"): return false
	key(KEY_SPACE); key(KEY_SPACE,false); await step(12)
	if not check(not board.tape.playing and not c.public.five_day.done.has("record"),"pausing the first frame earns no evidence"): return false
	c.request("five_intrusion_confirm","D4-03/record/entry:0","phone")
	if not check(not c.public.five_day.done.has("record"),"host rejects a non-entry frame in a valid viewing session"): return false
	await capture_endpoint("intrusion-monitor-replay")
	key(KEY_SPACE); key(KEY_SPACE,false)
	if not await wait_story_fact("D4-03","record",900): return false
	if not credited_at_crossing(board.tape): return false
	for i in 180:
		if not is_instance_valid(board.tape): break
		await step()
	var room="room"+str(int(c.Layout.assignment(c,1).room))
	if not check(c.switchboard==board and not is_instance_valid(board.tape) and c.five_day.preparation.surveillance.live_channel(c)==room,"the crossing hands the same phone to the resident's live door without E"): return false
	if not await recognized_at_door(room): return false
	await capture_endpoint("intrusion-monitor-door")
	if not await wait_story_fact("D4-03","live",45): return false
	return check(room in c.public.five_day.world.intrusion.viewed and c.public.five_day.event=="D4-04","the first sighting opens the fixed alarm without a dwell")

func fourth_day_intrusion_route():
	if not check(DisplayServer.get_name()!="headless","intrusion replay requires actual rendered capture"): return
	await step(8*60)
	if not check(c.public.five_day.done.has("wake") and not c.life_view.sleeping,"nightmare ends without a second bed interaction"): return
	for meal in 4:
		if float(c.Nutrition.state(c.model.data,1).hydration)>=65: break
		if not await preparation_meal(): return
	for actor in c.five_day.intrusion.members():
		if c.public.five_day.world.actors[actor].phase in ["waiting","looking","pounding"]: continue
		if not await wait_actor(actor,"waiting",12000): return
	if not check(c.public.five_day.world.intrusion.inner_broken and c.public.five_day.world.intrusion.shutter_broken and c.public.five_day.world.intrusion.frames.size()>=3,"actual intruders break both original entrances and retain optical records"): return
	if not c.public.five_day.done.has("record") and OS.get_environment("FLOOR_PROTOCOL_INSPECT_TAPE")=="monitor":
		if not await solo_garage_monitor(): return
	elif not c.public.five_day.done.has("record"):
		if not await phone_app("记录与核验"): return
		if not await actual_button("回拨与资料"): return
		if not await open_record_print(false,false): return
		if not check(c.modal_key=="five_intrusion_replay" and c.five_day.intrusion.textures.size()>=3,"actual entry replay decodes captured optical frames"): return
		await capture_endpoint("intrusion-entry-replay")
		if OS.get_environment("FLOOR_PROTOCOL_INSPECT_TAPE")=="1":
			if not await inspect_garage_recording(): return
		else:
			if not await wait_story_fact("D4-03","record",900): return
			if not credited_at_crossing(c.five_day.intrusion.replay_deck): return
		await capture_endpoint("intrusion-entry-cut")
		key(KEY_E); key(KEY_E,false); await step(3)
		if not check(c.handbook.page=="monitor" and c.channel.begins_with("room") and c.camera_feed.is_visible_in_tree(),"E moves from the evidence straight to the live bedroom door"): return
		if not await recognized_at_door(c.channel): return
	elif not await phone_monitor(): return
	for room in c.public.five_day.world.intrusion.rooms:
		var camera="room"+str(room)
		if camera in c.public.five_day.world.intrusion.viewed: continue
		if not await monitor_channel(camera): return
		if not await recognized_at_door(camera): return
		await step(3*60)
		if not check(c.public.five_day.world.actors["intruder_"+str(room)].phase=="pounding","actual visitor notices camera and pounds bedroom door"): return
		await capture_endpoint("intrusion-"+camera+"-pounding")
	if not await wait_story_fact("D4-03","live"): return
	if not check(c.public.five_day.event=="D4-04","actual nightmare, entrance replay and door optics lead to lure night"): return
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
	if not await boundary_checkpoint("D4-04"): return
	if wants_after("D4-04"): await fourth_day_lure_route()

func remote_robot() -> bool:
	if not c.panel.visible or c.handbook.page!="monitor":
		if not await phone_monitor(): return false
	# The server can record clear during physics. Inspect after the next
	# rendered switchboard, not four simulated ticks of the previous frame.
	await process_frame; await process_frame
	var board=c.switchboard
	if not check(c.handbook.destination().is_empty() and c.handbook.navigation_destination().get("mobile",false),"night remote goal uses the handset, never a walking route downstairs"): return false
	if not check(is_instance_valid(board) and board.takeover.is_visible_in_tree() and not board.robot_view.visible,"live switchboard replaces spectator link with one direct E control"): return false
	var outside=c.public.five_day.done.has("outside")
	await capture_endpoint("relay-yard" if outside else "relay-bedroom")
	if outside:
		if not await opening_click(board.takeover,"take over after yard crossing"): return false
	else:
		key(KEY_E); key(KEY_E,false)
	await step(5)
	return check(c.spiderbot.viewing() and c.spiderbot.controls(1),"actual monitor joins deployed robot directly without reopening phone or Space")

func fourth_day_lure_route():
	# The night's fixed-alarm action requires staying in the assigned bedroom.
	# Eat carried food if needed; household drinking is completed before sleep.
	for meal in 4:
		if c.public.five_day.done.has("signal") or float(c.Nutrition.state(c.model.data,1).hydration)>=65 or int(c.model.data.supplies.get("food",0))<=0: break
		if not await preparation_meal(): return
	var returning_after_loss=c.public.five_day.done.has("signal")
	if not c.public.five_day.done.has("fixed"):
		if not await phone_monitor(): return
		if OS.get_environment("FLOOR_PROTOCOL_WATCH_ECHO_END")=="1":
			var archive=c.optical_archive
			if not check(archive.slider.max_value>=1 and archive.resume_button.disabled,"camera has a recording before the siren starts"): return
			archive.slider.value=0; await step(2)
			if not check(archive.selected>=0 and c.camera_feed.texture is ImageTexture and c.five_day.lure.live_monitor_channel().is_empty(),"scrubbing cannot award a live observation"): return
			await capture_endpoint("lens-rewind")
			if not await actual_button("返回实时"): return
			if not check(archive.selected<0 and c.camera_feed.texture==c.optical_views[c.channel].get_texture(),"return button restores the actual camera"): return
		if not check(not c.switchboard.takeover.is_visible_in_tree() and c.switchboard.robot_view.visible,"before room clears, robot camera remains a spectator link"): return
		var alarm_button: Button=c.five_day.lure.fixed_alarm_switch
		if not check(is_instance_valid(alarm_button) and alarm_button.is_visible_in_tree() and not alarm_button.disabled
			and alarm_button.text=="E   开启固定警报","actual panel exposes button: 开启固定警报"): return
		key(KEY_E); key(KEY_E,false); await step(3)
		if not check(c.public.five_day.done.has("fixed"),"actual bedroom phone starts physical fixed alarm"): return
	if not c.public.five_day.done.has("clear"):
		for actor in c.five_day.intrusion.members():
			if not await wait_actor(actor,"lure_fixed",12000): return
		if not await phone_monitor(): return
		for room in c.public.five_day.world.intrusion.rooms:
			if not await monitor_channel("room"+str(room)): return
			await step(135)
			await capture_endpoint("lure-room"+str(room)+"-clear")
		if not await wait_story_fact("D4-04","clear"): return
		if not check(c.public.five_day.done.has("clear"),"actual camera and lower-floor listening establish safe bedroom departure"): return
	if not c.public.five_day.done.has("handoff"):
		if not await remote_robot(): return
		var early=c.panel_body.find_child("WatchRelay",true,false)
		if not check(is_instance_valid(early) and not early.is_visible_in_tree(),"no relay prompt before the sounding bot reaches the side yard"): return
		if not check(not c.spiderbot.console.buttons.alarm.visible,"no premature siren while the robot is inside the garage"): return
		for i in c.five_day.preparation.robot.ROUTE.size():
			if not await robot_drive("night side-yard handoff point "+str(i+1),c.five_day.preparation.robot.ROUTE[i]): return
		if not check(c.spiderbot.console.buttons.alarm.visible,"yard arrival enables the real night alarm"): return
		if not c.public.five_day.world.preparation.get("bot_alarm",false): key(KEY_R); key(KEY_R,false); await step(3)
		if not await wait_story_fact("D4-04","bot"): return
		await step(3)
		var relay=c.panel_body.find_child("WatchRelay",true,false)
		if not check(is_instance_valid(relay) and relay.is_visible_in_tree(),"handoff card is visible from active robot controls"): return
		await capture_endpoint("lure-ready")
		key(KEY_E); key(KEY_E,false); await step(3)
		if not check(c.handbook.page=="monitor" and c.channel=="yard","handoff opens the actual yard camera"): return
		if not check(c.public.five_day.done.has("handoff"),"actual remote phone hands fixed source to deployed sounding robot"): return
		var yard_board=c.switchboard
		if not check(not yard_board.takeover.is_visible_in_tree() and yard_board.receiver.is_visible_in_tree(),"yard monitor waits for actual crossings with the outdoor source live"): return
		# The receiver shows separate wall and robot batteries. Only the robot should still sound.
		var alarm_reading=yard_board.reading
		if not check(alarm_reading.size()==2 and alarm_reading[0]==-1 and alarm_reading[1]>0 and alarm_reading[1]<=100 and c.public.five_day.world.lure.source=="bot","handoff silences the wall speaker and keeps the charged robot live"): return
		if not check(yard_board.receiver.accessibility_name=="机器狗警报 %d%%"%alarm_reading[1],"yard monitor names the active alarm and reports its battery"): return
		await capture_endpoint("lure-robot-handoff")
		var recall=c.five_day.lure.fixed_alarm_switch
		recall.pressed.emit(); recall.pressed.emit()
		if not check(recall.text=="确认引回" and c.public.five_day.world.lure.source=="bot","accidental double click cannot lure everyone back inside"): return
	if not c.public.five_day.done.has("outside"):
		if c.handbook.page!="monitor" or not c.panel.visible:
			if not await phone_monitor(): return
		var slot=c.switchboard.channels.find("yard")
		if slot>=0 and slot<9:
			var rail=c.switchboard
			key(KEY_1+slot); key(KEY_1+slot,false); await step(3)
			if not check(c.switchboard!=rail and c.channel=="yard" and c.camera_feed.texture==c.optical_views.yard.get_texture(),"number key returns to live yard lens"): return
		elif not await monitor_channel("yard"): return
		for actor in c.five_day.intrusion.members():
			if not await wait_actor(actor,"lure_follow",12000): return
		await step(135)
		if not await wait_story_fact("D4-04","outside"): return
		if not check(c.public.five_day.done.has("outside"),"actual optical frustum observes every original threat crossing exit"): return
		await capture_endpoint("lure-yard-outside")
	if not c.public.five_day.done.has("distance"):
		if not await remote_robot(): return
		var start_at=0
		if OS.get_environment("FLOOR_PROTOCOL_NIGHT_ASSIST")=="1":
			if not await use_recorded_turns(): return
			start_at=int(c.public.five_day.world.lure.get("away_index",0))
		for i in range(start_at,c.five_day.lure.AWAY.size()):
			if not await robot_drive("night north lure point "+str(i+1),c.five_day.lure.AWAY[i],i==c.five_day.lure.AWAY.size()-1): return
		for i in 2400:
			if c.public.five_day.done.has("distance") or c.five_day.lure.guard("D4-04","distance",{"id":1}).is_empty(): break
			await step()
		if not await wait_story_fact("D4-04","distance"): return
		if not check(c.public.five_day.done.has("distance"),"actual bot and threats reach minimum lure distance"): return
	if not c.public.five_day.done.has("signal"):
		if not check(c.public.five_day.done.has("distance") and c.public.five_day.world.lure.get("minimum_lure_complete",false),"physical robot loss follows completed minimum lure distance"): return
		var overturned_captured=false; var on_side=false
		for i in 4800:
			if not overturned_captured and c.public.spiderbot.get("destroyed",false):
				overturned_captured=true; await capture_endpoint("lure-robot-overturned")
			if not on_side and overturned_captured and float(c.public.total_time)>=float(c.public.spiderbot.destroyed_at)+1.6:
				on_side=true; await capture_endpoint("lure-robot-final")
			if c.public.spiderbot.get("destroyed",false) and float(c.public.total_time)>=float(c.public.spiderbot.get("signal_lost_at",INF))+1: break
			await step()
		if not check(c.public.spiderbot.get("destroyed",false),"actual pursuing bodies surround and overturn robot"): return
		# Observe the running feed. Reopening here used to demand a pointless
		# recharge and skipped the actual cut from the overturned camera.
		var loss=c.five_day.lure.loss
		if not check(c.spiderbot.viewing() and loss.loss_label.is_visible_in_tree() and c.spiderbot.viewport.render_target_update_mode==SubViewport.UPDATE_DISABLED,"witness sees the real sensor go dark in place"): return
		if not await wait_story_fact("D4-04","signal"): return
		if not check(c.public.five_day.done.has("signal"),"actual no-signal page records physically destroyed device"): return
		await capture_endpoint("lure-robot-no-signal")
		if DisplayServer.get_name()!="headless":
			var screen=c.spiderbot.console
			await step(90)
			if not check(is_instance_valid(screen.echo) and screen.echo.is_visible_in_tree(),"witness receives a different lens without reviving the bot"): return
			if not check(not loss.loss_label.visible and not screen.buttons.trace.visible,"the unlisted channel entirely replaces the failed feed"):return
			await capture_endpoint("lure-unlisted")
			var album=c.handbook.phone.camera_app; album.storage()
			var before=album.photos.size()
			key(KEY_E); key(KEY_E,false); await step(3)
			if not check(album.photos.size()==before+1 and album.photos.front().lens=="未登记镜头","one press keeps the stray frame in this campaign album"): return
			var picture=Image.load_from_file(album.album+"/"+str(album.photos.front().file))
			if not check(picture!=null and picture.get_size()==screen.echo.sensor.size,"saved image is the optical frame without phone chrome"): return
			key(KEY_E); key(KEY_E,false); await step(3)
			if not check(album.photos.size()==before+1 and not c.spiderbot.controls(1),"duplicate press cannot save again or take control of the wreck"): return
			if OS.get_environment("FLOOR_PROTOCOL_WATCH_ECHO_END")=="1":
				await step(450)
				if not check(not is_instance_valid(screen.echo) and loss.loss_label.is_visible_in_tree(),"unlisted lens times out back to the destroyed sensor"): return
				var record=loss.loss_label
				if not check(screen.buttons.trace.is_visible_in_tree() and screen.buttons.stow.caption=="下楼封门" and not screen.buttons.has("save"),"only local replay and the next action are available"):return
				key(KEY_R); key(KEY_R,false); await step(48)
				if not check(record.replaying and record.cursor>0 and record.cursor<1,"R retraces only the saved line"): return
				await capture_endpoint("lure-replay")
				key(KEY_R); key(KEY_R,false); await step(2)
				var frozen=record.cursor
				await step(16)
				if not check(not record.replaying and record.cursor==frozen and c.spiderbot.viewport.render_target_update_mode==SubViewport.UPDATE_DISABLED,"R freezes the chart, the physical sensor stays off"): return
				c.handbook.open("spiderbot",false); await step(120)
				if not check(not is_instance_valid(c.spiderbot.console.echo) and loss.loss_label.is_visible_in_tree(),"late viewer cannot replay the lost channel"): return
			else:
				var lens=screen.echo.sensor
				key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
				if not check(not c.panel.visible and (not is_instance_valid(lens) or lens.render_target_update_mode==SubViewport.UPDATE_DISABLED),"leaving early stops the extra sensor immediately"): return
	if c.panel.visible:
		key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
	# Leave the last physical door, not a shutter-side confirmation, to
	# complete the timed step. Stock and water can wait until it is safe.
	if not c.public.five_day.done.has("close"):
		var seal=c.public.five_day.world.lure
		if not check(seal.get("close_limit",0)==30. and seal.close_remaining>0.,"solo seal clock begins after the shared feed"): return
		if not check("车库卷帘" in c.field_reason.text and "车库内门" in c.field_reason.text and "入户前门" in c.field_reason.text and "花园后门" in c.field_reason.text,"all four entrances named in the field"): return
		var workflow=c.State.FiveDay.Work
		if not check(c.handbook.destination()=="five_frame_"+workflow.next_door(c.public.five_day),"route follows a door still physically open"): return
		await capture_endpoint("lure-seal-entrances")
		for door in ["home_door","garden_door_left","garage_front","hall_door"]:
			if not await close_door(door): return
		if not await wait_story_fact("D4-04","close"): return
	if returning_after_loss and not await home_dispenser_drink(): return
	if not await Survival.bottle(self,"actual clear-house recovery before entrance repairs",45): return
	if not await walk_target("retrieve real repair materials from lower storage","five_lower_stock",point("bath_storage")): return
	await aim(c.targets.five_lower_stock); key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false); await step(3)
	var repairs=0
	for frame in ["repair_shutter","repair_inner"]:
		if not c.public.five_day.done.has(frame): repairs+=1
	for glass in ["back","side"]:
		if c.five_day.lure.recovery.patch_needed(glass): repairs+=1
	for i in maxi(0,repairs-int(preload("res://scripts/campaign/physical_items.gd").owned(c.public,p.peer_id).get("parts",0))):
		if not await reserve_pickup("取出一份维修材料","parts"): return
	if c.panel.visible: key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
	# Enter before sealing the inner door. Walking back through a sealed door
	# to confirm the shutter would reopen it and correctly fail the world guard.
	if not await walk_target("garage side before closure and shutter repair","five_frame_shutter",c.five_day.preparation.boarding.hallway_entry()): return
	await aim(c.targets.hall_door)
	if c.model.flag("hall_door_open"): key(KEY_E); key(KEY_E,false); await step(120)
	if not check(not c.model.flag("hall_door_open"),"normal E seals inner door from actual garage side before repair"): return
	if not await close_door("garage_front"): return
	if not await walk("shutter closure review and repair work point",point("garage_shutter")): return
	if not c.public.five_day.done.has("repair_shutter"):
		await aim(c.targets.garage_front)
		var hint=c.five_day.hint("garage_front")
		if not check("按住 " in hint and "轨夹" in hint and c.rides.hint(p).is_empty(),"look at the shutter to repair without a board hint"): return
	if not c.public.five_day.done.has("repair_shutter") and not await physical("repair_shutter",false): return
	if not await walk_target("house side after shutter repair","five_frame_inner",point("garage_inner")): return
	if not await close_door("hall_door"): return
	if not c.public.five_day.done.has("repair_inner") and not await physical("repair_inner",false): return
	for task in ["patch_back","patch_side","sweep_lower","sweep_0","sweep_1","sweep_2"]:
		if not c.public.five_day.done.has(task) and not await physical(task): return
	if not c.public.five_day.done.has("repair"):
		if not await walk_target("garage side before final repair checklist","five_repair_crate",c.five_day.preparation.boarding.hallway_entry()): return
		await aim(c.targets.hall_door)
		if c.model.flag("hall_door_open"): key(KEY_E); key(KEY_E,false); await step(120)
		if not check(not c.model.flag("hall_door_open"),"normal E closes hall from garage before final checklist"): return
		if not await physical("repair"): return
	if not await walk_target("house side before recovery storage review","five_lower_stock",point("garage_inner")): return
	if not await close_door("hall_door"): return
	if not c.public.five_day.done.has("cache") and not await physical("cache"): return
	if not await seventh_door(): return
	if not await walk("assigned bed after real night recovery",point("bed")): return
	for door in ["bedroom_door",c.five_day.intrusion.DOORS[0]]:
		if not c.model.flag(door+"_open"): continue
		var target=c.targets[door]; var bedside=point("bed"); var inward=bedside-target.global_position; inward.y=0
		var at=target.global_position+inward.normalized()*.85; at.y=bedside.y
		if not await walk("close bedroom from inside after lure "+door,at): return
		await aim(target); key(KEY_E); key(KEY_E,false); await step(120)
	if not await physical("rest"): return
	await step(9*60)
	check(c.public.five_day.event=="D5-01","actual fourth-night lure, destroyed bot, door repairs and sleep reach fifth day")
	if c.public.five_day.event=="D5-01" and wants_after("D5-01"): await fifth_day_blueprint_route()

func broadcast_view_ready() -> bool:
	# ReviewPointer owns the isolated input stream, but the receiver also
	# listens to Window focus. An unfocusable player cannot regain OS focus.
	# Deliver that missing input edge once; only the real presentation pass
	# may resume playback and renew the reader's expiring session.
	var tv=c.five_day.tv
	var lost=tv.focus_lost
	if lost and tv.window==root and root.unfocusable and game.pointer is ReviewPointer and game.pointer.owns_focus() and not c.paused and not c.failure:
		root.focus_entered.emit()
	if tv.suspended: await after_campaign_presentation()
	print("D5_01_QA_FOCUS ",JSON.stringify({"unfocusable":root.unfocusable,"pointer":game.pointer.owns_focus(),
		"lost_before":lost,"lost_after":tv.focus_lost,"suspended":tv.suspended,"signal":tv.last_signal,
		"elapsed":tv.state().get("elapsed",0),"finished":tv.state().get("finished",false),"cinema":tv.cinema.active}))
	return check(not tv.focus_lost and not tv.suspended and not c.paused and not c.failure,"the rendered broadcast receiver has resumed before viewing")

func broadcast_record() -> Dictionary:
	# Observe the host ledger without creating a receipt on the reader's behalf.
	return c.five_day.tv.state().get("receipts",{}).get(c.member_tokens[p.peer_id],{})

func read_broadcast_record(shots: Array) -> bool:
	if not await phone_app("记录与核验"): return false
	if not await actual_button("回拨与资料"): return false
	if not await actual_button("国家应急广播 · 编号与完整规则"): return false
	var tv=c.five_day.tv
	if not check(is_instance_valid(tv.tuner) and tv.tuner.is_visible_in_tree() and tv.tuner.available==shots.size(),
		"the completed programme exposes all recording presets"): return false
	# A partial live viewing opens on the first gap, not necessarily page one.
	if tv.record_page!=0 and not await opening_click(tv.tuner.presets[0],"first broadcast preset"): return false
	for i in shots.size():
		var shot=shots[i]
		var deck=tv.tuner
		if not check(c.modal_key=="five_broadcast_record" and tv.record_page==i and tv.reading and is_instance_valid(deck)
			and deck.segment==i and deck.captions.is_visible_in_tree() and deck.captions.get_parsed_text()==tv.Film.format_text(str(shot.narration),c.public.five_day.codes),
			"actual broadcast record page: "+str(i+1)): return false
		if int(shot.id) not in broadcast_record().get("seen",[]):
			var required=maxf(4.,str(shot.narration).length()/12.)
			var start=c.model.data.total_time
			var heartbeat=tv.pulse
			for tick in ceili(required/DT)+10:
				if int(shot.id) in broadcast_record().get("seen",[]): break
				if c.failure or tv.suspended or c.modal_key!="five_broadcast_record" or tv.record_page!=i: break
				await step()
			var receipt=broadcast_record()
			var seconds=float(receipt.get("reading",{}).get(str(i),0))
			print("D5_01_QA_RECEIPT ",JSON.stringify({"page":i+1,"id":shot.id,"required":required,"reading":seconds,
				"seen":receipt.get("seen",[]),"elapsed":c.model.data.total_time-start,"pulse_before":heartbeat,"pulse_after":tv.pulse,
				"live_reader":tv.live_reader(p.peer_id),"focus_lost":tv.focus_lost,"suspended":tv.suspended,"modal":c.modal_key}))
			if not check(seconds>=required and int(shot.id) in receipt.get("seen",[]),"the host credits the displayed segment before turning: "+str(i+1)): return false
		if i<shots.size()-1:
			if not check(is_instance_valid(tv.record_next) and tv.record_next.accessibility_name=="下一段","actual panel exposes button: 下一段"): return false
			if not await opening_click(tv.record_next,"下一段"): return false
	return true

func fifth_day_blueprint_route():
	if c.public.five_day.event=="D5-01" and not c.public.five_day.done.has("broadcast"):
		if not check(DisplayServer.get_name()!="headless","fifth-day television requires actual rendered programme"): return
		var fresh_programme=float(c.five_day.tv.state().get("elapsed",0))<c.five_day.tv.LEAD+.3
		if not await broadcast_view_ready(): return
		if c.five_day.tv.cinema.active and not check(c.five_day.tv.cinematic_viewer(1),"active actual narrative view has an authoritative viewing session"): return
		var saw_cinema=false; var tv_captured=false; var crowd_captured=false
		var street_cut=OS.get_environment("FLOOR_PROTOCOL_QA_STREET_CUT")=="1"
		var glance=0
		var initial_hydration=float(c.Nutrition.state(c.model.data,1).hydration)
		var initial_health=float(p.health)
		# Let the shared programme and its optional, real cinematic viewpoint
		# finish. Missed sections remain readable via the production receipt UI.
		for i in 13000:
			if c.five_day.tv.state().get("finished",false) and not c.five_day.tv.cinema.active: break
			saw_cinema=saw_cinema or c.five_day.tv.cinematic_viewer(1)
			var elapsed=float(c.five_day.tv.state().get("elapsed",0))
			if street_cut:
				var tv=c.five_day.tv
				var lens=tv.cinema
				var gap=c.five_day.siege
				if glance==0 and elapsed>=18:
					key(KEY_F); key(KEY_F,false); await step(25)
					if not check(lens.at_window and tv.observing_street(1) and lens.finder.inset.visible and lens.finder.inset.texture==tv.viewport.get_texture(),"F keeps the actual live broadcast in the aperture view"): return
					key(KEY_F); key(KEY_F,false); await step(4)
					if not check(not tv.observing_street(1) and not gap.guard(1).is_empty(),"one short look returns to the set without completing observation"): return
					glance=1
				elif glance==1 and elapsed>=39:
					var processing=game.is_processing_input()
					game.set_process_input(true)
					var clicked=await opening_click(lens.finder.window_key,"north window during programme")
					game.set_process_input(processing)
					if not clicked or not check(lens.at_window and gap.visible_count()>=3,"mouse enters real timber port with three or more actual sight lines"): return
					await capture_endpoint("street-before")
					glance=2
				elif glance==2 and elapsed>=44:
					key(KEY_Q); key(KEY_Q,false); await step(5)
					if not check(lens.focused and lens.camera.fov==35 and gap.guard(1).is_empty() and c.public.five_day.event=="D5-01","focus sees crowd but cannot bypass the rest of the programme"): return
					await capture_endpoint("street-focus")
					glance=3
				elif glance==3 and elapsed>=48:
					key(KEY_F); key(KEY_F,false); await step(5)
					if not check(not lens.at_window and not lens.focused and not lens.finder.inset.visible and tv.cinematic_viewer(1),"back to full screen without losing the live session"): return
					glance=4
			if saw_cinema and not tv_captured and elapsed>=80:
				if OS.get_environment("FLOOR_PROTOCOL_QA_CINEMATIC_PRESENTATION")=="1" and not check(not p.arm_motion.overlay.visible,"actual narrative camera hides the first-person equipment overlay"): return
				tv_captured=true; await capture_endpoint("day5-television")
			if saw_cinema and not crowd_captured and elapsed>=c.five_day.tv.LEAD+c.five_day.tv.duration()+3:
				if OS.get_environment("FLOOR_PROTOCOL_QA_CINEMATIC_PRESENTATION")=="1" and not check(c.five_day.tv.cinema.subtitle.text.is_empty() and not c.five_day.tv.cinema.subtitle_backing.visible and not p.arm_motion.overlay.visible,"actual street viewpoint has no equipment or redundant subtitle backing"): return
				crowd_captured=true; await capture_endpoint("day5-street")
			if i%1200==0: print("CONTINUOUS_TV elapsed=",elapsed," health=",p.health," hydration=",c.Nutrition.state(c.model.data,1).hydration," cinema=",c.five_day.tv.cinema.active," viewer=",c.five_day.tv.cinematic_viewer(1)," paused=",c.paused," failure=",c.failure)
			if c.failure or p.downed: break
			await step()
		if not check(c.five_day.tv.state().get("finished",false),"actual emergency television programme finishes at the end of the film"): return
		if saw_cinema and not check(p.health==initial_health and float(c.Nutrition.state(c.model.data,1).hydration)>=initial_hydration-1,"continued actual narrative view protects health and needs through playback"): return
		if street_cut and not check(glance==4 and c.five_day.tv.qualified(1),"all twelve real viewing receipts survive the live cuts"): return
		if fresh_programme:
			if not check(saw_cinema and c.five_day.tv.qualified(1) and p.health==initial_health and float(c.Nutrition.state(c.model.data,1).hydration)>=initial_hydration-1,"restored actual pose anchors the full cinematic, viewing receipts and protected vitals"): return
		# Wait through the entire protected viewpoint before opening pause.
		if c.public.five_day.event=="D5-01" and not await boundary_checkpoint("D5-01"): return
		if not await refuge_drink(): return
		var shots=c.five_day.tv.programme_shots()
		var complete=shots.all(func(shot): return int(shot.id) in broadcast_record().get("seen",[]))
		# A fully watched cinematic already owns its real per-member receipt.
		# Only missing sections require a second timed reading; no receipt or
		# programme clock is written by this QA route.
		if c.public.five_day.event=="D5-01" and not c.public.five_day.done.has("broadcast") and not complete:
			if not await read_broadcast_record(shots): return
		if not check(shots.size()==12 and shots.all(func(shot): return int(shot.id) in broadcast_record().get("seen",[])),
			"the current member has all twelve broadcast receipts"): return
		if not await wait_story_fact("D5-01","broadcast"): return
		if not check(c.public.five_day.event=="D5-02" or c.public.five_day.done.has("broadcast"),"actual per-member broadcast evidence and programme duration accepted"): return
		if c.panel.visible: key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
	if c.public.five_day.event=="D5-01":
		if not await walk("north window timber observation gap",point("living_window")): return
		await aim(c.targets.five_siege_window); key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false); await step(3*60)
		if not check(is_instance_valid(c.five_day.siege.peek) and c.five_day.siege.visible_count()>=3,"actual fixed timber gap sees deployed street crowd"): return
		key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
		if not await wait_story_fact("D5-01","siege"): return
	if not check(c.public.five_day.event=="D5-02","actual programme and outdoor crowd observation naturally lead to blueprint investigation"): return
	if OS.get_environment("FLOOR_PROTOCOL_QA_CINEMATIC_PRESENTATION")=="1":
		await step(3)
		if not check(c.game.get_viewport().get_camera_3d()==p.camera and p.arm_motion.overlay.visible,"normal player camera and held equipment return after the narrative view"): return
	if not await boundary_checkpoint("D5-02"): return
	if OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_STOP")=="D5-02": return
	if not c.public.five_day.done.has("folder"):
		if not await walk_target("original lower tool cabinet",c.five_day.underground.CABINET,point("blue_folder")): return
		await aim(c.targets[c.five_day.underground.CABINET]); key(KEY_E); key(KEY_E,false); await step(120)
		var u=c.five_day.underground
		if not check(not c.panel.visible and u.drawer_ready(),"normal E slides out the real lower drawer with no menu"): return
		await aim(u.archive.get_node("FolderFront"))
		if not check(c.aim()==u.CABINET,"the protruding blue file is itself reachable"): return
		key(KEY_E); key(KEY_E,false); await step(15)
		if not check(c.public.five_day.done.has("folder") and not u.archive.visible and not game.ui_block,"E takes the unique blueprint without stopping play"): return
	if not c.public.five_day.done.has("indicator") and not await physical("indicator"): return
	if not c.public.five_day.done.has("route"):
		if OS.get_environment("FLOOR_PROTOCOL_QA_STREET_CUT")=="1":
			if c.aim()!="five_bypass_indicator":
				if not await walk("return to the indicator",point("bypass_indicator")): return
				await aim(c.targets.five_bypass_indicator)
			key(KEY_R); key(KEY_R,false); await step(7)
			if not check(c.modal_key=="five_archive","R unfolds the retrieved plan at the indicator without the phone"): return
			key(KEY_5); key(KEY_5,false); await step(8)
			await capture_endpoint("hatch-plan")
			key(KEY_1); key(KEY_1,false); await step(8)
			if not check(c.five_day.underground.traced() and c.five_day.underground.read_seconds()<5,"marking hatch then metro confirms the real route before auto-trace"): return
		else:
			if not await phone_app("记录与核验"): return
			if not await actual_button("回拨与资料"): return
			if not await actual_button("旧检修图纸 · 车站和排水道"): return
			await step(5*60+10)
			if not check(c.modal_key=="five_archive" and float(c.five_day.underground.state().route_read.get(c.member_tokens.get(1,""),0))>=5,"actual original blueprint read through independently maintained archive session"): return
		key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
		if not await physical("route"): return
	if not c.public.five_day.done.has("lock"):
		for anchor in c.five_day.underground.lock_anchors:
			if c.public.five_day.event!="D5-02": break
			if c.five_day.underground.lock_anchors.find(anchor) in c.public.five_day.world.underground.locks: continue
			var target=c.targets[anchor]
			var at=target.get_parent().to_global(target.get_meta("approach",target.position))
			if not await walk("separate lid fitting "+anchor,at): return
			await aim(target)
			if not check(c.aim()==anchor,"normal ray selects actual lid fitting: "+anchor): return
			key(KEY_E); key(KEY_E,false); await step(3)
		if not check(c.five_day.underground.state().locks.size()==3,"actual three separate lid fittings inspected"): return
		if c.public.five_day.event=="D5-02" and not await physical("lock"): return
	check(c.public.five_day.event=="D5-03","actual cabinet, indicator, blueprint and three fittings lead to the original bathroom ladder")
	if c.public.five_day.event=="D5-03" and not await boundary_checkpoint("D5-03"): return
	if c.public.five_day.event=="D5-03" and wants_after("D5-03"): await fifth_day_gate_route()

func repair_ladder(down: bool) -> bool:
	var target="five_hatch" if down else c.five_day.underground.repair.ASCENT
	await aim(c.targets[target]); key(KEY_E); key(KEY_E,false); await step(3)
	if not check(c.access.riders.has(p.peer_id),"E mounts the original bathroom ladder"): return false
	var direction="back" if down else "forward"
	Input.action_press(direction)
	for i in 1500:
		if not p.traversing or c.failure: break
		await step()
	Input.action_release(direction); await step(3)
	return check(not p.traversing and not p.lost and (p.position.y<c.ORIGIN.y-8 if down else c.Layout.in_bathroom(c,p.global_position)),"unbroken bathroom ladder round trip")

func fifth_day_gate_route():
	var u=c.five_day.underground
	if not check(not c.targets.has("five_well_control") and not c.five_day.root.has_node("ServiceMaintenanceWell"),"no second entrance or cabin"): return
	var entry=c.map.get_node("Entrances/"+u.SHAFT)
	var foot=c.map.to_global(entry.get_meta("tunnel_position"))
	var joint=Vector3(u.repair.guide.global_position.x,foot.y,foot.z)
	if not c.public.five_day.done.has("rubbing"):
		if p.position.y>c.ORIGIN.y-2:
			if not await walk("bathroom hatch",point("hatch")) or not await repair_ladder(true): return
		if not check(not u.repair.all_up() and not u.repair.guard("return",1).is_empty(),"cannot seal anyone below"): return
		if not c.public.five_day.done.has("breaker") and not await maintenance_guidance(): return
		if absf(p.global_position.z-joint.z)<1. and not await walk_line("branch crossing",joint): return
		if not await walk_line("gate drive",point("gate_breaker")): return
		for task in ["breaker","crank","rubbing"]:
			if not await physical(task,false): return
		if not check(u.state().metro_latched and u.state().metro_power and u.state().gates.metro==0 and c.public.five_day.items.plate_rubbing,"latch and rubbing saved"): return
		await capture_endpoint("gate-locked")
	if p.position.y<c.ORIGIN.y-2:
		if absf(p.global_position.z-joint.z)>1. and not await walk_line("back to junction",joint): return
		if not await walk_line("back to bathroom ladder",foot) or not await repair_ladder(false): return
	if not await physical("return"): return
	check(c.public.five_day.event=="D5-04" and not u.hatch_open(c.public.five_day),"hatch secured, no front-door detour")
	if c.public.five_day.event=="D5-04" and not await boundary_checkpoint("D5-04"): return
	if c.public.five_day.event=="D5-04" and wants_after("D5-04"): await fifth_day_refuge_route()

func tap_hatch():
	var e=c.five_day.hatch_struggle.escape.state()
	if e.get("beat","")!="sweep": return
	var dial=preload("res://scripts/campaign/hatch_dial.gd")
	if float(e.clock)>=float(e.target)*dial.period(e)-.008:
		key(KEY_SPACE); key(KEY_SPACE,false)

func approach_bedside_mat(label: String) -> bool:
	if not await acknowledge_items(): return false
	if not check(not game.ui_block,"can walk: "+label): return false
	var watch=c.five_day.medical_care.rest
	if not check(watch.here(p.peer_id) and c.five_day.Rules.refuge_door_locked(c.public,"bath_door"),"start inside the locked bathroom"): return false
	if not check(is_instance_valid(watch.pad) and watch.pad.visible and is_instance_valid(c.five_day.station_target("bath")),"the blue mat and its target are present"): return false
	var to=point("bath")
	var query=NavigationPathQueryParameters3D.new()
	query.map=c.map.get_node("Navigation").neighborhood_map
	query.start_position=p.position; query.target_position=to; query.path_search_max_polygons=32768
	var path=physical_route_path(label,query)
	if not check(not path.is_empty() and path[-1].distance_to(to)<.65,"navigation: "+label): return false
	# Both ends are inside the room. Follow any bends on foot, then stop at
	# the mat's approach, not the locked door caught by walk's .5 m probe.
	for i in range(1,path.size()-1):
		if not await walk_line(label+" bend "+str(i),path[i]): return false
	if not await walk_line(label,to,false,.10): return false
	if not check(watch.here(p.peer_id) and watch.at_pad(p),"standing on the bathroom side of the blue mat"): return false
	return check(not c.public.flags.get("bath_door_open",false) and c.five_day.Rules.refuge_door_locked(c.public,"bath_door"),"inner door stayed closed and locked")

func aim_watch_mat() -> bool:
	await aim(c.five_day.station_target("bath"))
	var hit=c.aim()
	if not check(hit=="bath","normal ray selects the watch mat before E: "+hit): return false
	return check(c.five_day.hint(hit)=="[ E ] 靠墙歇到天亮","the mat offers the solo night watch")

func fifth_day_refuge_route():
	if c.public.five_day.event=="D5-04":
		if not c.public.five_day.done.has("delay"):
			var early=OS.get_environment("FLOOR_PROTOCOL_EARLY_ALARM")=="1"
			if early and not await refuge_alarm(): return
			for name in c.five_day.refuge.DOORS:
				if not await close_door(c.five_day.refuge.DOORS[name]): return
				var target=c.targets[c.five_day.refuge.targets[name]]
				if not await walk_target("actual inside resettable stop: "+name,c.five_day.refuge.targets[name],target.get_parent().to_global(target.get_meta("approach",target.position))): return
				await aim(target); key(KEY_E); key(KEY_E,false); await step(21)
				if DisplayServer.get_name()!="headless":
					await RenderingServer.frame_post_draw
					var catch_grip=c.five_day.refuge.grip(p)
					if not check(not catch_grip.is_empty() and catch_grip.part==c.five_day.refuge.fittings[name].grip and p.held_arms.is_visible_in_tree() and p.arm_motion.grip_error<.003,"hand tracks moving inside stop: "+name): return
					await capture_endpoint("seat-"+name)
				await step(39)
				if not check(c.five_day.refuge.state().doors[name].uses>0,"normal E physically resets inside stop: "+name): return
			if not early and not await refuge_alarm(): return
			if not await phone_monitor(): return
			var channel=""
			for i in 3000:
				for candidate in ["yard","entry"] if c.channel=="yard" else ["entry","yard"]:
					if c.five_day.refuge.route_clear(candidate) and c.public.cameras.has(candidate) and c.Household.camera_online(c.public,candidate): channel=candidate; break
				if not channel.is_empty(): break
				await step()
			if not check(not channel.is_empty(),"actual alarm establishes at least one currently clear entrance"): return
			if not await monitor_channel(channel): return
			await step(135)
			if not check(channel in c.public.five_day.world.refuge_pressure.viewed,"actual current clear entrance is registered from live optical session"): return
			if DisplayServer.get_name()!="headless":
				await RenderingServer.frame_post_draw
				var receiver=c.five_day.refuge.receiver
				if not check(receiver.mode=="seen" and receiver.fraction==1.,"confirmation follows the authoritative observation"): return
				await capture_endpoint("confirmed")
			key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
			if not await physical("delay",false): return
		if not c.public.five_day.done.has("cache"):
			if not await preparation_stock(): return
			if not await physical("cache",false): return
		var entry=c.five_day.refuge.breach
		if entry.live.is_empty() and not entry.state().has("breach") and not c.public.five_day.done.has("bar") and OS.get_environment("FLOOR_PROTOCOL_SAVE_PARTS")!="1":
			if c.five_day.underground.brace.state().mode=="ready":
				var brace=c.targets[c.five_day.underground.brace.KEY]
				if not await walk("actual optional brace storage",brace.get_parent().to_global(brace.get_meta("approach",brace.position))): return
				await aim(brace); key(KEY_E); key(KEY_E,false); await step(3)
			if not check(c.five_day.underground.brace.state().mode=="carried","normal E takes actual optional reinforcement bar"): return
			if not await physical("bar"): return
			await capture_endpoint("day5-brace-installed")
		if c.public.five_day.event=="D5-04" and not await preload("res://dev/qa_breach_route.gd").play(self): return
		if not check(c.public.five_day.event=="D5-05","actual stops, service alarm, optical route, conserved supplies, brace and bathroom gathering reach false broadcast"): return
		if not await boundary_checkpoint("D5-05"): return
		if not wants_after("D5-05"): return
	if c.public.five_day.event=="D5-05":
		if not await refuge_drink(): return
		if not c.public.five_day.done.has("wire") and not await refuge_device("wire"): return
		if not c.public.five_day.done.has("archive") and not await refuge_device("archive"): return
		if not await refuge_device("radio"): return
		var tuning=preload("res://dev/qa_receiver_tuning.gd")
		match OS.get_environment("FLOOR_PROTOCOL_SIDEBAND"):
			"1":
				if not await tuning.play(self): return
			"wait":
				if not await tuning.standby(self): return
		for i in 8000:
			if c.public.five_day.correction_published: break
			if i%60==0 and not await Survival.bottle(self,"native original radio correction waiting",45): return
			await step()
		if not check(c.public.five_day.correction_published,"shared programme deadline publishes independent radio correction"): return
		if not c.public.five_day.branches.has("broadcast_choice") and not await physical("wait"): return
		if not await refuge_device("correction"): return
		if not check(c.public.five_day.event=="D5-06","actual contradictory devices and independent correction lead to hatch struggle"): return
		if not await boundary_checkpoint("D5-06"): return
		if not wants_after("D5-06"): return
	if c.public.five_day.event=="D5-06":
		for task in ["press","bar","pin"]:
			if not c.public.five_day.done.has(task):
				if not await physical(task): return
				if task=="pin":
					if not textbox_after_action("pin"): return
					await capture_endpoint("hatch-pin")
		if not c.public.five_day.done.has("release"):
			for i in 520:
				if c.public.five_day.done.has("release") or c.failure: break
				tap_hatch()
				await step()
			if not check(c.public.five_day.done.has("release") and c.public.five_day.injury.token==c.member_tokens[1],"three timed taps preserve the actual pin operator's injury"): return
		if not await physical("latch"): return
		await capture_endpoint("hatch-latched")
		if not check(c.public.five_day.event=="D5-07","actual pressure, carried bar, final pin, bite escape and latch reach medical care"): return
		if not await boundary_checkpoint("D5-07"): return
		if not wants_after("D5-07"): return
	if c.public.five_day.event=="D5-07":
		var incoming=c.five_day.medical_care
		# Use the actual extra ration, if it exists, to keep a real bottle for
		# bedside care. Otherwise severe depletion takes the normal drink path.
		if float(c.Nutrition.state(c.model.data,p.peer_id).hydration)<8 and not incoming.state().get("water_reserved",false):
			if int(c.model.data.supplies.get("food",0))>0:
				if not await preparation_meal("food"): return
			elif c.five_day.preparation.reserve.total(c.model.data,"water")>0:
				if int(c.model.data.supplies.get("water",0))<=0:
					if not await walk_target("original bottle for critical dehydration","five_lower_stock",point("medical_surface")): return
					await aim(c.targets.five_lower_stock); key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false); await step(3)
					if not await reserve_pickup("取出一份饮水","water"): return
				if not await drink_water(65): return
		if not await prepare_medical_supplies(): return
		var conserve=OS.get_environment("FLOOR_PROTOCOL_QA_SIT")=="1"
		for task in ["surface","light","kit","dress","record","power_camera" if conserve else "power_light"]:
			if task.begins_with("power_") and c.public.five_day.branches.has("power_priority"): continue
			if not c.public.five_day.done.has(task):
				if not await physical(task): return
				if task=="dress":
					if not textbox_after_action("dress"): return
					await capture_endpoint("medical-dressed")
		if not c.public.five_day.done.has("comfort"):
			var care=c.five_day.medical_care; var patient_id=care.injured_id()
			var before=float(c.Nutrition.state(c.model.data,patient_id).hydration)
			var bottles=care.supplies.water_count(c.model.data)
			if bottles>0 and not conserve:
				# Both bedside placements and restored held items are real. Nobody
				# drinks without reclaiming and equipping the original bottle.
				if care.supplies.state().water.mode!="held":
					var water_key=care.supplies.pickup_target("five_care_water")
					if not await walk_target("original bedside water",water_key,point("medical_surface")): return
					await aim(c.targets[water_key])
					if not check(c.aim()==water_key and "拿起饮水" in c.five_day.hint(water_key),"the bench or reserve offers the same bottle"): return
					key(KEY_E); key(KEY_E,false); await step(3)
				if not check(care.supplies.state().water.holder==c.member_tokens[p.peer_id] and care.supplies.water_count(c.model.data)==bottles,"normal E restores original bottle custody without spending it twice"): return
				if not await take_out_owned("care_water"): return
				for i in 60:
					if not p.inventory.busy(p): break
					await step()
				before=float(c.Nutrition.state(c.model.data,patient_id).hydration)
				if not await physical("comfort"): return
				if not check(p.inventory.equipped!="care_water" and care.state().water_spent and care.supplies.water_count(c.model.data)==bottles-1 and float(c.Nutrition.state(c.model.data,patient_id).hydration)>=minf(100,before+45)-1,"actual bedside drinking consumes one conserved bottle and restores the injured player's hydration"): return
			else:
				if not await walk_target("bedside care without spending water","five_patient",point("injured_player")): return
				await aim(c.targets.five_patient)
				if not check(c.aim()=="five_patient","normal ray selects original injured patient for posture care"): return
				key(KEY_R); key(KEY_R,false); await step(4)
				if not check(c.panel.visible and c.modal_key=="five_patient","normal R opens actual injury tag"): return
				await capture_endpoint("medical-tag")
				key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
				if not check(not care.state().comfort and care.position_work.is_empty(),"inspecting and closing a tag never starts care"): return
				if not care.rest.at_pad(p):
					key(KEY_E); key(KEY_E,false); await step(3)
					if not check(care.position_work.is_empty() and not care.rest.holding(),"no invisible seat on top of the stock case"): return
				if not await approach_bedside_mat("blue quilt by the inner door"): return
				await aim(c.five_day.station_target("bath"))
				if not check(care.rest.at_pad(p) and c.aim() in ["bath","five_patient"] and "靠墙坐稳" in c.five_day.hint(c.aim()),"the mat itself accepts E without carrying water"): return
				var floor_y=p.global_position.y
				key(KEY_E); key(KEY_E,false); await step(34)
				if not check(care.rest.holding() and p.camera.position.y>1.05 and p.camera.position.y<1.61 and not care.state().comfort,"eyes descend with the hips before posture credit starts"): return
				await capture_endpoint("medical-sitting-down")
				await step(26)
				if not check(not care.position_work.is_empty() and care.position_rig_ready(),"one contextual key starts the original injured avatar's real seated posture"): return
				var placement=care.rest.pad.to_local(care.rest.poses[p.peer_id].motion.hip)
				if not check(absf(placement.x)<.02 and absf(placement.z-care.rest.Mat.SEAT)<.02 and placement.y>.25 and placement.y<.34 and not c.five_day.wound_visuals.patient_arm.visible,"body settles on the real quilt, without the standing arm"): return
				await capture_endpoint("medical-posture-care")
				key(KEY_SPACE,true,true); await step(3); key(KEY_SPACE,false,true)
				if not check(care.position_work.is_empty() and not care.state().comfort and p.velocity.y==0. and p.jump_buffer==0. and p.grounded,"Space during settling cancels without jumping or granting credit"): return
				# Deliver a second tap on the very tick the seat relinquishes
				# the capsule. A fixed delay would instead exercise a normal jump.
				var last_tap=false
				for rise_frame in 43:
					if not care.rest.holding(): break
					var left=float(care.rest.poses[p.peer_id].phase)
					if left<=DT*care.rest.SIT/care.rest.STAND:
						last_tap=true
						key(KEY_SPACE,true,true)
						await step()
						key(KEY_SPACE,false,true)
						break
					await step()
				await step(3)
				if not check(last_tap and not care.rest.holding() and p.equipment.rest_motion==null and p.grounded and p.jump_buffer==0. and p.velocity.y<=0. and absf(p.global_position.y-floor_y)<.08,"another Space at the standing handoff cannot leak into a ground jump"): return
				await aim(c.five_day.station_target("bath"))
				key(KEY_E); key(KEY_E,false); await step(60)
				if not await wait_story_fact("D5-07","comfort"): return
				if not check(care.state().comfort and care.state().get("comfort_method","")=="position" and not care.state().water_spent and c.five_day.preparation.reserve.total(c.model.data,"water")==bottles and float(c.Nutrition.state(c.model.data,patient_id).hydration)<=before+.01 and c.public.five_day.injury.token==c.member_tokens.get(patient_id,"!"),"actual posture care comforts the same injured identity without creating or consuming water"): return
				if not check(c.aim()=="bath" and c.five_day.hint(c.aim())=="[ E ] 靠墙歇到天亮","settling hands directly to the night action, not to the door or stock case"): return
		var watch=c.five_day.medical_care.rest
		var on_quilt=p.equipment.rest_motion if watch.holding() else null
		if not on_quilt:
			if not await approach_bedside_mat("bathroom consent to rest after real medical care"): return
			if not await aim_watch_mat(): return
		key(KEY_E); key(KEY_E,false); await step(65)
		if on_quilt and not check(watch.holding() and p.equipment.rest_motion==on_quilt and p.camera.global_basis.is_equal_approx(watch.poses[p.peer_id].lens.basis),"E lifts the gaze to the door on the very same seat"): return
		if not check(watch.state().active and watch.sleeping() and is_equal_approx(p.camera.position.y,1.04),"E starts a seated solo watch"): return
		await capture_endpoint("watch-start")
		var saved_yaw=p.yaw; var saved_pitch=p.pitch
		p.apply_mouse_look(Vector2(275.,190.))
		key(KEY_F,true,true); await step(16)
		var threshold=watch.threshold
		var watching=watch.display.peeking and watch.display.closed<.05 and threshold.visible and threshold.glass.playing
		var original_aim=p.yaw==saved_yaw and p.pitch==saved_pitch
		if watching: await capture_endpoint("watch-crack")
		key(KEY_F,false,true); await step(22)
		if not check(watching and original_aim and not watch.display.peeking and watch.display.closed>.5,"holding F opens the lids onto the real door without changing standing aim; release closes them"): return
		if not check(not c.panel.visible and watch.sleeping() and c.five_day.media.drip.playing and not c.ui.visible and not c.five_day.wound_visuals.patient_arm.visible,"the pipe remains audible without a wound, receipt or wall panel over the view"): return
		key(KEY_SPACE,true,true); await step(3); key(KEY_SPACE,false,true)
		if not check(c.five_day.medical_care.state().comfort and not watch.state().active and not watch.sleeping() and watch.holding() and p.grounded and p.velocity.y==0. and p.jump_buffer==0. and not watch.state().get("line_waiting",false),"Space ends the shift and starts a grounded rise, not a jump or missed call"): return
		await step(17)
		if not check(watch.holding() and p.camera.position.y>1.05 and p.camera.position.y<1.62,"rise passes through a real middle frame"): return
		await capture_endpoint("watch-rise")
		await step(26)
		if not check(not watch.holding() and not watch.state().active and not watch.sleeping() and p.camera.position.y>1.4 and p.velocity.y<=0. and p.jump_buffer==0.,"Space withdraws only local consent and restores standing eye height"): return
		# A slow GL frame can batch several physics steps before any HUD
		# presentation. Check the actual first rendered frame after release.
		print("WATCH_RELEASE pre-draw hud=",c.ui.visible," shaft=",threshold.visible," glass=",threshold.glass.playing)
		await process_frame
		if DisplayServer.get_name()!="headless": await RenderingServer.frame_post_draw
		var seated_skin=c.five_day.wound_visuals.lap
		if not check(c.ui.visible and not threshold.visible and not threshold.glass.playing and (not is_instance_valid(seated_skin) or not seated_skin.visible),"first rendered standing view removes the seated skin, restores HUD and stops the light and steps"): return
		if "rest" in OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_CHECKPOINTS").split(",",false):
			var saved_rest=await save_checkpoint("rest")
			if not check(saved_rest,"requested checkpoint after rising from watch"): return
		if not await aim_watch_mat(): return
		key(KEY_E); key(KEY_E,false); await step(240)
		if not check(watch.sleeping() and watch.overlay.visible and not c.crosshair.visible and not c.objective_hud.visible and c.prompt.text.is_empty(),"rest projection replaces the task and interaction prompts"): return
		var grip=c.door_pivot("bath_door").get_node("ReturnSpring")
		if not check(threshold.spring==grip and grip.material_overlay==threshold.reflection and grip.held>0. and absf(grip.held-threshold.pressure(threshold.last))<.0004,"the real inside spindle dips against its stop on the shared watch beat"): return
		await capture_endpoint("watch-midnight")
		key(KEY_F,true,true); await step(15)
		await capture_endpoint("watch-shadow")
		await step(118)
		if not check(is_zero_approx(grip.held),"the spindle springs back before the water starts again"): return
		await capture_endpoint("watch-empty")
		key(KEY_F,false,true); await step(167)
		if not check(c.ui.visible and not watch.overlay.visible and not threshold.visible and not c.five_day.media.drip.playing and grip.material_overlay==null and not is_instance_valid(threshold.spring),"dawn extinguishes the threshold, eyelids and bedside sound and restores the HUD"): return
		if not check(c.public.five_day.event=="E-01" and c.public.five_day.injury.treated,"actual medical supplies, stable dressing, record, comfort and consent rotation reach dawn"): return
		if not await boundary_checkpoint("E-01"): return
		if wants_after("E-01"): await dawn_evacuation_route()

func dawn_evacuation_route():
	var evacuation=c.five_day.evacuation
	if c.public.five_day.event=="E-01":
		if not c.public.five_day.done.has("radio"):
			if not await morning_radio_guidance(): return
			if not await physical("radio"): return
		if not c.public.five_day.done.has("observe"):
			if not check(evacuation.lane.next_step().get("phone","")=="gate_monitor" and c.handbook.destination().is_empty(),"the radio leads to a phone app, not a hatch waypoint"): return
			key(KEY_TAB); key(KEY_TAB,false); await step(3)
			if not await ready_phone(): return
			if not check(c.modal_key=="handbook" and c.handbook.page=="gate_monitor" and evacuation.observation.views.size()==2,"Tab opens both live gate cameras at the radio"): return
			await step(48)
			var channels=evacuation.observation.channels
			for gate in ["municipal","metro"]:
				var lens=channels[gate].lens
				var leaf=c.five_day.underground.gates[gate]
				var goal=evacuation.observation.rigs[gate].goal
				if not check(absf(goal.z-leaf.position.z)<.01 and lens.is_position_in_frustum(evacuation.props.to_global(goal)),"the real aperture is in the live "+gate+" view"): return
			key(KEY_2); key(KEY_2,false); await step(12)
			if not check(channels.metro.zoomed and not channels.municipal.zoomed and channels.metro.lens.fov<channels.municipal.lens.fov,"2 zooms the live metro feed without changing the municipal camera"): return
			await capture_endpoint("gate-feeds")
			if not await opening_click(channels.metro,"restore gate optic"): return
			await step(12)
			if not check(not channels.metro.zoomed and channels.metro.lens.fov==channels.municipal.lens.fov,"a direct click returns to the original wide view"): return
			await step(318)
			if not check(c.public.five_day.world.underground.gates.municipal<.01 and c.public.five_day.world.underground.gates.metro<.01,"actual municipal gate closes while metro gate remains independently latched"): return
			if not check(c.public.five_day.done.has("observe"),"live phone session certifies current clearance"): return
			if not check(evacuation.observation.status.text.contains("通路净空"),"the phone confirms the real three-second inspection"): return
			key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(21)
			if not check(not c.panel.visible and evacuation.observation.views.is_empty() and evacuation.observation.sessions.is_empty(),"Esc stops both phone feeds and retires the viewing session"): return
		if not await home_dispenser_drink(): return
		if not await Survival.carry_departure_bottle(self): return
		var cargo=evacuation.route.state().cargo
		if cargo.mode=="ground" and float(cargo.position[1])> -8:
			if not await walk("original stored bathroom tool case",point("five_evac_cargo")): return
			var kit=c.targets.five_evac_cargo
			var face=evacuation.route.case.get_node("Tooling07/CaseBadge07")
			var bow=evacuation.route.case.get_node("OriginalCaseMetalHandle")
			if not check(face.is_visible_in_tree() and kit.global_position.distance_to(bow.global_position)<.001 and c.Reach.nearest_surface(kit,face.global_position).distance_to(face.global_position)<.001,"aim is on the metal bow and the same pickup volume covers the 07 badge"): return
			await aim(c.targets.five_evac_cargo)
			if c.aim()!="five_evac_cargo":
				await inspect_station("five_evac_cargo")
				check(false,"normal ray selects original stored case before departure"); return
			key(KEY_E); key(KEY_E,false); await step(3)
			if not check(evacuation.route.carrying(c.public,1) and p.inventory.equipped=="evac_toolbox" and not c.panel.visible,"normal E takes the original case directly in hand before departure"): return
			if not await take_out_evac_case(): return
			await capture_endpoint("dawn-toolbox-held")
			var trip=evacuation.route
			var original=trip.hand_rigs[p.peer_id]
			var side=original.case_side
			var sleeve=original.view_rigs[side].cuffs
			var palm=original.snapshot.hands[side].point
			var bar=trip.case.get_node("OriginalCaseMetalHandle")
			var pivot=trip.case_grip.global_position
			var gap=palm.distance_to(pivot)
			var cuff_ok=sleeve.size()==2 and sleeve[0].is_visible_in_tree() and sleeve[1].is_visible_in_tree()
			var cuff_gap=sleeve[0].global_position.distance_to(original.view_targets[side].origin) if cuff_ok else INF
			print("CHEST contact_mm=",1000*gap," bar=",bar.global_position.distance_to(pivot)," cuff_mm=",1000*cuff_gap," eye=",bar.is_visible_in_tree())
			if not check(cuff_ok and cuff_gap<.003 and trip.case.has_node("Tooling07/Drawbolts") and bar.is_visible_in_tree() and absf(bar.global_position.distance_to(pivot)-.009)<.0006 and gap<.002,"the stencilled case stays on the same original hand with a 9 mm grip and fitted cuff"): return
			if not check(not c.five_day.underground.tools_line.body.visible and not c.public.five_day.world.reserve.gear.has("well_tools"),"dawn custody exposes only one original tool case"): return
		# "open" records gate clearance, not the descent. A save on the
		# ladder restores its starting landing, so mount again from upstairs.
		var gate_pending=not c.public.five_day.done.has("open")
		if gate_pending or (not c.public.five_day.done.has("steps") and c.Layout.in_bathroom(c,p.global_position)):
			if not check(c.targets.five_evac_cargo.collision_layer==0 and evacuation.route.carrying(c.public,1),"own carried case leaves the real hatch ray available"): return
			if gate_pending:
				if not await physical("open"): return
				await step(185)
			elif not await take_out_evac_case(): return
			if not check(c.public.five_day.world.underground.gates.metro>.99 and c.public.five_day.world.underground.gates.municipal<.01,"controlled metro opening preserves municipal isolation"): return
			var hatch=c.five_day.hatch_struggle
			var lid=c.five_day.underground.cover
			if not check(hatch.rod.position.is_equal_approx(c.targets.five_final_bar.position) and hatch.rod_rack.is_visible_in_tree(),"red bar returned to its socket"): return
			var shoe=hatch.fittings.pads[0].shoe
			if not check(lid.is_ancestor_of(shoe) and shoe.is_visible_in_tree(),"original pedal is mounted on the wooden hatch"): return
			# At world x ~2988 m, inverting two world poses loses more than
			# the local pose epsilon. Compose the real mount chain instead.
			var shoe_pose=hatch.bar_mesh.relative_transform(shoe,lid)
			await aim(c.targets.five_hatch); key(KEY_E); key(KEY_E,false); await step(3)
			if not check(c.access.riders.has(1) and c.access.riders[1].key==c.five_day.underground.DESCENT and c.access.riders[1].cover==lid,"normal E engages actual original bathroom ladder"): return
			for frame in 60:
				if absf(lid.rotation.z)>.25: break
				await step()
			if not check(absf(lid.rotation.z)>.25,"original ladder opens its wooden hatch"): return
			var expected: Transform3D=lid.global_transform*shoe_pose
			var gap_mm=1000.*shoe.global_position.distance_to(expected.origin)
			var fixed=lid.is_ancestor_of(shoe) and hatch.bar_mesh.relative_transform(shoe,lid).is_equal_approx(shoe_pose)
			print("EVAC_HATCH angle=",lid.rotation.z," pedal_gap_mm=",gap_mm," fixed=",fixed)
			if not check(fixed and shoe.is_visible_in_tree() and shoe.global_basis.is_equal_approx(expected.basis) and gap_mm<1.,"pedal rides the opening original leaf"): return
			Input.action_press("back")
			for i in 1500:
				if not c.access.riders.has(1) or c.failure: break
				await step()
			Input.action_release("back"); await step(3)
			if not check(not p.traversing and not p.lost and not p.restrained() and p.position.y-c.ORIGIN.y< -9,"normal S reaches the playable maintenance floor without a second ladder"): return
			if not check(evacuation.route.carrying(c.public,1),"actual carried case follows original ladder without dropping or duplication"): return
		if not c.public.five_day.done.has("steps"):
			for at in [Vector3(-2.15,-10.07639,-27.93884),Vector3(-2.15,-9.305532,-30.5),point("underground_window")-c.ORIGIN]:
				if not await walk_line("original dry branch and raised bank",c.ORIGIN+at): return
			await step(195)
			if not check(c.Reach.accessible(p,c.targets.five_evac_steps),"signed gate stop lets the runner inspect the closed grille"): return
			if not await physical("steps",false): return
		if not c.public.five_day.done.has("bridge"):
			for at in [c.ORIGIN+Vector3(-2.15,-9.305532,-55.5),c.ORIGIN+evacuation.route.start]:
				if not await walk_line("original bank to shallow bridge head",at): return
			await aim(c.targets.five_evac_cargo)
			if evacuation.route.state().cargo.mode=="ground":
				key(KEY_E); key(KEY_E,false); await step(3)
			if not check(evacuation.route.carrying(c.public,1),"same original tool case remains held at bridge head"): return
			if not await take_out_evac_case(): return
			if not await walk_line("close to original left rail before supported crossing",c.ORIGIN+evacuation.route.start+Vector3(0,0,.25),false,.05): return
			key(KEY_CTRL,true,true); Input.action_press("crouch"); await step(30)
			if not check(p.crouching,"normal crouch lowers original injured rig beside the rail"): return
			await aim(c.targets.five_evac_support)
			if not check(c.aim()=="five_evac_support","normal ray selects real rail-support interaction beside injured carrier"): return
			key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false); await step(3)
			if not check(evacuation.route.state().support==c.member_tokens[1],"normal 左键 starts the original rail-contact acquisition"): return
			if OS.get_environment("FLOOR_PROTOCOL_RAIL_FREELOOK")=="1":
				key(KEY_CTRL,false,true); Input.action_release("crouch")
				await step(18)
				if not check(p.crouching and evacuation.route.solo_rail(p),"the acquired grip keeps the body low after releasing Ctrl"): return
				key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(12)
				if not check(evacuation.route.state().support=="" and not p.crouching,"Esc releases the grip and restores normal posture"): return
				key(KEY_CTRL,true,true); Input.action_press("crouch"); await step(28)
				await aim(c.targets.five_evac_support)
				key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false); await step(6)
				key(KEY_CTRL,false,true); Input.action_release("crouch")
			else:
				p.yaw=PI*.5; p.pitch=0
			for i in 120:
				if evacuation.route.supported() or evacuation.route.state().support!=c.member_tokens[1]: break
				await step()
			if not check(evacuation.route.supported(),"normal 左键 chooses solo injured player's supported crossing"): return
			# Preserve contact while walking; inspect the crossing's state at
			# native frames before adding a GPU readback at this sensitive grip.
			# Walk fully onto the far landing before releasing the case. The
			# general lane tolerance is .18 m; route history certifies at .15 m.
			if OS.get_environment("FLOOR_PROTOCOL_RAIL_FREELOOK")=="1":
				var here=p.position; await step(14)
				if not check(here.distance_to(p.position)<.05,"no input means no automatic travel"): return
				p.pitch=-.45; p.yaw=PI*.5+.32
				Input.action_press("forward"); await step(66); Input.action_release("forward")
				await step(12)
				var at=p.position
				if not check(at.x<here.x-.88 and absf(at.z-here.z)<.09 and evacuation.route.supported(),"W follows the real rail despite an oblique view"): return
				await capture_endpoint("held-rail")
				Input.action_press("back"); await step(24); Input.action_release("back")
				await step(5)
				if not check(p.position.x>at.x+.22 and evacuation.route.supported(),"S backs up while retaining contact"): return
			if not await walk_line("stop on centre planks",c.ORIGIN+evacuation.bridge+Vector3(0,0,.25),false,.08): return
			await step(72)
			if not check(evacuation.route.state().steady.has(c.member_tokens[1]) and evacuation.route.supported(),"white centre lamp requires a stop on the original rail"): return
			if not await walk_line("actual injured crossing with tool case",c.ORIGIN+evacuation.route.end+Vector3(-.3,0,.25),false,.05): return
			key(KEY_CTRL,false,true); Input.action_release("crouch"); await step(3)
			if not check(evacuation.route.state().cargo.crossed,"actual held tool case crosses onto far landing before release"): return
			for i in 600:
				if c.public.five_day.event=="E-02": break
				await step()
			if not check(c.public.five_day.event=="E-02" and evacuation.route.state().cargo.crossed and evacuation.route.state().cargo.mode in ["held","ground"],"actual crossing keeps same unpacked tool case and advances without confirmation"): return
		if not check(c.public.five_day.event=="E-02","actual three underground events lead to verified station arrival"): return
		if not await boundary_checkpoint("E-02"): return
		if not wants_after("E-02"): return
	if c.public.five_day.event=="E-02":
		if not c.public.five_day.done.has("board"):
			if not await Survival.bottle(self,"actual station approach with original carried water",45,false): return
			if float(c.Nutrition.state(c.model.data,1).hunger)<25 and int(c.model.data.supplies.get("pizza",0))>0:
				if not await preparation_meal("pizza"): return
		if not c.public.five_day.done.has("batch"):
			for at in [Vector3(-30,-9.305532,-55.5),Vector3(-30,-9.305532,-74),Vector3(-28.6,-9.305532,-74),Vector3(-16.6,-5.88637,-74),Vector3(-8,-5.88637,-74),Vector3(-2,-5.88637,-73.58),Vector3(2,-5.88637,-73.58),Vector3(11,-10.07639,-74.08),Vector3(16,-10.07639,-74.82),point("station_receiver")-c.ORIGIN]:
				if not await walk_line("original station walkway and public stair",c.ORIGIN+at): return
		for task in ["batch","route","answer","terminal","medical","train"]:
			var pending=not c.public.five_day.done.has(task)
			if task=="answer" and pending and not await train_checkpoint("before-call"): return
			if task=="train" and not c.public.five_day.done.has(task) and not await train_guidance(): return
			if not c.public.five_day.done.has(task) and not await physical(task): return
			if pending and task in ["train","medical"]: await capture_endpoint("station-"+task)
			if pending and task=="medical" and not c.public.five_day.done.has("train"):
				if not check(not evacuation.state().observed_train and not evacuation.state().boarded,"medical handoff alone never selects a service"): return
		if not c.public.five_day.done.has("board"):
			if not await reclaim_evacuation_case(): return
			if not evacuation.aboard(p):
				if not await walk_target("real train doorway before boarding","five_evac_train",point("train_door")): return
				if not c.public.five_day.done.has("train"):
					var timetable=preload("res://dev/qa_night_trip.gd")
					if not check(await timetable.pass_impostors(c,Callable(),step,saved_junction),"enough dwell after collecting the case"): return
				var lamp_box=evacuation.signs.five_evac_inside
				const Prints=preload("res://scripts/campaign/station_signs.gd")
				var lens=lamp_box.get_node("Boarding")
				var ink=lens.get_active_material(0)
				if not check(lamp_box.get_parent()==evacuation.train_frame and lens.is_visible_in_tree() and ink.billboard_mode==BaseMaterial3D.BILLBOARD_DISABLED and not ink.no_depth_test,"toolbox pictogram travels with the car, never billboarded"): return
				if not check(lens.get_meta("station_print")==Prints.TOOLBOX and ink.emission_texture==Prints.FITTINGS,"carry-on instruction lights only inside the open carriage"): return
				await aim(lamp_box)
				await capture_endpoint("boarding-signal")
				if not await walk_line("actual original carriage entry",c.ORIGIN+Vector3(evacuation.entry.x,evacuation.entry.y,evacuation.interior.get_center().z)): return
			if not check(evacuation.aboard(p),"native movement places injured passenger within actual carriage"): return
			for i in 1080:
				if c.public.five_day.world.evacuation.boarded: break
				await step()
			if not check(c.public.five_day.world.evacuation.boarded,"actual carriage occupancy closes the doors without confirmation"): return
			if not textbox_after_action("board"): return
			var boarding=c.public.five_day.world.evacuation
			if not check(boarding.walkers.size()==boarding.manifest.size() and boarding.walkers.values().all(func(row): return row.rise==1. and not row.down),"doors close with every passenger on foot"): return
			await capture_endpoint("train-boarded")
		if c.public.five_day.world.evacuation.get("card_return",{}).has("visit"):
			if not check(await preload("res://dev/qa_night_trip.gd").visit_doctor(c,step,capture_endpoint),"walk to the berth Dr Lin faces and press E to sit"): return
			if not await train_ride_assertions(): return
		var cabin_inspect=OS.get_environment("FLOOR_PROTOCOL_QA_CARRIAGE")=="1"
		var cabin_phases=[2.5,12.,33.]
		var card_captured=false
		var trip=preload("res://dev/qa_night_trip.gd").new()
		var passenger=evacuation.journey.identity(p.peer_id)
		var patient=c.public.five_day.injury.token
		var supplies=c.model.data.supplies.duplicate()
		for item in c.model.data.five_day.world.get("reserve",{}).get("goods",{}):
			supplies[item]=c.five_day.preparation.reserve.total(c.model.data,item)
		var stop_requested="E-02-stop" in OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_CHECKPOINTS").split(",",false)
		# This budget covers the ride and playable sidings, not either film.
		for i in 6600:
			if c.public.stage=="intake" or c.failure or not c.public.five_day.world.evacuation.junction.film.is_empty(): break
			if stop_requested and trip.unlatched and p.rail_phase=="stop":
				trip.release()
				if not await train_checkpoint("E-02-stop"): return
				stop_requested=false
			var choices=trip.stops.size()
			var refocus=p.rail_phase=="stop" and game.pointer is ReviewPointer and not game.pointer.engaged and not game.pointer.blocked()
			trip.advance(c)
			if trip.stops.size()!=choices:
				# The first mouse press can belong to window focus. Deliver
				# the refusal through key() rather than waiting for auto-close.
				var stop=trip.stops.back()
				var exit_here=trip.Line.stop(evacuation.journey.current(),stop)==trip.Line.SAFE
				if refocus and not exit_here and p.rail_phase=="stop":
					key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false)
				if not check(p.rail_phase==("gate" if exit_here else "leaving"),"passenger input selects the signed route at stop "+str(stop)): return
			await step()
			if cabin_inspect and c.public.stage=="home" and not cabin_phases.is_empty() and float(c.public.five_day.world.evacuation.ride_seconds)>=cabin_phases[0]:
				var mark=cabin_phases.pop_front()
				if mark==12.: p.apply_mouse_look(Vector2(175,0)); await step(3)
				await capture_endpoint("carriage-"+str(int(mark)))
				if mark==12.: p.apply_mouse_look(Vector2(-175,0))
			if c.public.stage=="home" and not card_captured and float(c.public.five_day.world.evacuation.ride_seconds)>=6:
				card_captured=true
				if not await train_ride_assertions(true): return
				await capture_endpoint("train-card-returned")
		trip.release()
		# The gate film starts only after the last passenger walks through.
		# Keep ticking the real projector until its own receipt commits intake.
		var gate=c.public.five_day.world.evacuation.junction.film
		if c.public.stage=="home" and not gate.is_empty() and not c.failure:
			var deadline=Time.get_ticks_msec()+ceili(2.*trip.Line.MOVIE*1000.)
			while c.public.stage=="home" and not c.failure and Time.get_ticks_msec()<deadline:
				await step()
		var ride=c.public.five_day.world.evacuation
		var film=ride.junction.film
		print("E02_GATE stage=",c.public.stage," ride=",ride.ride_seconds," phase=",p.rail_phase," choices=",trip.stops,
			" gate_s=",film.get("t",0.)," local_s=",evacuation.journey.frame," receipts=",film.get("seen",{}).size())
		var ride_title="actual ride, rescue, ticket and reception film lead to SAFE-07 with treated identity and supplies" if saved_junction.get("people",{}).is_empty() else "remaining stops match the saved ticket and rescue state through reception"
		if not check(c.public.stage=="intake" and trip.completed_ride(ride,passenger,saved_junction),ride_title): return
		if not check(ride.manifest.has(patient) and ride.card_return.returned and ride.card_return.token==patient and c.public.five_day.injury.token==patient and c.public.five_day.injury.treated,"the registered patient arrives treated with the original card"): return
		if not check(c.public.flags.get("custody_receipt",false) and c.model.data.custody==supplies and ride.route.cargo.mode=="packed","reception takes the original case, supplies and unspent reserve"): return
		if not await finish_train_screening(): return
		if not await boundary_checkpoint("intake"): return
		if wants_after("intake"): await safe_intake_route()

func finish_train_screening() -> bool:
	var loader=game.campaign_loading
	var reel={"last":0.,"skipped":false}
	var observe=func():
		var film=loader.arrival_film
		if is_instance_valid(film):
			reel.skipped=film.skipped
			if film.has_picture(): reel.last=maxf(reel.last,film.position_s)
	process_frame.connect(observe)
	var released=await wait_actual_loading()
	process_frame.disconnect(observe)
	print("E02_INTAKE reel=",reel," busy=",loader.busy," blocked=",game.ui_block," rail=",p.rail_phase," mask=",p.collision_mask," camera=",p.camera.current)
	if not released: return false
	if DisplayServer.get_name()!="headless":
		if not check(not reel.skipped and reel.last>preload("res://scripts/campaign/safe07_film.gd").LENGTH-.8,"the reception film plays through the final shot"): return false
	return check(c.safe07.enabled() and game.local_player==p and p.camera.current and not game.spectator.active and p.rail_phase=="" and not p.traversing and p.collision_mask==9 and not is_instance_valid(loader.arrival_film) and not game.ui_block,"the original passenger regains the walking camera and controls before saving")

func medical_guidance_fallback() -> bool:
	var care=c.five_day.medical_care
	var before=care.state().duplicate(true)
	var progress=float(c.model.data.five_day.holds.get("dress",{}).get("progress",0))
	var token=str(c.public.five_day.injury.token)
	var used=c.public.five_day.injury.get("used",[]).duplicate()
	var kit=c.five_day.preparation.reserve.state().gear.get("medical_kit",false)
	if not check(before.guidance=="nurse" and before.opened and not before.consumed and progress>0 and not c.public.five_day.done.has("dress"),"actual nurse-guided dressing pauses before its one-time consumption"): return false
	if not await walk("clean medical surface for interrupted nurse call",point("medical_surface")): return false
	await aim(c.targets.five_medical_surface)
	if not check(c.aim()=="five_medical_surface","normal ray selects real care surface for backup guidance"): return false
	key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false); await step(3)
	if not check(c.panel.visible and c.modal_key=="five_medical_surface","normal 左键 opens actual treatment guidance panel"): return false
	if not await actual_button("通话中断，改用已带回的图示卡"): return false
	print("GUIDANCE progress before=",progress," after=",c.model.data.five_day.holds.get("dress",{}).get("progress",0)," guidance=",care.state().guidance)
	if not check(care.state().guidance=="card" and care.state().opened==before.opened and care.state().consumed==before.consumed and c.five_day.preparation.reserve.state().gear.get("medical_kit",false)==kit and c.public.five_day.injury.token==token and c.public.five_day.injury.get("used",[])==used and absf(float(c.model.data.five_day.holds.get("dress",{}).get("progress",0))-progress)<.001,"actual guidance button preserves same patient, partial dressing, opened kit and unspent supplies"): return false
	await capture_endpoint("medical-guidance-card")
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
	return check(not game.ui_block,"closing actual card consultation restores ordinary care control")

func packed_evacuation_document(item: String) -> bool:
	var route=c.five_day.evacuation.route
	if not route.carrying(c.public,p.peer_id): return true
	var settled=false
	for frame in 240:
		var hands=route.hand_rigs.get(p.peer_id)
		if is_instance_valid(hands) and not hands.pose_role.contains("carry") and is_instance_valid(hands.arm_root) and not hands.arm_root.is_visible_in_tree() and not route.case.is_visible_in_tree() and p.inventory.equipped==item and p.held_item.shows(item): settled=true; break
		await step()
	if not check(settled and route.carrying(c.public,p.peer_id),"actual original document keeps normal first-person pose while the same conserved toolbox stays packed: "+item): return false
	await capture_endpoint("station-held-"+item)
	return true

func take_out_evac_case() -> bool:
	var route=c.five_day.evacuation.route
	if not await take_out_owned("evac_toolbox"): return false
	for i in 240:
		if not route.carrying(c.public,p.peer_id): break
		if not route.case_contact.is_empty() and int(route.case_contact.get("peer",0))==p.peer_id and Time.get_ticks_msec()-int(route.case_contact.get("ticks",0))<250 and route.case.is_visible_in_tree():
			return check(true,"original toolbox has actual current rendered hand contact before walking")
		await step()
	print("EVAC_CASE_TAKE_DIAGNOSTIC cargo=",route.state().cargo," gear=",p.inventory.equipped," contact=",route.case_contact," acquire=",route.cargo_acquire)
	return check(false,"original toolbox acquires actual hand contact after deliberate take-out")
func reclaim_evacuation_case() -> bool:
	var evacuation=c.five_day.evacuation
	if evacuation.route.carrying(c.public,1): return await take_out_evac_case()
	var cargo=evacuation.route.state().cargo
	if not check(cargo.mode=="ground","original toolbox remains at its actual drop for retrieval before departure"): return false
	if evacuation.aboard(p):
		if not await walk_line("leave original open carriage to retrieve same toolbox",c.ORIGIN+evacuation.entry): return false
		if not await walk_line("walk back across original boarding threshold",c.ORIGIN+evacuation.entry+Vector3(0,0,1.1)): return false
		if not await walk_line("original public platform before toolbox retrieval",c.ORIGIN+Vector3(evacuation.entry.x,-10.05139,-74)): return false
	var at=c.ORIGIN+Vector3(cargo.position[0],cargo.position[1],cargo.position[2])
	if not c.Reach.accessible(p,c.targets.five_evac_cargo,2):
		if not await walk_line("original platform to actual dropped toolbox",Vector3(at.x,c.ORIGIN.y-10.05139,c.ORIGIN.z-74)): return false
		if not await walk_line("beside conserved toolbox for normal E retrieval",at+Vector3(0,0,-.75)): return false
	await aim(c.targets.five_evac_cargo)
	if not check(c.aim()=="five_evac_cargo","normal ray selects same dropped toolbox after phone verification"): return false
	key(KEY_E); key(KEY_E,false); await step(3)
	if not check(evacuation.route.carrying(c.public,1),"normal E restores original toolbox custody before boarding"): return false
	return await take_out_evac_case()

# SAFE-07 evidence comes from ordinary input and actual rendered scene state.
func safe07_read_profile(token: String) -> Dictionary:
	return c.model.data.get("safe07",{}).get("profiles",{}).get(token,{})

func wait_actual_loading() -> bool:
	var started=Time.get_ticks_msec()
	while game.campaign_loading.busy and Time.get_ticks_msec()-started<180000:
		await process_frame
	return check(not game.campaign_loading.busy,"original loading screen finishes before controller/UI route continues")

func safe07_walk_anchor(label: String,at: Vector3) -> bool:
	var navigation=c.handbook.navigation
	if navigation.map_id!=c.map.get_instance_id(): navigation.build(c)
	navigation.plan(c,c.map.to_local(p.global_position),at)
	if not check(not navigation.route.is_empty(),"original SAFE-07 route exists: "+label): return false
	for stop in navigation.route.duplicate():
		if not await walk_line("original SAFE-07 hall route: "+label,c.map.to_global(stop)): return false
	return await walk_line("original SAFE-07 approach: "+label,c.map.to_global(at))

func safe07_chart_matches(record: Dictionary,shown: Dictionary) -> bool:
	return not record.is_empty() and shown.get("record",false)

func safe07_observe(tag: String,phase: String,id: int,token: String) -> Dictionary:
	# Sample scene and pixels at the same real rendered frame. Encoding continues
	# on the existing isolated Image worker while native game ticks remain enabled.
	var wait_start={"wall_msec":Time.get_ticks_msec(),"model_time":float(c.model.data.total_time),"physics_frame":Engine.get_physics_frames(),"process_frame":Engine.get_process_frames(),"task":c.safe07.work.get(id,{}).duplicate(true)}
	await process_frame
	# Windows can defer offscreen window presentation while ordinary game ticks
	# continue. Request this real capture frame explicitly, rather than waiting
	# through the complete timed action for the next incidental presentation.
	if DisplayServer.get_name()!="headless": RenderingServer.force_draw(false)
	var safe=c.safe07; var view=c.life_view; var task=safe.work.get(id,{})
	var scene=c.public.get("sleep_scene",{}).duplicate(true)
	var dish=safe.bowls.get(id); var visible_servings=0
	for serving in safe.serving_bowls:
		if is_instance_valid(serving) and serving.is_visible_in_tree(): visible_servings+=1
	var at={"tag":tag,"phase":phase,"model_time":float(c.model.data.total_time),"physics_frame":Engine.get_physics_frames(),"process_frame":Engine.get_process_frames(),"wall_msec":Time.get_ticks_msec(),"stage":str(c.public.stage),"id":id,"token":token,"profile":safe07_read_profile(token).duplicate(true),"task":task.duplicate(true),"public_activity":c.public.get("safe07",{}).get("activities",{}).get(str(id),{}).duplicate(true),"nutrition":c.model.data.get("nutrition",{}).get(str(id),{}).duplicate(true),"health":p.health,"player_position":str(c.map.to_local(p.global_position)),"actual_aim":c.aim(),"bowl_instance":dish.get_instance_id() if is_instance_valid(dish) else 0,"bowl_visible":is_instance_valid(dish) and dish.is_visible_in_tree(),"bowl_position":str(c.map.to_local(dish.global_position)) if is_instance_valid(dish) else "","serving_bowls_visible":visible_servings,"sleep_scene":scene,"sleeping":view.sleeping,"ui_block":game.ui_block,"sleep_camera_current":is_instance_valid(view.sleep_camera) and view.sleep_camera.current,"sleep_fade_alpha":view.sleep_fade.color.a if is_instance_valid(view.sleep_fade) else -1.0,"avatar_locomotion":str(p.avatar.locomotion),"failure":c.failure}
	at["dialogue_ui"]={"current":c.dialogue_audio.current.duplicate(true),"textbox_visible":c.actions.textbox.is_visible_in_tree(),"textbox_identity":str(c.actions.textbox.identity),"textbox_text":c.actions.textbox.source_text,"notice_visible":c.notice.is_visible_in_tree(),"notice_text":c.notice.text}
	at["render_wait_start"]=wait_start
	at["capture_frame_requested"]=DisplayServer.get_name()!="headless"
	at["sleep_age"]=float(c.model.data.total_time)-float(scene.get("started",0)) if not scene.is_empty() else -1.0
	var bowl_local=c.map.to_local(dish.global_position) if is_instance_valid(dish) else Vector3.INF
	at["bowl_local_xyz"]=[bowl_local.x,bowl_local.y,bowl_local.z] if is_instance_valid(dish) else []
	at["doors"]={}
	for door in safe.DOORS:
		var pivot=c.door_pivot(door)
		at.doors[door]={"open":c.model.flag(door+"_open"),"angle":pivot.rotation.y if is_instance_valid(pivot) else INF}
	at["staff"]={}
	for index in safe.actors:
		var actor=safe.actors[index]
		if not is_instance_valid(actor): continue
		var toward=p.global_position-actor.global_position; toward.y=0
		at.staff[str(index)]={"position":str(c.map.to_local(actor.global_position)),"visible":actor.is_visible_in_tree(),"action":actor.action,"animation":actor.animation.current_animation if is_instance_valid(actor.animation) else "","facing_receiver":actor.global_basis.z.normalized().dot(toward.normalized())}
	var valid=false
	if phase in ["register","medical","take","eat"]:
		var station={"register":"register","medical":"medical","take":"meal","eat":"safe_meal_table"}[phase]
		var completion={"register":"register","medical":"medical","take":"meal_taken","eat":"meal"}[phase]
		valid=at.stage=="intake" and task.get("token","")==token and task.get("action","")==phase and task.get("station","")==station and float(task.get("elapsed",-1))>=0 and float(task.get("elapsed",INF))<float(safe.DURATIONS[phase]) and not at.profile.get(completion,false) and at.public_activity.get("action","")==phase
		var staff=at.staff.get("0" if phase=="register" else "1" if phase=="medical" else "2",{})
		if phase!="eat":
			valid=valid and staff.get("visible",false) and float(staff.get("facing_receiver",-1))>.8 and staff.get("action","")==("inspect" if phase=="medical" else "offer")
		var service: Dictionary=safe.counters.report.duplicate(true)
		at["counter_service"]=service
		if phase=="medical":
			var patient_record=safe.CounterService.record_for(c.public,token)
			var shown=service.get("medical",{})
			var hand_distances=shown.get("wrist_error",{})
			valid=valid and safe07_chart_matches(patient_record,shown) and hand_distances.size()==2 and hand_distances.values().all(func(distance):return distance<.12)
		if phase=="take":
			var shown=service.get("take",{})
			safe07_serving_id=int(shown.get("bowl",0))
			valid=valid and safe07_serving_id>0 and shown.get("position","")!=shown.get("slot","")
		if phase=="eat":
			valid=valid and not service.has("take") and at.bowl_instance==safe07_serving_id and staff.get("action","")!="offer"
	elif phase=="sleep":
		valid=at.stage=="safe_night" and at.sleeping and at.ui_block and at.sleep_camera_current and scene.get("nightmare",true)==false and scene.get("safe07_points",{}).has(str(id)) and at.sleep_age>=1.4 and at.sleep_age<float(scene.get("duration",0)) and at.sleep_fade_alpha>=0 and at.sleep_fade_alpha<.95 and at.avatar_locomotion=="sleep" and not c.failure
	elif phase=="meal_bowl": valid=at.stage=="intake" and at.bowl_visible and at.profile.get("meal_taken",false) and not at.profile.get("meal",true)
	elif phase=="closed_door": valid=at.stage==safe07_evidence.arrival_stage and not at.sleeping and safe.inside_room(p,int(at.profile.get("bed",-1))) and safe.door_closed(safe.room_for(int(at.profile.get("bed",-1))))
	at["observation_valid"]=valid
	check(valid,"actual SAFE-07 rendered observation: "+tag)
	var result_path=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_RESULT")
	var pixels=null
	if DisplayServer.get_name()!="headless" and not result_path.is_empty(): pixels=root.get_texture().get_image()
	var prefix=result_path.get_basename()+"-"+tag
	at["screenshot"]=prefix+"-detail.webp" if pixels!=null and not pixels.is_empty() else ""
	if not result_path.is_empty(): FileAccess.open(prefix+"-state.json",FileAccess.WRITE).store_string(JSON.stringify(at,"\t"))
	print("CONTINUOUS_SAFE07_OBSERVATION ",at)
	if pixels!=null and not pixels.is_empty():
		var encoding=WorkerThreadPool.add_task(func():
			pixels.save_webp(prefix+"-detail.webp",true,.85)
			var ratio=512.0/mini(pixels.get_width(),pixels.get_height())
			if ratio<1: pixels.resize(roundi(pixels.get_width()*ratio),roundi(pixels.get_height()*ratio),Image.INTERPOLATE_LANCZOS)
			pixels.save_webp(prefix+".webp",true,.8))
		while not WorkerThreadPool.is_task_completed(encoding): await process_frame
		WorkerThreadPool.wait_for_task_completion(encoding)
	return at

func safe07_bed_targets(assigned: int,lights: Array) -> bool:
	# The P sheet gives each mattress and its footboard one Area3D. The
	# old aisle / separate furniture pair no longer exists. Cast from the
	# walking stop to both surfaces, including the seven unlit beds.
	var safe=c.safe07
	if safe.BED_KEYS.size()!=8 or lights.size()!=8: return false
	for slot in 8:
		var station=safe.BED_KEYS[slot]
		var target=c.targets.get(station)
		if not target is Area3D or target.get_meta("slot",-1)!=slot or target.get_meta("campaign_target","")!=station: return false
		if safe.station_hint(station).begins_with("[ E ]")!=(slot==assigned): return false
		var mattress=c.map.marker("pillow_"+str(slot)).origin
		if mattress.distance_to(safe.BED_POINTS[slot])>.01: return false
		var eye=c.map.to_global(Vector3(mattress.x,0,mattress.z+1.63)+c.Reach.EYE_OFFSET)
		for surface in [c.map.to_global(mattress),lights[slot].global_position]:
			var ray=PhysicsRayQueryParameters3D.create(eye,eye+eye.direction_to(surface)*c.Reach.RANGE,13)
			ray.exclude=[p.get_rid()]; ray.collide_with_areas=true
			var hit=p.get_world_3d().direct_space_state.intersect_ray(ray)
			if hit.get("collider")!=target:
				print("SAFE07_BED_RAY slot=",slot," surface=",surface," expected=",station," hit=",hit.get("collider"))
				return false
	return true

func safe_intake_route():
	var safe=c.safe07; var id=game.multiplayer.get_unique_id(); var token=str(c.member_tokens.get(id,""))
	if not check(game.local_player==p and p.peer_id==id and c.map_kind=="intake" and c.public.stage=="intake" and token.length()==64,"actual local arrival owns stable SAFE-07 profile"): return
	if not check(not safe.fittings.spare.is_visible_in_tree() and safe.fittings.breakfast.text.contains("12"),"one chipped cup at dinner"): return
	var arrival_injury=c.model.data.get("five_day",{}).get("injury",{}).duplicate(true)
	safe07_evidence={"schema":1,"arrival_stage":str(c.public.stage),"id":id,"token":token,"arrival_injury":arrival_injury,"arrival_health":p.health,"arrival_nutrition":c.model.data.get("nutrition",{}).get(str(id),{}).duplicate(true),"actions":[]}
	if not check(not safe07_read_profile(token).is_empty(),"original SAFE-07 live assignment creates this identity's personal profile"): return
	var bowl_id=0; var nutrition_before_eat={}; var servings_before=0
	for serving in safe.serving_bowls:
		if is_instance_valid(serving) and serving.is_visible_in_tree(): servings_before+=1
	var stops=preload("res://scripts/campaign/safe07_route.gd").APPROACH
	for job in [
			{"action":"register","station":"register","field":"register","at":stops.register,"anchor":stops.register},
			{"action":"medical","station":"medical","field":"medical","at":stops.medical,"anchor":stops.medical},
			{"action":"take","station":"meal","field":"meal_taken","at":stops.meal,"anchor":Vector3(17.978,0,-16.65)},
			{"action":"eat","station":"safe_meal_table","field":"meal","at":stops.safe_meal_table,"anchor":stops.safe_meal_table}]:
		if safe07_read_profile(token).get(job.field,false): continue
		# Reach the meal table through the original central doorway and its
		# unobstructed front approach in the actual authored navigation graph.
		if not await safe07_walk_anchor(str(job.station),job.anchor): return
		if not await walk_line("actual SAFE-07 station: "+str(job.station),c.map.to_global(job.at)): return
		await aim(c.targets[job.station])
		if not check(c.aim()==job.station and c.Reach.accessible(p,c.targets[job.station],2.0),"normal ray and real reach select SAFE-07 station: "+str(job.station)): return
		if job.action=="eat": nutrition_before_eat=c.model.data.get("nutrition",{}).get(str(id),{}).duplicate(true)
		var before_health=float(p.health); var started=float(c.model.data.total_time)
		var dialogue_before=int(c.public.get("dialogue_serial",0))
		if job.action=="register" and safe.Roll.pending(c.public):
			key(KEY_E); key(KEY_E,false); await step()
			var ledger=c.panel_body.get_node_or_null("OperatorRoll")
			if not check(ledger and c.panel.visible and c.modal_key==safe.Roll.KEY,"the brake opens the reception desk instead of bypassing the two entries"): return
			key(KEY_2); key(KEY_2,false); await step(20)
			if not check(ledger.reverse and safe.Roll.pending(c.public) and not safe.work.has(id),"the operator keeps her job; turning the badge does not admit a second copy"): return
			key(KEY_1); key(KEY_1,false)
			for frame in 100:
				if not c.panel.visible: break
				await step()
			if not check(c.public.evidence.has("line_verified") and not c.panel.visible and not safe.work.has(id),"crossing out the duplicate is not a signature"): return
		started=float(c.model.data.total_time)
		if job.action=="register":
			key(KEY_E,true,true)
		else:
			key(KEY_E); key(KEY_E,false)
		await step()
		if not check(safe.work.has(id) and safe.work[id].token==token and safe.work[id].action==job.action,"normal E starts real timed SAFE-07 work: "+str(job.action)): return
		started-=safe.work[id].elapsed
		await step(maxi(1,ceili(float(safe.DURATIONS[job.action])*60*.35)))
		var observed=await safe07_observe("safe07-"+str(job.action)+"-processing",job.action,id,token)
		if not observed.observation_valid: return
		if job.action in ["register","medical","take"]:
			var speech={}
			for line in c.public.get("dialogue_log",[]):
				if int(line.get("id",0))>dialogue_before and int(line.get("actor",0))==id and str(line.get("station",""))==str(job.station): speech=line
			var audio=c.dialogue_audio
			var correct=not speech.is_empty() and audio.seen>=int(speech.id) and str(c.actions.textbox.identity)==str(speech.id) and c.actions.textbox.source_text==str(speech.text)
			var settled=not c.actions.textbox.is_visible_in_tree() and audio.current.is_empty() or str(audio.current.get("station",""))==str(job.station)
			if not check(correct and settled,"actual intake caption presents current counter then either remains current or finishes normally: "+str(job.station)): return
			if not check(c.notice.text!=str(speech.get("speaker",""))+"："+str(speech.get("text","")),"actual intake speech has one caption instead of a duplicate HUD notice: "+str(job.station)): return
		if job.action=="eat":
			var xyz=observed.bowl_local_xyz
			var local_bowl=Vector3(xyz[0],xyz[1],xyz[2]) if xyz.size()==3 else Vector3.INF
			if not check(observed.bowl_instance==bowl_id and observed.bowl_visible and local_bowl.distance_to(c.map.marker("setting").origin+Vector3.UP*.041)<.035,"same actual serving bowl rests on the assigned mat while eating"): return
		for frame in 600:
			if safe07_read_profile(token).get(job.field,false): break
			if job.action=="register" and frame%6==0: held_poll(KEY_E)
			await step()
		if job.action=="register": key(KEY_E,false,true)
		var row=safe07_read_profile(token)
		var completed=row.get(job.field,false) and not safe.work.has(id)
		if not check(completed and c.member_tokens.get(id,"")==token and float(c.model.data.total_time)-started>=float(safe.DURATIONS[job.action])-2*DT,"real SAFE-07 timed work completes for same token: "+str(job.action)): return
		safe07_evidence.actions.append({"action":job.action,"station":job.station,"token":token,"duration":safe.DURATIONS[job.action],"started_model":started,"completion_observed_model":float(c.model.data.total_time),"completed":completed,"observation":observed})
		if job.action=="medical":
			var expected=arrival_injury if str(arrival_injury.get("token",""))==token else {}
			var injury=row.get("injury",{})
			if not check(injury.get("arrival_record",{})==expected and absf(float(injury.get("before",-1))-before_health)<.05 and absf(float(injury.get("after",-1))-p.max_health())<.05 and absf(p.health-p.max_health())<.05,"Chen's actual exam retains original injury identity and restores recorded patient's health"): return
			safe07_evidence["medical_record"]=injury.duplicate(true)
		elif job.action=="take":
			await step(18) # Allow the original hand to lift the serving.
			var observed_bowl=await safe07_observe("safe07-held-meal-bowl","meal_bowl",id,token)
			if not observed_bowl.observation_valid: return
			bowl_id=int(observed_bowl.bowl_instance)
			if not check(bowl_id>0 and int(observed_bowl.serving_bowls_visible)==servings_before-1,"one original serving is replaced by the actual held hot-meal bowl"): return
			safe07_evidence["held_bowl"]=observed_bowl
		elif job.action=="eat":
			await step(2)
			var nutrition=c.model.data.get("nutrition",{}).get(str(id),{})
			var benefit=not nutrition_before_eat.is_empty() and absf(float(nutrition.get("hunger",-1))-minf(100,float(nutrition_before_eat.hunger)+55))<.05 and absf(float(nutrition.get("hydration",-1))-minf(100,float(nutrition_before_eat.hydration)+45))<.05
			if not check(benefit and not safe.bowls.has(id) and row.meal_taken and row.meal,"actual table meal grants capped +55 hunger/+45 hydration and removes the consumed bowl"): return
			safe07_evidence["meal"]={"before":nutrition_before_eat,"after":nutrition.duplicate(true),"benefit_observed":benefit,"bowl_removed":not safe.bowls.has(id),"bowl_instance":bowl_id}
	await safe07_bed_route(id,token)

func safe07_bed_route(id: int,token: String):
	var safe=c.safe07
	var profile=safe07_read_profile(token); var bed=int(profile.get("bed",-1))
	if not check(bed>=0 and bed<safe.BED_KEYS.size() and profile.register and profile.medical and profile.meal,"same personal identity completes care and owns an actual assigned bed"): return
	var door=safe.room_for(bed); var doorway_x=c.map.to_local(c.targets[door].global_position).x
	# A checkpoint at the mattress can have a closed door between us and
	# the hall. Use the inside latch first, then repeat the normal crossing.
	var from_room=safe.inside_room(p,bed)
	if not await safe07_walk_anchor("assigned-room doorway approach",Vector3(doorway_x,0,-10.72 if from_room else -7.5)): return
	var pivot=c.door_pivot(door)
	if not check(is_instance_valid(pivot),"assigned SAFE-07 room has its original door leaf"): return
	if not c.model.flag(door+"_open"):
		await aim(c.targets[door])
		if not check(c.aim()==door,"normal ray selects assigned door from saved bedside route" if from_room else "normal ray selects assigned door from original hall"): return
		key(KEY_E); key(KEY_E,false)
	for frame in 240:
		if c.model.flag(door+"_open") and absf(pivot.rotation.y)>1.0: break
		await step()
	if not check(c.model.flag(door+"_open") and absf(pivot.rotation.y)>1.0,"original assigned SAFE-07 door is physically open before crossing"): return
	if from_room and not await walk_line("leave restored bedroom for the hall",c.map.to_global(Vector3(doorway_x,0,-7.5))): return
	if not await walk_line("ordinary walk through assigned SAFE-07 doorway",c.map.to_global(Vector3(doorway_x,0,-10.58))): return
	if not check(safe.inside_room(p,bed),"actual controller is inside its assigned SAFE-07 sleeping room"): return
	await aim(c.targets[door])
	if not check(c.aim()==door,"normal ray selects assigned door from inside the room"): return
	key(KEY_E); key(KEY_E,false)
	for frame in 240:
		if safe.door_closed(door): break
		await step()
	if not check(safe.door_closed(door),"normal E closes original assigned room door and real leaf reaches latch"): return
	var door_observation=await safe07_observe("safe07-assigned-door-closed","closed_door",id,token)
	if not door_observation.observation_valid: return
	safe07_evidence["door"]=door_observation
	var bed_key=str(safe.BED_KEYS[bed]); var target=c.targets[bed_key]
	var bedside=c.map.to_local(target.global_position); bedside.y=0.
	if not await safe07_walk_anchor("lane to assigned bed",bedside+Vector3.BACK*1.63): return
	await aim(target)
	if not check(c.aim()==bed_key and safe.inside_room(p,bed) and safe.door_closed(door) and c.Reach.accessible(p,target,1.75),"normal ray reaches personal SAFE-07 bed behind the actually closed door"): return
	var lights=safe.fittings.ward.bedside
	if not check(lights.filter(func(l):return l.is_visible_in_tree())==[lights[bed]],"only the assigned bed is lit"): return
	if not check(safe07_bed_targets(bed,lights),"all eight mattresses map back to their own original aisle targets"): return
	await aim(lights[bed])
	if not check(c.aim()==bed_key,"aiming at the lit bed rather than the floor can start rest"): return
	await capture_endpoint("safe07-own-bed")
	key(KEY_E); key(KEY_E,false)
	for frame in 90:
		if c.public.stage=="safe_night" and c.life_view.sleeping: break
		await step()
	if not check(c.public.stage=="safe_night" and c.life_view.sleeping,"normal E at assigned bed begins real shared safe sleep"): return
	var scene=c.public.get("sleep_scene",{}).duplicate(true)
	var point=c.map.to_global(safe.BED_POINTS[bed]); var points=scene.get("safe07_points",{}).get(str(id),[])
	if not check(scene.get("nightmare",true)==false and absf(float(scene.get("duration",0))-7.2)<.001 and points.size()==3 and Vector3(points[0],points[1],points[2]).distance_to(point)<.01,"real safe_night scene uses original assigned bed point and full 7.2-second safe sleep"): return
	# Native physics continues through the shot. Never pause for a night copy.
	for frame in 300:
		if float(c.model.data.total_time)-float(scene.started)>=2.0: break
		await step()
	var sleep_observation=await safe07_observe("safe07-safe-night","sleep",id,token)
	if not sleep_observation.observation_valid: return
	safe07_evidence["safe_night"]=sleep_observation
	for frame in 90:
		if float(c.model.data.total_time)-float(scene.started)>=2.55: break
		await step()
	if DisplayServer.get_name()!="headless": await RenderingServer.frame_post_draw
	var lens=c.map.to_local(c.life_view.sleep_camera.global_position)-safe.BED_POINTS[bed]
	print("REST_FRAME lens=",lens," position=",p.avatar.global_position-point," axis=",p.avatar.global_basis.y," top_level=",p.avatar.top_level)
	if not check(absf(lens.x)<.035 and lens.z<-.73 and lens.y>.13 and -c.life_view.sleep_camera.global_basis.z.z>.3,"sleeping view stays above this pillow and looks along the mattress"): return
	if not check(p.avatar.top_level and p.avatar.global_basis.y.dot(Vector3.FORWARD)>.96 and (p.avatar.global_position-point).distance_to(Vector3.BACK*.88)<.035,"resting rig lies lengthwise rather than into the aisle"): return
	var selected=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_CHECKPOINTS").split(",",false)
	if ("safe_night" in selected or "all" in selected) and not copy_safe_night("safe_night"): return
	if OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_STOP")=="safe_night": return
	for frame in 600:
		if c.public.stage=="morning" and not c.life_view.sleeping: break
		await step()
	var wake_age=float(c.model.data.total_time)-float(scene.started)
	if not check(c.public.stage=="morning" and not c.life_view.sleeping and wake_age>=7.2 and not c.failure and not c.paused and not game.ui_block and p.camera.current,"full original 7.2-second sleep naturally wakes to morning and restores the actual player's camera/control"): return
	var wake_position=p.global_position
	await step(15)
	var wake_record=c.public.dialogue_log.back()
	if not check(c.public.evidence.has("morning_knock") and wake_record.get("station","")=="safe_wake" and c.actions.textbox.is_visible_in_tree() and str(c.actions.textbox.identity)==str(wake_record.id),"everyone hears the claim at the bedroom door after the sleep fade"): return
	var toward=c.targets[c.safe07.room_for(int(c.safe07.live_row(id).bed))].global_position-p.global_position
	if not check((-p.camera.global_basis.z).dot(toward.normalized())>.84,"natural waking faces the speaker's door, not the bed wall"): return
	await capture_endpoint("safe07-wake")
	if not await walk_line("actual morning movement after safe sleep",wake_position+Vector3(0,0,.6),false,.08): return
	var moved=p.global_position.distance_to(wake_position)>.2
	if not check(moved and c.public.stage=="morning" and game.local_player==p and c.member_tokens.get(id,"")==token and not game.ui_block,"ordinary movement responds after SAFE-07 natural wake for same original player"): return
	safe07_evidence["morning"]={"stage":str(c.public.stage),"model_time":float(c.model.data.total_time),"wake_age":wake_age,"sleep_duration":float(scene.duration),"sleeping":c.life_view.sleeping,"ui_block":game.ui_block,"camera_current":p.camera.current,"same_token":c.member_tokens.get(id,"")==token,"actual_movement_restored":moved,"failure":c.failure}
	if not await boundary_checkpoint("morning"): return
	# Top-level run() now reaches morning and keeps its ordinary pause-menu save
	# and endpoint screenshot. Do not invoke save_checkpoint() while sleeping.

func check_watch_tape() -> bool:
	var receiver=c.safe07.fittings.intercom
	var tape=receiver.tape
	if not check(is_instance_valid(tape) and tape.own_world_3d and tape.get_world_3d()!=p.get_world_3d(),"counterfeit image is isolated from the physical room"): return false
	if not check(tape.double.appearance==p.avatar.appearance and not tape.double.is_in_group("dialogue_actors") and tape.left==c.public.evidence.has("morning_bowl"),"local double wears my outfit and carries only the committed serving or ticket"): return false
	for i in 450:
		if not tape.rolling: break
		await step()
	if not check(tape.frame==tape.LAST and not tape.rolling,"tape reaches the close-up and freezes without filing a report"): return false
	await step(6)
	await capture_endpoint("safe07-freeze")
	key(KEY_LEFT); key(KEY_LEFT,false)
	if not check(tape.frame==tape.LAST-1 and not tape.rolling,"left arrow moves one frame"): return false
	key(KEY_RIGHT); key(KEY_RIGHT,false)
	if not check(tape.frame==tape.LAST,"right arrow returns to stopped frame"): return false
	var lens=c.actions.camera
	var click=InputEventMouseButton.new(); click.button_index=MOUSE_BUTTON_LEFT; click.pressed=true
	click.position=lens.unproject_position(receiver.glass.global_position); game._input(click)
	if not check(tape.frame in [23,24] and receiver.dragging,"click on the physical glass seeks to the right frame"): return false
	var motion=InputEventMouseMotion.new()
	motion.position=lens.unproject_position(receiver.glass.to_global(Vector3(-.39,0,0))); game._input(motion)
	click.pressed=false; click.position=motion.position; game._input(click)
	if not check(tape.frame<8 and not receiver.dragging and c.actions.talking=="alarm","dragging the on-screen tape neither answers nor sticks"): return false
	await step(5); await capture_endpoint("safe07-rewind")
	key(KEY_R); key(KEY_R,false)
	if not check(tape.rolling and tape.frame==0,"R resumes from the first frame"): return false
	await hold_skip()
	if not check(not tape.rolling and tape.frame==tape.LAST and c.actions.talking=="alarm" and not c.public.evidence.has("morning_return"),"hold stops on the close-up without filing a report"): return false
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(5)
	if not check(not is_instance_valid(tape) and c.public.stage=="morning" and not c.public.evidence.has("morning_return") and not game.ui_block and p.camera.current,"leaving the tape releases the camera, world, and pointer without reporting"): return false
	key(KEY_E); key(KEY_E,false); await step(6)
	return check(c.actions.talking=="alarm" and is_instance_valid(receiver.tape),"new call after leaving can file the report")

func morning_conversation(station: String,choice: String) -> bool:
	await aim(c.targets[station])
	if not check(c.aim()==station,"standing interaction target="+station+" observed="+c.aim()): return false
	key(KEY_E); key(KEY_E,false); await step(6)
	if not check(c.actions.talking==station,"E starts "+station): return false
	var rows=c.actions.textbox.choices.rows
	var index=-1
	for i in rows.size():
		if str(rows[i].id)==JSON.stringify([station,"morning",choice]): index=i
	if not check(index>=0,"morning response available: "+choice): return false
	key(KEY_SPACE); key(KEY_SPACE,false); await step(4)
	await capture_endpoint("safe07-"+station)
	if station=="alarm" and not await check_watch_tape(): return false
	if station=="meal" and not check(c.safe07.fittings.ward.ticket.is_visible_in_tree() and c.safe07.fittings.ward.original_number.text.contains(str(c.public.code)),"matching registration number and ticket appear before the decision"): return false
	for i in rows.size():
		if c.actions.textbox.choices.selected==index: break
		key(KEY_DOWN); key(KEY_DOWN,false)
	key(KEY_ENTER); key(KEY_ENTER,false); await step(8)
	if station=="meal":
		for tick in 82:
			if c.public.evidence.has("morning_list"): break
			await step()
	if c.active and not c.actions.talking.is_empty(): key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(4)
	return true

func morning_door_swing(_door: String):
	await step(75)

func morning_to_facility():
	var safe=c.safe07; var bed=int(safe.live_row(p.peer_id).bed); var door=safe.room_for(bed)
	var x=c.map.to_local(c.targets[door].global_position).x
	var stops=preload("res://scripts/campaign/safe07_route.gd").APPROACH
	if safe.inside_room(p,bed):
		if not await safe07_walk_anchor("ward centre",Vector3(x,0,-12.61)): return
		if not await walk_line("morning inside door",c.map.to_global(Vector3(x,0,-10.46))): return
		if safe.door_closed(door):
			await aim(c.targets[door])
			if not check(c.aim()==door,"morning latch reachable from bedroom"): return
			key(KEY_E); key(KEY_E,false); await morning_door_swing(door)
		if not await walk_line("morning hallway",c.map.to_global(Vector3(x,0,-7.49))): return
	if not c.public.evidence.has("morning_list"):
		if not await safe07_walk_anchor("breakfast",Vector3(17.978,0,-16.65)): return
		if not await walk_line("morning counter",c.map.to_global(stops.meal)): return
		if not check(safe.serving_bowls[0].visible and safe.fittings.spare.is_visible_in_tree(),"the extra breakfast is still on the rack and a second chipped cup appeared behind it"): return
		var choice="withdraw" if OS.get_environment("FLOOR_PROTOCOL_BREAKFAST")=="withdraw" else "list"
		if not check(not safe.actors[1].is_visible_in_tree() and not safe.actors[0].is_visible_in_tree() and not c.actions.conversation("medical"),"no overnight doctor or clerk visible or able to greet players from a closed desk"): return
		if not await morning_conversation("meal",choice): return
		if not check(c.public.evidence.has("morning_list") and safe.serving_bowls[0].visible==(choice=="list") and safe.fittings.spare.is_visible_in_tree()==(choice=="list"),"chosen meal, count and visible serving agree"): return
		if not await safe07_walk_anchor("return to lobby",Vector3(12,0,-7.5)): return
	if not c.public.evidence.has("morning_log"):
		var reader=stops.morning_log
		if not await safe07_walk_anchor("read independent door log",reader): return
		await aim(c.targets.medical)
		await capture_endpoint("safe07-off-duty")
		await aim(c.targets.morning_log)
		await capture_endpoint("safe07-reader")
		if not check(c.aim()=="morning_log","reader has its own interaction, not "+c.aim()): return
		key(KEY_E); key(KEY_E,false); await step(9)
		if not check(c.public.evidence.has("morning_log") and not safe.serving_bowls[0].visible,"log and missing bowl visible after revisiting the counter"): return
	if not c.public.has("safe07_dispatch"):
		if not await safe07_walk_anchor("report contradiction",stops.alarm): return
		if not await morning_conversation("alarm","alarm"): return
	if not check(c.active and c.public.stage=="morning" and c.public.has("safe07_dispatch") and c.safe_guidance().key=="transfer_lift" and not game.ui_block,"the report releases the listener and calls the physical car without moving them"): return
	await take_transfer()

func take_transfer():
	var landing=c.safe07.transfer
	var threshold=landing.global_position
	var waiting=c.map.to_global(c.safe07.Hall.LOBBY)
	if not await safe07_walk_anchor("seven lift lobby",c.map.to_local(waiting)): return
	await aim(c.targets.transfer_lift)
	for tick in 190:
		if landing.stop.collision_layer==0: break
		await step()
	if not check(c.active and landing.stop.collision_layer==0 and not c.public.safe07_dispatch.has("full_at"),"car waits at the landing, with a clear sill, until everyone walks in"): return
	await capture_endpoint("lift-recalled")
	if not await walk_line("walk into the transfer car",threshold+Vector3.FORWARD*1.31): return
	await step(5)
	if not check(c.public.safe07_dispatch.has("full_at"),"the car senses a passenger only beyond the door"): return
	if not await walk_line("change mind before closing",threshold+Vector3.BACK*.95): return
	await step(85)
	if not check(c.active and not c.public.safe07_dispatch.has("full_at") and landing.stop.collision_layer==0,"stepping out cancels automatic departure"): return
	if not await walk_line("walk back inside the same car",threshold+Vector3(.23,0,-1.84)): return
	for tick in 145:
		if landing.stop.collision_layer!=0: break
		await step()
	if not check(c.active and landing.stop.collision_layer==1 and p.position.z<threshold.z-.6,"in-car interlock engages without trapping a body in the track"): return
	await step(134)
	if not check(not c.objective_hud.visible,"no walking arrow points back at a seat during descent"): return
	var gauge=landing.cabin.channel
	if gauge.text.ends_with("m") and not check(gauge.depth_glass and gauge.depth_glass.visible and gauge.depth_glass.text==gauge.text,"inbound depth is printed on the glass, not indexed as a floor"): return
	await capture_endpoint("lift-descending")
	await step(135)
	if not check(c.active and landing.cabin.count_text.text.contains("02") and c.public.safe07_dispatch.aboard==1,"phantom second contact never changes the host roster"): return
	if not check(gauge.text==c.public.replacement.serial and gauge.number.visible and (not gauge.depth_glass or not gauge.depth_glass.visible),"the board identifies the same band that just took breakfast"): return
	await capture_endpoint("lift-extra")
	p.yaw=PI; p.pitch=0.; await step(3)
	var original=(p.position-threshold).rotated(Vector3.UP,PI)
	for tick in 215:
		if not c.active: break
		await step()
	while game.campaign_loading.busy: await process_frame
	if not check(not c.active and c.public.stage=="facility" and game.state.get("campaign_mode",false) and is_instance_valid(c.facility_story),"the original actor enters the active facility"): return
	if not check(c.public.evidence.has("morning_return") and c.model.data.has("facility_snapshot") and game.state.containers.has("supply_campaign"),"meal decision and B-07 reach the first rolling facility save"): return
	var dock=c.facility_story.landing
	var s=game.state
	var addresses=preload("res://scripts/campaign/section_relocation.gd")
	if not check(addresses.G.number(p.position)==1 and game.world.layout.at(p.position).id=="elevator" and dock.global_position.is_equal_approx(game.director.Car.LANDING),"registered car opens at the surveyed B1 landing"): return
	if not check(s.has("intake_arrival") and (p.position-dock.global_position).distance_to(original)<.14 and absf(p.yaw)<.08,"same position and facing inside the lower car"): return
	if not check(not c.actions.textbox.visible and c.actions.transcript_until==0,"the intercom caption does not cover the returning passenger"): return
	await capture_endpoint("lift-brake")
	await step(145)
	if not check(not s.intake_arrival.has("trip_at") and dock.stop.collision_layer==0 and dock.visitor.is_empty(),"no incident or double in the occupied car"): return
	check(dock.last_track==dock.Track.OFFLOAD and dock.path_legs[0].visible and dock.path_legs[0].rotation.y<0.,"the live floor strip leads out towards admissions")
	if not check(dock.fault.on_grid(s) and not game.guidance.catalogue().any(func(job):return job.key=="power" or job.get("cue",{}).get("fuses",false)),"no repair job exists on a healthy feeder, even in the phone map"): return
	await capture_endpoint("lift-open")
	if not await walk_line("step into the facility lobby",game.world.layout.SPAWN+Vector3.BACK*.14): return
	# Turn back at eye height: the extra passenger is in the doorway,
	# not on the overhead floor number.
	p.yaw=PI; p.pitch=0.; await step(106)
	if not check(s.intake_arrival.has("trip_at") and not s.power_done and dock.stop.collision_layer==1,"last exit secures the empty car before the accident"): return
	while s.elapsed<s.intake_arrival.trip_at-1.1: await step()
	await process_frame
	if not check(not dock.visitor.is_empty(),"duplicate returns only after the real passenger has stepped off"): return
	var carries_bowl=c.public.evidence.has("morning_bowl")
	if not check(dock.visitor.body.appearance==p.avatar.appearance and dock.visitor.item.has_node("RiceAndStew")==carries_bowl,"the returning double carries the chosen bowl or the retained stub"): return
	if not check(dock.status=="乘员超数" and dock.tag.text==c.facility_story.custody.stamp,"the duplicate wristband matches the numbered B-07 drawer"): return
	check(dock.last_track==dock.Track.RETURN and dock.path_legs[0].rotation.y>0.,"the shut-door knock reverses the floor signal")
	await capture_endpoint("lift-echo")
	while s.elapsed<s.intake_arrival.trip_at+.32: await step()
	await process_frame
	if not check(dock.visitor.is_empty() and dock.stop.collision_layer!=0 and dock.fault.quiet(s),"the trip closes the shaft before the alarm, without an instant repair instruction"): return
	check(dock.last_track==dock.Track.DARK and not dock.path_legs[0].visible,"the relay cuts the strip before any repair pointer appears")
	if not check(not dock.fault.on_grid(s) and game.guidance.catalogue().any(func(job):return job.get("cue",{}).get("fuses",false)),"a real trip opens the backup path while the HUD lets the alarm play"): return
	await capture_endpoint("facility-arrival")
	if not check(c.facility_story.checkpoint(),"write the first post-trip rolling checkpoint"): return
	var row=c.model.data.facility_players[c.member_tokens[p.peer_id]]
	var xyz=row.position
	check(s.section_revision==addresses.V and row.section_revision==addresses.V and Vector3(xyz[0],xyz[1],xyz[2]).distance_to(p.position)<.01,"same member and B1 lobby location saved after the trip")

func refuge_device(kind: String) -> bool:
	var station=c.five_day.refuge_radio.STATION[kind]
	if not await walk("physical refuge device: "+kind,point(station)): return false
	if kind in ["radio","correction"]:
		if not await aim_receiver_surface(): return false
	else: await aim(c.five_day.station_target(station))
	key(MOUSE_BUTTON_LEFT if kind=="archive" else KEY_E); key(MOUSE_BUTTON_LEFT if kind=="archive" else KEY_E,false); await step(3)
	if kind=="radio" and c.modal_key=="five_refuge_radio" and c.five_day.refuge_radio.page=="correction":
		if not await actual_button("复查先前待命记录"): return false
	if not check(c.modal_key=="five_refuge_radio" and c.five_day.refuge_radio.page==kind,"normal key opens actual device record: "+kind): return false
	var playback_frames=ceili(c.five_day.refuge_radio.length(kind)*60)
	var first_half=ceili(playback_frames*.5)
	await step(first_half)
	await capture_endpoint("refuge-device-"+kind)
	await step(playback_frames-first_half+15)
	var accepted=c.public.five_day.event!="D5-05" or c.public.five_day.done.has(kind)
	# Correction completion advances to D5-06 and closes its record panel.
	# Esc after that transition would open the real pause menu instead.
	if c.panel.visible: key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
	return check(accepted,"actual deliberate refuge device receipt: "+kind)
func preparation_camera_views() -> bool:
	if not await walk_target("preparation camera console","five_camera_console",point("indoor_camera")): return false
	await aim(c.targets.five_camera_console); key(KEY_R); key(KEY_R,false); await step(3)
	if not check(c.panel.visible and c.modal_key=="handbook","normal R opens actual indoor monitor access"): return false
	if not await ready_phone(): return false
	if c.handbook.page=="terminal" and not await actual_button("打开实时画面"): return false
	if not check(c.handbook.page=="monitor","actual indoor monitor exposes live camera page"): return false
	for camera in c.five_day.preparation.surveillance.required():
		if not await monitor_channel(camera): return false
		await step(2*60)
		if not check(c.channel==camera and is_instance_valid(c.camera_feed) and c.camera_feed.texture==c.optical_views[camera].get_texture() and c.Household.camera_online(c.public,camera),"actual powered live optical feed: "+camera): return false
		if DisplayServer.get_name()!="headless":
			await process_frame
			var frame=c.camera_feed.texture.get_image()
			if not check(frame!=null and not frame.is_empty(),"rendered optical pixels: "+camera): return false
			var output=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_RESULT").get_basename()+"-camera-"+camera+".jpg"
			frame.save_jpg(output)
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
	return check(not game.ui_block,"closing actual monitor restores player control")
func actual_button(text: String) -> bool:
	var selected: Button
	for button in c.panel_body.find_children("*","Button",true,false):
		if button.text==text or button.accessibility_name==text: selected=button; break
	if not check(is_instance_valid(selected) and not selected.disabled,"actual panel exposes button: "+text): return false
	selected.pressed.emit(); await step(3); return true
func reserve_pickup(text: String,item: String) -> bool:
	if not await acknowledge_items(): return false
	if not c.panel.visible:
		await aim(c.targets.five_lower_stock); key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false); await step(3)
	if not check(c.panel.visible and c.modal_key=="five_lower_stock","actual reserve panel is open before selecting "+item): return false
	var carried=int(c.public.supplies.get(item,0))
	var stored=int(c.public.five_day.world.reserve.goods.get(item,0))
	if not await actual_button(text): return false
	if not check(not c.panel.visible and c.get_meta("physical_pickup","")=="take:"+item,"reserve selection returns to physical pickup: "+item): return false
	await aim(c.targets.five_lower_stock)
	if not check(c.aim()=="five_lower_stock","normal ray selects original reserve pickup: "+item): return false
	key(KEY_E); key(KEY_E,false); await step(3)
	var picked=check(not c.has_meta("physical_pickup") and int(c.public.supplies.get(item,0))==carried+1 and int(c.public.five_day.world.reserve.goods.get(item,0))==stored-1,"actual E takes one conserved reserve item: "+item)
	if picked and not await acknowledge_items(): return false
	return picked
func select_phone_navigation_task(task_id: String) -> bool:
	var task=c.State.FiveDay.find_task(c.public,task_id)
	if not check(not task.is_empty() and c.State.FiveDay.available(c.public,task),"requested navigation task is actually available: "+task_id): return false
	var target=c.five_day.physical_key(str(task.station)); var recommended=c.handbook.destination()
	var available=c.State.FiveDay.tasks(c.public).filter(func(row): return row.station not in c.five_day.phone.STATIONS)
	var jobs=available.map(func(row):return c.five_day.physical_key(str(row.station)))
	print("PHONE_NAVIGATION_SELECTION ",JSON.stringify({"recommended":recommended,"requested":target,"available":jobs}))
	# The console task leads to a required socket until the cameras are fitted.
	# Check the actual assignment and live mounting point, not a camera_ prefix alone.
	if recommended.begins_with("camera_"):
		var watch=c.five_day.preparation.surveillance
		var site=recommended.trim_prefix("camera_")
		if not check("five_camera_console" in jobs and c.handbook.unscoped_destination()=="five_camera_console" and watch.installing(),"current task assigns a camera installation"): return false
		if not check(site in watch.required() and not c.public.cameras.has(site) and is_instance_valid(c.targets.get(recommended)),"map leads to an unfilled socket assigned to the current team"): return false
	elif not check(recommended in jobs,"current-task map recommendation names a real available physical task"): return false
	if recommended==target: return true
	# Parallel-work recommendations depend on current position and prior local
	# focus. Select the requested work through its real task card when needed.
	var back=route_phone_button("PhoneBack",true)
	if not check(is_instance_valid(back) and not back.disabled,"map exposes actual home control before selecting work"): return false
	if not await phone_back_home(): return false
	if not await actual_button("邻里互助"): return false
	# Once the mandatory panes are done, the remaining plan moves to
	# the collapsible sheet below the next job. Open it before choosing a floor.
	var details=c.panel_body.find_child("TaskSheetDetails",true,false)
	if is_instance_valid(details) and not details.is_visible_in_tree():
		var toggle=func(): return c.panel_body.find_child("TaskSheetToggle",true,false)
		if not await opening_click(toggle.call(),"切换追踪 / 详情",toggle): return false
	var track: Button
	var zone=preload("res://scripts/campaign/five_day_workflow.gd").zone(str(c.public.five_day.event),task_id)
	if not zone.is_empty():
		var point=func(): return c.panel_body.find_child("WorkPoint_"+task_id,true,false)
		track=point.call()
		if is_instance_valid(track) and not track.is_visible_in_tree():
			var id=preload("res://scripts/campaign/five_day_workflow.gd").BOARD_ZONES[zone][0]
			var tab=func(): return c.panel_body.find_child("WorkZone_"+id,true,false)
			if not await opening_click(tab.call(),"施工图 · "+zone,tab): return false
			track=point.call()
	for button in c.panel_body.find_children("*","Button",true,false):
		if button.get_meta("task_id","")==task_id and button.text=="在地图中追踪":
			track=button; break
	if not check(is_instance_valid(track) and track.is_visible_in_tree() and not track.disabled,"actual task card exposes enabled tracking: "+task_id): return false
	track.pressed.emit(); await step(3)
	return check(c.handbook.page=="map" and c.handbook.destination()==target and c.handbook.tracked_event==str(c.public.five_day.event),"actual task card selects requested physical map target: "+task_id)

func bathroom_guidance(entry: Vector3) -> bool:
	key(KEY_TAB); key(KEY_TAB,false); await step(3)
	if not await ready_phone(): return false
	if not await phone_back_home(): return false
	if not await actual_button("地图"): return false
	if not await actual_button("导航当前任务"): return false
	if not await select_phone_navigation_task("board_bath"): return false
	if not check(c.handbook.destination()=="five_board_bath","actual phone tracking selects upper bathroom window"): return false
	var view
	for control in c.panel_body.find_children("*","Control",true,false):
		if control.get_script()==preload("res://scripts/campaign/phone_map.gd"): view=control; break
	if not check(is_instance_valid(view),"actual bathroom guidance opens map renderer"): return false
	view.update_route()
	if not check(not view.route_points.is_empty() and not view.route_text.contains("无可行") and c.map.to_global(view.route_points[-1]).distance_to(entry)<.65,"actual phone directs to reachable side of closed upper bathroom door"): return false
	var nav=c.handbook.navigation; nav.waypoint(c,"five_board_bath",c.map.to_local(p.global_position),c.targets.five_board_bath.global_position-c.ORIGIN)
	if not check(nav.native_reachable and c.map.to_global(nav.last_goal).distance_to(entry)<.1,"actual HUD points to upper bathroom doorway before opening"): return false
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
	return check(not game.ui_block,"actual bathroom map closes to restore movement")
func exterior_cover_guidance() -> bool:
	key(KEY_TAB); key(KEY_TAB,false); await step(3)
	if not await ready_phone(): return false
	if not await phone_back_home(): return false
	if not await actual_button("地图"): return false
	if not await actual_button("导航当前任务"): return false
	if not await select_phone_navigation_task("board_release"): return false
	if not check(c.handbook.destination()=="five_board_release","actual phone tracking selects exterior lock cover"): return false
	var view
	for control in c.panel_body.find_children("*","Control",true,false):
		if control.get_script()==preload("res://scripts/campaign/phone_map.gd"): view=control; break
	if not check(is_instance_valid(view),"actual exterior cover map renderer opens"): return false
	view.update_route()
	var entry=point("home_door")
	if not check(not view.route_points.is_empty() and not view.route_text.contains("无可行"),"actual exterior cover phone map finds physical doorway route"): return false
	for at in [entry+Vector3(0,0,-1.3),entry,entry+Vector3(0,0,1.6)]:
		if not check(Array(view.route_points).any(func(point):return c.map.to_global(point).distance_to(at)<.65),"actual phone route crosses front doorway centre: "+str(at-c.ORIGIN)): return false
	var nav=c.handbook.navigation
	nav.waypoint(c,"five_board_release",c.map.to_local(p.global_position),c.targets.five_board_release.global_position-c.ORIGIN)
	var expected=c.five_day.route_waypoints("five_board_release",p.global_position)[0]
	if not check(nav.native_reachable and c.map.to_global(nav.last_goal).distance_to(expected)<.1,"actual HUD directs around the leaf and through interior centre before exterior cover"): return false
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
	return check(not game.ui_block,"actual exterior cover map closes")
func daylight_passage() -> bool:
	# The reserved strip is towards the main gate, along negative world Z.
	# Positive Z lies in the original perimeter fence beyond the hinge.
	var passage=c.five_day.camp.pedestrian.global_position+Vector3(0,.05,-.6)
	if not await walk("inner side of actual daytime pedestrian passage",passage+Vector3(-1.4,0,0)): return false
	if not await walk_line("daytime pedestrian passage outward",passage+Vector3(1.4,0,0)): return false
	if not await walk_line("daytime pedestrian passage homeward",passage+Vector3(-1.4,0,0)): return false
	return check(float(c.compound_gates.state(c.five_day.camp.KEY).opening)<.01,"physical pedestrian crossing preserves closed main folding gate")
func refuge_alarm() -> bool:
	# Replace the exhausted device before preparation_stock deposits supplies.
	var prep=c.public.five_day.world.preparation
	if float(prep.get("alarm_energy",0))<=50 and int(c.model.data.supplies.get("battery",0))==0:
		if not await walk_target("bathroom stored alarm battery","five_lower_stock",point("bath_storage")): return false
		await aim(c.targets.five_lower_stock)
		if not check(c.aim()=="five_lower_stock","normal ray selects bathroom battery reserve"): return false
		key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false); await step(3)
		if not check(c.panel.visible and c.modal_key=="five_lower_stock","normal 左键 opens actual alarm battery reserve"): return false
		var stored_before=int(c.five_day.preparation.reserve.state().goods.get("battery",0))
		var carried_before=int(c.model.data.supplies.get("battery",0))
		if not await reserve_pickup("取出一份备用电池","battery"): return false
		if not check(int(c.model.data.supplies.get("battery",0))==carried_before+1 and int(c.five_day.preparation.reserve.state().goods.get("battery",0))==stored_before-1,"one actual reserve battery transfers without creation"): return false
		if c.panel.visible: key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
	if not await walk_target("service-side fixed alarm inside work point","five_fixed_alarm",point("fixed_alarm")): return false
	await aim(c.targets.five_fixed_alarm)
	if not check(c.aim()=="five_fixed_alarm","normal ray selects actual fixed alarm device"): return false
	if float(c.public.five_day.world.preparation.get("alarm_energy",0))<=50:
		if c.public.five_day.world.well_aid.alarm_on:
			key(KEY_E); key(KEY_E,false); await step(3)
			if not check(not c.public.five_day.world.well_aid.alarm_on,"normal E stops exterior sound before battery replacement"): return false
	key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false); await step(3)
	if not check(c.panel.visible and c.modal_key=="five_fixed_alarm","normal 左键 inspects actual alarm device"): return false
	if float(c.public.five_day.world.preparation.get("alarm_energy",0))<=50:
		var before=int(c.model.data.supplies.get("battery",0))
		if not await actual_button("更换备用电池"): return false
		if not check(int(c.model.data.supplies.get("battery",0))==before-1 and is_equal_approx(float(c.public.five_day.world.preparation.alarm_energy),100.0),"actual device replacement consumes exactly one battery and restores 100 percent charge"): return false
	await capture_endpoint("day5-alarm-device")
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
	await aim(c.targets.five_fixed_alarm)
	if not c.public.five_day.world.well_aid.alarm_on: key(KEY_E); key(KEY_E,false); await step(3)
	# Audio starts in the native presentation callback, which need not run
	# within three physical ticks on a slow rendered frame. Observe it before
	# asserting; the original powered state and audible node remain required.
	for i in 120:
		if not c.public.five_day.world.well_aid.alarm_on or float(c.public.five_day.world.preparation.alarm_energy)<=0 or c.five_day.underground.aid.sound.playing: break
		await step()
	print("REFUGE_ALARM_PRESENTATION on=",c.public.five_day.world.well_aid.alarm_on," energy=",c.public.five_day.world.preparation.alarm_energy," playing=",c.five_day.underground.aid.sound.playing," render_frame=",Engine.get_process_frames()," physics_frame=",Engine.get_physics_frames())
	return check(c.public.five_day.world.well_aid.alarm_on and float(c.public.five_day.world.preparation.alarm_energy)>0 and c.five_day.underground.aid.sound.playing,"normal E starts actual powered service-side exterior alarm")

func approach_reserve() -> bool:
	if c.Domestic.radio_location(c.public)=="living":
		if not await walk_target("living-room radio pickup","portable_radio",point("portable_radio")): return false
		await aim(c.targets.portable_radio)
		if not check(c.aim()=="portable_radio","normal ray selects living-room radio"): return false
		key(KEY_E); key(KEY_E,false); await step(3)
		if not check(c.Domestic.radio_location(c.public)=="packed","actual key picks up original radio"): return false
	return await walk("lower bathroom emergency store",point("bath_storage"))

func preparation_stock() -> bool:
	if not await approach_reserve(): return false
	var reserve=c.five_day.preparation.reserve
	var latch=OS.get_environment("FLOOR_PROTOCOL_RESERVE_HOLD")=="1"
	if latch or OS.get_environment("FLOOR_PROTOCOL_RESERVE_LIST")=="1":
		var before=phone_open_count
		await aim(c.targets.five_lower_stock)
		if latch:
			await step(5)
			print("LATCH ",p.inventory.equipped," / ",reserve.hint()," prompt ",c.prompt.text)
			if not check(c.aim()=="five_lower_stock" and reserve.hint().begins_with("[ 按住 E ]") and c.prompt.text==reserve.hint() and not c.panel.visible,"only the stock shortage offers a direct hold"): return false
		else:
			key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false); await step(6); await process_frame
			var scroll=c.panel_body.get_parent()
			if not check(c.modal_key=="five_lower_stock" and not scroll.get_v_scroll_bar().visible and c.panel_body.size.x<=scroll.size.x+1,"manifest fits all current gear without scrolling"): return false
		await capture_endpoint("reserve-"+current_endpoint())
		if not latch and not await opening_click(c.panel_body.find_child("FillShortages",true,false),"select packing on the manifest"): return false
		key(KEY_E,true,true)
		var witnessed=false
		for tick in 900:
			held_poll(KEY_E); await step()
			if not reserve.packing.active(): break
			if not witnessed and reserve.packing.spent>.32:
				if qa_timing==NATIVE_5X:
					# Sample the HUD after the actual presentation pass, not
					# a second manually injected chapter update.
					await process_frame
					await physics_frame
				else: c._process(DT)
				var hud=c.interaction_indicator
				if not check(hud.packing_cue.is_visible_in_tree() and hud.current.tray==reserve.packing.order and not c.panel.visible,"directed packing is visible away from player's hands"): return false
				witnessed=true; await capture_endpoint("queue-"+current_endpoint())
		key(KEY_E,false,true); await step(4)
		print("CABINET_RESULT ",reserve.state()," stock guard=",reserve.guard()," control=",game.ui_block)
		return check(witnessed and not game.ui_block and reserve.guard().is_empty() and phone_open_count==before,"one checklist handles all current gear and provisions without reopening a bag")
	var physical_items=preload("res://scripts/campaign/physical_items.gd")
	for item in reserve.GOODS:
		var count=int(physical_items.owned(c.public,1).get(item,0))
		if count<=0: continue
		var stored_before=int(c.public.five_day.world.get("reserve",{}).get("goods",{}).get(item,0))
		if not await take_out_owned(item): return false
		await aim(c.targets.five_lower_stock)
		if not check(c.aim()=="five_lower_stock","normal ray selects storage with actual held supply: "+item): return false
		key(KEY_E); key(KEY_E,false); await step(3)
		if not check(int(physical_items.owned(c.public,1).get(item,0))==0 and int(c.public.five_day.world.reserve.goods.get(item,0))==stored_before+count,"actual E deposits owned supply with exact conservation: "+item): return false
	for gear in reserve.gear_names(c.public):
		if not c.public.five_day.items.get(gear,false) or c.public.five_day.world.reserve.gear.get(gear,false): continue
		var item="well_toolbox" if gear=="well_tools" else gear
		if not await take_out_owned(item): return false
		await aim(c.targets.five_lower_stock)
		if not check(c.aim()=="five_lower_stock","normal ray selects storage with actual held gear: "+gear): return false
		key(KEY_E); key(KEY_E,false); await step(3)
		if not check(c.public.five_day.world.reserve.gear.get(gear,false) and int(physical_items.owned(c.public,1).get(item,0))==0,"actual E stores original owned gear: "+gear): return false
	if c.Domestic.radio_location(c.public)=="packed":
		var cells_before=reserve.total(c.public,"battery")
		if not await take_out_owned("radio"): return false
		await aim(c.targets.five_lower_stock)
		if not check(c.aim()=="five_lower_stock","normal ray selects storage with original radio in hands"): return false
		key(KEY_E); key(KEY_E,false); await step(3)
		if not check(c.Domestic.radio_location(c.public)=="bathroom" and c.public.five_day.world.reserve.radio_cell and reserve.total(c.public,"battery")==cells_before-1,"actual E places original radio and installs exactly one independent cell"): return false
	await aim(c.targets.five_lower_stock); key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false); await step(3)
	if not check(c.panel.visible and c.modal_key=="five_lower_stock","actual 左键 opens lower bathroom stock panel"): return false
	if not c.public.five_day.world.reserve.radio_cell and not await actual_button("放置收音机并装入一节独立电池"): return false
	if not check(c.five_day.preparation.reserve.guard().is_empty(),"actual deposited goods, medical kit, portable power and independently powered radio satisfy reserve"): return false
	await capture_endpoint("preparation-stored-reserve")
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
	return check(not game.ui_block,"actual stock panel closes after depositing conserved goods")
func robot_keys_release():
	for code in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_LEFT,KEY_RIGHT]: key(code,false,true)
func robot_drive(label: String,to: Vector3,allow_completed_loss: bool=false) -> bool:
	var bot=c.spiderbot.actor
	if not check(c.spiderbot.viewing() and c.spiderbot.controls(1),"actual robot control active: "+label): return false
	var frames=0; var still=0; var previous=bot.position
	while frames<2400:
		var delta=to-bot.position; delta.y=0
		if delta.length()<.22: break
		var angle=wrapf(atan2(-delta.x,-delta.z)-bot.rotation.y,-PI,PI)
		var turn=absf(angle)>.05
		key(KEY_LEFT,turn and angle>0,true); key(KEY_RIGHT,turn and angle<0,true)
		key(KEY_W,not turn,true)
		await step(); frames+=1
		if frames%60==0 and c.public.five_day.event in ["D4-02","D4-04"] and not c.public.spiderbot.destroyed and float(c.Nutrition.state(c.model.data,1).hydration)<=35 and int(c.model.data.supplies.get("water",0))>Survival.reserve_for_care(self):
			robot_keys_release()
			if not await Survival.bottle(self,"native original robot rehearsal waiting",35,false): return false
		still=still+1 if not turn and bot.position.distance_to(previous)<.001 else 0; previous=bot.position
		if still>90 or c.failure or not c.spiderbot.controls(1): break
	robot_keys_release(); await step(10)
	var reached=Vector2(bot.position.x-to.x,bot.position.z-to.z).length()<.3 and absf(bot.position.y-to.y)<.5
	# The whole lane end counts, including an off-centre approach.
	# Once every threat physically surrounds the bot, destruction releases its
	# controls immediately; continuing to the marker's exact centre is impossible.
	if allow_completed_loss and c.public.five_day.event=="D4-04" and c.public.spiderbot.get("destroyed",false):
		var lure=c.public.five_day.world.lure
		reached=c.public.five_day.done.has("distance") and lure.get("minimum_lure_complete",false) and int(lure.get("away_index",0))==c.five_day.lure.AWAY.size() and to.distance_to(c.five_day.lure.AWAY[-1])<.01 and c.five_day.preparation.robot.at_lane_end(bot.position)
	journeys.append({"label":label,"reached":reached,"frames":frames,"end":str(bot.position),"goal":str(to),"controller":"actual SpiderBot keyboard/heartbeat"}); print("CONTINUOUS_ROBOT ",journeys[-1])
	if not reached:
		for i in bot.get_slide_collision_count():
			var hit=bot.get_slide_collision(i); print("ROBOT_BLOCKER ",hit.get_collider().get_path()," at=",hit.get_position()-c.ORIGIN," normal=",hit.get_normal())
		print("ROBOT_STATE ",c.model.data.spiderbot," preparation=",c.public.five_day.world.preparation)
	return check(reached,"physical robot drove: "+label)
func use_recorded_turns() -> bool:
	var p=c.five_day.preparation.robot
	var screen=c.spiderbot.console
	var s=c.public.five_day.world
	var limit=p.recorded(s.preparation)
	await step(4)
	if not limit: return check(not screen.buttons.inspect.visible,"no steering prompt without any recorded turns")
	if not check(screen.buttons.inspect.visible and screen.buttons.inspect.caption=="沿线行驶" and screen.nav.get("recorded",0)==limit,"live recording available only after the yard is clear"): return false
	key(KEY_E); key(KEY_E,false); await step(6)
	if not check(p.following(c.public.spiderbot) and screen.buttons.inspect.caption=="手动接管","E engages night guidance"): return false
	key(KEY_S,true,true); await step(4); key(KEY_S,false,true); await step(5)
	if not check(not p.following(c.public.spiderbot),"reversing briefly returns control without losing the track"): return false
	key(KEY_E); key(KEY_E,false); await step(14)
	if not check(p.following(c.public.spiderbot),"manual cancellation permits a fresh start"): return false
	await capture_endpoint("night-following")
	for i in 3600:
		if c.failure or not p.following(c.public.spiderbot): break
		await step()
	await step(5)
	var reached=int(c.public.five_day.world.lure.get("away_index",0))
	if not check(reached==limit and not p.following(c.public.spiderbot),"guidance returns control at the last recorded bend (%d/%d)"%[reached,limit]): return false
	return check(not screen.buttons.inspect.visible,"finished steering no longer advertises E")

func robot_home(cargo: bool) -> bool:
	var practice=c.five_day.preparation.robot
	var bot=c.spiderbot.actor
	var panel=c.spiderbot.console
	var brief=not cargo and not practice.going_home(c.public.five_day.world.preparation)
	if not check(panel.buttons.inspect.visible and panel.buttons.inspect.caption==("直接回充" if brief else "自动回充"),"live E keycap changes to assisted return"): return false
	key(KEY_E); key(KEY_E,false); await step(6)
	if not check(practice.returning(c.public.spiderbot),"operator engaged physical return via E"): return false
	for i in (600 if cargo else 3600):
		if c.failure or not c.spiderbot.controls(1): break
		if not practice.returning(c.public.spiderbot) and bot.position.distance_to(practice.DOCK)<.7: break
		await step()
	await step(10)
	var f=c.public.five_day
	if not check(bot.position.distance_to(practice.DOCK)<.7 and bot.grounded() and c.public.spiderbot.speed<.1,"automatic return physically stopped on charging contacts"): return false
	if cargo: return check(f.world.preparation.get("fetch_returned",false),"delivery unloaded on contact")
	return check(int(f.world.preparation.get("return_index",0))==practice.return_route(f.world.preparation).size() and practice.completed(f.world.preparation),"actual automatic return passed all recorded turns and garage markers")

func open_actual_practice_robot() -> bool:
	# The original charger and parked robot overlap. Use the charger's
	# advertised R connection, preserving real phone/link authority checks.
	await aim(c.targets.spider_dock)
	if not check(c.aim()=="spider_dock","normal ray selects charger for advertised R connection"): return false
	await step(5)
	if not check(c.prompt.text.contains("[ R ]") and not c.prompt.text.contains("部署") and not c.prompt.text.contains("配对"),"paired dock offers connection without repeating pairing"): return false
	key(KEY_R); key(KEY_R,false); await step(3)
	if not await ready_phone(): return false
	if not c.spiderbot.viewing(): print("ROBOT_CONNECT_DIAGNOSTIC aim=",c.aim()," page=",c.handbook.page," modal=",c.modal_key," sessions=",c.spiderbot.sessions," notice=",c.notice.text," phone=",c.phone_power.level())
	if not check(c.spiderbot.viewing(),"actual R at charger opens deployed robot optical phone page"): return false
	if not c.spiderbot.controls(1): key(KEY_SPACE); key(KEY_SPACE,false); await step(3)
	return check(c.spiderbot.controls(1),"actual robot connection joins original controls")

# The daytime recommendation remains independent of the optional drive.
# Pin the robot work even if the map already recommends the charging dock:
# only an explicit task selection continues onto the optional yard exercise.
func track_robot_practice(task_id: String) -> bool:
	if not await phone_app("邻里互助"): return false
	var sheet=c.panel_body.get_node_or_null("DaylightChecklist")
	if not check(is_instance_valid(sheet) and sheet.get_node("Dusk").texture!=null and sheet.has_node("Check_robot"),"live illustrated household checklist"): return false
	await capture_endpoint("daylight-checklist")
	var card=func() -> Button:
		for button in c.panel_body.find_children("*","Button",true,false):
			if button.get_meta("task_id","")==task_id and button.text=="在地图中追踪": return button
		return null
	var action=card.call()
	if is_instance_valid(action) and not action.is_visible_in_tree():
		var toggle=route_phone_button.bind("TaskSheetToggle",true)
		if not await opening_click(toggle.call(),"切换追踪 / 详情",toggle): return false
	if not await opening_click(card.call(),"D4-02/"+task_id,card): return false
	if not check(c.handbook.page=="map" and c.handbook.tracked_event=="D4-02" and c.handbook.tracked_place=="spider_dock" and c.task_focus.current(c).get("id","")==task_id,"actual task card pins the robot route: "+task_id): return false
	if not check(c.handbook.destination()=="spider_dock","robot navigation leads to the dock, not the shutter switch"): return false
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
	return check(not game.ui_block,"closing robot route map restores ordinary controls")

func preparation_robot_route() -> bool:
	var practice=c.five_day.preparation.robot
	if c.public.five_day.done.has("lure") and c.five_day.preparation.robot_home(c.public.spiderbot):
		return check(c.five_day.preparation.robot_step(c.public).is_empty(),"completed practice leaves the robot ready at the dock")
	var f=c.public.five_day
	var prep_start=f.world.preparation
	var verify_shutter=not f.done.has("lure") and int(prep_start.get("route_index",0))<2 and not c.model.flag("garage_front_open")
	if verify_shutter and not await track_robot_practice("lure"): return false
	if not await walk("robot charging dock",point("spider_dock")): return false
	if not c.public.spiderbot.paired or c.public.spiderbot.packed:
		await aim(c.targets.spider_dock); await step(5)
		if p.inventory.equipped!="spiderbot":
			if not check(c.prompt.text.contains("拿出机器狗") and not c.prompt.text.contains("[ R ]"),"undeployed charger offers carried unit without premature link"): return false
			key(KEY_E); key(KEY_E,false); await step(40)
			if not check(p.inventory.equipped=="spiderbot","charger E takes out the actual owned robot"): return false
		await capture_endpoint("folded-walker")
		if not check(c.prompt.text.contains("放上充电座"),"held device gets a specific placement verb"): return false
		if not check(c.aim()=="spider_dock","normal ray selects original charger with owned robot in hands"): return false
		key(KEY_E); key(KEY_E,false); await step(40)
	if not check(c.public.spiderbot.paired and not c.public.spiderbot.packed,"actual E pairs and deploys original owned robot at charging dock"): return false
	if not await open_actual_practice_robot(): return false
	if prep_start.get("cargo",false):
		if not await robot_home(true): return false
	if verify_shutter:
		# A screenshot resumes after drawing, before the start of the next
		# physics step. Hold the key across one full physics interval.
		await step()
		var initial_yaw=c.spiderbot.actor.rotation.y
		var initial_time=c.public.total_time
		key(KEY_LEFT,true,true); await step()
		var tapped=c.spiderbot.actor.rotation.y
		key(KEY_LEFT,false,true); await step(3)
		print("ROBOT_TAP yaw=",initial_yaw," -> ",tapped," -> ",c.spiderbot.actor.rotation.y," elapsed=",c.public.total_time-initial_time," vector=",c.spiderbot.sent_motion)
		if not check(angle_difference(initial_yaw,tapped)>.01 and is_equal_approx(tapped,c.spiderbot.actor.rotation.y),"one-tick steering tap and release both beat the 80 ms heartbeat"): return false
		key(KEY_RIGHT,true,true); await step(); key(KEY_RIGHT,false,true); await step()
		if not check(c.spiderbot.console.nav.get("mode","")=="shutter","no battery detour"): return false
		if not await robot_drive("inside shutter",practice.ROUTE[0]): return false
		if not await robot_drive("reach the slats",practice.ROUTE[0].lerp(practice.ROUTE[1],.18)): return false
		if not check(c.spiderbot.console.leaf=="garage_front" and c.spiderbot.console.buttons.inspect.caption=="升起卷帘","remote offers E at the shutter"): return false
		key(KEY_E); key(KEY_E,false); await step(180)
		if not check(c.spiderbot.viewing() and c.spiderbot.controls(1) and c.model.flag("garage_front_open") and float(c.door_pivot("garage_front").get_meta("opening",0))>.98,"real shutter clears without leaving robot control"): return false
	if not c.public.five_day.world.preparation.get("escape_practiced",false):
		for i in range(int(c.public.five_day.world.preparation.get("route_index",0)),practice.ROUTE.size()):
			if not await robot_drive("side-yard practice point "+str(i+1),practice.ROUTE[i]): return false
		key(KEY_R); key(KEY_R,false); await step(90)
		if not check(c.spiderbot.console.nav.mode=="test" and c.spiderbot.console.nav.elapsed>0 and c.spiderbot.console.nav.elapsed<3,"live siren gauge is counting only in the yard"): return false
		await capture_endpoint("yard-test")
		await step(150)
		if not check(c.public.five_day.world.preparation.get("lure_tested",false),"actual robot alarm sounds for three seconds at side-yard point"): return false
		var turns=c.five_day.lure.AWAY.size()
		var request=OS.get_environment("FLOOR_PROTOCOL_NORTH_TURNS")
		if not request.is_empty():
			if not check(request.is_valid_int() and int(request)>=0 and int(request)<=turns,"choose a daylight turn count within the route"): return false
			turns=int(request)
		var first=int(c.public.five_day.world.preparation.get("escape_index",0))
		if not check(c.spiderbot.console.buttons.inspect.visible and c.spiderbot.console.buttons.inspect.caption=="直接回充","after siren the player can choose to come home now"): return false
		await capture_endpoint("yard-choice")
		for i in range(first,turns):
			if not await robot_drive("north escape practice point "+str(i+1),c.five_day.lure.AWAY[i]): return false
		var prep=c.public.five_day.world.preparation
		if not check(practice.recorded(prep)==turns and prep.get("escape_practiced",false)==(turns==c.five_day.lure.AWAY.size()),"only visited north turns recorded: "+str(turns)): return false
	if not await robot_home(false): return false
	key(KEY_ESCAPE); key(KEY_ESCAPE,false)
	await after_campaign_presentation()
	if not check(not c.spiderbot.viewing() and not c.panel.visible and not game.ui_block and root.get_camera_3d()==p.camera,
		"Esc returns the operator to the garage with the normal player camera"): return false
	if not c.public.five_day.done.has("lure") and not await physical("lure"): return false
	# The robot returned to its contacts. The operator is still by the dock,
	# outside ordinary door reach; use the same indoor approach as the map.
	var shutter=c.targets.garage_front
	var eye=p.global_position+c.Reach.EYE_OFFSET
	var dock_distance=eye.distance_to(c.Reach.nearest(shutter,eye))
	if not await walk("garage-side shutter control after the drill",point("garage_shutter")): return false
	await aim(shutter)
	await after_campaign_presentation()
	eye=p.global_position+c.Reach.EYE_OFFSET
	var selected=c.aim()
	var reachable=c.Reach.accessible(p,shutter)
	print("D4_02_QA_SHUTTER ",{"dock_distance":dock_distance,"distance":eye.distance_to(c.Reach.nearest(shutter,eye)),
		"range":c.Reach.RANGE,"reachable":reachable,"aim":selected,"prompt":c.prompt.text,"remote":c.spiderbot.viewing(),
		"pilot":c.spiderbot.controls(p.peer_id),"open":c.model.flag("garage_front_open"),"at":p.position-c.ORIGIN})
	if not check(reachable and selected=="garage_front" and c.model.flag("garage_front_open") and not c.spiderbot.controls(p.peer_id)
		and c.prompt.text.contains("[ E ]") and c.prompt.text.contains("降下卷帘") and not c.prompt.text.contains("[ R ]"),
		"finished drill offers closure without a stale remote prompt"): return false
	await capture_endpoint("shutter-close")
	key(KEY_E); key(KEY_E,false); await step(180)
	if not check(not c.model.flag("garage_front_open") and c.five_day.reinforcement.opening("shutter")<.025,"actual E closes the garage behind the returning robot"): return false
	return check(c.five_day.preparation.robot_step(c.public).is_empty(),"the returning robot is ready without waiting for charge")
func alley_guidance() -> bool:
	key(KEY_TAB); key(KEY_TAB,false); await step(3)
	if not check(c.panel.visible and c.modal_key=="handbook","alley guidance opens actual carried phone"): return false
	if not await ready_phone(): return false
	if not await phone_back_home(): return false
	var map_button: Button
	for button in c.panel_body.find_children("*","Button",true,false):
		if button.text=="地图": map_button=button; break
	if not check(is_instance_valid(map_button) and not map_button.disabled,"actual phone exposes Map for alley departure"): return false
	map_button.pressed.emit(); await step(3)
	if not await actual_button("导航当前任务"): return false
	var map_view
	for control in c.panel_body.find_children("*","Control",true,false):
		if control.get_script()==preload("res://scripts/campaign/phone_map.gd"): map_view=control; break
	if not check(is_instance_valid(map_view),"actual phone map renderer is available before alley chase"): return false
	map_view.update_route()
	await capture_endpoint("alley-map")
	if not check(not map_view.route_points.is_empty() and not map_view.route_text.contains("无可行"),"phone map finds alley route"): return false
	var nav=c.handbook.navigation; var destination=c.handbook.destination()
	nav.waypoint(c,destination,c.map.to_local(p.global_position),c.targets[destination].global_position-c.ORIGIN)
	if not check(nav.native_reachable,"HUD route to the alley"): return false
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
	return check(not game.ui_block,"closing bypass map restores normal movement")

func maintenance_guidance() -> bool:
	if not await phone_app("地图"): return false
	var view
	for control in c.panel_body.find_children("*","Control",true,false):
		if control.get_script()==preload("res://scripts/campaign/phone_map.gd"): view=control; break
	if not check(is_instance_valid(view),"actual lower-bank phone map route renderer opens"): return false
	view.update_route()
	if not check(not view.route_points.is_empty() and not view.route_text.contains("无可行"),"actual phone finds route within bathroom bank"): return false
	var destination=c.handbook.destination()
	if not check(destination=="five_gate_breaker","actual maintenance map selects gate breaker"): return false
	var nav=c.handbook.navigation
	nav.waypoint(c,destination,p.global_position-c.ORIGIN,c.targets[destination].global_position-c.ORIGIN)
	if not check(nav.native_reachable and not nav.route.is_empty(),"actual HUD also directs along original sewer floor"): return false
	await capture_endpoint("gate-repair-map")
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
	return check(not game.ui_block,"closing lower-bank map restores physical controls")
func morning_radio_guidance() -> bool:
	if not await phone_app("地图"): return false
	var view
	for control in c.panel_body.find_children("*","Control",true,false):
		if control.get_script()==preload("res://scripts/campaign/phone_map.gd"): view=control; break
	if not check(is_instance_valid(view) and c.handbook.destination()=="pipe","actual dawn map selects radio transported to bathroom"): return false
	view.update_route()
	if not check(not view.route_points.is_empty() and not view.route_text.contains("无可行"),"actual dawn phone route reaches independently powered bathroom radio"): return false
	var nav=c.handbook.navigation
	nav.waypoint(c,"pipe",p.position-c.ORIGIN,c.targets.pipe.global_position-c.ORIGIN)
	if not check(nav.native_reachable and not nav.route.is_empty(),"actual dawn HUD uses same reachable radio location"): return false
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
	return check(not game.ui_block,"closing dawn map restores actual controls")
func train_guidance() -> bool:
	var plan=c.handbook.navigation
	# The station shares the home scene, not its charging pads. Use the
	# passenger's live handset for each map leg, even below the home reserve.
	var power=c.phone_power
	# Consume each displayed planner leg with real walking input before
	# reopening the phone. Never ask a staged map to predict all future legs.
	for leg in range(4):
		if not await open_carried_app("地图"): return false
		var profile=c.model.data.phone_profiles.get(c.member_tokens[p.peer_id],{})
		print("STATION_PHONE ",JSON.stringify({"leg":leg,"level":power.level(),"source":power.state().get("source","")}))
		var live=power.state()==profile and power.can_operate(p.peer_id) and power.level()>0.
		if not check(live and c.handbook.page=="map" and c.handbook.phone.needs_phone("map"),
			"station map uses the carried phone on its remaining charge"): return false
		var view
		for control in c.panel_body.find_children("*","Control",true,false):
			if control.get_script()==preload("res://scripts/campaign/phone_map.gd"): view=control; break
		if not check(is_instance_valid(view) and c.handbook.destination()=="five_evac_train","actual station phone map selects real train doorway"): return false
		view.update_route()
		var route=c.handbook.navigation_route()
		if not check(route.status=="ready" and not view.route_points.is_empty(),"actual phone planner supplies a reachable current station leg"): return false
		var goal: Vector3=route.goal
		var original=c.five_day.evacuation.route_waypoints("five_evac_train",p.global_position)
		print("STATION_LEG ",leg," start=",p.global_position," goal=",goal," authored=",original," cached_start=",c.handbook.map_route_cached_start)
		if not original.is_empty():
			if not check(goal.distance_to(original[0])<.1,"phone plan terminates at the current authored safe leg"): return false
		var view_path=view.route_points.duplicate()
		var body=p.global_position
		plan.waypoint(c,"five_evac_train",body-c.ORIGIN,point("train_door")-c.ORIGIN)
		if not check(plan.native_reachable and (plan.last_goal+c.ORIGIN).distance_to(goal)<.65,"HUD planner and phone agree on the safety waypoint"): return false
		await capture_endpoint("station-map-leg-%d"%leg)
		key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
		if not check(not game.ui_block,"closing train map restores actual movement"): return false
		if not route.staged: return true
		if not check(body.distance_to(goal)>.48,"staged map advances rather than pointing back to the player's occupied platform point"): return false
		for local in view_path:
			var at=c.map.to_global(local)
			if Vector2(p.position.x-at.x,p.position.z-at.z).length()<.37: continue
			if not check(at.y-c.ORIGIN.y> -10.33 and at.y-c.ORIGIN.y< -9.7,"next recommended waypoint stays on standing platform height"): return false
			if not await walk_line("walk real phone route across standing platform",at,false,.16): return false
		await capture_endpoint("station-actual-platform-leg-%d"%leg)
	return check(false,"authored station legs progress to the real carriage plate approach")
func clinic_guidance() -> bool:
	var expected=c.five_day.clinic.cart.global_position+Vector3(1.4,0,-.95)
	key(KEY_TAB); key(KEY_TAB,false); await step(3)
	if not check(c.panel.visible and c.modal_key=="handbook","actual carried phone opens for hospital trolley detour"): return false
	if not await ready_phone(): return false
	if not await phone_back_home(): return false
	var button: Button
	for candidate in c.panel_body.find_children("*","Button",true,false):
		if candidate.text=="地图": button=candidate; break
	if not check(is_instance_valid(button) and not button.disabled,"actual hospital phone exposes Map"): return false
	button.pressed.emit(); await step(3)
	var view
	for control in c.panel_body.find_children("*","Control",true,false):
		if control.get_script()==preload("res://scripts/campaign/phone_map.gd"): view=control; break
	if not check(is_instance_valid(view),"actual hospital map route renderer opens"): return false
	view.update_route()
	if not check(not view.route_points.is_empty() and Array(view.route_points).any(func(at):return c.map.to_global(at).distance_to(expected)<.35),"actual hospital map routes around delivered trolley"): return false
	var navigation=c.handbook.navigation; var destination=c.handbook.destination()
	navigation.waypoint(c,destination,c.map.to_local(p.global_position),c.targets[destination].global_position-c.ORIGIN)
	if not check(navigation.native_reachable and c.map.to_global(navigation.last_goal).distance_to(expected)<.1,"actual hospital HUD directs around delivered trolley"): return false
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
	return check(not game.ui_block,"closing hospital detour map restores movement")
func refuge_drink() -> bool:
	return await Survival.bottle(self,"original household refuge bottle",45)
func home_dispenser_drink() -> bool:
	if float(c.Nutrition.state(c.model.data,1).hydration)>40: return true
	var source=""
	for name in c.targets:
		if str(name).begins_with("water_HouseA_") and not c.Nutrition.drawn(c.model.data,1,name): source=name; break
	if source.is_empty():
		if c.five_day.preparation.reserve.total(c.model.data,"water")>Survival.reserve_for_care(self): return await Survival.bottle(self,"original remaining household bottle",40)
		if int(c.model.data.supplies.get("food",0))>0: return await preparation_meal()
		return check(float(c.Nutrition.state(c.model.data,1).hydration)>10,"actual hydration remains above critical level without additional carried supplies")
	var target=c.targets[source]
	var at=target.get_parent().to_global(target.get_meta("approach",target.position))
	if not await walk_target("original household dispenser before extended recovery",source,at): return false
	await aim(target)
	if not check(c.aim()==source,"normal ray selects actual household drinking dispenser"): return false
	c.actions.collect(source); var index=-1
	for i in c.actions.options.size():
		var option=c.actions.options[i]
		if option.action=="water_source" and option.value=="drink": index=i; break
	if not check(index>=0,"original dispenser offers normal Drink action"): return false
	var before=float(c.Nutrition.state(c.model.data,1).hydration)
	var stock=int(c.model.data.supplies.get("water",0)); var left=int(c.Nutrition.source(c.model.data,source).remaining)
	key(c.actions.KEYS[index]); key(c.actions.KEYS[index],false); await step(100)
	return check(c.Nutrition.drawn(c.model.data,1,source) and float(c.Nutrition.state(c.model.data,1).hydration)>=minf(100,before+45)-1 and int(c.Nutrition.source(c.model.data,source).remaining)==left-1 and int(c.model.data.supplies.get("water",0))==stock,"normal dispenser use restores hydration, consumes one source portion and preserves reserved bottles")
func drink_water(threshold: float=65) -> bool:
	if not await acknowledge_items(): return false
	var before=c.model.data.nutrition["1"].hydration
	if before>threshold: return true
	var stock=int(c.model.data.supplies.get("water",0))
	key(KEY_B); key(KEY_B,false); await step(3)
	if not check(c.handbook.page=="inventory" and c.panel.visible,"B opens actual backpack for survival preparation"): return false
	for slot in c.campaign_inventory.quick_buttons:
		if slot.item=="water": slot.pressed.emit(); await step(3); break
	var water_button: Button
	for slot in c.campaign_inventory.bag_buttons:
		if slot.item=="water": water_button=slot; break
	if not check(is_instance_valid(water_button),"actual stored drinking water appears in backpack"): return false
	water_button.pressed.emit(); await step(3)
	var use_button=c.handbook.phone.inventory_use
	if is_instance_valid(use_button) and use_button.disabled:
		if not check(not c.handbook.phone.context_use.visible and float(c.model.data.total_time)<float(c.nutrition_cooldowns.get(1,0)),"bag exposes no premature use shortcut while filling"): return false
		await capture_endpoint("finishing-fill")
		for frame in 150:
			if not use_button.disabled: break
			await step()
	if not check(is_instance_valid(use_button) and use_button.visible and not use_button.disabled,"water selection exposes actual Use button"): return false
	use_button.pressed.emit(); await step(125)
	print("CONTINUOUS_DRINK before=",before," after=",c.model.data.nutrition["1"].hydration," stock_before=",stock," stock_after=",c.model.data.supplies.get("water",0)," notice=",c.notice.text," personal=",p.inventory.counts)
	if not check(int(c.model.data.supplies.get("water",0))==stock-1 and c.model.data.nutrition["1"].hydration>=minf(100,before+45)-1,"normal inventory use consumes one bottle and restores hydration"): return false
	return await finish_portion("closing backpack restores movement after drinking")
func finish_portion(label: String) -> bool:
	# Accepted portions close the pack themselves; Escape here would open Pause.
	for i in 180:
		if not c.nutrition_view.effects.has(1): break
		await step()
	return check(not c.nutrition_view.effects.has(1) and not game.ui_block and not c.panel.visible and game.pointer.gameplay(),label)
func preparation_meal(item: String="food") -> bool:
	# Eat the existing stew before a long drive; preserve the two reserved
	# loaves and water bottles instead of silently replenishing them.
	# Finish every ordinary acquisition prompt before opening another panel.
	# Otherwise the next queued prompt correctly opens when the backpack closes.
	if not await acknowledge_items(): return false
	var n=c.model.data.nutrition["1"]
	if n.hunger>55 and n.hydration>45: return true
	# A hydration-only deficit does not need a meal if an original carried
	# bottle is available above the existing planned nursing reserve.
	# Use the ordinary inventory controls; never create supplies or needs.
	if item=="food" and n.hunger>55 and n.hydration<=45:
		if not await Survival.bottle(self,"original bottle before hydration-only meal",45,false): return false
		if n.hunger>55 and n.hydration>45: return true
	var before=n.duplicate(); var stock=int(c.model.data.supplies.get(item,0))
	key(KEY_B); key(KEY_B,false); await step(3)
	if not check(c.handbook.page=="inventory" and c.panel.visible,"actual backpack opens for meal before robot practice"): return false
	for slot in c.campaign_inventory.quick_buttons:
		if slot.item==item: slot.pressed.emit(); await step(3); break
	var meal: Button
	for slot in c.campaign_inventory.bag_buttons:
		if slot.item==item: meal=slot; break
	if not check(is_instance_valid(meal),"actual existing ration is available in backpack: "+item): return false
	meal.pressed.emit(); await step(3)
	var use_button=c.handbook.phone.inventory_use
	if not check(is_instance_valid(use_button) and use_button.visible and not use_button.disabled,"actual meal selection exposes Use button"): return false
	use_button.pressed.emit(); await step(125)
	var benefit=c.Nutrition.FOODS[item]
	if not check(int(c.model.data.supplies.get(item,0))==stock-1 and n.hunger>=minf(100,float(before.hunger)+float(benefit.hunger))-1 and n.hydration>=minf(100,float(before.hydration)+float(benefit.hydration))-1,"actual existing ration consumes one portion and applies its ordinary nutritional benefit: "+item): return false
	return await finish_portion("actual meal completes and backpack closes")
func inspect_clinic_grip():
	var clinic=c.five_day.clinic; var pivot=c.door_pivot(clinic.DOOR)
	var target=c.targets.five_medical_wheelchair
	var eye=p.global_position+Vector3.UP*1.5; var at=c.Reach.nearest(target,eye)
	var ray=PhysicsRayQueryParameters3D.create(eye,at,9); ray.exclude=[p.get_rid()]
	var hit=p.get_world_3d().direct_space_state.intersect_ray(ray)
	print("CLINIC_REACH eye=",eye-c.ORIGIN," at=",at-c.ORIGIN," target=",target.position," accessible=",c.Reach.accessible(p,target))
	if not hit.is_empty(): print("CLINIC_REACH_HIT ",hit.collider.get_path()," at=",hit.position-c.ORIGIN," normal=",hit.normal)
	print("CLINIC_DOOR pose=",pivot.global_transform," metadata=",pivot.get_meta_list())
	for mesh in pivot.find_children("*","MeshInstance3D",true,false):
		print("CLINIC_LEAF ",mesh.get_path()," local_bounds=",pivot.global_transform.affine_inverse()*mesh.global_transform*mesh.mesh.get_aabb()," world_bounds=",mesh.global_transform*mesh.mesh.get_aabb())
	for angle in [0.0,PI*.5,-PI*.5]:
		var pose=Transform3D(Basis(Vector3.UP,angle),pivot.position)
		for mesh in pivot.find_children("*","MeshInstance3D",true,false):
			print("CLINIC_SWING_CANDIDATE angle=",angle," bounds=",pivot.get_parent().global_transform*pose*pivot.global_transform.affine_inverse()*mesh.global_transform*mesh.mesh.get_aabb())
func inspect_station(station: String):
	var target=c.five_day.station_target(station)
	await aim(target)
	inspect_step(point(station))
	var eye=p.camera.global_position; var at=c.Reach.nearest(target,eye)
	var ray=PhysicsRayQueryParameters3D.create(eye,at,13); ray.exclude=[p.get_rid()]; ray.collide_with_areas=true
	var hit=p.get_world_3d().direct_space_state.intersect_ray(ray)
	print("STATION_DIAGNOSTIC key=",station," player=",p.position-c.ORIGIN," target=",target.global_position-c.ORIGIN," approach=",point(station)-c.ORIGIN," visible=",target.is_visible_in_tree()," layer=",target.collision_layer," aim=",c.aim()," reach=",c.Reach.accessible(p,target))
	if not hit.is_empty(): print("STATION_RAY collider=",hit.collider.get_path()," position=",hit.position-c.ORIGIN," normal=",hit.normal)
	if station=="blue_folder":
		var rig=c.wardrobe.cabinets.rig(c.five_day.underground.CABINET)
		print("STATION_CABINET rig=",rig.get_path()," origin=",rig.global_position-c.ORIGIN," size=",rig.size," target=",target.get_path()," open=",rig.opening," drawers=",rig.drawers.size()," metadata=",rig.get_meta_list())
		var mark=Marker3D.new(); game.add_child(mark)
		var samples=[target.global_position,c.Reach.nearest(target,p.camera.global_position),rig.to_global(Vector3(0,rig.size.y*.5,.075)),rig.to_global(Vector3(0,rig.size.y*.8,.075))]
		var selected=false
		for sample in samples:
			mark.global_position=sample; await aim(mark)
			var query=PhysicsRayQueryParameters3D.create(p.camera.global_position,p.camera.global_position-p.camera.global_basis.z*c.Reach.RANGE,13); query.exclude=[p.get_rid()]; query.collide_with_areas=true
			var result=p.get_world_3d().direct_space_state.intersect_ray(query)
			print("STATION_CABINET_AIM point=",sample-c.ORIGIN," actual=",c.aim()," pitch=",p.pitch," ray=",result.collider.get_path() if not result.is_empty() else "none"," hit=",result.position-c.ORIGIN if not result.is_empty() else Vector3.INF," reach2=",c.Reach.accessible(p,target,2.0))
			if c.aim()==c.five_day.underground.CABINET: selected=true; break
		mark.queue_free()
		if not check(selected,"actual ordinary ray can select original blueprint cabinet"): return
		key(KEY_E); key(KEY_E,false); await step(120)
		if not check(c.panel.visible and rig.opening>.9,"actual normal E opens original blueprint cabinet lower drawer"): return
		if not await actual_button("取出旧检修图纸"): return
		check(c.public.five_day.done.has("folder") and c.public.five_day.items.get("blueprint",false),"actual lower drawer supplies old blueprint through guarded production action")
		await capture_endpoint("blue-folder-extracted")
		if c.panel.visible: key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
		await save_checkpoint()
	if station=="five_evac_train":
		for z in [-71.5,-72.0,-73.0,-74.0,-75.0,-76.0]:
			for x in range(28,55,2):
				var probe=c.ORIGIN+Vector3(x,-9,z)
				var floor_hit=p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(probe,probe-Vector3.UP*11,9))
				print("STATION_FLOOR x=",x," z=",z," at=",floor_hit.position-c.ORIGIN if not floor_hit.is_empty() else Vector3.INF," body=",floor_hit.collider.get_path() if not floor_hit.is_empty() else "none")
		for mesh in c.map.get_node("Underground").find_children("*","MeshInstance3D",true,false):
			var bounds=mesh.global_transform*mesh.mesh.get_aabb(); bounds.position-=c.ORIGIN
			if bounds.intersects(AABB(Vector3(28,-11,-76),Vector3(27,2,6))): print("STATION_MESH ",mesh.get_path()," bounds=",bounds," visible=",mesh.is_visible_in_tree())
		# Read-only physics grid: X=20..54 by .5 m, Z=-70..-80 by .5 m.
		# No player placement; the real body only probes hypothetical poses.
		for z_index in 21:
			var z=-70.0-z_index*.5; var row=""
			for x_index in 69:
				var x=20.0+x_index*.5
				row+="." if c.five_day.evacuation.clear_landing(c.ORIGIN+Vector3(x,-10.05139,z)) else "#"
			print("STATION_STANDING_GRID z=",z," ",row)
	var parameters=NavigationPathQueryParameters3D.new(); parameters.map=c.map.get_node("Navigation").neighborhood_map; parameters.start_position=p.position; parameters.target_position=point(station); parameters.path_search_max_polygons=32768
	var path=c.five_day.underground.well.navigation_path(parameters)
	print("STATION_NAV points=",path.size()," start=",p.position-c.ORIGIN," goal=",point(station)-c.ORIGIN," tail=",path[-1]-c.ORIGIN if not path.is_empty() else Vector3.ZERO," maps=",NavigationServer3D.map_get_regions(parameters.map).size())
	print("STATION_CLOSEST goal=",NavigationServer3D.map_get_closest_point(parameters.map,point(station))-c.ORIGIN)
	if station=="living_window":
		var capsule=CapsuleShape3D.new(); capsule.radius=.3; capsule.height=1.74
		for x in [-10.2,-9.8,-9.4,-9.0,-8.6,-8.2]:
			for z in [-19.0,-18.6,-18.2,-17.8,-17.4]:
				var sample=c.ORIGIN+Vector3(x,.57,z)
				parameters.target_position=sample
				var route=c.five_day.underground.well.navigation_path(parameters)
				var query=PhysicsShapeQueryParameters3D.new(); query.shape=capsule; query.collision_mask=9; query.exclude=[p.get_rid()]; query.transform.origin=sample+Vector3.UP*.93
				var obstacles=p.get_world_3d().direct_space_state.intersect_shape(query,4)
				if not route.is_empty() and route[-1].distance_to(sample)<.3 and obstacles.is_empty():
					print("STATION_WINDOW_CANDIDATE ",sample-c.ORIGIN," range=",sample.distance_to(point(station)))
	for door in c.door_keys():
		if c.targets[door].global_position.distance_to(target.global_position)<6:
			print("STATION_NEAR_DOOR key=",door," target=",c.targets[door].global_position-c.ORIGIN," approach=",point(door)-c.ORIGIN," open=",c.model.flag(door+"_open"))
func create_game(): return preload("res://dev/qa_isolated_game.gd").new()
func run():
	var timing_mode=OS.get_environment("FLOOR_PROTOCOL_QA_TIMING")
	qa_timing=timing_mode if timing_mode in ["realtime",NATIVE_5X] else "accelerated"
	if qa_timing==NATIVE_5X and (Engine.time_scale!=5.0 or Engine.physics_ticks_per_second!=300):
		push_error("Native 5x requires the external 300 Hz player driver")
		quit(2); return
	root.unfocusable=true
	game=create_game(); game.name="FloorProtocol"
	game.qa_settings_path="user://qa-five-day-continuous-preferences.cfg"; root.add_child(game)
	if OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_MENU_START")=="1": current_scene=game
	await process_frame; await process_frame; c=game.campaign
	game.pointer=ReviewPointer.new(); game.pointer.game=game; game.pointer.focused=true
	var resume=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_RESUME")
	var menu_start=resume.is_empty() and OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_MENU_START")=="1"
	var failed_resume=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_FAILED")=="1"
	if not resume.is_empty():
		var prefix="continuous-failed-checkpoint-" if failed_resume else "continuous-checkpoint-"
		var saved_file=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_FILE")
		if saved_file.is_empty(): saved_file="res://qa/"+prefix+resume+".json"
		if not check(resume in ENDPOINTS and c.model.load_game(saved_file),"load actual continuous route checkpoint: "+saved_file): quit(1); return
		if OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_RETRY")=="1":
			c.model.restore_checkpoint()
			if not check(c.model.data.five_day.event==resume and not c.model.data.five_day.failed,"retry through the saved story checkpoint: "+resume): quit(1); return
		if resume=="E-02":
			# Freeze the actual checkpoint before setup advances the train clock.
			saved_junction=c.model.data.five_day.world.get("evacuation",{}).get("junction",{}).duplicate(true)
	elif not menu_start:
		c.model.begin_five_day(26141001)
	# Use a stable synthetic QA identity. Older actual checkpoints used the
	# ENet suite's synthetic identity; restore that exact token when it matches.
	var qa_token="qa-five-day-continuous-v6".sha256_text()
	var saved_members=c.model.data.get("members",{})
	if not resume.is_empty() and not saved_members.has(qa_token.sha256_text()):
		for count in [2,4,8]:
			for member in count:
				var candidate=("qa-original-evac-net-%s-%s"%[count,member]).sha256_text()
				if saved_members.has(candidate.sha256_text()): qa_token=candidate
	game.reconnect_token=qa_token; game.display_name="流程验收"
	# Loading reopens the user save during campaign setup. Concurrent QA runs
	# therefore need independent paths, including runs with the same endpoints.
	var result_name=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_RESULT").get_file().get_basename()
	c.model.save_path="user://qa-"+result_name+".json" if not result_name.is_empty() else "user://qa-five-day-continuous.json"
	var resume_members=c.model.data.get("members",{}).duplicate(true)
	experience_started_ms=Time.get_ticks_msec()
	if menu_start:
		# This SceneTree harness adds its isolated game manually, so _ready
		# runs before current_scene is assigned. Invoke the same menu startup
		# entry it would receive from the normal main-scene loader.
		if not game.campaign_loading.preloading and not game.campaign_loading.busy:
			game.campaign_loading.prime(game); game.campaign_loading.startup.call_deferred()
		var deadline=Time.get_ticks_msec()+30000
		while (not is_instance_valid(game.menu_stage) or not game.menu_stage.room_interactive()) and Time.get_ticks_msec()<deadline: await process_frame
		if not check(game.phase=="menu" and game.menu_stage.room_interactive(),"fresh run uses the actual interactive menu"): game.request_quit(); return
		game.menu_stage.choose("chair",game.hud)
		deadline=Time.get_ticks_msec()+180000
		while (not c.active or game.campaign_loading.busy) and Time.get_ticks_msec()<deadline: await process_frame
	else:
		c.model.save_game()
		await game.campaign_loading.begin(true)
	if not c.active or not is_instance_valid(game.local_player):
		check(false,"campaign loading produces a playable controller")
		game.queue_free(); await process_frame; quit(1); return
	game.set_process_input(false); game.set_process_unhandled_input(false); p=game.local_player
	game.pointer=ReviewPointer.new(); game.pointer.game=game; game.pointer.focused=true
	c.paused=false
	process_frame.connect(trace_experience)
	if qa_timing==NATIVE_5X:
		# Keep native physics through bootstrap, phone enrollment, waits
		# and captures. step() must never dispatch a second game tick.
		begin_route_scheduler()
	else:
		# Retain the original realtime bootstrap and legacy manual probes.
		game.set_process(false); game.set_physics_process(false); c.set_process(true)
		Engine.physics_ticks_per_second=60 if qa_timing=="realtime" else 300
		Engine.time_scale=1.0 if qa_timing=="realtime" else 5.0
	if c.public.five_day.event=="D5-01":
		print("TV_BOOTSTRAP_BEGIN active=",c.five_day.tv.cinema.active," sessions=",c.five_day.tv.cinema_sessions," body=",p.global_position," anchor=",c.five_day.tv.cinema.start_position," model_time=",c.public.total_time)
	print("CONTINUOUS_TIMING ",qa_timing," physics_ticks_per_second=",Engine.physics_ticks_per_second," time_scale=",Engine.time_scale)
	check(c.home_scene=="res://scenes/neighborhood/huaiyin_v6.scn" and current_endpoint()==("D1-01" if resume.is_empty() else resume),"fresh five-day save loads original completed map" if resume.is_empty() else "actual checkpoint restores expected event/stage with original completed home map")
	if not resume.is_empty():
		# attach_member restores the saved pose after two native physics syncs.
		# Loading completion can precede that coroutine; observe it before
		# asserting the pose instead of confusing the initial spawn with restore.
		await physics_frame; await physics_frame; await physics_frame
		var token=c.member_tokens.get(1,""); var saved=resume_members.get(token,{})
		if not check(saved.has("position") and saved.has("personal_inventory"),"loaded checkpoint contains the same host's actual pose and inventory"): quit(1); return
		var xyz=saved.position; var expected=Vector3(xyz[0],xyz[1],xyz[2])
		# The shot autosaves care, but doesn't replace a previous stage's
		# member pose. attach_member uses the real arrival spawn in that case.
		if resume=="safe_night" and saved.get("stage","")!=resume:
			expected=c.map.get_node("Spawn").global_position
		print("CONTINUOUS_RESTORE expected=",expected-c.ORIGIN," actual=",p.position-c.ORIGIN)
		if not check(p.position.distance_to(expected)<.65,"actual saved pose restores within collision-safe tolerance"): game.request_quit(); return
		print("CONTINUOUS_RESTORE_INVENTORY expected=",saved.personal_inventory," actual=",p.inventory.snapshot())
		if not check(p.inventory.counts==saved.personal_inventory.counts and p.inventory.equipped==saved.personal_inventory.equipped,"actual personal inventory and equipped item survive loading"): quit(1); return
		if resume=="D2-04": resume_alley_return()
	# Observe restoration before ordinary phone enrollment changes equipment.
	# The same original counts/equipped checks remain exact; no save is edited.
	await step(120)
	if c.public.five_day.event=="D5-01":
		print("TV_BOOTSTRAP_END active=",c.five_day.tv.cinema.active," sessions=",c.five_day.tv.cinema_sessions," body=",p.global_position," anchor=",c.five_day.tv.cinema.start_position," model_time=",c.public.total_time)
	if c.panel.visible and c.handbook.page in ["setup","lock"]:
		if not await ready_phone(): quit(1); return
		key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
	print("CONTINUOUS_START ",p.position-c.ORIGIN)
	if OS.get_environment("FLOOR_PROTOCOL_DOOR_INSPECT")=="1":
		for door in c.five_day.reinforcement.DOORS:
			var name=c.five_day.reinforcement.DOORS[door]; var pivot=c.door_pivot(name)
			print("ACTUAL_DOOR ",name," opening=",c.five_day.reinforcement.opening(door)," flag=",c.model.flag(name+"_open")," rotation=",pivot.rotation," metadata=",pivot.get_meta_list()," resident=",c.residential_life.resident_using_door(name))
		game.return_menu(); game.queue_free(); await process_frame; quit(); return
	if OS.get_environment("FLOOR_PROTOCOL_CLINIC_INSPECT")=="1":
		inspect_clinic_grip(); game.return_menu(); game.queue_free(); await process_frame; quit(); return
	if not OS.get_environment("FLOOR_PROTOCOL_STATION_INSPECT").is_empty():
		await inspect_station(OS.get_environment("FLOOR_PROTOCOL_STATION_INSPECT")); game.return_menu(); game.queue_free(); await process_frame; quit(0 if failures.is_empty() else 1); return
	if not await wait_actual_loading():
		game.return_menu(); game.queue_free(); await process_frame; quit(1); return
	if qa_timing!=NATIVE_5X: begin_route_scheduler()
	await route()
	if failures.is_empty() and c.public.stage=="morning" and wants_after("morning"): await morning_to_facility()
	Input.action_release("forward"); Input.action_release("sprint")
	if failures.is_empty() and OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_TASK_STOP").is_empty():
		check(current_endpoint()==OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_STOP"),"actual route reaches requested event/stage endpoint")
	if c.public.stage!="facility": await save_checkpoint()
	var response_result={}
	if failures.is_empty() and OS.get_environment("FLOOR_PROTOCOL_RESPONSE_PROBE")=="1":
		var response_probe=preload("res://dev/qa_actual_input_response.gd").new(); root.add_child(response_probe)
		response_result=await response_probe.run(self); response_probe.queue_free()
	await capture_endpoint()
	var result={"checks":checks,"failures":failures,"event":c.public.five_day.event,"stage":c.public.stage,"endpoint":current_endpoint(),"done":c.public.five_day.done,"history":c.public.five_day.history,"world":c.public.five_day.world,"journeys":journeys,"steps":steps,"stop_requested":OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_STOP"),"resume_checkpoint":resume,"failed_resume":failed_resume,"scope":"fresh save" if resume.is_empty() else "resume actual failed route's pause-menu save" if failed_resume else "resume actual pause-menu checkpoint from continuous route"}
	if resume=="safe_night": result.scope="resume actual host autosave from SAFE-07 sleep"
	result["stop_after_task"]=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_TASK_STOP")
	result["qa_timing"]=qa_timing
	if qa_timing==NATIVE_5X: result["qa_run"]=OS.get_environment("FP_ISOLATED_RUN")
	result["safe07"]=safe07_evidence
	result["safe07_voice_trace"]=safe07_voice_trace
	result["response_probe"]=response_result
	result["qa_scheduler"]=scheduler_diagnostic()
	if qa_timing==NATIVE_5X: physics_frame.disconnect(audit_native_tick)
	result["physics_ticks_per_second"]=Engine.physics_ticks_per_second
	result["time_scale"]=Engine.time_scale
	result["resume_file"]=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_FILE")
	result["survival_receipts"]=survival_receipts
	if not OS.get_cmdline_user_args().has("--skip-helper-digest"):
		result["survival_helper_sha256"]=FileAccess.get_sha256("res://dev/qa_survival_inputs.gd")
	result["experience_timeline"]=experience_timeline
	result["phone_openings"]=phone_open_count
	result["actual_menu_start"]=menu_start
	result["call_timings"]=call_timings
	result["call_skip_inputs"]=call_skip_inputs
	result["render_context"]={"gpu":RenderingServer.get_video_adapter_name(),"renderer":RenderingServer.get_current_rendering_method(),"viewport":str(root.size),"graphics_quality":game.graphics_quality,"max_fps":Engine.max_fps,"vsync":DisplayServer.window_get_vsync_mode(),"window_isolated":true,"scope":"Functional route context; offscreen automated run is not a foreground performance benchmark."}
	var own_result=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_RESULT")
	if own_result.is_empty(): FileAccess.open("res://qa/five-day-continuous.json",FileAccess.WRITE).store_string(JSON.stringify(result,"\t"))
	if not own_result.is_empty(): FileAccess.open(own_result,FileAccess.WRITE).store_string(JSON.stringify(result,"\t"))
	print("FIVE_DAY_CONTINUOUS ",checks," checks ",failures.size()," failures event=",c.public.five_day.event)
	game.request_quit()
