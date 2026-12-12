extends RefCounted
const Rig=preload("res://scripts/cabinet_rig.gd")
const Layout=preload("res://scripts/campaign/neighborhood_layout.gd")
const Cut=preload("res://scripts/campaign/vent_geometry_cut.gd")
func collision_for(mesh: MeshInstance3D):
	var body=StaticBody3D.new(); mesh.add_child(body)
	var shape=CollisionShape3D.new(); shape.shape=mesh.mesh.create_trimesh_shape(); body.add_child(shape)
static func plain_doors(rig,material: Material):
	var count=2 if rig.size.x>.75 else 1
	for i in count:
		var width=(rig.size.x-.045)/count
		var at=Vector3(-rig.size.x/2+.022+width*(i+.5),rig.size.y/2,0)
		var leaf=rig.panel("StorageDoor",at,Vector3(width-.009,rig.size.y-.035,.035),material,false)
		var handle=MeshInstance3D.new(); handle.mesh=BoxMesh.new(); handle.mesh.size=Vector3(.025,.13,.035)
		var metal=StandardMaterial3D.new(); metal.albedo_color=Color("a8a69b"); metal.metallic=.6; handle.material_override=metal
		leaf.add_child(handle); handle.position=Vector3((width/2-.07)*(1 if i==0 else -1),0,.036)
		rig.add_leaf(leaf,-1 if i==0 else 1)
static func low_cabinet(parent: Node3D,key: String,source: MeshInstance3D,normal: Vector3,keep_top=false):
	var b: AABB=source.global_transform*source.mesh.get_aabb()
	var depth=b.size.z if absf(normal.z)>.5 else b.size.x
	var width=b.size.x if absf(normal.z)>.5 else b.size.z
	var height=b.size.y*(.70 if keep_top else 1.0)
	var front=b.get_center()+normal*depth*.5; front.y=b.position.y
	var rig=new_rig(parent,key,front,normal,Vector3(width,height,depth),wood())
	if keep_top:
		var builder=load("res://scripts/campaign/cabinet_layout.gd").new()
		Cut.cut(builder,source,AABB(b.position-Vector3(.01,.01,.01),Vector3(b.size.x+.02,height-.015,b.size.z+.02)))
	else: retire(source)
	plain_doors(rig,wood()); return rig
static func compartment(parent: Node3D,key: String,source: MeshInstance3D,front: Vector3,normal: Vector3,dimensions: Vector3):
	var rig=new_rig(parent,key,front,normal,dimensions,wood())
	var opening: AABB=rig.global_transform*AABB(Vector3(-dimensions.x/2+.02,.02,-dimensions.z+.02),Vector3(dimensions.x-.04,dimensions.y-.04,dimensions.z+.10))
	Cut.cut(load("res://scripts/campaign/cabinet_layout.gd").new(),source,opening)
	plain_doors(rig,wood()); return rig
static func wood() -> Material:
	var mat=StandardMaterial3D.new(); mat.albedo_texture=load("res://assets/library/haunted/surfaces/wood.jpg"); mat.albedo_color=Color("79634d"); mat.roughness=.9
	return mat
static func retire(n: Node3D):
	n.hide()
	for body in n.find_children("*","PhysicsBody3D",true,false): body.collision_layer=0; body.collision_mask=0
static func new_rig(parent: Node3D,key: String,front: Vector3,normal: Vector3,dimensions: Vector3,mat: Material):
	var rig=Rig.new(); rig.name=key.replace(":","_"); parent.add_child(rig)
	rig.global_position=front; rig.global_basis=Basis(Vector3.UP,atan2(normal.x,normal.z))
	rig.build(key,dimensions,mat); return rig
static func copy_leaf(rig,source: MeshInstance3D,at: Vector3,dimensions: Vector3,side: int):
	var mesh=source.duplicate() as MeshInstance3D
	for child in mesh.get_children(): child.free()
	rig.add_child(mesh); mesh.global_transform=source.global_transform; mesh.show()
	var bounds: AABB=mesh.transform*mesh.mesh.get_aabb(); var factor=dimensions/bounds.size
	mesh.transform=Transform3D(Basis.IDENTITY.scaled(factor),at-bounds.get_center()*factor)*mesh.transform
	rig.add_leaf(mesh,side)
static func closet(parent: Node3D,key: String,doors: Array,normal: Vector3,depth: float):
	var bounds: AABB=doors[0].global_transform*doors[0].mesh.get_aabb()
	for i in range(1,doors.size()): bounds=bounds.merge(doors[i].global_transform*doors[i].mesh.get_aabb())
	var front=bounds.get_center(); front.y=bounds.position.y
	var width=bounds.size.x if absf(normal.z)>.5 else bounds.size.z
	var rig=new_rig(parent,key,front,normal,Vector3(width,bounds.size.y,depth),wood())
	for mesh in doors:
		var b: AABB=rig.global_transform.affine_inverse()*mesh.global_transform*mesh.mesh.get_aabb()
		rig.add_leaf(mesh,-1 if b.get_center().x<0 or doors.size()==1 else 1)
	return rig
