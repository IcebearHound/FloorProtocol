extends "res://dev/qa_maintenance.gd"
## Play through the two route preferences and a live state change inside
## the actual phone. Drive the clipped diagram using viewport events.
const Pad=preload("res://scripts/pad_caps.gd")
const Ninth=preload("res://scripts/campaign/ninth_shift.gd")

func move(plan,at: Vector2,dragging=false):
	var motion=InputEventMouseMotion.new()
	motion.position=plan.get_global_transform_with_canvas()*at
	motion.global_position=motion.position
	if dragging: motion.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion,true)
	await process_frame

func drag(plan,at: Vector2,offset: Vector2):
	for start in [true,false]:
		var button=InputEventMouseButton.new()
		button.position=plan.get_global_transform_with_canvas()*(at if start else at+offset)
		button.global_position=button.position
		button.button_index=MOUSE_BUTTON_LEFT
		button.pressed=start
		root.push_input(button,true)
		await process_frame
		if start:
			await move(plan,at+offset*.45,true)
			await move(plan,at+offset,true)
	await process_frame

func drill():
	p=game.local_player
	if not check(game.guidance.campaign_facility() and is_instance_valid(p),"rolling campaign save at 07"): return
	game.set_physics_process(false); p.set_physics_process(false)
	game.director.automatic=false; game.monsters.automatic=false
	game.pointer=TestPointer.new(); game.pointer.game=game; game.pointer.focused=true; game.pointer.engaged=true
	var guide=game.guidance
	await floor_test.wait(.44)
	await tap(KEY_R)
	await floor_test.wait(.41)
	var desk=c.panel_body.get_node_or_null("EvacuationDesk")
	if not check(is_instance_valid(desk) and game.ui_block and c.panel.is_visible_in_tree(),"R opens the live desk"): return
	var plan=desk.plan
	var box=c.panel_body.get_parent()
	check(not box.get_v_scroll_bar().visible and plan.plan_scale>6. and desk.roll.size.y>230.,"both panes fit the display %s: scale %.2f, roll %s"%[c.panel.size,plan.plan_scale,desk.roll.size])
	check(plan.pins.size()==guide.entries.size() and plan.pins.keys().all(func(key):return plan.pick(plan.pins[key])==key),"every pin is addressable even with two supply marks")
	check(plan.custody.has_area() and plan.pick(plan.custody.get_center())=="supply_campaign","custody callout")
	check(desk.index.has(guide.selected) and desk.index[guide.selected].button_pressed,"selected supply reflected in the index")
	await floor_test.shot("overview")
	await room_index(plan,guide)
	Pad.cursor=true; Pad.active=true
	check(desk.instruction.text.contains(" RT ") and desk.legend.text.contains("摇杆"),"pad cursor shows the world action after closing")
	Pad.active=false; Pad.cursor=false
	var before=guide.selected
	await move(plan,plan.pins.tape_0)
	check(desk.legend.text.contains("录音 01") and guide.selected==before,"preview a pin not in the active tab without tracking it")
	await click(plan,plan.custody.get_center())
	await floor_test.wait(.2)
	check(guide.selected=="supply_campaign" and desk.group==1 and desk.index.has("supply_campaign"),"click B-07 to enter support")
	await click(desk.pages[2])
	check(desk.index.size()==5 and guide.selected=="supply_campaign","paging does not steal the route")
	if not check(desk.index.has("tape_0"),"original reel tab"): return
	await click(desk.index.tape_0)
	await floor_test.wait(.25)
	check(guide.selected=="tape_0" and desk.goal.text.contains("录音 01") and desk.instruction.text.contains("回放"),"track a reel from the list")
	var anchor=plan.size*.5+Vector2(41.,48.)
	var initial=plan.unproject(anchor)
	await click(plan,anchor,MOUSE_BUTTON_WHEEL_UP)
	await click(plan,anchor,MOUSE_BUTTON_WHEEL_UP)
	await floor_test.wait(.23)
	check(plan.zoom>1.6 and plan.unproject(anchor).distance_to(initial)<.1 and guide.selected=="tape_0","wheel path stays under the pointer")
	var pan=plan.pan
	var slip=plan.pins.campaign_manifest
	if not Rect2(Vector2(62,62),plan.size-Vector2(159,159)).has_point(slip): slip=anchor
	await drag(plan,slip,Vector2(63,-46))
	check(plan.pan.distance_to(pan)>51 and guide.selected=="tape_0" and plan.down==Vector2.INF,"drag starting over a pin never changes selection")
	var zoom=plan.zoom
	await click(desk.routes[1])
	await floor_test.wait(.42)
	check(guide.prefer_maintenance and guide.selected.begins_with("supply_") and plan.zoom==zoom and desk.group==0,"change preference without rebuilding the map")
	check(Rect2(Vector2.ZERO,plan.size).has_point(plan.pins[guide.selected]),"selected marker follows the change of route")
	await tap(KEY_BRACKETRIGHT); await floor_test.wait(.45)
	check(desk.current==guide.selected and desk.index[guide.selected].button_pressed,"keyboard cycle keeps the index and route together")
	await floor_test.shot("switch")
	await click(plan.controls[1]); await floor_test.wait(.2)
	check(plan.zoom==1. and plan.pan==Vector2.ZERO,"full plan button resets pan and zoom")
	var s=game.state
	s.power_done=true
	s.remaining=78.3
	guide.choose_route(true)
	await floor_test.wait(.61)
	check(guide.selected=="campaign_manifest" and desk.current==guide.selected and desk.checklist.get_child(0).text.contains("✓"),"teammate restores power while map is open")
	check(desk.alarm.text.contains("01:19"),"same live closure time as the HUD")
	await click(desk.pages[1])
	var clock=Ninth.nearest(game,p,"")
	if not check(clock!="" and desk.index.has(clock),"spare clock appears after power"): return
	await click(desk.index[clock])
	await floor_test.wait(.25)
	check(guide.selected==clock and desk.instruction.text.contains("松手"),"timing hint follows nearest press")
	await floor_test.shot("ninth")
	s.spare_09={"at":s.elapsed,"signed":"值班","station":clock}
	guide.refresh()
	await floor_test.wait(.58)
	check(not desk.index.has(clock) and guide.selected==desk.current and desk.current=="campaign_manifest","press consumed elsewhere; return to route instead of stale marker")
	await click(c.panel_body.find_child("FacilityEvidence",true,false))
	await floor_test.wait(.41)
	var back=c.panel_body.find_child("FacilityBackToAction",true,false)
	if not check(is_instance_valid(back) and c.handbook.page=="records","open the incident ledger"): return
	await click(back)
	await floor_test.wait(.4)
	desk=c.panel_body.get_node_or_null("EvacuationDesk")
	if not check(is_instance_valid(desk) and guide.prefer_maintenance and desk.current=="campaign_manifest","back from evidence preserves preference"): return
	await click(desk.routes[0])
	await floor_test.wait(.23)
	check(guide.selected=="reception" and not guide.prefer_maintenance and desk.instruction.text.contains("工牌"),"front desk instruction")
	await click(desk.find_child("FacilityResumeAction",true,false))
	check(not c.panel.visible and not game.ui_block and guide.selected=="reception","resume on the local target")

