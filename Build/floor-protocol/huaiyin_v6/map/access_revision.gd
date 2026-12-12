extends RefCounted
const Clip = preload("res://huaiyin_v6/map/mesh_openings.gd")
var b: SceneTree
var overrides: Dictionary
var holes: Array[Rect2] = []
var accesses: Array[Dictionary] = []
var compound = Rect2(-55.2,-47.6,90.4,99.0)
var house_hatch = Vector3.ZERO
var floorboard_template: MeshInstance3D
var outer_blocks: RefCounted

func _init(builder: SceneTree) -> void:
	b = builder
	overrides = JSON.parse_string(FileAccess.get_file_as_string("res://huaiyin_v6/map/editor_adjustments_20260922.json"))

func preserve(n: Node3D, path: String) -> void:
	if not overrides.transforms.has(path): return
	var v: Array = overrides.transforms[path]
	n.transform = Transform3D(Basis(Vector3(v[0],v[1],v[2]),Vector3(v[3],v[4],v[5]),Vector3(v[6],v[7],v[8])),Vector3(v[9],v[10],v[11]))

func preserve_lights() -> void:
	# Auto-generated node IDs change when paving is rebuilt; match these spatially.
	for path: String in overrides.transforms:
		if not path.begins_with("StreetLights/"): continue
		var v: Array = overrides.transforms[path]
		var at = Vector3(v[9],v[10],v[11])
		var nearest: OmniLight3D
		var distance = 8.0
		for lamp: OmniLight3D in b.world.get_node("StreetLights").find_children("*","OmniLight3D",true,false):
			if lamp.position.distance_to(at)<distance:
				distance = lamp.position.distance_to(at)
				nearest = lamp
		if nearest: nearest.position = at

func clear_street_decoration(item: Node3D, radius: float) -> void:
	var blocked = b.on_road(item.position,radius)
	for building: Node3D in b.poi.get_children():
		var box: AABB = building.global_transform*b.bounds_of(building)
		if Rect2(Vector2(box.position.x,box.position.z),Vector2(box.size.x,box.size.z)).grow(radius).has_point(Vector2(item.position.x,item.position.z)):
			blocked = true
	if not blocked: return
	var origin = item.position
	for distance: int in range(3,82,2):
		for step: int in 16:
			var angle = step*TAU/16
			var p = origin+Vector3(cos(angle),0,sin(angle))*distance
			if b.on_road(p,radius+2.6): continue
			if b.metro_hole.grow(radius+2).has_point(Vector2(p.x,p.z)): continue
			var clear = true
			for building: Node3D in b.poi.get_children():
				var box: AABB = building.global_transform*b.bounds_of(building)
				if Rect2(Vector2(box.position.x,box.position.z),Vector2(box.size.x,box.size.z)).grow(radius+1).has_point(Vector2(p.x,p.z)):
					clear = false
					break
			for gate: Node3D in b.world.get_node("CompoundGates").get_children():
				if gate.position.distance_to(p)<8: clear = false
			for other: Node3D in item.get_parent().get_children():
				if other!=item and other.position.distance_to(p)<radius+2: clear = false
			if clear:
				item.position = p
				item.set_meta("moved_for_compact_street",true)
				return
	push_error("No clear planting position for "+str(item.name))

func house_prefab(house: Node3D, source_offset: Vector3) -> void:
	# Leave 25 cm additional room at the east wall for the raised floorboard.
	house_hatch = Vector3(3.0,0.43,-10.6)-source_offset
	# Extract the actual floor patch before opening the shaft; retain its original UVs.
	var floor = house.find_child("Floor_01",true,false) as MeshInstance3D
	floorboard_template = b.mesh_copy(floor,b.root,floor.global_transform,false)
	Clip.cut(b,floorboard_template,AABB(house_hatch-Vector3(0.548,0.1,0.548),Vector3(1.096,0.11,1.096)),true,false)
	house_hatch.y = (floorboard_template.global_transform*floorboard_template.mesh.get_aabb()).end.y
	Clip.cut_tree(b,house,AABB(house_hatch-Vector3(0.55,1.3,0.55),Vector3(1.1,1.38,1.1)))
	var door = b.node(house,"BathroomDoor") as Node3D
	door.position = Vector3(2.53,0.468,-9.135)-Vector3(source_offset.x,0,source_offset.z)
	door.rotation.y = -PI/2
	door.set_meta("open_angle",-PI/2)
	door.set_meta("closed_angle",0.0)
	var original = (b.sources.house as Node3D).find_child("Door_001",true,false) as MeshInstance3D
	var box: AABB = original.global_transform*original.mesh.get_aabb()
	b.mesh_copy(original,door,Transform3D(Basis.IDENTITY,-Vector3(box.position.x,box.position.y,box.get_center().z))*original.global_transform)
	for location: Vector3 in [Vector3(2.9,2.95,-11),Vector3(7.7,6.05,-7)]:
		var light = OmniLight3D.new()
		light.name = "BathroomCeilingLight"
		light.position = location-source_offset
		light.light_color = Color("fff1dc")
		light.light_energy = 0.25
		light.omni_range = 4.5
		light.shadow_enabled = true
		house.add_child(light)
	house.set_meta("bathroom_hatch",house_hatch)

