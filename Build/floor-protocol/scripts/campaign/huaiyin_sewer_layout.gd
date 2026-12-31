extends RefCounted
## Repair the inherited asset showroom without modifying the source map/assets.
const NAVIGATION="res://assets/huaiyin-v6-navigation-sewer.res"
const HARDWARE="res://scenes/neighborhood/sewer_hardware.scn"
const FLOOR=-10.07639
const BANK=-9.305532
const CHANNEL=.97846
const SHOULDER=1.1563
const OUTER=2.6469
const BRANCH_Z=-27.93884
const BRANCH_CUT=2.8
const STEP_RUN=.375
const HALF_CROSSING=CHANNEL+2*STEP_RUN
const Paving=preload("res://scripts/campaign/huaiyin_paving.gd")
const Frame=preload("res://scripts/campaign/huaiyin_parcel_layout.gd")
var map: Node3D
var addition: Node3D
var brick: StandardMaterial3D
var concrete: StandardMaterial3D
var metal: StandardMaterial3D
var removed=[]
var placements=[]
var vertex_cache={}
func bounds(nodes: Array) -> AABB:
	# Transformed local AABB corners greatly overestimate rotated composite
	# debris. Measure actual triangle vertices so nothing floats above ground.
	var result=AABB(); var ready=false
	for node in nodes:
		if not vertex_cache.has(node.mesh): vertex_cache[node.mesh]=node.mesh.get_faces()
		var pose=Frame.relative(map,node)
		for vertex in vertex_cache[node.mesh]:
			var point=pose*vertex
			if ready: result=result.expand(point)
			else: result=AABB(point,Vector3.ZERO); ready=true
	return result
func move(parent: Node,names: Array,foot: Vector3,angle=0.0,tilt=0.0,factor=1.0) -> Node3D:
	var nodes=[]; var poses={}
	for name in names:
		var node=parent.get_node(name); nodes.append(node); poses[node]=Frame.relative(map,node)
	var b=bounds(nodes); var anchor=Vector3(b.get_center().x,b.position.y,b.get_center().z)
	var group=Node3D.new(); group.name="Placed_"+str(names[0]); addition.add_child(group)
	var rotation=Basis(Vector3.UP,angle)*Basis(Vector3.RIGHT,tilt); rotation=rotation.scaled(Vector3.ONE*factor)
	for node in nodes:
		Frame.regroup(node,group); node.transform=Transform3D(rotation,Vector3.ZERO)*Transform3D(Basis.IDENTITY,-anchor)*poses[node]
	b=bounds(nodes); group.position+=foot-Vector3(b.get_center().x,b.position.y,b.get_center().z)
	group.set_meta("sewer_placement",true); group.set_meta("foot",foot); placements.append(str(group.name))
	return group
func retire(parent: Node,names: Array,reason: String):
	for name in names:
		removed.append({"path":str(map.get_path_to(parent.get_node(name))),"reason":reason}); parent.get_node(name).free()
func box(name: String,at: Vector3,size: Vector3,mat: Material,solid=true) -> MeshInstance3D:
	var visual=MeshInstance3D.new(); visual.name=name; visual.position=at
	var mesh=BoxMesh.new(); mesh.size=size; mesh.material=mat; visual.mesh=mesh; addition.add_child(visual)
	if solid:
		var body=StaticBody3D.new(); body.name="Solid"; visual.add_child(body)
		var shape=CollisionShape3D.new(); var cube=BoxShape3D.new(); cube.size=size; shape.shape=cube; body.add_child(shape)
	return visual
func label(text: String,at: Vector3):
	var node=Label3D.new(); node.text=text; node.font=load("res://assets/fonts/NotoSansCJKsc-Regular.otf"); node.font_size=28; node.pixel_size=.008
	node.position=at; node.rotation.y=PI; node.outline_size=2; node.double_sided=false; addition.add_child(node)
