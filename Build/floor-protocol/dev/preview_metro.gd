extends Node
## Enter the actual campaign map, with an isolated profile supplied by Start-MetroPreview.
## No menu, release scene or player's campaign file is changed.

const Items=preload("res://scripts/campaign/physical_items.gd")

func _ready():
	var profile=OS.get_environment("APPDATA").replace("\\","/").simplify_path()
	var isolated=profile.contains("/FloorProtocol-prepare-user-") and OS.get_user_data_dir().simplify_path().begins_with(profile+"/")
	if not isolated or OS.get_environment("FLOOR_PROTOCOL_METRO_PREVIEW") not in ["Dawn","Facility"]:
		push_error("Run Tools/game/Start-MetroPreview.ps1 to get a temporary profile.")
		get_tree().quit(2)
		return
	get_parent().completed.connect(enter)

func enter(game):
	reparent(game)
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
