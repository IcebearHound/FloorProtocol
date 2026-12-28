extends "res://dev/qa_furniture_exit.gd"
## Exercise the actual Settings links, confirmation and return to movement.
func settings() -> bool:
	key(KEY_TAB); key(KEY_TAB,false); await step(8)
	if not check(c.panel.visible and c.modal_key=="handbook","TAB opens phone"): return false
	if not await ready_phone(): return false
	if c.handbook.page!="home" and not await fuel_map_click("PhoneBack",true): return false
	if not await fuel_map_click("设置"): return false
	return check(c.handbook.page=="settings","settings home")

func route():
	c.close_panel(); c.actions.finish(true); game.ui_block=false; c.paused=false; game.pointer.engaged=true
	house=c.map.get_node("Buildings/HouseA")
	p.global_position=house.to_global(AISLE["Chair_12"])
	p.target_pos=p.position; p.last_safe=p.position; p.velocity=Vector3.ZERO
	await step(12)
	var floor_pos=p.position
	var target="furniture_a02_Chair_12"
	await aim(c.targets[target])
	key(KEY_E); key(KEY_E,false); await step(60)
	if not check(c.furniture.session(1).get("key")==target,"seated on patio chair"): return
	if not await settings(): return
	await capture_endpoint("settings")
	var guide=c.five_day.phone_intro.overlay
	if is_instance_valid(guide) and guide.card.is_visible_in_tree():
		var row=c.panel_body.find_child("Settings_脱离卡点",true,false)
		if not check(not guide.card.get_global_rect().intersects(row.get_global_rect()),"network tutorial does not cover recovery"): return
	if not await fuel_map_click("Settings_脱离卡点",true): return
	await capture_endpoint("rise")
	if not await fuel_map_click("PhoneBack",true): return
	if not check(not c.furniture.session(1).is_empty() and p.collision_mask==0,"back cancels without moving"): return
	var search=c.panel_body.find_child("PhoneSettingsSearch",true,false)
	search.text="卡住"; search.text_changed.emit(search.text); await step(4)
	if not await fuel_map_click("Settings_脱离卡点",true): return
	if not await fuel_map_click("UnstuckConfirm",true): return
	if not check(not game.ui_block and not c.panel.visible and c.furniture.session(1).is_empty() and p.position.distance_to(floor_pos)<.1 and p.collision_mask==9,"search and confirm release furniture, phone and input"): return
	if not await walk_away("patio recovery"): return
	p.global_position=house.to_global(AISLE[PAIR]); p.target_pos=p.position; p.velocity=Vector3.ZERO
	await step(12)
	await aim(c.targets["furniture_a02_"+PAIR])
	Input.action_press("forward"); await step(14); Input.action_release("forward")
	await step(20)
	var start=p.position
	if not check(start.y>floor_pos.y+.25,"standing on the sofa edge"): return
	if not await settings(): return
	if not await fuel_map_click("Settings_脱离卡点",true): return
	await capture_endpoint("unstuck")
	if not await fuel_map_click("UnstuckConfirm",true): return
	print("RECOVERY ",house.to_local(start)," -> ",house.to_local(p.position))
	if not check(not game.ui_block and not c.panel.visible and p.grounded and absf(p.position.y-floor_pos.y)<.05 and c.residential_space.clear_position(c,p.position) and p.position.distance_to(start)>.7,"step down to clear ground"): return
	var landed=p.position
	c.request("unstuck")
	if not check(p.position==landed,"repeated request cannot chain movement"): return
	if not await walk_away("sofa recovery"): return
	p.remove_meta("unstuck_until")
	p.traversing=true
	landed=p.position; c.request("unstuck")
	if not check(landed==p.position and p.traversing,"cannot interrupt traversal"): return
	p.traversing=false
	# An enclosed cell surrounded by otherwise valid floor must not let the
	# player teleport through the walls, or consume a successful recovery.
	p.global_position=house.to_global(AISLE[PAIR])
	var walls=StaticBody3D.new(); c.map.add_child(walls); walls.global_position=p.position
	for i in 4:
		var wall=CollisionShape3D.new(); wall.shape=BoxShape3D.new()
		wall.shape.size=Vector3(1.2,2,.08); walls.add_child(wall)
		wall.rotation.y=i*PI*.5; wall.position=Vector3.UP+wall.basis.z*.43
	await physics_frame
	landed=p.position; c.request("unstuck")
	check(p.position==landed and not p.has_meta("unstuck_until"),"no exit: stay put, never cross a closed wall")
	for wall in walls.get_children():
		wall.shape.size.y=.26; wall.position.y=.13
	await physics_frame
	c.request("unstuck")
	check(p.position.distance_to(landed)>.7 and c.residential_space.clear_position(c,p.position),"step clear of a foot trapped by low trim")
	walls.free()
