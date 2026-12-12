extends RefCounted
const Library=preload("res://scripts/asset_library.gd")
const Layout=preload("res://scripts/campaign/neighborhood_layout.gd")
const CameraMount=preload("res://scripts/campaign/camera_mount.gd")
const FITTINGS="res://assets/library/device_fittings/"
static func fitted(parent: Node3D,path: String,label: String,at: Vector3,size: Vector3) -> Node3D:
	var node=load(path).instantiate() as Node3D; node.name=label; parent.add_child(node)
	if path.ends_with("panel_amp_controls.glb") or path.get_file().begins_with("minas_"): node.rotate_y(PI/2)
	var bounds=Library.new().bounds(node)
	var factor=size/bounds.size
	node.transform=Transform3D(Basis.IDENTITY.scaled(factor),at-Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)*factor)*node.transform
	node.set_meta("asset_source",path)
	if path.get_file().begins_with("panel_"):
		var material=StandardMaterial3D.new(); material.albedo_texture=load(path.trim_suffix(".glb")+".png"); material.roughness=.65
		material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		for mesh in node.find_children("*","MeshInstance3D",true,false): mesh.material_override=material
	return node
static func apply(map: Node3D):
	if map.get_meta("layout_revision","")!="huaiyin-v6" or map.has_meta("device_fittings_revision"): return
	elevator(map.get_node("ResidentialElevator"))
	for house in Layout.HOUSES:
		var home=map.get_node("Buildings/"+house); var gameplay=home.get_node("Gameplay")
		preload("res://scripts/campaign/huaiyin_camera_layout.gd").apply(home)
		var dock=gameplay.get_node("SpiderDock")
		gameplay.set_meta("previous_dock",dock.position)
		# Dry corner of the bathroom, clear of the door, toilet and ladder.
		dock.position=Vector3(3.05,.50,-13.05)-Vector3(3.70704746,-.07,-6.8261562)
		var old=gameplay.get_node("Dock"); old.free()
		fitted(gameplay,FITTINGS+"robot_dock.glb","Dock",dock.position-Vector3.UP*.025,Vector3(.78,.055,.72))
		var key=Layout.scoped(house,"spider_dock")
		for area in gameplay.find_children("*","Area3D",true,false):
			if area.get_meta("campaign_target","")==key:
				area.position=dock.position+Vector3.UP*.12
				area.set_meta("approach",dock.position+Vector3.BACK*.8)
		for marker in home.get_node("CameraMounts").get_children():
			var old_socket=gameplay.get_node_or_null("CameraSocket_"+str(marker.name))
			if old_socket: old_socket.free()
			var normal=(home.global_basis*marker.get_meta("surface_normal")).normalized()
			var base=CameraMount.build_base(gameplay,gameplay.to_local(marker.global_position),home.to_global(marker.get_meta("look_at")),normal)
			base.name="CameraSocket_"+str(marker.name)
	map.set_meta("device_fittings_revision",1)
static func elevator(lift: Node3D):
	if lift.has_meta("asset_fittings_revision"): return
	for i in 7:
		var landing=lift.get_node("Landing"+str(i))
		for node in landing.get_children():
			if str(node.name).begins_with("SteelJamb") or str(node.name).begins_with("SteelHead") or str(node.name) in ["CallPlate","CallButton"]: node.free()
		var native_frame=landing.get_node_or_null("ElevatorNewFrame") as Node3D
		if native_frame:
			# The 14 cm frame ends 15 mm outside the plaster, not 9.5 cm
			# into the hall. The native layer doors still clear its back.
			native_frame.position.z=.255
		else:
			var frame=fitted(landing,"res://assets/library/neighborhood/extracted/elevator_frame.tscn","AssetFrame",Vector3(0,0,.22),Vector3(2.2,2.50,.30))
			trim_frame(frame)
		fitted(landing,FITTINGS+"minas_Button.glb","CallPanel",Vector3(1.5,1.05,.35),Vector3(.18,.35,.08))
		fitted(landing,FITTINGS+"minas_B.glb","CallButton",Vector3(1.5,1.18,.402),Vector3(.07,.07,.025))
	var car=lift.get_node("Car")
	var native_car=car.get_node_or_null("ElevatorNewCabin")
	# The new cabin, handrails, mirror and console already form a complete
	# shell. Its envelope was hidden by the author, but its sill is visible.
	for node in car.get_children():
		if not native_car and node is MeshInstance3D: node.hide()
		if node.name=="Controls":
			for child in node.get_children():
				if child is GeometryInstance3D: child.free()
	if not native_car:
		var shell=fitted(car,"res://assets/library/neighborhood/extracted/elevator_cabin.tscn","AssetCabin",Vector3(0,0,-.22),Vector3(2.8,2.72,2.02))
		shell.set_meta("asset_source","AssetPack/elevator/elevator.fbx")
	var controls=car.get_node("Controls")
	# Keep the seven buttons seated at the native console and above the rail.
	controls.position.x=1.203
	controls.position.y=1.68
	var panel=fitted(controls,FITTINGS+"minas_Button.glb","ControlPanel",Vector3(0,-.45,0),Vector3(.27,.90,.06))
	panel.set_meta("campaign_target","lift_control")
	# Reuse the source's physical button mesh and UVs; labels describe the
	# actual seven stops while the existing interaction opens floor selection.
	for i in 7:
		var y=.336-i*.112
		fitted(controls,FITTINGS+"minas_B.glb","FloorButton"+str(7-i),Vector3(0,y-.037,.045),Vector3(.074,.074,.025))
		var number=Label3D.new(); number.name="FloorLabel"+str(7-i); number.text=str(7-i)
		number.font=load("res://assets/fonts/NotoSansCJKsc-Regular.otf"); number.font_size=32; number.pixel_size=.0013
		number.outline_size=0; number.modulate=Color("172020"); number.position=Vector3(0,y,.059)
		controls.add_child(number)
	lift.set_meta("asset_fittings_revision",1)
	car.get_node("CabinLight").light_energy=.75
static func trim_frame(frame: Node3D):
	# Vendor exterior is a shell. Retain only its textured jambs and head;
	# its closed back and floor would obstruct the existing cabin/sill.
	for node in frame.find_children("*","MeshInstance3D",true,false):
		var bounds=node.transform*node.mesh.get_aabb(); var result=ArrayMesh.new()
		for surface in node.mesh.get_surface_count():
			var arrays=node.mesh.surface_get_arrays(surface); var ids=arrays[Mesh.ARRAY_INDEX]; var kept=PackedInt32Array()
			for i in range(0,ids.size(),3):
				var floor_face=true; var back_face=true
				for j in 3:
					var at=node.transform*arrays[Mesh.ARRAY_VERTEX][ids[i+j]]
					floor_face=floor_face and at.y<bounds.position.y+.005
					back_face=back_face and at.z<bounds.position.z+.005
				if not floor_face and not back_face:
					for j in 3: kept.append(ids[i+j])
			arrays[Mesh.ARRAY_INDEX]=kept; result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			result.surface_set_material(surface,node.get_active_material(surface))
		node.mesh=result
