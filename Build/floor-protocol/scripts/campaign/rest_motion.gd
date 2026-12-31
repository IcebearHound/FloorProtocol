extends RefCounted
## An occupied chair or bed owns the pose, not the generic seated clip used
## by vehicles and NPCs. Everything here is in metres and +Z is the cast's
## forward direction (the opposite of the player's camera).
const Style=preload("res://scripts/style_motion.gd")
var bed: bool
var low_seat=false
var ward: bool
var dining: bool
var pull=Vector3.ZERO
var chair_mesh: Node3D
var chair_home: Vector3
var start: Vector3
var from_yaw: float
var turn: float
var axis: Basis
var anchor: Vector3
var edge: Vector3
var pillow: Vector3
var floor_y: float
var surface: float
var seat_yaw: float
var entry_side: float
var middle=false
var hip: Vector3
var forward: Basis
var age: float
var sit: float
var pivot: float
var lie: float
var reading=0.
var phone: Node3D
var phone_basis=Basis.IDENTITY
var phone_at=Vector3.ZERO
var lean: float
var rig_id=0
var bones={}
var rest={}
var rotations={}
var pelvis=Vector3(0,1.03,0)
var torso=.59
var padding=0.

func _init(origin: Vector3,initial_front: Vector3,item: Dictionary,lane: float=INF):
	start=origin
	from_yaw=atan2(initial_front.x,initial_front.z)
	bed=item.bed
	low_seat=item.has("floor_pad")
	ward=item.key=="ward"
	turn=item.yaw if bed else item.yaw+PI
	axis=Basis(Vector3.UP,turn)
	var point: Vector3=item.point
	entry_side=-1. if axis.x.dot(start-point)<0. else 1.
	seat_yaw=turn
	if bed:
		# Cloth height below the interaction anchor, pillow spacing and
		# distance from the centre to the nape. See PrintedCotton / WardLinen.
		var fit=Vector3(.14,.432,.803)
		if item.key.ends_with("bed_02"): fit=Vector3(.18,.335,.81)
		if item.key.ends_with("bed_03"): fit=Vector3(.242,.38,.856)
		if ward: fit=Vector3(.12,0,.715)
		var width=.52 if ward else .5*item.bounds.size.dot(axis.x.abs())
		middle=lane==0. and not ward
		if is_finite(lane) and lane!=0.: entry_side=signf(lane)
		anchor=point+axis.x*(lane if is_finite(lane) else entry_side*fit.y)
		surface=point.y-fit.x
		pillow=anchor-axis.z*fit.z
		pillow.y=surface+.21
		seat_yaw+=entry_side*PI*.5
		edge=point+axis.x*entry_side*(width-.155)-axis.z*.055
		floor_y=point.y-(.82 if ward else .92)
	else:
		var chair=int(item.key.get_slice("Chair_",1)) if "Chair_" in item.key else 0
		dining=chair in [1,2,3,4]
		var sofa="Armchair_" in item.key
		floor_y=point.y-(.15 if sofa else .18)
		# The two sofas share a rug but not a cushion height. The dining
		# chairs use the upholstered TeaRoom seat, not its hidden proxy.
		if low_seat: surface=floor_y+float(item.floor_pad)
		elif sofa: surface=point.y+(.358 if "Armchair_15" in item.key else .328)
		elif dining: surface=point.y+.44
		else: surface=point.y+(.355 if chair==11 else .264)
		edge=point
		if dining or chair==11: pull=-axis.z*(.39 if dining else .31)
	edge.y=surface+.139

func pull_chair(map: Node3D,key: String):
	if pull==Vector3.ZERO: return
	var name=key.trim_prefix("furniture_a02_")
	chair_mesh=map.get_node_or_null(("Buildings/HouseA/Pulled" if dining else "Buildings/A02/")+name)
	if is_instance_valid(chair_mesh):
		chair_home=chair_mesh.global_position
		edge+=pull

func return_chair():
	if is_instance_valid(chair_mesh):
		chair_mesh.global_position=chair_home
		chair_mesh=null

func fit_rig(e):
	var rig=e.rig
	rig_id=rig.get_instance_id()
	# Reuse the cast's fitted sleeve clearance for thick uniforms.
	padding=smoothstep(.07,.23,e.actor.Motion.arm_clearance(e.actor.appearance))
	bones.clear(); rest.clear(); rotations.clear()
	var model=e.actor.model
	var frame: Transform3D=model.get_meta("equipment_rest_transform",model.transform)
	if rig!=model: frame=frame*e.actor.Motion.local_transform(rig,model)
	for i in rig.get_bone_count():
		var tag=e.actor.Motion.tag(rig.get_bone_name(i))
		if tag.is_empty(): continue
		bones[tag]=i
		rest[i]=frame*rig.get_bone_global_rest(i)
		rotations[i]=rig.get_bone_rest(i).basis.orthonormalized().get_rotation_quaternion()
	if bones.has("hips") and bones.has("head"):
		pelvis=rest[bones.hips].origin
		torso=rest[bones.head].origin.y-pelvis.y

