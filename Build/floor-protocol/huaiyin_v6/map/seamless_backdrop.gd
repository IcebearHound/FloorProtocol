extends RefCounted
## Visual continuation only: complete indexed mesh assemblies, no gameplay nodes.
const BUILDINGS: Array[String] = ["urban/flat_Lshape_large_alt","urban/flat_square_brick","urban/flat_square_concrete","urban/flat_Lshape","urban/flat_Lshape_vertical_stripes","downtown/Building_Large_2","downtown/Building_Medium_2_001","downtown/Building_Small_1"]
var b: SceneTree
var parent: Node3D
var rng := RandomNumberGenerator.new()
var templates: Dictionary = {}
var batches: Dictionary = {}
var material_cache: Dictionary = {}
var haze_materials: Array[ShaderMaterial] = []
var occupied: Array[Rect2] = []
var building_records: Array[Dictionary] = []
var roads: Array[Rect2] = []
var joins: Array[Vector3] = []
var protected: Rect2
var xs: Array[float] = []
var zs: Array[float] = []
var paving: ShaderMaterial
var ground_cuts: Array[Rect2] = []
var sidewalk_parts: Array[Rect2] = []
var street_tree_beds: Array[Rect2] = []

func _init(builder: SceneTree) -> void: b = builder

func haze(source: Material) -> Material:
	if material_cache.has(source): return material_cache[source]
	var original: Material = source.duplicate() if source else StandardMaterial3D.new()
	var veil := ShaderMaterial.new()
	veil.shader = load("res://huaiyin_v6/map/backdrop_haze.gdshader")
	veil.render_priority = 1
	if source is BaseMaterial3D and source.albedo_texture:
		veil.set_shader_parameter("alpha_texture",source.albedo_texture)
		veil.set_shader_parameter("cutout",source.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED)
		veil.set_shader_parameter("uv_scale",source.uv1_scale)
		veil.set_shader_parameter("uv_offset",source.uv1_offset)
	original.next_pass = veil
	haze_materials.append(veil)
	material_cache[source] = original
	return original

func template(key: String) -> Node3D:
	if not templates.has(key):
		var n := (b.prefabs[key] as PackedScene).instantiate() as Node3D
		b.root.add_child(n)
		templates[key] = n
	return templates[key]

func instance_mesh(mesh: MeshInstance3D, transform: Transform3D, key: String, override: Material = null) -> void:
	var identity := key+"/"+str(mesh.get_instance_id())+"/"+str(override)
	if not batches.has(identity):
		var copy := mesh.mesh.duplicate() as Mesh
		for s: int in copy.get_surface_count():
			copy.surface_set_material(s,haze(override if override else mesh.get_active_material(s)))
		batches[identity] = {"mesh":copy,"transforms":[],"source":key}
	batches[identity].transforms.append(transform)

func assembly(key: String, at: Vector3, angle: float = 0.0) -> void:
	var n := template(key)
	var pose := Transform3D(Basis(Vector3.UP,angle),at)
	for mesh: MeshInstance3D in n.find_children("*","MeshInstance3D",true,false):
		instance_mesh(mesh,pose*n.global_transform.affine_inverse()*mesh.global_transform,key)

func prop(name_: String, at: Vector3, angle: float) -> void:
	var mesh := b.sources.store.find_child(name_,true,false) as MeshInstance3D
	var box: AABB = mesh.global_transform*mesh.mesh.get_aabb()
	var offset := Vector3(box.get_center().x,box.position.y,box.get_center().z)
	instance_mesh(mesh,Transform3D(Basis(Vector3.UP,angle),at)*Transform3D(Basis.IDENTITY,-offset)*mesh.global_transform,"store/"+name_)

func strip(a: Vector3, z: Vector3) -> void:
	var n := template("downtown/Street_2Lane_noSidewalk")
	var length := a.distance_to(z)
	var count := maxi(1,ceili(length/6.0))
	var rotation := -atan2(z.z-a.z,z.x-a.x)
	for i: int in count:
		var pose := Transform3D(Basis(Vector3.UP,rotation)*Basis.from_scale(Vector3(length/count/6.0,1,1)),a.lerp(z,(i+0.5)/count))
		for mesh: MeshInstance3D in n.find_children("*","MeshInstance3D",true,false):
			instance_mesh(mesh,pose*mesh.transform,"downtown/Street_2Lane_noSidewalk")

