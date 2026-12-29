extends Node3D
## Local choreography for the real activities. The host still owns all work,
## identity, inventory and nutrition; these poses and props cannot grant care.
const Motion=preload("res://scripts/actor_motion.gd")
const ChartFont=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const Press=preload("res://scripts/campaign/safe07_print.gd")
const Print=preload("res://scripts/campaign/safe07_reception_print.gd")
const CHART_AT=Vector3(6.88,.981,2.74)
const HotPlate=preload("res://scripts/campaign/pass_rail.gd")

class CounterPose extends SkeletonModifier3D:
	var actor: Node3D
	var rig: Skeleton3D
	var joints={}
	var targets={}
	var head_pitch=0.0
	var head_yaw=0.0
	var assigned={}
	var lean=0.
	var approach=1.
	var cradle=false

	func bind(owner: Node3D,source: Skeleton3D):
		actor=owner; rig=source
		for i in rig.get_bone_count():
			var key=Motion.tag(rig.get_bone_name(i))
			if not key.is_empty(): joints[key]=i
		rig.add_child(self)
		active=false
	func pose(index: int) -> Transform3D:
		return rig.global_transform*rig.get_bone_global_pose(index)
	func swing(index: int,child: int,toward: Vector3):
		var old=pose(index)
		var before=(pose(child).origin-old.origin).normalized()
		var after=(toward-old.origin).normalized()
		if before.length_squared()<.9 or after.length_squared()<.9: return
		var parent=rig.get_bone_parent(index)
		var parent_basis=rig.global_basis if parent<0 else pose(parent).basis
		rig.set_bone_pose_rotation(index,(parent_basis.inverse()*Basis(Quaternion(before,after))*old.basis).orthonormalized().get_rotation_quaternion())
	func show_hands(points: Dictionary,pitch: float=0.0,yaw: float=0.0):
		targets=points; head_pitch=pitch; head_yaw=yaw
		lean=0.; approach=1.; cradle=false
		active=not targets.is_empty()
		if not active: assigned.clear()
	func _process_modification_with_delta(_delta: float):
		if not is_instance_valid(actor) or not is_instance_valid(rig): return
		assigned.clear()
		if lean>0. and joints.has_all(["hips","spine"]):
			# Tilt the pelvis and lumbar joint, not the lower limbs. Keep the
			# shoe soles in the same pose as the blend on the way in and out.
			var feet={}
			for thigh in ["left_thigh","right_thigh"]:
				if joints.has(thigh): feet[joints[thigh]]=rig.get_bone_global_pose(joints[thigh])
			var axis=(rig.global_basis.inverse()*actor.global_basis.x).normalized()
			for joint in [joints.hips,joints.spine]:
				var old=rig.get_bone_global_pose(joint)
				old.basis=Basis(axis,lean*(.64 if joint==joints.hips else .36))*old.basis
				rig.set_bone_global_pose(joint,old)
			for thigh in feet: rig.set_bone_global_pose(thigh,feet[thigh])
		var head=int(joints.get("head",-1))
		if head>=0 and (absf(head_pitch)>.001 or absf(head_yaw)>.001):
			var parent=rig.get_bone_parent(head)
			var parent_basis=rig.global_basis if parent<0 else pose(parent).basis
			var offset=Basis(Vector3.UP,head_yaw)*Basis(actor.global_basis.x.normalized(),head_pitch)
			rig.set_bone_pose_rotation(head,(parent_basis.inverse()*offset*pose(head).basis).orthonormalized().get_rotation_quaternion())
		for side in targets:
			var arm=int(joints.get(side+"_arm",-1)); var fore=int(joints.get(side+"_forearm",-1)); var hand=int(joints.get(side+"_hand",-1))
			if mini(arm,mini(fore,hand))<0: continue
			var shoulder=pose(arm).origin; var elbow=pose(fore).origin; var wrist=pose(hand).origin
			var a=shoulder.distance_to(elbow); var b=elbow.distance_to(wrist)
			var target=wrist.lerp(targets[side],approach); var vector=target-shoulder
			if minf(a,b)<.02 or vector.length_squared()<.001: continue
			var direction=vector.normalized()
			var reach=clampf(vector.length(),absf(a-b)+.002,a+b-.002)
			var along=(a*a-b*b+reach*reach)/(2*reach)
			var height=sqrt(maxf(0,a*a-along*along))
			var lateral=signf(actor.to_local(shoulder).x)
			var bias=actor.global_basis.orthonormalized()*Vector3(lateral*.58,-1,-.12)
			var pole=(bias-direction*bias.dot(direction)).normalized()
			swing(arm,fore,shoulder+direction*along+pole*height)
			swing(fore,hand,target)
			assigned[side]=pose(hand).origin.distance_to(target)
			if cradle: edge_of_dish(side,hand,fore)

	# The two palms on Female_03 have slightly different rest rolls.
	# The thumb stays above the rim while the fingers curl under it.
	func edge_of_dish(side: String,hand: int,fore: int):
		var sign_x=1. if side=="left" else -1.
		var normal=Vector3(-(.065528 if sign_x>0 else .0448),0.,-sign_x).normalized()
		var local=Basis(normal,Vector3.UP,normal.cross(Vector3.UP))
		var flat=Basis(Vector3(-sign_x,0,0),Vector3.BACK,Vector3.UP*sign_x)
		var rest=actor.global_basis.orthonormalized()*Basis(Vector3.RIGHT,.21)*flat*Basis(Vector3.UP,-.12*sign_x)*local.inverse()
		var hold=(pose(fore).basis.inverse()*rest).orthonormalized().get_rotation_quaternion()
		rig.set_bone_pose_rotation(hand,rig.get_bone_pose_rotation(hand).slerp(hold,approach))