func shelf(name: String,center: Vector3,width: float,depth: float,tops: Array):
	var posts=[]; var boards=[]; var height=float(tops[-1])+(.65 if tops.size()>1 else 0.0)
	for x in [-width*.5,width*.5]:
		for z in [-depth*.5,depth*.5]: posts.append([Vector3(x,height*.5,z),Vector3(.045,height,.045)])
	for top in tops: boards.append([Vector3(0,top-.025,0),Vector3(width,.05,depth)])
	for spec in [["Posts",posts],["Shelves",boards]]:
		var mesh=BoxMesh.new(); mesh.size=Vector3.ONE; mesh.material=metal
		var multi=MultiMesh.new(); multi.transform_format=MultiMesh.TRANSFORM_3D; multi.mesh=mesh; multi.instance_count=spec[1].size()
		var visual=MultiMeshInstance3D.new(); visual.name=name+spec[0]; visual.multimesh=multi; visual.position=center; addition.add_child(visual)
		var body=StaticBody3D.new(); body.name=name+spec[0]+"Collision"; body.position=center; addition.add_child(body)
		for i in spec[1].size():
			var row=spec[1][i]; multi.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(row[1]),row[0]))
			var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=row[1]; shape.position=row[0]; body.add_child(shape)
func door(parent: Node,name: String,index: int,z: float):
	var group=move(parent,[name],Vector3(-47,FLOOR+.002,z))
	var mesh=group.get_child(0); var b=bounds([mesh]); var pose=Frame.relative(map,mesh)
	var pivot=Node3D.new(); pivot.name="StorageDoor"+str(index); pivot.position=Vector3(-47,FLOOR,b.position.z); addition.add_child(pivot)
	var key="sewer_storage_"+str(index)
	pivot.set_meta("hinge",true); pivot.set_meta("door_key",key); pivot.set_meta("open_angle",PI*.52); pivot.set_meta("world_interactable","door")
	Frame.regroup(mesh,pivot); mesh.transform=Frame.relative(map,pivot).affine_inverse()*pose; placements.erase(str(group.name)); group.free()
	var target=Area3D.new(); target.name="Interact"; target.collision_layer=4; target.collision_mask=0; pivot.add_child(target)
	target.position=b.get_center()-pivot.position
	target.set_meta("campaign_target",key); target.set_meta("title",["工具间 / 开关","备件库 / 开关","物料间 / 开关"][index]); target.set_meta("approach",Vector3(-.9,.04,b.size.z*.5))
	var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=b.size+Vector3(.06,0,.04); target.add_child(shape)
	for body in mesh.find_children("*","PhysicsBody3D",true,false): body.set_meta("campaign_target",key)
	var z0=z-.56; var z1=z+.56
	box("DoorLintel"+str(index),Vector3(-47,FLOOR+3.35,z),Vector3(.2,1.9,1.12),brick)
	return Vector2(z0,z1)
func enclosure(props: Node):
	var top=FLOOR+4.3
	var cap_material=map.get_node("Underground/Serwers_001").get_active_material(1).duplicate()
	cap_material.uv1_triplanar=true; cap_material.uv1_world_triplanar=true; cap_material.uv1_scale=Vector3.ONE*.5
	box("WestTunnelCap",Vector3(-137.65,FLOOR+3.2,-6.75),Vector3(.25,6.5,6.7),cap_material)
	box("NorthTunnelCap",Vector3(0,FLOOR+3.2,-76.55),Vector3(6.7,6.5,.25),cap_material)
	box("WorkshopWestWall",Vector3(-68,FLOOR+2.15,7.25),Vector3(.25,4.3,15.25),brick)
	box("WorkshopEastWall",Vector3(-42,FLOOR+2.15,7.25),Vector3(.25,4.3,15.25),brick)
	box("WorkshopBackWall",Vector3(-55,FLOOR+2.15,14.75),Vector3(26.25,4.3,.25),brick)
	box("WorkshopNorthWest",Vector3(-63.2,FLOOR+2.15,-.25),Vector3(9.6,4.3,.25),brick)
	box("WorkshopNorthEast",Vector3(-46.8,FLOOR+2.15,-.25),Vector3(9.6,4.3,.25),brick)
	box("WorkshopRoof",Vector3(-55,top+.10,7.25),Vector3(26.25,.2,15.25),brick)
	# Close the high original arch above the lower workshop roof, preserving
	# a 4.3m-high doorway rather than leaving a view through the roof edge.
	box("WorkshopEntranceHeader",Vector3(-55,top+1.02,-.25),Vector3(6.4,2.04,.25),brick)
	var start=-.25
	for i in 3:
		var gap=door(props,["door_metal","door_metal_01","door_metal_02"][i],i,[2.2,7.1,12.0][i])
		box("StoreFront"+str(i),Vector3(-47,FLOOR+2.15,(start+gap.x)*.5),Vector3(.2,4.3,gap.x-start),brick); start=gap.y
	box("StoreFrontEnd",Vector3(-47,FLOOR+2.15,(start+14.75)*.5),Vector3(.2,4.3,14.75-start),brick)
	for z in [4.65,9.55]: box("StoreDivider",Vector3(-44.5,FLOOR+2.15,z),Vector3(5,4.3,.2),brick)
	label("地下检修间",Vector3(-55,FLOOR+3.1,.0))
	label("备件 · 工具",Vector3(-55.5,FLOOR+3.6,14.5))

