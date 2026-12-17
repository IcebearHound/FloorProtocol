extends "./profile_v6_offscreen.gd"
var journeys=[]
var p
func frames(count: int):
	for i in count: await physics_frame
func walk(label: String,from: Vector3,to: Vector3,expect_reach=true):
	p.set_physics_process(false); p.position=c.ORIGIN+from; p.velocity=Vector3.ZERO
	p.target_pos=p.position; p.last_safe=p.position; p.motion_guard.air_since=-1; p.step_supported=false
	await frames(3); p.set_physics_process(true)
	await frames(20)
	var max_jump=0.0; var previous=p.position; var minimum_y=p.position.y; var ticks=0
	var guard=preload("res://scripts/player_motion_guard.gd").new(); var rejected=0
	for frame in maxi(240,ceili(from.distance_to(to)/2.0*60)+120):
		var direction=c.ORIGIN+to-p.position; direction.y=0
		if direction.length()<.16: break
		p.yaw=atan2(-direction.x,-direction.z); Input.action_press("forward")
		await physics_frame; c.boundary.tick(); ticks+=1
		if not guard.accept(p,previous,p.position,1.0/60,5.6,ticks/60.0):
			rejected+=1
			var q=guard.query(previous); q.motion=p.position-previous
			print("PASSAGE_REJECT ",JSON.stringify({"label":label,"from":str(previous-c.ORIGIN),"to":str(p.position-c.ORIGIN),"overlap":str(p.get_world_3d().direct_space_state.intersect_shape(guard.query(p.position),1)),"sweep":str(p.get_world_3d().direct_space_state.cast_motion(q)),"step_path":guard.step_path(p,previous,p.position),"support_from":guard.supported(p,previous),"support_to":guard.supported(p,p.position)}))
		max_jump=maxf(max_jump,p.position.distance_to(previous)); previous=p.position; minimum_y=minf(minimum_y,p.position.y)
	Input.action_release("forward"); p.set_physics_process(false)
	check(max_jump<.6 and minimum_y>-.3,label+": no teleport or fall through the floor")
	if expect_reach: check(Vector2(p.position.x-c.ORIGIN.x-to.x,p.position.z-to.z).length()<.3,label+": real player reaches the far side")
	check(rejected==0,label+": movement samples pass the authoritative motion guard")
	journeys.append({"label":label,"max_step_m":max_jump,"end":str(p.position-c.ORIGIN),"ticks":ticks,"rejected":rejected})
func capture(name: String,eye: Vector3,at: Vector3):
	c.survival.tick(0); c.phone_facility.tick(0)
	p.camera.global_position=c.ORIGIN+eye; p.camera.look_at(c.ORIGIN+at)
	for i in 5: await draw()
	view.get_texture().get_image().save_webp(output.path_join(name+".webp"))
