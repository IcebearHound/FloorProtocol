extends SceneTree
## Inspect the real inventory models against their own display background.
const Mat=preload("res://scripts/campaign/pack_inspector.gd")
func _initialize(): call_deferred("run")

func run():
	var dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if dir.is_empty(): quit(2); return
	var library=preload("res://scripts/asset_library.gd").new()
	var chapter={"game":{"world":{"library":library}}}
	var failed=[]
	var mat=Mat.new()
	root.add_child(mat); mat.position=Vector2(220,100); mat.size=Vector2(298,222)
	var sheet=Image.create_empty(298*5,222*ceili(Mat.MODELS.size()/5.),false,Image.FORMAT_RGB8)
	for i in Mat.MODELS.size():
		var key=Mat.MODELS[i]
		mat.examine(chapter,key,null,2 if key=="well_bypass" else 0)
		if key=="well_bypass" and mat.rig.get_node("ModuleID").text!="BP-2": failed.append("serial")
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