func configure() -> void:
	# Preserve intentional editor positions before deriving all dependent surfaces.
	for n: Node3D in b.poi.get_children(): preserve(n,"Buildings/"+str(n.name))
	b.poi.get_node("A01").position.x += 7.0
	b.poi.get_node("A04").position.z = 25.7
	b.poi.get_node("A04").position.x = 12.0
	b.poi.get_node("A09").position = Vector3(-15,0,47.5)
	# Keep the complete pizza frontage clear of the closer south road.
	b.poi.get_node("B06").position.z += 4.0
	b.poi.get_node("B06").position.x += 1.5
	b.poi.get_node("T10").position.z += 4.0
	b.poi.get_node("T10").position.x = 54.7
	# Keep complete outer lots clear of the relocated street extensions.
	b.poi.get_node("B02").position.z -= 9.0
	b.poi.get_node("B03").position.x = -91.2
	b.poi.get_node("B04").position.x = -37.0
	b.poi.get_node("B05").position.x = 7.0
	b.poi.get_node("B07").position.x += 4.0
	b.poi.get_node("B08").position.x = 109.0
	b.poi.get_node("B08").position.z += 14.0
	b.poi.get_node("B09").position.z += 10.0
	b.poi.get_node("T03").position.z = -135.0
	b.poi.get_node("T15").position.z += 5.0
	b.poi.get_node("T15").position.x = 174.0
	outer_blocks = load("res://huaiyin_v6/map/outer_blocks.gd").new(b)
	outer_blocks.configure()
	for id: String in ["H","N","P"]:
		for spec: Dictionary in b.source_map.underground.nodes:
			if spec.source_id==id:
				var at: Vector3 = b.point(spec.x,spec.y,-0.16 if id=="H" else 0.15)
				if id=="H": at = outer_blocks.west_access
				if id=="N": at = outer_blocks.north_access
				accesses.append({"id":id,"at":at})
	b.poi.get_node("B11").position = outer_blocks.north_access
	for id: String in ["A02","A03"]:
		var h = b.poi.get_node(id) as Node3D
		accesses.append({"id":id+"_Bathroom","at":h.global_transform*house_hatch})
	for entry: Dictionary in accesses:
		holes.append(Rect2(Vector2(entry.at.x-0.55,entry.at.z-0.55),Vector2(1.1,1.1)))
	holes.append(b.metro_hole)
	for report: Dictionary in b.audit.buildings:
		var n = b.poi.get_node_or_null(report.id)
		if n: report.position = [n.position.x,n.position.y,n.position.z]
	b.world.set_meta("compound_bounds",compound)
	b.world.set_meta("surface_openings",holes)
	b.world.set_meta("compound_previous_area_m2",110.7*97.2)
	b.world.set_meta("compound_last_revision_area_m2",96.0*100.3)
	b.world.set_meta("sidewalk_width_m",2.43)

func fragments(rect: Rect2) -> Array[Rect2]:
	var result: Array[Rect2] = [rect]
	for hole: Rect2 in holes:
		var next: Array[Rect2] = []
		for r: Rect2 in result: next.append_array(b.subtract_rect(r,hole))
		result = next
	return result

