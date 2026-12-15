extends SceneTree
## Production holder, not a second model. Headless verifies the geometry;
## a native window also checks per-instance liquid and the two camera turns.
const Spring=preload("res://scripts/campaign/spring_bottle.gd")
const Props=preload("res://scripts/held_prop_factory.gd")
const Library=preload("res://scripts/asset_library.gd")
var tests=0
var faults=0

func check(ok: bool,note: String):
	tests+=1
	if ok:return
	faults+=1
	printerr("FAIL ",note)

func _initialize():
	call_deferred("run")

func geometry(mesh: ArrayMesh) -> bool:
	for i in mesh.get_surface_count():
		var data=mesh.surface_get_arrays(i)
		var v=data[Mesh.ARRAY_VERTEX]
		var n=data[Mesh.ARRAY_NORMAL]
		var uv=data[Mesh.ARRAY_TEX_UV]
		var triangles=data[Mesh.ARRAY_INDEX]
		if triangles.size()<3 or v.size()!=n.size() or v.size()!=uv.size():return false
		for j in v.size():
			if not v[j].is_finite() or not n[j].is_normalized() or not uv[j].is_finite():return false
		for j in range(0,triangles.size(),3):
			var a=v[triangles[j]]; var b=v[triangles[j+1]]; var c=v[triangles[j+2]]
			if (b-a).cross(c-a).length_squared()<1.e-21:return false
	return true

func run():
	var lib=Library.new()
	var sealed=Props.create("water",lib)
	var spare=Props.create("care_water",lib)
	var open=sealed.duplicate()
	var cap=sealed.get_node(Spring.PATH)
	var mouth=open.get_node("OpenSpout")
	var body=open.get_node(Spring.PATH)
	var box=lib.bounds(sealed)
	check(box.size.distance_to(Vector3(.055862,.2,.064504))<.0003 and box.get_center().length()<.0001,"preserve the 20 cm grip and the palm radius")
	for row in [Spring.sealed,Spring.opened,Spring.neck]:
		check(geometry(row),"indexed curved walls, finite ribs and threads")
	var skin=cap.mesh.surface_get_material(1)
	check(skin.albedo_texture==Spring.LABEL and Spring.LABEL.has_mipmaps(),"wrapped illustrated label with mipmaps")
	var pet=cap.mesh.surface_get_material(0)
	check(pet is ShaderMaterial and pet.shader==Spring.PET and pet.get_shader_parameter("dew")==Spring.DEW,"cold condensation and clear PET")
	var original=body.mesh
	Props.Meals.open_bottle(open,true)
	check(cap.mesh==original and body.mesh!=original and body.mesh==Spring.opened and mouth.visible,"unscrew only one copy")
	check(not sealed.get_node("OpenSpout").visible and spare.get_node(Spring.PATH).mesh==cap.mesh,"care stock and bag stay sealed")
	check(lib.bounds(open).is_equal_approx(box) and absf(mouth.get_aabb().end.y-.100)<.0001,"threaded lip reaches the IK contact")
	check(Spring.after_sip(.72)==1. and Spring.after_sip(1.2)<.08,"level only drops during the sip")
	root.add_child(sealed); root.add_child(spare); root.add_child(open)
	if DisplayServer.get_name()!="headless":
		setup_light()
		sealed.position.x=-.137; sealed.rotation.y=.59
		open.position.x=-.026; open.rotation.y=.59
		spare.position.x=.127; spare.rotation=Vector3(.18,3.21,-.66)
		Spring.level(open,.55); Spring.level(spare,.78)
		await frames(6)
		check(is_equal_approx(float(body.get_instance_shader_parameter("water_fill")),.55) and is_equal_approx(float(spare.get_node(Spring.PATH).get_instance_shader_parameter("water_fill")),.78),"independent water planes")
		await capture("water")
		spare.hide(); sealed.hide(); open.position=Vector3.ZERO
		open.rotation=Vector3(.31,.59,0)
		root.get_camera_3d().fov=15.
		await frames(3)
		await capture("thread")
	Props.Meals.open_bottle(open,false)
	check(body.mesh==original and not mouth.visible,"reset the cap after drinking or cancellation")
	if DisplayServer.get_name()!="headless":
		check(is_equal_approx(float(body.get_instance_shader_parameter("water_fill")),1.),"fresh equipped bottle is full")
		await frames(3)
		await capture("sealed")
	print("SPRING_BOTTLE ",tests," checks ",faults," failures")
	quit(int(faults>0))

func setup_light():
	var camera=Camera3D.new(); root.add_child(camera)
	camera.position=Vector3(0,.096,.905); camera.near=.01; camera.fov=21.
	camera.look_at(Vector3.ZERO); camera.current=true
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR; env.background_color=Color("2b3035")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("aeb8c4"); env.ambient_light_energy=.46
	camera.environment=env
	for setting in [[Vector3(-32,-28,0),Color("f7e4ce"),1.26],[Vector3(-21,142,0),Color("c0e4fa"),1.07]]:
		var sun=DirectionalLight3D.new(); root.add_child(sun)
		sun.rotation_degrees=setting[0]
		sun.light_color=setting[1]; sun.light_energy=setting[2]

func frames(number: int):
	for _i in number: await process_frame

func capture(label: String):
	await RenderingServer.frame_post_draw
	var dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if dir.is_empty():return
	var image=root.get_texture().get_image()
	check(image.save_webp(dir+"/"+label+".webp",false,.96)==OK,"material readback: "+label)
