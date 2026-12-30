extends RefCounted
## A02's post and the notebook use the same evidence. Only the actor who
## can reach the real fitting may write it. Listening itself is transient:
## the network gets a clock and a peer, never a saved countdown or identity.
const Record=preload("res://scripts/campaign/meter_record.gd")
const Physical=preload("res://scripts/campaign/physical_items.gd")
const Pages=preload("res://scripts/campaign/night_pages.gd")
const Book=preload("res://scripts/campaign/night_book.gd")
const Watch=preload("res://scripts/campaign/carbon_cue.gd")
const Register=preload("res://scripts/campaign/water_register.gd")
const Slot=preload("res://scripts/campaign/carbon_slot.gd")
const MODAL="five_ledger"
const ACTION="five_letter"
var c
var slot
var meter
var cue
var page
var veil: ColorRect
var watch={}
var member=""
var pose=Vector3.ZERO
var reader_event=""
var sketch_reader=""
var shown=[]
var spot=""
var probe_at=0
var current_seed=null
var deadline=0
var heard=0
var latch=-1.
var phase=""
var stopping=false

func setup(world):
	c=world.c
	var pivot=c.door_pivot("home_door")
	var wall=c.map.get_node_or_null("Buildings/HouseA")
	if is_instance_valid(pivot) and pivot.has_node("Door"):
		slot=Slot.new(); slot.install(pivot)
	if is_instance_valid(wall):
		meter=Register.new(); meter.install(wall)
	if is_instance_valid(c.panel):
		cue=Watch.new()
		var screen=c.panel.get_parent()
		screen.add_child(cue)
		screen.move_child(cue,c.panel.get_index())

func restore():
	if slot!=null and is_instance_valid(slot.fitting): slot.fitting.free()
	if meter!=null and is_instance_valid(meter.assembly): meter.assembly.free()
	if is_instance_valid(cue): cue.queue_free()
	remove_veil()
	slot=null; meter=null; page=null; cue=null
	clear_watch()
	shown=[]; phase=""; spot=""; probe_at=0; current_seed=null
	deadline=0; latch=-1.; heard=0; stopping=false

func clear_watch():
	watch={}; member=""; reader_event=""; pose=Vector3.ZERO

func session() -> Dictionary:
	return watch if c.game.authority else c.public.get("slot_watch",{})

func listening() -> bool:
	return is_instance_valid(c) and is_instance_valid(c.game.local_player) and session().get("actor",0)==c.game.local_player.peer_id

func allowed(p,view: Dictionary) -> bool:
	if not Physical.live(p) or p.monitor or p.lift_riding or p.revive_target!=0: return false
	var id=p.peer_id
	if c.rides.riders.has(id) or c.fence_vault.sessions.has(id) or not c.furniture.session(id).is_empty(): return false
	var w=c.five_day
	var f=view.five_day
	if f.event=="D5-06" or f.get("failed",false) or w.pizza.seated(id) or w.night.quiet_hud(view) or w.evacuation.ride.active(view): return false
	if w.underground.lift.riders.has(id) or not w.camp.operating(id).is_empty(): return false
	for job in f.get("holds",{}).values():
		if int(job.get("actor",0))==id: return false
	return true

func can_read() -> bool:
	if not is_instance_valid(c) or not c.active or not c.five_day.enabled() or c.failure or c.paused or c.game.phase!="playing": return false
	var w=c.five_day
	if not c.actions.talking.is_empty() or c.life_view.sleeping or not c.camera_install.key.is_empty() or c.game.speech.is_open(): return false
	if c.survival.close_call.visible or w.medical_care.rest.sleeping() or w.preparation.reserve.packing.active(): return false
	return allowed(c.game.local_player,c.public)

static func waiting_for_visitor(f: Dictionary) -> bool:
	match str(f.event):
		"D1-03": return not f.done.has("window")
		"D2-01": return not f.done.has("receive")
		"D3-01": return not (f.done.has("close") or f.done.has("decline"))
		"D4-01": return not f.done.has("slit")
	return false