var chart: Node3D
var chart_sheet: MeshInstance3D
var chart_data: Label3D
var tunic=preload("res://scripts/campaign/canteen_linen.gd").new()
var poses={}
var base={}
var report={}
var medical_key=""

func setup(actors: Dictionary):
	for index in [0,1,2]:
		var actor=actors.get(index)
		if not is_instance_valid(actor): continue
		base[index]=actor.position
		if is_instance_valid(actor.skeleton):
			var hands=CounterPose.new()
			hands.name="Safe07CounterHands"; hands.bind(actor,actor.skeleton); poses[index]=hands
			if index==2: tunic.fit(hands)

static func record_for(view: Dictionary,patient: String) -> Dictionary:
	if patient.is_empty(): return {}
	var f: Dictionary=view.get("five_day",{})
	var arrival: Dictionary=f.get("world",{}).get("evacuation",{})
	var accepted: Dictionary=arrival.get("medical",{})
	var injury: Dictionary=f.get("injury",{})
	var returned=arrival.get("card_return",{})
	if not arrival.get("arrived",false) or not returned.get("returned",false) or returned.get("token","")!=patient: return {}
	if injury.get("token","")!=patient or accepted.get("token","")!=patient or not accepted.get("treated",false): return {}
	if accepted.get("part","")=="" or not accepted.has("time"): return {}
	return accepted

func mesh_box(parent: Node3D,span: Vector3,at: Vector3,tone: Color):
	var model=MeshInstance3D.new()
	var mesh=BoxMesh.new(); mesh.size=span; model.mesh=mesh; model.position=at
	var material=StandardMaterial3D.new(); material.albedo_color=tone; material.roughness=.89
	model.material_override=material; parent.add_child(model)

func ink(parent: Node3D,at: Vector3,scale_px: float) -> Label3D:
	var line=Label3D.new(); line.font=ChartFont; line.font_size=26; line.pixel_size=scale_px
	line.modulate=Color("2b3851"); line.outline_size=0; line.rotation.x=-PI*.5; line.position=at
	parent.add_child(line); return line

func make_chart():
	chart=Node3D.new(); chart.name="Safe07TransferChart"; add_child(chart)
	mesh_box(chart,Vector3(.50,.014,.34),Vector3.ZERO,Color("375889"))
	mesh_box(chart,Vector3(.462,.007,.308),Vector3(0,.011,0),Color("e5dbc0"))
	mesh_box(chart,Vector3(.10,.008,.023),Vector3(0,.016,-.155),Color("b0a895"))
	chart_sheet=Press.face(chart,Vector3(0,.0155,.005),Vector2(.46,.295),Print.FORMS,Print.ROUTINE,Basis(Vector3.RIGHT,-PI*.5),.38)
	chart_data=ink(chart,Vector3(0,.017,.03),.00094)

func sign(actor,form: Node3D,age: float,duration: float):
	var hands=poses.get(0)
	if not is_instance_valid(hands): return
	var t=clampf(age/duration,0,1)
	var forward=smoothstep(0,.26,t)*(1.-smoothstep(.72,.97,t))
	actor.position=base[0]+Vector3(0,0,.41*forward)
	var reach=form.to_global(Vector3(.054,.052,-.133))
	var release=actor.to_global(Vector3(.178,1.186,.366))
	hands.show_hands({
		"left":release.lerp(reach,forward),
		"right":actor.to_global(Vector3(-.22,1.027,.266))
	},.29*forward)

func breakfast(actor):
	var hands=poses.get(2)
	if not is_instance_valid(hands) or not is_instance_valid(actor): return
	actor.position=base[2]+Vector3(.054,0,.171)
	var indicating=1.0 if actor.dialogue_active else .0
	hands.show_hands({
		"left":to_global(Vector3(.263,1.019+.205*indicating,-5.251+.066*indicating)),
		"right":to_global(Vector3(-.136,1.014,-5.277))
	},.093*indicating-.12,.184*indicating)
	hands.lean=.244

