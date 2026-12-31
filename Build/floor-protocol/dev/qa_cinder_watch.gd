extends "res://dev/qa_five_day_continuous.gd"
## A real D4-03 wake. Stay at the original bed, turn, use a carried lamp,
## interrupt it and try again. No moving the sleeper, clock or player.
const Palm=preload("res://scripts/campaign/cinder_hand.gd")
const Pages=preload("res://scripts/campaign/night_pages.gd")

func face_cell(at:Vector3):
	for i in 3:
		var d=at-p.camera.global_position
		p.yaw=atan2(-d.x,-d.z)
		p.pitch=atan2(d.y,Vector2(d.x,d.z).length())
		await step(2)

func wrist() -> Dictionary:
	return c.public.five_day.world.intrusion.get("palm",{})

func switch_lamp():
	dispatched_key(KEY_F); dispatched_key(KEY_F,false)
	await step(6)

func plate(id:String):
	print("UNDERBED ",id," scene=",wrist()," seconds=",c.public.total_time," local=",c.Layout.house_node(c).to_local(p.global_position)," gear=",p.inventory.equipped," aim=",c.aim()," pitch=",p.pitch," lit=",p.effective_flashlight())
	await capture_endpoint(id)

func route():
	if not check(current_endpoint()=="D4-03","the occupied fourth night"): return
	await step(30)
	if not await wait_story_fact("D4-03","wake"): return
	if not check(c.public.five_day.event=="D4-03" and not c.life_view.sleeping,"the hand appears after a natural wake"): return
	for i in 140:
		if not wrist().is_empty(): break
		await step()
	if not check(Palm.valid(wrist()),"host stages one live encounter at the sleeper's bed"): return
	var spot=Palm.spot(c,int(wrist().place))
	var here=spot+Vector3(-.064,.095,0.)
	var store=game.ground.ledger(true)
	var old=int(store.get("ground_serial",0))
	var charge=c.five_day.preparation.cells()
	var total=int(c.public.supplies.battery)
	if wrist().released>=0:
		await face_cell(here); await step(131)
		check(old==int(game.ground.ledger(true).ground_serial),"returning cannot print a second cell")
		if game.ground.target(p).is_empty():
			check(charge>0 and total>=charge,"the claimed cell stays in the same bag")
			await plate("after")
			return
	else:
		if p.effective_flashlight(): await switch_lamp()
		await face_cell(here)
		for i in 260:
			if float(c.public.total_time)-float(wrist().at)>=Palm.REACH: break
			await step()
		await step(41)
		await plate("nails")
		if not check(wrist().lit==0 and game.ground.target(p).is_empty() and wrist().released<0,"no cell from staring or from the camera alone"): return
		if p.inventory.equipped not in ["none","flashlight","phone"] and not await take_out_owned("flashlight"): return
		if not p.effective_flashlight(): await switch_lamp()
		for i in 150:
			if wrist().lit>.34: break
			await step()
		if not check(p.effective_flashlight() and wrist().lit>.2 and wrist().released<0,"torch draws the fingers away, not a reward yet"):
			await plate("miss")
			return
		# A GPU readback here can outlast the entire hold. Interrupt on the
		# same physics tick; photograph the second, continuous beam instead.
		await switch_lamp()
		if not check(not p.effective_flashlight() and wrist().released<0,"F cuts the beam before the release"): return
		await step(64)
		if not check(wrist().lit==0 and wrist().released<0 and int(store.get("ground_serial",0))==old,"the unfinished grasp closes again"): return
		if "--interrupted" in OS.get_cmdline_user_args(): return
		await switch_lamp()
		for i in 150:
			if wrist().lit>.34: break
			await step()
		if not check(wrist().released<0 and wrist().lit>.2,"second beam begins a new hold"): return
		await plate("tendons")
		for i in 230:
			if wrist().released>=0: break
			await step()
		if not check(wrist().released>=0 and Palm.valid(wrist()),"a steady beam earns one release"): return
		await step(18)
		await plate("recoil")
		await step(77)
		store=game.ground.ledger(true)
		var row=store.ground.get(str(old+1),{})
		if not check(int(store.ground_serial)==old+1 and row.get("item")=="battery" and row.region=="home" and Palm.Ground.position(row).distance_to(spot)<.005,"the actual nickel cell is now on the plank"): return
		if not check(total==int(c.public.supplies.battery) and c.five_day.preparation.cells()==charge,"no invisible grant"): return
		if not check(Pages.pages(c.public).back().body.contains("松手"),"only a witness gets the changed entry"): return
	await face_cell(spot+Vector3.UP*.08)
	await step(14)
	await plate("take")
	if not check(not game.ground.target(p).is_empty(),"foot-level pickup is within reach"): return
	if "--leave-cell" in OS.get_cmdline_user_args(): return
	key(KEY_E); key(KEY_E,false)
	await step(28)
	if not check(game.ground.target(p).is_empty() and int(c.public.supplies.battery)==total+1 and c.five_day.preparation.cells()==charge+1,"E transfers one battery into the witness's own bag"): return
	await step(92)
	check(game.ground.target(p).is_empty() and c.five_day.preparation.cells()==charge+1,"a lingering torch cannot dispense more cells")
	await plate("trace")
