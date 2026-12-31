extends RefCounted
## The original hanging frame is part of outpatient.glb. Its two ink
## rectangles share a mesh. Re-index this instance only: keep the receiving
## desk, remove the old pharmacy insert even when looking along the wall.
const Street=preload("res://scripts/campaign/street_visibility.gd")
const INK="outpatient_Art_signs_lobby"
const RETURN="PharmacyReturn"

static func fit_return(lobby: Node3D):
	# interior.py counter(): the opaque left cheek joins the long return
	# at x=10.41. The survey has that wall and the 1.048 m counter, but
	# misses the cheek above it. A sight ray to the waiting-room print
	# could pass through the joinery. Stay inside the counter footprint.
	var body=lobby.get_node("Interior") as StaticBody3D
	if not body.has_node(RETURN):
		preload("res://scripts/campaign/clinic_deck.gd").slab(body,RETURN,Vector3(10.002,1.765,5.985),Vector3(.816,1.434,.058))

static func keep_receiving(ink: MeshInstance3D):
	var arrays=ink.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	var keep=PackedInt32Array()
	for i in indices:
		if absf(vertices[i].x-9.6915)>.002: keep.append(i)
	if keep.size()==indices.size(): return
	assert(indices.size()-keep.size()==6)
	arrays[Mesh.ARRAY_INDEX]=keep
	var copy=ArrayMesh.new()
	copy.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	ink.mesh=copy

static func trim(room: Node3D,key: String,mesh: Mesh,finish: Material,reach: float) -> MeshInstance3D:
	if room.has_node(key): return room.get_node(key) as MeshInstance3D
	var part=MeshInstance3D.new()
	part.name=key
	part.mesh=mesh
	part.material_override=finish
	part.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Street.detail(part,reach)
	room.add_child(part)
	return part

static func install(map: Node3D,lobby: Node3D,labs: Node3D,meshes: Dictionary={}) -> bool:
	if lobby.has_node("PublicGallery") and labs.has_node("SampleReturn"): return false
	# Older finished streets already have CalendarPocket and skip the
	# furnishing pass. Patch only this pair of rooms, never reseat staff.
	if meshes.is_empty():
		var stock=load("res://assets/neighborhood_life/rounds.glb").instantiate()
		for item in stock.find_children("*","MeshInstance3D",true,false):
			meshes[str(item.name).trim_prefix("LS_")]=item.mesh
		stock.free()
	var ink=lobby.get_node(INK) as MeshInstance3D
	var rx=lobby.get_node("Dispensary") as MeshInstance3D
	keep_receiving(ink)
	rx.mesh=meshes["Dispensary"]
	var route=trim(lobby,"PublicGallery",meshes["PublicGallery"],rx.material_override,16.)
	var bay=trim(labs,"SampleReturn",meshes["SampleReturn"],labs.get_node("Samples").material_override,11.)
	var refits=map.get_meta("thermal_refits",[])
	for part in [ink,rx,route,bay]:
		if not refits.has(part): refits.append(part)
	map.set_meta("thermal_refits",refits)
	return true
