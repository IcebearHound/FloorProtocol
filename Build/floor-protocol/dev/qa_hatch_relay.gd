extends "res://dev/qa_five_day_continuous.gd"
## Two copies of the full game, same ENet path as a lobby Continue. No fake
## pawns, scripted clock, host-side teleport, inventory or pressure changes.
const Game=preload("res://dev/qa_isolated_game.gd")
const Pointer=preload("res://dev/pointer_phone_input.gd")
var host=false
var dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
var side=""
var port=0
var start=Time.get_ticks_msec()
var finished=false

# The native loop stays enabled on both peers. Feed each key only once;
# the shared D5 route normally dispatches directly into a suspended Game.
func key(code: int,pressed: bool=true,_poll: bool=false):
	var ev=InputEventKey.new()
	ev.physical_keycode=code; ev.keycode=code; ev.pressed=pressed
	Input.parse_input_event(ev); Input.flush_buffered_events()

func wants_after(_event: String) -> bool: return false

func capture_endpoint(tag: String="endpoint"):
	await shot(tag)

func wait_for(condition: Callable,label: String,seconds: float=120.) -> bool:
	var deadline=Time.get_ticks_msec()+int(seconds*1000)
	while not condition.call() and Time.get_ticks_msec()<deadline:
		if FileAccess.file_exists(dir.path_join("abort")): return check(false,"peer stopped: "+label)
		await process_frame
	if not condition.call():
		print("TIMEOUT ",game.phase," loading=",game.campaign_loading.busy," error=",game.network_error," roster=",game.roster.keys()," state=",c.active," failure=",c.failure," epoch=",c.session_clock_epoch)
	return check(condition.call(),label)

func write(name: String):
	FileAccess.open(dir.path_join(name),FileAccess.WRITE).store_string("ready")

func marked(name: String) -> bool:
	return FileAccess.file_exists(dir.path_join(name))

func shot(tag: String):
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dir.path_join(side+"-"+tag+".png"))

func run():
	native_route_scheduler=true
	var args=OS.get_cmdline_user_args()
	host="--relay-host" in args
	side="host" if host else "guest"
	port=int(OS.get_environment("FLOOR_RELAY_PORT"))
	if dir.is_empty() or not DirAccess.dir_exists_absolute(dir) or port<1024 or port>65535 or "--development" not in args or (not host and "--relay-guest" not in args) or FileAccess.file_exists("user://campaign-five-day-v2-dev.json"):
		quit(2); return
	root.unfocusable=true; root.position=Vector2i(-12000,-12000)
	Engine.max_fps=50
	game=Game.new(); game.name="FloorProtocol"; game.qa_settings_path="user://relay-"+side+".cfg"
	root.add_child(game)
	for i in 3: await process_frame
	game.pointer=Pointer.new()
	game.pointer.setup(game)
	game.reconnect_token=("qa-five-day-continuous-v6" if host else "qa-hatch-relay-client").sha256_text()
	game.display_name="林宁" if host else "路遥"
	c=game.campaign; c.model.save_path="user://relay-"+side+".json"
	if host: await owner_route()
	else: await guest_route()
	if not finished: await finish()

func finish():
	finished=true
	if not failures.is_empty():
		await shot("failed-check")
		write("abort")
	print("RELAY_END side=",side," checks=",checks," failures=",failures.size()," elapsed_ms=",Time.get_ticks_msec()-start)
	if game.phase!="menu": game.return_menu()
	await game.campaign_loading.drain_requests()
	for i in 3: await process_frame
	game.request_quit()

func ready() -> bool:
	return game.phase=="playing" and c.active and not c.receiving_boot and not game.campaign_loading.busy and is_instance_valid(game.local_player) and c.public.get("five_day",{}).get("event","")=="D5-06"

func team_ready() -> bool:
	return ready() and game.players.size()==2 and c.ready_peers.size()==1 and c.five_day.hatch_struggle.participants().size()==2