# Keep the full channel open. Only the strips between the toes of the
# through drain and the branch mouths need paving.
func branch_landing(faces):
	var width=BRANCH_CUT-CHANNEL
	for side in [-1,1]:
		var x=side*(CHANNEL+width*.5)
		bank_block("BranchJunctionFloor",Vector3(x,FLOOR-.1,BRANCH_Z),Vector3(width,.2,2*CHANNEL))
		for end in [-1,1]:
			var z=BRANCH_Z+end*HALF_CROSSING
			# Both cut banks used to be open underneath. Meet their sloping
			# noses exactly; the return fills the narrow slot between the walls.
			bank_end(faces,Vector3(0,FLOOR,z),Vector3.RIGHT*side,Vector3.FORWARD*end,OUTER)
			bank_end(faces,Vector3(side*BRANCH_CUT,FLOOR,BRANCH_Z),Vector3.BACK*end,Vector3.LEFT*side,HALF_CROSSING)
			var depth=OUTER-HALF_CROSSING
			bank_block("BankCutFace",Vector3(side*(OUTER+BRANCH_CUT)*.5,(FLOOR+BANK)*.5,z+end*depth*.5),Vector3(BRANCH_CUT-OUTER,BANK-FLOOR,depth))
			bank_steps("BankJunctionStep",x,z,-end,width,STEP_RUN)

func bank_steps(label_text: String,x: float,z: float,direction: int,width: float,depth: float):
	for i in 2:
		var height=(BANK-FLOOR)*(2-i)/3.
		bank_block(label_text,Vector3(x,FLOOR+height*.5,z+direction*depth*(i+.5)),Vector3(width,height,depth))

# The sewer atlas has black waterlines along its top and bottom. Use the
# clean middle of the same concrete at a consistent scale on dry steps.
func bank_block(label_text: String,at: Vector3,size: Vector3):
	var node=box(label_text,at,size,concrete)
	var arrays=node.mesh.surface_get_arrays(0)
	var uv: PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
	for i in uv.size():
		var v: Vector3=arrays[Mesh.ARRAY_VERTEX][i]
		var n: Vector3=arrays[Mesh.ARRAY_NORMAL][i]
		var p=at+v
		if absf(n.y)>.5:
			uv[i]=Vector2(p.x,v.z) if size.x>size.z else Vector2(p.z,v.x)
		else:
			uv[i]=Vector2(p.z if absf(n.x)>.5 else p.x,-v.y)
		uv[i]=uv[i]*.35+Vector2(0,.5)
	arrays[Mesh.ARRAY_TEX_UV]=uv
	var mesh=ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,concrete); node.mesh=mesh

func bank_end(faces,origin: Vector3,axis: Vector3,outward: Vector3,length: float):
	var a=origin+axis*CHANNEL
	var b=origin+axis*length
	var c=b+Vector3.UP*(BANK-FLOOR)
	var d=origin+axis*SHOULDER+Vector3.UP*(BANK-FLOOR)
	if Vector3.UP.cross(axis).dot(outward)>0:
		faces.triangle(a,b,c)
		if length>SHOULDER: faces.triangle(a,c,d)
	else:
		faces.triangle(c,b,a)
		if length>SHOULDER: faces.triangle(d,c,a)

func workshop_landing():
	# The workshop tiles begin at the doorway. Keep the two raised walkways
	# at their navigable length, but end the arch and drain at that first tile.
	const END=2.63693
	var faces=Paving.new()
	for side in [-1,1]:
		var x=-55+side*(OUTER+SHOULDER)*.5
		var width=OUTER-SHOULDER
		bank_block("WorkshopPier",Vector3(x,(BANK+FLOOR)*.5,(END-.25)*.5),Vector3(width,BANK-FLOOR,END+.25))
		bank_steps("WorkshopStep",x,END,1,width,.4)
		box("WorkshopReveal",Vector3(-55+side*(OUTER+3.4)*.5,FLOOR+2.15,-.25),Vector3(3.4-OUTER,4.3,.25),brick)
		bank_end(faces,Vector3(-55,FLOOR,-.25),Vector3.RIGHT*side,Vector3.BACK,SHOULDER)
	faces.build(addition,"WorkshopBankEnds",brick)
