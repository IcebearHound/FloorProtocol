extends RefCounted
## Animate the authored mesh at its authored transform. No replacement exterior,
## material overrides, normalization, or minimum-size expansion.
const Rig=preload("res://scripts/cabinet_rig.gd")
const Layout=preload("res://scripts/campaign/neighborhood_layout.gd")
const Cut=preload("res://scripts/campaign/vent_geometry_cut.gd")
func collision_for(mesh: MeshInstance3D):
	var body=StaticBody3D.new(); mesh.add_child(body)
	var shape=CollisionShape3D.new(); shape.shape=mesh.mesh.create_trimesh_shape(); body.add_child(shape)
static func bounds(mesh: MeshInstance3D) -> AABB: return Rig.mesh_bounds(mesh)
static func register_surface(node: Node,key: String):
	if node is PhysicsBody3D: node.set_meta("campaign_target",key)
	for child in node.get_children(): register_surface(child,key)
static func rig_for(parent: Node3D,key: String,b: AABB,normal: Vector3):
	var depth=b.size.z if absf(normal.z)>.5 else b.size.x
	var width=b.size.x if absf(normal.z)>.5 else b.size.z
	var rig=Rig.new(); rig.name=key.replace(":","_"); parent.add_child(rig)
	rig.global_position=b.get_center()+normal*depth*.5; rig.global_position.y=b.position.y
	rig.global_basis=Basis(Vector3.UP,atan2(normal.x,normal.z))
	rig.build(key,Vector3(width,b.size.y,depth),null)
	# build() supplies interaction/animation data only. The asset is the shell.
	for child in rig.get_children():
		if child is MeshInstance3D: child.free()
	rig.set_meta("native_bounds",b); rig.set_meta("native_asset",true)
	rig.can_hide=false
	return rig
static func lining(rig,_source_material: Material):
	var material=rig.interior_material()
	# New interior surfaces fit strictly inside the source's closed bounds.
	var s=rig.size; var t=.012
	if minf(s.x,minf(s.y,s.z))<.06: return
	rig.panel("InnerBack",Vector3(0,s.y/2,-s.z+t*2),Vector3(s.x-.04,s.y-.04,t),material)
	rig.panel("InnerBottom",Vector3(0,t*2,-s.z/2),Vector3(s.x-.04,t,s.z-.04),material)
	rig.panel("InnerTop",Vector3(0,s.y-t*2,-s.z/2),Vector3(s.x-.04,t,s.z-.04),material)
	for side in [-1,1]: rig.panel("InnerSide",Vector3(side*(s.x/2-t*2),s.y/2,-s.z/2),Vector3(t,s.y-.04,s.z-.04),material)
static func storage_backing(rig,rect: Rect2):
	# Only line the original closed compartments. Keep the authored clothes bay visible.
	var mat=rig.interior_material(); var center=rect.get_center()
	rig.panel("InnerCompartmentBack",Vector3(center.x,center.y,-.075),Vector3(rect.size.x,rect.size.y,.012),mat)
	rig.panel("InnerCompartmentBottom",Vector3(center.x,rect.position.y,-.04),Vector3(rect.size.x,.012,.07),mat)
	rig.panel("InnerCompartmentTop",Vector3(center.x,rect.end.y,-.04),Vector3(rect.size.x,.012,.07),mat)
	for x in [rect.position.x,rect.end.x]:
		rig.panel("InnerCompartmentSide",Vector3(x,center.y,-.04),Vector3(.012,rect.size.y,.07),mat)
static func slice_front(rig,source: MeshInstance3D,rect: Rect2,drawer=false):
	if not is_instance_valid(source): return
	var thickness=minf(.12,rig.size.z*.32)
	var local=AABB(Vector3(rect.position.x,rect.position.y,-thickness),Vector3(rect.size.x,rect.size.y,thickness+.01))
	var cut_box: AABB=rig.global_transform*local
	var leaf=source.duplicate() as MeshInstance3D
	for child in leaf.get_children(): child.free()
	rig.add_child(leaf); leaf.global_transform=source.global_transform
	var builder=load("res://scripts/campaign/native_cabinet_layout.gd").new()
	Cut.cut(builder,leaf,cut_box,true,false)
	if not is_instance_valid(leaf): return
	Cut.cut(builder,source,cut_box,false,true)
	if drawer:
		builder.collision_for(leaf); rig.add_drawer(leaf)
	else: rig.add_leaf(leaf,-1 if rect.get_center().x<0 else 1)
