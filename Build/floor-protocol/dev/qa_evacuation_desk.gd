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
	check(plan.floors.chosen==plan.Levels.number(p.position),"open on the operator's deck")
	check(plan.pins.keys().all(func(key):return plan.pick(plan.pins[key])==key),"local pins are addressable")
	check(plan.custody.has_area() and plan.pick(plan.custody.get_center())=="supply_campaign","custody callout")
	check(desk.index.has(guide.selected) and desk.index[guide.selected].button_pressed,"selected supply reflected in the index")
	await floor_test.shot("overview")
	await room_index(plan,guide)
	await click(plan.floors.tabs[1])
	await move(plan,Vector2(plan.size.x-15.,81.))
	await floor_test.wait(.17)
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
	var slip=plan.pins.tape_0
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
	var tracking=guide.selected
	var forms=plan.floors.tabs
	if not check(forms.size()==4 and not forms.any(func(button):return "B4" in button.accessibility_name),"only surveyed levels have tabs"): return
	for i in 4:
		var tab=forms[i]
		var art=tab.get_theme_stylebox("normal")
		check(art is StyleBoxTexture and art.texture is AtlasTexture and art.texture.region==Rect2(plan.Sheet.Signs.index_tile(i)),"survey enamel locator "+str(i))
		check(("全图" if not i else "B%d"%i) in tab.accessibility_name,"accessible floor "+str(i))
	var coverage={}
	var positions={}
	for deck in [1,2,3,0]:
		await click(forms[deck])
		await floor_test.wait(.18)
		check(plan.floors.chosen==deck and guide.selected==tracking,"change storey without tracking "+str(deck))
		var exposed=[]
		for job in guide.entries:
			if plan.Levels.private_floor(job.pos): continue
			if not deck or plan.Levels.number(job.pos)==deck: exposed.append(job.key)
		check(plan.pins.size()==exposed.size() and exposed.all(func(id):return plan.pins.has(id) and plan.pick(plan.pins[id])==id),"every and only printed objectives are addressable: "+str(deck))
		if not deck:
			check(plan.origins.size()==3 and plan.banks.is_empty() and plan.compact,"storeys are separate maps on the overview")
			var prior=0.
			for i in [1,2,3]:
				var room=plan.plates[i].extent
				var bounds=Rect2(plan.origins[i]+room.position*plan.plan_scale,room.size*plan.plan_scale)
				check(sheet.encloses(bounds) and bounds.position.y>prior,"distinct strip with all walls: B%d"%i)
				prior=bounds.end.y
			check(exposed.all(func(id):return coverage.has(id)),"every objective appears on its own storey")
			await floor_test.shot("three-prints")
			continue
		for id in exposed: coverage[id]=true
		var dimensions=plan.drawing.extent
		check(sheet.encloses(Rect2(plan.origin+dimensions.position*plan.plan_scale,dimensions.size*plan.plan_scale)),"fit includes the entire storey")
		check(plan.origins.size()==1 and plan.origins.has(deck),"only one storey in detail")
		check(plan.drawing.rooms.size()==[0,47,59,40][deck],"no missing rooms or unlisted gallery: B%d"%deck)
		var tabs=plan.reserved_corners()
		if plan.custody.has_area(): tabs.append(plan.custody)
		for room in plan.drawing.rooms:
			check(room.level==deck and room.title!="07-乙" and room.die.has_area(),"physical door legend "+room.id)
		for id in plan.INDEX[deck][0]+plan.INDEX[deck][1]:
			if not check(plan.banks.has(id),"index includes "+id): return
			var plate=plan.banks[id]
			check(sheet.encloses(plate) and not tabs.any(func(t):return t.intersects(plate)) and plan.room_at(plate.get_center())==id,"distinct room tab "+id)
			tabs.append(plate)
		var well=plan.Levels.WELLS[0]
		positions[deck]=plan.project(plan.Levels.corner(well,0.,plan.Levels.datum(deck),1.5))
	check(positions.size()==3,"A stair present on all sheets")
	await click(forms[3]); await floor_test.wait(.17)
	await click(plan,plan.banks.b3_32.get_center())
	await floor_test.wait(.2)
	var bay=plan.labels.b3_32.bounds.get_center()
	var tank=Vector3(bay.x,plan.Levels.datum(3),bay.y)
	check(plan.zoom>1. and sheet.has_point(plan.project(tank)) and guide.selected==tracking,"zoom to water treatment without changing tasks")
	await floor_test.shot("filter-detail")
	await click(plan.controls[3]); await floor_test.wait(.2)
	var visible=sheet.has_point(plan.project(p.global_position)) and sheet.has_point(plan.project(guide.current().pos))
	for path in plan.paths:
		for point in path:
			if not sheet.has_point(point): visible=false
	if plan.Levels.number(p.position)!=plan.Levels.number(guide.current().pos):
		check(plan.compact and plan.paths.size()>1,"cross-deck route breaks at its half landing")
		for path in plan.paths:
			for i in range(1,path.size()):
				check(path[i-1].distance_to(path[i])<plan.plan_scale*2.1,"no ruled line through the floor")
		check(guide.walking_distance(guide.current())>p.position.distance_to(guide.current().pos),"actual walking distance includes stairs")
	check(visible and guide.selected==tracking,"fit route includes both ends and all turns")
	await click(forms[1]); await floor_test.wait(.2)
