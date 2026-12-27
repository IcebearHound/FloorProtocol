extends "res://scripts/campaign/linen_grip.gd"
## Only the real attendant carries the check, change and two rubber stops.
## Everything is posed in her +Z frame, after locomotion. None of these
## props are targets, and none advance the task or start a voice.
const Assets=preload("res://scripts/campaign/five_day_assets.gd")
const Coat=preload("res://scripts/laundry_coat.gd")
const DETAIL="res://assets/cast_detail/35_Female.res"
# Measured in the original Character_35_Female skin: local +Z out of the
# palm, +Y along the index. Left supports a case, right can turn it over.
const PALM=Basis(Vector3.BACK,Vector3.UP,Vector3.LEFT)
const SUPPORT=Vector3(.029,.089,0.)
const PAPER=Vector3(.0334,.104,0.)
const TIP=Vector3(.049,.181,.002)
var fitted=false
var support=SUPPORT
var receipt=PAPER
var fingertip=TIP
var pointing=Vector3(.86,-.032,.51)
var covering=Vector3(.81,-.111,.567)
var supporting=Basis.IDENTITY
var receiving=Basis.IDENTITY
var props: Node3D
var wallet: MeshInstance3D
var lid: MeshInstance3D
var token: MeshInstance3D
var coat: Node3D
var ticket: MeshInstance3D
var stops: Node3D
var head=-1
var chest=-1
var phase=""
var since=0.
var shift=0.
var startled=0.
var echo=0.
var fold=0.
var lift=0.
var issued=0.
var leave=0.
var offer=0.
var release=0.
var nod=0.
var answering=0.
var solved=false

class Purse extends "res://scripts/campaign/casting_surface.gd":
	const HIDE=Color("9c4229")
	const LINING=Color("432320")
	const TRIM=Color("d59051")
	const SILVER=Color(1.25,1.24,1.2)

	func disc(at: Vector3,brass: bool):
		var r=.012 if brass else .014
		turn(at,[Vector2.ZERO,Vector2(r,0),Vector2(r,.003),Vector2(r-.0006,.0035),Vector2(r-.002,.0035),Vector2(r-.002,.0029),Vector2(0,.0029)],SILVER,COPPER if brass else ZINC,16)

	func tray():
		soft(Vector3(0,.009,0),Vector3(.151,.018,.102),.016,HIDE,CLOTH)
		soft(Vector3(0,.017,0),Vector3(.14,.005,.093),.014,LINING,PAINT)
		for s in [-1.,1.]:
			soft(Vector3(0,.018,s*.046),Vector3(.137,.02,.009),.004,HIDE,CLOTH)
			soft(Vector3(.071*s,.018,0),Vector3(.009,.021,.088),.004,HIDE,CLOTH)
			rod(Vector3(.064*s,.021,.05),Vector3(.064*s,.021,.052),.0038,Color.WHITE,COPPER)
		# Rolled lip with a worn whip stitch and a snap on the near edge.
		rod(Vector3(-.067,.027,.047),Vector3(.067,.027,.047),.002,TRIM,CLOTH)
		for i in 12: box(Vector3(i*.009-.05,.015,.0508),Vector3(.005,.0015,.001),TRIM,CLOTH)
		rod(Vector3(0,.016,.05),Vector3(0,.016,.054),.005,Color.WHITE,COPPER)
		for i in 4:
			var p=Vector3((i-1.5)*.031,.0195,-.019+i%2*.003)
			disc(p,i%2==0)
		disc(Vector3(.043,.0195,.019),true)

	func flap():
		soft(Vector3(0,.002,.046),Vector3(.15,.008,.1),.014,HIDE,CLOTH)
		soft(Vector3(0,-.002,.046),Vector3(.138,.003,.09),.011,LINING,CLOTH)
		soft(Vector3(0,.002,.101),Vector3(.022,.007,.022),.008,HIDE,CLOTH)
		rod(Vector3(0,-.004,.101),Vector3(0,.008,.101),.005,Color.WHITE,COPPER)

