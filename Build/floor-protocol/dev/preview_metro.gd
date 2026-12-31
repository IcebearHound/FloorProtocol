extends Node
## Enter the actual campaign map, with an isolated profile supplied by Start-MetroPreview.
## No menu, release scene or player's campaign file is changed.

const Items=preload("res://scripts/campaign/physical_items.gd")
const Line=preload("res://scripts/campaign/night_junction.gd")

func _ready():
	var profile=OS.get_environment("APPDATA").replace("\\","/").simplify_path()
	var isolated=profile.contains("/FloorProtocol-prepare-user-") and OS.get_user_data_dir().simplify_path().begins_with(profile+"/")
	if not isolated or OS.get_environment("FLOOR_PROTOCOL_METRO_PREVIEW") not in ["Dawn","Arrival","Facility"]:
		push_error("Run Tools/game/Start-MetroPreview.ps1 to get a temporary profile.")
		get_tree().quit(2)
		return
	get_parent().completed.connect(enter)

func enter(game):
	reparent(game)
	if "--preview-skip" in OS.get_cmdline_user_args():
		# -CheckSkip uses an unfocusable QA window, never the desktop keyboard.
		game.pointer=preload("res://dev/pointer_phone_input.gd").new()
		game.pointer.setup(game)
	var c=game.campaign
	game.campaign_loading.select_save_path("user://metro-preview.json")
	var facility=OS.get_environment("FLOOR_PROTOCOL_METRO_PREVIEW")=="Facility"
	if facility:
		c.model.begin_five_day(909147)
		c.model.transition("facility")
		if not c.model.save_game():
			push_error(c.model.error)
			get_tree().quit(2)
			return
	await game.campaign_loading.begin(facility)
	# Entering the facility retires the residential map (c.active is false).
	var ready_for_stage=game.guidance.campaign_facility() if facility else c.active
	if game.phase!="playing" or not ready_for_stage:
		if "--preview-check" in OS.get_cmdline_user_args():
			push_error("Failed to start campaign stage: "+game.phase+" "+c.model.error)
			get_tree().quit(2)
		return
	if facility:
		game.state.campaign_route="maintenance"
		c.model.data.route="maintenance"
		game.subway.begin()
		get_window().title="本层须知 · 设施撤离 · 末班列车（临时体验）"
	else:
		place_at_dawn(c)
		get_window().title="本层须知 · 五日末 · 槐荫里站 → SAFE-07（临时体验）"
		if OS.get_environment("FLOOR_PROTOCOL_METRO_PREVIEW")=="Arrival":
			place_at_gate(c)
			if "--preview-check" in OS.get_cmdline_user_args(): await verify_arrival(game)
			return
	if "--preview-check" in OS.get_cmdline_user_args():
		await verify(game,facility)

func place_at_dawn(c):
	var w=c.five_day
	var f=c.model.data.five_day
	var token=c.member_tokens[1]
	var who={"id":1,"token":token}
	# The resident has crossed the bridge with the same case and medical record.
	f.world.actors={}
	f.injury={"actor":1,"token":token,"time":90,"part":"前臂","treated":true}
	c.State.FiveDay.apply_effects(c.model,"D5-07","record",who)
	Items.effect(w,"D5-07","record",1)
	f.items.blueprint=true
	f.items.plate_rubbing=true
	f.items.well_tools=true
	f.world.well_tools={"mode":"stored","progress":1.0,"holder":0,"token":"","blocked":false}
	var reserve=w.preparation.reserve.state()
	reserve.gear.well_tools=true
	reserve.gear.blueprint=true
	reserve.gear.plate_rubbing=true
	reserve.radio_cell=true
	reserve.goods.water=2
	var tunnel=w.underground.state()
	tunnel.metro_power=true
	tunnel.metro_latched=true
	tunnel.gates.municipal=0.0
	tunnel.gates.metro=0.0
	c.State.FiveDay.apply_effects(c.model,"E-01","radio",who)
	c.State.FiveDay.enter(c.model,"E-02")
	w.initialize_event()
	var route=w.evacuation.route
	var s=route.state()
	route.ensure_gate_roster(s)
	s.gate_secured=true
	s.crossings[token]=3
	s.gate_passed[token]=true
	# The station binding is resolved against the public event, not the model.
	c.public=c.model.public_view()
	var at=w.approach("station_receiver")+Vector3(-2.85,0,-1.37)
	var pos=at-c.ORIGIN+Vector3.UP*.65
	s.cargo={"mode":"held","holder":token,"position":[pos.x,pos.y,pos.z],"crossed":true}
	c.rehouse_player(1,at)
	var p=c.game.local_player
	var direction=c.targets.five_evac_receiver.global_position+Vector3.RIGHT*.75-at
	p.yaw=atan2(-direction.x,-direction.z)
	p.rotation.y=p.yaw
	p.pitch=.017
	Items.reconcile(c,1)
	c.public=c.model.public_view()
	c.equip_owned_item(1,"evac_toolbox")
	w.update_visuals(0)

