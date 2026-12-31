extends RefCounted
## Retain the original restaurant block and give it a usable north frontage.
const NAVIGATION="res://assets/huaiyin-v6-navigation-pizza.res"
const Frame=preload("res://scripts/campaign/huaiyin_parcel_layout.gd")
const Paving=preload("res://scripts/campaign/huaiyin_paving.gd")
const Corner=preload("res://scripts/campaign/arc_corner.gd")
static func apply(map: Node3D):
	if map.get_meta("layout_revision","")!="huaiyin-v6" or map.has_meta("pizza_layout_revision"): return
	var pizza=map.get_node("Buildings/B06"); var tower=map.get_node("Buildings/T04")
	var frontage=Frame.relative(map,pizza.get_node("building_01_001"))*pizza.get_node("building_01_001").mesh.get_aabb()
	var shift=Vector3(0,0,-60.96-frontage.end.z)
	pizza.position+=shift
	var tower_shift=Vector3(0,0,152.72)+Corner.TOWER_OFFSET; tower.position+=tower_shift
	Corner.clear_frontage(map)
	# The original tree stood in front of the south-facing entrance. Its
	# foliage would overhang the road at the new street frontage; retain it
	# in the western side garden with the matching planter.
	Frame.place(map,pizza.get_node("Tree_020"),Vector3(51.8,.023,-80))
	Frame.place(map,pizza.get_node("Gardener_016"),Vector3(53.6,.016,-75.5))
	clear_entry_lamp(map)
	for row in [["B06",shift],["T04",tower_shift]]:
		var occluder=map.get_node_or_null("BakedOcclusion/Occluder_"+row[0])
		if occluder: occluder.position+=row[1]
	var retired=[]
	for path in ["Ground/CompactOuterFrontages/B06","Ground/CompactOuterFrontages/PizzaRearLane","Ground/CompactOuterFrontages/T04"]:
		var node=map.get_node_or_null(path)
		if node: retired.append(path); node.free()
	var ground=Node3D.new(); ground.name="PizzaLayout"; map.get_node("Ground").add_child(ground)
	var material=map.get_node("Ground/Sidewalks/SIDEWALK_3/ContinuousPaving").get_active_material(0)
	# The ramp rises from the store's original floor to the 15cm street walk.
	ramp(ground,material,map.get_node("Ground/Ground_ResidentialBrick").material_override)
	# The old freestanding treads straddle the new incline. Retain their art
	# with the imported building, but not as a second floor through the walk.
	for key in ["metal_tread","metal_tread_001"]:
		var tread=pizza.get_node(key); tread.hide()
		for body in tread.find_children("*","StaticBody3D",true,false): body.collision_layer=0
	doors(map,pizza)
	map.set_meta("pizza_layout_revision",1)
	map.set_meta("pizza_layout",{"pizza_shift":shift,"tower_shift":tower_shift,"retired":retired})
static func clear_entry_lamp(map: Node3D):
	var pole: MeshInstance3D; var base=Vector3.ZERO
	for node in map.get_node("StreetLights").get_children():
		if not node is MeshInstance3D or not node.mesh: continue
		var pose=Frame.relative(map,node); var b=pose*node.mesh.get_aabb()
		if b.get_center().distance_to(Vector3(60,3,-58))>8: continue
		var center=Vector3.ZERO; var count=0
		for vertex in node.mesh.get_faces():
			var at=pose*vertex
			if at.y<b.position.y+.25: center+=at; count+=1
		if count==0: continue
		center/=count
		if Vector2(center.x-59.97,center.z+58.46).length()<1.8: pole=node; base=center; break
	assert(pole!=null,"Surveyed north storefront pole must be present")
	var bulb: OmniLight3D; var nearest=4.0
	for node in map.get_node("StreetLights").get_children():
		if not node is OmniLight3D: continue
		var at=Frame.relative(map,node).origin; var distance=Vector2(at.x-base.x,at.z-base.z).length()
		if distance<nearest: bulb=node; nearest=distance
	assert(bulb!=null,"Retain the original lamp's matching bulb")
	pole.position.x-=4; bulb.position.x-=4
	map.set_meta("pizza_lamp_move",{"pole":str(map.get_path_to(pole)),"bulb":str(map.get_path_to(bulb)),"old_base":base,"shift":Vector3(-4,0,0)})