func surface(rect: Rect2, material: Material, elevation: float, title: String) -> void:
	if rect.size.x<0.01 or rect.size.y<0.01: return
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	var identity := "surface/"+title
	if not batches.has(identity):
		plane.material = haze(material)
		batches[identity] = {"mesh":plane,"transforms":[],"source":title}
	batches[identity].transforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3(rect.size.x,1,rect.size.y)),Vector3(rect.get_center().x,elevation,rect.get_center().y)))

func draw_road(rect: Rect2, horizontal: bool) -> void:
	roads.append(rect)
	ground_cuts.append(rect.grow(2.43))
	var a := Vector3(rect.position.x if horizontal else rect.get_center().x,0,rect.get_center().y if horizontal else rect.position.y)
	var z := Vector3(rect.end.x if horizontal else rect.get_center().x,0,rect.get_center().y if horizontal else rect.end.y)
	var crossings: Array[float] = []
	var perpendicular: Array[float] = xs if horizontal else zs
	var start: float = a.x if horizontal else a.z
	var finish: float = z.x if horizontal else z.z
	for cross: float in perpendicular:
		if cross>start+3.01 and cross<finish-3.01: crossings.append(cross)
	var cursor := start
	for cross: float in crossings+[finish+3.0]:
		var p := a
		var q := a
		if horizontal:
			p.x = cursor
			q.x = cross-3.0
		else:
			p.z = cursor
			q.z = cross-3.0
		if p.distance_to(q)>0.01: strip(p,q)
		cursor = cross+3.0
	# Sidewalks break at cross streets, with filled square corners around each junction.
	var sidewalks: Array = [Rect2(rect.position-Vector2(0,2.43),Vector2(rect.size.x,2.43)),Rect2(Vector2(rect.position.x,rect.end.y),Vector2(rect.size.x,2.43))] if horizontal else [Rect2(rect.position-Vector2(2.43,0),Vector2(2.43,rect.size.y)),Rect2(Vector2(rect.end.x,rect.position.y),Vector2(2.43,rect.size.y))]
	for side: Rect2 in sidewalks:
		var parts: Array[Rect2] = [side]
		for cross: float in crossings:
			var cutter := Rect2(cross-3,-1200,6,2400) if horizontal else Rect2(-1200,cross-5.43,2400,10.86)
			var next: Array[Rect2] = []
			for r: Rect2 in parts: next.append_array(b.subtract_rect(r,cutter))
			parts = next
		sidewalk_parts.append_array(parts)

func courtyard(cell: Rect2, footprints: Array[Rect2], garden: bool, seed_: int) -> void:
	var site := cell.grow(0.57)
	ground_cuts.append(site)
	if garden:
		surface(site,b.landscape.materials.Lawn,-0.16,"PocketGardens")
		return
	var paving_rects: Array[Rect2] = []
	for f: Rect2 in footprints: paving_rects.append(f.grow(0.65).intersection(site))
	# A narrow shared garden walk replaces the old whole-block paved slab.
	var center := site.get_center()
	paving_rects.append(Rect2(site.position.x,center.y-1.2,site.size.x,2.4))
	paving_rects.append(Rect2(center.x-1.2,center.y,2.4,site.end.y-center.y))
	var lawn_parts: Array[Rect2] = [site]
	for paved: Rect2 in paving_rects:
		var rest: Array[Rect2] = []
		for r: Rect2 in lawn_parts:
			if r.intersects(paved): surface(r.intersection(paved),b.landscape.materials.ResidentialBrick,-0.02,"CourtyardWalks")
			rest.append_array(b.subtract_rect(r,paved))
		lawn_parts = rest
	for r: Rect2 in lawn_parts: surface(r,b.landscape.materials.Lawn,-0.02,"CourtyardGardens")
	# Do not consume the building-layout RNG: previous complete buildings retain
	# exactly the same sources, positions and rotations.
	var garden_rng := RandomNumberGenerator.new()
	garden_rng.seed = seed_
	var trees: Array[Vector2] = []
	for attempt: int in 24:
		var p := Vector2(garden_rng.randf_range(site.position.x+4,site.end.x-4),garden_rng.randf_range(site.position.y+4,site.end.y-4))
		var allowed := true
		for paved: Rect2 in paving_rects:
			if paved.grow(5.5).has_point(p): allowed = false
		for tree: Vector2 in trees:
			if tree.distance_to(p)<8: allowed = false
		if not allowed: continue
		prop("Tree_0"+str(trees.size()%3+1),Vector3(p.x,-0.02,p.y),garden_rng.randf()*TAU)
		trees.append(p)
		if trees.size()>=5: break