func at_hatch(tag: String):
	if not host:
		check(c.arrival_epoch==c.session_clock_epoch,"authoritative pose before curtain opens: "+tag)
		check(c.five_day.hatch_struggle.participants().size()==2,"crew roster current on first frame: "+tag)
	if "--prepared" in OS.get_cmdline_user_args():
		check(not game.campaign_loading.startup_package_path.is_empty() and c.map.get_meta("prepared_runtime_layout",false),"prepared street: "+tag)
		var sensor=c.handbook.phone.camera_app
		check(sensor.thermal_scene.prepared and sensor.source_roots[0]==c.map,"thermal scene on live map: "+tag)
	for i in 10: await physics_frame
	var f=c.public.five_day
	var me=game.local_player
	print("RELAY_SCENE ",tag," id=",me.peer_id," epoch=",c.session_clock_epoch," at=",me.position-c.ORIGIN," pressure=",f.pressure," grace=",f.grace," failed=",c.failure," members=",game.players.keys()," locked=",c.public.flags.get("five_bath_locked",false))
	check(c.Layout.in_bathroom(c,me.position),"local player inside locked refuge: "+tag)
	check(c.actions.hints("bath_door").is_empty(),"no false door command while bolted: "+tag)
	if host:
		for id in game.players:
			print("RELAY_BODY ",id," at=",game.players[id].position-c.ORIGIN)
			check(c.Layout.in_bathroom(c,game.players[id].position),"reachable in refuge on host: "+str(id))
	check(not me.downed and not c.failure and not game.ui_block and not c.panel.visible,"room playable: "+tag)
	check(c.hatch_meter.is_visible_in_tree() and not c.task_progress.visible and not c.task_progress_bar.visible,"live meter replaces text progress: "+tag)
	check(absf(c.five_day.underground.cover.rotation.z)<.35,"closed lid at entry: "+tag)
	await shot(tag)

func failure_roles():
	if not await wait_for(func():return c.five_day.underground.cover.rotation.z>.9,"cover breaks free on "+side,3.): return
	await create_timer(.55).timeout
	await shot("failure")
	var lesson=c.panel_body.find_child("HatchRetryRoles",true,false)
	check(is_instance_valid(lesson) and lesson.is_visible_in_tree() and lesson.title=="1 人踩住不松","both players see the correct co-op retry cue")

func enter():
	for pressed in [true,false]:
		var ev=InputEventKey.new()
		ev.physical_keycode=KEY_ENTER; ev.keycode=KEY_ENTER; ev.pressed=pressed
		root.push_input(ev,true)
	await process_frame

func press_pedal(tag: String) -> bool:
	# The guest physically turns, walks (if needed), and holds E through
	# the normal event loop. Never send a command on behalf of a player.
	var p=game.local_player
	game.pointer.engaged=true
	var target=c.targets.five_pressure_0
	var start_at=p.global_position
	var remaining=140
	while remaining>0 and p.global_position.distance_to(target.global_position)>1.05:
		look(p,target)
		Input.action_press("forward")
		await physics_frame
		remaining-=1
	Input.action_release("forward")
	for i in 10:
		look(p,target)
		await physics_frame
	print("RELAY_PEDAL ",tag," ray=",c.aim()," from=",start_at-c.ORIGIN," now=",p.global_position-c.ORIGIN," target=",target.global_position-c.ORIGIN," distance=",p.global_position.distance_to(target.global_position))
	if not check(c.aim()=="five_pressure_0" and p.global_position.distance_to(target.global_position)<1.35,"guest aims at reachable pedal "+tag):
		await shot(tag+"-miss"); return false
	e_key(true)
	var down=false
	for i in 300:
		var story=c.public.five_day
		if story.done.has("press") and int(story.world.hatch_struggle.get("pressed_pads",0))&1:
			down=true; break
		if c.failure or marked("abort"): break
		await physics_frame
	await shot(tag+"-down")
	var marks=c.objective_hud.get_parent().get_children().filter(func(node):return node.get_script()==preload("res://scripts/campaign/world_markers.gd"))
	check(marks.size()==1 and marks[0].marker_labels.is_empty(),"presser does not get a competing rod waypoint: "+tag)
	check(c.hatch_meter.pads==1 and c.hatch_meter.count==1 and not c.hatch_meter.stop,"server lights just this treadle: "+tag)
	return check(down,"guest sees host accept the held pedal "+tag)

