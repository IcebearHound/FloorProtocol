extends "res://scripts/cabinet_rig.gd"
## Original Abandoned House frame, drawer, wood UVs and independent door leaves.
func build_large(cabinet_key: String):
	var mat=StandardMaterial3D.new(); mat.albedo_color=Color("544332")
	build(cabinet_key,Vector3(1.38,2.30,1.06),mat)
	for node in get_children():
		if node is MeshInstance3D: node.hide() # Keep simple collision behind the original mesh.
	var model=preload("res://assets/library/large_wardrobe/wardrobe.glb").instantiate(); add_child(model)
	model.scale.y=.92 # Fit the bedroom's sloped ceiling while retaining adult height.
	for mesh in model.find_children("*","MeshInstance3D",true,false):
		mesh.visibility_range_end=0; mesh.ignore_occlusion_culling=true
		for i in mesh.mesh.get_surface_count():
			var source=mesh.get_active_material(i)
			if source is StandardMaterial3D:
				var wood=source.duplicate(); wood.roughness=.9; wood.metallic=0
				wood.emission_enabled=false; wood.cull_mode=BaseMaterial3D.CULL_DISABLED
				wood.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				mesh.set_surface_override_material(i,wood)
		if str(mesh.name)=="Frame":
			# Close the source prop's open upper back with its original wood.
			var backing=get_node("Back")
			backing.position.z=-.96
			backing.material_override=mesh.get_active_material(0); backing.show()
		if str(mesh.name) in ["LeftLeaf","RightLeaf"]:
			var bounds: AABB=global_transform.affine_inverse()*mesh.global_transform*mesh.mesh.get_aabb()
			add_leaf(mesh,-1 if bounds.get_center().x<0 else 1)
	# The drawer remains below the standing platform; the removed middle
	# shelf leaves a real cavity for a crouched character and backpack.
	var floor_mesh=panel("StandingPlatform",Vector3(0,.455,-.53),Vector3(1.16,.035,.84),mat)
	floor_mesh.hide()
	pocket=Vector3(0,.49,-.52); inner=AABB(Vector3(-.56,.49,-.93),Vector3(1.12,1.71,.85))
	can_hide=true; crouched=true; eye_height=1.22; approach=Vector3(0,.025,.57)
	get_node("Interaction").set_meta("approach",approach)
	get_node("Interaction").set_meta("title","双开门衣柜 · 躲藏 / 更衣")
	set_meta("large_home_wardrobe",true); set_meta("source_asset","Abandoned_House/Closet.003 + p.051–p.053")

func advance(goal: float,delta: float,occupant: int=0):
	opening=move_toward(opening,goal,maxf(0,delta)*1.35)
	for leaf in leaves:
		# Match ordinary door behaviour: finish swinging, then separate any
		# bystander safely. The hiding occupant is controlled by its sequence.
		var angle=leaf.side*swing_direction*opening*PI*.53
		if is_instance_valid(chapter): preload("res://scripts/campaign/door_separation.gd").advance(chapter,leaf.node,angle,delta,is_equal_approx(opening,goal))
		else: leaf.node.rotation.y=angle
