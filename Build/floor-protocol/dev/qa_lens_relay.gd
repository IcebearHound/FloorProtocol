extends "res://dev/qa_bedside_relay.gd"
## Real home network on battery power. One more head in stock on the isolated
## copy for the late resident; their room, placement and channel are not staged.
# Time the actual curtain and the interval between room activation and
# the reliable pose. Do not conflate those waits with visible play time.
var last_frame=0
var progress=""
var lobby_ticket=-1
func run():
	if "--profile-loading" in OS.get_cmdline_user_args(): process_frame.connect(profile_entry)
	await super.run()

func profile_entry():
	if not is_instance_valid(c) or not is_instance_valid(game) or finished: return
	var now=Time.get_ticks_msec()
	var loading=game.campaign_loading
	var label=[game.phase,loading.lobby_preparing,loading.caption.text if loading.busy else "",c.receiving_boot,c.arrival_epoch,c.ready_peers.size()]
	var next=str(label)
	if next!=progress or now-last_frame>=800:
		print("CURTAIN ",side," ",now-start," dt=",now-last_frame," ",progress," -> ",next)
		progress=next
	last_frame=now
func ready() -> bool:
	if not host and game.phase=="lobby" and game.campaign_loading.lobby_destination=="loading_home":
		if lobby_ticket<0: print("EARLY_STREET at_ms=",Time.get_ticks_msec()-start)
		lobby_ticket=game.campaign_loading.generation
	return super.ready()

func expected_event(): return "D4-02"

func owner_route():
	var file=OS.get_environment("FLOOR_RELAY_SAVE")
	if not check(c.model.load_game(file) and c.model.data.five_day.event==expected_event(),"real camera shift"): return
	var household=c.model.data
	if not check(household.five_day.done.has("alarm") and household.cameras.size()==5 and not household.cameras.has("room1") and household.supplies.get("camera",0)==0,"one bedroom and four existing lenses, no spare"): return
	# A previous street crew left its relay installed before this resident joined.
	household.cameras.post=household.cameras.yard.duplicate(true)
	household.supplies.camera=1
	if not check(household.members.has(game.reconnect_token.sha256_text()) and c.model.save_game(),"isolated copy with one spare"): return
	game.listen_port=port
	game.boot_args.append("--host-test"); game.host_game(); game.boot_args.remove_at(game.boot_args.size()-1)
	if not check(game.phase=="lobby","local lobby"): return
	write("lobby")
	if not await wait_for(func():return game.roster.size()==2,"new resident checks in"): return
	await game.campaign_loading.begin(true)
	if not await wait_for(func():return ready() and c.ready_peers.size()==1,"both inside",180.): return
	await play_scene()

func lens():
	return c.panel_body.find_child("Lens_room1",true,false)

func open_home() -> bool:
	if not c.panel.visible: await take(KEY_TAB)
	if not await ready_phone(): return false
	if c.handbook.page!="terminal" and not await actual_button("家庭"): return false
	if not await wait_for(func():return c.handbook.page=="terminal" and lens()!=null,"seven lenses on the same handset",8.): return false
	await step(21)
	var row=lens().get_parent()
	var first=row.get_child(0)
	var last=row.get_child(-1)
	var panel=c.panel.get_global_rect()
	var right=last.get_global_rect().end
	print("HOUSE_GRID ",side," ",panel," ",first.get_global_rect()," to ",last.get_global_rect())
	var labels={}
	for button in row.get_children():
		var short=button.status[1]
		if not check(not labels.has(short) and preload("res://scripts/registry_skin.gd").BODY.get_string_size(short,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x<button.size.x and button.accessibility_name.begins_with(c.Layout.camera_label(button.status[0])),"distinct readable lens: "+short): return false
		labels[short]=true
	return check(row.get_child_count()==7 and panel.has_point(first.get_global_rect().position) and panel.has_point(right) and not lens().status[2],"six cameras and one empty mount fit the phone")

func install_lens() -> bool:
	var target=c.targets.camera_room1
	var at=target.get_parent().to_global(target.get_meta("approach",target.position))
	if not await walk_target("new bedroom","camera_room1",at): return false
	await aim(target)
	if not check(c.aim()=="camera_room1","only this bedroom is targeted"): return false
	if p.inventory.equipped!="camera":
		await take()
		await step(37)
	if not check(p.inventory.equipped=="camera" and not c.public.cameras.has("room1"),"one camera in hand"): return false
	await take()
	if not check(c.camera_install.key=="camera_room1" and is_instance_valid(c.camera_install.preview),"preview opened"): return false
	await shot("preview")
	await take(KEY_ENTER)
	return await wait_for(func():return c.public.cameras.has("room1") and c.public.five_day.done.has("cameras"),"new room covered",6.)

func play_scene():
	p=game.local_player; game.pointer.engaged=true
	if "--prepared" in OS.get_cmdline_user_args():
		if not check(not game.campaign_loading.startup_package_path.is_empty() and c.map.get_meta("prepared_runtime_layout",false),"prepared street"): return
	if not host:
		check(lobby_ticket>=0 and lobby_ticket==game.campaign_loading.generation and game.campaign_loading.lobby_destination.is_empty(),"client starts the real street in the lobby and reuses it")
		check(c.arrival_epoch==c.session_clock_epoch,"playable only after receiving the new pose")
	print("RESIDENT_INDOOR ",side," at_ms=",Time.get_ticks_msec()-start)
	# A connected peer can still be compiling the indoor light pass.
	write(side+"-indoor")
	if not await wait_for(func():return marked(("guest" if host else "host")+"-indoor"),"both indoor lighting passes complete"): return
	if not await wait_for(func():return game.players.size()==2 and c.five_day.preparation.surveillance.required().has("room1"),"two assigned bedrooms",12.): return
	if not check(c.public.five_day.done.has("pickup") and c.public.five_day.world.preparation.backup_connected,"new occupant uses the existing supply and battery"): return
	if not await open_home(): return
	await shot("empty")
	if host:
		if not await opening_click(lens(),"mark new bedroom",lens): return
		if not check(not c.panel.visible and c.five_day.preparation.surveillance.guided_key()=="camera_room1","marking returns to the hall without installing"): return
	if not await join_at("marked"): return
	if host:
		if not await install_lens(): return
		check(c.model.data.supplies.get("camera",0)==0 and c.model.data.cameras.size()==7,"only one camera spent")
		await shot("installed")
	else:
		if not await wait_for(func():return is_instance_valid(lens()) and lens().status[3],"host installation lights the guest phone without a refresh",64.): return
		await step(4)
		await shot("live")
		if not await opening_click(lens(),"live south bedroom",lens): return
		if not await wait_for(func():return c.handbook.page=="monitor" and c.channel=="room1" and is_instance_valid(c.camera_feed) and c.camera_feed.texture==c.optical_views.room1.get_texture(),"guest watches the new physical lens",8.): return
		await shot("monitor")
	if not await join_at("witnessed"): return
	if host: check(not c.panel.visible,"guest opens no UI on the host")
	await step(19 if host else 3)