func mark_medical(doctor,receiver,record: Dictionary,age: float,duration: float):
	# Set the chart on the actor's side of the real workbench. One hand keeps
	# it steady; the other tracks between the time/part and treatments rows.
	if not is_instance_valid(doctor): return
	if not is_instance_valid(chart): make_chart()
	var key=JSON.stringify(record)
	if medical_key!=key:
		medical_key=key
		Press.change(chart_sheet,Print.FORMS,Print.ROUTINE if record.is_empty() else Print.TRANSFER,.38)
		if record.is_empty(): chart_data.text=""
		else:
			var time=int(record.time)
			chart_data.text="%s · %02d:%02d\n已用：%s"%[record.part,time/60,time%60,"、".join(record.get("used",[]))]
	chart.visible=true
	var ready=smoothstep(.04,.52,age)
	var recover=smoothstep(duration-.57,duration,age)
	var work=ready*(1.0-recover)
	doctor.position=base[1]+Vector3(0,0,.37*work)
	chart.position=CHART_AT+Vector3(0,.32*(1-ready),-.13*(1-ready))
	chart.rotation.x=lerpf(.74,.17,ready)
	var turn=smoothstep(duration*.45,duration*.66,age)
	var hands=poses.get(1)
	if is_instance_valid(hands):
		var row=smoothstep(duration*.21,duration*.49,age)
		var other=chart.to_global(Vector3(-.095+.14*row,.064,-.085+.132*row))
		var bearing=Vector3.BACK
		if is_instance_valid(receiver):
			bearing=doctor.to_local(receiver.global_position)
		bearing.y=0
		var toward=clampf(atan2(bearing.x,bearing.z),-.46,.46)
		# Turn from the chart to the person and gesture toward their side;
		# the worktop physically separates them, so this never poses a touch.
		var indicate=doctor.to_global(Vector3(-.20+.17*toward,1.26,.43))
		hands.show_hands({
			"left":chart.to_global(Vector3(.176,.055,-.056)),
			"right":other.lerp(indicate,turn*(1.0-recover))
		},lerpf(.24,-.16,turn),turn*toward)
	report["medical"]={"record":not record.is_empty(),"chart":"到站常规检查" if record.is_empty() else "转运伤情记录","chart_position":str(chart.position),"patient_attention":turn,"wrist_error":hands.assigned.duplicate() if is_instance_valid(hands) else {}}
func serve(actor,bowl_node: Node3D,slot_at: Vector3,age: float,duration: float):
	if not is_instance_valid(actor) or not is_instance_valid(bowl_node): return
	var t=clampf(age/duration,0.0,1.0)
	# Her hips stay behind the back edge. Follow the selected bowl
	# sideways while carrying, not the now-empty pad where it started.
	bowl_node.position=HotPlate.pass_at(slot_at,t)
	var arrive=smoothstep(.015,.211,t)*(1.-smoothstep(.656,.946,t))
	var grip=HotPlate.pass_at(slot_at,minf(t,.56))
	actor.position=base[2]+Vector3(grip.x*.97,0,.184)*arrive
	var hands=poses.get(2)
	if is_instance_valid(hands):
		var reach=smoothstep(.037,.212,t)*(1.-smoothstep(.566,.773,t))
		if reach>0.:
			var wrist=Vector3(.190+.027*(1.-reach),.043+.14*(1.-reach),-.126)
			var angle=lerpf(.78,1.21,inverse_lerp(-5.326,-5.018,grip.z))*arrive
			hands.show_hands({
				"left":to_global(grip+wrist),
				"right":to_global(grip+Vector3(.003-wrist.x,wrist.y,wrist.z))
			},-.61*angle)
			hands.lean=angle
			hands.approach=reach
			hands.cradle=true
		else: hands.show_hands({})

	report["take"]={"bowl":bowl_node.get_instance_id(),"slot":str(slot_at),"position":str(bowl_node.position),"wrist_error":hands.assigned.duplicate() if is_instance_valid(hands) else {}}

func idle(index: int,actor):
	if is_instance_valid(actor) and base.has(index): actor.position=base[index]
	var pose=poses.get(index)
	if is_instance_valid(pose): pose.show_hands({})
	if index==1:
		if is_instance_valid(chart): chart.hide()
		report.erase("medical")
	elif index==2: report.erase("take")

# Keep the object that the server hands over, including the reflection's
# independent portion. The printed bottom remains part of the bowl.
const FILL_RADIUS=.1224
const FILL_Y=.020
static var rice_mesh: ArrayMesh
static func fill_bowl(bowl: Node3D):
	if rice_mesh==null:
		rice_mesh=preload("res://scripts/campaign/porcelain_kitchen.gd").new().ration(FILL_RADIUS,FILL_Y)
	var food=MeshInstance3D.new()
	food.name="RiceAndStew"
	food.mesh=rice_mesh
	bowl.add_child(food)
