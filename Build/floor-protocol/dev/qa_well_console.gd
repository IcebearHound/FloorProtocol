extends "res://dev/qa_five_day_continuous.gd"
## Keep the existing D5-03 entry point for inspection saves.
func route():
	var u=c.five_day.underground
	var box=u.tools_line.body
	if u.tools_line.state().mode=="stored":
		var badge=box.get_node("Tooling07/CaseBadge07")
		if not check(box.visible and badge.is_visible_in_tree() and badge.mesh.material.albedo_texture==preload("res://assets/fieldwork/refuge/case_07.png"),"case 07 is at the bathroom stock"): return
	if not await check_survey(): return
	await fifth_day_gate_route()

func check_survey() -> bool:
	if not await phone_app("地图"): return false
	if not await actual_button("导航当前任务"): return false
	var chart
	for child in c.panel_body.find_children("*","Control",true,false):
		if child.get_script()==preload("res://scripts/campaign/phone_map.gd"): chart=child; break
	if not check(is_instance_valid(chart),"real district map is present"): return false
	chart.update_route()
	await step(8)
	var done=c.public.five_day.done
	var clue="断路器"
	if done.has("rubbing"): clue="卫生间"
	elif done.has("crank"): clue="编号"
	elif done.has("breaker"): clue="手轮"
	for lower in [false,true]:
		if chart.below()!=lower: chart.toggle_layer(); await step(5)
		var marks=chart.Survey.points(c,lower)
		if not check(marks.size()==(2 if lower else 1) and chart.route_readback().note.contains(clue),"map shows the current operation on both layers"): return false
		var task="rubbing" if done.has("crank") else "crank" if done.has("breaker") else "breaker"
		var devices=["five_gate_"+task,c.five_day.underground.repair.ASCENT] if lower else ["five_hatch"]
		for i in devices.size():
			var at=c.map.to_local(c.targets[devices[i]].global_position)
			if not check(devices[i] in marks[i].anchors and marks[i].at.distance_to(Vector2(at.x,at.z))<.01,"pin follows "+devices[i]): return false
			var pt=chart.screen_point(marks[i].at)
			if not check(pt.y>chart.HEADER and Rect2(Vector2.ZERO,chart.size).has_point(pt),"all marks fit"): return false
		await capture_endpoint("repair-map-"+("below" if lower else "home"))
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
	return check(not game.ui_block,"close maintenance map")
