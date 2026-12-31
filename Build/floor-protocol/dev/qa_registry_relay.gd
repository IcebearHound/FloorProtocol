extends "res://dev/qa_meter_relay.gd"
## Two separate ENet peers. Stage only positions on the surveyed lane.
## The joining resident carries, files and collects; the owner watches.
const Archive=preload("res://scripts/campaign/registry_job.gd")
const KEEP=Archive.KEEP
const ROOM=Archive.ROOM
const DESK=Archive.DESK
var collector_id=0
var app

func station(key_name: String,phase: String) -> bool:
	var area=c.targets[key_name]
	var goal=area.get_parent().to_global(area.get_meta("approach"))
	var base=c.ORIGIN+Vector3(22.2,.39,38.4)
	if host:
		for id in game.players:
			var pawn=game.players[id]
			var at=base if id==1 else goal
			pawn.global_position=at; pawn.velocity=Vector3.ZERO
			pawn.last_safe=at; pawn.target_pos=at; pawn.campaign_pose_history.clear()
			if id!=1: c._restore_pose.rpc_id(id,at)
	if not await wait_for(func():return p.global_position.distance_to(base if host else goal)<.35,"at "+phase,15.): return false
	await step(20)
	await point_at(area)
	print("NEGATIVE ",side," ",phase," ",p.global_position-c.ORIGIN," ",c.aim()," ",c.prompt.text," hand=",p.inventory.equipped)
	if not host and not check(c.aim()==key_name,"on-site guest ray: "+phase): return false
	if not await join_at("ready-"+phase): return false
	if host and not await wait_for(func():return Archive.Shift.aimed(game.players[collector_id],area,4.6),"host has guest's ray "+phase,8.): return false
	return await join_at(phase)

func at_step(n: int) -> bool:
	return await wait_for(func():return Archive.state(c.public).get("step",-1)==n,"both see handoff step "+str(n),12.)

func play_scene():
	p=game.local_player; game.pointer.engaged=true
	await step(30)
	if not await join_at("greet"): return
	collector_id=int(game.players.keys().filter(func(i):return i!=1)[0])
	app=c.campaign_inventory.Catalog
	var payout=c.social.cents()
	var n=app.amount(c.public,collector_id,"medicine")
	var original=app.amount(c.public,1,"medicine")
	if not await station(KEEP,"brief"): return
	if not host: c.request("civic_visit",c.State.Civic.visit_request(c.public,Archive.NAME),KEEP)
	if not await at_step(0): return
	if not await station(ROOM,"pick"): return
	if not host: await take()
	if not await at_step(1): return
	if not check(app.amount(c.public,collector_id,Archive.FILE)==1 and app.amount(c.public,1,Archive.FILE)==0,"a single case on the collector"): return
	if not await station(DESK,"tray"): return
	if not host:
		c.request("civic_work",DESK,DESK)
		await step(25)
		check(Archive.state(c.public).step==1,"a case in the bag is not a case in hand")
		await take()
	if not await wait_for(func():return game.players[collector_id].inventory.equipped==Archive.FILE,"case equipped on both ends",12.): return
	await step(56)
	if not await join_at("carrying"): return
	if not host: await take()
	if not await at_step(2): return
	if not await wait_for(func():return game.players[collector_id].inventory.equipped=="none","empty hand on both ends",12.): return
	check(app.amount(c.public,collector_id,Archive.FILE)==0,"guest no longer owns a physical case")
	if not await station(ROOM,"proof"): return
	if host:
		c.request(Archive.ACTION,"205,236,725,233",ROOM)
		check(not Archive.proven(c.public),"cannot file valid crops from the street")
	else:
		c.request(Archive.ACTION,"205,236,201,261",ROOM)
		await step(20)
		check(not Archive.proven(c.public),"cannot file one face twice")
	if not await join_at("two-crops"): return
	if not host: c.request(Archive.ACTION,"725,232,204,235",ROOM)
	if not await wait_for(func():return Archive.proven(c.public),"proof in both records",10.): return
	if not await station(KEEP,"fee"): return
	if not host: c.request("civic_visit",c.State.Civic.visit_request(c.public,Archive.NAME),KEEP)
	if not await wait_for(func():return Archive.state(c.public).paid,"receipt on two clients",12.): return
	if not host: c.request("civic_visit",Archive.NAME,KEEP)
	await step(40)
	print("NEGATIVE wallet ",payout," -> ",c.social.cents())
	check(c.social.cents()==payout+(0 if host else 12000),"only the guest receives the 8 yuan fee and 112 yuan subsidy once")
	check(app.amount(c.public,collector_id,"medicine")==n+1 and app.amount(c.public,1,"medicine")==original,"one dose belongs to the guest")
	if host:
		var from_disk=c.State.new()
		check(from_disk.load_game(c.model.save_path) and not from_disk.loaded_backup and Archive.proven(from_disk.data) and Archive.state(from_disk.data).paid,"archive and receipt persisted")
		check(Archive.Shift.owned(from_disk.data,collector_id).get("medicine",0)==n+1,"first saved receipt has the correct owner")
	await join_at("filed")