static func follow(previous,body,view: Dictionary,nearby: bool,audio=null):
	var f=view.five_day
	var row=f.world.actors.get("laundry_admin",{})
	var show=nearby and is_instance_valid(body) and row.get("phase","") in ["counter","exit","outside"]
	show=show and (f.event=="D2-02" or (f.event=="D2-03" and row.phase=="outside"))
	if is_instance_valid(previous) and (not show or previous.rig!=body.avatar.skeleton):
		previous.retire(); previous=null
	if not show or not is_instance_valid(body.avatar.skeleton): return null
	if not is_instance_valid(previous):
		previous=new()
		previous.attach(body.avatar)
	# A late listener can have a different voice queue. Only a small
	# conversational nod follows the actual speaker, never the door turn.
	previous.answering=0.
	if audio and audio.current.get("source_key","")=="laundry_admin":
		var voice=audio.current_voice
		if is_instance_valid(voice) and voice.active and voice.player.playing:
			var playhead=voice.player.get_playback_position()
			previous.answering=smoothstep(.03,.21,playhead)*(1.-smoothstep(.28,.63,playhead))
	previous.read(f,str(row.phase),float(view.total_time))
	return previous

func attach(avatar):
	bind(avatar); name="LaundryService04"
	# The fitted garment shares these binds, not the mitten's finger pads.
	# Seat the case on the heel and fingertips; split the two stops across
	# the pads of adjacent fingers. Measure once per skin, not every frame.
	for skin in avatar.model.find_children("*","MeshInstance3D",true,false):
		if not skin.skin or not skin.mesh or skin.get_node_or_null(skin.skeleton)!=rig: continue
		if skin.mesh.resource_path==DETAIL:
			fitted=true
			supporting=Basis(Vector3.BACK,.085)*Basis(Vector3.UP,.02)
			receiving=Basis(Vector3.BACK,.081)*Basis(Vector3.UP,.03)
			support=Vector3(.0429,.089,0.)
			receipt=Vector3(.0451,.100,.008)
			fingertip=Vector3(.0675,.1402,-.0009)
			pointing=Vector3(1.,-.055,-.275)
			covering=Vector3(1.,-.057,.049)
			break
	for i in rig.get_bone_count():
		match actor.Motion.tag(rig.get_bone_name(i)):
			"head": head=i
			"chest": chest=i
	for side in chains:
		var arm=chains[side]
		arm.tip=-1
		for bone in rig.get_bone_children(arm.hand):
			if "Index1" in rig.get_bone_name(bone): arm.tip=bone; break
	props=Node3D.new(); props.name="AttendantProps"; props.hide(); actor.add_child(props)
	var tin=Purse.new(); tin.tray(); wallet=tin.attach(props,"ChangeCase")
	var flap=Purse.new(); flap.flap(); lid=flap.attach(wallet,"Flap")
	lid.position=Vector3(0,.031,-.044)
	var coin=Purse.new(); coin.disc(Vector3.ZERO,false); token=coin.attach(wallet,"LooseChange")
	# Peel the actual printed slip from the folded coat, not a second copy.
	coat=Coat.create(); props.add_child(coat)
	ticket=coat.get_node("Washer04"); ticket.reparent(props,false)
	stops=Node3D.new(); stops.name="DoorStops"; props.add_child(stops)
	for side in [-1.,1.]:
		var wedge=Assets.instantiate("door_wedge"); stops.add_child(wedge); wedge.position.x=.028*side
	rig.skeleton_updated.connect(fasten)

func retire():
	active=false
	if rig.skeleton_updated.is_connected(fasten): rig.skeleton_updated.disconnect(fasten)
	if is_instance_valid(props): props.hide(); props.queue_free()
	queue_free()