func finish_sidewalks() -> void:
	for part: Rect2 in sidewalk_parts:
		var pieces: Array[Rect2] = [part]
		for bed: Rect2 in street_tree_beds:
			if not part.intersects(bed): continue
			var rest: Array[Rect2] = []
			for r: Rect2 in pieces: rest.append_array(b.subtract_rect(r,bed))
			pieces = rest
		for r: Rect2 in pieces: surface(r,paving,0.15,"DowntownPaving")
	for bed: Rect2 in street_tree_beds:
		surface(bed,b.landscape.materials.Lawn,0.15,"StreetTreeBeds")

func make_axes(low: float, high: float, main: Array[float]) -> Array[float]:
	var result: Array[float] = main.duplicate()
	for side: int in [-1,1]:
		var cursor := low-14.0 if side<0 else high+14.0
		while absf(cursor)<1000:
			result.append(cursor)
			cursor += side*rng.randf_range(53,78)
	result.sort()
	return result

func clear(rect: Rect2) -> bool:
	if rect.intersects(protected): return false
	for other: Rect2 in occupied:
		if rect.grow(2.5).intersects(other): return false
	return true

func build(backdrop: Node3D) -> void:
	parent = b.node(backdrop,"ContinuousNeighborhood")
	parent.set_meta("visual_only",true)
	rng.seed = 615842
	protected = b.revision.outer_blocks.district_extent.grow(6.0)
	paving = b.landscape.sidewalk_material
	var original_roads: Array = b.world.get_meta("road_bounds")
	var main_x: Array[float] = []
	var main_z: Array[float] = []
	for road: Rect2 in original_roads:
		if road.size.x>road.size.y: main_z.append(road.get_center().y)
		else: main_x.append(road.get_center().x)
	xs = make_axes(protected.position.x,protected.end.x,main_x)
	zs = make_axes(protected.position.y,protected.end.y,main_z)
	for horizontal: bool in [true,false]:
		var axes: Array[float] = zs if horizontal else xs
		for value: float in axes:
			var line := Rect2(-1100,value-3,2200,6) if horizontal else Rect2(value-3,-1100,6,2200)
			var pieces: Array[Rect2] = [line]
			for original: Rect2 in original_roads:
				if (original.size.x>original.size.y)==horizontal and absf((original.get_center().y if horizontal else original.get_center().x)-value)<0.01:
					pieces = b.subtract_rect(line,original)
					joins.append(Vector3(original.position.x if horizontal else value,0,value if horizontal else original.position.y))
					joins.append(Vector3(original.end.x if horizontal else value,0,value if horizontal else original.end.y))
			for part: Rect2 in pieces: draw_road(part,horizontal)
	for x: float in xs:
		for z: float in zs:
			if protected.has_point(Vector2(x,z)): continue
			assembly("downtown/Street_Asphalt_6x6",Vector3(x,0,z))
	# Irregular street spacing and mixed complete buildings; never repeat furnished House.
	for xi: int in xs.size()-1:
		for zi: int in zs.size()-1:
			var cell := Rect2(xs[xi]+6,zs[zi]+6,xs[xi+1]-xs[xi]-12,zs[zi+1]-zs[zi]-12)
			if cell.intersects(protected) or cell.get_center().length()>930: continue
			var garden := rng.randf()<0.12
			var site_footprints: Array[Rect2] = []
			for corner: int in 4:
				var key: String = BUILDINGS[rng.randi_range(0,BUILDINGS.size()-1)]
				var angle := float(rng.randi_range(0,3))*PI/2
				var box: AABB = Transform3D(Basis(Vector3.UP,angle),Vector3.ZERO)*b.bounds_of(template(key))
				var size := Vector2(box.size.x,box.size.z)
				if size.x>cell.size.x or size.y>cell.size.y: continue
				var position := cell.position+Vector2(1,1)
				if corner%2==1: position.x = cell.end.x-size.x-1
				if corner>=2: position.y = cell.end.y-size.y-1
				var footprint := Rect2(position,size)
				if not garden and clear(footprint):
					var at := Vector3(position.x-box.position.x,0,position.y-box.position.z)
					assembly(key,at,angle)
					occupied.append(footprint)
					site_footprints.append(footprint)
					building_records.append({"source":key,"at":at,"rotation":angle,"bounds":footprint,"mesh_count":template(key).find_children("*","MeshInstance3D",true,false).size()})
			if garden:
				for tree: int in 7:
					prop("Tree_0"+str(tree%3+1),Vector3(rng.randf_range(cell.position.x+3,cell.end.x-3),-0.16,rng.randf_range(cell.position.y+3,cell.end.y-3)),rng.randf()*TAU)
			courtyard(cell,site_footprints,garden,xi*615842+zi*731)
	# Original trees and lamp meshes continue the rhythm of both main avenues.
	for road: Rect2 in roads:
		var horizontal := road.size.x>road.size.y
		var length := road.size.x if horizontal else road.size.y
		for i: int in int(length/24):
			var point := road.position+Vector2(12+i*24,-1.2) if horizontal else road.position+Vector2(-1.2,12+i*24)
			if protected.has_point(point) or point.length()>950: continue
			var junction := false
			for cross: float in (xs if horizontal else zs):
				if absf((point.x if horizontal else point.y)-cross)<8: junction = true
			if junction: continue
			if i%3!=0: street_tree_beds.append(Rect2(point-Vector2(0.8,0.8),Vector2(1.6,1.6)))
			prop("Post_light" if i%3==0 else "Tree_0"+str(i%3+1),Vector3(point.x,0.15,point.y),0 if horizontal else PI/2)
	finish_sidewalks()
	# Extend the same ground past the old rectangular board, without touching its openings.
	for x: int in range(-24,24):
		for z: int in range(-24,24):
			var cell := Rect2(x*50,z*50,50,50)
			var pieces: Array[Rect2] = b.subtract_rect(cell,Rect2(-210,-150,420,300))
			for cut: Rect2 in ground_cuts:
				if not cell.intersects(cut): continue
				var rest: Array[Rect2] = []
				for part: Rect2 in pieces: rest.append_array(b.subtract_rect(part,cut))
				pieces = rest
			for rect: Rect2 in pieces:
				surface(rect,b.landscape.materials.Lawn,-0.16,"GroundContinuation")
	for identity: String in batches:
		var data: Dictionary = batches[identity]
		var node := MultiMeshInstance3D.new()
		node.name = "Scenery_%03d"%parent.get_child_count()
		node.set_meta("asset_source",data.source)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if str(data.source) in BUILDINGS else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.multimesh = MultiMesh.new()
		node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		node.multimesh.mesh = data.mesh
		node.multimesh.instance_count = data.transforms.size()
		parent.add_child(node)
		for i: int in data.transforms.size(): node.multimesh.set_instance_transform(i,data.transforms[i])
	backdrop.set_meta("distance_materials",haze_materials)
	parent.set_meta("buildings",building_records)
	parent.set_meta("road_extensions",roads)
	parent.set_meta("road_joins",joins)
	parent.set_meta("protected_building_envelope",protected)
	b.audit["seamless_backdrop"] = {"complete_buildings":building_records.size(),"batch_count":batches.size(),"connected_road_ends":joins.size(),"visual_only":true}
	for n: Node3D in templates.values(): n.free()
