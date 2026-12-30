extends "./qa_v6_tree_lods.gd"

func inspect_vehicle(slot: Node3D,eye: Vector3,focus: Vector3,tag: String):
	var frame=slot.global_transform
	await photograph(frame*eye-c.ORIGIN,frame*focus-c.ORIGIN,tag)

func survey_run(slot: Node3D,contacts: Array,bodies: Array[RID]):
	var strip=slot.get_node_or_null("WheelRun") as MeshInstance3D
	if not is_instance_valid(strip):
		check(false,"missing ground wear "+str(slot.name))
		return
	check(strip.is_visible_in_tree() and strip.mesh.get_surface_count()==1 and strip.visibility_range_end<=55.
		and strip.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"one ranged pull-in without shadow geometry "+str(slot.name))
	if slot.name in [&"FEATURE-2",&"FEATURE-6"]:
		var coat=strip.material_override as ShaderMaterial
		check(coat and coat.shader==preload("res://shaders/curbside_meadow.gdshader")
			and not coat.get_shader_parameter("tree_edge"),"meadow follows the wheel line "+str(slot.name))
	if slot.name==&"FEATURE-2":
		var verge=slot.get_node_or_null("BackCourtVerge") as MeshInstance3D
		check(verge and verge.mesh.get_surface_count()==2 and verge.visibility_range_end<=27.
			and verge.get_child_count()==0 and verge.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"one short-range verge shared by both cars")
	var triangles=TriangleMesh.new()
	triangles.create_from_faces(strip.mesh.get_faces())
	var data=strip.mesh.surface_get_arrays(0)
	var points=data[Mesh.ARRAY_VERTEX]
	var track=data[Mesh.ARRAY_TEX_UV2][0].x
	var toes=0
	for toe in contacts:
		var local=strip.to_local(toe)
		var under=triangles.intersect_segment(local+Vector3.UP*.08,local-Vector3.UP*.08)
		if not under.is_empty() and absf(under.position.y-local.y)<.002 and absf(absf(local.x)-track)<.003:
			toes+=1
	check(toes==4,"wear follows all four fitted tyre centres "+str(slot.name))
	# Probe both ruts all the way to the lane, including each change of grade.
	var space=slot.get_world_3d().direct_space_state
	var samples=0
	var missing=0
	var worst=0.
	var lift=preload("res://scripts/campaign/curbside_wear.gd").LIFT
	for i in range(0,points.size()-2,2):
		var count=ceili(maxf(points[i].distance_to(points[i+2]),points[i+1].distance_to(points[i+3])))
		for j in count:
			var t=(j+.5)/count
			var a=points[i].lerp(points[i+2],t)
			var b=points[i+1].lerp(points[i+3],t)
			for sign_x in [-1,1]:
				var at=strip.to_global((a+b)*.5+(b-a).normalized()*track*sign_x)
				var hit=space.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*.18,at-Vector3.UP*.32,0xffffffff,bodies))
				samples+=1
				var delta=INF if hit.is_empty() else absf(hit.position.y+lift-at.y)
				if delta>=.002:
					if not missing: print("KERB_RUN_MISS ",slot.name," at=",at-c.ORIGIN," hit=",hit)
					missing+=1
				worst=maxf(worst,delta)
	print("KERB_RUN ",slot.name," toes=",toes," samples=",samples," worst_mm=",1000.*worst," misses=",missing)
	check(samples>0 and missing==0,"approach matches physical grade "+str(slot.name))

func standing_view(at: Vector3,focus: Vector3,tag: String):
	# Street-height shots from actual walkable surfaces, not aerial diagrams.
	var foot=c.ORIGIN+at
	var space=game.local_player.get_world_3d().direct_space_state
	var hit=space.intersect_ray(PhysicsRayQueryParameters3D.create(foot+Vector3.UP*1.75,foot-Vector3.UP*.25))
	var clear=not hit.is_empty() and absf(hit.position.y-foot.y)<.04 and hit.normal.y>.94
	check(clear,"standing room for "+tag)
	if not clear:
		print("KERB_EYE_MISS ",tag," at=",at," hit=",hit)
		return
	await photograph(hit.position-c.ORIGIN+Vector3.UP*1.64,focus,tag)

