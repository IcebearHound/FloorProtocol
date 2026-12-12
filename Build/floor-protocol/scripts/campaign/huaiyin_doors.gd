extends RefCounted
## Attach gameplay to the original v6 patio and garage leaves, without editing assets.
const Layout=preload("res://scripts/campaign/neighborhood_layout.gd")
static func apply(map: Node3D):
	if map.get_meta("layout_revision","")!="huaiyin-v6" or map.has_meta("extra_house_doors"): return
	# Preserve the glass treatment before moving patio meshes out of their visual root.
	preload("res://scripts/campaign/huaiyin_windows.gd").apply(map)
	var count=0
	for house in Layout.HOUSES:
		var home=map.get_node("Buildings/"+house)
		var visual=map.get_node("Buildings/"+str(home.get_meta("visual_building")))
		var fixed=visual.get_node("garden_gate_01") as MeshInstance3D
		var fixed_bounds: AABB=home.global_transform.affine_inverse()*fixed.global_transform*fixed.mesh.get_aabb()
		fixed.set_meta("fixed_patio_panel",true)
		for spec in [["garden_gate","garden_door_left",-1.0],["Garage_Door","garage_front",1.0],["Garage_Door_01","garage_rear",-1.0]]:
			var mesh=visual.get_node_or_null(spec[0]) as MeshInstance3D
			if not mesh: continue
			var key=Layout.scoped(house,spec[1]); var overhead=str(spec[1]).begins_with("garage_")
			var bounds: AABB=home.global_transform.affine_inverse()*mesh.global_transform*mesh.mesh.get_aabb()
			var pivot=Node3D.new(); pivot.name="Door_"+spec[1]; home.add_child(pivot)
			pivot.position=bounds.get_center()
			if overhead:
				pivot.position.y=bounds.end.y
				pivot.set_meta("door_motion","shutter"); pivot.set_meta("open_angle",float(spec[2])*PI*.5)
			else:
				pivot.position.x+=float(spec[2])*bounds.size.x*.5
				pivot.position.y=bounds.position.y
				pivot.set_meta("open_angle",PI*.5)
				# Keep the vendor's two parallel tracks. Only the left panel slides
				# right, ending alongside the fixed right panel; no diagonal motion.
				pivot.set_meta("door_motion","sliding"); pivot.set_meta("slide_offset",Vector3(fixed_bounds.get_center().x-bounds.get_center().x,0,0)); pivot.set_meta("closed_position",pivot.position)
				var clearance=PhysicsShapeQueryParameters3D.new(); clearance.shape=BoxShape3D.new(); clearance.shape.size=bounds.size+Vector3(.025,0,.025); clearance.collision_mask=2
				pivot.set_meta("slide_clearance",clearance); pivot.set_meta("slide_center",bounds.get_center()-pivot.position)
				var sweep=PhysicsShapeQueryParameters3D.new(); sweep.shape=BoxShape3D.new(); sweep.collision_mask=2
				pivot.set_meta("slide_leading_clearance",sweep)
				pivot.set_meta("opening",0.0)
			pivot.set_meta("hinge",true); pivot.set_meta("door_key",key); pivot.set_meta("world_interactable","door")
			mesh.reparent(pivot,true)
			var area=Area3D.new(); area.name="Interact_"+spec[1]; area.collision_layer=4; area.collision_mask=0
			# Garage operation stays reachable at the doorway with the panel overhead.
			(home if overhead else pivot).add_child(area)
			area.global_position=home.to_global(bounds.get_center())
			area.set_meta("campaign_target",key); area.set_meta("title","车库门 / 开关" if overhead else "客厅玻璃门 · 左扇向右推拉")
			var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=bounds.size+Vector3(.06,0,.06); area.add_child(shape)
			for body in mesh.find_children("*","PhysicsBody3D",true,false): body.set_meta("campaign_target",key)
			if overhead: preload("res://scripts/campaign/garage_shutter.gd").build(pivot,mesh,bounds)
			# Preserve the baked street/room navigation, bridging only this actual
			# doorway. Links stay in the house frame while their leaves move.
			var region=map.get_node("Navigation")
			var link=NavigationLink3D.new(); link.name="Passage_"+spec[1]; link.enabled=false; link.bidirectional=true
			home.add_child(link); link.set_navigation_map(region.neighborhood_map)
			var floor_center=bounds.get_center(); floor_center.y=bounds.position.y+.08
			link.start_position=floor_center+Vector3.FORWARD*.85; link.end_position=floor_center+Vector3.BACK*.85
			pivot.set_meta("passage_link",pivot.get_path_to(link))
			count+=1
		# The original upper bathroom is a separate baked navigation island.
		# Connect only its actual doorway; the normal moving leaf still blocks
		# physics and the passage is enabled only after that leaf opens fully.
		var bathroom=home.get_node("Door_interior_Door_005")
		var area= bathroom.get_child(0) if bathroom.get_child(0) is Area3D else null
		for child in bathroom.get_children():
			if child is Area3D: area=child; break
		if is_instance_valid(area):
			var size=area.get_child(0).shape.size
			var center=home.to_local(area.global_position); center.y-=size.y*.5-.08
			var across=(Vector3.RIGHT if size.x<size.z else Vector3.BACK)*.85
			var link=NavigationLink3D.new(); link.name="UpperBathroomPassage"; link.enabled=false; link.bidirectional=true; home.add_child(link)
			link.start_position=center-across; link.end_position=center+across
			link.set_navigation_map(map.get_node("Navigation").neighborhood_map)
			bathroom.set_meta("passage_link",bathroom.get_path_to(link))
	map.set_meta("extra_house_doors",count)
	map.set_meta("patio_single_slider",true)
	# The restaurant entrance includes a handle (35.54 cm overall depth),
	# so the old generic 35 cm thickness filter skipped the actual front door.
	var diner=map.get_node("Buildings/Diner")
	var visual=map.get_node("Buildings/B03")
	for name in ["Door_03","Cubicles_Door","Cubicles_Door_01","Cubicles_Door_02"]:
		var mesh=visual.get_node_or_null(name) as MeshInstance3D
		if not mesh: continue
		var bounds: AABB=diner.global_transform.affine_inverse()*mesh.global_transform*mesh.mesh.get_aabb()
		var pivot=Node3D.new(); pivot.name="Door_service_Diner_"+name; diner.add_child(pivot)
		pivot.global_position=mesh.global_position; pivot.position.y=bounds.position.y
		var key="service_Diner_"+name
		pivot.set_meta("hinge",true); pivot.set_meta("door_key",key); pivot.set_meta("world_interactable","door"); pivot.set_meta("open_angle",PI*.5)
		mesh.reparent(pivot,true)
		var area=Area3D.new(); area.name="Interact"; area.collision_layer=4; area.collision_mask=0; pivot.add_child(area)
		area.global_position=diner.to_global(bounds.get_center()); area.set_meta("campaign_target",key); area.set_meta("title","餐厅 / 开关门")
		var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=bounds.size+Vector3(.06,0,.06); area.add_child(shape)
		for body in mesh.find_children("*","PhysicsBody3D",true,false): body.set_meta("campaign_target",key)