func furnish(mine: Node,props: Node):
	retire(mine,["TNT","TNT_01","Detonator","Detonator_M","Cables_Detonator","Fence_03_Door"],"Unrelated mine showroom explosive kit and loose spare gate")
	move(mine,["Locker","Locker_D"],Vector3(-51.2,FLOOR+.002,14.1))
	move(mine,["Locker_01","Locker_D_01"],Vector3(-50,FLOOR+.002,14.1))
	move(mine,["Shelving"],Vector3(-44.2,FLOOR+.002,5.1),PI)
	move(mine,["Wagon","Gravel_R"],Vector3(-65.5,FLOOR+.002,2.7))
	move(mine,["Generator"],Vector3(-59.7,FLOOR+.002,9.8))
	move(mine,["Petrol_Can"],Vector3(-60.8,FLOOR+.002,11.4))
	shelf("WorkBench",Vector3(-60,FLOOR,13.6),2.7,.9,[.86])
	for row in [["Medical_box",-59.2],["Lamp",-60],["Mining_Helmet",-60.8]]: move(mine,[row[0]],Vector3(row[1],FLOOR+.862,13.6))
	move(mine,["Beak"],Vector3(-60.8,FLOOR+.25,14.48),PI/2)
	move(mine,["Shovel"],Vector3(-59.7,FLOOR+.25,14.48),PI/2)
	move(mine,["Farol","Farol_M"],Vector3(-58.8,FLOOR+.862,13.6))
	move(mine,["Cables","Cables_01"],Vector3(-67.5,FLOOR+1.2,3.5),0,PI/2)
	for x in [-60.8,-59.7]: box("ToolWallBracket",Vector3(x,FLOOR+1.2,14.55),Vector3(.18,.08,.15),metal,false)
	box("CableWallHook",Vector3(-67.72,FLOOR+3.46,3.5),Vector3(.3,.08,.18),metal,false)
	var barrels=["Barrel","Barrel_01","Barrel_02","Barrel_03","Barrel_001","Barrel_01_001"]
	for i in barrels.size(): move(mine,[barrels[i]],Vector3(-44.7+(i%2)*1.5,FLOOR+.002,.9+floori(i/2.0)*1.35))
	for i in 4: move(mine,[["Box_Wood","Box_Wood_01","Box_Wood_02","Box_Wood_03"][i]],Vector3(-44.7+(i%2)*1.6,FLOOR+.002,10.5+floori(i/2.0)*2.3))
	move(mine,["Box"],Vector3(-48.5,FLOOR+.002,13.8)); move(mine,["Tray"],Vector3(-59.5,FLOOR+.002,13.6))
	# A fenced rubble bay gives abandoned excavation pieces a physical context.
	for i in 3: move(mine,[["Fence","Fence_01","Fence_04"][i]],Vector3(-62,FLOOR+.002,[6.9,10.05,12.95][i]),PI/2)
	for i in 2: move(mine,[["Fence_02","Fence_03"][i]],Vector3(-66.3+i*3.15,FLOOR+.002,5.25))
	var rocks=[]
	for node in mine.get_children():
		if str(node.name).begins_with("Rock") or str(node.name).begins_with("Gravel"): rocks.append(str(node.name))
	for i in rocks.size():
		var node=mine.get_node(rocks[i]); var tall=bounds([node]).size.y>1.8
		move(mine,[rocks[i]],Vector3(-66.3+(i%3)*1.25,FLOOR+.002,6.8+floori(i/3.0)*1.3),i*.67,PI/2 if tall else 0,.60 if tall else .85)
	move(mine,["MetalRusted","Tb_R"],Vector3(-65.1,FLOOR+.002,1.0))
	move(props,["debris"],Vector3(0,FLOOR+.002,-74.7))
	var rubble=["debris_01","debris_02","debris_05","debris_03","debris_04","Trash_M_01","Trash_M"]
	for i in rubble.size(): move(props,[rubble[i]],Vector3(-66+(i%2)*2,FLOOR+.002,7.1+floori(i/2.0)*2.0),i*.81,0,.55)
	# Open cartons sit side by side on the pallet, never on fragile flaps.
	# Bags and brick
	# stock stay against walls and leave the storage-room door approaches clear.
	var pallet=move(props,["TB"],Vector3(-44.4,FLOOR+.002,8.2))
	var pallet_top=bounds(pallet.get_children()).end.y+.002
	move(props,["Box_T_03"],Vector3(-44.4,pallet_top,7.835))
	move(props,["Box_T_02"],Vector3(-44.4,pallet_top,8.636))
	move(props,["Box_T"],Vector3(-42.8,FLOOR+.002,6.2))
	move(props,["Box_T_01"],Vector3(-42.8,FLOOR+.002,7.0))
	move(props,["Garbage_bag"],Vector3(-45.8,FLOOR+.002,5.5))
	move(props,["Garbage_bag_001"],Vector3(-45.8,FLOOR+.002,6.25))
	move(props,["Tire"],Vector3(-43,FLOOR+.002,13.9))
	var bricks=move(props,["Bricks"],Vector3(-44.3,FLOOR+.002,14.0))
	move(props,["Brick"],Vector3(-44.3,bounds(bricks.get_children()).end.y+.002,14.0))
	# Small litter rests on the surveyed elevated bank, not inside its mesh.
	for i in 14:
		var name="Trash" if i==0 else "Trash_%03d"%i
		var item=move(props,[name],Vector3(2.2+(i%3)*.12,BANK+.002,[-64.0,-47.0,-37.0][i%3]+floori(i/3.0)*.32),i*.71)
		for body in item.find_children("*","PhysicsBody3D",true,false): body.free()
