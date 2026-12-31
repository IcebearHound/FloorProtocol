extends "res://dev/qa_close_call_enet.gd"
## Real ENet receipt and reliable rejoin snapshot. The walking-camera dwell
## and effects are exercised separately in qa_advert_gaze on the full street.
const Ads=preload("res://scripts/campaign/street_ads.gd")
const Gaze=preload("res://scripts/campaign/advert_gaze.gd")

func run():
	if not await connect_pair(): finish(); return
	var owner="b".repeat(64)
	host.member_tokens[1]="a".repeat(64)
	host.member_tokens[remote]=owner
	guest.arrival_epoch=guest.session_clock_epoch
	var signs=Node3D.new()
	signs.name="StreetAds"; host.map.add_child(signs)
	Ads.fit(signs,"Orange",Vector3.UP*1.64,0.,1.14,Ads.plate(Ads.TRADE,1))
	var actor=host.game.players[remote]
	var local=guest.game.local_player
	actor.position=Vector3.BACK*6.
	actor.yaw=0.; actor.pitch=0.
	guest.request("advert_seen","Orange")
	await sync(true)
	check(Gaze.receipts(host,remote).is_empty(),"a distant board cannot be claimed")
	actor.position=Vector3.BACK*2.
	actor.yaw=PI
	guest.request("advert_seen","Orange")
	await sync(true)
	check(Gaze.receipts(host,remote).is_empty(),"a supplied look cannot turn the server's body")
	actor.yaw=0.
	var wall=StaticBody3D.new()
	wall.process_mode=Node.PROCESS_MODE_ALWAYS
	host.map.add_child(wall)
	var shape=CollisionShape3D.new()
	shape.shape=BoxShape3D.new()
	wall.add_child(shape)
	wall.global_position=Vector3(0,1.64,1)
	await physics_frame
	guest.request("advert_seen","Orange")
	await sync(true)
	check(Gaze.receipts(host,remote).is_empty(),"cover prevents a contact receipt")
	wall.free()
	await physics_frame
	guest.request("advert_seen","Laundry")
	guest.request("advert_seen","unknown")
	guest.request("advert_seen","Orange")
	for i in 150:
		if not Gaze.receipts(host,remote).is_empty(): break
		await process_frame
	host.model.finish_hand()
	if not check(Gaze.receipts(host,remote)=={"Orange":true} and Gaze.receipts(host,1).is_empty(),"only the facing peer receives the real print"): finish(); return
	local.advert.reset(local,{})
	await sync(true)
	check(local.advert.seen=={"Orange":true} and not local.advert.active and not guest.public.has("advert_seen"),"a fresh player receives only a private memory, never a camera cut")
	host.member_tokens[remote]="c".repeat(64)
	local.advert.reset(local,{})
	await sync(true)
	check(local.advert.seen.is_empty(),"reused connection cannot inherit another resident's history")
	host.member_tokens[remote]=owner
	await sync(true)
	check(local.advert.seen=={"Orange":true} and not host.public.has("advert_seen"),"the returning resident gets the original memory")
	finish()
