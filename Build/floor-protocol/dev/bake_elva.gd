extends SceneTree
## Native, self-contained car meshes. No glTF import or material conversion
## during play. The four rims share one ArrayMesh; each lens evaluates its
## own HLOD, including the handheld and vehicle cameras.
const PATH="res://assets/rides/elva.scn"
const PHOTO="res://assets/rides/elva.res"
const WHEELS={
	"FL":Vector3(-.845,.337,-1.218),"FR":Vector3(.845,.337,-1.218),
	"RL":Vector3(-.845,.337,1.545),"RR":Vector3(.845,.337,1.545)
}
var lacquer=ShaderMaterial.new()

func _initialize():
	call_deferred("assemble")

func surface(f: FileAccess,count: int,tiers: int) -> ArrayMesh:
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=f.get_buffer(count*12).to_vector3_array()
	arrays[Mesh.ARRAY_NORMAL]=f.get_buffer(count*12).to_vector3_array()
	arrays[Mesh.ARRAY_COLOR]=f.get_buffer(count*16).to_color_array()
	arrays[Mesh.ARRAY_TEX_UV]=f.get_buffer(count*8).to_vector2_array()
	arrays[Mesh.ARRAY_TEX_UV2]=f.get_buffer(count*8).to_vector2_array()
	var lods={}
	for i in tiers:
		var indices=f.get_buffer(f.get_32()*4).to_int32_array()
		if i==0: arrays[Mesh.ARRAY_INDEX]=indices
		else: lods[[0.,.011,.027][i]]=indices
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],lods)
	mesh.surface_set_material(0,lacquer)
	return mesh

func part(car: Node3D,parent: Node3D,key: String,mesh: ArrayMesh,at: Vector3) -> MeshInstance3D:
	var piece=MeshInstance3D.new()
	piece.name=key
	piece.mesh=mesh
	piece.position=at
	piece.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	if key in ["Lights","Wheel","BrakeL","BrakeR","Distant"]:
		piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(piece); piece.owner=car
	return piece

func assemble():
	var source=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--source="): source=arg.trim_prefix("--source=")
	var f=FileAccess.open(source,FileAccess.READ)
	if not f:
		push_error("Expected --source=<prepared vertex stream>")
		quit(1); return
	lacquer.shader=load("res://shaders/elva.gdshader")
	var car=Node3D.new()
	car.name="Elva"
	var hull=Node3D.new()
	hull.name="Hull"
	car.add_child(hull); hull.owner=car
	for i in f.get_32():
		var key=f.get_buffer(f.get_32()).get_string_from_ascii()
		var position=Vector3(f.get_float(),f.get_float(),f.get_float())
		var mesh=surface(f,f.get_32(),f.get_32())
		if key=="Rim":
			for wheel in WHEELS:
				var rim=part(car,car,wheel,mesh,WHEELS[wheel])
				if wheel.ends_with("L"): rim.rotation.y=PI
		elif key=="Distant":
			var proxy=part(car,car,key,mesh,position)
			proxy.visibility_range_begin=32.
			proxy.visibility_range_begin_margin=2.
			proxy.visibility_range_end=110.
			proxy.visibility_range_end_margin=4.
		else:
			part(car,car if key.begins_with("Brake") else hull,key,mesh,position)
	while f.get_position()<f.get_length():
		var key=f.get_buffer(f.get_32()).get_string_from_ascii()
		var clip=AudioStreamWAV.new()
		clip.mix_rate=f.get_32()
		clip.format=AudioStreamWAV.FORMAT_16_BITS
		clip.loop_end=f.get_32()
		clip.data=f.get_buffer(clip.loop_end*2)
		if key in ["Low","Boost","Asphalt","Slip"]:
			clip.loop_mode=AudioStreamWAV.LOOP_FORWARD
		var player=AudioStreamPlayer3D.new()
		player.name=key; player.bus="SFX"; player.stream=clip
		player.unit_size=5.; player.max_distance=49.
		player.attenuation_filter_cutoff_hz=6200
		player.position=Vector3(0,.51,1.48 if key in ["Low","Boost"] else .04)
		car.add_child(player); player.owner=car
	f.close()
	root.add_child(car)
	var distant=car.get_node("Distant")
	var triangles=0
	for piece in car.find_children("*","MeshInstance3D",true,false):
		if piece!=distant:
			piece.visibility_parent=piece.get_path_to(distant)
			triangles+=piece.mesh.surface_get_array_index_len(0)/3
	print("ELVA mesh triangles=",triangles,"  proxy=",distant.mesh.surface_get_array_index_len(0)/3)
	var scene=PackedScene.new()
	if scene.pack(car)!=OK or ResourceSaver.save(scene,PATH,ResourceSaver.FLAG_COMPRESS)!=OK:
		car.free(); quit(1); return
	if DisplayServer.get_name()!="headless":
		if not await photograph(car):
			car.free(); quit(1); return
	car.free()
	quit()

func photograph(car: Node3D,file=PHOTO,aim=Vector3(0,.51,0),span=3.19) -> bool:
	var view=SubViewport.new()
	view.own_world_3d=true
	view.transparent_bg=true
	view.size=Vector2i(1536,960)
	view.msaa_3d=Viewport.MSAA_4X
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	car.reparent(view)
	var stage=WorldEnvironment.new()
	var env=Environment.new()
	env.background_mode=Environment.BG_CLEAR_COLOR
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("f8faff"); env.ambient_light_energy=.87
	stage.environment=env; view.add_child(stage)
	for setup in [[Vector3(3.,4.,-2.),2.2,Color("fff5df")],[Vector3(-2.,1.,2.),2.6,Color("d3e4ff")],[Vector3(.5,1.,2.),.65,Color("ffdeba")]]:
		var sun=DirectionalLight3D.new(); view.add_child(sun)
		sun.position=setup[0]; sun.light_energy=setup[1]; sun.light_color=setup[2]; sun.look_at(Vector3.ZERO)
	var eye=Camera3D.new()
	view.add_child(eye)
	eye.projection=Camera3D.PROJECTION_ORTHOGONAL
	eye.size=span
	eye.position=aim+Vector3(-4.,1.82,-3.16); eye.look_at(aim)
	await process_frame; await RenderingServer.frame_post_draw
	var image=view.get_texture().get_image()
	image.resize(384,240,Image.INTERPOLATE_LANCZOS)
	image.fix_alpha_edges(); image.generate_mipmaps()
	var icon=PortableCompressedTexture2D.new()
	icon.keep_compressed_buffer=true
	icon.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	car.reparent(root)
	view.free()
	return ResourceSaver.save(icon,file)==OK