func ribbon(parent: Node3D, points: Array, width: float, elevation: float = 0.15) -> void:
	var left: Array[Vector3] = []
	var right: Array[Vector3] = []
	for i: int in points.size():
		var before: Vector3 = (points[i]-points[maxi(0,i-1)]).normalized() if i>0 else (points[1]-points[0]).normalized()
		var after: Vector3 = (points[mini(i+1,points.size()-1)]-points[i]).normalized() if i<points.size()-1 else before
		var side: Vector3 = (before.cross(Vector3.UP)+after.cross(Vector3.UP)).normalized()
		var offset = side*(width*0.5/maxf(0.4,side.dot(after.cross(Vector3.UP))))
		left.append(points[i]+offset+Vector3(0,elevation,0))
		right.append(points[i]-offset+Vector3(0,elevation,0))
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in points.size()-1:
		quad(st,left[i],right[i],right[i+1],left[i+1])
		quad(st,left[i+1],left[i+1]-Vector3(0,0.31,0),left[i]-Vector3(0,0.31,0),left[i])
		quad(st,right[i],right[i]-Vector3(0,0.31,0),right[i+1]-Vector3(0,0.31,0),right[i+1])
	var mesh = MeshInstance3D.new()
	mesh.name = "ContinuousPaving"
	mesh.mesh = st.commit()
	mesh.material_override = b.landscape.sidewalk_material
	mesh.set_meta("continuous_miter_joints",true)
	parent.add_child(mesh)
	b.collision_for(mesh)
	for hole: Rect2 in holes:
		Clip.cut(b,mesh,AABB(Vector3(hole.position.x,-0.6,hole.position.y),Vector3(hole.size.x,1.3,hole.size.y)))

func quad(st: SurfaceTool,a: Vector3,c: Vector3,d: Vector3,e: Vector3) -> void:
	var normal = (d-a).cross(c-a).normalized()
	for v: Vector3 in [a,c,d,a,d,e]:
		st.set_normal(normal)
		st.set_uv(Vector2(v.x,v.z)/3.0)
		st.add_vertex(v)

func perimeter(parent: Node3D) -> void:
	var ring = b.node(parent,"PerimeterSidewalk") as Node3D
	var outer = compound.grow(2.43)
	for r: Rect2 in b.subtract_rect(outer,compound):
		var center = r.get_center()
		ribbon(ring,[Vector3(r.position.x,0,center.y),Vector3(r.end.x,0,center.y)],r.size.y)
	var plaza: Rect2 = outer_blocks.plaza
	ribbon(b.node(parent,"MetroEntrancePlaza"),[Vector3(plaza.position.x,0,plaza.get_center().y),Vector3(plaza.end.x,0,plaza.get_center().y)],plaza.size.y,-0.15)
	outer_blocks.add_frontages(parent)
	var north: Vector3 = accesses[1].at
	ribbon(b.node(parent,"NorthManholeApron"),[Vector3(north.x,0,north.z-0.6),Vector3(north.x,0,compound.position.y-9.6)],2.4)
	var walls = b.node(parent,"Compound") as Node3D
	var gates = {"N":Vector2(b.point(713,452).x,compound.position.y),"W":Vector2(compound.position.x,0),"E":Vector2(compound.end.x,0),"S":Vector2(0,compound.end.y)}
	var corners = [compound.position,Vector2(compound.end.x,compound.position.y),compound.end,Vector2(compound.position.x,compound.end.y)]
	var ids = ["N","E","S","W"]
	for i: int in 4:
		var a: Vector2 = corners[i]
		var z: Vector2 = corners[(i+1)%4]
		var c: Vector2 = gates[ids[i]]
		var tangent = (z-a).normalized()
		var group = b.node(walls,"WALL_"+str(i+1)) as Node3D
		for ends: Array in [[a,c-tangent*5.94],[c+tangent*5.94,z]]:
			var start = Vector3(ends[0].x,0,ends[0].y)
			var finish = Vector3(ends[1].x,0,ends[1].y)
			var count = ceili(start.distance_to(finish)/2.695675)
			for j: int in count:
				var f: Node3D = b.place("fence",group,"Fence",start.lerp(finish,(j+0.5)/count),-atan2((finish-start).z,(finish-start).x))
				f.scale.x = start.distance_to(finish)/count/2.695675
	var gate_root = b.node(b.world,"CompoundGates") as Node3D
	for id: String in gates:
		var g = b.node(gate_root,"G-"+id) as Node3D
		g.position = Vector3(gates[id].x,0,gates[id].y)
		g.rotation.y = PI/2 if id in ["W","E"] else 0.0
		b.place("gate_left",g,"LeftRetractableGate",Vector3(-4.04,0,0))
		b.place("gate_right",g,"RightRetractableGate",Vector3(4.04,0,0))
		if id=="S": preserve(g.get_node("LeftRetractableGate"),"CompoundGates/G-S/LeftRetractableGate")
		g.set_meta("clear_opening_m",4.28)