func target(place: String) -> Node3D:
	if place==Record.DOOR and slot!=null: return slot.fitting
	if place==Record.METER and meter!=null: return meter.assembly
	return null

func focused(p,view: Dictionary,place: String) -> bool:
	var station=target(place)
	if not is_instance_valid(station) or not Physical.live(p): return false
	var inside=place==Record.DOOR
	if p.global_position.distance_squared_to(station.global_position)>5.8: return false
	var eye=p.global_position+Vector3.UP*(1.04 if p.crouching else 1.64)
	if station.to_local(eye).z<=.125: return false
	if waiting_for_visitor(view.five_day): return false
	if inside and (view.flags.get("home_door_open",false) or absf(station.get_parent().rotation.y)>.042): return false
	if not allowed(p,view) or p.carrying_cargo() or c.Household.carrying(view,p.peer_id) or c.nutrition_view.effects.has(p.peer_id): return false
	var aim=station.to_global(Vector3(.0,-.025,.04) if inside else Vector3(.0,.0,.11))
	var vector=aim-eye
	if vector.length_squared()>(2.43 if inside else 3.42): return false
	var forward=Vector3.FORWARD.rotated(Vector3.RIGHT,p.pitch).rotated(Vector3.UP,p.yaw)
	if not forward.is_finite() or forward.dot(vector.normalized())<(.863 if inside else .912): return false
	var query=PhysicsRayQueryParameters3D.create(eye,aim-vector.normalized()*.045,1,[p.get_rid()])
	return p.get_world_3d().direct_space_state.intersect_ray(query).is_empty()

static func lit(p) -> bool:
	return p.flashlight and p.inventory.equipped=="flashlight"

func request(id: int,verb: String,value: String):
	var view=c.model.data
	var p=c.game.players.get(id)
	if not c.game.authority or not c.member_tokens.has(id) or view.stage!="home": return
	if verb=="stop" and int(watch.get("actor",0))==id:
		clear_watch(); c.sync_state(); return
	if not watch.is_empty() or verb=="heard" or not Record.accepts(view,verb,value): return
	if not focused(p,view,Record.place(Record.phase(view))): return
	if verb=="listen":
		if lit(p): return
		member=str(c.member_tokens[id]); reader_event=view.five_day.event
		pose=p.global_position
		watch={"actor":id,"at":float(view.total_time)}
		c.sync_state()
		return
	write(id,verb)

func write(id: int,verb: String):
	var view=c.model.data
	var fact=Record.receipt(view,verb)
	if fact.is_empty() or c.model.has_fact(fact[0]): return
	if verb=="strip":
		view.supplies.parts=int(view.supplies.get("parts",0))+1
		Physical.reconcile(c,id)
	c.model.fact(fact[0],fact[1],fact[2])
	c.model.record_activity(fact[1],fact[2],id,"home_door" if verb!="copy" else "A02")
	c.five_day.commit()
	if verb=="heard": c.send_message(id,"最后一下在身后。纸背透出了一行字。","activity")

func tick():
	if watch.is_empty(): return
	var view=c.model.data
	var id=int(watch.actor)
	var actor=c.game.players.get(id)
	var valid=c.member_tokens.get(id,"!") == member and view.five_day.event==reader_event and Record.accepts(view,"heard","")
	valid=valid and focused(actor,view,Record.DOOR) and not lit(actor) and actor.global_position.distance_squared_to(pose)<.015
	if not valid:
		clear_watch(); c.sync_state()
		if Physical.live(actor): c.send_message(id,"纸缩回去了。靠近投信口还可以再听。","activity")
		return
	if float(view.total_time)-float(watch.at)>=Record.DURATION:
		clear_watch()
		write(id,"heard")

func open(from_phone=false) -> bool:
	if not can_read(): return false
	if from_phone:
		if not c.panel.visible or c.modal_key!="handbook" or c.handbook.page!="tasks": return false
		c.close_panel()
	elif not c.game.pointer.gameplay() or c.game.ui_block: return false
	if listening():
		c.request(ACTION,"stop")
		return true
	# If J is advertised for the mail, open that insert even on a day
	# with a comparison sheet. Ordinary journal visits keep their default.
	var notice=from_phone or (is_instance_valid(cue) and cue.visible and cue.caption in [Record.marker("letter"),Record.marker("read")])
	c.open_panel(MODAL)
	if notice and is_instance_valid(page) and page.slip.get("state") in ["letter","read"]:
		page.choose_insert("slip")
	return true