static func cabinet(parent: Node3D,key: String,source: MeshInstance3D,normal: Vector3,door_template: MeshInstance3D):
	var b: AABB=source.global_transform*source.mesh.get_aabb()
	var width=b.size.x if absf(normal.z)>.5 else b.size.z
	var depth=maxf(.9,b.size.z if absf(normal.z)>.5 else b.size.x)
	var size=Vector3(maxf(.83,width),maxf(2.15,b.size.y),depth)
	var front=b.get_center()+normal*(depth-(b.size.z if absf(normal.z)>.5 else b.size.x)*.5); front.y=b.position.y
	var rig=new_rig(parent,key,front,normal,size,wood()); retire(source)
	# Separate vendor doors and clothes belong to the same storage volume.
	for part in source.get_parent().get_children():
		if part is MeshInstance3D and part!=source and part.mesh and b.grow(.06).encloses(part.global_transform*part.mesh.get_aabb()): retire(part)
	var count=2 if size.x>1.15 else 1
	for i in count:
		var leaf_width=(size.x-.04)/count
		copy_leaf(rig,door_template,Vector3(-size.x/2+.02+leaf_width*(i+.5),size.y/2,0),Vector3(leaf_width-.008,size.y-.035,.04),-1 if i==0 else 1)
	return rig
