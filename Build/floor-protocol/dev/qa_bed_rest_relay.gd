extends "res://dev/qa_bedside_relay.gd"
## Two fresh games over loopback. Only seed the completed evening chores
## and positions. All bed and phone actions travel through normal input.
func expected_event(): return "D1-01"

func owner_route():
	game.listen_port=port
	game.boot_args.append("--host-test"); game.host_game(); game.boot_args.remove_at(game.boot_args.size()-1)
	if not check(game.phase=="lobby","loopback host"): return
	write("lobby")
	if not await wait_for(func(): return game.roster.size()==2,"second resident joined"): return
	await game.campaign_loading.begin(false)
	if not await wait_for(func():return ready() and c.ready_peers.size()==1,"loaded on both peers",300.): return
	await play_scene()

func guest_route():
	if not await wait_for(func():return marked("lobby"),"local server"): return
	game.join_game("127.0.0.1:"+str(port))
	if not await wait_for(ready,"guest loaded",360.): return
	await play_scene()

func phone_lit(device) -> bool:
	if DisplayServer.get_name()=="headless": return true
	# The counter is a separate label. Sample the glass itself while the
	# handset moves, not just the presence of the score or the phone mesh.
	for i in 18:
		await RenderingServer.frame_post_draw
		if not is_instance_valid(device): return false
		var frame=root.get_texture().get_image()
		var scale=Vector2(frame.get_size())/root.get_visible_rect().size
		var at=Vector2i(p.camera.unproject_position(device.global_position)*scale)
		if not Rect2i(Vector2i.ZERO,frame.get_size()).has_point(at) or frame.get_pixelv(at).g<.1: return false
	return true

func play_scene():
	p=game.local_player
	game.pointer.engaged=true
	if not await join_at("ready"): return
	var friend=game.multiplayer.get_peers()[0] if host else p.peer_id
	var sleep=c.five_day.preparation.sleep
	if host:
		c.State.FiveDay.enter(c.model,"D1-05")
		c.public=c.model.public_view()
		c.five_day.initialize_event()
		var f=c.model.data.five_day
		for task in c.State.FiveDay.current(c.model.data).tasks:
			if task.id!="rest": f.done[task.id]=true
		c.five_day.set_door("home_door",false)
		for id in game.players:
			var bed=sleep.target(id)
			c.rehouse_player(id,bed.get_parent().to_global(bed.get_meta("approach",bed.position)))
		c.five_day.commit()
	if not await wait_for(func():return c.public.five_day.event=="D1-05" and c.Reach.accessible(p,sleep.target(p.peer_id)),"beside assigned bed",18.): return
	await step(22)
	await point_at(sleep.target(p.peer_id))
	var place=c.furniture.assigned(p.peer_id)
	print("AT_BED ",side," ",place," ",c.aim()," ",c.prompt.text," pos ",p.global_position-c.ORIGIN)
	if not check(c.furniture.furniture.get(c.aim(),{}).get("key","")==c.furniture.furniture[place].key,"physical mattress under crosshair"): return
	if not await join_at("at-bed"): return
	if not host: await take()
	if not await wait_for(func(): return c.furniture.session(friend).get("night","")=="D1-05","only guest has climbed into bed",8.): return
	var other=game.players[friend]
	if not await wait_for(func():return is_instance_valid(other.equipment.rest_motion) and is_instance_valid(other.equipment.rest_motion.phone),"waiting handset visible on both peers",9.): return
	if not check(not c.life_view.sleeping and c.furniture.session(1).is_empty(),"standing host does not count"): return
	if not host:
		var device=c.furniture.handset()
		if not await wait_for(func():return other.equipment.rest_motion.reading>.99 and "1/2" in c.prompt.text,"first-person controls and occupancy",8.): return
		if not check("上床" in c.objective.text and not "自己" in c.objective.text,"bedside goal no longer sends this player to bed"):return
		if not check(await phone_lit(device),"the tower stays visible while the phone moves"):return
		await shot("waiting")
		await take(KEY_F)
		check(device.score==1 and not c.life_view.sleeping,"guest can play without advancing the night")
		await shot("stack")
	if not await join_at("play"):return
	if not host: await take(KEY_SPACE)
	if not await wait_for(func():return c.furniture.session(friend).is_empty() and other.collision_mask==9,"standing revokes consent",10.):return
	if not await join_at("left"):return
	if host: await take()
	if not await wait_for(func():return c.furniture.session(1).get("night","")=="D1-05","host settles separately",9.): return
	await step(130)
	if not check(not c.life_view.sleeping and c.public.five_day.event=="D1-05","no stale guest vote"):return
	if host:
		await take(KEY_TAB)
		if not check(c.panel.visible and c.modal_key=="handbook" and not c.paused,"can read messages while waiting"):return
		await shot("messages")
	if not await join_at("last"):return
	if not host:
		await point_at(sleep.target(friend))
		await take(KEY_E)
	if not await wait_for(func():return c.life_view.sleeping and c.public.sleep_scene.get("beds",{}).size()==2,"one sleep shot after both are in bed",12.): return
	if not check(not c.panel.visible and c.public.furniture_sessions.is_empty(),"sleep closes the phone on both clients"):return
	await step(88)
	var here=game.players[1].avatar; var there=other.avatar
	if not check(here.global_basis.z.y>.98 and there.global_basis.z.y>.98 and here.global_basis.y.dot(there.global_basis.y)<-.98,"both on their backs at opposite headboards"): return
	if not await wait_for(func():return not c.life_view.sleeping and c.public.five_day.event=="D2-01","one shared morning",14.): return
	await step(20)
	await shot("awake")
	check(not "已上床" in c.prompt.text and not "叠一层" in c.prompt.text,"old phone controls dismissed")
	check(p.camera.current and p.collision_mask==9 and p.equipment.rest_motion==null and not p.avatar.top_level and c.furniture.session(p.peer_id).is_empty(),"local camera, hands and collision restored")
	await join_at("awake")
