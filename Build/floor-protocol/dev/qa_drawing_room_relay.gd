extends "res://dev/qa_water_relay.gd"
## Real peer and owner on adjacent cushions. Use the same isolated
## household, lobby and physical-key path as a dispenser handoff.
const Suite=preload("res://scripts/campaign/drawing_room.gd")
const CORNER="furniture_a02_"+Suite.CORNER

func expected_event(): return "D1-01"

func play_scene():
	p=game.local_player
	game.pointer.engaged=true
	await step(30)
	if not await join_at("living"):return
	var home=c.map.get_node("Buildings/HouseA")
	var target=CORNER if host else CORNER+"_3"
	print("SEAT_PEER ",side," origin=",home.to_local(p.position)," target=",target)
	if not check(c.targets.has(target) and not c.targets.has("furniture_a02_"+Suite.CASE),"same seats, not the archive"):return
	if not host and not await wait_for(func():return c.furniture.session(1).get("key")==CORNER,"owner settled",65.):return
	var aisle=Vector3(3.236,.483,4.968) if host else Vector3(3.946,.484,5.401)
	if not await walk("reach the sofa",home.to_global(aisle)):return
	if not host:
		await point_at(c.targets[CORNER])
		print("OCCUPIED ",c.aim()," hint=",c.prompt.text)
		if not check(c.aim()==CORNER and not c.furniture.available(CORNER,c.public) and not "坐下" in c.prompt.text,"an occupied cushion has no sit key"):return
		await shot("neighbour")
	await point_at(c.targets[target])
	if not check(c.aim()==target and "坐下" in c.prompt.text,"choose own cushion"):return
	var exit_at=p.position
	await take()
	if not await wait_for(func():return c.furniture.session(p.peer_id).get("key")==target,"local pose accepted",8.):return
	if not await wait_for(func():return c.public.furniture_sessions.size()==2,"both cushions occupied",65.):return
	await step(70)
	if not check(p.collision_mask==0 and p.global_position.distance_to(c.furniture.furniture[target].point)<.04,"pose and authority agree"):return
	if not host:
		var actor=game.players[1].avatar
		var body=preload("res://scripts/cast.gd").posed_bounds(actor.model,home)
		print("SEATED_SURVEY ",actor.appearance," mesh=",body," floor=",Suite.FLOOR)
		check(absf(body.position.y-Suite.FLOOR)<.02,"the seated neighbour's shoes meet the rug")
	var axis=p.rotation.y
	p.screen_look(Vector2(.84/game.sensitivity,0.))
	await step(20)
	check(absf(angle_difference(axis,p.rotation.y))<.02 and absf(p.camera.rotation.y+.84)<.02,"turning the view never rotates the seated pair")
	await shot("seated")
	if not await join_at("watching"):return
	if not host:
		await take(KEY_SPACE)
	if not await wait_for(func():return c.public.furniture_sessions.size()==1 and not c.furniture.session(1).is_empty(),"guest alone leaves the sofa",10.):return
	if not await join_at("one-standing"):return
	if host:await take(KEY_ESCAPE)
	if not await wait_for(func():return c.public.furniture_sessions.is_empty(),"both seats released",10.):return
	await step(15)
	check(p.collision_mask==9 and p.position.distance_to(exit_at)<.26 and absf(p.position.y-exit_at.y)<.05,"each player returns to their own feet without jumping")
	check(c.furniture.available(CORNER,c.public) and c.furniture.available(CORNER+"_3",c.public),"both cushions can be used again")
	await join_at("stood")
