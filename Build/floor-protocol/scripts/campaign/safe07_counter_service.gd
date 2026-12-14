extends Node3D
## Local choreography for the real activities. The host still owns all work,
## identity, inventory and nutrition; these poses and props cannot grant care.
const Motion=preload("res://scripts/actor_motion.gd")
const ChartFont=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const CHART_AT=Vector3(6.88,.981,2.74)
const MEAL_COUNTER=Vector3(0,.988,-4.52)

class CounterPose extends SkeletonModifier3D:
	var actor: Node3D
	var rig: Skeleton3D
	var joints={}
	var targets={}
	var head_pitch=0.0
	var head_yaw=0.0
	var assigned={}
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
		active=not targets.is_empty()
		if not active: assigned.clear()
	func _process_modification_with_delta(_delta: float):
		if not is_instance_valid(actor) or not is_instance_valid(rig): return
		assigned.clear()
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
			var target: Vector3=targets[side]; var vector=target-shoulder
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

var chart: Node3D
var chart_title: Label3D
var chart_data: Label3D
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
	var line=Label3D.new(); line.font=Font; line.font_size=26; line.pixel_size=scale_px
	line.modulate=Color("263f40"); line.outline_size=0; line.rotation.x=-PI*.5; line.position=at
	parent.add_child(line); return line

func make_chart():
	chart=Node3D.new(); chart.name="Safe07TransferChart"; add_child(chart)
	mesh_box(chart,Vector3(.50,.014,.34),Vector3.ZERO,Color("3d5f60"))
	mesh_box(chart,Vector3(.462,.007,.308),Vector3(0,.011,0),Color("e5dbc0"))
	mesh_box(chart,Vector3(.45,.002,.017),Vector3(0,.016,-.101),Color("506f68"))
	mesh_box(chart,Vector3(.10,.008,.023),Vector3(0,.016,-.155),Color("b0a895"))
	chart_title=ink(chart,Vector3(0,.017,-.125),.00127)
	chart_data=ink(chart,Vector3(0,.017,.011),.00094)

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
	actor.position=base[2]+Vector3(.054,0,.388)
	var indicating=1.0 if actor.dialogue_active else .0
	hands.show_hands({
		"left":to_global(Vector3(.263,1.019+.205*indicating,-5.251+.066*indicating)),
		"right":to_global(Vector3(-.136,1.014,-5.277))
	},.093*indicating,.184*indicating)

func mark_medical(doctor,receiver,record: Dictionary,age: float,duration: float):
	# Set the chart on the actor's side of the real workbench. One hand keeps
	# it steady; the other tracks between the time/part and treatments rows.
	if not is_instance_valid(doctor): return
	if not is_instance_valid(chart): make_chart()
	var key=JSON.stringify(record)
	if medical_key!=key or chart_title.text.is_empty():
		medical_key=key
		chart_title.text="到站常规检查" if record.is_empty() else "转运伤情记录"
		if record.is_empty(): chart_data.text="问询情况\n检查 / 留观"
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
	report["medical"]={"record":not record.is_empty(),"chart":chart_title.text,"chart_position":str(chart.position),"patient_attention":turn,"wrist_error":hands.assigned.duplicate() if is_instance_valid(hands) else {}}
func serve(actor,bowl_node: Node3D,slot_at: Vector3,age: float,duration: float):
	if not is_instance_valid(actor) or not is_instance_valid(bowl_node): return
	var t=clampf(age/duration,0.0,1.0)
	# Bend toward the selected original serving, lift, then place it down at
	# the front counter. The other seven bowls stay exactly where they were.
	var forward=smoothstep(.02,.24,t)*(1.0-smoothstep(.78,1.0,t))
	actor.position=base[2]+Vector3(slot_at.x*.86,0,.51)*forward
	# Set the bowl down while it is still within reach, then let the push
	# carry it over the counter surface to the guest's side.
	var toward=smoothstep(.23,.55,t)
	var slide=smoothstep(.52,.91,t)
	var release=Vector3(slot_at.x*.85,.988,-5.17)
	var carried=slot_at.lerp(release,toward)+Vector3.UP*sin(toward*PI)*.155
	bowl_node.position=carried.lerp(MEAL_COUNTER,slide)
	var hands=poses.get(2)
	if is_instance_valid(hands):
		if t>=.10 and t<=.59:
			var reach=smoothstep(.10,.23,t)
			var grip=carried
			hands.show_hands({
				"left":to_global(Vector3(grip.x+.102,grip.y+.03+.15*(1.0-reach),grip.z-.046)),
				"right":to_global(Vector3(grip.x-.102,grip.y+.03+.15*(1.0-reach),grip.z-.046))
			})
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

# The existing CC0 inventory curry supplies only the food pixels. The bowl
# remains the original world mesh and moves through the same one-portion path.
const RiceSheet=preload("res://assets/food/Red_Curry_Rice_Bowl.png")
static var rice_mesh: ArrayMesh
static var rice_material: StandardMaterial3D

static func rice_vertex(tool: SurfaceTool,radius: float,step: int):
	var angle=TAU*float(step)/40.0
	var polar=Vector2(cos(angle),sin(angle))*radius
	# First angled dish in the 96×96-cell atlas. Remap the visible
	# ellipse of the food, not the shaded profile of the source bowl.
	tool.set_uv((Vector2(48,35.5)+polar*Vector2(28.5,9.25))/RiceSheet.get_size())
	tool.set_normal((Vector3.UP+Vector3(polar.x,0,polar.y)*.22).normalized())
	var rise=.019*(1.0-radius*radius)+.006*maxf(0.0,polar.x)*(1.0-radius)
	tool.add_vertex(Vector3(polar.x*.120,.036+rise,polar.y*.120))

static func fill_bowl(bowl: Node3D):
	if rice_mesh==null:
		var tool=SurfaceTool.new(); tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for seg in range(40):
			rice_vertex(tool,0.0,seg); rice_vertex(tool,.33,seg); rice_vertex(tool,.33,seg+1)
			for inner in [.33,.66]:
				var radius=float(inner)
				var edge=minf(1.0,radius+.34)
				rice_vertex(tool,radius,seg); rice_vertex(tool,edge,seg); rice_vertex(tool,edge,seg+1)
				rice_vertex(tool,radius,seg); rice_vertex(tool,edge,seg+1); rice_vertex(tool,radius,seg+1)
		rice_mesh=tool.commit()
		rice_material=StandardMaterial3D.new(); rice_material.albedo_texture=RiceSheet
		rice_material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST; rice_material.roughness=.78
		rice_material.cull_mode=BaseMaterial3D.CULL_DISABLED
	var food=MeshInstance3D.new(); food.name="RiceAndStew"; food.mesh=rice_mesh; food.material_override=rice_material
	bowl.add_child(food)