func pipes(props: Node):
	var original=props.get_node("Pipe_004")
	var source_pose=Frame.relative(map,original); var b=source_pose*original.get_aabb()
	var rotation=Basis(Vector3.UP,PI/2)
	var template=Transform3D(rotation,Vector3.ZERO)*Transform3D(Basis.IDENTITY,-b.get_center())*source_pose
	# Fit the flanges to the same 2 m pitch as their collision boxes.
	template=Transform3D(Basis.from_scale(Vector3(1,1,2./b.size.x)),Vector3.ZERO)*template
	var multi=MultiMesh.new(); multi.transform_format=MultiMesh.TRANSFORM_3D; multi.mesh=original.mesh
	var centers=[]
	for z in range(-71,-32,2): centers.append(Vector3(2.78,BANK+1.45,z))
	for z in range(-21,-15,2): centers.append(Vector3(2.78,BANK+1.45,z))
	multi.instance_count=centers.size()
	var visual=MultiMeshInstance3D.new(); visual.name="ConnectedWallPipe"; visual.multimesh=multi; addition.add_child(visual)
	for i in centers.size():
		var pose=template; pose.origin+=centers[i]; multi.set_instance_transform(i,pose)
		var body=StaticBody3D.new(); body.name="WallPipeCollision"; body.position=centers[i]; addition.add_child(body)
		body.set_meta("pipe_station",centers[i].z)
		var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=Vector3(.40,.40,2.0); body.add_child(shape)
		# The spring wall is at X=3.301, not the edge of the raised bank.
		var bracket=box("PipeBracket",centers[i]+Vector3(.325,0,0),Vector3(.45,.07,.09),metal,false)
		bracket.set_meta("pipe_station",centers[i].z)
	var hardware=load(HARDWARE).instantiate(); addition.add_child(hardware)
	for i in 2:
		var valve=hardware.get_node(["HatchDoorValve","HatchDoorValve2"][i]); var pose=valve.transform
		valve.transform=Transform3D(Basis(Vector3.FORWARD,PI/2),Vector3(2.51,BANK+1.45,[-57,-39][i]))*pose
	hardware.get_node("PortHole").transform=Transform3D(Basis.IDENTITY,Vector3(-67.85,FLOOR+1.8,2))*hardware.get_node("PortHole").transform
	# The extracted porthole is a frame. Give its inspection hatch a solid
	# inset cover, rather than exposing the concrete wall through the ring.
	var cover=MeshInstance3D.new(); cover.name="InspectionCover"
	var disk=CylinderMesh.new(); disk.top_radius=.475; disk.bottom_radius=.475; disk.height=.095; disk.radial_segments=16; disk.material=metal
	cover.mesh=disk; cover.position=Vector3(-67.83,FLOOR+1.8,2); cover.rotation.z=PI/2; addition.add_child(cover)
	# Keep the remaining genuine fittings as sorted spares on supported shelves.
	shelf("PipeSpares",Vector3(-55.5,FLOOR,14.15),5.4,.72,[.20,1.35,2.50])
	var x=-58.0; var level=0
	var names=[]
	for node in props.get_children():
		if str(node.name).begins_with("Pipe"): names.append(str(node.name))
	for name in names:
		var width=bounds([props.get_node(name)]).size.x
		if x+width> -53: level+=1; x=-58.0
		move(props,[name],Vector3(x+width*.5,FLOOR+.202+level*1.15,14.15)); x+=width+.12
