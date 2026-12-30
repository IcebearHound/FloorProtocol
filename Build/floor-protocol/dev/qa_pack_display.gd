extends SceneTree
## Inspect the real inventory models against their own display background.
const Mat=preload("res://scripts/campaign/pack_inspector.gd")
func _initialize(): call_deferred("run")

func run():
	var dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if dir.is_empty(): quit(2); return
	var library=preload("res://scripts/asset_library.gd").new()
	var chapter={"game":{"world":{"library":library},"local_player":{"name_tag":"落雨"}},"board_length":1.58}
	var failed=[]
	var props=preload("res://scripts/campaign/physical_items.gd")
	var icons=preload("res://scripts/item_icons.gd")
	for key in props.TITLES.keys()+props.REQUIRED.values()+Mat.Props.SUPPLIES+icons.FIELD_IDS+icons.FIELD_ART_ALIASES.keys()+Mat.Docs.TYPES.keys():
		if key not in Mat.MODELS:
			failed.append("missing inspection: "+key)
	var mat=Mat.new()
	root.add_child(mat); mat.position=Vector2(220,100); mat.size=Vector2(298,222)
	var items=Mat.MODELS.duplicate()
	# The authoring order in build_campaign_neighborhood_v090 is independent
	# of the catalog mapping. Check both the visible card and the bag title.
	var doors=["npc_302","npc_303","npc_a_401","npc_a_201","npc_a_402","npc_b_301"]
	for door in doors: items.append(door+"_key")
	var sheet=Image.create_empty(298*5,222*ceili(items.size()/5.),false,Image.FORMAT_RGB8)
	for i in items.size():
		var key=items[i]
		mat.examine(chapter,key,null,2 if key=="well_bypass" else 0)
		if not is_instance_valid(mat.rig) or not mat.lens.visible or mat.rig.has_meta("unregistered") or mat.rig.has_meta("missing_asset"):
			failed.append(key+" missing 3D model"); continue
		if mat.rig.find_children("*","MeshInstance3D",true,false).is_empty() or mat.bounds.size.length()<=.01: failed.append(key+" no mesh")
		if not mat.rig.find_children("*","CollisionObject3D",true,false).is_empty(): failed.append(key+" inspector is not inert")
		if key.begins_with("npc_"):
			var slot=doors.find(key.trim_suffix("_key"))
			var code=str(101+slot if slot<3 else 201+slot-3)
			if mat.rig.get_node("Unit").text!=code or not Mat.Props.Catalog.title(key).begins_with(code): failed.append(key+" door mismatch")
		if key in ["badge","resident_key","terminal","tapes"]:
			var casting=mat.rig.get_node("Casting").mesh
			if casting!=Mat.Props.Gear.castings[key] or casting.get_surface_count()<2: failed.append(key+" casting")
		if key=="returned_coat":
			var held=Mat.Props.carried(key,library,{"name_tag":"夜班登记员-1234567890"})
			if mat.rig.get_node("Owner").text!="落雨" or held.get_node("Owner").text!="夜班登记员-1234567890": failed.append("04 collar does not follow its reader")
			held.free()
		if key=="dirty_laundry" and mat.rig.get_node("Laundry").mesh.get_surface_count()!=2: failed.append("shirt snaps")
		if key=="clean_laundry" and not mat.rig.get_node("Laundry").mesh.surface_get_material(0).detail_enabled: failed.append("woven stripes")
		if key=="well_bypass" and mat.rig.get_node("ModuleID").text!="BP-2": failed.append("serial")
		if key in ["repair_pliers","strap","tester","wedge"]:
			var finish=mat.rig.find_child("FoldedWovenBand" if key=="strap" else "Detail",true,false)
			var castings=preload("res://scripts/campaign/bench_tools.gd").castings
			if key=="strap" and mat.rig.get_node("FoldedFixedStrap/ShortFreeEnd").mesh!=castings.free_end: failed.append("return through buckle")
			var expected=castings.get({"repair_pliers":"pliers","strap":"fixed_strap","tester":"power_tester","wedge":"door_wedge"}[key])
			if not finish or not expected or finish.mesh!=expected: failed.append(key+" shared casting")
			elif expected.get_surface_count()<3: failed.append(key+" finishes")
			elif key=="tester" and expected.get_aabb().end.z<.219: failed.append("return lead")
			elif key=="wedge" and not finish.get_parent().has_node("TaperedWedge"): failed.append("roller contact")
		if key=="window_boards":
			var boards=mat.rig.find_children("FrameFasteners","MeshInstance3D",true,false)
			if boards.size()!=6 or not mat.rig.find_children("*","CollisionObject3D",true,false).is_empty(): failed.append("board kit")
		if key=="clinic_crate":
			var seals=mat.rig.find_children("SealedLot","MeshInstance3D",true,false)
			if seals.size()!=1 or seals[0].find_children("*","Label3D",true,false).filter(func(l): return l.text=="H03-17").size()!=3: failed.append("lot code")
		if key=="fuse":
			var tube=mat.rig.get_node("CeramicLink").get_aabb()
			if absf(tube.position.y)>.0001 or absf(tube.size.x-.177)>.0001: failed.append("fuse footprint")
		if key=="repair_stock":
			var span=mat.rig.get_node("SpringKit").get_aabb().size
			if absf(span.x-.164)>.003 or absf(span.y-.08)>.003 or span.z>=.052: failed.append("loaded spring extent")
		if key=="water_cargo":
			var sealed=mat.rig.find_children("WaterBottle","MeshInstance3D",true,false)
			if sealed.size()!=3 or sealed[0].mesh!=preload("res://scripts/campaign/spring_bottle.gd").sealed: failed.append("three sealed bottles")
		if key=="bandage" and not mat.rig.has_node("CottonBand"): failed.append("pharmacy paper")
		if key=="alley_module":
			var cartridge=mat.rig.find_child("ContactShoe",true,false)
			if not cartridge or cartridge.get_parent().get_node("ModuleID").text!="新  24V": failed.append("wrong circuit")
		if key=="replacement_glass":
			var pane=mat.rig.find_child("OriginalSideWindowPane",true,false)
			if not pane or not mat.rig.has_node("TransitShoes") or pane.material_override.shader!=preload("res://shaders/house_window.gdshader"): failed.append("original pane and transit corners")
		if key=="water":
			var bottle=mat.rig.find_children("*","MeshInstance3D",true,false)[0]
			var original=bottle.mesh
			Mat.Props.Meals.open_bottle(mat.rig,true)
			if original==bottle.mesh or bottle.mesh.surface_get_array_index_len(0)<=0: failed.append("seal")
			Mat.Props.Meals.open_bottle(mat.rig,false)
			if original!=bottle.mesh: failed.append("restore")
		for j in 3: await RenderingServer.frame_post_draw
		var frame=root.get_texture().get_image()
		var t=root.get_final_transform()*mat.get_global_transform_with_canvas()
		var region=frame.get_region(Rect2i(t*Rect2(Vector2.ZERO,mat.size)))
		region.convert(Image.FORMAT_RGB8)
		region.resize(298,222,Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(region,Rect2i(0,0,298,222),Vector2i(i%5*298,i/5*222))
		for pass_index in 2:
			if pass_index==1:
				mat.pitch=-1.36; mat.yaw=.85*PI; mat.pose()
				for j in 2: await RenderingServer.frame_post_draw
			var rendered=mat.surface.get_texture().get_image()
			var coverage=rendered.get_used_rect()
			if coverage.size.x<14 or coverage.size.y<14 or not Rect2i(Vector2i.ONE,rendered.get_size()-Vector2i(2,2)).encloses(coverage):
				failed.append(key)
			print("MAT ",key," extent ",coverage)
	sheet.save_png(dir.path_join("tools.png"))
	mat.queue_free()
	for frame in 3: await process_frame
	await floor_models(items,library,failed,dir)
	print("PACK MODELS ",items.size()," failed ",failed)
	quit(0 if failed.is_empty() else 1)

func floor_models(items: Array,library,failed: Array,dir: String):
	# The inspector centres every rig independently. Check the actual drop
	# path too: none of its feet, crumpled hems or tool edges may sink.
	const Ground=preload("res://scripts/ground_items.gd")
	var ground=Ground.new()
	var stage=Node3D.new()
	var rows={}
	for i in items.size():
		var item=items[i]
		var record={"item":item,"region":"facility","at":[.57*(i%10-4.5),0.,.59*(floori(i/10.)-3.5)]}
		if i%2: record.yaw=.21
		if item=="tapes": record.tape="tape_0"
		if item=="powerbank": record.charge=1
		rows[str(i+1)]=record
	var ledger={"ground":rows,"ground_serial":items.size()}
	if not Ground.valid(ledger): failed.append("invalid floor records")
	ground.game={"world":stage,"campaign":null,"state":ledger}
	ground.library=library
	root.add_child(stage)
	ground.sync()
	for id in rows:
		var body=ground.visuals.get(id)
		var item=rows[id].item
		if not is_instance_valid(body) or body.has_meta("unregistered") or not body.is_visible_in_tree():
			failed.append(item+" missing on floor"); continue
		if item=="powerbank" and body.get_node("Aluminium").get_meta("bars",2)!=1: failed.append("dropped charge")
		var box=library.bounds(body)
		if absf(box.position.y)>.002 or box.size.length()<.10: failed.append(item+" floor fit")
		var unturned=Transform3D(Basis(Vector3.UP,-float(rows[id].get("yaw",0.))),Vector3.ZERO)
		var size=library.bounds(body,unturned).size
		if absf(size[size.max_axis_index()]-Ground.span(item))>.002: failed.append(item+" floor size")
		if item=="returned_coat" and body.get_node("Owner").text!="04": failed.append("loose coat kept a resident name")
		if item in ["dirty_sheet","returned_coat","cloth","dirty_laundry","clean_laundry"] and size.x<.43: failed.append(item+" miniature fabric")
		if Mat.Props.Gear.supports(item) or Mat.Docs.supports(item):
			if body.global_basis.z.normalized().dot(Vector3.UP)<.99: failed.append(item+" face down")
	var camera=Camera3D.new(); camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=4.89; camera.far=12.
	stage.add_child(camera); camera.position=Vector3(0,5,1.79); camera.look_at(Vector3.ZERO)
	var env=Environment.new(); env.background_mode=Environment.BG_COLOR
	env.background_color=Color("243141")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_energy=.7
	camera.environment=env
	var light=DirectionalLight3D.new(); light.rotation_degrees=Vector3(-50,-28,0); light.light_energy=1.4; stage.add_child(light)
	for j in 4: await RenderingServer.frame_post_draw
	var shot=root.get_texture().get_image()
	shot.save_webp(dir.path_join("floor.webp"),true,.95)
	stage.queue_free()
	await process_frame
