extends "res://dev/qa_hallway_hud.gd"
## Real campaign anchors, navigation, player and host sight checks on an
## isolated map. Stage the story facts, not the marker or the observation.
const Markers=preload("res://scripts/campaign/world_markers.gd")
var marks

func pose(at: Vector3,towards: Vector3,offset: float=0.):
	p.global_position=at
	var look=towards-p.camera.global_position
	p.yaw=atan2(-look.x,-look.z)+offset
	p.pitch=atan2(look.y,Vector2(look.x,look.z).length())
	p.rotation.y=p.yaw
	p.camera.rotation=Vector3(p.pitch,0,0)
	c.aim_frame=-1

func snap(tag: String):
	for i in 8: await process_frame
	var route=c.handbook.navigation_route()
	print("GUIDE ",tag," key=",c.handbook.destination()," status=",route.status," turn=",c.instrument.turn," arrows=",marks.trail.strokes.size()," cue=",marks.trail.caption," ",marks.trail.instruction," aim=",c.aim())
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		var shot=root.get_texture().get_image()
		check(shot.save_webp(dir.path_join(tag+".webp"),false,.93)==OK,"capture "+tag)

func anchored(at: Vector3) -> bool:
	return marks.visible and marks.marker_labels.any(func(label):
		return label.has("anchor") and label.anchor.distance_to(p.camera.unproject_position(at))<1.)

func stage(event: String,done: Array):
	var rules=c.State.FiveDay
	c.model.data.five_day.history=rules.catalog().keys().slice(0,rules.catalog().keys().find(event))
	rules.enter(c.model,event)
	c.five_day.initialize_event()
	for key in done: c.model.data.five_day.done[key]=true
	c.public=c.model.public_view()
	c.update_stage()
	c.five_day.update_visuals(0.)

func shop():
	var w=c.five_day
	stage("D1-05",["map","flashlight"])
	var f=c.model.data.five_day
	var seq=w.visitors.shop_sequence
	var at=w.approach("shop_window")
	var window=c.targets.five_shop_window
	preload("res://scripts/campaign/physical_items.gd").reconcile(c)
	c.public=c.model.public_view()
	p.inventory.equipped="flashlight"
	for i in 4: p.held_item.update(p,.25)
	pose(at,window.global_position)
	p.flashlight=true
	w.visitors.tick()
	if not check(f.world.actors.has("shop_customer"),"trying the lamp at the nearby pane starts the sale"): return
	f.world.actors.shop_customer.shop_line=seq.LINES.size()
	c.public=c.model.public_view()
	w.update_visuals(0.)
	var guest=w.actors.shop_customer
	seq.face_window(guest,.2)
	var bag=seq.evidence_bag()
	if not check(is_instance_valid(bag),"customer carries the transparent bag"): return
	at.z=window.global_position.z-.72
	pose(at,bag.global_position)
	await snap("shop")
	print("BAG contact=",marks.contact," current=",p.camera.unproject_position(bag.global_position))
	check(anchored(bag.global_position) or marks.contact.distance_to(p.camera.unproject_position(bag.global_position))<1.,"the tip follows the bag, not the window")
	check(seq.bag_lit(p) and w.interaction.looking(p,window,true,bag),"aiming the torch at the marked bag is valid")
	p.flashlight=false
	for i in 14: w.interaction.tick(.1)
	check(not f.done.has("bag"),"wider observation never counts an unlit bag")
	p.flashlight=true
	for i in 14: w.interaction.tick(.1)
	check(f.done.has("bag"),"a sustained beam through the glass records the bag")
	p.flashlight=false
	p.inventory.equipped="none"

func forecourt():
	var w=c.five_day
	stage("D2-03",["register","cart","tag"])
	var f=c.model.data.five_day
	var bay=w.fuel.inspection_point()
	var window=c.targets.five_fuel_window
	var place=w.approach("fuel_window")+Vector3(0,0,5.)
	pose(place,bay,PI)
	await snap("forecourt-turn")
	check(not w.fuel.observing_empty(p.peer_id) and marks.marker_labels.any(func(label): return "三号位" in label.text),"the wider zone points to the bay; turning away is not evidence")
	pose(place,bay,deg_to_rad(26.))
	await snap("forecourt")
	check(not c.Reach.accessible(p,window) and w.request_context(p.peer_id,"fuel_window").is_empty(),"ordinary hand reach stays short")
	check(w.fuel.observing_empty(p.peer_id),"peripheral bay view from six metres back")
	for i in 6: w.interaction.tick(.1)
	check(not f.done.has("empty"),"a short glance alone cannot award the clue")
	for i in 8: w.interaction.tick(.1)
	check(f.done.has("empty"),"host accepts a sustained view without returning to the window dot")