func build(world: Node3D):
	map=world; addition=Node3D.new(); addition.name="SewerRefinement"; map.get_node("Underground").add_child(addition)
	brick=map.get_node("Underground/Serwers_001").get_active_material(0).duplicate(); brick.uv1_triplanar=true; brick.uv1_world_triplanar=true; brick.uv1_scale=Vector3.ONE*.5
	metal=StandardMaterial3D.new(); metal.albedo_color=Color("556562"); metal.roughness=.85
	var props=map.get_node("Underground/SewerProps"); var mine=map.get_node("Underground/MineWorkshop/CompleteMineAssets")
	var faces=Paving.new()
	concrete=map.get_node("Underground/Serwers_001").get_active_material(0)
	enclosure(props); branch_landing(faces); pipes(props); furnish(mine,props)
	# Cached pipe cuts are keyed to their sibling order in the source kit.
	faces.build(addition,"BranchBankEnds",brick)
	workshop_landing()
	for x in [-63.0,-55.0,-46.0]:
		var lamp=OmniLight3D.new(); lamp.name="WorkshopLight"; lamp.position=Vector3(x,FLOOR+3.85,7); lamp.light_color=Color("dfcda1"); lamp.light_energy=.85; lamp.omni_range=9; lamp.shadow_enabled=false; addition.add_child(lamp)
		box("CeilingFixture",Vector3(x,FLOOR+4.242,7),Vector3(.7,.12,.3),metal,false)
	map.set_meta("sewer_layout_revision",1); map.set_meta("sewer_layout",{"removed":removed,"placements":placements,"workshop_floor":FLOOR,"bank_floor":BANK,"door_count":3,"unplaced_mine":mine.get_child_count(),"unplaced_sewer_props":props.get_child_count()})
static func apply(world: Node3D):
	if world.get_meta("layout_revision","")!="huaiyin-v6" or world.has_meta("sewer_layout_revision"): return
	var builder=new(); builder.build(world)
static func prepare_navigation(world: Node3D):
	if world.get_meta("layout_revision","")!="huaiyin-v6": return
	var region=world.get_node_or_null("Navigation")
	if region and ResourceLoader.exists(NAVIGATION): region.navigation_mesh=load(NAVIGATION)
static func seat_crossing(region: NavigationRegion3D):
	# The last district bake still has the narrower drain and longer treads.
	# Keep polygon connectivity and the normal clearance above the substrate.
	if region.navigation_mesh.has_meta("branch_grades"): return
	var nav=region.navigation_mesh.duplicate()
	var points=nav.vertices
	for i in points.size():
		var p=points[i]
		var x=absf(p.x); var z=absf(p.z-BRANCH_Z)
		if p.y<FLOOR or p.y>BANK+.1 or x>3.3 or z>HALF_CROSSING: continue
		var height=FLOOR
		if x>CHANNEL and z>CHANNEL:
			if x>BRANCH_CUT:
				height=lerpf(FLOOR,BANK,clampf(inverse_lerp(CHANNEL,SHOULDER,z),0.,1.))
			else:
				height=lerpf(FLOOR,BANK,1./3. if z<CHANNEL+STEP_RUN else 2./3.)
		p.y=height+.06; points[i]=p
	nav.vertices=points; nav.set_meta("branch_grades",true)
	region.navigation_mesh=nav
static func connect_navigation(world: Node3D):
	if not world.has_meta("sewer_layout_revision"): return
	var region=world.get_node("Navigation"); var addition=world.get_node("Underground/SewerRefinement")
	seat_crossing(region)
	for i in 3:
		var pivot=addition.get_node("StorageDoor"+str(i))
		if pivot.has_meta("passage_link"): continue
		var link=NavigationLink3D.new(); link.name="StoragePassage"+str(i); link.enabled=false; link.bidirectional=true
		addition.add_child(link); link.set_navigation_map(region.neighborhood_map)
		var center=Vector3(-47,FLOOR+.08,[2.2,7.1,12.0][i])
		link.start_position=center+Vector3.LEFT*.85; link.end_position=center+Vector3.RIGHT*.85
		pivot.set_meta("passage_link",pivot.get_path_to(link))
