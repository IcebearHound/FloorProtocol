extends Node3D
## B01 only. Work between the seated mixer's full set of rotation tracks
## and the conversation modifier. Never replace the shared motion library,
## claim a dialogue joint or turn the actor's interaction anchor.
enum { TRIAGE, BILLING, PHARMACY, DRAW, LAB }
const PERIOD=[7.4,5.65,8.2,6.7,9.1]
const OFFSET=[1.89,.05,4.1,2.06,.48]
# In each fitted wrist's local plane: normal to the hand skin (X,Z).
# Left, then right. Even the two lab coats have different bind rolls.
const PADS=[
	[Vector2(-.418,.908),Vector2(.479,.878)],
	[Vector2(-.058,.998),Vector2(.035,.999)],
	[Vector2(-.118,-.993),Vector2(-.105,.994)],
	[Vector2(-.388,-.922),Vector2(-.367,.93)],
	[Vector2(.05,.999),Vector2(.061,-.998)]
]
# The two readers have rigid thumbs on their single-chain hands.
# Pinch the trim between the thumb and the four fingertips by rolling
# the wrist. Fitted on the garment surface (not the old FBX mitt).
# Each entry: offset from the paper edge, finger axis, palm normal,
# in page coordinates mirrored for the right hand. +Z faces the public.
const RX_GRIP=[
	[Vector3(.0443,-.077,.03912),Vector3(-.88426,.43898,.15932),Vector3(-.31573,-.31061,-.89657)],
	[Vector3(.0355,-.069,.03928),Vector3(-.88426,.43898,.15932),Vector3(-.31573,-.31061,-.89657)]
]
const LAB_GRIP=[
	[Vector3(.0494,-.074,.05193),Vector3(-.78329,.62158,.01),Vector3(-.29470,-.35711,-.88635)],
	[Vector3(.0515,-.071,.04972),Vector3(-.78270,.62111,-.03999),Vector3(-.24595,-.36768,-.89684)]
]
var actor
var rig: Skeleton3D
var station: Area3D
var job: int
var bones={}
var arms=[]
var slip: MeshInstance3D
var desk: Transform3D
var facing: Basis
var last_clock=-1.
var attention=0.
var work_time=0.

func bind(avatar,window: Area3D,role: int,map: Node3D):
	name="ClinicDeskWork"
	actor=avatar
	rig=avatar.skeleton
	station=window
	job=role
	actor.add_child(self)
	facing=actor.global_basis.orthonormalized()
	# +Z points at the public, +X at the terminal. The pivot is level
	# with the laminate, directly over the seat, not at the glass.
	desk=Transform3D(facing,actor.global_position)
	desk.origin.y=station.get_parent().global_position.y+(.905 if job in [DRAW,LAB] else 1.048)
	for i in rig.get_bone_count():
		var tag=actor.Motion.tag(rig.get_bone_name(i))
		if tag!="": bones[tag]=i
	for i in 2:
		var side="left_" if i==0 else "right_"
		var pair: Vector2=PADS[job][i]
		var pad=Vector3(pair.x,0,pair.y).normalized()
		arms.append({"upper":bones[side+"arm"],"lower":bones[side+"forearm"],"hand":bones[side+"hand"],
			"pad":pad,"inverse":Basis(pad,Vector3.UP,pad.cross(Vector3.UP)).transposed()})
	if job in [TRIAGE,PHARMACY,LAB]: make_slip(map)
	# No independent process. A hidden/sleeping avatar pauses its own
	# mixer; when the clip resumes, the original seated tracks run first.
	actor.animation.mixer_applied.connect(work)

func make_slip(map: Node3D):
	# A file from the existing paper atlas, not a sale, receipt or target.
	var sheet=QuadMesh.new()
	if job==TRIAGE:
		var paper=StandardMaterial3D.new()
		sheet.size=Vector2(.172,.217)
		paper.albedo_texture=preload("res://assets/neighborhood_life/effects.png")
		paper.uv1_scale=Vector3(.317,.317,1.)
		paper.uv1_offset=Vector3(.008,.008,0.)
		paper.cull_mode=BaseMaterial3D.CULL_DISABLED
		paper.roughness=.84
		sheet.material=paper
	else:
		var form=ShaderMaterial.new()
		form.shader=preload("res://shaders/clinic_work_copy.gdshader")
		form.set_shader_parameter("forms",preload("res://assets/neighborhood_life/clinic_forms.png"))
		form.set_shader_parameter("prescription",job==PHARMACY)
		sheet.size=Vector2(.232,.193) if job==PHARMACY else Vector2(.309,.153)
		sheet.material=form
	slip=MeshInstance3D.new()
	slip.name="WorkCopy"
	slip.mesh=sheet
	slip.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	slip.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	slip.set_meta("gameplay_dynamic",true)
	slip.hide()
	add_child(slip)
	var refits=map.get_meta("thermal_refits",[])
	refits.append(slip)
	map.set_meta("thermal_refits",refits)

func pose(joint: int) -> Transform3D:
	return rig.global_transform*rig.get_bone_global_pose(joint)

