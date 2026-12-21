extends SceneTree
## Inspect the real inventory models against their own display background.
const Mat=preload("res://scripts/campaign/pack_inspector.gd")
func _initialize(): call_deferred("run")

func run():
	var dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if dir.is_empty(): quit(2); return
	var library=preload("res://scripts/asset_library.gd").new()
	var chapter={"game":{"world":{"library":library}},"board_length":1.58}
	var failed=[]
	var props=preload("res://scripts/campaign/physical_items.gd")
	for key in props.TITLES.keys()+props.REQUIRED.values()+Mat.Props.SUPPLIES:
		if key not in Mat.MODELS and not Mat.Docs.supports(key):
			failed.append("missing inspection: "+key)
	var mat=Mat.new()
	root.add_child(mat); mat.position=Vector2(220,100); mat.size=Vector2(298,222)
	var sheet=Image.create_empty(298*5,222*ceili(Mat.MODELS.size()/5.),false,Image.FORMAT_RGB8)
	for i in Mat.MODELS.size():
		var key=Mat.MODELS[i]
		mat.examine(chapter,key,null,2 if key=="well_bypass" else 0)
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
	print("PACK MODELS ",Mat.MODELS.size()," failed ",failed)
	mat.queue_free()
	for frame in 3: await process_frame
	quit(0 if failed.is_empty() else 1)
