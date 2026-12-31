extends "res://dev/qa_five_day_continuous.gd"
## Resume the real post-repair pause save. No bag, pose or event grants.
const Bottle=preload("res://scripts/campaign/rattle_bottle.gd")
const Cast=preload("res://scripts/campaign/bottle_cast.gd")
const Landing=preload("res://scripts/campaign/bottle_mark.gd")
const Hearing=preload("res://scripts/nearby_sounds.gd")

func amount() -> int: return p.inventory.amount(Bottle.NAME,p)

func throw_mouse():
	var event=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_RIGHT; event.pressed=true
	game._input(event)
	event.pressed=false; game._input(event)

func find_aim() -> Dictionary:
	# Pick the longest unobstructed lane at this actual spawn and a wall
	# within arm's reach. Both are just turns of the first-person camera.
	var result={}; var best=0.
	var initial=p.yaw
	for rise in [-.12,.02,-.42,.22]:
		p.pitch=rise
		for i in 48:
			p.yaw=initial+TAU*i/48.
			var path=Cast.trajectory(p)
			if path.is_empty():
				result["wall"]=Vector2(p.yaw,p.pitch)
			elif path.time>best:
				best=path.time; result["open"]=Vector2(p.yaw,p.pitch)
	print("CAST_LANES ",p.global_position-c.ORIGIN," yaw/pitch=",result," time=",best)
	return result

func check_landing_lens():
	# Express a skyward cast in the current lens' coordinates, without
	# moving the player or relying on the checkpoint having an open roof.
	var lens=p.camera
	var up=Basis(Vector3.RIGHT,1.4)
	var start=up*Vector3(.17,-.14,-.22)
	var speed=-up.z*9.+Vector3.UP*2.74
	# A seven-metre drop puts the inverted projection inside even a 60° frame.
	var fall=start.y+1.64+7.
	var duration=(speed.y+sqrt(speed.y*speed.y-2.*Cast.GRAVITY.y*fall))/-Cast.GRAVITY.y
	var end=lens.to_global(up.inverse()*Cast.point(start,speed,duration))
	var tip=lens.to_global(up.inverse()*Cast.point(start,speed,duration*.19))
	var mirror=lens.global_position*2.-end
	check(duration<Cast.STEP*Cast.MAX_STEPS and Landing.project(lens,mirror).is_finite(),"the mirrored landing would be inside the screen")
	check(lens.is_position_behind(end) and not Landing.project(lens,end).is_finite(),"high lob never mirrors its landing from behind the eye")
	check(not Landing.project(lens,lens.global_position).is_finite(),"eye plane is not a landing")
	check(Landing.project(lens,tip).is_finite(),"visible arc survives an invisible end")
	var clear=Landing.project(lens,lens.to_global(Vector3.FORWARD*2.))
	check(clear.is_finite() and clear.distance_to(lens.get_viewport().get_visible_rect().get_center())<1.,"clear landing recovers at the crosshair")

func route():
	var w=c.five_day
	var bag=c.campaign_inventory
	var stock=p.inventory.amount("water",p)
	var parts=p.inventory.amount("parts",p)
	var before=c.public.five_day.done.duplicate()
	if not check(stock>0 and amount()==0,"unmodified water and pockets"): return
	var escaped=c.public.physical_items.duplicate(true)
	check(not Bottle.save_empty({"physical_items":escaped},p.peer_id),"no tools created in the terminal")
	check(Bottle.stamp_icon().get_size()==Vector2(96,96) and Hearing.kind("rattle")==Hearing.IMPACT,"orange seal and accessible impact")
	check(Bottle.clatter().get_length()>.59,"complete short PET/nut rattle")
	bag.use("water")
	await step(22)
	if not check(p.inventory.amount("water",p)==stock-1 and amount()==1,"drinking makes one personal rattle"): return
	check(not c.public.supplies.has("rattle") and p.inventory.amount("parts",p)==parts,"not shared stock; does not spend a repair part")
	check(is_instance_valid(c.stock_slip) and c.stock_slip.flow=="make" and c.item_intro.pending.is_empty(),"non-blocking receipt")
	check(not Bottle.save_empty(c.model.data,p.peer_id),"a second spare isn't made")
	await capture_endpoint("empty-bottle")
	await step(118)
	c.request("five_cast")
	check(amount()==1 and w.clinks.flying.is_empty(),"must be equipped")
	bag.use("rattle")
	await step(54)
	if not check(p.inventory.equipped=="rattle" and bag.use_target("rattle")=="rattle","take from tool section"): return
	check_landing_lens()
	var choices=find_aim()
	if not check(choices.has("open"),"space to cast"): return
	if choices.has("wall"):
		p.yaw=choices.wall.x; p.pitch=choices.wall.y
		await step(8)
		key(KEY_T); key(KEY_T,false)
		await step(8)
		check(amount()==1 and w.clinks.flying.is_empty() and p.inventory.equipped=="rattle","wall does not spend a bottle")
		if is_instance_valid(w.clinks.guide): check(not w.clinks.guide.warning.is_empty(),"rejection belongs to the landing marker")
		await capture_endpoint("against-wall")
	else: check(false,"wall at the checkpoint")
	p.yaw=choices.open.x; p.pitch=choices.open.y
	await step(7)
	if is_instance_valid(w.clinks.guide): check(w.clinks.guide.warning.is_empty(),"aiming clear removes rejection immediately")
	c.request("five_cast","550","porch")
	check(amount()==1 and w.clinks.flying.is_empty(),"no client-supplied range or destination")
	key(KEY_G); key(KEY_G,false)
	await step(50)
	var ground=game.ground.ledger().get("ground",{})
	if not check(amount()==0 and ground.size()==1 and w.clinks.flying.is_empty(),"G leaves a retrievable tool; no decoy"): return
	var row=ground.values()[0]
	var offset=game.ground.position(row)+Vector3.UP*.09-p.camera.global_position
	p.yaw=atan2(-offset.x,-offset.z); p.pitch=atan2(offset.y,Vector2(offset.x,offset.z).length())
	await step(6)
	key(KEY_E); key(KEY_E,false)
	await step(54)
	if not check(amount()==1 and game.ground.ledger().ground.is_empty(),"retrieve the same tool"): return
	if p.inventory.equipped!="rattle": bag.equip("rattle")
	p.yaw=choices.open.x; p.pitch=choices.open.y
	await step(84)
	var arc=Cast.trajectory(p)
	if not check(not arc.is_empty(),"take aim after the hand has settled"): return
	await capture_endpoint("arc")
	throw_mouse()
	if not check(amount()==0 and w.clinks.flying.size()==1 and p.inventory.equipped=="none","right click throws and releases the hand"): return
	var shot=w.clinks.flying[0]
	check(not c.network_view(c.public).has("bottle_cast") and not c.model.data.has("bottle_cast"),"late join or loading cannot repeat a throw")
	await step(9)
	await capture_endpoint("flight")
	await step(76)
	check(shot.has("contact") and shot.contact.distance_to(arc.end)<.12,"first surface contact")
	print("CAST_CONTACT ",arc.end-c.ORIGIN," rest=",shot.at-c.ORIGIN)
	await step(50)
	check(w.clinks.flying.is_empty() and (not is_instance_valid(w.clinks.guide) or not w.clinks.guide.visible),"flight and aiming retire")
	check(c.public.five_day.done==before and c.public.supplies.water==stock-1,"does not advance a scripted objective or consume twice")