func doors():
	# At eight o'clock we must not be able to skip the first visit. Exercise
	# the same hinges again in the next real chapter once the guest has left.
	for key in ["home_door","garden_door_left"]:
		var target=c.targets[key]
		var center=target.global_position
		var normal=Vector3.UP.cross(center-c.door_pivot(key).global_position).normalized()
		for sign_value in [-1,1]:
			p.global_position=center+normal*sign_value*.85; p.position.y=center.y-1.2
			check(c.Reach.accessible(p,target),key+": reachable closed leaf")
			c.door_action(1,key); c.update_doors(10)
			check(not c.model.flag(key+"_open") and absf(c.door_pivot(key).rotation.y)<.001,key+": lock holds before the visit")
	c.model.data.five_day.history.append("D1-01")
	c.State.FiveDay.enter(c.model,"D1-02")
	c.public=c.model.public_view()
	var tested=0; var actions=0
	for key in c.door_keys():
		var pivot=c.door_pivot(key); var target=c.targets[key]
		var motion=pivot.get_meta("door_motion","")
		if motion=="overhead": continue # Dedicated clearance/traversal QA covers these panels.
		var old_flags=c.model.data.flags.duplicate(true)
		c.model.data.flags[key+"_open"]=false; c.public=c.model.public_view(); c.update_doors(10)
		var center=target.global_position; var lever=center-pivot.global_position; lever.y=0
		if lever.length()<.05: continue
		var normal=Vector3.UP.cross(lever).normalized()
		if motion=="sliding":
			var start=pivot.get_meta("closed_position")
			var offset=pivot.get_meta("slide_offset")
			check(offset.x>0 and is_zero_approx(offset.y) and is_zero_approx(offset.z),key+": original horizontal track")
			for side in [-1,1]:
				p.global_position=center+normal*side*.85; p.position.y=center.y-1.2
				check(c.Reach.accessible(p,target),key+": can reach track")
				c.door_action(1,key); c.update_doors(10)
				check(c.model.flag(key+"_open") and pivot.position.is_equal_approx(start+offset) and is_zero_approx(pivot.rotation.y),key+": slides alongside fixed pane from "+str(side))
				p.global_position=target.global_position+normal*side*.85; p.position.y=center.y-1.2
				c.door_action(1,key); c.update_doors(10)
				check(not c.model.flag(key+"_open") and pivot.position.is_equal_approx(start),key+": returns on track")
			c.model.data.flags=old_flags; c.public=c.model.public_view(); c.update_doors(10)
			continue
		var signs=[]
		for side in [-1,1]:
			pivot.rotation.y=0; p.global_position=center+normal*side*.85; p.position.y=center.y-1.2
			var angle=float(pivot.get_meta("open_angle")) if motion=="bath_window" else preload("res://scripts/campaign/door_swing.gd").opening_angle(pivot,target,p.global_position)
			var before=target.global_position; pivot.rotation.y=signf(angle)*.1
			if motion=="bath_window":
				check(angle>0 and pivot.rotation.y>0,"bathroom casement always opens out")
			else:
				check((target.global_position-before).dot(normal*side)<0,key+": leaf initially swings away from side "+str(side))
			pivot.rotation.y=0; signs.append(signf(angle)); tested+=1
			if c.Reach.accessible(p,target) and not key.begins_with("npc_"):
				c.model.data.flags[key+"_open"]=false; c.public=c.model.public_view()
				c.door_action(1,key); c.update_doors(10)
				if motion=="bath_window":
					p.position+=Vector3.RIGHT*3.; c.update_doors(10)
				check(c.model.flag(key+"_open") and signf(pivot.rotation.y)==signf(angle),key+": authoritative action opens from side "+str(side))
				# Closing from either side retains reach/locks; return to the
				# same target surface so the real action can close the leaf.
				p.global_position=target.global_position+normal*side*.65; p.position.y=center.y-1.2
				if c.Reach.accessible(p,target):
					c.door_action(1,key); c.update_doors(10)
					if motion=="bath_window":
						p.position+=Vector3.RIGHT*3.; c.update_doors(10)
					check(not c.model.flag(key+"_open") and absf(pivot.rotation.y)<.001,key+": authoritative action closes again")
				actions+=1
		if motion=="bath_window":
			check(signs==[1.,1.],key+": single fixed hinge from either side")
		else:
			check(signs[0]==-signs[1],key+": both swing directions are available")
		c.model.data.flags=old_flags; c.public=c.model.public_view(); c.update_doors(10)
	check(tested>=40 and actions>=20,"both sides of the production hinged doors exercised")