func pose(p,t: float,waiting: float=0.):
	if is_instance_valid(p.equipment) and p.equipment.rig.get_instance_id()!=rig_id: fit_rig(p.equipment)
	age=maxf(0.,t)
	var step=smoothstep(0.,.48,age)
	sit=smoothstep(.28,.83,age)
	pivot=smoothstep(.8,1.65,age) if bed else 0.
	reading=waiting*smoothstep(1.12,2.02,age)
	if reading>0.:
		var c=p.game.campaign
		if not is_instance_valid(c) or not c.phone_power.carried(p.peer_id) or c.phone_power.level_for(p.peer_id)<=0.: reading=0.
	lie=smoothstep(.97,1.97,age)*(1.-.096*reading) if bed else 0.
	# Plant before loading the seat. The chest leads the descent and then
	# settles back; on a bed the pelvis turns before the shoulders lower.
	var stance=edge+Basis(Vector3.UP,seat_yaw).z*(.35 if bed else .41)
	if low_seat and surface==floor_y: stance=start
	if is_instance_valid(chair_mesh):
		chair_mesh.global_position=chair_home+pull*smoothstep(.01,.44,age)
		stance=edge+axis.x*entry_side*.28+axis.z*.09
	stance.y=floor_y
	hip=(start.lerp(stance,step)+Vector3.UP*pelvis.y).lerp(edge,sit)
	hip.y-=.011*sin(sit*PI)
	var heading=lerp_angle(from_yaw,seat_yaw,step)
	if bed:
		var across=smoothstep(.78,1.54,age)
		var finish=pillow+axis.z*torso
		finish.y=surface+.112
		hip=hip.lerp(finish,across)
		heading-=entry_side*PI*.5*pivot
	lean=.34*sin(sit*PI)+.065*sit
	if low_seat:
		# Load the good hand, then let the shoulders settle into the roll.
		lean=.42*sin(sit*PI)+(.115 if surface==floor_y else -.097)*sit
	forward=Basis(Vector3.UP,heading)
	var body=forward*Basis(Vector3.RIGHT,-PI*.5*lie)
	var root=hip-body*pelvis
	if ward: root=root.lerp(anchor+axis.z*.88,lie)
	p.avatar.global_transform=Transform3D(body,root)
	p.avatar.moving=false
	p.avatar.locomotion="sleep" if bed and age>.94 and waiting<.15 else "seated"
	p.avatar.set_meta("sleep_pose",bed)
	if is_instance_valid(p.equipment): p.equipment.rest_motion=self
	if reading>0. or is_instance_valid(phone): hold_phone(p,body)

func put_away():
	if is_instance_valid(phone):
		phone.hide()
		phone.queue_free()
		phone=null

func hold_phone(p,body: Basis):
	var c=p.game.campaign
	if reading<.07:
		put_away()
		return
	if not is_instance_valid(phone):
		phone=preload("res://scripts/campaign/bedside_phone.gd").new()
		p.avatar.add_child(phone)
		if p.local: c.mesh_layers(phone,4)
	phone.charge(c.phone_power.level_for(p.peer_id))
	phone.set_process(not c.active or not c.paused and (not p.local or not c.game.ui_block))
	var lift=smoothstep(.14,.94,reading)
	var tap=phone.press_depth()
	var gaze=pillow+axis.z*.105+Vector3.UP*.235
	var target=pillow+axis*Vector3(-.009+.003*sin(age*1.8),.393+.004*sin(age*1.35)-.006*tap,.304)
	phone_at=(hip+body*Vector3(-.082,.064,.212)).lerp(target,lift)
	phone_basis=Basis.looking_at((target-gaze).normalized(),-axis.z)*Basis(Vector3.BACK,.035*sin(age*.97)+.04*tap)
	phone.global_transform=Transform3D(phone_basis,phone_at)

func release(p):
	return_chair()
	put_away()
	if is_instance_valid(p.equipment) and p.equipment.rest_motion==self: p.equipment.rest_motion=null
	p.avatar.set_meta("sleep_pose",false)
	p.avatar.locomotion="idle"
	# Do not blend the generic clip's 58 cm model drop into standing.
	var anim=p.avatar.animation
	if anim and anim.current_animation in ["motion/seated","motion/sleep"]:
		anim.play("motion/idle",0.)
		anim.advance(0.)