func drill():
	for control in c.objective_hud.get_parent().get_children():
		if control.get_script()==Markers: marks=control
	if not check(is_instance_valid(marks),"field waypoints installed"): return
	await create_timer(.45).timeout
	game.set_physics_process(false)
	p.set_physics_process(false)
	c.set_physics_process(false)
	await snap("opening")
	check(not marks.trail.badge.is_finite(),"phone tasks have no walking directions")
	c.handbook.tracked_place="home_door"
	var route=c.handbook.navigation_route()
	if check(route.status=="ready" and route.path.size()>2,"indoor route to the entrance"):
		var facing=route.path[Markers.next_leg(route.path,p.global_position)]
		pose(p.global_position,facing+Vector3.UP*1.25)
		await snap("bedroom")
		check(marks.trail.badge.is_finite() and not marks.trail.bounds.intersects(marks.reserved),"indoor direction stays clear of the objective")
	c.handbook.tracked_place=""
	await shop()
	await forecourt()
	var w=c.five_day
	var alley=w.alley
	var panel=c.targets.five_alley_panel.global_position
	stage("D2-04",["call"])
	check(c.handbook.destination()=="five_alley_panel","automatic guidance leads to the breaker")
	var corner=c.ORIGIN+alley.GATE+Vector3(-7.5,0.,8.4)
	pose(corner,corner+Vector3(5.,.65,-4.8))
	await snap("corner")
	pose(c.ORIGIN+alley.GATE+Vector3(-2.,0.,13.),panel,-.11)
	await snap("approach")
	check(anchored(alley.fittings.scanner.global_position),"pin stays on the tester rather than its walking position")
	check(marks.bend.is_finite(),"first corner and exact target coexist")
	check(marks.trail.strokes.size()>=3 and marks.trail.anchor.is_finite() and "配电箱" in marks.trail.caption,"walkable trail under the labelled approach")
	pose(p.global_position,panel,PI)
	await snap("back")
	check(marks.trail.strokes.is_empty() and "回头" in marks.trail.instruction and marks.marker_labels.is_empty(),"one turn-back instruction, no mirrored floor arrows")
	pose(c.ORIGIN+alley.GATE+Vector3(0.,0.,-1.),panel,-.18)
	await snap("panel")
	check(anchored(alley.panel_point()),"physical fuse box marked in the lane")
	pose(p.global_position,p.global_position+p.global_basis*Vector3(0,0,-3.))
	await snap("paving")
	check(marks.trail.strokes.size()>=3 and marks.trail.anchor.is_finite(),"looking down reveals the paved approach at the player's feet")
	var at=w.approach("alley_panel")
	pose(at,panel)
	await snap("contact")
	check(not marks.trail.badge.is_finite(),"no footsteps over the hands")
	check(marks.contact.distance_to(p.camera.unproject_position(alley.panel_point()))<1. and marks.marker_labels.is_empty(),"the live tool stays marked without a second caption")
	var hands=alley.fittings
	for step in [1,2,3]:
		c.public.five_day.world.alley.step=step
		check(alley.panel_point()==[hands.black_tab,hands.grip,hands.lever][step-1].global_position,"real control for step "+str(step))
	var f=c.model.data.five_day
	for key in ["isolate","module","cover","light"]: f.done[key]=true
	alley.effect("D2-04","light",{"id":p.peer_id})
	c.model.data.total_time+=2.6
	alley.tick(.1)
	c.public=c.model.public_view()
	w.update_visuals(0.)
	await snap("glance")
	check(not marks.trail.badge.is_finite(),"no footsteps into the reveal")
	check(marks.visible and not marks.marker_labels.is_empty() and not marks.bend.is_finite(),"lamp reveal directs the gaze, not a walk towards the exit")
	pose(at,alley.figure_point(),.12)
	await snap("figure")
	check(anchored(alley.figure_point()+Vector3.UP*.51),"reveal follows the real figure above her face")
	var actor=w.actors.alley_figure
	var state=f.world.actors.alley_figure
	pose(c.ORIGIN+alley.PANEL+Vector3(3.3,-1.09,.3),alley.figure_point(),deg_to_rad(45.))
	check(alley.witnessed(),"peripheral view from the side of the lane")
	alley.move("alley_figure",actor,state,.016)
	check(state.phase=="turn","the visible turn starts before the timeout")
	c.model.data.total_time+=2.
	alley.move("alley_figure",actor,state,.016)
	c.public=c.model.public_view()
	w.update_visuals(0.)
	check(state.phase=="pursuit" and c.handbook.destination()=="five_shop_safe","escape route wins over the optional cord")
	pose(at,c.ORIGIN+alley.GATE+Vector3(0.,1.4,0.))
	await snap("escape")
	check(not marks.marker_labels.any(func(label): return "巷子尽头" in label.text),"no stale gaze target in a pursuit")
	pose(c.ORIGIN+alley.GATE+Vector3(-3.,0.,11.),panel)
	check(alley.safe_team(),"leaving by the shop forecourt counts")
	var saved=actor.global_position
	actor.global_position=p.global_position+Vector3.FORWARD*8.
	check(not alley.safe_team(),"a close pursuer still prevents escape")
	actor.global_position=saved
	for i in 16: alley.tick(.1)
	check(f.done.has("escape") and not f.done.has("wedge"),"settled escape is awarded without standing on a single point")
	check(c.handbook.destination()=="five_seventh_door","escape leads to the stair landing for the required visit before bed")
	c.handbook.open("map",false)
	await process_frame; await process_frame
	check(not marks.is_visible_in_tree(),"phone hides the guide")
	c.close_panel()
	print("WAYPOINTS ",floor_test.failed," failures")
