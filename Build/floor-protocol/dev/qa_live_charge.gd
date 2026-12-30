extends "res://dev/qa_hallway_hud.gd"
## Post-forecourt fixture only. From the kitchen approach onward the player
## really aims, draws, holds, releases, adjusts position and resumes with E.
const Items=preload("res://scripts/campaign/physical_items.gd")
var panel
var heard=false

func capture(label: String):
	await RenderingServer.frame_post_draw
	var snap=root.get_texture().get_image()
	check(snap.save_webp(dir.path_join(label+".webp"),false,.95)==OK,"rendered "+label)
	print("CHARGE ",label," event=",c.public.five_day.event," ratio=",panel.last_level,
		" load=",panel.deflection," live=",panel.closed," seat=",panel.plug.thrust,
		" reach=",panel.plug.reach," held=",c.five_day.local_hold," aim=",c.aim(),
		" item=",p.inventory.equipped," UI=",game.ui_block," modal=",c.modal_key)

func until(fraction: float) -> bool:
	var echo=InputEventKey.new()
	echo.physical_keycode=KEY_E; echo.keycode=KEY_E; echo.pressed=true; echo.echo=true
	var deadline=Time.get_ticks_msec()+35000
	var start=float(c.public.total_time)
	while panel.last_level<fraction and Time.get_ticks_msec()<deadline and float(c.public.total_time)-start<7.:
		Input.parse_input_event(echo); Input.flush_buffered_events()
		await process_frame
		heard=heard or panel.contact.playing
	return check(panel.last_level>=fraction,"real hold reaches "+str(fraction))

# Compare weighted vertices from the actual mirrored grip with the outer
# envelope of the rubber ribs. The wrist transform alone cannot detect a gap.
func skin_clearance(line):
	var hand=line.hand
	var mesh=hand.mesh
	var data=mesh.mesh.surface_get_arrays(0)
	var joints=[]
	var inverse=line.body.global_transform.affine_inverse()*mesh.global_transform
	for i in mesh.skin.get_bind_count():
		var bone=mesh.skin.get_bind_bone(i)
		if bone<0: bone=hand.rig.find_bone(mesh.skin.get_bind_name(i))
		joints.append(inverse*hand.rig.get_bone_global_pose(bone)*mesh.skin.get_bind_pose(i))
	var nearest=INF
	var samples=0
	var vertices=data[Mesh.ARRAY_VERTEX]
	var bones=data[Mesh.ARRAY_BONES]
	var weights=data[Mesh.ARRAY_WEIGHTS]
	var stride=roundi(float(bones.size())/vertices.size())
	for i in vertices.size():
		var at=Vector3.ZERO
		for j in stride:
			var k=stride*i+j
			if weights[k]>.00001: at+=(joints[bones[k]]*vertices[i])*weights[k]
		if at.z<.046 or at.z>.19: continue
		var radius=.027 if at.z<.074 else .028 if at.z<.078 else .029
		nearest=minf(nearest,(Vector2(at.x,at.y).length()-radius)*line.body.global_basis.x.length())
		samples+=1
	print("SKIN shell_vertices=",samples," minimum_mm=",nearest*1000.)
	check(samples>400 and nearest>-.0003 and nearest<.002,"left palm touches without penetrating the rib envelope")

func resume_check():
	var saved="user://qa-live-charge.json"
	var loaded=c.State.new()
	if not check(c.model.save_game(saved) and loaded.load_game(saved),"partial charge survives a disk save/load"): return
	var view=loaded.public_view()
	var old=panel.last_level
	panel.reset_reading(); panel.visuals(view)
	check(is_equal_approx(panel.last_level,old) and not panel.closed and not panel.plug.visible and not panel.contact.playing and panel.deflection==0.,"restoring a partial hold restores energy, not contact")
	check(int(view.five_day.holds.charge.actor)==p.peer_id and Items.owned(view,p.peer_id).get("portable_power",0)==1,"restored charge owned by same operator")