static func passage_link(pivot: Node3D) -> NavigationLink3D:
	var stored=pivot.get_meta("passage_link",NodePath(""))
	if typeof(stored)==TYPE_NODE_PATH:
		return pivot.get_node_or_null(stored) as NavigationLink3D if not stored.is_empty() else null
	if typeof(stored)!=TYPE_OBJECT or not is_instance_valid(stored) or not stored is NavigationLink3D: return null
	var map: Node=pivot
	while map!=null and not map.has_node("Navigation"): map=map.get_parent()
	if stored.get_parent()!=pivot.get_parent() and (map==null or not map.is_ancestor_of(stored)): return null
	pivot.set_meta("passage_link",pivot.get_path_to(stored))
	return stored
static func update_navigation(pivot: Node3D,opening: bool):
	if not pivot.has_meta("passage_link"): return
	var link=passage_link(pivot)
	if not is_instance_valid(link): return
	var angle=pivot.rotation.x if pivot.get_meta("door_motion","")=="overhead" else pivot.rotation.y
	# Do not plan a crossing through a closing or partly obstructed panel.
	var passable=opening and (float(pivot.get_meta("opening",0.0))>=.98 if pivot.get_meta("door_motion","") in ["shutter","sliding"] else absf(angle)>=PI*.47)
	if link.enabled!=passable: link.enabled=passable