func e_key(down: bool): key(KEY_E,down,true)

func look(p,target):
	var offset=target.global_position-p.camera.global_position
	var yaw=atan2(-offset.x,-offset.z)
	var pitch=atan2(offset.y,Vector2(offset.x,offset.z).length())
	p.apply_mouse_look(Vector2(wrapf(p.yaw-yaw,-PI,PI),p.pitch-pitch)/game.sensitivity)

func confirm_pressure(peer: int) -> bool:
	var h=c.five_day.hatch_struggle
	return c.public.five_day.done.has("press") and h.live(peer) and not h.state().stop and h.count()==1

func owner_route():
	var fixture=OS.get_environment("FLOOR_RELAY_SAVE")
	if not check(not fixture.is_empty() and c.model.load_game(fixture) and c.model.data.five_day.event=="D5-06" and c.model.data.checkpoint.five_day.event=="D5-06","actual continuous checkpoint and save"): return
	if not check(c.model.data.members.has(game.reconnect_token.sha256_text()) and c.model.save_game(),"isolated host copy retains original identity"): return
	game.listen_port=port
	# Use the existing local-only binding without enabling the eight-peer test.
	game.boot_args.append("--host-test"); game.host_game(); game.boot_args.remove_at(game.boot_args.size()-1)
	if not check(game.phase=="lobby","local lobby"): return
	write("lobby")
	if not await wait_for(func(): return game.roster.size()==2,"real client joined"): return
	await game.campaign_loading.begin(true)
	if not check(ready(),"lobby loaded D5-06"): return
	print("RELAY_START pressure=",c.public.five_day.pressure," grace=",c.public.five_day.grace)
	if not team_ready():
		await shot("arrival")
	if not await wait_for(team_ready,"guest ready after scene load"): return
	check(c.public.five_day.pressure==0 and c.public.five_day.grace>1.,"peer gets the opening grace with no loading damage")
	var peer=c.ready_peers.keys()[0]
	var identity=c.member_tokens[peer]
	var epoch=c.session_clock_epoch
	await at_hatch("loaded")
	if not await wait_for(func():return c.public.five_day.pressure>=72.,"exposed team comes under pressure",90.): return
	await shot("pressure")
	if not await wait_for(func():return c.failure,"pressure opens hatch",90.): return
	check(c.public.five_day.failure=="hatch" and c.modal_key=="failure","host has hatch failure")
	await failure_roles()
	if not await wait_for(func():return marked("witness"),"failure reaches guest",25.): return
	await enter()
	if not await wait_for(func():return team_ready() and c.session_clock_epoch>epoch and not c.failure,"room and both players ready after Enter",60.): return
	check(c.member_tokens.get(peer)==identity and c.public.five_day.done.is_empty() and not c.public.five_day.failed,"reset restores team without completing a task")
	await at_hatch("retry")
	if not await wait_for(func():return confirm_pressure(peer),"authority credits guest pressure after retry",16.): return
	await shot("team")
	check(c.five_day.hatch_struggle.hint("five_pressure_0").is_empty() and c.hatch_meter.pads==1,"occupied pad has no duplicate prompt on host")
	write("drop")
	if not await wait_for(func():return not game.players.has(peer) and not c.ready_peers.has(peer),"dropped peer released",30.): return
	for i in 6: await physics_frame
	var hatch=c.five_day.hatch_struggle
	check(hatch.count()==0 and int(hatch.state().pressed_pads)==0 and not hatch.state().stop and c.public.five_day.grace>0,"departure unloads only that pedal and buys recovery time")
	print("RELAY_DROP pressure=",c.public.five_day.pressure," grace=",c.public.five_day.grace)
	if not await wait_for(team_ready,"new peer ready after reconnect"): return
	var replacement=c.ready_peers.keys()[0]
	check(replacement!=peer and c.member_tokens.get(replacement)==identity,"new network id retains guest identity")
	await at_hatch("joined")
	if not await wait_for(func():return confirm_pressure(replacement),"new connection can press again",20.): return
	var before=c.public.five_day.pressure
	for i in 48: await physics_frame
	check(confirm_pressure(replacement) and (c.public.five_day.pressure<before or c.public.five_day.pressure==0),"reconnected player relieves pressure")
	await shot("recovered")
	check(c.hatch_meter.pads==1,"reconnected pedal credited on both screens")
	if not await wait_for(func():return marked("joined"),"guest saw restored room"): return
	# Keep the reconnected guest on the pedal while the host performs the
	# normal bar, pin, three-direction escape and latch route from this pose.
	p=game.local_player
	game.pointer.engaged=true
	var stock=int(c.public.five_day.world.reserve.goods.parts)
	await fifth_day_refuge_route()
	if not check(c.public.five_day.event=="D5-07" and not c.failure,"two connections reach medical care"): return
	await step(6)
	check(int(c.public.five_day.world.reserve.goods.parts)==stock-1,"only one pin consumed across the live retry")
	check(not c.hatch_meter.is_visible_in_tree(),"no pressure gauge in medical care")
	write("done")
	await wait_for(func():return game.roster.size()==1,"client leaves cleanly",30.)

