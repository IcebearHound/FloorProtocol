extends "res://dev/qa_five_day_continuous.gd"
## D2-04. Start with the D2-03 handoff, aim at each fixture and use real
## key presses. Do not pre-equip the wedge or place the player at the gate.
const Parts=preload("res://scripts/campaign/physical_items.gd")
var shots={}
var heard={}
var bag=false
var lights=[]
var start_at=-1.
var through=OS.get_environment("FLOOR_PROTOCOL_ALLEY_RUN_THROUGH")=="1"
var reserve=-1
var turns={}
var fillet=0.
var take_up=0.
var readings={}
var hard=-1.
var live=-1.
var blows={}
var gap=INF
var witnessed_rush=false

func bench(f: Dictionary):
	var a=c.five_day.alley
	var station=a.fittings
	if not is_instance_valid(station): return
	var head=station.rope.transform*Vector3(0,.5,0)
	var tail=station.rope.transform*Vector3(0,-.5,0)
	fillet=maxf(fillet,head.distance_to(station.Tackle.CROWN))
	take_up=maxf(take_up,tail.distance_to(station.chain.transform*station.Tackle.ANCHOR))
	var age=float(c.public.total_time)-float(f.world.alley.get("light_at",-1.))
	if age>.10 and age<.185 and p.arm_motion.hand.visible() and p.arm_motion.grip_error<.003:
		turns.light=true
		snap("breaker-hand")
	var id=c.five_day.local_hold
	if id not in ["isolate","module","cover"] or not f.holds.has(id): return
	var arms=p.arm_motion
	var expected=station.handle(id)
	var actor=arms.work_grip(c)
	if actor!=expected or not is_instance_valid(actor) or not actor.is_visible_in_tree() or not arms.hand.visible() or arms.grip_error>.003: return
	var label="remove" if id=="module" and station.work<.49 else id
	if station.work>.185 and station.work<.935:
		turns[label]=int(turns.get(label,0))+1
		if station.work>.694: snap("finish-"+id)
	if id=="isolate" and station.work>.182: readings[station.indicator.text]=true
	if id=="module":
		var chip=a.spent_module if label=="remove" else a.module_visual
		hard=maxf(hard,chip.position.z)
	if id=="cover": live=maxf(live,absf(a.cover_hinge.rotation.y))

func snap(tag: String):
	if not shots.has(tag):
		shots[tag]=true; capture_endpoint(tag)

func watch():
	var f=c.public.five_day
	if f.event!="D2-04": return
	var a=c.five_day.alley; var s=f.world.alley
	if p.inventory.bag_open and f.done.has("call") and not s.escaped: bag=true
	if a.fittings.clatter.playing: heard.chain=true
	if a.fittings.contact.playing: heard.sign=true
	if a.fittings.strike.playing: heard.strike=true
	for id in f.holds:
		if float(f.holds[id].progress)>.74: snap("work-"+id)
	var figure=f.world.actors.get("alley_figure",{})
	if figure.get("phase","")=="rush":
		witnessed_rush=witnessed_rush or (a.locked(c.public,p.peer_id) and a.fittings.wail.playing and -p.camera.global_basis.z.dot(p.camera.global_position.direction_to(a.figure_point()))>.94)
		gap=p.global_position.distance_to(c.five_day.actors.alley_figure.global_position)
	if figure.get("phase","")=="pursuit" and a.fittings.wail.playing:
		if a.inside(p): heard.indoor=true
		elif p.global_position.z>c.ORIGIN.z+a.GATE.z+17.: heard.road=true
	if figure.get("phase","")=="pounding" and a.fittings.wail.playing and a.fittings.last_blow>=0.:
		blows[a.fittings.last_blow]=true
	if figure.get("phase","")=="turn" and c.public.total_time-figure.turned_at>1.05: snap("turn")
	if s.gate>.18 and s.gate<.85 and s.closing: snap("pull")

func displayed():
	# The process_frame signal precedes visual dispatch. Inspect the
	# presented lamps, not last frame's lights alongside a fresh model.
	var f=c.public.five_day
	if f.event!="D2-04": return
	bench(f)
	var n=int(f.world.alley.lamps)
	if n==0 or lights.has(n): return
	var a=c.five_day.alley
	lights.append(n)
	var actual=a.lamps.filter(func(node):return node.visible).size()
	var relay=a.fittings.windows.filter(func(m):return m.emission_energy_multiplier>0).size()
	check(actual==n and relay==n,"lit street and cabinet match relay %d: %d/%d"%[n,actual,relay])

