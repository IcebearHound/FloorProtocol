extends "res://dev/qa_five_day_continuous.gd"
## D1-05 -> D2-01 or D3-05 -> D3-06. Start with the actual save before
## pickup. Keep the regular route, conversations, door tasks and bag.
const Tray=preload("res://scripts/campaign/till_handoff.gd")
const Stock=preload("res://scripts/campaign/physical_items.gd")
const Gauge=preload("res://scripts/campaign/frame_gauge.gd")
var focus=""
var seen={}

func loose() -> Array:
	var out=[]
	for key_name in c.five_day.physical_sources:
		var item=c.five_day.physical_sources[key_name]
		if is_instance_valid(item) and item.is_visible_in_tree(): out.append(key_name)
	return out

func aim(target: Node3D):
	if focus in ["paper_map","flashlight"] and target==c.five_day.station_target("shop") and not seen.has(focus):
		var tag=Tray.LAST if focus=="paper_map" else Tray.FIRST
		var handoff=c.five_day.physical_sources.get(tag)
		if not check(is_instance_valid(handoff) and loose()==[tag],"one item visible at a time at the shop: "+focus): return
		for i in 80:
			if handoff.presented_at<0.: break
			await step()
		await super.aim(handoff.article)
		if not check(handoff.position.distance_to(handoff.destination)<.002 and handoff.collision_layer==4,"stopped at our side of the counter"): return
		seen[focus]=handoff
		await capture_endpoint("shop-"+focus)
		print("REAL_STOCK ",focus," target=",c.aim()," eye=",p.camera.global_position-c.ORIGIN," mesh=",handoff.article.global_position-c.ORIGIN)
		check(c.aim()=="shop" and c.Reach.accessible(p,target),"ordinary shop ray for "+focus)
		return
	await super.aim(target)
	if c.public.five_day.event=="D3-05" and c.public.five_day.done.has("release") and target==c.targets.home_door and c.model.flag("home_door_open"):
		await step(4)
		check(c.handbook.unscoped_destination()=="home_door" and "合上前门" in c.goal_text() and not c.task_progress_bar.visible,"return through real open leaf before upstairs, no extra parts")
		await capture_endpoint("relock")
	if focus!="materials" or seen.has(focus) or target!=c.targets.five_repair_crate: return
	check(not c.task_progress_bar.visible and c.instrument.frames.is_empty(),"pick the fittings up before any installation UI")
	var chest=c.five_day.reinforcement.crate
	if not check(is_instance_valid(chest) and chest.parts.is_visible_in_tree() and chest.opening==1. and chest.parts.multimesh.instance_count==4 and loose().is_empty(),"the real open stand is the only set of four kits"): return
	seen[focus]=chest
	seen["garage_body"]=chest.blocker.get_instance_id()
	await capture_endpoint("garage-stock")
	var feet=chest.get_node("Trestle").get_aabb().position.y
	print("REAL_STOCK ",focus," target=",c.aim()," eye=",p.camera.global_position-c.ORIGIN," bench=",chest.global_position-c.ORIGIN," floor=",chest.global_position.y+feet-c.ORIGIN.y)
	check(c.aim()=="five_repair_crate" and c.Reach.accessible(p,target),"aim at cabinet from the walkable side")

func wait_actor(actor: String,phase: String,limit: int=2400) -> bool:
	if not await super.wait_actor(actor,phase,limit): return false
	if actor!="shop_customer" or phase!="trading": return true
	var shift=c.five_day.visitors.clerk.shift
	if not check(is_instance_valid(shift) and shift.actor==c.targets.neighbor_3.get_parent(),"Xu on the till is the actual resident"): return false
	var delta=shift.actor.global_position+Vector3.UP*1.46-p.camera.global_position
	p.yaw=atan2(-delta.x,-delta.z); p.pitch=atan2(delta.y,Vector2(delta.x,delta.z).length())
	await step(22)
	await capture_endpoint("shop-beam")
	print("REAL_STOCK face ",shift.focus," shade=",shift.shade," frame=",shift.actor.global_position-c.ORIGIN)
	return check(shift.shade>.72 and shift.focus=="player","the clerk covers his eyes before the visitor speaks")

func physical(task_id: String,move_to_station: bool=true) -> bool:
	focus=task_id
	if not await super.physical(task_id,move_to_station): return false
	focus=""
	if c.public.five_day.event=="D3-05" and task_id in ["front_fit","front","shutter_fit","inner"]:
		await step(3)
		var frames=Gauge.states(c.public)
		if not check(c.instrument.frames==frames and not c.task_progress.visible and c.task_progress_bar.visible==(not frames.is_empty()),"door icons track completed hardware: "+task_id): return false
		if task_id=="shutter_fit" and not check(frames.size()==4 and frames[2]==Gauge.FITTED,"fitting a plate is not locking it"): return false
		await capture_endpoint("gauge-"+task_id)
	if task_id not in ["paper_map","flashlight","materials"]: return true
	if not check(seen.has(task_id),"saw the collection before E: "+task_id): return false
	await step(6)
	var item=seen[task_id]
	if task_id=="materials":
		for i in 120:
			if is_zero_approx(item.opening): break
			await step()
		if not check(not c.task_progress.visible and c.task_progress_bar.visible and c.instrument.frames.size()==4,"four places at the cabinet"): return false
		await capture_endpoint("garage-packed")
		if not check(not item.parts.visible and is_zero_approx(item.opening) and not item.work_light.visible and not item.blocker.has_meta("campaign_target") and c.targets.five_repair_crate.collision_layer==0,"empty shut chest cannot be raided twice"): return false
		return check(int(Stock.owned(c.public,p.peer_id).get("repair_stock",0))==4,"four stock pieces in bag")
	return check(not item.visible and item.collision_layer==0 and loose().is_empty(),"paper or lamp withdrawn with its collection ray: "+task_id)

func route():
	var start=current_endpoint()
	if not check(start in ["D1-05","D3-05"] and c.public.five_day.done.is_empty(),"resume at the beginning of a supply chapter"): return
	await super.route()
	if not failures.is_empty(): return
	if start=="D3-05":
		if not check(seen.has("materials") and current_endpoint()=="D3-06" and c.targets.five_repair_crate.collision_layer==0,"the stock ray stays disabled on the transition tick"): return
		# The route resumes in physics_frame. Several fixed ticks can precede
		# _process, where the reinforcement props consume the new endpoint.
		print("STAND_EXIT before_draw=",is_instance_valid(c.five_day.reinforcement.crate)," frame=",Engine.get_process_frames())
		await RenderingServer.frame_post_draw
		check(not is_instance_valid(c.five_day.reinforcement.crate) and c.targets.five_repair_crate.collision_layer==0,"stand and its solid disappear for the next chapter")
		var old_body=instance_from_id(seen.garage_body)
		check(not is_instance_valid(old_body) or not old_body.is_inside_tree(),"the actual garage solid has left the world by the first rendered frame")
	else:
		check(seen.has("paper_map") and seen.has("flashlight") and current_endpoint()=="D2-01","finished the shop with both items")