func room_index(plan,guide):
	var sheet=Rect2(Vector2.ZERO,plan.size)
	var floor_bounds=Rect2(plan.origin+plan.drawing.extent.position*plan.plan_scale,plan.drawing.extent.size*plan.plan_scale)
	check(sheet.encloses(floor_bounds),"north aisle and full lift fit at reset")
	if not check(plan.banks.size()==17 and plan.banks.has("净水机房"),"all original departments and three working rooms"): return
	var tabs=plan.reserved_corners()+[plan.custody]
	for id in plan.banks:
		var nameplate=plan.banks[id]
		check(sheet.encloses(nameplate) and not tabs.any(func(t):return t.intersects(nameplate)) and plan.room_at(nameplate.get_center())==id,"distinct room tab "+id)
		tabs.append(nameplate)
	var tracking=guide.selected
	if not check(plan.floors.tabs.size()==4 and not plan.floors.tabs.any(func(button):return "B4" in button.accessibility_name),"only surveyed levels have tabs"): return
	for i in 4:
		var tab=plan.floors.tabs[i]
		var art=tab.get_theme_stylebox("normal")
		check(art is StyleBoxTexture and art.texture is AtlasTexture and art.texture.region==Rect2(plan.Sheet.Signs.index_tile(i)),"survey enamel locator "+str(i))
		check(("全图" if not i else "B%d"%i) in tab.accessibility_name,"survey locator accessible name "+str(i))
	for index in [1,2,3,0]:
		await click(plan.floors.tabs[index])
		await floor_test.wait(.18)
		check(plan.floors.chosen==index and guide.selected==tracking,"storey focus preserves selected task "+str(index))
	await click(plan,plan.banks["净水机房"].get_center())
	await floor_test.wait(.2)
	var tank=plan.Levels.place(preload("res://scripts/campaign/facility_clarifier.gd").CENTER)
	check(plan.zoom>1. and sheet.has_point(plan.project(tank)) and guide.selected==tracking,"room detail leaves current tracking intact")
	await floor_test.shot("filter-detail")
	await click(plan.controls[3]); await floor_test.wait(.2)
	var visible=sheet.has_point(plan.project(p.global_position)) and sheet.has_point(plan.project(guide.current().pos))
	for point in plan.stroke:
		if not sheet.has_point(point): visible=false
	check(visible and guide.selected==tracking,"fit route includes both ends and all turns")
	await click(plan.controls[1]); await floor_test.wait(.2)
