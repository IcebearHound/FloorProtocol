extends "res://dev/qa_close_call_enet.gd"
## Production SceneMultiplayer snapshots. The guest never sends a copy,
## a collision result, an unlock or a victim ID; the server derives all four.
const Places=preload("res://dev/guest_cases.gd")
var w
var walker
var local_body
var f

func advance(n: int=1):
	for i in n:
		host.model.data.total_time+=.05
		f.event_seconds+=.05
		w.air.other.tick(w,.05)

func prepare(key: String):
	w.air.other.reset()
	w.Rules.enter(host.model,key)
	f=host.model.data.five_day
	walker.position=host.ORIGIN
	walker.pitch=0.
	walker.yaw=0.
	local_body.position=host.ORIGIN+Vector3(-3.,0,1.2)
	local_body.pitch=0.
	local_body.yaw=0.
	for player in [local_body,walker]:
		player.inventory.equipped="none"
		player.crouching=false
		player.downed=false
		player.flashlight=false
	host.public=host.model.public_view()

func send_view(covered: bool,why: String):
	# Exercise the real guest pose channel, not a host-side busy override.
	var actor=guest.game.local_player
	actor.position=walker.position; actor.yaw=walker.yaw; actor.pitch=walker.pitch
	await physics_frame
	var before=walker.remote_walk.tick
	guest.send_pose(actor)
	for i in 120:
		await process_frame
		if walker.remote_walk.tick>before: break
	host.refresh_field_focus()
	check(walker.remote_walk.tick>before and walker.focus_blocked==covered,why)

func extension():
	prepare("D1-04")
	f.done.incoming=true
	var door=Node3D.new()
	w.root.add_child(door)
	host.door_nodes.home_door=door
	var leaf=MeshInstance3D.new()
	leaf.name="Door"
	leaf.mesh=BoxMesh.new()
	leaf.mesh.size=Vector3(.97,2.17,.036)
	door.add_child(leaf)
	leaf.position.y=1.1
	walker.position=host.ORIGIN+Vector3(.5,0,-2.5)
	local_body.position=host.ORIGIN+Vector3(-.5,0,-2.5)
	local_body.yaw=PI
	walker.yaw=PI
	var floor_body=StaticBody3D.new()
	floor_body.process_mode=Node.PROCESS_MODE_ALWAYS
	host.map.add_child(floor_body)
	floor_body.global_position=walker.position+Vector3.DOWN*.1
	var slab=CollisionShape3D.new()
	slab.shape=BoxShape3D.new()
	slab.shape.size=Vector3(3.,.2,3.)
	floor_body.add_child(slab)
	await physics_frame
	host.game.ui_block=true
	guest.game.ui_block=true
	await send_view(true,"guest phone covers the last accepted direction")
	advance(16)
	check(w.air.other.snapshot().is_empty(),"two open phones cannot start the extension")
	guest.game.ui_block=false
	guest.game.local_player.inventory.bag_open=true
	await send_view(true,"the guest's private bag also blocks the shared sighting")
	guest.game.local_player.inventory.bag_open=false
	await send_view(false,"closing the bag returns the guest's focus")
	walker.trail_accepted_at=Time.get_ticks_msec()*.001-.6
	host.refresh_field_focus()
	advance(16)
	check(walker.focus_blocked and w.air.other.snapshot().is_empty(),"silence expires the sightline without turning the guest")
	host.game.ui_block=false
	await send_view(false,"a fresh accepted view rejoins the observation")
	advance(17)
	var stage=w.air.other.stage
	if not check(is_instance_valid(stage) and stage.witnesses==2,"two pairs of eyes on the same leaf"): return
	host.game.engaged=false
	walker.yaw=0.
	advance(13)
	check(stage.witnesses==0 and stage.away==0.,"lost focus is not the last witness turning away")
	guest.game.engaged=false
	await send_view(true,"unfocused client reports a covered view")
	var radio=preload("res://scripts/campaign/five_day_refuge_radio.gd").new()
	radio.c=host
	check(not radio.standby_caption_available(1) and not radio.standby_caption_available(remote),"neither unfocused window can read the standby caption")
	advance(12)
	check(stage.away==0.,"two covered players cannot advance the door")
	host.game.engaged=true
	guest.game.engaged=true
	walker.yaw=PI
	await send_view(false,"both windows regain gameplay without a false turn")
	check(radio.standby_caption_available(1) and radio.standby_caption_available(remote),"the caption is readable again on both peers")
	floor_body.queue_free()
	advance(1)
	check(stage.shared.depth==0,"returning focus does not cause a jump")
	for p in [walker,local_body]:
		p.yaw=0.
		advance(15)
		p.yaw=PI
		advance(11)
		await sync()
		check(guest.public.inbreath.guest.view.depth==0,"taking turns holds it still")
	walker.yaw=0.
	local_body.yaw=0.
	advance(11)
	walker.yaw=PI
	advance(1)
	await sync()
	check(guest.public.inbreath.guest.view.depth==1,"the last pair blinked, the first to return reveals it")
	door.rotation.y=.28
	advance(2)
	await sync()
	check(not guest.public.inbreath.has("guest"),"even a partially opened leaf ends the extension")
	host.door_nodes.erase("home_door")
	door.queue_free()