func read(f: Dictionary,where: String,now: float):
	var state=f.world.laundry
	var next="released" if f.event!="D2-02" else where if where!="counter" else "count" if f.done.has("ticket") else "ticket"
	if next!=phase:
		# A fresh client starts in the already established pose; never replay
		# a handover, including the single frame after a checkpoint reload.
		since=now-3. if phase.is_empty() else now
		phase=next
	var age=now-since
	var call=float(state.get("called_at",-1.))
	var reply=float(state.get("echo_at",-1.))
	var heard=now-call if call>=0. else -1.
	var repeated=now-reply if reply>=0. else -1.
	issued=0. if phase=="ticket" else smoothstep(.09,.79,age) if phase=="count" else 1.
	leave=smoothstep(0.,.53,age) if phase=="exit" else 1. if phase in ["outside","released"] else 0.
	offer=smoothstep(.02,.52,age) if phase=="outside" else 1. if phase=="released" else 0.
	release=smoothstep(.12,.95,age) if phase=="released" else 0.
	startled=smoothstep(.09,.56,heard)
	fold=smoothstep(.27,.82,heard)
	echo=smoothstep(.12,.34,repeated)*(1.-smoothstep(.59,1.42,repeated))
	nod=smoothstep(.12,.38,heard)*(1.-smoothstep(.49,1.11,heard))
	var stroke=fposmod(minf(now,call+.08) if call>=0. else now,2.76)
	shift=smoothstep(.07,.68,stroke)*(1.-smoothstep(1.43,2.15,stroke))
	lift=sin(shift*PI)
	var open=smoothstep(.05,.62,issued)*(1.-fold)*(1.-leave)
	lid.rotation.x=-1.91*open
	token.position=Vector3(-.049+.055*shift,.01955,.018)
	coat.visible=phase=="ticket"; ticket.visible=coat.visible
	stops.visible=phase=="outside" or (phase=="exit" and leave>.93)

func palm(normal: Vector3,along: Vector3) -> Basis:
	var axis=along.normalized()
	var out=normal.slide(axis).normalized()
	return Basis(out,axis,out.cross(axis))

func turn_over(a: Transform3D,b: Transform3D,t: float) -> Transform3D:
	# A shortest-arc slerp between opposing palms can change sides as the
	# sleeve sways. Pass thumb-up through the inside of the right arm.
	var edge=palm(Vector3.RIGHT,a.basis.y.slerp(b.basis.y,.5))
	var rotation=a.basis.slerp(edge,2.*t) if t<.5 else edge.slerp(b.basis,2.*t-1.)
	return Transform3D(rotation,a.origin.lerp(b.origin,t))

func reach(side: String,pose: Transform3D,curl: float):
	var arm=chains[side]
	var target=actor.to_global(pose.origin)
	var frame=actor.global_basis.orthonormalized()*pose.basis
	reach_with_clavicle(arm,target)
	if fitted and side=="right":
		# Let the elbow open as the fingers approach across the tray. A
		# straight-ahead elbow would fold this wrist past a right angle.
		var elbow_out=Vector3(-.65,-1.,-.18).lerp(Vector3(-1.,-.15,-.18),issued*(1.-leave))
		bend(arm.arm,arm.forearm,arm.hand,target,actor.global_basis*elbow_out)
		hand_error=maxf(hand_error,world_pose(arm.hand).origin.distance_to(target))
	else:
		solve(side,target)
	# Share pronation with the sleeve instead of twisting the entire roll at
	# the wrist. Preserve every imported joint length, including on approach.
	var elbow=world_pose(arm.forearm)
	var hand=world_pose(arm.hand)
	var axis=(hand.origin-elbow.origin).normalized()
	var old=hand.basis.orthonormalized()*PALM.x
	var roll=old.slide(axis).signed_angle_to(frame.x.slide(axis),axis)
	orient(arm.forearm,Basis(axis,roll*.64)*elbow.basis.orthonormalized())
	orient(arm.hand,frame*PALM.inverse())
	var tip=arm.tip
	if tip>=0:
		rig.reset_bone_pose(tip)
		orient(tip,Basis(-frame.z,curl)*world_pose(tip).basis.orthonormalized())