func grass_views():
	await standing_view(Vector3(74.34,-.16,-82.18),Vector3(81.43,.36,-83.46),"park2-west")
	await standing_view(Vector3(90.94,-.16,-82.78),Vector3(83.63,.35,-85.31),"park6-turn")
	await standing_view(Vector3(91.02,-.16,-73.52),Vector3(90.86,.18,-81.56),"park6-lane")

func run():
	if DisplayServer.get_name()=="headless": quit(2); return
	output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if output.is_empty(): quit(2); return
	DirAccess.make_dir_recursive_absolute(output)
	root.unfocusable=true; root.mode=Window.MODE_MINIMIZED; RenderingServer.render_loop_enabled=false
	view=SubViewport.new(); view.size=Vector2i(1680,1050); view.own_world_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS; root.add_child(view); copy_render_settings()
	game=load("res://scenes/main.tscn").instantiate(); view.add_child(game)
	await process_frame; await process_frame
	game.pointer=load(get_script().resource_path.get_base_dir()+"/pointer_benchmark_input.gd").new()
	game.pointer.setup(game)
	c=game.campaign; c.model.save_path="user://qa-saloons.json"
	process_frame.connect(force_loading)
	await game.campaign_loading.begin(false)
	process_frame.disconnect(force_loading)
	for i in 10: await draw()
	var p=game.local_player
	p.set_physics_process(false)
	game.set_process(false); game.set_physics_process(false); c.set_process(false)
	c.ui.hide(); game.hud.hide(); p.avatar.hide()
	var geometry={}; var paints={}; var expected={}; var fittings={}
	var fleet=preload("res://scripts/campaign/parked_saloons.gd")
	var grass_only=OS.get_cmdline_user_args().has("--grass-parking-only")
	for i in 6:
		if grass_only and i not in [1,5]: continue
		var slot=c.map.get_node("Decoration/FEATURE-"+str(i+1))
		var shape=slot.get_node_or_null("Saloon")
		var trim=slot.get_node_or_null("Hardware")
		print("KERB ",slot.name," ",slot.global_position-c.ORIGIN)
		check(is_instance_valid(shape) and is_instance_valid(trim),"matched original vehicle "+str(i))
		if not shape or not trim: continue
		var key=fleet.CURB[i]
		var installed=not fleet.Stock.Cars.path_for(key).is_empty()
		expected[key if installed else "casting"]=true
		fittings[trim.mesh]=true
		var contacts=[]
		var bounds: AABB
		if installed:
			check(shape.get_meta(&"stock","")==key,"installed civilian model "+key)
			var shell=shape.get_node("Hull/Shell")
			geometry[shell.mesh]=true
			paints[shell.get_instance_shader_parameter("body_coat")]=true
			var proxy=shape.get_node("Distant")
			check(proxy.visibility_range_begin>0. and shell.get_node(shell.visibility_parent)==proxy,"per-camera distance switch")
			bounds=shape.transform*proxy.get_aabb()
			for wheel in fleet.Stock.WHEELS:
				var rim=shape.get_node(wheel)
				var toe=rim.get_aabb().get_center()
				toe.y=rim.get_aabb().position.y
				contacts.append(rim.to_global(toe))
		else:
			geometry[shape.mesh]=true
			paints[shape.get_active_material(0).get_shader_parameter("finish")]=true
			bounds=shape.get_aabb()
			for z in [1.193,-1.246]:
				for x in [-.69,.69]: contacts.append(shape.to_global(Vector3(x,bounds.position.y,z)))
		check(shape.is_visible_in_tree() and not slot.get_node("NormalCar1").visible,"no blue body showing through")
		check(bounds.size.x<1.89 and bounds.size.z<4.34 and bounds.size.y<1.23 and absf(bounds.position.y)<.012,"same footprint and tyre contacts")
		var colliders=slot.find_children("*","StaticBody3D",true,false)
		check(colliders.size()==4 and colliders.all(func(n):return n.collision_layer!=0),"original shell and tyre collision live")
		for end in ["FrontPlate","RearPlate"]:
			var plate=slot.get_node(end)
			check(plate.get_meta(&"registration")==fleet.FLEET[i] and plate.get_meta(&"print")==i,"front and rear registration match")
		var bodies: Array[RID]=[]
		for child in colliders: bodies.append(child.get_rid())
		for index in contacts.size():
			var toe: Vector3=contacts[index]
			var hit=slot.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(toe+Vector3.UP*.43,toe-Vector3.UP*.65,0xffffffff,bodies))
			var grounded=not hit.is_empty() and absf(hit.position.y-toe.y)<.002
			if not grounded:
				var label=fleet.Stock.WHEELS[index] if installed else str(index)
				print("KERB_MISS ",slot.name," wheel=",label," toe=",toe-c.ORIGIN,
					" hit_y=",hit.position.y-c.ORIGIN.y if not hit.is_empty() else "none",
					" delta_mm=",(hit.position.y-toe.y)*1000. if not hit.is_empty() else "none",
					" collider=",hit.collider.get_path() if hit.get("collider") is Node else "none",
					" shape=",hit.get("shape",-1)," normal=",hit.get("normal",Vector3.ZERO))
			check(grounded,"actual tyre reaches surveyed ground "+str(i)+"/"+str(toe))
		if i>0: survey_run(slot,contacts,bodies)
		await inspect_vehicle(slot,Vector3(-2.32,.86,-2.91),Vector3(0,.46,-.21),"park"+str(i+1))
	if grass_only:
		await grass_views()
		await finish()
		return
	check(geometry.size()==expected.size() and fittings.size()==expected.size() and paints.size()==6,"one shared shell and contact mesh per fitted model, six finishes")
	var depot=c.map.get_node("Buildings/B07")
	var utility=not fleet.Stock.Cars.path_for("bwchoogland").is_empty()
	for i in 2:
		var original=depot.get_node("openMailTruck" if i else "mailTruck")
		var replacement=depot.get_node("OpenPostalVan" if i else "PostalVan")
		var foot=original.get_aabb().get_center()
		foot.y=original.get_aabb().position.y
		check(not original.visible and replacement.get_node("Body").is_visible_in_tree(),"single postal body "+str(i))
		check(replacement.global_position.distance_to(original.to_global(foot))<.002,"postal van remains on its surveyed parking mark")
		check(replacement.get_node("RearPlate").get_meta(&"print")==10+i,"mail truck identity")
		if utility:
			for wheel in fleet.Stock.WHEELS:
				var rim=replacement.get_node(wheel)
				var fitted=rim.transform*rim.get_aabb()
				check(absf(fitted.position.y)<.002 and fitted.size.x<.2,"utility tyre centred in arch")
		await inspect_vehicle(replacement,Vector3(1.84,1.45,-3.86),Vector3(0,1.15,-1.04),"postal-open" if i else "postal-closed")
	var first=c.map.get_node("Decoration/FEATURE-1")
	var third=c.map.get_node("Decoration/FEATURE-3")
	await inspect_vehicle(first,Vector3(2.68,1.2,3.93),Vector3(0,.68,.25),"approach")
	await inspect_vehicle(first,Vector3(.57,1.25,2.7),Vector3(0,.8,1.15),"rim")
	await inspect_vehicle(first,Vector3(.25,.694,3.16),Vector3(.04,.5,2.08),"fleet")
	await inspect_vehicle(first,Vector3(3.17,.91,.04),Vector3(0,.64,.04),"profile")
	await inspect_vehicle(third,Vector3(-2.12,1.68,-4.11),Vector3(0,.68,-.13),"departure")
	await inspect_vehicle(third,Vector3(-1.43,.87,1.49),Vector3(-.7,.37,1.19),"rubber")
	await grass_views()
	await standing_view(Vector3(-40.64,.155,36.62),Vector3(-43.18,.46,31.04),"park3-yard")
	await standing_view(Vector3(90.12,0,65.15),Vector3(95.02,.38,67.09),"park4-plaza")
	await standing_view(Vector3(-93.72,0,41.45),Vector3(-88.96,.28,37.84),"park5-apron")
	c.State.FiveDay.enter(c.model,"D1-05")
	c.public=c.model.public_view(); c.update_stage()
	await inspect_vehicle(first,Vector3(3.11,1.68,4.3),Vector3(0,.81,.18),"dusklight")
	await finish()

func finish():
	print("CURB ",checks.size()," failures=",failures.size())
	game.return_menu(); await game.campaign_loading.drain_requests()
	await draw(); view.queue_free(); await process_frame; await process_frame
	quit(0 if failures.is_empty() else 1)