func orient(joint: int,axes: Basis):
	var parent=pose(rig.get_bone_parent(joint)).basis
	rig.set_bone_pose_rotation(joint,(parent.inverse()*axes).orthonormalized().get_rotation_quaternion())

func swing(joint: int,child: int,toward: Vector3):
	var old=pose(joint)
	var was=(pose(child).origin-old.origin).normalized()
	var aim=(toward-old.origin).normalized()
	orient(joint,Basis(Quaternion(was,aim))*old.basis.orthonormalized())

# Two rigid links, elbow outside the ribs and behind the working edge.
# Roll the forearm toward the support plane before seating the hand.
func arm(i: int,wrist: Vector3,along: Vector3,normal: Vector3=Vector3.DOWN):
	var link=arms[i]
	var goal=desk*wrist
	var start=pose(link.upper).origin
	var middle=pose(link.lower).origin
	var a=start.distance_to(middle)
	var b=middle.distance_to(pose(link.hand).origin)
	var line=goal-start
	var distance=clampf(line.length(),absf(a-b)+.002,a+b-.002)
	var dir=line.normalized()
	var run=(a*a-b*b+distance*distance)/(2.*distance)
	var pole=desk.basis*Vector3(.83 if i==0 else -.83,-.84,-.27)
	var lift=pole.slide(dir).normalized()*sqrt(maxf(0.,a*a-run*run))
	swing(link.upper,link.lower,start+dir*run+lift)
	swing(link.lower,link.hand,goal)
	var fore=pose(link.lower)
	var palm=pose(link.hand)
	var axis=(palm.origin-fore.origin).normalized()
	var fingers=desk.basis*along.normalized()
	var pad=(desk.basis*normal).slide(fingers).normalized()
	var axes=Basis(pad,fingers,pad.cross(fingers))*link.inverse
	if job in [PHARMACY,LAB,BILLING]:
		# Skin at the thumb web and wrist is blended with the forearm.
		# Transport its neutral frame to the solved elbow line instead
		# of inheriting a changing twist from the seated animation.
		var rest=rig.get_bone_rest(link.hand)
		var lower=axes*rest.basis.orthonormalized().transposed()
		var align=Quaternion((lower*rest.origin).normalized(),axis)
		var twist=-.4 if job==LAB and i==0 else 0.
		orient(link.lower,Basis(axis,twist)*Basis(align)*lower)
	else:
		var before=palm.basis.orthonormalized()*link.pad
		var roll=before.slide(axis).signed_angle_to(pad.slide(axis),axis)
		orient(link.lower,Basis(axis,.59*roll)*fore.basis.orthonormalized())
	orient(link.hand,axes)

func posture(lean: float,yaw: float,pitch: float,cant: float):
	var weight=1.-attention
	var base=actor.global_basis.orthonormalized()
	var body=desk.basis.slerp(facing,attention)
	var offset=body*Basis.from_euler(Vector3(lean,yaw*.35,cant)*weight)*base.inverse()
	orient(bones.spine,offset*pose(bones.spine).basis.orthonormalized())
	var look=body*Basis.from_euler(Vector3(pitch-lean,yaw*.65,-cant*.65)*weight)*body.inverse()
	var throat=Basis.IDENTITY.slerp(look,.32)
	orient(bones.neck,throat*pose(bones.neck).basis.orthonormalized())
	orient(bones.head,look*throat.inverse()*pose(bones.head).basis.orthonormalized())

func interval(t: float,a: float,b: float,c: float,d: float) -> float:
	return smoothstep(a,b,t)*(1.-smoothstep(c,d,t))

func paperwork(t: float,u: float):
	# 01 scans the intake form, then lifts her eyes to the line. 03 checks
	# a smaller print field against the shelf; the medicine tray is out
	# of arm's reach and never moves.
	var intake=job==TRIAGE
	var read=interval(u,.05,.18,.61,.78)
	var scan=sin(t*2.69)*read
	var side=-1. if intake else 1.
	var yaw=side*(.34-.18*read)+.075*scan
	var pitch=(.135 if intake else .24)+(.53 if intake else .406)*read
	posture(.069+.082*read,yaw,pitch,side*.048)
	var height=read*(1.-attention)
	var center=Vector3(side*(.045+.029*height),.159+.056*height,.257+.018*height)
	var angle=.82-.26*height
	if not intake:
		# Chen sits 225 mm lower than the two reception clerks. Keep
		# both corners below her chin, lowering the copy to her lap to talk.
		center=Vector3(.079+.014*scan,-.015+.041*height-.084*attention,.291+.018*height)
		angle=.891+.316*attention
	var page=Transform3D(Basis.from_euler(Vector3(angle,.19*side,.071*scan)),center)
	if not intake:
		pinch(page,RX_GRIP)
		return
	slip.global_transform=desk*page
	slip.show()
	for i in 2:
		var s=1. if i==0 else -1.
		var edge=page*Vector3(s*.084,-.043+s*.014*scan,0.)
		var fingers=page.basis*Vector3(-s*.4,.91,0).normalized()
		arm(i,edge-fingers*.096+page.basis.z*.033,fingers,-page.basis.z)

