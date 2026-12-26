extends "res://dev/qa_home_apertures.gd"
## The D1 kitchen, including the original cabinet, three gameplay fruit
## and lamp circuit. Extra close lenses inspect the actual lit geometry;
## the main views use the same positions and FOV as qa_home_apertures.
const Island=preload("res://scripts/campaign/kitchen_island.gd")
const Fruit=preload("res://scripts/campaign/still_life.gd")

func optic(key: String,eye: Vector3,target: Vector3,angle: float):
	var fov=p.camera.fov
	p.camera.fov=angle
	p.camera.global_position=home.to_global(eye)
	p.camera.look_at(home.to_global(target))
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_webp(output.path_join(key+".webp"),false,.96)==OK,"close view: "+key)
	p.camera.fov=fov

func review():
	var visual=c.map.get_node("Buildings/A02")
	var source=visual.get_node("Kitchen_01")
	var prep=home.get_node("Preparation")
	var lid=home.get_node("XiaomanLid")
	var jug=home.get_node("ClearPitcher")
	var cabinet=c.wardrobe.cabinets.rig("cabinet_housea_kitchen_island_0")
	check(source.visible and not cabinet.can_hide and not cabinet.leaves.is_empty() and c.targets.has(cabinet.key),"original fronts and storage target")
	check(not visual.get_node("Box_Pizza_002").visible and not visual.get_node("Cutlery").visible and not visual.get_node("Blender_Vaso").visible,"one of each fitting")
	check(jug.material_override is ShaderMaterial and jug.material_override.shader==preload("res://shaders/vessel_glass.gdshader"),"installed pitcher glass")
	check(prep.layers==c.home_lighting.LAYER and lid.layers==prep.layers,"same interior receivers")
	var finish=[]
	for i in prep.mesh.get_surface_count():
		var m=prep.get_active_material(i)
		if m is StandardMaterial3D and m.albedo_texture: finish.append(m.albedo_texture.resource_path.get_file())
	var surface=home.global_transform.affine_inverse()*source.global_transform*source.get_aabb()
	var stone=source.get_active_material(0)
	print("WORKTOP ",finish," ",surface," clearance_mm=",(Island.TOP-surface.end.y)*1000.)
	check(stone is StandardMaterial3D and stone.normal_enabled and stone.albedo_texture.resource_path.get_file()=="Marble.jpg","original slab with local fine relief")
	check(absf(surface.end.y-Island.TOP)<.001,"top within one millimetre of counter fittings")
	check(finish.has("china_ware.png") and finish.has("carton.png") and finish.has("Wood006_2K_Color.jpg"),"porcelain, corrugation and cutting grain are present")
	for i in 3:
		var apple=home.get_node("Orchard/"+Fruit.TARGETS[i])
		check(apple.visible and apple.collision_layer==4 and apple==c.targets[Fruit.TARGETS[i]] and apple.position.is_equal_approx(Fruit.PLACES[i]+Vector3.UP*.052),"unchanged fruit target "+str(i))
	# Cast against the lit mesh itself: from the crust side and the table,
	# the closed seam must have equal height at all four corner returns.
	# Use millimetres for short segments: in metres the narrow annulus of
	# the foot gives a 4e-6 determinant, treated as parallel by Geometry3D.
	var mm=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*1000.),Vector3.ZERO)
	var cardboard=TriangleMesh.new()
	if cardboard.create_from_faces(mm*prep.mesh.get_faces()):
		var blender=Island.MOTOR+Vector3(-.078,0.,.076).rotated(Vector3.UP,-1.84)
		for at in [blender+Vector3(.01,0,.006),Island.BOARD-Vector3.UP*.033,Vector3(3.454,Island.TOP,-3.684),Vector3(3.266,Island.TOP,-4.049)]:
			var support=cardboard.intersect_segment(mm*at-Vector3.UP*25.,mm*at+Vector3.UP*20.)
			check(not support.is_empty() and absf(support.position.y-surface.end.y*1000.)<1.,"foot within one millimetre of stone "+str(at))
		for x in [-.18,.18]:
			for z in [-.18,.18]:
				var spot=Vector3(x,0.,z)
				var at=mm*Island.PACK*spot
				var top=cardboard.intersect_segment(at+Vector3.UP*190.,at)
				var base=cardboard.intersect_segment(at-Vector3.UP*20.,at+Vector3.UP*20.)
				check(not top.is_empty() and absf(top.position.y-lid.position.y*1000.)<1. and not base.is_empty() and absf(base.position.y-Island.TOP*1000.)<1.,"lid contact and underside support "+str(spot))
	else: check(false,"preparation mesh available")
	await grade(1)
	await capture("morning-","counter")
	await capture("morning-","bay")
	await optic("box",Vector3(2.45,1.91,-3.58),Vector3(2.97,1.55,-3.31),42.)
	await optic("crease",Vector3(2.53,1.63,-3.14),Vector3(2.78,1.536,-3.34),36.)
	await optic("crock",Vector3(2.58,1.93,-4.34),Vector3(3.23,1.687,-4.01),40.)
	await optic("board",Vector3(2.49,1.97,-4.58),Vector3(2.978,1.567,-4.52),42.)
	await optic("machine",Vector3(2.77,1.91,-4.93),Vector3(3.36,1.71,-4.76),49.)
	await optic("iron",Vector3(3.11,1.971,-3.522),Vector3(3.425,1.542,-3.594),42.)
	event("D3-06")
	var dark=await capture("night-","counter")
	c.model.data.flags.home_lights={"home_light_living":true,"home_light_kitchen":true}
	c.public=c.model.public_view(); c.home_lighting.tick()
	var lit=await capture("lit-","counter")
	check(lit>dark*1.4,"working kitchen switch")