func house_branches() -> void:
	var z: float = accesses[3].at.z
	# Open only the joining side walls, keeping the original floor and vaulted ceiling.
	Clip.cut_tree(b,b.underground,AABB(Vector3(-4,b.BELOW+0.02,z-1.5),Vector3(8,3.8,3)))
	var row = b.node(b.underground,"HouseBathroomBranches") as Node3D
	for index: int in [3,4]:
		var target: Vector3 = accesses[index].at
		var a = Vector3(0,b.BELOW,z)
		var end = Vector3(target.x+signf(target.x)*3.0,b.BELOW,z)
		var count = ceili(absf(end.x)/6.77)
		for i: int in count:
			var at = a.lerp(end,(i+0.5)/count)
			for side: int in [-1,1]: b.piece("sewer","Serwers_009",row,at+Vector3(0,0,-side*1.65),PI/2+(PI if side==1 else 0))
		var cap = MeshInstance3D.new()
		cap.name = "ServiceEndWall_"+str(index)
		var shape = BoxMesh.new()
		shape.size = Vector3(0.14,6.27,6.6)
		cap.mesh = shape
		cap.material_override = (b.sources.sewer as Node3D).find_child("Serwers_009",true,false).get_active_material(0)
		cap.position = end+Vector3(signf(end.x)*(3.385-absf(end.x)/count/2-0.05),3.135,0)
		row.add_child(cap)
		b.collision_for(cap)
	Clip.cut_tree(b,row,AABB(Vector3(-2.8,b.BELOW+0.02,z-4),Vector3(5.6,3.8,8)))

func build_ladder(parent: Node3D, at: Vector3, facing: Vector3) -> void:
	var assembly = b.node(parent,"AlignedLadder") as Node3D
	# Source ladder faces +X and is 0.90 m wide along Z. Exclude its bent foot.
	assembly.position = Vector3(at.x,b.BELOW+0.03,at.z)
	assembly.rotation.y = -atan2(facing.z,facing.x)
	var original = (b.sources.sewer as Node3D).find_child("Cylinder",true,false) as MeshInstance3D
	var template: MeshInstance3D = b.mesh_copy(original,b.root,original.global_transform,false)
	var period = 3.899846
	Clip.cut(b,template,AABB(Vector3(-4,1.4,32),Vector3(2,period,2)),true,false)
	var box: AABB = template.global_transform*template.mesh.get_aabb()
	var depth_shift = -0.505-box.position.x
	var height = at.y-b.BELOW-0.09
	for index: int in ceili(height/period):
		var part: MeshInstance3D = b.mesh_copy(template,assembly,Transform3D(Basis.IDENTITY,Vector3(depth_shift,index*period-box.position.y,-box.get_center().z))*template.global_transform,false)
		part.name = "OriginalStraightSegment_%d"%index
		# Clip the last segment at the floor underside. Width, rung spacing and UVs stay native.
		Clip.cut(b,part,AABB(Vector3(at.x-2,at.y-0.06,at.z-2),Vector3(4,10,4)),false,false)
	assembly.set_meta("source_node","sewer/Cylinder")
	assembly.set_meta("facing",facing)
	assembly.set_meta("native_rung_period",period)
	template.free()

func build_cover(parent: Node3D, entry: Dictionary) -> Node3D:
	var at: Vector3 = entry.at
	var hinge = b.node(parent,"CoverHinge") as Node3D
	var indoors = str(entry.id).ends_with("Bathroom")
	# Stop just short of vertical so the wooden panel stays on the room side of the wall.
	var angle = deg_to_rad(-88 if indoors else 105)
	if indoors:
		hinge.position = at+Vector3(0.55,0,0)
		var house = b.poi.get_node(str(entry.id).trim_suffix("_Bathroom")) as Node3D
		var panel: MeshInstance3D = b.mesh_copy(floorboard_template,hinge,hinge.global_transform.affine_inverse()*house.global_transform*floorboard_template.global_transform,false)
		panel.name = "OriginalFloorboardSurface"
		var thickness = MeshInstance3D.new()
		thickness.name = "WoodenPanelThickness"
		var box = BoxMesh.new()
		box.size = Vector3(1.096,0.055,1.096)
		thickness.mesh = box
		thickness.material_override = panel.get_active_material(0)
		thickness.position = Vector3(-0.55,-0.029,0)
		hinge.add_child(thickness)
		b.collision_for(thickness)
	else:
		hinge.position = at+Vector3(-0.82,0.015,0)
		var cover: Node3D = b.place("downtown/Prop_ManholeCover",hinge,"OriginalManhole",Vector3(0.82,0,0))
		cover.scene_file_path = ""
		cover.scale = Vector3(2.0,1,2.0)
	hinge.set_meta("cover_type","floorboard" if indoors else "manhole")
	hinge.set_meta("open_angle",angle)
	var player = AnimationPlayer.new()
	player.name = "CoverAnimation"
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	hinge.add_child(player)
	var library = AnimationLibrary.new()
	for title: String in ["open","close"]:
		var animation = Animation.new()
		animation.length = 0.7
		var track = animation.add_track(Animation.TYPE_VALUE)
		animation.track_set_path(track,NodePath(".:rotation"))
		animation.track_set_interpolation_type(track,Animation.INTERPOLATION_LINEAR)
		animation.track_insert_key(track,0.0,Vector3.ZERO if title=="open" else Vector3(0,0,angle))
		animation.track_insert_key(track,0.7,Vector3(0,0,angle) if title=="open" else Vector3.ZERO)
		library.add_animation(title,animation)
	player.add_animation_library("",library)
	return hinge

