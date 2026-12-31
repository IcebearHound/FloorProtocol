extends "res://dev/qa_inbreath_street.gd"
## Boot the real campaign at the D2 door. --caught exercises the fatal
## version of the same E input. No simulated cupboard or kill callback.
var phases=[]
var hunter
var cabinet

func stand(at: Vector3,yaw: float):
	p.global_position=at; p.target_pos=p.position; p.last_safe=p.position
	p.velocity=Vector3.ZERO; p.yaw=yaw; p.pitch=0.; p.face_yaw(yaw)
	p.camera.rotation=Vector3.ZERO

func receipt():
	var caught="--caught" in OS.get_cmdline_user_args()
	var f=c.model.data.five_day
	var row=f.world.actors.fake_courier
	hunter=w.actors.fake_courier
	for tick in 360:
		if row.phase=="waiting" and not hunter.moving: break
		await step()
	await face(c.targets.home_door.global_position)
	await face(c.targets.home_door.global_position)
	if not check(row.phase=="waiting" and c.aim()=="home_door","visitor and handle in place"): return
	var threshold=hunter.global_position
	key(KEY_E)
	await step(18)
	if not check(p.health==78 and row.chasing and p.impact.kind=="receipt","one initial portrait"): return
	await take("01-threshold")
	await step(54)
	var warning=c.survival.hunt_warning
	check(warning.visible and "躲" in warning.title.text and "当" in warning.hint.text,"local hide warning and smaller warning against witnessed entry")
	await take("02-warning")
	# Wait at the actual entrance for the courier to cross, not just reach
	# with the waybill. Do not direct its path or disable the front collision.
	var toward=(p.global_position-threshold); toward.y=0; toward=toward.normalized()
	stand(p.global_position+toward*1.75,p.yaw)
	await face(hunter.global_position+Vector3.UP*1.35)
	for tick in 250:
		if c.residential_space.inside_home(c,hunter.global_position) and threshold.distance_to(hunter.global_position)>1.4: break
		await step()
	print("HUNT_CROSSED start=",threshold-c.ORIGIN," actor=",hunter.global_position-c.ORIGIN," target=",p.global_position-c.ORIGIN," hp=",p.health)
	if not check(threshold.distance_to(hunter.global_position)>1.4 and c.residential_space.inside_home(c,hunter.global_position),"courier physically crosses into the house"): return
	await take("03-chase")
	cabinet=c.wardrobe.cabinets.rig("cabinet_housea_foyer" if caught else "cabinet_housea_upper")
	var outward=cabinet.global_basis.z.normalized()
	var door=cabinet.leaves[0].node.get_node("DoorCollision").get_child(0)
	var sill=Vector3(cabinet.global_position.x,cabinet.global_position.y,door.global_position.z)
	stand(sill+outward*.82+Vector3.UP*.04,atan2(outward.x,outward.z))
	await step(10)
	print("HUNT_CABINET pos=",p.global_position-c.ORIGIN," hunter=",hunter.global_position-c.ORIGIN," exit=",cabinet.exit_position()-c.ORIGIN," sill=",sill-c.ORIGIN," aim=",c.aim()," witness=",w.Hunt.witness(w,p))
	if not check(c.aim()==cabinet.key,"ordinary ray picks the wardrobe"): return
	if caught:
		for tick in 180:
			if w.Hunt.witness(w,p)!="": break
			await step()
		if not check(w.Hunt.witness(w,p)=="fake_courier","real sight to player at the wardrobe"): return
	else:
		if not check(w.Hunt.witness(w,p)=="","floor and corner hide entry"): return
	await take("04-hide")
	key(KEY_E)
	if not check(p.hidden and p.hide_cabinet.has("hunter")==caught,"E accepts and latches the actual sight result"): return
	if caught: await pulled_out()
	else: await stay_inside(row)

