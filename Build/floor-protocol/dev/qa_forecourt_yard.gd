extends "./qa_v6_tree_lods.gd"
## Independent D2-03 daylight survey. No trolley push, story completion,
## route checkpoint or cut to the inverted forecourt.
const Apron=preload("res://scripts/campaign/forecourt_apron.gd")
const Sheet=preload("res://scripts/campaign/forecourt_shift.gd")

func footing(at: Vector3,tag: String):
	var foot=c.ORIGIN+at
	var space=game.local_player.get_world_3d().direct_space_state
	var hit=space.intersect_ray(PhysicsRayQueryParameters3D.create(foot+Vector3.UP*.29,foot-Vector3.UP*.19,1,[game.local_player.get_rid()]))
	var ok=not hit.is_empty() and absf(hit.position.y-foot.y)<.002 and hit.normal.y>.93
	check(ok,tag+" original grade within 2 mm")
	if not ok: print("YARD_MISS ",tag," at=",at," hit=",hit)

func inspect_apron():
	var yard=c.five_day.fuel.stage.get_node("PublicApron")
	var layer=yard.get_node_or_null("ApronWear")
	var metal=yard.get_node_or_null("ApronDrainage")
	for part in [layer,metal]:
		if not is_instance_valid(part):
			check(false,"missing apron finish")
			return
		check(part.is_visible_in_tree() and part.get_meta(&"optical_only",false) and part.get_child_count()==0
			and part.visibility_range_end<=36. and part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
			"ranged visual only: "+str(part.name))
	check(layer.mesh.get_surface_count()==1 and metal.mesh.get_surface_count()==2,"one finish pass and two hardware finishes")
	check(layer.get_active_material(0).shader==preload("res://shaders/forecourt_apron.gdshader"),"installed station finish")
	var triangles=TriangleMesh.new()
	triangles.create_from_faces(layer.mesh.get_faces())
	# Ray both original door approaches and the visual film separately.
	for entry in [[Vector3(-112.8,0,16.8591),Vector3.BACK],[Vector3(-99.44222,0,9.344),Vector3.LEFT]]:
		for depth in [.04,.52,.96]:
			for side in [-.52,0.,.52]:
				var at=entry[0]-entry[1]*depth+entry[1].cross(Vector3.UP)*side
				at.y=lerpf(.001,Apron.DECK,depth/Apron.Thresholds.DEPTH)
				footing(at,"incline")
				var film=triangles.intersect_segment(at+Vector3.UP*.06,at-Vector3.UP*.06)
				check(not film.is_empty() and absf(film.position.y-at.y-.0016)<.0003,"film follows actual inclined face")
	for at in [Vector3(-108.405,0,16.97),Vector3(-97.79,0,16.23),Vector3(-110.,0,17.7),
			Vector3(-106.33,0,17.51),Vector3(Sheet.GATE.x+.91,0,Sheet.REAR),Vector3(-101.09,0,16.16)]:
		footing(at,"inlet, cradle or clear walk")
	print("YARD_SURVEY film_vertices=",layer.mesh.get_faces().size()," hardware_vertices=",metal.mesh.get_faces().size())

func run():
	output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if DisplayServer.get_name()=="headless" or output.is_empty(): quit(2); return
	DirAccess.make_dir_recursive_absolute(output)
	root.unfocusable=true; root.mode=Window.MODE_MINIMIZED; RenderingServer.render_loop_enabled=false
	view=SubViewport.new(); view.size=Vector2i(1680,1050); view.own_world_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS; root.add_child(view); copy_render_settings()
	game=load("res://scenes/main.tscn").instantiate(); view.add_child(game)
	await process_frame; await process_frame
	game.pointer=load(get_script().resource_path.get_base_dir()+"/pointer_benchmark_input.gd").new()
	game.pointer.setup(game)
	c=game.campaign; c.model.save_path="user://"+get_script().resource_path.get_file().get_basename().replace("_","-")+".json"
	process_frame.connect(force_loading)
	await game.campaign_loading.begin(false)
	process_frame.disconnect(force_loading)
	for i in 10: await draw()
	var p=game.local_player
	p.set_physics_process(false)
	game.set_process(false); game.set_physics_process(false); c.set_process(false)
	c.State.FiveDay.enter(c.model,"D2-03")
	c.five_day.initialize_event()
	p.global_position=c.ORIGIN+Vector3(-109.24,.01,19.04)
	c.sync_state(); c.update_stage(); c.five_day.update_visuals(0.)
	c.ui.hide(); game.hud.hide(); p.avatar.hide()
	for i in 5: await draw()
	check(c.public.five_day.event=="D2-03" and c.five_day.fuel.cart.is_visible_in_tree(),"live day shift at the unserved trolley")
	inspect_apron()
	for shot in views():
		footing(shot[1],shot[0])
		await photograph(shot[1]+Vector3.UP*1.64,shot[2],shot[0])
		check(FileAccess.file_exists(output.path_join(shot[0]+".webp")),"capture "+shot[0])
	print("YARD ",checks.size()," failures=",failures.size())
	game.return_menu(); await game.campaign_loading.drain_requests()
	await draw(); view.queue_free(); await process_frame; await process_frame
	quit(0 if failures.is_empty() else 1)

func views() -> Array:
	return [
		["yard-dock",Vector3(-110.,0,19.24),Vector3(-111.19,.18,16.64)],
		["yard-incline",Vector3(-112.18,0,18.13),Vector3(-112.81,.09,16.32)],
		["yard-crossing",Vector3(-109.24,0,19.04),Vector3(-103.41,.63,17.3)],
		["yard-rear",Vector3(-105.52,0,19.36),Vector3(-101.54,1.29,18.56)],
		["yard-annex",Vector3(-103.26,0,15.37),Vector3(-98.26,1.51,13.62)],
		["yard-outlet",Vector3(-99.75,0,17.42),Vector3(-97.78,.88,16.04)]
	]