static func apply(map: Node3D):
	if map.get_meta("layout_revision","")!="huaiyin-v6" or map.has_node("Cabinets"): return
	var group=Node3D.new(); group.name="Cabinets"; map.add_child(group)
	# Keep an untouched louvered vendor leaf to fit freestanding wardrobes.
	var template=map.get_node("Buildings/A02/closet_door").duplicate() as MeshInstance3D; group.add_child(template)
	template.global_transform=map.get_node("Buildings/A02/closet_door").global_transform; template.hide()
	for house in Layout.HOUSES:
		var home=map.get_node("Buildings/"+house); var visual=map.get_node("Buildings/"+str(home.get_meta("visual_building")))
		var prefix="cabinet_"+house.to_lower()+"_"
		var foyer=closet(group,prefix+"foyer",[visual.get_node("closet_door"),visual.get_node("closet_door_01")],Vector3.FORWARD,1.15)
		foyer.approach.z=.5; foyer.pocket.z=-.79; foyer.swing_direction=-1.0
		foyer.get_node("Interaction").set_meta("approach",foyer.approach)
		closet(group,prefix+"side",[visual.get_node("closet_door_02")],Vector3.RIGHT,.9)
		closet(group,prefix+"upper",[visual.get_node("closet_door_03")],Vector3.FORWARD,1.0)
		for i in 2:
			var key=Layout.scoped(house,"wardrobe") if i==0 else prefix+"wardrobe_1"
			var rig=cabinet(group,key,visual.get_node("Wardrobe" if i==0 else "Wardrobe_01"),Vector3.BACK,template)
			if i==0:
				var old=home.get_node("Gameplay/Interact_"+key.replace(":","_")); old.free()
				home.get_node("Gameplay/WardrobePocket").global_position=rig.inside_position()
				home.get_node("Gameplay/WardrobeReturn").global_position=rig.exit_position()
		low_cabinet(group,prefix+"tools",visual.get_node("Tool_Cabinet"),Vector3.RIGHT)
		var upper=low_cabinet(group,prefix+"kitchen_upper",visual.get_node("Cupboard_01_002"),Vector3.LEFT); upper.approach.y=-1.53
		var shift=visual.global_position-map.get_node("Buildings/A02").global_position
		var corner=visual.get_node("Cupboard_01_003"); retire(corner)
		var corners=[[Vector3(-6.1,2.05,-30.49),Vector3.BACK,Vector3(1.46,.88,.43)], [Vector3(-5.77,2.05,-29.99),Vector3.LEFT,Vector3(1.0,.88,.4)]]
		for i in corners.size():
			var spec=corners[i]
			var rig=new_rig(group,prefix+"kitchen_corner_"+str(i),map.to_global(spec[0])+shift,spec[1],spec[2],wood()); plain_doors(rig,wood()); rig.approach.y=-1.53
		for i in 2:
			compartment(group,prefix+"kitchen_base_"+str(i),visual.get_node("Kitchen"),map.to_global(Vector3(-6.02,.49,-29.6+i*.9))+shift,Vector3.LEFT,Vector3(.82,.82,.60))
			compartment(group,prefix+"kitchen_island_"+str(i),visual.get_node("Kitchen_01"),map.to_global(Vector3(-7.40,.49,-28.75+i*.98))+shift,Vector3.RIGHT,Vector3(.86,.80,.70))
		for source in visual.get_children():
			if source is MeshInstance3D and str(source.name).begins_with("Chest_drawers"):
				# These dressers face away from the nearest exterior side wall.
				var b: AABB=source.global_transform*source.mesh.get_aabb()
				var normal=Vector3.LEFT if str(source.name)=="Chest_drawers_05" else Vector3.RIGHT if b.get_center().x<visual.global_position.x else Vector3.LEFT
				low_cabinet(group,prefix+str(source.name).to_lower(),source,normal)
		for suffix in ["","_001"]:
			var medicine=closet(group,prefix+"medicine"+suffix,[visual.get_node("Bathroom_cabinet_door"+suffix),visual.get_node("Bathroom_cabinet_door_01"+suffix)],Vector3.RIGHT if suffix=="" else Vector3.LEFT,.16)
			medicine.approach.y=-2.03; medicine.get_node("Interaction").set_meta("approach",medicine.approach)
			var wash_key=Layout.scoped(house,"bath_storage") if suffix=="_001" else prefix+"washbasin"
			if suffix=="_001": home.get_node("Gameplay/EmergencyStorageInteraction").free()
			var wash=closet(group,wash_key,[visual.get_node("Washbasin_door_02"+suffix),visual.get_node("Washbasin_door_03"+suffix)],Vector3.FORWARD,.48)
			for part in ["Washbasin_drawer_04","Washbasin_drawer_05"]: wash.add_drawer(visual.get_node(part+suffix))
			# Retain the two original pull-out vanity drawers and their UVs.
			var drawer=visual.get_node("Washbasin_drawer_02"+suffix)
			var db: AABB=drawer.global_transform*drawer.mesh.get_aabb()
			var normal=Vector3.RIGHT if suffix=="" else Vector3.LEFT
			var front=db.get_center()+normal*db.size.x*.5; front.y=db.position.y-.3382
			var vanity=new_rig(group,prefix+"vanity_drawers"+suffix,front,normal,Vector3(db.size.z,.66,db.size.x),wood())
			vanity.add_drawer(drawer); vanity.add_drawer(visual.get_node("Washbasin_drawer_03"+suffix))
	# Apartment cabinets retain the sink and countertop. Their low compartments
	# remain storage-only; no character scaling or invisible-body hiding.
	var index=0
	for source in map.get_node("Buildings/NPCResidence").find_children("*","MeshInstance3D",true,false):
		var asset=str(source.get_meta("asset_key",""))
		if not ("Cabinet" in asset or "Dresser" in asset): continue
		var b: AABB=source.global_transform*source.mesh.get_aabb()
		for collision in source.get_parent().get_children():
			if collision is MeshInstance3D and not collision.visible and collision.mesh and b.grow(.025).encloses(collision.global_transform*collision.mesh.get_aabb()): retire(collision)
		low_cabinet(group,"cabinet_apartment_"+str(index),source,Vector3.FORWARD if "Kitchen" in asset else Vector3.BACK,"Sink" in asset)
		index+=1
	for name in ["p_051","p_052","p_053","p_019","p_020","p_021"]: retire(map.get_node("Buildings/A04/"+name))
	for row in [["Closet_003",Vector3.LEFT],["Closet_002",Vector3.RIGHT],["Closet_001",Vector3.BACK]]:
		var abandoned=cabinet(group,"cabinet_abandoned_"+row[0].to_lower(),map.get_node("Buildings/A04/"+row[0]),row[1],template)
		if row[0]=="Closet_003": abandoned.approach.y=.13
	for suffix in ["","_01"]:
		var source=map.get_node("Underground/SewerRefinement/Placed_Locker"+suffix)
		var body=source.get_node("Locker"+suffix) as MeshInstance3D
		var b: AABB=body.global_transform*body.mesh.get_aabb()
		var mat=StandardMaterial3D.new(); mat.albedo_color=Color("596d6b"); mat.roughness=.85
		var rig=new_rig(group,"cabinet_sewer_locker"+suffix,Vector3(b.get_center().x,b.position.y+.16,b.position.z-.20),Vector3.FORWARD,Vector3(.83,b.size.y-.16,.9),mat)
		var door=source.get_node("Locker_D"+suffix) as MeshInstance3D
		# Restore the authored open leaf to the new closed plane and retain UVs.
		var copy=door.duplicate() as MeshInstance3D
		for child in copy.get_children(): child.free()
		rig.add_child(copy); copy.global_transform=door.global_transform
		copy.global_rotate(Vector3.UP,-PI/4)
		var lb: AABB=copy.transform*copy.mesh.get_aabb(); var factor=Vector3(.79,rig.size.y-.03,.035)/lb.size
		copy.transform=Transform3D(Basis.IDENTITY.scaled(factor),Vector3(0,rig.size.y/2,0)-lb.get_center()*factor)*copy.transform
		rig.add_leaf(copy,-1); retire(source)
	template.free()