func report_cue(expected: String):
	var cue=c.interaction_indicator
	if not check(cue.visible and cue.card_layout=="outlet" and cue.status_label.text==expected,"compact hold action: "+expected): return
	var rect=cue.get_global_rect()
	var screen=p.camera.get_viewport().get_visible_rect()
	var hold=cue.current
	check(screen.encloses(rect) and rect.encloses(cue.status_label.get_global_rect()),"whole prompt within the viewport")
	check(hold.key=="E" and cue.dial.is_visible_in_tree() and rect.encloses(cue.dial.get_global_rect()) and cue.key_label.text==cue.Pad.label("E"),"mapped hold key and progress ring stay together")
	check(c.icon_hints.work.is_empty() and "[ 按住 E ]" not in c.prompt.text and not c.icon_hints.is_visible_in_tree(),"no second command strip across the plug")
	check(not cue.title_label.visible and not cue.amount_label.visible and not cue.tip_label.visible and c.objective.is_visible_in_tree(),"task named once, actual pack displays percent")
	check(absf(float(hold.progress)-panel.last_level)<.035 and "便携电源" in cue.dial.accessibility_name,"accessible ring shows the authoritative counter")
	var direction=p.camera.unproject_position(panel.needle.global_position)
	var safe=not rect.grow(45.).has_point(direction)
	for depth in [0.,.105,.24]:
		var at=panel.plug.body.to_global(Vector3(0,0,depth))
		var projected=p.arm_motion.view_camera.unproject_position(at)/Vector2(p.arm_motion.viewport.size)
		safe=safe and not rect.grow(46.).has_point(projected*screen.size)
	check(safe,"prompt clears the coil, coupling and fingers")
	# The slack loop and both wrists are in the hands viewport, not the
	# wall camera. Inspect the live cable surface, including its return bend.
	var arms=p.arm_motion
	var scale_to_hud=screen.size/Vector2(arms.viewport.size)
	var pack=arms.item_models.portable_power.get_child(0)
	var clear=rect.grow(46.)
	for hand in [panel.plug.hand,arms.hand]:
		var wrist=hand.bone_pose(hand.wrist).origin
		check(not clear.has_point(arms.view_camera.unproject_position(wrist)*scale_to_hud),"clear of charging wrist "+hand.clip)
	check(not clear.has_point(arms.view_camera.unproject_position(pack.get_node("Charge").global_position)*scale_to_hud),"pack percent remains readable")
	var cable=panel.plug.stage.get_node("Flex")
	var points=cable.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var margin=rect.grow(10.)
	var lead_clear=not points.is_empty()
	for v in points:
		if margin.has_point(arms.view_camera.unproject_position(cable.to_global(v))*scale_to_hud):
			lead_clear=false
			break
	check(lead_clear,"live charging lead clears the dial")
	print("CUE ",root.size," box=",rect," status=",cue.status_label.text," accessible=",cue.dial.accessibility_name)

func report_fit():
	var line=panel.plug
	if not check(line.visible and line.load_on and line.thrust>.99 and is_instance_valid(line.body),"live pins locked"): return
	report_cue("松开暂停")
	var arms=p.arm_motion
	var holder=arms.item_models.portable_power.get_child(0)
	var aim=p.camera.unproject_position(line.to_global(line.Parts.FAIRLEAD))
	var tail=arms.view_camera.unproject_position(line.fairlead)/Vector2(arms.viewport.size)
	var error_px=aim.distance_to(tail*p.camera.get_viewport().get_visible_rect().size)
	var miss=line.body.global_position.distance_to(holder.to_global(line.Battery.INLET))
	check(error_px<1. and miss<.001,"both cable ends seated in their respective cameras")
	for side in [-1,1]:
		var point=line.pins.to_global(Vector3(.011*side,0,-.019))
		var contact=holder.to_global(line.Battery.INLET+Vector3(-.008,0,-.011*side))
		check(point.distance_to(contact)<.0002,"keyed pins meet conductor after turn "+str(side))
	check(line.hand.visible() and arms.hand.visible() and line.grip_error<.003 and arms.grip_error<.003,"left hand on grip, right supporting actual pack")
	skin_clearance(line)
	check(absf(float(holder.get_meta("meter",-500))*.01-panel.last_level)<.035,"digital meter agrees with authority")
	check(panel.deflection>.48 and panel.needle.rotation.z<0.,"moving coil sweeps under load")
	print("FIT camera_px=",error_px," inlet_mm=",miss*1000.," left_mm=",line.grip_error*1000.," right_mm=",arms.grip_error*1000.," display=",holder.get_meta("meter"))