static func merged(parent: Node3D,key: String,source: MeshInstance3D,normal: Vector3,drawers=false,sink=false,line_interior=true):
	var original=bounds(source); var material=source.get_active_material(0)
	var rig=rig_for(parent,key,original,normal)
	rig.set_meta("source_path",str(source.get_path())); rig.set_meta("source_transform",source.global_transform)
	var top=rig.size.y*(.66 if sink else .93); var bottom=rig.size.y*.10
	if drawers:
		for i in 3:
			var height=(top-bottom)/3
			slice_front(rig,source,Rect2(-rig.size.x/2+.035,bottom+i*height+.006,rig.size.x-.07,height-.012),true)
	else:
		var count=2 if rig.size.x>.8 else 1
		for i in count:
			var width=(rig.size.x-.07)/count
			slice_front(rig,source,Rect2(-rig.size.x/2+.035+i*width+.004,bottom,width-.008,top-bottom))
	if is_instance_valid(source): register_surface(source,key)
	if line_interior: lining(rig,material)
	if rig.leaves.is_empty() and rig.drawers.is_empty(): rig.set_meta("open_storage",true); rig.opening=1.0
	return rig
static func original_parts(parent: Node3D,key: String,body: MeshInstance3D,doors: Array,normal: Vector3):
	var b=bounds(body)
	for door in doors: b=b.merge(bounds(door))
	var rig=rig_for(parent,key,b,normal); register_surface(body,key)
	for door in doors:
		var local: AABB=rig.global_transform.affine_inverse()*bounds(door)
		rig.add_leaf(door,-1 if local.get_center().x<0 else 1)
	return rig
static func builtin(parent: Node3D,key: String,doors: Array,normal: Vector3,depth: float):
	var b=bounds(doors[0])
	for i in range(1,doors.size()): b=b.merge(bounds(doors[i]))
	var rig=rig_for(parent,key,b,normal)
	# Built-in closets use the existing room recess, not a new freestanding box.
	rig.set_meta("builtin_recess",true); rig.size.z=depth
	rig.inner=AABB(Vector3(-rig.size.x/2+.05,.04,-depth+.05),Vector3(rig.size.x-.10,rig.size.y-.10,depth-.10))
	rig.pocket=Vector3(0,.05,-depth*.55)
	rig.can_hide=rig.inner.size.x>=.72 and rig.inner.size.y>=1.9 and rig.inner.size.z>=.73
	for door in doors:
		var local: AABB=rig.global_transform.affine_inverse()*bounds(door)
		rig.add_leaf(door,-1 if local.get_center().x<0 else 1)
	return rig
static func preparation_steps(map: Node3D) -> Array:
	if map.get_meta("layout_revision","") not in ["huaiyin-v6",Layout.REVISION] or map.has_node("Cabinets"): return []
	var group=Node3D.new(); group.name="Cabinets"; map.add_child(group)
	var steps=[]
	for house in Layout.HOUSES: steps.append(prepare_house.bind(map,group,house))
	var index=0
	for source in map.get_node("Buildings/NPCResidence").find_children("*","MeshInstance3D",true,false):
		var asset=str(source.get_meta("asset_key",""))
		if not ("Cabinet" in asset or "Dresser" in asset): continue
		steps.append(prepare_apartment.bind(group,source,asset,index)); index+=1
	steps.append(prepare_remaining.bind(map,group))
	return steps
static func apply(map: Node3D):
	for step in preparation_steps(map): step.call()
