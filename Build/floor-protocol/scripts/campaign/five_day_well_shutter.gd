extends RefCounted
## Uses the imported solid steel leaf and the original cabin opening.
## The articulated leaves disappear into a real overhead receiver, not the garden.
const WIDTH=.86
const RISE=1.97
const SLAT_COUNT=21
const PITCH=RISE/SLAT_COUNT
const PANEL_DEPTH=.033
const TRACK_Z=.455
const CASE_CENTER=Vector3(0,2.105,.333)
const CASE_SIZE=Vector3(.948,.24,.219)
const Cut=preload("res://scripts/campaign/vent_geometry_cut.gd")

var door: AnimatableBody3D
var barrier: CollisionShape3D
var slats: Array[Node3D]=[]
var last_open=-1.0

func construct(builder,leaf: MeshInstance3D) -> AnimatableBody3D:
	door=AnimatableBody3D.new()
	door.name="ManualCabinDoor"; door.sync_to_physics=false; door.collision_layer=1; door.collision_mask=2
	builder.cabin.add_child(door)
	door.position.z=TRACK_Z
	var receiver=CASE_CENTER-Vector3(0,0,TRACK_Z)
	var case_material=StandardMaterial3D.new()
	case_material.albedo_color=Color("#747c7b"); case_material.metallic=.57; case_material.roughness=.46
	var rail_material=StandardMaterial3D.new()
	rail_material.albedo_color=Color("#3d4848"); rail_material.metallic=.50; rail_material.roughness=.55
	panel(door,"SteelRollReceiver",receiver,CASE_SIZE,case_material)
	builder.body_shape(door,receiver,CASE_SIZE)
	# The darker guide track, shoes and sill preserve a full-width, keyed seal.
	for side in [-1,1]:
		panel(door,"JambTrack",Vector3(side*(WIDTH*.5+.008),RISE*.5,-.01),Vector3(.033,RISE,.051),rail_material)
		panel(door,"ReceiverEnd",receiver+Vector3(side*(CASE_SIZE.x*.5-.010),0,.005),Vector3(.02,.237,.218),rail_material)
	panel(door,"BottomSeal",Vector3(0,.005,-.012),Vector3(WIDTH,.010,.038),rail_material)
	panel(door,"UpperFlashing",Vector3(0,2.236,-.006),Vector3(.948,.033,.027),case_material)
	var master: MeshInstance3D=builder.fitted(leaf,door,Vector3(WIDTH,RISE,PANEL_DEPTH),Vector3(-WIDTH*.5,0,-PANEL_DEPTH*.5))
	var enamel=rail_material.duplicate()
	enamel.albedo_color=Color("365559"); enamel.metallic=.31
	var hardware=preload("res://scripts/campaign/field_hardware.gd").new()
	door.add_child(hardware)
	for i in SLAT_COUNT:
		var pivot=Node3D.new()
		pivot.name="LinkedSteelSlat%02d"%i
		door.add_child(pivot)
		var slat: MeshInstance3D=master.duplicate()
		pivot.add_child(slat)
		var y=i*PITCH
		var cut_min=door.to_global(Vector3(-WIDTH*.5-.02,y,-PANEL_DEPTH*.5-.02))
		Cut.cut(builder,slat,AABB(cut_min,Vector3(WIDTH+.04,PITCH,PANEL_DEPTH+.04)),true,false)
		if is_instance_valid(slat):
			slat.position.y-=y+.5*PITCH
			slat.material_override=enamel
		if i in [1,15]:
			hardware.plate(pivot,Vector3(0,0,.018),Vector3(.848,.08,.004),hardware.INK)
			for n in 10:
				hardware.plate(pivot,Vector3((n-4.5)*.082,0,.021),Vector3(.039,.07,.002),hardware.GOLD).rotation.z=-.48
		elif i==14:
			hardware.plate(pivot,Vector3(0,0,.018),Vector3(.635,.08,.005),hardware.INK)
			hardware.print_on(pivot,Vector3(0,0,.023),"07    /    检修专用    ·    限乘 1 人",.039)
		elif i==11:
			# A recessed pull bar travels with a single leaf into the receiver.
			hardware.plate(pivot,Vector3(0,0,.018),Vector3(.364,.08,.005),hardware.INK)
			for x in [-.15,.15]:
				hardware.plate(pivot,Vector3(x,0,.024),Vector3(.032,.07,.014),hardware.TRIM)
			hardware.plate(pivot,Vector3(0,0,.032),Vector3(.305,.022,.012),hardware.GOLD)
		# Each lap is physically visible on the original steel; it closes over
		# the joint instead of turning the shut door into an open grille.
		panel(pivot,"OverlappingHem",Vector3(0,-PITCH*.5+.005,.016),Vector3(WIDTH,.010,.010),rail_material)
		slats.append(pivot)
	master.free()
	barrier=CollisionShape3D.new()
	barrier.name="MovingLinkedSteelCurtain"
	barrier.shape=BoxShape3D.new()
	door.add_child(barrier)
	pose(0.0)
	return door

func panel(parent: Node3D,part_name: String,at: Vector3,size: Vector3,material: Material):
	var panel_mesh=BoxMesh.new(); panel_mesh.size=size; panel_mesh.material=material
	var m=MeshInstance3D.new(); m.name=part_name; m.mesh=panel_mesh; parent.add_child(m); m.position=at

func pose(opening: float):
	var f=clampf(opening,0.0,1.0)
	if is_equal_approx(f,last_open): return
	last_open=f
	var base=f*RISE
	var opening_height=RISE-base
	barrier.disabled=opening_height<.002
	barrier.position.y=base+opening_height*.5
	barrier.shape.size=Vector3(WIDTH,maxf(opening_height,.002),PANEL_DEPTH)
	for i in SLAT_COUNT:
		var slat=slats[i]
		var distance=(i+.5)*PITCH+base
		var excess=maxf(0.0,distance-RISE)
		# Guide the first visible joint tangentially behind the receiver mouth.
		# The rest of the wound section is already inside the steel housing.
		var radius=.10
		var angle=minf(excess/radius,PI*.5)
		slat.visible=excess<radius*PI*.5
		slat.position=Vector3(0,minf(distance,RISE)+radius*sin(angle),radius*(cos(angle)-1.0))
		slat.rotation.x=-angle

func release():
	door=null; barrier=null; slats.clear(); last_open=-1.0

func occupies_sweep(feet: Vector3) -> bool:
	# Original breathing room, centered on the actual guide tracks. The
	# player body is a .27 m radius capsule with 1.74 m total top extent.
	if feet.y>RISE+.025 or feet.y+1.74<-.025: return false
	var beside=maxf(absf(feet.x)-WIDTH*.5,0)
	var before=maxf(absf(feet.z-TRACK_Z)-PANEL_DEPTH*.5,0)
	return Vector2(beside,before).length_squared()<.295*.295
