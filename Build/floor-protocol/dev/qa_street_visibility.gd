extends SceneTree
## Isolated rendering drill for Forward+ and Compatibility. No city wall can
## accidentally stand in for a vanished print. Look back down the same path.
const Screens=preload("res://scripts/campaign/district_screens.gd")
const Ads=preload("res://scripts/campaign/street_ads.gd")
const Signs=preload("res://scripts/campaign/shop_signs.gd")
const Budget=preload("res://scripts/campaign/huaiyin_render_budget.gd")
var failures=0

func _initialize(): call_deferred("run")

func check(ok: bool,what: String):
	if not ok:
		failures+=1
		print("FAIL ",what)

func approach(eye: Camera3D,box: MeshInstance3D,limit: float):
	var face=box.get_node("Enamel")
	for d in [limit-2.,limit+.5,limit+12.,limit+.5,limit-2.]:
		eye.global_position=face.global_position+face.global_basis.z*d
		eye.look_at(face.global_position)
		await process_frame
		await RenderingServer.frame_post_draw
		var image=eye.get_viewport().get_texture().get_image()
		if not image or image.is_empty():
			check(false,"no viewport readback")
			return
		var center=image.get_size()/2
		var lit=0
		for y in range(-3,4):
			for x in range(-3,4):
				if image.get_pixel(center.x+x,center.y+y).v>.08: lit+=1
		check(lit>=12,"%s print at %.1f m (%d lit pixels)"%[box.name,d,lit])

func run():
	if DisplayServer.get_name()=="headless":
		print("Street visibility requires a renderer")
		quit(2); return
	var view=SubViewport.new()
	view.size=Vector2i(640,400)
	view.own_world_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var street=Node3D.new()
	view.add_child(street)
	var eye=Camera3D.new()
	eye.environment=Environment.new()
	eye.environment.background_mode=Environment.BG_COLOR
	eye.environment.background_color=Color.BLACK
	eye.environment.ambient_light_source=Environment.AMBIENT_SOURCE_DISABLED
	eye.fov=18.
	view.add_child(eye)
	eye.current=true
	Screens.pair(street,"Walk",Vector3(0,2,0),0.,1.51,Screens.BEACH,Screens.PASTE)
	Screens.pair(street,"Road",Vector3(8,2,0),0.,3.66,Screens.CAR,Screens.WATCH)
	Ads.fit(street,"Poster",Vector3(-8,2,0),0.,1.14,Ads.plate(Ads.TRADE,1))
	var trim=MeshInstance3D.new()
	trim.mesh=BoxMesh.new(); trim.position=Vector3(32,0,0); street.add_child(trim)
	Signs.Street.detail(trim,24.)
	var other=MeshInstance3D.new()
	other.mesh=BoxMesh.new(); other.position=Vector3(36,0,0); street.add_child(other)
	Budget.apply(street)
	check(other.visibility_range_end>0.,"unrelated mesh still budgeted")
	var forward=RenderingServer.get_current_rendering_method()=="forward_plus"
	check(trim.visibility_range_end==24. and trim.visibility_range_end_margin>0. and (trim.visibility_range_fade_mode==GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF)==forward,"trim keeps its renderer policy")
	# A late addition on an already prepared street takes the same path.
	Signs.cabinet(street,"Shop",Vector3(16,2,0),Vector2(6,2),.22,Signs.face(Signs.ENAMEL,false))
	for key in ["Walk","WalkBack","Road","RoadBack","Poster","Shop"]:
		var box=street.get_node(key)
		var parts=box.find_children("*","GeometryInstance3D",true,false)
		parts.append(box)
		check(parts.all(func(n): return n.visibility_range_begin==0. and n.visibility_range_end==0. and not n.ignore_occlusion_culling),key+" continuous face, frame and supports")
		var surface=box.mesh.get("_surfaces")[0]
		var lods=surface.get("lods",[])
		check(lods.size()==2 and lods[0]>0. and lods[1].size()>0 and lods[1].size()<surface.index_data.size()/4,key+" single cheap distance tier")
		var art=box.get_node("Enamel").material_override
		if art is ShaderMaterial: art.set_shader_parameter("cue",0.)
	for row in [["Walk",39.],["WalkBack",39.],["Poster",42.],["Road",62.],["RoadBack",62.],["Shop",140.]]:
		await approach(eye,street.get_node(row[0]),row[1])
	view.free()
	print("STREET_VISIBILITY failures=",failures)
	quit(1 if failures else 0)