func pinch(page: Transform3D,grip: Array):
	slip.global_transform=desk*page
	slip.show()
	for i in 2:
		var mirror=Vector3(1. if i==0 else -1.,1.,1.)
		var wrist=Vector3.RIGHT*slip.mesh.size.x*.5+grip[i][0]
		arm(i,page*(mirror*wrist),page.basis*(mirror*grip[i][1]),page.basis*(mirror*grip[i][2]))

func key_cycle() -> float:
	# Four full alternations. Begin and end over the same left key
	# so a pause does not drag a pressed fingertip across the gaps.
	var u=fposmod((work_time+OFFSET[BILLING])/PERIOD[BILLING],1.)
	return 4.*clampf((u-.09)/.42,0.,1.)

func keyboard(u: float):
	var check_list=interval(u,.54,.68,.81,.94)
	var keys=interval(u,.015,.09,.51,.62)
	var type_in=keys*(1.-attention)
	var tilt=.398+.231*keys+.18*check_list
	posture(.138+.043*keys,.53-.451*keys-.961*check_list,tilt,-.018-.055*check_list)
	# Roll the thumbs clear of the cushion. In this frame the fitted
	# 37 garment has a 65.4 mm pad drop and a 40 mm heel drop, not
	# the profile of the removed PSX hand. Caps 31.5, rest 57.5 mm.
	var cycle=key_cycle()
	for i in 2:
		var beat=cycle+.25+.5*i
		var phase=fposmod(beat,1.)
		var press=interval(phase,.035,.128,.38,.53)
		var shift=smoothstep(.54,.94,phase)
		if floori(beat)%2: shift=1.-shift
		# Settle over distinct home keys while reading or speaking.
		shift=lerpf(float(i),shift,type_in)
		var x=lerpf(.1454,.1206,shift) if i==0 else lerpf(-.0769,-.0981,shift)
		var side=-1. if i==0 else 1.
		var lift=lerpf(.016,.054*(1.-press),type_in)
		var dip=(.0685 if i==0 else .008)-lift
		var aim=Basis(Vector3.UP,side*.048)*Basis(Vector3.RIGHT,dip)*Basis(Vector3.BACK,side*.26)
		arm(i,Vector3(x,.0973-.025*lift,.2365),aim.z,-aim.y)

func diagnostics(t: float,u: float):
	if job==DRAW:
		# Right fingers track rows on the chart. Stop short of the vial
		# and keep the green arm support free for the visitor.
		var row=interval(u,.08,.23,.59,.78)
		var line=.5+.5*sin(t*3.28)
		posture(.115+.092*row,-.104-.51*row,.34+.34*row,.048*row)
		# Trace the register itself, not the pen along its left margin.
		# The 25 garment drops 85 mm to the register, 84.4 to the
		# laminate under the other hand. Both fingers stay inside the lip.
		var pivot=Basis(Vector3.UP,-.52)*Basis(Vector3.RIGHT,.165)
		arm(1,Vector3(-.311-.015*row,.0985,.285+.053*line),pivot.z)
		var rest=Basis(Vector3.UP,-.236)*Basis(Vector3.RIGHT,.164)
		arm(0,Vector3(.136,.085,.271+.03*row),rest.z)
	else:
		# Compare the printed result with the screen. Keep the wide
		# sheet in the technician's hands behind the public arm support.
		var monitor=interval(u,.31,.43,.82,.96)
		var turn=cos(2.05*t)
		posture(.113+.058*monitor,.083+.541*monitor,.613-.258*monitor,-.057)
		# Keep the near cuff behind the worktop (rear edge at Z .332)
		# even on the low, monitor-side beat of a conversation.
		var center=Vector3(.018+.021*turn,.206-.023*monitor-.018*attention,.283-.014*turn)
		var pitch=.616+.13*monitor+.055*turn
		pinch(Transform3D(Basis.from_euler(Vector3(pitch,.105+.08*turn,-.052)),center),LAB_GRIP)

func work():
	if not actor.is_inside_tree() or actor.animation_sleeping: return
	var camera=get_viewport().get_camera_3d()
	if (not camera or camera.global_position.distance_squared_to(desk.origin)>121.
			or absf(camera.global_position.y-desk.origin.y)>2.75
			or not station.collision_layer or not actor.is_visible_in_tree()
			or actor.action!="" or actor.moving or actor.animation.current_animation!="motion/seated"):
		if slip: slip.hide()
		return
	var dt=clampf(actor.clock-last_clock,0.,.1) if last_clock>=0. else 0.
	last_clock=actor.clock
	if actor.dialogue_active: facing=actor.global_basis.orthonormalized()
	attention=move_toward(attention,1. if actor.dialogue_active else 0.,dt*(3.25 if actor.dialogue_active else 1.91))
	# The original conversation owns voice, eyes and final head pose. Stop
	# advancing business on the first word; ease back to the interrupted row.
	work_time+=dt*(1.-attention)
	var t=work_time+OFFSET[job]
	var u=fposmod(t/PERIOD[job],1.)
	match job:
		TRIAGE,PHARMACY: paperwork(t,u)
		BILLING: keyboard(u)
		DRAW,LAB: diagnostics(t,u)