func view(source: Transform3D,t: float,head: float=0.,pitch: float=0.,waiting: float=0.) -> Transform3D:
	var down=smoothstep(.05,.88,t)
	var back=smoothstep(.93,2.02,t) if bed else 0.
	var facing=turn+PI
	var yaw=lerp_angle(atan2(source.basis.z.x,source.basis.z.z),facing,down)+head
	var tilt=lerpf(asin(clampf(-source.basis.z.y,-1.,1.)),pitch,down)+atan2(1.,.45)*back
	var seated=edge+Vector3.UP*.57+Basis(Vector3.UP,seat_yaw).z*.05
	var eye=source.origin.lerp(seated,down)
	if bed:
		var lens=pillow+Vector3.UP*.105
		if ward: lens=anchor+Vector3.UP*.19-axis.z*.8
		eye=eye.lerp(lens,back)+Vector3.UP*.105*sin(back*PI)
		var browse=waiting*back
		eye=eye.lerp(pillow+axis.z*.105+Vector3.UP*.235,browse)
		tilt-=.376*browse
	return Transform3D(Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,tilt),eye)

# The AnimationPlayer still owns clip selection, eyelids and visibility.
# Correct only the temporary evaluated skeleton, never its bind pose.
func apply(e):
	if not bones.has("hips") or not bones.has("spine"): return
	for i in rotations: e.rig.set_bone_pose_rotation(i,rotations[i])
	var root=bones.hips
	var parent=e.rig.get_bone_parent(root)
	var frame=e.rig.global_basis if parent<0 else e.world_pose(parent).basis
	e.rig.set_bone_pose_position(root,e.rig.get_bone_pose_position(root)+frame.inverse()*(hip-e.world_pose(root).origin))
	var body=e.actor.global_basis.orthonormalized()
	var tuck=sin(lie*PI)
	var support=.185 if not ward else .068
	# This modifier resets the underlying animation to fit furniture. Put the
	# captured upper body back, relative to its first frame, above fixed hips.
	var data=Style.take("relaxed" if bed else "bike")
	var phase=fposmod(age/4.2,1.)
	var breath=Style.sample(data.spine,phase)-data.spine[0]
	var bend=lerpf(lean,support,lie)+.19*tuck
	e.orient(bones.spine,body*Basis(Vector3.RIGHT,bend)*Basis(Style.turn(breath*.64))*rest[bones.spine].basis.orthonormalized())
	if bones.has("head"):
		var chin=lerpf(.075*sit+.14*tuck+.064*lie,.64,reading)
		var settle=(.126 if middle else -.085*entry_side)*lie*(1.-reading)
		var gaze=Style.sample(data.head,phase)-data.head[0]
		e.orient(bones.head,body*Basis(Vector3.UP,settle)*Basis(Vector3.RIGHT,chin)*Basis(Style.turn(gaze*.48*(1.-reading)))*rest[bones.head].basis.orthonormalized())
	for side in e.chains:
		var chain=e.chains[side]
		var s=1. if side=="left" else -1.
		if chain.has("thigh") and chain.has("shin") and chain.has("foot"): leg(e,chain,s)
		arm(e,chain,side,s,body)

func leg(e,chain: Dictionary,s: float):
	var thigh=rest[chain.thigh].origin
	var knee=rest[chain.shin].origin
	var foot=rest[chain.foot].origin
	var upper=thigh.distance_to(knee)
	var lower=knee.distance_to(foot)
	var step=smoothstep(.02 if s>0. else .15,.34 if s>0. else .5,age)
	var lift=smoothstep(.79,1.47,age-.105*s*entry_side) if bed else 0.
	var span=upper+lower
	var offset=lerpf(upper+.04*s,span-.045,lift)
	if low_seat:
		# Different lengths keep the knees off the injured wrist. Feet stay
		# on the room floor, not at the height used by the dining clip.
		offset=span*(.61+.065*s)
	var at=hip+forward*Vector3(s*(.14+.015*lift),0,offset)
	var ground=floor_y+foot.y
	var seated=maxf(ground,edge.y+(thigh.y-pelvis.y)-lower-(.073 if bed else .128))
	at.y=lerpf(ground,seated,sit)
	if bed:
		at.y=lerpf(at.y,hip.y-.034,lift)+.18*sin(lift*PI)
		# Measure extension from the actual hip socket, not the pelvis:
		# when supine the vertical joint offset runs along the mattress.
		var socket=e.world_pose(chain.thigh).origin
		# Keep the outside boot on the narrow mattresses.
		var heel=hip+axis.x*s*(.088 if not middle and s==entry_side else .132)
		heel.y=surface+clampf(foot.y*.88,.068,.102)
		var side=heel-socket
		side=side.slide(axis.z)
		var length=span-.0025
		var straight=socket+side+axis.z*sqrt(maxf(0.,length*length-side.length_squared()))
		at=at.lerp(straight,smoothstep(1.38,1.99,age))
	var plant=Vector3(hip.x,ground,hip.z)+forward*Vector3(s*.135,0,0)
	at=plant.lerp(at,sit)
	at.y+=.046*sin(PI*step)
	e.bend(chain.thigh,chain.shin,chain.foot,at,forward*Vector3(s*.13,.34+lift,1.-lift))
	var tip=lerpf(clampf((seated-ground)*4.,0.,.53)*sit,-1.31,lift)
	e.orient(chain.foot,forward*Basis(Vector3.RIGHT,tip)*Basis(Vector3.UP,s*(.09+.135*lift))*rest[chain.foot].basis.orthonormalized())

