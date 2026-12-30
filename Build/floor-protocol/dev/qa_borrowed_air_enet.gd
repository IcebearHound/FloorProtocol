extends "res://dev/qa_close_call_enet.gd"
## A real guest chooses all three slots via the normal campaign request RPC.
## Two concurrent door rooms. Credits belong to stable residents, never
## the number that happens to own a connection on the following snapshot.
const Items=preload("res://scripts/campaign/physical_items.gd")
const Rhythm=preload("res://scripts/campaign/drum_rhythm.gd")
const Stage=preload("res://scripts/campaign/drum_descent.gd")

func run():
	if not await connect_pair(): finish(); return
	var w=host.five_day
	var mirror=guest.five_day.air
	var f=host.model.data.five_day
	var a=host.game.local_player
	var b=host.game.players[remote]
	var g=guest.game.local_player
	guest.arrival_epoch=guest.session_clock_epoch
	w.laundry.w=w; w.laundry.c=host
	var first="a".repeat(64)
	var second="b".repeat(64)
	host.member_tokens[1]=first; host.member_tokens[remote]=second
	Items.reconcile(host)
	for trial in 4:
		var t=100.+30.*trial
		host.model.data.total_time=t
		w.Rules.enter(host.model,"D2-02")
		f.world.erase("backwash")
		f.done={"ticket":true,"load":true,"cloth":true}
		f.world.laundry={"taken":{},"collected":true,"latched":false,"ready_at":t}
		for token in [first,second]: Items.bag(host.model.data,token).erase("returned_coat")
		w.air.start(w,remote)
		await sync(true)
		if not check(g.submerged and b.submerged and not a.submerged and mirror.dip.dry==w.air.drums[remote].dry and w.air.dip.is_empty(),"just the guest fell"): finish(); return
		check(not f.world.has("inbreath") and not f.world.has("dip"),"there is no pending seizure in the save")
		var start=b.position
		var room=w.air.drums[remote]
		w.air.start(w,1)
		check(not a.submerged and w.air.drums.size()==1,"one physical mouth during the pull")
		w.air.choose(w,remote,"0")
		check(room.choice==-1,"the collection key cannot also answer")
		if trial==3:
			host.member_tokens[remote]="c".repeat(64)
			w.air.tick(w,.1)
			await sync(true)
			check(not g.submerged and not b.submerged and f.world.laundry.taken.is_empty(),"change of identity cancels a live grab without credit")
			host.member_tokens[remote]=second
			w.air.start(w,remote)
			await sync(true)
			w.air.reset()
			await sync(true)
			check(not b.submerged and not g.restrained() and mirror.occupant==null,"reset releases a remote body without consequence")
			break
		w.air.tick(w,Stage.FALL+.15)
		await sync()
		host.perform(a.peer_id,"five_return","1","")
		host.perform(remote,"five_return","3","")
		host.paused=true
		host.perform(remote,"five_return","0","")
		host.paused=false
		check(room.choice==-1,"only a real owner can answer an open, unpaused door")
		w.air.start(w,1)
		await sync(true)
		check(w.air.drums.size()==2 and w.air.occupant==a and mirror.occupant==g and mirror.dip.t>w.air.dip.t,"overlap after intake, independent clocks")
		var hp=b.health
		if trial<2:
			var answer=(int(mirror.dip.dry)+trial)%3
			var axis=InputEventJoypadMotion.new()
			axis.axis=JOY_AXIS_LEFT_X; axis.axis_value=1.
			mirror.input(guest,axis)
			mirror.input(guest,axis)
			check(mirror.desired==2,"one step per stick deflection")
			for j in 2-answer:
				var left=InputEventKey.new(); left.physical_keycode=KEY_A; left.pressed=true
				mirror.input(guest,left)
			var push=InputEventKey.new(); push.physical_keycode=KEY_E; push.pressed=true
			mirror.input(guest,push)
			for i in 180:
				if room.choice>=0: break
				await process_frame
			check(room.choice==answer,"the guest answer went through request()")
			w.air.choose(w,remote,str((answer+1)%3))
			check(room.choice==answer,"second choice cannot replace the first")
		else:
			w.air.tick(w,Stage.LIMIT-Stage.FALL)
			check(room.choice>=0 and room.choice!=room.dry,"no input opens one of the knocking doors")
		w.air.tick(w,Stage.THROUGH+.07)
		await sync(true)
		check(a.submerged and not b.submerged and not w.laundry.all_returned(f.world.laundry),"guest surfaced, host still has to choose")
		check(Items.owned(guest.public,remote).get("returned_coat")==1 and not Items.owned(guest.public,1).has("returned_coat"),"only the guest got a coat")
		check("1/2" in Rhythm.instruction(guest.public,remote) and "等同伴" in Rhythm.instruction(guest.public,remote),"guest waits for the other owner")
		var saved=JSON.parse_string(JSON.stringify(f.world.laundry))
		check(Rhythm.valid(saved) and saved.taken.has(second) and not Rhythm.valid({"taken":{"1":"wet"}}),"a saved claim uses the reconnect token, never the peer id")
		if w.air.dip.t<Stage.FALL: w.air.tick(w,Stage.FALL-w.air.dip.t+.1)
		w.air.start(w,remote)
		check(not b.submerged and w.air.drums.size()==1,"even while the other resident is in the room, no second coat")
		host.perform(1,"five_return",str(w.air.dip.dry),"")
		w.air.tick(w,Stage.THROUGH+.06)
		if not check(w.laundry.all_returned(f.world.laundry) and f.world.laundry.taken.size()==2,"two independent answers complete the task"): finish(); return
		w.laundry.effect("D2-02","coat",{})
		await sync(true)
		check(Items.owned(guest.public,remote).get("returned_coat")==1 and Items.owned(guest.public,1).get("returned_coat")==1,"one per resident after repeated requests")
		check(not g.submerged and not b.submerged and b.position==start and not a.restrained(),"original capsule, no spectator freeze")
		check(guest.public.five_day.world.backwash==("dry" if trial==0 else "wet"),"answer is durable and replicated")
		check(b.health==hp-(0. if trial==0 else 9.) and g.health==b.health and a.health==100.,"only a wrong answer costs health")
		check(g.impact.kind==("" if trial==0 else "drain"),"one private jump, never a duplicate on sync")
		for p in [g,b]: p.impact.tick(p,1.2)
		check(not g.restrained() and not b.restrained(),"no stale control after surfacing")
	print("BORROWED_AIR_ENET ",checks," checks, failures=",failed)
	finish()
