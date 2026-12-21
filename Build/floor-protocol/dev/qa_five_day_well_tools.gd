extends "res://dev/qa_five_day_well_geometry.gd"
func look(station: String):
	var at=c.five_day.station_target(station).global_position; var p=game.local_player
	var direction=(at-p.position-Vector3.UP*1.64).normalized()
	p.yaw=atan2(-direction.x,-direction.z); p.pitch=asin(direction.y); p.rotation.y=p.yaw; p.camera.rotation=Vector3(p.pitch,0,0); await step(); await frames()

func step():
	await super.step()
	# Rendering is disabled at the director in this fixture. Present the
	# same public snapshot that a production frame supplies to the trolley.
	c.public=c.model.public_view()
	c.five_day.underground.tools_line.visuals()

func run():
	root.unfocusable=true; game=load("res://scenes/main.tscn").instantiate(); root.add_child(game); await frames(); c=game.campaign
	c.model.save_path="user://qa-five-day-well-tools.json"; await game.campaign_loading.begin(false); await frames()
	game.set_process(false); game.set_physics_process(false); c.set_process(false); game.local_player.set_physics_process(false)
	# Keep the actual prepared actors and body tokens from campaign loading.
	c.paused=false; c.failure=false
	var w=c.five_day; var u=w.underground; var line=u.tools_line; var p=game.local_player; var f=c.model.data.five_day
	c.State.FiveDay.enter(c.model,"D5-03"); w.initialize_event(); c.public=c.model.public_view(); w.update_visuals(0); await frames()
	if line.state().is_empty():
		push_error("missing guide state"); quit(2); return
	check(line.body.visible and line.guide.visible,"indexed toolbox and actual exterior cable exist at staging point")
	fit_line(line,"loading bay")
	await scene_capture("runout",c.ORIGIN+Vector3(-21.43,1.19,-22.49),c.ORIGIN+Vector3(-20.4,1.51,-18.4))
	await approach("bypass_indicator"); c.request("five_well_tools","send",""); await step()
	check(line.state().mode=="outbound" and line.state().progress>0,"inside House controller releases pre-staged toolkit")
	for i in 150: await step()
	check(line.state().progress>.2 and line.state().progress<1,"toolbox physically travels between endpoints rather than teleporting")
	var obstacle=StaticBody3D.new(); w.root.add_child(obstacle); obstacle.position=line.START.lerp(line.END,line.state().progress+.1); var collision=CollisionShape3D.new(); collision.shape=BoxShape3D.new(); collision.shape.size=Vector3(1,2,.2); obstacle.add_child(collision); await frames()
	for i in 100: await step()
	var stopped=float(line.state().progress); for i in 30: await step()
	fit_line(line,"obstructed")
	check(line.state().blocked and line.state().progress==stopped,"solid obstruction stops real toolkit without crossing wall")
	obstacle.queue_free(); await frames()
	for i in 700:
		await step()
		if line.state().mode=="at_well": break
	check(line.state().mode=="at_well" and line.body.position.distance_to(line.END)<.01,"cleared guide reaches physical well-mouth pickup point")
	fit_line(line,"arrival")
	await scene_capture("tool-guide",c.ORIGIN+Vector3(-23,3,-22),c.ORIGIN+Vector3(-20.4,1.3,-24))
	p.position=c.ORIGIN+Vector3(-20.4,.2,-25.3); await look(line.KEY)
	check(c.aim()==line.KEY,"real camera selects source Toolbox mesh at delivery point")
	await scene_capture("delivered-toolbox",c.ORIGIN+Vector3(-21.2,1.9,-25.3),line.body.global_position)
	c.request("five_well_tools","take",""); await step()
	check(line.trolley.is_visible_in_tree() and not line.sling.is_visible_in_tree(),"the empty roller stays on the beam when the box is taken")
	check(line.state().mode=="taken" and line.state().token==c.member_tokens[1] and f.items.get("well_tools",false) and not line.body.visible,"physical pickup stores one identity-bound toolkit and removes world duplicate")
	c.request("five_well_tools","take",""); check(line.state().holder==1,"repeated pickup cannot duplicate toolkit")
	check(c.model.valid(c.model.data),"toolkit custody passes production save validation")
	c.model.save_game(); var saved=c.State.new(); check(saved.load_game(c.model.save_path) and saved.data.five_day.world.well_tools.mode=="taken","toolkit custody survives actual JSON serialization")
	var token=c.member_tokens[1]; c.member_tokens[1]="replacement-carrier"; await step()
	fit_line(line,"recovery")
	check(line.state().mode=="returning" and not f.items.get("well_tools",false) and line.body.visible,"lost carrier identity returns real toolkit to guide for recovery")
	c.member_tokens[1]=token; p.position=c.ORIGIN+Vector3(-19.6,.2,-22)
	for i in 700:
		await step()
		if line.state().mode=="ready": break
	check(line.state().mode=="ready" and line.body.position.distance_to(line.START)<.01,"toolkit returns to original accessible staging point")
	await approach("bypass_indicator"); c.request("five_well_tools","send",""); for i in 100: await step()
	c.request("five_well_tools","recall",""); for i in 120: await step()
	check(line.state().mode=="ready","House teammate can reverse an incomplete delivery")
	print("FIVE_DAY_WELL_TOOLS ",checks," checks ",failures.size()," failures")
	game.return_menu(); game.queue_free(); await frames(); quit(0 if failures.is_empty() else 1)

func fit_line(line,label: String):
	var hook=line.sling.to_global(Vector3.UP*line.Gantry.DROP)
	var gap=line.trolley.global_position.distance_to(hook)
	print("BRIDLE ",label," gap_mm=",gap*1000.)
	check(gap<.001 and line.trolley.is_visible_in_tree() and line.sling.is_visible_in_tree(),"case reaches the real pulley at "+label)
