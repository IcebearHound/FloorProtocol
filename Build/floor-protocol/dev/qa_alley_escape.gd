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
	if figure.get("phase","")=="turn" and c.public.total_time-figure.turned_at>1.05: snap("turn")
	if s.gate>.18 and s.gate<.85 and s.closing: snap("pull")

func displayed():
	# The process_frame signal precedes visual dispatch. Inspect the
	# presented lamps, not last frame's lights alongside a fresh model.
	var f=c.public.five_day
	if f.event!="D2-04": return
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
	if id=="escape" and through:
		if not check(int(Parts.owned(c.public,p.peer_id).get("wedge",0))==reserve and c.public.five_day.world.alley.gate==0 and c.public.five_day.done.has("escape"),"outrun pursuit without pulling or spending a wedge"): return false
		await capture_endpoint("road")
	if id=="cover": await capture_endpoint("switch")
	if id=="light":
		start_at=c.public.five_day.world.alley.light_at
		await step(32)
		await capture_endpoint("live")
		# Let all three lamps come on while facing the panel, then look.
		for i in 240:
			if c.public.total_time-start_at>=2.6: break
			await step()
		if not check(c.public.five_day.world.actors.alley_figure.phase=="wall","no off-camera turn while checking the last relay"): return false
		var direction=c.ORIGIN+alley.START+Vector3.UP*1.27-p.camera.global_position
		p.yaw=atan2(-direction.x,-direction.z); p.pitch=atan2(direction.y,Vector2(direction.x,direction.z).length())
		await step(6)
		await capture_endpoint("wall")
	return true

func route():
	if not check(current_endpoint()=="D2-04" and c.public.five_day.done.is_empty(),"saved after charging at the real socket"): return
	process_frame.connect(watch)
	RenderingServer.frame_post_draw.connect(displayed)
	await super.route()
	process_frame.disconnect(watch)
	RenderingServer.frame_post_draw.disconnect(displayed)
	if not failures.is_empty(): return
	check(not bag,"no backpack between taking the call and reaching the road")
	check(lights==[1,2,3] and shots.has("turn"),"the three pools of light reveal a turning figure")
	check(heard.has("chain")!=through and heard.has("strike"),"third lamp strikes, chain sounds only if pulled")
	check(heard.has("sign")==through,"the open gate catches the runner once, only without the wedge")
	check(current_endpoint()=="D3-01","the team reaches home on the third morning")