func place_at_gate(c):
	# One passenger has just walked through the correct gate. Leave the
	# receipt shot, its acknowledgement and all of intake to the campaign.
	var f=c.model.data.five_day
	var e=c.five_day.evacuation
	for key in ["batch","route","answer","terminal","medical","train","board"]: f.done[key]=true
	var ride=e.state()
	ride.pa_announced=true
	ride.ride_seconds=e.Departure.DURATION
	e.sound_boarded=true; e.sound_departed=true
	for key in ["train","medical","board"]: e.effect("E-02",key,1)
	preload("res://dev/qa_night_trip.gd").after_consultation(ride)
	e.initialize()
	var j=ride.junction
	while Line.train(j)!=Line.SAFE: j.wave+=1
	# This fixture starts after a solo rescue. Cross the same latch as the
	# game; a fabricated SAFE row alone is deliberately no longer enough.
	var token=c.member_tokens[1]
	Line.first_stops(j,ride.manifest)
	Line.resume_trip(j,token,j.turnback.cue)
	j.people[token].age=Line.GRAB
	Line.advance_car(j,token)
	Line.escaped(j,token)
	j.people[token].d=2.91
	Line.pull(j,token)
	Line.tick_lock(j,Line.LIFT)
	j.people[token].d=Line.PASSAGE
	Line.through_lock(j,token)
	var cursor=0
	while Line.stop(j,cursor)!=Line.SAFE: cursor+=1
	Line.start(j,c.member_tokens[1],cursor,Line.SAFE)
	c.public=c.model.public_view()
	e.restore_passenger(1)
	Items.reconcile(c,1)
	c.public=c.model.public_view()
	c.five_day.update_visuals(0)

var last_sample=0
var sample_phase=""

func profile_seam(label: String):
	var now=Time.get_ticks_msec()
	if last_sample and now-last_sample>160:
		print("ARRIVAL_SEAM ",sample_phase," -> ",label," ms=",now-last_sample," nodes=",get_tree().get_node_count())
	sample_phase=label
	last_sample=now