func _process_modification_with_delta(_delta: float):
	if not is_instance_valid(props) or not chains.has_all(["left","right"]): return
	hand_error=0.
	var work=issued*(1.-startled)*(1.-leave)
	var hold=startled*(1.-leave)
	var axis=actor.global_basis.orthonormalized()
	var breath=.007*sin(actor.clock*2.7)
	var tilt=.064*work-.047*nod-.031*echo
	orient(chest,Basis(axis.x,tilt)*world_pose(chest).basis.orthonormalized())
	var look=Basis.from_euler(Vector3(.388*work-.064*nod+.046*hold+.074*echo+.077*answering,.068*work-.068*nod,-.092*hold-.07*echo))
	orient(head,axis*look*axis.inverse()*world_pose(head).basis.orthonormalized())
	# Left hand: support the folded coat over the closed purse, raise the
	# purse as the voice comes through the partition, tuck it in to walk.
	var center=Vector3(.124,1.239,.333).lerp(Vector3(.033,1.245,.276),issued)
	center=center.lerp(Vector3(.042,1.315,.27),startled).lerp(Vector3(.144,1.186,.211),leave)
	center.y+=breath+.018*nod+.014*echo
	var base=Basis.from_euler(Vector3(.06+.155*work-.13*hold,-.065,.054*hold))
	var under=base*palm(Vector3.UP,Vector3(-.49,0,.872))
	reach("left",Transform3D(under*supporting,center-under*support),.075)
	solved=true
	if release>=1.: return
	var paper=Basis(Vector3.RIGHT,.31)*palm(Vector3.UP,Vector3.BACK)
	var right=Transform3D(paper*receiving,Vector3(-.14,1.31+breath,.368)-paper*receipt)
	# Stop on this very coin at the first call. The withdrawing fingers
	# clear the moving clasp before coming back over the closed leather.
	var dime=center+base*(token.position+Vector3.UP*.0035)
	var above=base*palm(Vector3.DOWN,pointing)
	var touch=Transform3D(above,dime-above*fingertip+Vector3.UP*.002*lift)
	right=turn_over(right,touch,issued)
	right.origin+=Vector3(-.106,.096,.029)*sin(PI*issued)
	var guard=base*palm(Vector3.DOWN,covering)
	var block=Transform3D(guard,center+base*Vector3(.023,.039,.011)-guard*fingertip)
	right=right.interpolate_with(block,startled)
	if fitted:
		# The call can interrupt either end of the coin stroke. Bring the
		# thumb forward over the rim before the flap swings past it.
		right.origin+=base*Vector3(0,.018,.034)*sin(PI*startled)
	right.origin+=Vector3(-.072,.091,.044)*sin(PI*fold)
	var waiting=palm(Vector3.UP,Vector3(.34,.044,.939))
	var carry=Transform3D(waiting*receiving,Vector3(-.18,1.115,.181)-waiting*receipt)
	var handout=Transform3D(paper*receiving,Vector3(-.133,1.287,.382)-paper*receipt)
	right=turn_over(right,carry,leave).interpolate_with(handout,offer)
	right.origin+=Vector3(-.158,.135,.045)*sin(PI*leave)
	var original={}
	if release>0.:
		for bone in [chains.right.arm,chains.right.forearm,chains.right.hand,chains.right.tip]:
			if bone>=0: original[bone]=rig.get_bone_pose_rotation(bone)
	reach("right",right,-.285*(1.-issued+leave))
	for bone in original:
		rig.set_bone_pose_rotation(bone,rig.get_bone_pose_rotation(bone).slerp(original[bone],release))

func fasten():
	# Only the final, actually skinned wrists may carry the objects.
	if not solved or not is_instance_valid(props): return
	var a=world_pose(chains.left.hand)
	var b=world_pose(chains.right.hand)
	var left=a.basis.orthonormalized()*PALM*supporting.inverse()
	var right=b.basis.orthonormalized()*PALM*receiving.inverse()
	var tray=left*palm(Vector3.UP,Vector3(-.49,0,.872)).inverse()
	wallet.global_transform=Transform3D(tray,a.origin+left*support)
	if coat.visible:
		coat.global_transform=wallet.global_transform.translated_local(Vector3(0,.078,0))
		var print_face=Basis(right.z,right.x,right.y)
		ticket.global_transform=Transform3D(print_face.scaled(Vector3.ONE*1.92),b.origin+right*receipt)
	if stops.visible: stops.global_transform=Transform3D(Basis(right.z,right.x,right.y),b.origin+right*receipt)
	props.show()