func arm(e,chain: Dictionary,side: String,s: float,body: Basis):
	var load=smoothstep(.17,.89,age)
	var lap=Vector3(s*.15,.082,(.17 if dining else .228)+.018*s)
	var hand=Vector3(s*.26,-.075,.045).lerp(lap,load)
	var fingers=Vector3.DOWN.lerp(Vector3(-s*.34,-.21,1.),load)
	var normal=Vector3(-s,0,0).lerp(Vector3(-s*.22,-1.,0),load)
	if bed:
		var brace=smoothstep(.58,.98,age)*(1.-smoothstep(1.19,1.79,age))
		var support=s==entry_side
		if support: hand=hand.lerp(Vector3(s*.275,-.064,-.106),brace)
		# Keep the upper arm beside the ribs. Broad-shouldered jackets
		# need the inner wrist higher and closer to the chest.
		var breadth=smoothstep(.16,.2,absf(rest[chain.arm].origin.x-pelvis.x))
		var along_side=support or middle
		var rest_at=Vector3(s*(.228+.035*maxf(breadth,.65*padding)),-.145,-.05)
		if not along_side: rest_at=Vector3(s*(.082+.034*breadth),.056+.097*breadth,.156+.044*maxf(breadth,.83*padding))
		hand=hand.lerp(rest_at,lie)
		fingers=fingers.lerp(Vector3(-s*.08,-1.,.025) if along_side else Vector3(-s,-.18,.05),lie)
		normal=normal.lerp(Vector3(-s*.75,0,-.55) if along_side else Vector3.FORWARD,lie)
	if low_seat:
		# The knees have just been solved for this resident's leg lengths.
		# Brace the good hand on the thigh, then rest both hands just above
		# the trousers instead of using a fixed height through the kneecaps.
		var brace=sin(PI*sit) if s>0. else 0.
		var brace_at=Vector3(.16,.015,.19)
		var lap_at=Vector3(.145,.216,.313) if s>0. else Vector3(-.08,.253,.265)
		if chain.has("shin") and chain.has("thigh"):
			var knee=body.inverse()*(e.world_pose(chain.shin).origin-hip)
			var thigh=body.inverse()*(e.world_pose(chain.thigh).origin-hip)
			brace_at=thigh.lerp(knee,.68)+Vector3(.012,.101,.0)
			var ledge=knee+Vector3(-.008 if s>0. else .016,.098+.014*padding,-.047 if s>0. else -.075)
			lap_at=lap_at.lerp(ledge,smoothstep(.46,.96,sit))
		hand=hand.lerp(lap_at,load).lerp(brace_at,brace)
		fingers=fingers.lerp(Vector3(-.57,-.29,.76) if s>0. else Vector3(.9,-.25,.27),load)
		fingers=fingers.lerp(Vector3(.2,-.18,.97),brace)
		normal=normal.lerp(Vector3.DOWN,load)
	var elbow=Vector3(s*.49,-.65,-1.).lerp(Vector3(s*.46,-.32,-.48),lie)
	var target=hip+body*hand
	if is_instance_valid(phone):
		var grip=smoothstep(.01,.5,reading)
		var tap=phone.press_depth() if s<0 else 0.
		var rail=Vector3(-s*(.094-.004*tap),-.094+.009*s,.004-.003*tap)
		target=target.lerp(phone_at+phone_basis*rail,grip)
		var relative=body.inverse()*phone_basis*Basis(Vector3.BACK,s*(.28-.125*tap))
		fingers=fingers.lerp(relative*Vector3(.30*s,.84,-.47),grip)
		normal=normal.lerp(relative*Vector3(1.*s,.075,-.32),grip)
		elbow=elbow.lerp(Vector3(s*.54,-.8,-.43),grip)
		e.reach_with_clavicle(chain,target)
	e.bend(chain.arm,chain.forearm,chain.hand,target,body*elbow)
	if e.palms.has(side):
		fingers=fingers.normalized()
		normal=normal.slide(fingers).normalized()
		e.orient(chain.hand,body*Basis(normal,fingers,normal.cross(fingers))*e.palms[side].frame.inverse())
