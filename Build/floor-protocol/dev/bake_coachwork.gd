extends "res://dev/bake_elva.gd"
## Per-model compressed native scenes. Source art and files in coachwork/
## are local game data, not public Git assets. See assets/rides/Elva.md.
const Cars=preload("res://scripts/campaign/road_models.gd")
const PAINT=preload("res://shaders/coachwork.gdshader")

func assemble():
	var source=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--source="): source=arg.trim_prefix("--source=")
	if source.is_empty() or DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Cars.LOCAL))!=OK:
		push_error("Expected --source=<directory of prepared cars>"); quit(1); return
	var done=0
	for model in Cars.MODELS:
		var path=source.path_join(model+".tmp")
		if model=="elva" or not FileAccess.file_exists(path): continue
		if not await bake_one(model,path):
			push_error("Could not assemble "+model); quit(1); return
		done+=1
	print("COACHWORK ",done)
	quit(int(done==0))

func bake_one(code: String,path: String) -> bool:
	var file=FileAccess.open(path,FileAccess.READ)
	if not file: return false
	var image=Image.new()
	if image.load_png_from_buffer(file.get_buffer(file.get_32()))!=OK: return false
	image.generate_mipmaps()
	var atlas=PortableCompressedTexture2D.new()
	atlas.keep_compressed_buffer=true
	atlas.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_S3TC)
	lacquer=ShaderMaterial.new()
	lacquer.shader=PAINT
	lacquer.set_shader_parameter("atlas",atlas)
	var glass=StandardMaterial3D.new()
	glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color=Color(.23,.32,.37,.31)
	glass.metallic=.22; glass.roughness=.13
	glass.cull_mode=BaseMaterial3D.CULL_BACK
	var car=Node3D.new(); car.name=code
	var hull=Node3D.new(); hull.name="Hull"; car.add_child(hull); hull.owner=car
	var inclination=file.get_float()
	var panels={}
	for i in file.get_32():
		var key=file.get_buffer(file.get_32()).get_string_from_ascii()
		var position=Vector3(file.get_float(),file.get_float(),file.get_float())
		var mesh=surface(file,file.get_32(),file.get_32())
		if key.ends_with("Glass"):
			mesh.surface_set_material(0,glass)
			panels[key]=mesh
			continue
		var parent=car if WHEELS.has(key) or key=="Distant" else hull
		var piece=part(car,parent,key,mesh,position)
		if key=="Distant":
			piece.visibility_range_begin=32.; piece.visibility_range_begin_margin=2.
			piece.visibility_range_end=110.; piece.visibility_range_end_margin=4.
		if key=="Wheel": piece.set_meta("axis",Vector3(0.,sin(inclination),cos(inclination)))
		if code=="frackhearth" and key.begins_with("Rear"): piece.set_meta("shut",position)
	for key in panels:
		var parent=hull if key=="Glass" else hull.get_node(key.trim_suffix("Glass"))
		var pane=part(car,parent,"Glass",panels[key],Vector3.ZERO)
		pane.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	file.close()
	root.add_child(car)
	var distant=car.get_node("Distant")
	var triangles=0
	for piece in car.find_children("*","MeshInstance3D",true,false):
		if piece==distant: continue
		piece.visibility_parent=piece.get_path_to(distant)
		triangles+=piece.mesh.surface_get_array_index_len(0)/3
	var scene=PackedScene.new()
	var dest=Cars.LOCAL+code
	var ok=scene.pack(car)==OK and ResourceSaver.save(scene,dest+".scn",ResourceSaver.FLAG_COMPRESS)==OK
	if ok and DisplayServer.get_name()!="headless":
		var spec=Cars.MODELS[code]
		var aim=Vector3(0.,Cars.roof(code)*.47,spec.hull.y)
		ok=await photograph(car,dest+".res",aim,maxf(spec.size.z*.70,spec.size.y*1.53))
	print(code," mesh=",triangles," proxy=",distant.mesh.surface_get_array_index_len(0)/3," nodes=",car.get_path_to(hull))
	car.free()
	return ok