func build_access() -> void:
	house_branches()
	var shafts = b.node(b.world,"AccessShafts") as Node3D
	for entry: Dictionary in accesses:
		var at: Vector3 = entry.at
		var group = b.node(shafts,entry.id) as Node3D
		var cut = AABB(Vector3(at.x-0.55,b.BELOW+2.5,at.z-0.55),Vector3(1.1,at.y-b.BELOW-2.4,1.1))
		Clip.cut_tree(b,b.underground,cut)
		var exit_direction = Vector3.FORWARD
		if entry.id=="N": exit_direction = Vector3.BACK
		elif entry.id=="H": exit_direction = Vector3.RIGHT
		elif str(entry.id).ends_with("Bathroom"): exit_direction = Vector3(-signf(at.x),0,0)
		build_ladder(group,at,exit_direction)
		# Four lined shaft walls continue upward from the sewer vault.
		var mat: Material = (b.sources.sewer as Node3D).find_child("Serwers_009",true,false).get_active_material(0)
		for side: int in 4:
			var wall = MeshInstance3D.new()
			wall.name = "ShaftLining_"+str(side)
			var box = BoxMesh.new()
			var top: float = at.y-0.065
			var h: float = top-b.BELOW-4.6
			box.size = Vector3(0.12,h,1.22) if side<2 else Vector3(1.1,h,0.12)
			wall.mesh = box
			wall.material_override = mat
			wall.position = Vector3(at.x,(top+b.BELOW+4.6)/2,at.z)+([Vector3(-0.61,0,0),Vector3(0.61,0,0),Vector3(0,0,-0.61),Vector3(0,0,0.61)][side] as Vector3)
			group.add_child(wall)
			b.collision_for(wall)
		var hinge = build_cover(group,entry)
		var marker: Node3D = b.world.get_node("Entrances").get_node_or_null(entry.id)
		if not marker:
			marker = Marker3D.new()
			marker.name = entry.id
			b.world.get_node("Entrances").add_child(marker)
		marker.position = Vector3(at.x,b.BELOW+1.8,at.z)
		var landing_z = 1.05 if entry.id in ["N","A02_Bathroom","A03_Bathroom"] else -1.05
		marker.set_meta("surface_position",at+Vector3(0,0.08,landing_z))
		var tunnel_landing = Vector3(at.x,b.BELOW+0.08,at.z+landing_z)
		if str(entry.id).ends_with("Bathroom"): tunnel_landing = Vector3(at.x-signf(at.x)*1.05,b.BELOW+0.08,at.z)
		if entry.id=="H": tunnel_landing = Vector3(at.x+1.05,b.BELOW+0.08,at.z)
		marker.set_meta("tunnel_position",tunnel_landing)
		marker.set_meta("shaft_center",at)
		marker.set_meta("cover_path",b.world.get_path_to(hinge))
		marker.set_meta("access_type","ladder")
		marker.set_meta("cover_type","floorboard" if str(entry.id).ends_with("Bathroom") else "manhole")
		marker.set_meta("ladder_facing",exit_direction)
		marker.set_meta("climb_top",at+exit_direction*0.08+Vector3(0,0.08,0))
		marker.set_meta("climb_bottom",Vector3(at.x,b.BELOW+0.08,at.z)+exit_direction*0.08)
		var lamp = OmniLight3D.new()
		lamp.position = Vector3(at.x,b.BELOW+3,at.z)
		lamp.light_energy = 0.6
		lamp.omni_range = 9
		group.add_child(lamp)
	# The original map POIs now point to the functional covers.
	for pair: Array in [["A10","P"],["B11","N"]]:
		var n = b.poi.get_node(pair[0]) as Node3D
		for child: Node in n.get_children(): child.free()
		n.scene_file_path = ""
		n.set_meta("functional_cover_path",NodePath("AccessShafts/"+pair[1]))
	floorboard_template.free()
	b.world.set_meta("bathroom_branch_z",accesses[3].at.z)