func exposure():
	prepare("D2-01")
	f.done.receive=true
	advance()
	for i in 43:
		walker.position.z-=.086
		advance()
	var stage=w.air.other.stage
	if not check(is_instance_valid(stage) and stage.shared.get("walker")==remote,"moving guest leaves the negative"): return
	await sync(true)
	var row=guest.public.inbreath.guest.view
	check(row.pos.distance_to(walker.position)>2.4 and row.pos.distance_to(host.ORIGIN)<1.16,"delayed owner position sent to peer")
	check(stage.sees_body(1,row) and not stage.sees_body(remote,row),"witness sees a body, copied walker only a trail")
	check(not str(guest.public.inbreath).contains(host.member_tokens[remote]),"no membership secret in live effect")
	var dest=row.pos+Vector3.UP*1.05
	Places.aim(walker,dest-stage.eye(walker))
	local_body.yaw=PI
	advance(23)
	check(stage.shared.end<0. and not host.model.has_fact("five_exposure"),"one gaze cannot finish a paired witness")
	Places.aim(local_body,stage.shared.pos+Vector3.UP*1.05-stage.eye(local_body))
	Places.aim(walker,stage.shared.pos+Vector3.UP*1.05-stage.eye(walker))
	local_body.inventory.bag_open=true
	advance(17)
	check(stage.shared.paired and stage.shared.end<0.,"the other player's open bag is not a departure or a sighting")
	local_body.inventory.bag_open=false
	advance(17)
	await sync()
	var shown=guest.public.inbreath.guest.view
	check(shown.met and shown.end>=0. and stage.sees_body(remote,shown),"both eyes force the same exposure")
	check(host.model.has_fact("five_exposure") and host.game.players.size()==2,"one record, no extra roster member")
	advance(39)
	await sync()
	check(not guest.public.inbreath.has("guest"),"dry footprint and network record both retired")