func secure_alley() -> bool:
	if not through: return await super.secure_alley()
	reserve=int(Parts.owned(c.public,p.peer_id).get("wedge",0))
	return check(reserve>0,"choose the open road with the original wedges still available")

func physical(id: String,mov: bool=true) -> bool:
	var alley=c.five_day.alley
	if id in ["module","wedge"]:
		var item=Parts.REQUIRED["D2-04/"+id]
		var owned=int(Parts.owned(c.public,p.peer_id).get(item,0))
		if not check(owned>0 and p.inventory.equipped!=item,"original part still packed at "+id): return false
		if id=="wedge":
			await aim(c.targets.five_alley_gate)
			if not check(c.aim()=="five_alley_gate" and c.five_day.hint(c.aim()).contains("拉绳"),"real pull cord has an E action, no bag detour"): return false
			await capture_endpoint("cord")
		if not await super.physical(id,mov): return false
		if not check(int(Parts.owned(c.public,p.peer_id).get(item,0))==owned-1,"charge exactly one part to its original owner: "+item): return false
		if id=="wedge":
			await step(37)
			print("LEAVES ",c.public.five_day.world.alley," actor ",c.public.five_day.world.actors.alley_figure.position)
			if not check(c.public.five_day.world.alley.gate>.98 and alley.wedge_visual.visible,"the closed leaves actually meet before sprinting"): return false
			await capture_endpoint("wedged")
		return true
	if not await super.physical(id,mov): return false
	if id=="cover": await capture_endpoint("switch")
	if id=="light":
		start_at=c.public.five_day.world.alley.light_at
		await step(32)
		await capture_endpoint("live")
		var at=p.position
		Input.action_press("forward"); Input.action_press("sprint")
		p.apply_mouse_look(Vector2(1400.,540.))
		await step(90)
		Input.action_release("forward"); Input.action_release("sprint")
		if not check(p.position.distance_to(at)<.12 and alley.locked(c.public,p.peer_id),"movement and mouse cannot skip the reveal"): return false
		await capture_endpoint("wall")
	return true

func run_home() -> bool:
	if through:
		if not check(int(Parts.owned(c.public,p.peer_id).get("wedge",0))==reserve and c.public.five_day.world.alley.gate==0,"open gate does not spend a wedge"): return false
		await capture_endpoint("road")
	return await super.run_home()

func route():
	if not check(current_endpoint()=="D2-04" and c.public.five_day.done.is_empty(),"saved after charging at the real socket"): return
	process_frame.connect(watch)
	RenderingServer.frame_post_draw.connect(displayed)
	await super.route()
	process_frame.disconnect(watch)
	RenderingServer.frame_post_draw.disconnect(displayed)
	if not failures.is_empty(): return
	print("SWITCHGEAR hands=",turns," readings=",readings.keys()," strand_mm=",[fillet*1000.,take_up*1000.]," extracted=",hard," sweep=",live)
	for task in ["isolate","remove","module","cover"]: check(int(turns.get(task,0))>=3,"live palm follows "+task)
	check(turns.has("light"),"local hand leaves the breaker after the throw")
	check(fillet<.001 and take_up<.001,"both eyes of the cable remain pinned through the recoil")
	check(readings.has("0.0") and readings.size()>=2,"tester reading settles before the cover opens")
	check(hard>.228 and live>.75,"both cartridges travel beyond the fascia, independent of the door")
	check(not bag,"no backpack between the call and the last blow")
	check(witnessed_rush and gap<2.2,"the lit face charges the locked lens to arm's length")
	check(heard.has("road") and heard.has("indoor") and blows.size()==4,"continuous monster voice across the road and all four door hits")
	check(lights==[1,2,3] and shots.has("turn"),"the three pools of light reveal a turning figure")
	check(heard.has("chain")!=through and heard.has("strike"),"third lamp strikes, chain sounds only if pulled")
	check(heard.has("sign")==through,"the open gate catches the runner once, only without the wedge")
	check(current_endpoint()=="D3-01","the team reaches home on the third morning")
