extends "res://dev/qa_route_frames.gd"
## Continue the courier route from the real measured-glass order.
## Inspect the broken, swept and restored light across the two actions.
var entered=false
var fixed=false

func physical(task_id: String,move_to_station: bool=true) -> bool:
	var bay=c.five_day.window
	if task_id=="shards":
		entered=true
		if not check(bay.edges.is_visible_in_tree() and bay.shards.is_visible_in_tree() and bay.boards.visible and not bay.edges.flying,"saved broken light resumes with splinters already at rest"): return false
		if not check(not bay.pane.visible and bay.collision.collision_layer==0 and bay.pane_parts.get_children().filter(func(n):return n.visible).size()==2,"only the struck light loses its pane and collision"): return false
	var ok=await super.physical(task_id,move_to_station)
	if not ok: return false
	if task_id=="shards":
		await step(3)
		if not check(not bay.shards.visible and bay.edges.visible and bay.boards.visible and not bay.pane.visible,"sweeping removes only the loose pieces"): return false
		await capture_endpoint("swept")
	elif task_id=="glass":
		await step(4)
		fixed=bay.pane.visible and not bay.edges.visible and not bay.boards.visible and bay.collision.collision_layer==1
		await capture_endpoint("weatherproof")
	return true

func route():
	await super.route()
	check(entered and fixed and c.public.five_day.branches.get("glass_repaired",false),"fitted the real order and restored the glass, collision and daylight")
