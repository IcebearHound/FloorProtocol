extends "res://dev/qa_maintenance.gd"
## Real letterbox-free viewport. A readable drawing with an offset hit
## test is not a pass: choose the visible pouch with a root mouse event.
const Strip=preload("res://scripts/shift_strip.gd")

func drill():
	p=game.local_player
	if not check(game.guidance.campaign_facility() and is_instance_valid(p),"facility handover"): return
	game.director.automatic=false; game.monsters.automatic=false
	game.pointer=TestPointer.new(); game.pointer.game=game; game.pointer.focused=true; game.pointer.engaged=true
	await floor_test.wait(.6)
	var hud=game.hud
	var surface=hud.canvas
	var extent=root.get_visible_rect().size
	var tr=surface.get_global_transform_with_canvas()
	print("FIELD ",extent," ",tr)
	check((tr*Vector2(720,450)).distance_to(extent*.5)<.6,"reticle centered on the lens")
	check(absf(tr.x.length()-tr.y.length())<.001,"unwarped physical dials")
	var frame=preload("res://scripts/field_frame.gd")
	check((tr*frame.screen(surface)).is_equal_approx(root.get_visible_rect()),"full-screen fade reaches all four edges")
	check((tr*frame.offset(surface,frame.NW)).length()<.01,"compass sits at the visible corner")
	var aim=extent*.5+Vector2(-262,-48)
	var point=p.camera.project_position(aim,3.)
	var hit=Strip.projection(p.camera,point,surface.scale,false,surface.position)
	check((tr*hit).distance_to(aim)<1.1,"corner pin still on the projected world pixel")
	await floor_test.shot("approach")
	hud.open_modal("settings")
	hud.tasks.enqueue(hud.tasks.message("交接完成",""))
	await floor_test.wait(.5)
	var settings=hud.modal_controls.find_child("BloodlinesSettings",true,false)
	if not check(is_instance_valid(settings),"facility pause opens"): return
	var ticket=settings.find_child("WatchBreak",true,false)
	if not check(ticket and ticket.is_visible_in_tree() and not c.ui.visible,"only the campaign ticket is visible"): return
	check(not hud.tasks.card.visible and not hud.tasks.pending.is_empty(),"task receipts wait behind the ticket")
	var actions=settings.find_children("*","Button",true,false).filter(func(b): return b.is_visible_in_tree() and b.text in ["继续游戏","返回主菜单","保存并返回主菜单"])
	check(actions.size()==2 and ticket.resume_key in actions and settings.find_child("PauseLeave",true,false) in actions,"one resume and one campaign exit, no shift footer")
	var place=settings.get_global_transform_with_canvas()
	check(is_equal_approx(place.x.length(),place.y.length()) and (place*(settings.size*.5)).distance_to(extent*.5)<1.,"settings receive only one compensation")
	await floor_test.shot("settings")
	hud.close_modal()
	await floor_test.wait(.33)
	check(not is_instance_valid(ticket) and c.ui.visible,"closing retires the ticket and restores the facility HUD")
	check(hud.tasks.card.visible,"deferred task receipt returns in the field")
	hud.tasks.clear()
	var chest=c.facility_story.custody
	var area=game.world.targets.supply_campaign.position
	floor_test.pose(chest.to_global(Vector3(0,-chest.global_position.y,1.54)),area)
	await floor_test.wait(.19)
	if p.aim_target()!="supply_campaign" and not reach("supply_campaign"): return
	await key_event(KEY_E,true); await floor_test.wait(2.6); await key_event(KEY_E,false)
	await floor_test.wait(.5)
	var view=hud.backpack.storage_view
	if not check(view.at_case() and chest.inspection.lens.current,"B-07 opens on the live camera"): return
	var aid=chest.inspection.wells.aid
	var image=chest.inspection.lens.unproject_position(aid.to_global(Vector3(0,.025,0)))
	var outline=tr*view.cell(1,0).get_center()
	check(image.distance_to(outline)<1.,"pouch and outline coincide")
	await floor_test.shot("locker")
	var stock=game.state.containers.supply_campaign.items
	var previous=stock.aid
	await click(root_control(),image)
	await floor_test.wait(.52)
	check(p.camera.current and not view.at_case() and game.storage.intent(p,chest.KEY).get("item","")=="aid" and stock.aid==previous,"select visible pouch without consuming its contents")
	await floor_test.shot("pick")
	await tap(KEY_ESCAPE)

func root_control() -> Control:
	var full=Control.new()
	full.mouse_filter=Control.MOUSE_FILTER_IGNORE
	root.add_child(full)
	return full