func verify_arrival(game):
	var c=game.campaign
	var before=weakref(c.map)
	var loader=game.campaign_loading
	var ok=c.five_day.evacuation.all_aboard() and c.model.valid(c.model.data)
	print("ARRIVAL_BOARD aboard=",c.five_day.evacuation.all_aboard()," valid=",c.model.valid(c.model.data))
	var start=Time.get_ticks_msec()
	var last=start
	var longest=0
	var crossing=0
	var covered=false
	var revealed=false
	var last_frame=-1.
	var frames=0
	var gap=0
	var latched_at=0
	var projection_at=0
	var graphics=DisplayServer.get_name()!="headless"
	var early=graphics and "--preview-skip" in OS.get_cmdline_user_args()
	var held_at=0
	var skipped_at=0
	var take_pictures=graphics and "--captures" in OS.get_cmdline_user_args() and OS.has_environment("FLOOR_PROTOCOL_QA_DIR")
	var marks=[2.1,9.98,26.8,33.,37.1,44.,45.25,45.625,45.8,46.12,46.83]
	var movie_time=-1.
	var profile=graphics and "--profile-loading" in OS.get_cmdline_user_args()
	if profile:
		get_tree().physics_frame.connect(profile_seam.bind("physics"))
		RenderingServer.frame_pre_draw.connect(profile_seam.bind("draw"))
		RenderingServer.frame_post_draw.connect(profile_seam.bind("present"))
	while c.map_kind=="home" or loader.busy:
		await get_tree().process_frame
		if profile: profile_seam("process")
		var now=Time.get_ticks_msec()
		var film=loader.arrival_film
		if is_instance_valid(film):
			if c.map_kind=="home" and film.is_visible_in_tree() and film.aperture<=.001: covered=true
			if loader.busy:
				if not latched_at: latched_at=last
				longest=maxi(longest,now-last)
				if now-last>180: print("ARRIVAL_GAP ms=",now-last," phase=",film.phase," position=",film.position_s)
				if film.phase==film.SHOWING and film.has_picture():
					if movie_time<0.:
						movie_time=c.public.total_time
						projection_at=now
					if last_frame>.04: gap=maxi(gap,now-last)
					ok=ok and (not before.get_ref() or not before.get_ref().is_inside_tree())
					ok=ok and movie_time==c.public.total_time and film.player.bus==&"Voice" and film.serial=="S-"+str(c.public.code)
					if int(film.position_s*24)>int(last_frame*24): frames+=1
					last_frame=film.position_s
					if take_pictures and not marks.is_empty() and last_frame>marks[0]:
						arrival_still("frame-"+str(marks.pop_front()))
					if early and not held_at and last_frame>1.:
						held_at=Time.get_ticks_msec()
						get_viewport().push_input(preload("res://dev/pointer_phone_input.gd").field_event(KEY_SPACE),true)
						ok=ok and not film.skipped
				if early and film.skipped and not skipped_at:
					skipped_at=now
					ok=ok and held_at>0 and now-held_at>=1000 and loader.busy
					get_viewport().push_input(preload("res://dev/pointer_phone_input.gd").field_event(KEY_SPACE,false),true)
				if film.phase==film.REVEAL and film.aperture>.3 and not revealed:
					revealed=true
					if take_pictures: arrival_still("reveal")
		last=now
		if loader.busy:
			crossing+=1
			ok=ok and game.ui_block and loader.visible
		if now-start>180000: ok=false; break
	if profile:
		get_tree().physics_frame.disconnect(profile_seam.bind("physics"))
		RenderingServer.frame_pre_draw.disconnect(profile_seam.bind("draw"))
		RenderingServer.frame_post_draw.disconnect(profile_seam.bind("present"))
	await get_tree().process_frame
	await get_tree().physics_frame
	if graphics:
		var end=skipped_at>0 if early else frames>100 and last_frame>preload("res://scripts/campaign/safe07_film.gd").LENGTH-.8
		# A complete file is not a working transition if a frame sticks on
		# screen. The seven-second brake cue starts four seconds before arrival.
		var lead=projection_at-latched_at
		var reel=covered and revealed and end and projection_at>0 and lead<4000 and gap<1000
		print("ARRIVAL_FILM ok=",reel," pre_roll=",covered," reveal=",revealed," seconds=",last_frame," frames=",frames," lead_ms=",lead," max_frame_ms=",gap," after_skip_ms=",Time.get_ticks_msec()-skipped_at if early else 0)
		ok=ok and reel and not is_instance_valid(loader.arrival_film)
		if take_pictures: await arrival_still("landing")
	else: ok=ok and crossing==0
	var snapshot=c.State.new()
	var saved=snapshot.load_game(c.model.save_path) and snapshot.data.stage=="intake"
	var ride=c.public.five_day.world.evacuation
	ok=ok and ride.arrived and Line.projected(ride.junction,ride.manifest) and game.local_player.rail_phase==""
	print("ARRIVAL_STATE cover=",ok," saved=",saved," old=",before.get_ref()!=null," target=",c.targets.has("register")," ready=",c.safe07.enabled()," block=",game.ui_block," traversing=",game.local_player.traversing," goal=",c.safe_guidance().key," phone=",c.campaign_inventory.contents().get("phone")," cargo=",c.public.flags.get("custody_receipt",false)," history=",c.public.five_day.history.count("E-02"))
	ok=ok and saved
	ok=ok and not before.get_ref() and c.map_kind=="intake" and c.safe07.enabled() and c.targets.has("register")
	ok=ok and not loader.visible and not game.ui_block and not game.local_player.traversing
	ok=ok and c.safe_guidance().key=="register" and c.campaign_inventory.contents().get("phone")==1
	ok=ok and c.public.flags.get("custody_receipt",false) and c.public.five_day.history.count("E-02")==1
	c.update_stage()
	ok=ok and not loader.busy
	print("ARRIVAL_HANDOFF ok=",ok," ms=",Time.get_ticks_msec()-start," longest_ms=",longest," covered_frames=",crossing)
	if ok: print("METRO_PREVIEW_OK")
	else: push_error("Train failed to deliver the resident to reception")
	game.request_quit()