func guest_route():
	if not await wait_for(func():return marked("lobby"),"host listening"): return
	var endpoint="127.0.0.1:"+str(port)
	game.join_game(endpoint)
	if not await wait_for(ready,"guest reaches D5-06 through lobby",180.): return
	var epoch=c.session_clock_epoch
	await at_hatch("loaded")
	if not await wait_for(func():return c.failure and c.modal_key=="failure","shared hatch failure",90.): return
	await failure_roles()
	await enter()
	check(c.failure and c.session_clock_epoch==epoch,"guest cannot retry for the host")
	write("witness")
	if not await wait_for(func():return ready() and not c.failure and c.session_clock_epoch>epoch,"received checkpoint restart"): return
	await at_hatch("retry")
	if not await press_pedal("retry"): return
	if not await wait_for(func():return marked("drop"),"ready for disconnect"): return
	game.return_menu()
	e_key(false)
	for i in 15: await process_frame
	game.join_game(endpoint)
	if not await wait_for(ready,"return through live admission",150.): return
	await at_hatch("joined")
	if not await press_pedal("joined"): return
	write("joined")
	if not await wait_for(func():return c.public.five_day.world.hatch_struggle.get("grabbed",false),"guest sees trapped host"): return
	await shot("holding")
	check(c.hatch_meter.pads==1 and c.hatch_meter.is_visible_in_tree() and c.public.five_day.injury.actor==1,"guest keeps live pedal while host struggles")
	if not await wait_for(func():return c.public.five_day.event=="D5-07","guest sees the latch and medical transition"): return
	e_key(false)
	await step(6)
	check(not c.hatch_meter.is_visible_in_tree() and not c.failure,"guest no longer sees a hatch prompt in medical care")
	check(c.aim()!="bath_door" and "开关门" not in c.prompt.text,"the locked door behind the guest cannot capture the released pedal")
	await shot("care")
	for i in 10:
		look(game.local_player,c.targets.bath_door)
		await physics_frame
	await process_frame
	check(c.Reach.accessible(game.local_player,c.targets.bath_door) and c.aim()!="bath_door" and "开关门" not in c.prompt.text,"a direct glance at the bolted door offers no action")
	await shot("bolted")
	await wait_for(func():return marked("done"),"both peers reached care")