func pulled_out():
	var grip_moved=false; var tested_leave=false; var reached_door=false; var crossed=false
	var prev=""; var origin=cabinet.inside_position()
	var saved={}
	for tick in 820:
		await step()
		if p.downed: break
		var phase=p.hide_cabinet.get("phase","")
		if phase!=prev:
			phases.append(phase); prev=phase
			print("HUNT_PHASE ",phase," time=",c.public.total_time," pos=",p.global_position-c.ORIGIN," actor=",hunter.global_position-c.ORIGIN," open=",cabinet.opening)
		if not p.hidden or not p.restrained(): check(false,"no free frame inside a witnessed entry"); return
		if phase=="caught" and not tested_leave:
			key(KEY_ESCAPE); c.wardrobe.cabinets.transact(p.peer_id,"leave",cabinet.key)
			tested_leave=true
		if phase=="reach": reached_door=cabinet.reached_opening(1.)
		if phase in ["drag","blow"]:
			if hunter.has_meta("closet_grip"):
				var grip=hunter.get_meta("closet_grip")
				if grip.active and grip.chains.size()==2 and grip.phase=="drag": grip_moved=true
			var ratio=origin.distance_to(p.position)/origin.distance_to(p.hide_return)
			if ratio>.18 and ratio<.88: crossed=true
		if visual:
			var age=c.wardrobe.cabinets.Pull.age(c,p)
			for entry in [["caught",.19,"05-shut"],["rattle",.22,"06-rattle"],["pry",.31,"07-pry"],["reach",.24,"08-grip"],["drag",.35,"09-drag"],["blow",.23,"10-backswing"],["blow",.5,"11-strike"]]:
				if phase==entry[0] and age>=entry[1] and not saved.has(entry[2]):
					saved[entry[2]]=true; await take(entry[2])
	check(phases==["enter_open","enter","close","caught","rattle","pry","reach","drag","blow"],"no escape, all physical beats in order")
	check(reached_door and tested_leave and crossed,"blocked escape; leaves actually open before interpolated extraction")
	if visual: check(grip_moved,"two skeletal arms reach and pull")
	check(p.downed and p.health==0 and not p.hidden and p.hide_cabinet.is_empty() and p.collision_mask==9,"lethal even with health left; no residual invulnerability or hidden pose")
	check(p.position.distance_to(cabinet.exit_position())<.12 and not c.wardrobe.cabinets.sessions.has(p.peer_id),"body is outside; cabinet occupancy released")
	await step(21)
	await take("12-fall")
	check(not c.objective_hud.visible and c.handbook.destination().is_empty(),"no escape instruction or handle marker after the execution")
	check(not c.model.data.five_day.done.has("escape") and c.model.data.five_day.world.door_hunts.is_empty() and not c.model.data.five_day.world.actors.fake_courier.chasing,"a solo execution ends the chase without advancing the story")

func stay_inside(row: Dictionary):
	var hunt=w.Hunt.for_player(c.model.data,p.peer_id)
	for tick in 200:
		if p.hide_cabinet.get("phase","")=="inside": break
		if hunt.seconds>0: check(false,"entering never counts toward the ten seconds"); return
		await step()
	if not check(p.hidden and p.hide_cabinet.get("phase","")=="inside","wardrobe closed around the survivor"): return
	await step(83)
	check(hunt.mode=="cabinet" and c.survival.hunt_warning.visible,"HUD switches to a cabinet clock")
	await take("05-safe")
	for tick in 550:
		if hunt.seconds>=9.8 or not row.chasing: break
		await step()
	check(hunt.seconds>=9.8 and hunt.seconds<10. and row.chasing and p.hidden,"9.8 hidden seconds do not resolve a pursuit")
	await step(22)
	check(p.hidden and not p.downed and not row.chasing and not c.survival.hunt_warning.visible,"ten seconds clear pursuit while still inside")
	check(c.public.five_day.done.has("escape") and c.model.has_fact("five_cod"),"escaping in a closed wardrobe awards the correct story outcome")
	key(KEY_ESCAPE); await step(165)
	check(not p.hidden and p.collision_mask==9,"normal Esc exit after the hunt")