func run():
	output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR"); DirAccess.make_dir_recursive_absolute(output)
	root.unfocusable=true
	var graphical=DisplayServer.get_name()!="headless"
	if graphical:
		root.mode=Window.MODE_MINIMIZED; RenderingServer.render_loop_enabled=false
		view=SubViewport.new(); view.size=Vector2i(1440,900); view.own_world_3d=true; view.render_target_update_mode=SubViewport.UPDATE_ALWAYS; root.add_child(view)
	game=load("res://scenes/main.tscn").instantiate(); (view if graphical else root).add_child(game)
	await process_frame; await process_frame
	game.pointer=load(get_script().resource_path.get_base_dir()+"/pointer_benchmark_input.gd").new(); game.pointer.setup(game)
	c=game.campaign; c.model.save_path="user://qa-v6-passages.json"
	if graphical: await game.campaign_loading.begin(false)
	else: game.start_campaign(false); await frames(120)
	p=game.local_player; p.set_physics_process(false); p.set_process_unhandled_input(false)
	game.set_process(false); game.set_physics_process(false); c.set_process(false)
	var repair=c.map.get_meta("passage_repairs",{})
	check(repair.get("plants",0)>50 and repair.get("trees",0)==16 and repair.get("garage_floors",0)==2,"both houses and decorative plants repaired")
	for house in ["A02","A03"]:
		var visual=c.map.get_node("Buildings/"+house)
		var garden=visual
		if house=="A03" and c.map.get_meta("single_house",false):
			# The second building now stands in a public courtyard. Its
			# separate ground keeps collision, not a second playable home.
			check(visual.get_meta("decorative_only",false) and not c.map.has_node("Buildings/HouseB"),"second frontage has no retired apartment")
			garden=c.map.get_node_or_null("Ground/SharedCourtyard")
		var soil=garden.get_node_or_null("grass_soil") if garden else null
		var well=c.five_day.underground.well
		# Only the cut copy may have collision over the maintenance shaft;
		# enabling the old unbroken lawn as well would make descent impossible.
		if is_instance_valid(soil) and well.original_surfaces.any(func(entry):return entry.node==soil):
			check(not soil.visible and soil.find_children("*","StaticBody3D",true,false).all(func(body):return body.collision_layer==0),house+": original soil retired at shaft")
			var cuts=well.root.find_children("grass_soil*","MeshInstance3D",true,false).filter(func(part):return part.global_transform.is_equal_approx(soil.global_transform) and part.mesh!=soil.mesh)
			check(cuts.size()==1,house+": one cut replacement at original transform")
			soil=cuts.front() if cuts.size()==1 else null
		check(is_instance_valid(soil) and soil.find_children("*","StaticBody3D",true,false).any(func(body):return (body.collision_layer & 1)!=0 and body.get_child_count()>0),house+": active soil has solid collision")
		check(not visual.has_node("Fence_003"),house+": boundary fence and its collision removed")
		for mesh in visual.get_children():
			if not mesh is MeshInstance3D: continue
			var key=str(mesh.name).to_lower()
			if key.begins_with("tree") or key.begins_with("hedges") or key.begins_with("natureplants") or key.begins_with("plants_flowers") or key.begins_with("flowers") or key.begins_with("bush"):
				check(mesh.find_children("*","StaticBody3D",true,false).is_empty(),house+"/"+str(mesh.name)+": no opaque collision on foliage cards")
		var trunks=visual.find_children("*_TrunkCollision","StaticBody3D",true,false)
		check(trunks.size()==6,house+": six actual trunks retain collision")
		for trunk in trunks:
			var faces=trunk.get_child(0).shape.get_faces()
			check(faces.size()>0 and faces.size()<200,house+"/"+str(trunk.name)+": compact original bark geometry retained")
	check(c.map.get_meta("transparent_house_windows",0)==20,"all sixteen house windows and four garden door panes use transparent glass")
	for key in ["A02","A03"]:
		for mesh in c.map.get_node("Buildings/"+key).get_children():
			if str(mesh.name)=="Glass" or str(mesh.name).begins_with("Glass_00"):
				check(mesh.find_children("*","StaticBody3D",true,false).size()>0,key+"/"+str(mesh.name)+": glass remains physically solid")
	var lamp_count=0
	for mesh in c.map.get_node("StreetLights").get_children():
		if not mesh is MeshInstance3D or mesh.get_meta("static_shadow_batch",false): continue
		var arm=mesh.global_basis.x.normalized(); var inward: Vector3=mesh.get_meta("road_inward")
		check(arm.dot(inward)>.999,"streetlight arm points across the road: "+str(mesh.name)); lamp_count+=1
	check(lamp_count==76,"all 76 streetlights aligned")
	Engine.physics_ticks_per_second=300; Engine.time_scale=5
	for offset in [0.0,31.59]:
		var tag="House A" if offset==0 else "House B"
		for z in [-19.5,-19.7,-20.8,-24.5,-25.5]:
			await walk(tag+" garage shelf z="+str(z),Vector3(-16+offset,.12,z),Vector3(-12+offset,.5,z),false)
		await walk(tag+" garage aisle",Vector3(-17+offset,.12,-20),Vector3(-17+offset,0,-26))
		await walk(tag+" front flowers",Vector3(-14.1+offset,.12,-16.7),Vector3(-14.1+offset,0,-18.4))
		await walk(tag+" rear flowers",Vector3(-13+offset,.12,-36),Vector3(-13+offset,0,-38))
		await walk(tag+" tree side",Vector3(-20+offset,.12,-38.5),Vector3(-20+offset,0,-41))
	Engine.time_scale=1; Engine.physics_ticks_per_second=60
	doors()
	if graphical:
		await capture("garage-shelf",Vector3(-16,1.7,-23),Vector3(-14,1.2,-19))
		await capture("courtyard-tree",Vector3(-17,2,-36),Vector3(-20,1,-42))
		await capture("window-living",Vector3(-9,1.8,-19),Vector3(-9,1.8,-14))
		await capture("window-upstairs",Vector3(-16.5,5.5,-21),Vector3(-16.5,5.5,-18))
		await capture("road-lamps",Vector3(-82,5,-51),Vector3(-40,5,-53))
	check(Input.mouse_mode==Input.MOUSE_MODE_VISIBLE and not game.pointer.engaged,"QA never captures the native cursor")
	FileAccess.open(output.path_join("v6-passages.json"),FileAccess.WRITE).store_string(JSON.stringify({"repairs":repair,"journeys":journeys,"checks":checks,"failures":failures,"renderer":RenderingServer.get_current_rendering_method()},"\t"))
	print("V6_PASSAGES ",checks.size()," checks, ",failures.size()," failures")
	game.return_menu(); await game.campaign_loading.drain_requests()
	if graphical:
		await draw(); view.queue_free()
	else: game.queue_free()
	await process_frame; await process_frame
	quit(0 if failures.is_empty() else 1)