static func doors(map: Node3D,pizza: Node3D):
	# Preserve architectural glass and the original resource path used by
	# asset comparisons before relocating leaves under their hinge pivots.
	preload("res://scripts/campaign/huaiyin_building_glass.gd").apply(map)
	for i in 2:
		var mesh=pizza.get_node(["Door","Door_001"][i]); var original_path=str(map.get_path_to(mesh)); var old=mesh.transform
		var box=old*mesh.mesh.get_aabb()
		var pivot=Node3D.new(); pivot.name="EntryHinge"+str(i); pivot.position=old.origin; pizza.add_child(pivot)
		var key="pizza_entry_"+str(i); pivot.set_meta("hinge",true); pivot.set_meta("door_key",key); pivot.set_meta("open_angle",PI*.52); pivot.set_meta("world_interactable","door")
		Frame.regroup(mesh,pivot); mesh.transform=old; mesh.position=Vector3.ZERO
		for row in map.get_meta("transparent_building_windows",[]):
			if str(row.path)==original_path: row["source_path"]=original_path; row.path=str(map.get_path_to(mesh))
		var target=Area3D.new(); target.name="Interact"; target.collision_layer=4; target.collision_mask=0; pivot.add_child(target)
		target.position=box.get_center()-pivot.position
		target.set_meta("campaign_target",key); target.set_meta("title","披萨店 / 玻璃门")
		var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=box.size+Vector3(.04,0,.04); target.add_child(shape)
		for body in mesh.find_children("*","PhysicsBody3D",true,false): body.set_meta("campaign_target",key)
		var center=box.get_center(); center.y=box.position.y+.06
		var across=(Vector3.RIGHT if box.size.x<box.size.z else Vector3.BACK)*.85
		pivot.set_meta("passage_start",center-across); pivot.set_meta("passage_end",center+across)
static func connect_navigation(map: Node3D):
	if not map.has_meta("pizza_layout_revision"): return
	var pizza=map.get_node("Buildings/B06"); var region=map.get_node("Navigation")
	for i in 2:
		var pivot=pizza.get_node("EntryHinge"+str(i))
		if pivot.has_meta("passage_link"): continue
		var link=NavigationLink3D.new(); link.name="EntryPassage"+str(i); link.enabled=false; link.bidirectional=true; pizza.add_child(link)
		link.start_position=pivot.get_meta("passage_start"); link.end_position=pivot.get_meta("passage_end"); link.set_navigation_map(region.neighborhood_map)
		pivot.set_meta("passage_link",pivot.get_path_to(link))
static func ramp(parent: Node3D,material: Material,brick: Material):
	const STORE=.02765
	const TOP=-61.64
	const ROAD=-58.46
	const W=56.8
	const E=68.3
	const BACK=-81.12
	# The tile ends 20 cm behind the level start of the incline. Keep one
	# convex solid on the slope, with no smoothed or inward-facing sides.
	var walk=Paving.new()
	walk.along_z(W,E,TOP,ROAD,STORE,Paving.WALK)
	walk.skirt(Vector3(W,STORE,TOP),Vector3(E,STORE,TOP))
	walk.skirt(Vector3(E,Paving.WALK,ROAD),Vector3(W,Paving.WALK,ROAD))
	walk.build(parent,"ShopWalkRamp",material,true)
	var edge=Paving.new()
	edge.along_z(W,E,-61.833,TOP,STORE,STORE)
	edge.along_x(46.06,49,BACK,TOP,Paving.WALK,STORE)
	edge.along_z(49,W,BACK,TOP,STORE,STORE)
	edge.along_z(W,57.5,BACK,-61.833,STORE,STORE)
	edge.along_z(67.1,E,BACK,-61.833,STORE,STORE)
	edge.along_x(E,70.3,BACK,TOP,STORE,Paving.BASE)
	edge.quad(Vector3(46.06,Paving.WALK,TOP),Vector3(49,STORE,TOP),Vector3(49,Paving.WALK,ROAD),Vector3(46.06,Paving.WALK,ROAD))
	edge.along_z(49,W,TOP,ROAD,STORE,Paving.WALK)
	edge.quad(Vector3(E,STORE,TOP),Vector3(70.3,Paving.BASE,TOP),Vector3(70.3,Paving.WALK,ROAD),Vector3(E,Paving.WALK,ROAD))
	edge.patch(46.06,49,BACK-2,BACK,Paving.WALK,Paving.BASE,STORE,Paving.WALK)
	edge.along_z(49,E,BACK-2,BACK,Paving.BASE,STORE)
	edge.triangle(Vector3(E,Paving.BASE,BACK-2),Vector3(70.3,Paving.BASE,BACK),Vector3(E,STORE,BACK))
	edge.build(parent,"ShopSurround",brick)

static func prepare_navigation(map: Node3D):
	if map.get_meta("layout_revision","")!="huaiyin-v6": return
	var region=map.get_node_or_null("Navigation")
	if region and ResourceLoader.exists(NAVIGATION): region.navigation_mesh=load(NAVIGATION)