func arrival_still(tag: String):
	await RenderingServer.frame_post_draw
	var path=OS.get_environment("FLOOR_PROTOCOL_QA_DIR").path_join("arrival-"+tag+".png")
	get_viewport().get_texture().get_image().save_png(path)

func verify(game,facility: bool):
	while game.campaign_loading.busy: await get_tree().process_frame
	await get_tree().create_timer(2.5).timeout
	var c=game.campaign
	var ok=game.phase=="playing" and not game.ui_block and not c.failure
	if facility:
		ok=ok and game.subway.enabled and game.state.metro.has("escort")
	else:
		var w=c.five_day
		print("METRO_POSE ",game.local_player.position-c.ORIGIN," UI=",game.ui_block," cargo=",w.evacuation.route.carrying(c.public,1)," valid=",c.model.valid(c.model.data))
		ok=ok and c.public.five_day.event=="E-02" and w.evacuation.route.carrying(c.public,1) and c.model.valid(c.model.data)
		ok=ok and game.local_player.position.distance_to(w.approach("station_receiver"))<3.2
		var owned=Items.owned(c.public,1)
		for item in ["blueprint","plate_rubbing","medical_record","evac_toolbox"]:
			ok=ok and owned.get(item,0)==1
		ok=ok and game.local_player.inventory.equipped=="evac_toolbox"
	if DisplayServer.get_name()!="headless" and OS.has_environment("FLOOR_PROTOCOL_QA_DIR"):
		await RenderingServer.frame_post_draw
		var path=OS.get_environment("FLOOR_PROTOCOL_QA_DIR").path_join("preview.png")
		ok=get_viewport().get_texture().get_image().save_png(path)==OK and ok
	if ok and not facility and "--preview-release" in OS.get_cmdline_user_args():
		ok=await preload("res://dev/qa_platform_release.gd").new().run(game)
	elif ok and not facility:
		# Exercise the live first check only in the throwaway automated run.
		var w=c.five_day
		c.rehouse_player(1,w.approach("station_receiver"))
		await get_tree().physics_frame
		await get_tree().physics_frame
		w.transact(1,"five_act","E-02/batch","station_receiver")
		ok=c.public.five_day.done.has("batch") and w.evacuation.route.carrying(c.public,1)
	if ok and "--preview-sightlines" in OS.get_cmdline_user_args():
		ok=await preload("res://dev/qa_metro_sightlines.gd").new().run(game)
	if ok: print("METRO_PREVIEW_OK")
	else: push_error("Metro preview did not reach a playable station")
	game.request_quit()