static func advance_overhead(pivot: Node3D,angle: float,delta: float):
	pivot.set_meta("door_obstructed",false)
	var remaining=minf(absf(angle-pivot.rotation.x),maxf(0,delta)*.85)
	if remaining<.00001: return
	var query: PhysicsShapeQueryParameters3D=pivot.get_meta("panel_clearance")
	var local_center=Vector3(0,-query.shape.size.y*.5,0)
	# Sweep in short angular steps even after a long frame. The panel waits for
	# people to clear its path instead of pushing them into garage furniture.
	while remaining>.00001:
		var step=minf(remaining,.04); var next=move_toward(pivot.rotation.x,angle,step)
		var pose=Transform3D(Basis(Vector3.RIGHT,next),pivot.position)
		query.transform=pivot.get_parent().global_transform*pose*Transform3D(Basis.IDENTITY,local_center)
		if not pivot.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
			pivot.set_meta("door_obstructed",true); return
		pivot.rotation.x=next; remaining-=step

static func advance_sliding(pivot: Node3D,opened: bool,delta: float):
	if not pivot.has_meta("slide_clearance") or pivot.get_meta("slide_clearance")==null:
		var bounds=AABB()
		for mesh in pivot.find_children("*","MeshInstance3D",true,false):
			if not mesh.mesh: continue
			var box=pivot.global_transform.affine_inverse()*mesh.global_transform*mesh.mesh.get_aabb()
			bounds=box if bounds.size==Vector3.ZERO else bounds.merge(box)
		var clearance=PhysicsShapeQueryParameters3D.new(); clearance.shape=BoxShape3D.new(); clearance.shape.size=bounds.size+Vector3(.025,0,.025); clearance.collision_mask=2
		var leading=PhysicsShapeQueryParameters3D.new(); leading.shape=BoxShape3D.new(); leading.collision_mask=2
		pivot.set_meta("slide_clearance",clearance); pivot.set_meta("slide_leading_clearance",leading)
	var progress=float(pivot.get_meta("opening",0.0)); var goal=1.0 if opened else 0.0
	pivot.set_meta("door_obstructed",false)
	var remaining=minf(absf(goal-progress),maxf(0,delta)*.7)
	if remaining<.00001: return
	var query: PhysicsShapeQueryParameters3D=pivot.get_meta("slide_clearance")
	var sweep: PhysicsShapeQueryParameters3D=pivot.get_meta("slide_leading_clearance")
	var offset: Vector3=pivot.get_meta("slide_offset")
	while remaining>.00001:
		var step=minf(remaining,.025); var next=move_toward(progress,goal,step)
		var position: Vector3=pivot.get_meta("closed_position")+offset*next
		# Only the leading edge enters new space along this straight X rail.
		# Testing the whole panel also catches actors already touching its face,
		# preventing both sliding away and reversing out of an obstruction.
		var travel=offset.x*(next-progress)
		var center: Vector3=pivot.get_meta("closed_position")+offset*progress+pivot.get_meta("slide_center")
		center.x+=signf(travel)*query.shape.size.x*.5+travel*.5
		sweep.shape.size=Vector3(maxf(absf(travel),.00001),query.shape.size.y,query.shape.size.z)
		sweep.transform=pivot.get_parent().global_transform*Transform3D(Basis.IDENTITY,center)
		if not pivot.get_world_3d().direct_space_state.intersect_shape(sweep,1).is_empty():
			pivot.set_meta("door_obstructed",true); return
		pivot.position=position; pivot.set_meta("opening",next); progress=next; remaining-=step
