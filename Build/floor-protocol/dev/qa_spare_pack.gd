extends SceneTree
## Both legends ride the actual D4-02 service pack, not a camera decal.
const Practice=preload("res://scripts/campaign/five_day_robot_practice.gd")
const Walker=preload("res://scripts/campaign/service_walker.gd")
var checks=0
var failed=0

func check(ok: bool,why: String):
	checks+=1
	if not ok:
		print("FAIL ",why)
		failed+=1

func _initialize(): call_deferred("run")

func run():
	var tray=Practice.new()
	var box=Node3D.new()
	root.add_child(box)
	tray.item=Node3D.new()
	box.add_child(tray.item)
	tray.build_cell()
	var part=tray.item.get_node("CarryPack")
	var skin=part.mesh
	var section=skin.get_surface_count()-1
	var stock=skin.surface_get_material(section)
	check(stock.albedo_texture==preload("res://assets/night_round/sp4.png") and stock.albedo_texture.get_image().has_mipmaps(),"print with filtered reductions")
	check(not stock.texture_repeat and stock.cull_mode==BaseMaterial3D.CULL_BACK,"no mirrored bleed or reverse type")
	check(tray.item.get_child_count()==1 and part.get_child_count()==0,"a single fitted pack")
	var arrays=skin.surface_get_arrays(section)
	var pts=arrays[Mesh.ARRAY_VERTEX]; var uv=arrays[Mesh.ARRAY_TEX_UV]
	var normals=arrays[Mesh.ARRAY_NORMAL]
	check(pts.size()==12,"two full labels")
	for i in pts.size():
		var side=signf(pts[i].z)
		check(absf(absf(pts[i].z)-.0773)<.0001 and absf(pts[i].x)<.063 and absf(pts[i].y-.084)<.042,"print sits in the bezel")
		check((uv[i].x==0.)==(pts[i].x*side<0.) and (uv[i].y==0.)==(pts[i].y>.084),"reading order agreed on both sides")
		check(normals[i].z*side>.999,"faces out")
		if i%3==0:
			check((pts[i+1]-pts[i]).cross(pts[i+2]-pts[i]).dot(normals[i])<0,"front winding")
	var legs=Node3D.new()
	box.add_child(legs)
	tray.item.reparent(legs,false); tray.item.position=Walker.CELL_SEAT
	check(part.mesh==skin and part.global_position.distance_to(legs.to_global(Walker.CELL_SEAT))<.0001,"same print after mounting")
	tray.item.reparent(box,false); tray.item.position=Vector3.ZERO
	var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if not folder.is_empty() and DisplayServer.get_name()!="headless":
		var lens=Camera3D.new()
		box.add_child(lens); lens.near=.012; lens.fov=44
		var light=OmniLight3D.new()
		box.add_child(light); light.position=Vector3(-.31,.56,.28); light.light_energy=.46
		lens.environment=Environment.new()
		lens.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
		lens.environment.ambient_light_color=Color("d0dffa")
		lens.environment.ambient_light_energy=.29
		for side in [-1,1]:
			lens.position=Vector3(.138*side,.211,.398*side)
			lens.look_at(Vector3.UP*.098)
			for step in 4: await process_frame
			await RenderingServer.frame_post_draw
			check(root.get_texture().get_image().save_webp(folder+"/cell-"+str(side)+".webp",true,.97)==OK,"captured")
	box.free()
	quit(0 if failed==0 else 1)
	print("SPARE_PACK ",checks," checks ",failed," failures")
