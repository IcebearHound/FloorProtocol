extends RefCounted
## Keep the storefront, public service and parked props in one surveyed layout.
const NAVIGATION="res://assets/huaiyin-v6-navigation-parcel.res"
const TRUCK_CENTERS=[Vector3(-30.3,-.158,68.0),Vector3(-30.3,-.158,74.5)]
static func relative(map: Node3D,node: Node3D) -> Transform3D:
	var result=node.transform; var parent=node.get_parent()
	while parent!=map:
		if parent is Node3D: result=parent.transform*result
		parent=parent.get_parent()
	return result
static func place(map: Node3D,node: MeshInstance3D,foot: Vector3):
	var current=relative(map,node)*node.get_aabb()
	var shift=foot-Vector3(current.get_center().x,current.position.y,current.get_center().z)
	node.position+=relative(map,node.get_parent()).basis.inverse()*shift
static func regroup(node: Node,parent: Node):
	# Detached map assembly also runs before entering the SceneTree. Clear
	# serialized owners during the gap, then restore still-valid ancestors.
	var owners={}
	for child in [node]+node.find_children("*","",true,false):
		if child.owner: owners[child]=child.owner; child.owner=null
	node.get_parent().remove_child(node); parent.add_child(node)
	for child in owners:
		if owners[child].is_ancestor_of(child): child.owner=owners[child]
static func rack(map: Node3D,station: Node3D):
	var storage=Node3D.new(); storage.name="SortingRack"; station.add_child(storage)
	storage.transform=relative(map,station).affine_inverse()*Transform3D(Basis.IDENTITY,Vector3(-36.5,-.16,71.9))
	var posts=[]; var shelves=[]
	for x in [-1.2,1.2]:
		for z in [-.32,.32]: posts.append([Vector3(x,.875,z),Vector3(.055,1.75,.055)])
	for top in [.20,.80,1.40]: shelves.append([Vector3(0,top-.025,0),Vector3(2.4,.05,.65)])
	for data in [["Frame",posts,Color("596d69")],["Shelves",shelves,Color("96724b")]]:
		var mat=StandardMaterial3D.new(); mat.albedo_color=data[2]; mat.roughness=.88
		var cube=BoxMesh.new(); cube.size=Vector3.ONE; cube.material=mat
		var batch=MultiMesh.new(); batch.transform_format=MultiMesh.TRANSFORM_3D; batch.mesh=cube; batch.instance_count=data[1].size()
		var visual=MultiMeshInstance3D.new(); visual.name=data[0]; visual.multimesh=batch; storage.add_child(visual)
		var body=StaticBody3D.new(); body.name=data[0]+"Collision"; storage.add_child(body)
		for i in data[1].size():
			var row=data[1][i]; batch.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(row[1]),row[0]))
			var shape=BoxShape3D.new(); shape.size=row[1]
			var collision=CollisionShape3D.new(); collision.shape=shape; collision.position=row[0]; body.add_child(collision)
static func apply(map: Node3D):
	if map.get_meta("layout_revision","")!="huaiyin-v6" or map.has_meta("parcel_layout_revision"): return
	preload("res://scripts/campaign/huaiyin_parcel_scale.gd").apply(map)
	var station=map.get_node("Buildings/B07"); var service=map.get_node("Buildings/ParcelStation")
	var entrance=Node3D.new(); entrance.name="PostalEntrance"; station.add_child(entrance)
	var moved=[]
	for node in map.get_node("District").get_children():
		var second_jamb=node is MeshInstance3D and node.position.distance_to(Vector3(-37.35,1.35,72.9))<.01
		var sign=node is Label3D and node.text=="槐荫驿站 · 收发入口"
		if not str(node.name).begins_with("Parcel") and not second_jamb and not sign: continue
		var pose=relative(map,node); moved.append(str(node.name))
		regroup(node,entrance)
		node.transform=relative(map,entrance).affine_inverse()*pose
	station.rotate_y(PI); service.rotate_y(PI)
	for i in TRUCK_CENTERS.size(): place(map,station.get_node(["mailTruck","openMailTruck"][i]),TRUCK_CENTERS[i])
	for i in 5:
		place(map,station.get_node("mailBox-"+str(i)),Vector3([-43.7,-42.6,-41.5,-35.1,-34.0][i],.152,63.8))
	# Sorting bays line the rear wall, leaving the centre and counter clear.
	rack(map,station)
	for i in 3: place(map,station.get_node("package-"+str([0,1,7][i])),Vector3(-42.2+i*1.2,-.158,71.9))
	for i in 6:
		place(map,station.get_node("package-"+str([6,8,4,5,2,3][i])),Vector3(-37.1+(i%2)*1.2,.042+floori(i/2.0)*.6,71.9))
	place(map,station.get_node("woodPackage-0"),Vector3(-34.4,-.158,70.5))
	place(map,station.get_node("woodPackage-1"),Vector3(-34.4,-.158,71.6))
	map.set_meta("parcel_layout_revision",1)
	map.set_meta("parcel_layout",{"front":"north road","entrance_parts":moved,"truck_centers":TRUCK_CENTERS})
static func prepare_navigation(map: Node3D):
	if map.get_meta("layout_revision","")!="huaiyin-v6": return
	var region=map.get_node_or_null("Navigation")
	if region and ResourceLoader.exists(NAVIGATION): region.navigation_mesh=load(NAVIGATION)