func collar():
	prepare("D3-01")
	f.done.ask=true
	local_body.position=host.ORIGIN+Vector3(0,0,4.)
	host.model.data.supplies.flashlight=2
	Places.Items.reconcile(host,1)
	host.public=host.model.public_view()
	local_body.inventory.equipped="flashlight"
	advance(28)
	var stage=w.air.other.stage
	if not check(is_instance_valid(stage) and stage.shared.get("id")==remote,"nearest threshold body carries the passenger"): return
	await sync(true)
	var row=guest.public.inbreath.guest.view
	check(stage.first_person(remote,row) and not stage.first_person(1,row),"different first person symptoms for one shared state")
	Places.aim(local_body,stage.shoulder(walker)-stage.eye(local_body))
	advance(29)
	check(stage.shared.struggle==0.,"an unequipped or dark lamp cannot shed it")
	local_body.flashlight=true
	if not check(local_body.effective_flashlight(),"a held, charged lamp"): return
	var wall=StaticBody3D.new()
	wall.process_mode=Node.PROCESS_MODE_ALWAYS
	host.map.add_child(wall)
	wall.position=host.ORIGIN+Vector3(0,1.3,2.)
	var sheet=CollisionShape3D.new()
	sheet.shape=BoxShape3D.new()
	sheet.shape.size=Vector3(4.,3.,.1)
	wall.add_child(sheet)
	await physics_frame
	await physics_frame
	advance(30)
	check(stage.shared.struggle==0. and stage.shared.fall<0.,"a solid leaf blocks borrowed light")
	wall.queue_free()
	await physics_frame
	await physics_frame
	host.game.hud.rules_visible=true
	advance(26)
	check(stage.shared.struggle==0. and stage.shared.fall<0.,"reading rules cannot hold a lamp on the passenger")
	host.game.hud.rules_visible=false
	advance(12)
	await sync()
	check(guest.public.inbreath.guest.view.struggle>.35 and guest.public.inbreath.guest.view.torch==1,"the held beam reaches the guest")
	local_body.yaw=PI
	advance(12)
	check(stage.shared.struggle==0.,"looking away breaks the beam")
	Places.aim(local_body,stage.shoulder(walker)-stage.eye(local_body))
	advance(24)
	await sync()
	check(stage.shared.fall>=0. and guest.public.inbreath.guest.view.fall>=0. and host.model.has_fact("five_hitcher"),"recovered using another person's flashlight")
	check(not walker.restrained() and walker.health==100 and local_body.health==100,"the passenger is not a stealth damage source")
	advance(80)
	await sync()
	check(not guest.public.inbreath.has("guest"),"the floor is clear on both peers")

func lost_owner():
	prepare("D3-01")
	f.done.ask=true
	host.model.data.evidence.erase("five_hitcher")
	advance(36)
	var old=host.member_tokens[remote]
	host.member_tokens[remote]="next-resident".repeat(5)
	advance()
	check(w.air.snapshot().get("guest",{}).is_empty(),"reused peer id cannot inherit a passenger")
	host.member_tokens[remote]=old
	advance(1)
	host.game.players.erase(remote)
	advance(1)
	check(not w.air.snapshot().has("guest"),"disconnect removes the private view")
	host.game.players[remote]=walker
	advance(2)
	walker.downed=true
	advance()
	check(not w.air.snapshot().has("guest") and not walker.restrained(),"incapacitation relinquishes the shoulder")
	walker.downed=false
	advance()
	walker.perch.other=1
	local_body.perch.other=remote
	advance(3)
	check(not w.air.snapshot().has("guest"),"a teammate already occupies these shoulders")
	walker.perch.other=0
	local_body.perch.other=0

func run():
	if not await connect_pair(): finish(); return
	w=host.five_day
	guest.arrival_epoch=guest.session_clock_epoch
	host.model.data.total_time=65.
	for c in [host,guest]:
		c.five_day.root=Node3D.new()
		c.map.add_child(c.five_day.root)
		c.five_day.root.position=c.ORIGIN
		c.targets.home_door=Node3D.new()
		c.five_day.root.add_child(c.targets.home_door)
		c.member_tokens[1]="a".repeat(64)
		c.member_tokens[remote]="b".repeat(64)
	walker=host.game.players[remote]
	local_body=host.game.local_player
	await extension()
	await exposure()
	await collar()
	lost_owner()
	w.air.reset()
	print("PLUS_ENET ",checks," failures=",failed)
	if failed.is_empty(): print("PLUS_OK")
	finish()