func open_errand(id: String):
	if not can_read() or c.modal_key!="handbook" or c.handbook.page!="inventory" or not c.panel.visible: return
	c.close_panel()
	c.open_panel(MODAL)
	if not is_instance_valid(page): return
	for i in page.jobs.size():
		if page.jobs[i].id==id:
			if i!=page.job: page.move_job(i-page.job)
			return

func panel():
	var scroll=c.panel_body.get_parent()
	scroll.scroll_vertical=0
	veil=ColorRect.new(); veil.name="NotebookShade"; veil.color=Color("060e12a3")
	veil.mouse_filter=Control.MOUSE_FILTER_IGNORE
	c.panel.get_parent().add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.get_parent().move_child(veil,c.panel.get_index())
	sketch_reader=Pages.reader_for(c)
	page=Book.new(); c.panel_body.add_child(page)
	page.tree_exiting.connect(remove_veil)
	page.command.connect(command)
	shown=[]
	if is_instance_valid(cue): cue.until=0.
	refresh_book()

func remove_veil():
	if is_instance_valid(veil):
		veil.hide()
		veil.queue_free()
	veil=null

func key_input(event: InputEvent) -> bool:
	return is_instance_valid(page) and page.is_inside_tree() and page.key_input(event)

func refresh_book():
	if c.modal_key!=MODAL or not is_instance_valid(page) or not page.is_inside_tree(): return
	var data=c.public
	if not can_read():
		c.close_panel()
		return
	var p=c.game.local_player
	var state=Record.phase(data)
	var here=focused(p,data,Record.place(state)) and session().is_empty()
	var f=data.five_day
	var weather=c.five_day.rain.weather
	var signal_note=weather.across.caption if is_instance_valid(weather) and is_instance_valid(weather.across) else ""
	var signature=[state,signal_note,here,lit(p),int(data.get("revision",0)),Pages.live_key(f,sketch_reader),c.goal_text(),c.handbook.tracked_place,c.inquiry.key,c.inquiry.level,
		p.inventory.equipped,pages_minute(),c.phone_power.docked(),c.phone_power.dropped()]
	if signature!=shown:
		shown=signature
		var blocked=""
		if waiting_for_visitor(f) and not Record.place(state).is_empty(): blocked="先处理门口的来访"
		elif Record.place(state)==Record.DOOR and data.flags.get("home_door_open",false): blocked="回到屋里，先关好前门"
		elif not session().is_empty(): blocked="同伴正在门边听"
		var slip=Record.page(data,state,blocked)
		var entries=Pages.pages(data,signal_note,sketch_reader)
		if c.inquiry.current(data) and not entries.is_empty():
			entries.back()["inquiry"]=c.inquiry.key
			entries.back()["level"]=c.inquiry.level
		page.bind(entries,Pages.options(c),slip,here,not lit(p),not c.phone_power.docked() and not c.phone_power.dropped())
	if page.waiting and Time.get_ticks_msec()>deadline and state==page.slip.state:
		page.waiting=false
		c.message("联单没写上。靠近一些再试。",2.5,"activity")

func pages_minute() -> int:
	return Pages.Clock.minutes(c.public)

