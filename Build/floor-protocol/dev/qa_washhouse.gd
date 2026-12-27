extends SceneTree
## Exercise the actual exported B04 mesh, not a second build of the forms.
const Fronts=preload("res://scripts/campaign/laundry_portholes.gd")
const Kit=preload("res://dev/weave_04.gd")
var checks=0
var failures=0
var path=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
var lens: Camera3D

func check(ok: bool,title: String):
	checks+=1
	if not ok:
		printerr("FAIL ",title)
		failures+=1

func _initialize(): call_deferred("run")

func snap(tag: String,at: Vector3,target: Vector3,fov: float):
	lens.global_position=at
	lens.look_at(target); lens.fov=fov
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var photo=root.get_texture().get_image()
	check(photo.save_webp(path.path_join(tag+".webp"),true,.96)==OK,"capture "+tag)

func run():
	var shop=load("res://huaiyin_v6/map/prefabs/laundry.tscn").instantiate()
	root.add_child(shop)
	var objects=shop.find_children("*","CollisionObject3D",true,false)
	var kit=Fronts.furnish(shop)
	check(Fronts.furnish(shop)==kit and kit.mesh.get_surface_count()==5,"one stationary bank, five draw surfaces")
	check(shop.find_children("*","CollisionObject3D",true,false)==objects,"original collisions untouched")
	var anchors=kit.mesh.get_meta("anchors")
	var shells=kit.mesh.get_meta("shells")
	check(anchors.size()==6 and shells.size()==6,"four baskets and two bins")
	for i in shells.size():
		var node=shop.get_node(shells[i])
		check(not node.visible and node.layers==kit.layers,"only old geometry retired: "+shells[i])
		var box=node.transform*node.get_aabb()
		var p=box.get_center()
		p.y=box.position.y
		check(p.distance_to(anchors[i])<.023,"still on the original support")
	var samples=[]
	for i in kit.mesh.get_surface_count():
		var tex=kit.mesh.surface_get_material(i).albedo_texture
		if tex and tex in [Kit.WICKER,Kit.TOWEL]: samples.append(tex)
	check(samples.size()==2 and samples.all(func(tex):return tex.get_image().has_mipmaps()),"two fitted scans with mipmaps")
	for name in ["Laundry_cover_009","Laundry_S_conver_02_003","DoorsWood","towels","hanging_clothes"]:
		check(shop.get_node(name).visible,"unmodified "+name)
	if DisplayServer.get_name()!="headless" and not path.is_empty():
		lens=Camera3D.new(); shop.add_child(lens); lens.current=true
		var sky=Environment.new()
		sky.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
		sky.ambient_light_color=Color("cbdbeb")
		sky.ambient_light_energy=.4; lens.environment=sky
		var bulb=OmniLight3D.new()
		shop.add_child(bulb)
		bulb.position=Vector3(2.77,2.81,-11.34)
		bulb.light_color=Color("fff0d2"); bulb.omni_range=5.8; bulb.light_energy=2.0
		bulb.shadow_enabled=true
		await snap("cloth",Vector3(2.58,1.94,-10.002),Vector3(1.31,1.73,-10.46),40)
		await snap("bench",Vector3(2.28,1.47,-12.94),Vector3(3.89,.88,-13.55),57)
		await snap("bin",Vector3(1.97,1.65,-11.77),Vector3(3.82,.77,-11.89),55)
		await snap("inside",Vector3(1.54,1.36,-13.23),Vector3(1.1,.44,-13.79),54)
	shop.queue_free()
	await process_frame
	print("WASH_KIT ",checks," checks ",failures," failures")
	quit(int(failures>0))
