extends RefCounted
const PATH="res://assets/library/psx_case/"
static func model(caption: String="住户通讯录\n留存录像") -> Node3D:
	var root=Node3D.new(); root.name="PSXArchiveCase"
	var mesh=MeshInstance3D.new(); mesh.mesh=load(PATH+"archive_case.obj"); root.add_child(mesh)
	var bounds=mesh.mesh.get_aabb(); var factor=.32/maxf(bounds.size.x,bounds.size.y)
	mesh.scale=Vector3.ONE*factor; mesh.position=-bounds.get_center()*factor
	var title=Label3D.new(); title.font=preload("res://scripts/horror_typography.gd").FONT; title.text="槐 荫 里\n\n"+caption+"\n\n住户留存 / 01"; title.font_size=32; title.pixel_size=.0006; title.modulate=Color("23372e"); title.outline_size=0; title.no_depth_test=false; title.position=Vector3(.018,0,.011); root.add_child(title)
	root.set_meta("asset_source","Free_PSX_Case_Template / psx_case_NTSC.obj / sodaraptor")
	return root
static func apply(map: Node3D):
	if map.get_meta("layout_revision","")!="huaiyin-v6" or map.has_meta("psx_archive_case"): return
	for house in ["HouseA","HouseB"]:
		var g=map.get_node("Buildings/"+house+"/Gameplay"); var old=g.get_node("Journal")
		if old.has_meta("asset_source"): continue
		var at=old.position; old.free()
		var case=model(); case.name="Journal"; g.add_child(case); case.position=at; case.rotation_degrees=Vector3(-90,0,8)
	map.set_meta("psx_archive_case",true)
static func refresh_typography(map: Node3D):
	# Prepared neighborhoods retain the old case label; refresh only these two props.
	for house in ["HouseA","HouseB"]:
		var journal=map.get_node_or_null("Buildings/"+house+"/Gameplay/Journal")
		if journal and journal.get_meta("asset_source","").begins_with("Free_PSX_Case_Template"):
			for child in journal.get_children():
				if child is Label3D: child.font=preload("res://scripts/horror_typography.gd").FONT
static func preview(parent: Control):
	var container=SubViewportContainer.new(); container.custom_minimum_size=Vector2(820,250); container.stretch=true; parent.add_child(container)
	var view=SubViewport.new(); view.size=Vector2i(820,250); view.own_world_3d=true; view.render_target_update_mode=SubViewport.UPDATE_ALWAYS; container.add_child(view)
	var scene=Node3D.new(); view.add_child(scene); for i in 2:
		var case=model("住户通讯录" if i==0 else "门外录像"); scene.add_child(case); case.position.x=-.20 if i==0 else .20; case.rotation_degrees=Vector3(-12,-18 if i==0 else 18,-7 if i==0 else 7)
	var env=WorldEnvironment.new(); env.environment=Environment.new(); env.environment.background_mode=Environment.BG_COLOR; env.environment.background_color=Color("17201e"); env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color=Color.WHITE; env.environment.ambient_light_energy=.7; scene.add_child(env)
	var light=DirectionalLight3D.new(); light.rotation_degrees=Vector3(-30,-30,0); light.light_energy=1.5; scene.add_child(light)
	var camera=Camera3D.new(); camera.position=Vector3(0,0,.65); camera.near=.01; camera.projection=Camera3D.PROJECTION_ORTHOGONAL; camera.size=.52; scene.add_child(camera); camera.current=true