static func prepare_house(map: Node3D,group: Node3D,house: String):
	var home=map.get_node("Buildings/"+house); var visual=map.get_node("Buildings/"+str(home.get_meta("visual_building")))
	var prefix="cabinet_"+house.to_lower()+"_"
	# The foyer opens south (+Z), opposite the upstairs closet. Its back
	# wall is about 90 cm behind the front; keep the capsule midway inside.
	builtin(group,prefix+"foyer",[visual.get_node("closet_door"),visual.get_node("closet_door_01")],Vector3.BACK,.90)
	builtin(group,prefix+"side",[visual.get_node("closet_door_02")],Vector3.RIGHT,.9)
	builtin(group,prefix+"upper",[visual.get_node("closet_door_03")],Vector3.FORWARD,1.0)
	for i in 2:
		var key=Layout.scoped(house,"wardrobe") if i==0 else prefix+"wardrobe_1"
		var source=visual.get_node("Wardrobe" if i==0 else "Wardrobe_01")
		var rig=rig_for(group,key,bounds(source),Vector3.BACK); register_surface(source,key)
		var w=rig.size.x; var h=rig.size.y
		if i==0:
			# The original open clothes bay stays open; only its native fronts move.
			for segment in [[.32,.95],[.11,.30]]:
				var rect=Rect2(w*.18,h*segment[0],w*.29,h*(segment[1]-segment[0]))
				slice_front(rig,source,rect); storage_backing(rig,rect)
			slice_front(rig,source,Rect2(-w*.46,h*.07,w*.60,h*.15),true)
			storage_backing(rig,Rect2(-w*.46,h*.07,w*.60,h*.15))
		else:
			for j in 3:
				var rect=Rect2(-w*.46,h*(.08+j*.15),w*.92,h*.135)
				slice_front(rig,source,rect,true); storage_backing(rig,rect)
		if is_instance_valid(source): register_surface(source,key)
		if i==0: home.get_node("Gameplay/Interact_"+key.replace(":","_")).free()
	merged(group,prefix+"tools",visual.get_node("Tool_Cabinet"),Vector3.RIGHT,true)
	# These authored kitchen assemblies contain separate cupboards, an L-shaped
	# corner, counters and fixtures. Their shared AABB is not a cabinet cavity:
	# lining it creates solid boards across the sink/stove and empty corner.
	# Keep the native shell and moving fronts without a synthetic box lining.
	merged(group,prefix+"kitchen_upper",visual.get_node("Cupboard_01_002"),Vector3.LEFT,false,false,false)
	merged(group,prefix+"kitchen_corner_0",visual.get_node("Cupboard_01_003"),Vector3.BACK,false,false,false)
	merged(group,prefix+"kitchen_base_0",visual.get_node("Kitchen"),Vector3.LEFT,false,true,false)
	var island=merged(group,prefix+"kitchen_island_0",visual.get_node("Kitchen_01"),Vector3.RIGHT,false,true,false)
	island.approach.z=.45
	for source in visual.get_children():
		if source is MeshInstance3D and str(source.name).begins_with("Chest_drawers"):
			var b=bounds(source)
			var normal=Vector3.LEFT if str(source.name)=="Chest_drawers_05" else Vector3.RIGHT if b.get_center().x<visual.global_position.x else Vector3.LEFT
			merged(group,prefix+str(source.name).to_lower(),source,normal,true)
	for suffix in ["","_001"]:
		var medicine=original_parts(group,prefix+"medicine"+suffix,visual.get_node("Bathroom_cabinet"+suffix),[visual.get_node("Bathroom_cabinet_door"+suffix),visual.get_node("Bathroom_cabinet_door_01"+suffix)],Vector3.RIGHT if suffix=="" else Vector3.LEFT)
		medicine.approach.y=-1.8
		var key=Layout.scoped(house,"bath_storage") if suffix=="_001" else prefix+"washbasin"
		if suffix=="_001": home.get_node("Gameplay/EmergencyStorageInteraction").free()
		var wash=original_parts(group,key,visual.get_node("Washbasin_07"+suffix),[visual.get_node("Washbasin_door_02"+suffix),visual.get_node("Washbasin_door_03"+suffix)],Vector3.FORWARD)
		for name in ["Washbasin_drawer_04","Washbasin_drawer_05"]: wash.add_drawer(visual.get_node(name+suffix))
		var vanity_bounds=bounds(visual.get_node("Washbasin_03"+suffix))
		for name in ["Washbasin_drawer_02","Washbasin_drawer_03"]: vanity_bounds=vanity_bounds.merge(bounds(visual.get_node(name+suffix)))
		var vanity=rig_for(group,prefix+"vanity_drawers"+suffix,vanity_bounds,Vector3.RIGHT if suffix=="" else Vector3.LEFT)
		register_surface(visual.get_node("Washbasin_03"+suffix),vanity.key)
		for name in ["Washbasin_drawer_02","Washbasin_drawer_03"]: vanity.add_drawer(visual.get_node(name+suffix))