func review_worktop(stand: Vector3):
	var visual=c.map.get_node("Buildings/A02")
	var rack=visual.get_node_or_null("KitchenJoinery")
	var upper=c.wardrobe.cabinets.rig("cabinet_housea_kitchen_upper")
	if not check(is_instance_valid(rack) and is_instance_valid(upper) and upper.leaves.size()==2,"original kitchen and both pivot fronts"): return
	var offset=preload("res://scripts/campaign/huaiyin_camera_layout.gd").OFFSET
	var seam=upper.to_local(visual.to_global(Vector3(9.16184,1.97842,-10.99578)-offset))
	print("LACQUER meeting stile in cabinet metres=",seam)
	check(seam.length()<.004,"wardrobe cut and door skins share the original meeting stile")
	for leaf in upper.leaves:
		var skin=leaf.node.get_node_or_null("PressedAsh")
		if not check(is_instance_valid(skin) and skin.mesh.get_surface_count()==2 and skin.transform.basis.determinant()!=0.,"textured paint and hardware are batched per original leaf"): continue
		check(skin.global_position.distance_to(visual.global_position)<.003 and skin.global_basis.is_equal_approx(visual.global_basis),"installed at the source pivot's rest pose")
	var stone=false
	for path in ["Kitchen"]:
		var original=visual.get_node(path)
		for i in original.mesh.get_surface_count():
			var mat=original.get_active_material(i) as StandardMaterial3D
			if mat and mat.albedo_texture==preload("res://assets/scullery/gabbro.png"): stone=true
	check(stone,"stone grain on original countertop, not a floating plane")
	p.global_position=stand
	await create_timer(.18).timeout
	var d=visual.to_global(Vector3(8.99,1.762,-11.823)-offset)-p.camera.global_position
	var yaw=atan2(-d.x,-d.z)
	var pitch=atan2(d.y,Vector2(d.x,d.z).length())
	p.apply_mouse_look(Vector2(wrapf(p.yaw-yaw,-PI,PI),p.pitch-pitch)/game.sensitivity)
	await create_timer(.25).timeout
	await capture("joinery")
	check(c.aim()=="pantry" and c.prompt.text.is_empty(),"ordinary worktop has no phantom E battery action")
	check(not c.permitted("ups","","pantry") and not c.actions.collect("pantry",true).any(func(a): return a.action=="ups"),"worktop and host agree on the unavailable legacy action")
	var copy=c.State.new()
	copy.data=c.model.data.duplicate(true)
	var previous=[copy.data.supplies.battery,copy.data.power]
	copy.act("ups")
	check(previous==[copy.data.supplies.battery,copy.data.power] and not copy.flag("ups"),"a stale UPS request spends nothing")

