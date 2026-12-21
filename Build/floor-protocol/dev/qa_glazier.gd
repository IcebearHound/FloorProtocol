extends "res://dev/qa_route_frames.gd"
## Continue the courier route from the real measured-glass order.
## Inspect the broken, swept and restored light across the two actions.
const Items=preload("res://scripts/campaign/physical_items.gd")
var entered=false
var fixed=false
var released=false
var tabs=false
var lifted=false
var setback=1.
var remaining=0

func sample_glazing(frame: int) -> bool:
	var bay=c.five_day.window
	var press=bay.press
	var progress=press.progress
	if progress<=0.0: return true
	var hands=p.arm_motion
	var actor=hands.work_grip(c)
	if progress>.115 and progress<.199 and not tabs:
		print("GLAZING release ",progress," gear=",p.inventory.equipped," held=",p.held_item.current," hand=",hands.hand.visible()," grip=",hands.grip_error)
		tabs=true
		if not check(actor==press.latch and hands.hand.visible() and hands.grip_error<.004,"right hand works the actual bail on board three"): return false
		await capture_endpoint("pane-unclip")
	if progress>.431 and not released:
		if not check(not bay.edges.visible and not bay.shards.visible and bay.boards.visible and not bay.pane.visible,"bare bay exposed behind the stack before glass comes in"): return false
		await capture_endpoint("bare-reveal")
		released=true
	if progress>.743 and not lifted:
		lifted=true
		print("GLAZING cup ",progress," distance=",press.frame.position.z," hand=",hands.hand.visible()," grip=",hands.grip_error)
		if not check(actor==press.grip and hands.hand.visible() and hands.grip_error<.004 and press.fitted.is_visible_in_tree() and press.fitted.mesh==bay.pane.mesh,"palm reaches the moving suction handle on the measured light"): return false
		await capture_endpoint("pane-yoke")
		key(KEY_E,false,true); await step(9)
		var last=press.frame.global_transform
		setback=press.progress
		await step(26)
		if not check(press.progress==setback and press.frame.global_transform.is_equal_approx(last) and not is_instance_valid(hands.work_grip(c)) and press.fitted.visible,"button up leaves the pane where it was, never the hand"): return false
		if not check(Items.owned(c.public,p.peer_id).get("replacement_glass",0)==remaining and not c.public.five_day.branches.get("glass_repaired",false),"pause consumes no glass"): return false
		await capture_endpoint("pane-pause")
		key(KEY_E,true,true); await step(4)
	if progress>=.89 and not press.has_meta("sampled"):
		press.set_meta("sampled",true)
		var offset=press.fitted.global_position.distance_to(bay.pane.global_position)
		print("GLAZING final offset_mm=",offset*1000.," z=",press.frame.position.z)
		if not check(press.fitted.global_transform.is_equal_approx(bay.pane.global_transform) and offset<.002 and bay.collision.collision_layer==0,"actual light aligns before sealing and only commits at the end"): return false
		await capture_endpoint("pane-pressed")
	return await super.sample_glazing(frame)

func physical(task_id: String,move_to_station: bool=true) -> bool:
	var bay=c.five_day.window
	if task_id=="shards":
		entered=true
		if not check(bay.edges.is_visible_in_tree() and bay.shards.is_visible_in_tree() and bay.boards.visible and not bay.edges.flying,"saved broken light resumes with splinters already at rest"): return false
		if not check(not bay.pane.visible and bay.collision.collision_layer==0 and bay.pane_parts.get_children().filter(func(n):return n.visible).size()==2,"only the struck light loses its pane and collision"): return false
	if task_id=="glass": remaining=Items.owned(c.public,p.peer_id).get("replacement_glass",0)
	var ok=await super.physical(task_id,move_to_station)
	if not ok: return false
	if task_id=="shards":
		await step(3)
		if not check(not bay.shards.visible and bay.edges.visible and bay.boards.visible and not bay.pane.visible,"sweeping removes only the loose pieces"): return false
		await capture_endpoint("swept")
	elif task_id=="glass":
		await step(4)
		fixed=bay.pane.visible and not bay.edges.visible and not bay.boards.visible and bay.collision.collision_layer==1
		if not check(tabs and lifted and released and setback<1. and remaining==1 and not bay.press.is_visible_in_tree() and Items.owned(c.public,p.peer_id).get("replacement_glass",0)==0,"restarting seats one pane and consumes exactly one delivery"): return false
		await capture_endpoint("weatherproof")
	return true

func route():
	await super.route()
	check(entered and fixed and c.public.five_day.branches.get("glass_repaired",false),"fitted the real order and restored the glass, collision and daylight")