static func prepare_apartment(group: Node3D,source: MeshInstance3D,asset: String,index: int):
	var baked=preload("res://scripts/campaign/apartment_cabinet_cache.gd")
	var id=baked.key(group,source,asset,index); var entry=baked.fetch(id)
	var b: AABB=entry.bounds if entry else bounds(source)
	for collider in source.get_parent().get_children():
		if collider is MeshInstance3D and not collider.visible and collider.mesh and b.grow(.025).encloses(bounds(collider)):
			for body in collider.find_children("*","PhysicsBody3D",true,false): body.collision_layer=0; body.collision_mask=0
	if entry:
		baked.restore(entry,group,source)
	else:
		var rig=merged(group,"cabinet_apartment_"+str(index),source,Vector3.FORWARD if "Kitchen" in asset else Vector3.BACK,"Dresser" in asset,"Sink" in asset)
		if baked.recording: baked.record(id,source,rig,b)

static func prepare_remaining(map: Node3D,group: Node3D):
	for row in [["Closet_003",["p_052","p_053"],Vector3.LEFT],["Closet_002",["p_019","p_020"],Vector3.RIGHT]]:
		var visual=map.get_node("Buildings/A04"); var doors=[]
		for name in row[1]: doors.append(visual.get_node(name))
		original_parts(group,"cabinet_abandoned_"+row[0].to_lower(),visual.get_node(row[0]),doors,row[2])
	# The fallen closet keeps its original tilt and its original footprint.
	var fallen=map.get_node("Buildings/A04/Closet_001")
	var fallen_rig=rig_for(group,"cabinet_abandoned_closet_001",bounds(fallen),Vector3.BACK)
	register_surface(fallen,fallen_rig.key); fallen_rig.set_meta("open_storage",true); fallen_rig.opening=1
	for suffix in ["","_01"]:
		if not map.has_node("Underground/SewerRefinement/Placed_Locker"+suffix): continue
		var source=map.get_node("Underground/SewerRefinement/Placed_Locker"+suffix)
		var body=source.get_node("Locker"+suffix); var door=source.get_node("Locker_D"+suffix)
		# This mesh has a diagonal baked basis and an actual hinge origin.
		# Rotate about that existing hinge to find the closed rest pose, never rescale.
		var authored=door.global_transform; var b=bounds(body); var best=INF; var closed=authored
		for angle in [0.0,-PI*.25,PI*.25,-PI*.5,PI*.5,-PI*.75,PI*.75,PI]:
			var pose=Transform3D(Basis(Vector3.UP,angle)*authored.basis,authored.origin)
			door.global_transform=pose
			var db=bounds(door)
			var score=absf(db.get_center().z-b.position.z)*4+absf(db.get_center().x-b.get_center().x)+db.size.z
			if score<best: best=score; closed=pose
		door.global_transform=closed; door.set_meta("authored_hinge",true)
		original_parts(group,"cabinet_sewer_locker"+suffix,body,[door],Vector3.FORWARD)
	map.set_meta("native_cabinets",true)
