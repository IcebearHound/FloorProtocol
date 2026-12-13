extends "res://dev/qa_five_day_continuous.gd"
## The continuous route owns movement, E actions and the personal checkpoint.
## Add actual phone hit tests and verify directions at the moments of handoff.
func tap_label(caption: String) -> bool:
	for button in c.panel_body.find_children("*","Button",true,false):
		if button.text==caption: return await opening_click(button,caption)
	return check(false,"missing phone control: "+caption)

func safe_intake_route():
	if not check(c.safe_guidance().key=="register" and c.handbook.destination()=="register","arrival guides this player to registration"): return
	key(KEY_TAB); key(KEY_TAB,false); await step(5)
	if not await ready_phone(): return
	if not await tap_label("接待单"): return
	if not check(c.handbook.page=="tasks","home opens personal reception card"): return
	await capture_endpoint("reception-slip")
	if not await tap_label("查看接待区平面图"): return
	var plan=c.panel_body.find_child("ReceptionFloorPlan",true,false)
	if not check(is_instance_valid(plan) and plan.walls.size()>=4 and plan.is_visible_in_tree(),"native plan contains original room walls"): return
	await capture_endpoint("reception-map")
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(5)
	if not check(not c.panel.visible and not game.ui_block,"map dismiss restores field control"): return
	await super.safe_intake_route()
	if c.public.stage=="morning":
		var door=c.safe07.room_for(int(c.safe07.live_row(p.peer_id).bed))
		if c.aim()==door: check(c.safe07.hint(door).contains("敲门"),"the wake view offers both door actions at the same reach")
		check(c.handbook.destination()==door and c.goal_text().contains("门外"),"on waking investigate the assigned door before revealing breakfast")

func safe07_observe(tag: String,phase: String,id: int,token: String) -> Dictionary:
	var expected={"register":"register","medical":"medical","take":"meal","eat":"safe_meal_table","meal_bowl":"safe_meal_table","closed_door":c.safe07.BED_KEYS[int(c.safe07.live_row(id).bed)],"sleep":""}
	if expected.has(phase): check(c.handbook.destination()==expected[phase] and c.goal_text()==c.safe_guidance().text,"HUD and route follow personal state: "+phase)
	return await super.safe07_observe(tag,phase,id,token)
