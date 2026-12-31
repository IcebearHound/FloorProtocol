extends RefCounted
## The original hanging frame is part of outpatient.glb. Its two ink
## rectangles share a mesh. Re-index this instance only: keep the receiving
## desk, remove the old pharmacy insert even when looking along the wall.
const Street=preload("res://scripts/campaign/street_visibility.gd")
const Ground=preload("res://scripts/campaign/home_footprints.gd")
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

static func contacts(bench: Node3D):
	# Only the real stone can catch these three pools, never the hand
	# crossing the hatch. The liner has its own baked carton footprints.
	var marks=Ground.new()
	marks.footprint(Vector3(0,0,.181),Vector3(.685,.024,.379))
	marks.footprint(Vector3(-.809,0,.155),Vector3(.613,.024,.117))
	marks.footprint(Vector3(-.788,0,.304),Vector3(.344,.025,.216),Ground.Moving.PARCEL,-.056)
	project(bench,marks,"StoneContact",Transform3D(Basis(Vector3.UP,-PI*.5),Vector3(10.009,1.048,7.15)))

static func project(parent: Node3D,marks: Ground,key: String,pose: Transform3D):
	var batch=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_custom_data=true
	batch.mesh=BoxMesh.new()
	batch.instance_count=marks.poses.size()
	for i in batch.instance_count:
		batch.set_instance_transform(i,marks.poses[i])
		batch.set_instance_custom_data(i,Color(float(marks.shapes[i])/3.,0.,0.))
	var shade=ShaderMaterial.new()
	shade.shader=Ground.Moving.CONTACT
	shade.set_shader_parameter("fitted_base",true)
	shade.render_priority=preload("res://scripts/render_quality.gd").STREET_AIR_PRIORITY-2
	var receiver=MultiMeshInstance3D.new()
	receiver.name=key
	receiver.multimesh=batch
	receiver.transform=pose
	receiver.visibility_range_end=6.
	Ground.fit(parent,receiver,shade,1)

static func office_contacts(files: Node3D):
	var marks=Ground.new()
	# Shallow volumes on the substrate only. The two moving arms, forms
	# and the rolled shutter are above these planes, not receivers.
	for x in [-7.44,-6.44]:
		marks.round_base(Vector3(x,0,5.025),.229)
		marks.footprint(Vector3(x,0,5.478),Vector3(.594,.046,.374))
		marks.footprint(Vector3(x+.355,1.048,5.552),Vector3(.314,.021,.221),Ground.Moving.PARCEL,.533)
		marks.footprint(Vector3(x+.036,1.048,5.434),Vector3(.428,.017,.179))
		marks.footprint(Vector3(x,1.091,5.824),Vector3(.645,.019,.225))
	marks.round_base(Vector3(-7.104,1.091,5.818),.049,.02)
	marks.round_base(Vector3(-6.799,1.091,5.841),.046,.02)
	marks.footprint(Vector3(-6.579,1.116,5.817),Vector3(.253,.017,.157))
	marks.footprint(Vector3(-6.066,1.091,5.842),Vector3(.209,.021,.12))
	marks.round_base(Vector3(-7,0,3.76),.187)
	marks.footprint(Vector3(-7,0,2.544),Vector3(2.84,.082,1.31))
	# Existing TriageBench tray, files, stamp and clipboard on the credenza.
	marks.footprint(Vector3(-7.722,1.048,2.234),Vector3(.746,.023,.435))
	marks.footprint(Vector3(-6.228,1.048,2.25),Vector3(.614,.023,.399))
	marks.round_base(Vector3(-6.52,1.048,2.818),.056,.019)
	marks.footprint(Vector3(-6.223,1.048,2.786),Vector3(.311,.019,.437),Ground.Moving.PARCEL,.23)
	# Rotate the local receiving plane to match each plaster return.
	var back=Basis(Vector3.RIGHT,PI*.5)
	var side=Basis(Vector3.BACK,PI*.5)
	for row in [
		[back,Vector3(-6.963,1.614,2.02),Vector3(2.38,.04,.681)],
		[back,Vector3(-7.303,2.184,2.02),Vector3(1.15,.033,.484)],
		[back,Vector3(-6.106,2.184,2.02),Vector3(1.15,.033,.484)],
		[side,Vector3(-8.25,1.49,4.275),Vector3(.74,.034,1.16)],
		[side,Vector3(-5.4,1.584,4.666),Vector3(.564,.034,.768)]
	]:
		marks.poses.append(Transform3D(row[0].scaled_local(row[2]),row[1]))
		marks.shapes.append(Ground.Moving.PARCEL)
	project(files,marks,"OfficeContact",Transform3D.IDENTITY)

static func install(map: Node3D,lobby: Node3D,labs: Node3D,meshes: Dictionary={}) -> bool:
	if lobby.has_node("RxIssue") and lobby.has_node("IntakeFiles"): return false
	# Older finished streets already have CalendarPocket and skip the
	# furnishing pass. Patch only this pair of rooms, never reseat staff.
	if meshes.is_empty():
		var stock=load("res://assets/neighborhood_life/rounds.glb").instantiate()
		for item in stock.find_children("*","MeshInstance3D",true,false):
			meshes[str(item.name).trim_prefix("LS_")]=item.mesh
		stock.free()
	var refits=map.get_meta("thermal_refits",[])
	if not lobby.has_node("IntakeFiles"):
		var desk=lobby.get_node("Reception") as MeshInstance3D
		desk.mesh=meshes["Reception"]
		var files=trim(lobby,"IntakeFiles",meshes["IntakeFiles"],desk.material_override,9.)
		office_contacts(files)
		refits.append(files)
		map.set_meta("thermal_refits",refits)
	if lobby.has_node("RxIssue"): return true
	var ink=lobby.get_node(INK) as MeshInstance3D
	var rx=lobby.get_node("Dispensary") as MeshInstance3D
	keep_receiving(ink)
	var shell=lobby.get_node("outpatient_Body")
	# The former insert (156 triangles) was inseparable from this batch
	# in old prepared neighbourhoods. Use the updated shared resource,
	# not a private copy of the hall or another cover over the old tray.
	if shell.mesh.surface_get_array_index_len(0)==45528:
		var current=load("res://assets/clinic_2013/outpatient.glb").instantiate()
		shell.mesh=current.find_child("LS_Body",true,false).mesh
		current.free()
	rx.mesh=meshes["Dispensary"]
	var route=trim(lobby,"PublicGallery",meshes["PublicGallery"],rx.material_override,16.)
	route.mesh=meshes["PublicGallery"]
	var bay=trim(labs,"SampleReturn",meshes["SampleReturn"],labs.get_node("Samples").material_override,11.)
	# Reuse the same shader and grain without modifying any other counter.
	var print_run=rx.material_override.duplicate()
	print_run.set_shader_parameter("desk_art",preload("res://assets/neighborhood_life/pharmacy_parcels.png"))
	print_run.set_shader_parameter("keybed",preload("res://assets/fieldwork/clinic_badges.png"))
	var bench=trim(lobby,"RxBench",meshes["RxBench"],print_run,11.)
	contacts(bench)
	var issue=trim(lobby,"RxIssue",meshes["RxIssue"],print_run,11.)
	issue.set_meta("gameplay_dynamic",true)
	issue.visible=not lobby.get_node("ClosedRx").visible
	for part in [ink,shell,rx,route,bay,bench,issue]:
		if not refits.has(part): refits.append(part)
	map.set_meta("thermal_refits",refits)
	return true
