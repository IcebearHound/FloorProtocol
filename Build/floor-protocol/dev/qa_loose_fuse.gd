extends "res://dev/qa_live_compass.gd"
## Leave one real fuse on the floor, take the long way to the other
## one, and use the compass to come back. No injected inventory, world
## positions or invulnerability. A ground marker cannot be an E target.
func drill():
	p=game.local_player
	guide=game.guidance
	game.pointer=TestPointer.new(); game.pointer.game=game; game.pointer.focused=true; game.pointer.engaged=true
	previous=p.position; start=game.state.elapsed
	await floor_test.wait(.65)
	guide.refresh()
	if not await operate(guide.selected,2.): return
	if not check(p.inventory.amount("fuse",p)==1,"took a tube"): return
	while p.inventory.busy(p) and not stopped(): await advance()
	await tap(KEY_B)
	await floor_test.wait(.25)
	var phone=c.handbook.phone
	var inv=c.campaign_inventory
	if not check(inv.order.has("fuse"),"new fuse in main bag"): return
	await select_stack(phone.inventory_bag_slots[inv.order.find("fuse")])
	if not check(phone.selected_item=="fuse" and phone.inventory_drop.visible,"can put the original on the floor"): return
	var hand=p.inventory.equipped
	var belt=inv.quick.duplicate()
	var section=inv.context
	await tap(KEY_Q)
	if not check("fuse" in inv.quick and section=="facility","Q stows the tube in a facility loop"): return
	await tap(KEY_F)
	check(inv.quick.has("fuse") and phone.selected_item=="fuse" and hand==p.inventory.equipped,"F in bag never switches the flashlight")
	await tap(KEY_Q)
	if not check(inv.quick==belt and "fuse" in inv.order,"the real tube is back in the bag"): return
	await tap(KEY_G)
	await floor_test.wait(.47)
	await tap(KEY_ESCAPE)
	await floor_test.wait(.41)
	var s=game.state
	if not check(s.team_fuses==0 and p.inventory.amount("fuse",p)==0 and s.ground.size()==1,"one physical debit"): return
	guide.refresh()
	var parcel=s.ground.keys()[0]
	var key="loose_fuse_"+parcel
	var entry=guide.entries.filter(func(job):return job.key==key)
	var other=guide.entries.filter(func(job):return job.key in ["supply_6","supply_9"])
	print("LOOSE ",game.ground.position(s.ground[parcel])," offered ",guide.entries.map(func(job):return job.key))
	if not check(entry.size()==1 and other.size()==1 and not game.world.targets.has(key),"original plus the unopened fuse, no fake target volume"): return
	var at=game.ground.position(s.ground[parcel])+Vector3.UP*.09
	check(entry[0].pos.is_equal_approx(at) and not entry[0].optional,"marked at actual pickup height")
	guide.track(other[0].key)
	if not await operate(other[0].key,2.): return
	await floor_test.wait(.55)
	if not check(s.team_fuses==1 and guide.selected==key and guide.routed,"route from the second room back to the loose tube"): return
	await tap(KEY_R); await floor_test.wait(.41); await floor_test.shot("retrieval"); await tap(KEY_R)
	await floor_test.wait(.65)
	var before=meters
	if not await travel(key): return
	if not check(game.ground.target(p)==parcel and meters>before+5.,"a whole corridor via the live needle ends on the dropped stack"): return
	await tap(KEY_E)
	await floor_test.wait(.45)
	check(s.team_fuses==2 and p.inventory.amount("fuse",p)==2 and s.ground.is_empty(),"recovered both real fuses")
	check(guide.selected=="power" and not guide.entries.any(func(job):return job.key==key),"retire the pin; continue to the power cabinet")
	print("LOOSE_WALK ",meters," m; recovery=",meters-before," m reverse=",reverse," of ",frames)
