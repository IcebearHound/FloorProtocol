extends RefCounted
var b: SceneTree
const Clip = preload("res://huaiyin_v6/map/mesh_openings.gd")
const LOOSE = ["light","ticket_machine","trash_can","Chair","Vending_machine","metro_map","automatic_ticket_gate","automatic_ticket_gate_D","Poster_01","Poster_02","Poster_03","Poster_04","Poster_05","Poster_06","Poster_07","Poster_08"]

func _init(builder: SceneTree) -> void:
	b = builder

func furniture(m: MeshInstance3D, station: Node3D) -> bool:
	var title = str(m.name)
	if title not in LOOSE: return false
	var anchors = {"light":Vector3(15.3,5.95,2),"ticket_machine":Vector3(17.3,5.58691,65.5+b.subway_offsets[3]),"trash_can":Vector3(17.8,1.39689,14),"Chair":Vector3(17.9,1.39689,8),"Vending_machine":Vector3(17.7,1.39689,25),"metro_map":Vector3(18.55,2.5,18),"automatic_ticket_gate":Vector3(14.5,5.58691,64+b.subway_offsets[3])}
	var angle = PI/2
	var at: Vector3
	if title.begins_with("Poster_"):
		at = Vector3(18.55,2.5,-12+float(title.trim_prefix("Poster_").to_int())*3.5)
	elif title in ["automatic_ticket_gate","automatic_ticket_gate_D"]:
		# Keep the barrier and body as one authored assembly.
		var original = (b.sources.metro as Node3D).find_child("automatic_ticket_gate",true,false) as MeshInstance3D
		var bounds: AABB = original.global_transform*original.mesh.get_aabb()
		var center = Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)
		b.mesh_copy(m,station,Transform3D(Basis.IDENTITY,anchors.automatic_ticket_gate-Vector3(12,0,0)-center)*m.global_transform)
		return true
	else:
		at = anchors[title]
	if title=="light": angle = 0
	var p: Node3D = b.piece("metro",title,station,at-Vector3(12,0,0),angle)
	p.set_meta("station_furniture",true)
	return true

func kiosk_transform(m: MeshInstance3D) -> Transform3D:
	# Booth floor meets the sidewalk; original door faces toward the staircase landing.
	var source_pivot = Vector3(15.498,1.39689,-19.732)
	var target = Vector3(23.7-12,-0.15-b.METRO_BASE,66.0)
	return Transform3D(Basis(Vector3.UP,PI),target)*Transform3D(Basis.IDENTITY,-source_pivot)*m.global_transform

func extend_tracks() -> void:
	var extensions = b.node(b.underground,"DistantTrackTunnels") as Node3D
	var original = (b.sources.metro as Node3D).find_child("St",true,false) as MeshInstance3D
	var box: AABB = original.global_transform*original.mesh.get_aabb()
	var template = b.node(b.root,"TrackModule") as Node3D
	var module: MeshInstance3D = b.mesh_copy(original,template,original.global_transform)
	# Retain track bed, rails, outer wall and roof of the source section.
	Clip.cut(b,module,AABB(Vector3(10.249,-2,-100),Vector3(40,30,200)))
	# Remove authored end walls within the track envelope, leaving platform ends intact.
	for z: float in [box.position.z,box.end.z]:
		Clip.cut_tree(b,template,AABB(Vector3(5.85,0.03,z-0.12),Vector3(5.1,6.1,0.24)))
	var length = box.size.z-0.015
	var station_end: float = 58.63112+b.subway_offsets[3]
	for source_z: float in [box.position.z,station_end]:
		var cut = b.metro_root.global_transform*AABB(Vector3(5.85-12,0.03,source_z-0.2),Vector3(5.1,6.1,0.4))
		Clip.cut_tree(b,b.metro_root,cut)
	for direction: int in [-1,1]:
		var row = b.node(extensions,"West" if direction<0 else "East") as Node3D
		row.transform = b.metro_root.transform
		var start: float = box.position.z if direction<0 else station_end
		for i: int in 12:
			var dz: float = -length*(i+1) if direction<0 else station_end-box.position.z+length*i
			var m: MeshInstance3D = b.mesh_copy(module,row,Transform3D(Basis.IDENTITY,Vector3(-12,0,dz))*module.transform)
			if direction>0:
				Clip.cut(b,m,row.global_transform*AABB(Vector3(-10,5.30,box.position.z+dz-0.1),Vector3(20,20,length+0.2)))
			for surface: int in m.mesh.get_surface_count():
				var source = m.get_active_material(surface) as StandardMaterial3D
				var material = ShaderMaterial.new()
				material.shader = load("res://huaiyin_v6/map/tunnel_fade.gdshader")
				if source and source.albedo_texture: material.set_shader_parameter("source_texture",source.albedo_texture)
				material.set_shader_parameter("entry_world_x",(b.metro_root.transform*Vector3(0,0,start)).x)
				m.set_surface_override_material(surface,material)
			# Close the platform side of the cropped source module using its concrete material.
			var wall = MeshInstance3D.new()
			var slab = BoxMesh.new()
			slab.size = Vector3(0.18,5.3 if direction>0 else 6.7,length+0.02)
			wall.mesh = slab
			wall.position = Vector3(-1.08,2.65 if direction>0 else 3.25,box.get_center().z+dz)
			wall.material_override = m.get_active_material(0)
			row.add_child(wall)
			b.collision_for(wall)
			var roof_panel := MeshInstance3D.new()
			roof_panel.name = "TunnelCeiling_%02d"%i
			var roof_box := BoxMesh.new()
			roof_box.size = Vector3(5.5,0.2,length+0.02)
			roof_panel.mesh = roof_box
			roof_panel.position = Vector3(-3.7,5.30 if direction>0 else 6.20,box.get_center().z+dz)
			roof_panel.material_override = m.get_active_material(0)
			row.add_child(roof_panel)
			b.collision_for(roof_panel)
			var bed := MeshInstance3D.new()
			bed.name = "TunnelEdgeFloor_%02d"%i
			var bed_box := BoxMesh.new()
			bed_box.size = Vector3(0.78,0.2,length+0.02)
			bed.mesh = bed_box
			bed.position = Vector3(10.639-12,-0.111853,box.get_center().z+dz)
			bed.material_override = m.get_active_material(0)
			row.add_child(bed)
			b.collision_for(bed)
		var end = MeshInstance3D.new()
		end.name = "BlackTermination"
		var cap = BoxMesh.new()
		cap.size = Vector3(5.6,7,0.1)
		end.mesh = cap
		end.position = Vector3(-3.7,3.2,start+direction*length*12)
		var black = StandardMaterial3D.new()
		black.albedo_color = Color.BLACK
		black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		end.material_override = black
		row.add_child(end)
		row.set_meta("length_m",length*12)
		row.set_meta("fade_to_black_m",80.0)
	var roof = b.asset("downtown/Roof_4x4",extensions,b.metro_root.global_transform*Vector3(23.7-12,-0.15-b.METRO_BASE+4.709,66),Vector3(7.05/4,1,4.38/4),PI/2)
	roof.name = "EntranceKioskRoof"
	template.free()