func drill():
	await create_timer(.5).timeout
	c.State.FiveDay.enter(c.model,"D2-03")
	c.five_day.initialize_event()
	var f=c.model.data.five_day
	f.done={"register":true,"cart":true,"empty":true,"manager":true,"rollcall":true,"isolate":true,"power":true}
	f.world.fuel.registered=true; f.world.fuel.gate=1.
	c.State.FiveDay.apply_effects(c.model,"D2-03","power",{"id":1})
	c.five_day.fuel.effect("D2-03","power",{"id":1})
	Items.effect(c.five_day,"D2-03","power",1)
	c.handbook.phone.lock.load_profile(); c.handbook.phone.lock.configured=true; c.handbook.phone.lock.unlocked=true
	c.close_panel(); c.sync_state(); c.five_day.update_visuals(0.)
	panel=c.five_day.fuel.charge_panel
	var stand=c.five_day.approach("kitchen_charge")
	await review_worktop(stand)
	await aim_at(stand,panel.KEY)
	await capture("outlet")
	if not check(c.aim()==panel.KEY and Items.owned(c.public,1).get("portable_power",0)==1 and p.inventory.equipped!="portable_power","operator owns exactly one stowed pack"): return
	check(not panel.plug.visible and panel.target.collision_layer==4,"no floating end on an empty palm")
	await tap(KEY_E); await create_timer(.87).timeout
	await capture("approach")
	if not check(p.inventory.equipped=="portable_power" and not c.public.five_day.holds.has("charge") and not p.inventory.bag_open,"single tap only draws the pack"): return
	check(panel.plug.visible and panel.plug.thrust==0. and panel.last_level==0.,"line up before any charge")
	report_cue("按住充电")
	await key_event(KEY_E,true)
	var started=await until(.32)
	await capture("first-pass")
	if started: report_fit()
	await key_event(KEY_E,false)
	if not started: return
	await create_timer(.6).timeout
	var partial=panel.last_level
	await create_timer(.29).timeout
	await capture("released")
	check(c.goal_text()=="接上电源，继续充电","release offers continuation rather than pretending the line is still live")
	check(panel.last_level==partial and partial<.6 and panel.plug.thrust==0. and not panel.closed and panel.deflection<.01,"withdrawn pins, coil returns, actual progress retained")
	report_cue("按住继续")
	resume_check()
	p.apply_mouse_look(Vector2(1.12,0.)/game.sensitivity)
	await create_timer(.48).timeout
	check(not panel.plug.visible and (not is_instance_valid(panel.plug.stage) or not panel.plug.stage.visible) and panel.last_level==partial,"turn away: no loose cord or drain")
	root.size=Vector2i(1280,720)
	await create_timer(.27).timeout
	await aim_at(stand+Vector3(.26,0,-.31),panel.KEY)
	if not check(c.aim()==panel.KEY,"ordinary ray from second approach"): return
	await key_event(KEY_E,true)
	var resumed=await until(.66)
	await capture("current")
	check(c.objective.text=="等五格灯全亮","live objective watches the wall, not the route home")
	if resumed: report_fit()
	var full=resumed and await until(1.)
	await key_event(KEY_E,false)
	await create_timer(.47).timeout
	await capture("complete")
	check(heard,"spatial contact heard at engagement")
	check(full and c.public.five_day.event=="D2-04" and c.public.five_day.branches.get("backup_charged",false),"full charge reaches next event")
	check(panel.target.collision_layer==0 and not panel.plug.visible and not is_instance_valid(panel.plug.stage),"reclaimed hand and lead, spent wall hitbox disabled")
	check(panel.segments.all(func(cell): return cell.material_override==panel.ready),"five latched windows at 100 percent")
	check(Items.owned(c.public,1).get("portable_power",0)==1,"no second pack created or lost")
	var cue=c.interaction_indicator
	check(not cue.visible or cue.key_label.text!="E","no stale E action after detachment")
	# The facility terminal happens to share the charge id, not this layout.
	cue.reset()
	cue.present(preload("res://scripts/interaction_feedback.gd").hold("charge","终端",2.,.7,true,"facility"))
	check(cue.title_label.visible and cue.card_layout=="instrument" and cue.key_label.text=="E" and cue.dial.accessibility_name=="","next unrelated charger retains ordinary controls")