func command(verb: String,value: String):
	if c.modal_key!=MODAL or not c.panel.visible or not is_instance_valid(page): return
	var p=c.game.local_player
	match verb:
		"close": c.close_panel()
		"error": c.game.sound.ui("error")
		"turn":
			c.game.sound.ui("tab",&"inventory")
		"tick": c.game.sound.ui("tab")
		"inquiry":
			if not can_read() or not c.inquiry.current(c.public) or c.inquiry.key!=value: return
			if page.sheet().get("level",-1)!=c.inquiry.level or c.inquiry.level>=2: return
			c.inquiry.advance()
			c.game.sound.ui("tab",&"inventory")
			refresh_book()
		"phone":
			if not can_read(): return
			c.close_panel()
			c.handbook.open("home")
		"track","pack":
			if not can_read() or page.sheet().id!=c.public.five_day.event: return
			for work in Pages.options(c):
				if work.id!=value: continue
				if verb=="pack" and work.have:
					c.close_panel()
					c.handbook.phone.selected_item=work.gear
					c.handbook.open("inventory")
				elif verb=="track" and not work.route.is_empty():
					c.handbook.track_work(work)
					c.close_panel()
				return
		"take","copy","seal","strip","listen":
			var stamp=Record.phase(c.public)
			if not can_read() or page.slip.state!=stamp or not Record.accepts(c.public,verb,value) or not focused(p,c.public,Record.place(stamp)):
				page.waiting=false; shown=[]; refresh_book()
				return
			deadline=Time.get_ticks_msec()+2500
			if verb in ["listen","strip","seal"]: c.close_panel()
			c.request(ACTION,verb,value)
			if c.modal_key==MODAL: refresh_book()

func visuals(delta: float):
	if not is_instance_valid(c) or not is_instance_valid(c.game.local_player) or not is_instance_valid(cue): return
	var p=c.game.local_player
	var data=c.public
	var stamp=Record.phase(data)
	var clock=float(data.total_time)
	var now=Time.get_ticks_msec()
	if current_seed!=data.seed and meter!=null:
		current_seed=data.seed; meter.read(data)
	var using=session()
	var mine=int(using.get("actor",0))==p.peer_id
	var age=-1. if using.is_empty() else clampf(clock-float(using.at),0.,Record.DURATION)
	var local=slot!=null and is_instance_valid(slot.fitting) and p.global_position.distance_squared_to(slot.fitting.global_position)<21.
	if age>=0.:
		if mine and c.game.ui_block and not stopping:
			stopping=true; c.request(ACTION,"stop")
		if local: sound_on_pipe(age,float(using.at))
	else:
		latch=-1.; stopping=false
	if phase!=stamp or now>=probe_at:
		probe_at=now+(75 if local else 280)
		spot=Record.place(stamp)
		if not spot.is_empty() and not focused(p,data,spot): spot=""
		if c.modal_key==MODAL and c.panel.visible: refresh_book()
	if stamp!=phase and local and not phase.is_empty():
		if stamp in ["letter","read","listen","decide","carbon"]: c.game.sound.spatial("desk_paper",slot.fitting.global_position,-14)
		elif stamp in ["sealed","salvaged"]: c.game.sound.spatial("work",slot.fitting.global_position,-15)
	phase=stamp
	const Guard=preload("res://scripts/campaign/second_handle.gd")
	if data.five_day.event in ["D3-05","D4-02"] and Guard.collected(data) and not cue.get_meta("has_ticket",false):
		cue.set_meta("has_ticket",true)
		cue.stamp=stamp; cue.notify="东门纸牌"; cue.until=9.
	if meter!=null and local: meter.rotate_counter(clock)
	if slot!=null: slot.update(stamp,clock,age,delta,local)
	cue.present(c,stamp,not spot.is_empty(),age if local else -1.,mine,delta)

func sound_on_pipe(age: float,start: float):
	if start!=latch:
		heard=0; latch=start
	var root=slot.fitting
	while heard<Record.TAPS.size() and Record.TAPS[heard]<=age:
		var beat=heard; heard+=1
		if age-Record.TAPS[beat]>.42: continue
		if beat<3:
			c.game.sound.spatial("desk_knock",root.to_global(Vector3(.28,.08,-.47)),-10)
		elif beat<6:
			c.game.sound.spatial("door_knock",root.to_global(Vector3(-.27,.12,.25)),-12)
		else:
			var behind=root.to_global(Vector3(.14,.52,2.05))
			c.game.sound.spatial("door_knock",behind,-6)
			c.game.sound.spatial("five_reverse_breath",behind,-19)
