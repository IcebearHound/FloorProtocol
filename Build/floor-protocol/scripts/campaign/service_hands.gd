extends "res://scripts/actor_equipment.gd"
## One saved clock drives both wrists, the cable and the pair of moving
## jaws. Pose the original bones after locomotion, never the CharacterBody.
const Bench=preload("res://scripts/campaign/service_router.gd")
const Tool=preload("res://scripts/campaign/service_crimper.gd")
const CATCH_AT=.19
const CLOSED_AT=.224
const LET_GO=.485
# Zhou takes both insulated handles at Tool.GRIP. Offer the closed
# forging by its other end, between the rivet and the ground teeth.
const OFFER_PAD=Vector3(.036,0.,0.)
const CUT_AT=3.69
const CRIMP_AT=6.23
const CONNECT_AT=9.22
const RETURN_AT=10.67
const SQUEEZE=[CUT_AT,CRIMP_AT]
var bench
var body={}
var socket={}
var ready_to_work=false
var working=false
var t=-1.
var sample=0.
var prior=-1.
var customer=Vector3.INF
var tool_goal=Transform3D.IDENTITY
var plug_goal=Transform3D.IDENTITY
var take=0.
var contact=0.
var withdraw=0.
var final_pose={}
var giver: WeakRef
var offered=Transform3D.IDENTITY
var watching_pliers=false
const EYES=Vector3(0,.067,-.013)

func attach(avatar,router):
	actor=avatar
	rig=avatar.skeleton
	bench=router
	name="ConnectorService"
	process_priority=178
	influence=0.
	rig.add_child(self)
	chains={"right":{},"left":{}}
	for i in rig.get_bone_count():
		var label=actor.Motion.tag(rig.get_bone_name(i))
		if label.is_empty(): continue
		socket[i]=actor.global_transform.affine_inverse()*rig.global_transform*rig.get_bone_global_rest(i)
		if label.begins_with("left_"): chains.left[label.trim_prefix("left_")]=i
		elif label.begins_with("right_"): chains.right[label.trim_prefix("right_")]=i
		else: body[label]=i
	if not body.has_all(["hips","spine","head","chest"]): return
	for side in chains:
		var chain=chains[side]
		if not chain.has_all(["thigh","shin","foot","arm","forearm","hand"]): return
		var pad=Vector3.BACK if side=="right" else Vector3.FORWARD
		chain.local=Basis(pad,Vector3.UP,pad.cross(Vector3.UP))
		chain.digits=[]
		for index in rig.get_bone_children(chain.hand):
			if not "index1" in rig.get_bone_name(index).to_lower(): continue
			for j in 3:
				chain.digits.append(index)
				var next=rig.get_bone_children(index)
				if next.is_empty(): break
				index=next[0]
			break
	preload("res://scripts/campaign/palm_relief.gd").fit_worker(actor.detailed_face)
	rig.skeleton_updated.connect(follow_hands)
	ready_to_work=true

func update(held: bool,in_progress: bool,elapsed: float,eye: Vector3):
	if eye.is_finite() and (not in_progress or not customer.is_finite() or elapsed>10.75): customer=bench.to_local(eye)
	working=in_progress
	sample=elapsed if working else 0.
	if not held and not working:
		release()
		return
	if t<0. or absf(sample-t)>.38: t=sample
	if working: influence=1.

func release():
	if t<0.: return
	giver=null
	watching_pliers=false
	final_pose.clear()
	t=-1.; prior=-1.; customer=Vector3.INF
	influence=0.
	if is_instance_valid(actor.detailed_face):
		actor.detailed_face.set_instance_shader_parameter(&"offer",Vector4.ZERO)

func _process(delta: float):
	if t<0. or not is_instance_valid(bench): return
	# Follow a remote snapshot smoothly without predicting across a
	# pause, a closed door, a restored clock or a failed handover.
	t=move_toward(t,sample,delta*1.37)
	influence=move_toward(influence,1.,delta*2.9)
	if t>=10.99: influence=1.-smoothstep(11.02,12.21,t)

func move(a: float,b: float) -> float:
	return smoothstep(a,b,t)

func beat(a: float,b: float,c: float,d: float) -> float:
	return move(a,b)*(1.-move(c,d))

func time_pose():
	# Cut the broken head off, present the stripped pairs to the die,
	# press once, strain-test with the boot, then push and check the latch.
	var grip=bench.tray
	withdraw=1.-smoothstep(.32,.92,bench.get_parent().opening)
	var pull=beat(2.57,3.26,7.91,9.24)*(1.-withdraw)
	var tug=beat(6.78,7.25,7.56,8.08)
	var inspect=beat(4.11,4.73,5.01,5.83)
	var recoil=beat(3.64,3.78,4.,4.33)+beat(6.18,6.29,6.47,6.85)
	var wire=Vector3(-.042,.181,.455)+Vector3(-.033,.062,.048)*inspect
	wire+=Vector3(-.022,.053,-.073)*tug+Vector3(-.007,-.014,.008)*recoil
	wire+=Vector3(.007*sin(t*3.),.005*cos(t*4.),0)
	var seat=move(8.24,8.96)
	var latch=move(8.96,CONNECT_AT)-beat(9.32,9.45,9.48,9.57)*.12
	var approach=Bench.REST.lerp(Bench.PORT+Vector3.BACK*.068,seat)
	approach-=Vector3.BACK*.068*latch
	var tilt=Basis.from_euler(Vector3(-.24-.24*inspect,-.28,-.12-.26*tug))
	plug_goal=Transform3D(Bench.FREE.slerp(Basis.IDENTITY,seat).slerp(tilt,pull),approach.lerp(wire,pull))
	var die=move(4.01,5.4)
	var line=plug_goal*Vector3(0,0,lerpf(.043,.012,die))
	var angle=.24+.42*inspect+.18*tug-.08*recoil
	var facing=grip.basis*Basis(Vector3.BACK,-angle)*Basis(Vector3.RIGHT,-.78-.06*die)
	var pivot=line-facing*Tool.CUT.lerp(Tool.DIE,die)
	pivot+=Vector3(.094,-.028,.054)*inspect
	pivot+=Vector3(.087,-.012,.075)*move(6.53,7.1)
	var stow=Transform3D(grip.basis*Basis(Vector3.RIGHT,-.23),Vector3(.072,.045,.347))
	var tool=Transform3D(facing,pivot)
	tool=tool.interpolate_with(stow,move(7.44,8.6))
	tool=tool.interpolate_with(Transform3D(grip.basis,grip.origin+Vector3(0,.036,.004)),move(9.57,10.4))
	tool_goal=tool.interpolate_with(grip,move(10.4,RETURN_AT))
	take=beat(.097,CLOSED_AT,10.65,10.86)
	contact=beat(1.42,2.55,9.61,10.32)*(1.-withdraw)
	var closed=1.-move(.89,2.48)+move(7.1,8.45)
	for cue in SQUEEZE:
		closed+=beat(cue-.24,cue,cue+.18,cue+.47)
	if working: bench.tool.squeeze(closed)

func stance(origin: Vector3,face: Basis):
	var enter=beat(.66,2.51,10.91,12.18)
	var lean=beat(1.54,2.44,2.6,3.42)+beat(7.86,9.18,10.86,11.31)
	var test=beat(6.83,7.33,7.61,8.47)
	var shift=Vector3(-.18,.52,.812)+Vector3(.047,-.034,-.08)*lean
	shift+=Vector3(.015,.018,.01)*test
	shift+=Vector3(.013,-.021,-.046)*beat(9.71,10.39,10.86,11.24)
	shift=shift.lerp(Vector3(-.176,.612,1.076),withdraw)
	shift.y+=origin.y
	var hips=origin+Vector3.UP*socket[body.hips].origin.y
	hips=hips.lerp(shift,enter)
	var frame=bench.global_basis
	var parent=rig.get_bone_parent(body.hips)
	var root=world_pose(parent) if parent>=0 else rig.global_transform
	rig.set_bone_pose_position(body.hips,root.affine_inverse()*bench.to_global(hips))
	orient(body.hips,frame*face*socket[body.hips].basis.orthonormalized())
	# The left knee plants behind the lifted right knee. The ankles have
	# independent steps and retain the imported foot/toe rest orientation.
	for side in chains:
		var chain=chains[side]
		var lead=side=="right"
		var step=beat(.58 if lead else 1.02,1.78 if lead else 2.27,11.27 if lead else 10.92,12.12 if lead else 11.79)
		var shoe=socket[chain.foot]
		var start=origin+face*shoe.origin
		var finish=Vector3(.044,shoe.origin.y,.615) if lead else Vector3(-.299,shoe.origin.y+.125,1.104)
		finish.z+=.246*withdraw
		finish.y+=origin.y
		var ankle=start.lerp(finish,step)
		ankle.y+=.062*sin(step*PI)
		var pole=Vector3(.54,.33,-1.) if lead else Vector3(-.19,-1.,-.82)
		bend(chain.thigh,chain.shin,chain.foot,bench.to_global(ankle),frame*pole)
		var tip=Basis.from_euler(Vector3(.09,.25,0) if lead else Vector3(1.23,-.22,0))
		orient(chain.foot,frame*face*Basis.IDENTITY.slerp(tip,step)*shoe.basis.orthonormalized())
	var bend_forward=enter*(.43+.29*lean+.025*cos(t*3.))
	orient(body.spine,frame*face*Basis(Vector3.RIGHT,bend_forward*.58)*socket[body.spine].basis.orthonormalized())
	var torso=face*Basis.from_euler(Vector3(bend_forward,-.073*enter,.08*enter))
	orient(body.chest,frame*torso*socket[body.chest].basis.orthonormalized())
	var target=bench.to_global(customer.lerp(plug_goal.origin,beat(.33,1.36,10.71,11.8)))
	var aim=torso.inverse()*frame.inverse()*(target-world_pose(body.head).origin)
	var yaw=clampf(atan2(aim.x,aim.z),-.61,.61)
	var nod=clampf(atan2(-aim.y,Vector2(aim.x,aim.z).length()),-.31,.55)
	var turn=Basis.from_euler(Vector3(nod+.015*sin(t*5.3),yaw,.07*test))
	orient(body.head,frame*torso*turn*socket[body.head].basis.orthonormalized())

# Character_07's fitted hand shares three Index binds. Even the thumb tip
# follows Index2, so turning the wrist over cannot make an opposing grip.
# Bend about the centres of the skinned sections, not the dorsal bind line.
const SECTIONS=[Vector3(0,.047,-.018),Vector3(0,.084,-.024),Vector3(0,.127,-.028)]
const FOLD=[-.19,-1.29,-1.15]

func receive_handles(arm: Dictionary,weight: float):
	var pressure=lerpf(.15,1.,take)
	var parent=Transform3D.IDENTITY
	for i in SECTIONS.size():
		var joint=arm.digits[i]
		var bind=rig.get_bone_rest(joint)
		var bend=Basis(Vector3.RIGHT,FOLD[i]*pressure)
		# The small oblique fold seats the thumb on the near orange cap
		# while the four pads curl over the far edge of the rubber.
		if i==1: bend=Basis(Vector3.BACK,.09*pressure)*bend
		var pivot=SECTIONS[i]
		var fold=Transform3D(bend,pivot-bend*pivot)
		# Express the wrist-space pivot in the bind parent's frame;
		# a new sample must never inherit the previous frame's curl.
		var pose=parent.affine_inverse()*fold*parent*bind
		if weight<1.: pose=rig.get_bone_pose(joint).interpolate_with(pose,weight)
		rig.set_bone_pose_position(joint,pose.origin)
		rig.set_bone_pose_rotation(joint,pose.basis.orthonormalized().get_rotation_quaternion())
		parent*=bind

func hand(side: String,frame: Basis,point: Vector3,curl: float,face: Basis):
	var arm=chains[side]
	var basis=bench.global_basis*frame
	var normal=Vector3(.022,.062,0)
	var receiving=0.
	if side=="right":
		normal=Vector3(.019,.023,0).lerp(Vector3(.015,.032,0),bench.tool.closure)
		# In grip axes the inside of this palm is -X. Ease back to
		# the working grip during the lift, before the jaws operate.
		if arm.digits.size()==3: receiving=1.-move(.68,1.12)
		if receiving>0.:
			var scale_factor=world_pose(arm.hand).basis.x.length()
			normal=normal.lerp(Vector3(-.049,.061,.008)*scale_factor,receiving)
	arm.contact=normal
	var goal=bench.to_global(point)-basis*normal
	reach_with_clavicle(arm,goal)
	var out=1. if side=="right" else -1.
	var pole=bench.global_basis*face*Vector3(-out*.56,-.82,-.59)
	bend(arm.arm,arm.forearm,arm.hand,goal,pole)
	var wrist=world_pose(arm.hand)
	var elbow=world_pose(arm.forearm)
	var axis=(wrist.origin-elbow.origin).normalized()
	var old=wrist.basis.orthonormalized()*arm.local.x
	var roll=old.slide(axis).signed_angle_to(basis.x.slide(axis),axis)
	orient(arm.forearm,Basis(axis,roll*.56)*elbow.basis.orthonormalized())
	orient(arm.hand,basis*arm.local.inverse())
	if receiving<1.:
		for i in arm.digits.size():
			var bone=arm.digits[i]
			if receiving>0.: rig.reset_bone_pose(bone)
			var angle=([1.29,1.82,.75] if side=="right" else [1.13,1.52,.6])[i]*curl
			orient(bone,Basis(-basis.z,angle)*world_pose(bone).basis.orthonormalized())
	if receiving>0.: receive_handles(arm,receiving)
	arm.error=wrist.origin.distance_to(goal)
	hand_error=maxf(hand_error,arm.error)

func _process_modification_with_delta(_delta: float):
	if not ready_to_work or t<0. or not is_instance_valid(bench): return
	hand_error=0.
	time_pose()
	var origin=bench.to_local(actor.global_position)
	if not customer.is_finite(): customer=origin+Vector3(.61,1.56,.23)
	var toward=customer-origin
	var wait=Basis(Vector3.UP,atan2(toward.x,toward.z))
	var face=wait.slerp(Basis(Vector3.UP,PI-.31),move(.34,1.84))
	stance(origin,face)
	var draw=beat(CATCH_AT,.58,.64,1.16)
	var greet=origin+face*Vector3(-.129,1.382-.057*draw,.318-.084*draw)
	# Keep the presenting edge visible with the wrist in line with the arm.
	var early=face*Basis.from_euler(Vector3(-1.24,.29,.13*draw))*Basis(Vector3.RIGHT,Vector3.FORWARD,Vector3.UP)
	var catch=Transform3D(early,greet-early*Tool.GRIP)
	var raised=Transform3D(bench.tray.basis*Basis(Vector3.RIGHT,-.81),Vector3(.147,.25,.57))
	var tool=catch.interpolate_with(raised,move(.55,2.04)).interpolate_with(tool_goal,move(2.4,3.35))
	# Closing the cabinet pauses the authoritative task. Withdraw both
	# wrists with the swinging leaf, not by advancing the work clock.
	var pulled=Transform3D(raised.basis,Vector3(.063,.192,.827))
	tool=tool.interpolate_with(pulled,withdraw*move(.5,1.69)*(1.-move(10.6,RETURN_AT)))
	var palm=Basis(-tool.basis.z,-tool.basis.y,-tool.basis.x)
	var unhand=move(10.75,11.62)
	var grasp=(tool*Tool.GRIP).lerp(origin+face*Vector3(-.284,.95,.211),unhand)
	grasp.y+=beat(10.71,10.96,11.17,11.46)*.046
	var handle_curl=lerpf(.60,.73,move(.29,.72))
	hand("right",palm,grasp,.16+handle_curl*take+.09*bench.tool.closure,face)
	var finger=Vector3(.1,-.12,-1.).normalized()
	var pad=Vector3(1.,-.08,.16).normalized()
	var cradle=Basis(pad,finger,pad.cross(finger)).orthonormalized()
	var boot=plug_goal*Vector3(0,0,.077)
	var idle=origin+face*Vector3(.279,.949,.136)
	var carry=Vector3(-.266,.217,.591+.206*withdraw).lerp(Vector3(-.263,.045,.391+.392*withdraw),move(9.61,10.32))
	var raise_arm=beat(.97,1.96,10.97,12.)
	var relaxed=face*Basis(Vector3.LEFT,Vector3.DOWN,Vector3.BACK)
	hand("left",relaxed.slerp(cradle,raise_arm),idle.lerp(carry,raise_arm).lerp(boot,contact),.23+.61*contact,face)
	follow_receipt()

# Only a live presentation has a giver. Do not replay the glance when
# restoring a work clock, waiting for the tool, or observing a remote repair.
func follow_receipt():
	if not working or t>=1.36:
		watching_pliers=false
		return
	if t<LET_GO:
		var view=giver.get_ref() if giver else null
		watching_pliers=view!=null and view.exchange==self
	var follow=beat(.052,.27,.64,1.22)
	if not watching_pliers or follow<=0. or not is_instance_valid(actor.detailed_face): return
	# The chin follows the receiving hand, not the fast arc of the tool.
	# Keep following as the giver withdraws; the normal plug pose takes over.
	var head=world_pose(body.head)
	var lip=head*actor.detailed_face.mesh.get_meta("lip_socket")
	var palm=grip_of(chains.right).origin
	var target=palm.lerp(bench.to_global(plug_goal.origin),move(.54,1.04))
	var turn=Quaternion(lip.basis.z.normalized(),(target-lip*EYES).normalized())
	var amount=minf(.62,.40/maxf(.001,turn.get_angle()))*follow
	var nod=Basis(Quaternion.IDENTITY.slerp(turn,amount))
	orient(body.head,nod*head.basis.orthonormalized())

func grip_of(chain: Dictionary) -> Transform3D:
	var wrist=world_pose(chain.hand)
	var basis=wrist.basis.orthonormalized()*chain.local
	return Transform3D(basis,wrist.origin+basis*chain.contact)

func look_at_work():
	var face=actor.detailed_face
	if not is_instance_valid(face): return
	var lip=final_pose.head*face.mesh.get_meta("lip_socket")
	var offset=lip.affine_inverse()*bench.to_global(customer.lerp(plug_goal.origin,beat(.24,1.31,10.64,11.6)))-EYES
	var aim=offset.normalized()*8.
	var cue=Vector4(clampf(aim.x,-2.7,2.7),clampf(aim.y,-2.1,1.6),.0,.35/maxf(.48,offset.length()))
	if watching_pliers and working:
		# Resolve after the final tool and skull transforms. Suppress drift
		# only in this instance's offer channel, leaving blink/speech intact.
		var hinge=bench.tool.to_global(Tool.GRIP*.5)
		var target=hinge.lerp(bench.to_global(plug_goal.origin),move(.41,.84))
		var delta=lip.affine_inverse()*target-EYES
		var sight=delta.normalized()*12.
		var drift=face.get_instance_shader_parameter(&"glance")
		if drift is Vector2: sight-=Vector3(drift.x,drift.y,0.)
		var fix=Vector4(clampf(sight.x,-3.25,3.25),clampf(sight.y,-2.85,1.7),0.,.35/maxf(.41,delta.length()))
		cue=cue.lerp(fix,beat(0.,.064,1.12,1.36))
	face.set_instance_shader_parameter(&"offer",cue*influence)

func follow_hands():
	if t<0. or not is_instance_valid(bench) or not chains.right.has("contact"): return
	var grip=grip_of(chains.right)
	var left=grip_of(chains.left)
	final_pose={"right":grip,"left":left,"head":world_pose(body.head),"hips":world_pose(body.hips)}
	if not working:
		look_at_work()
		return
	# The tool is attached to the final blended wrist, not to the IK
	# target. Ease onto the actual tray before opening the fingers.
	var frame=Basis(-grip.basis.z,-grip.basis.y,-grip.basis.x)
	var pose=Transform3D(frame,grip.origin-frame*Tool.GRIP)
	if giver:
		var view=giver.get_ref()
		if t>=LET_GO or view==null or view.exchange!=self:
			giver=null
		else:
			var land=move(0.,CATCH_AT)
			pose=offered.interpolate_with(pose,land)
			pose.origin+=Vector3.UP*.048*sin(PI*land)
			# Use the final grip from this very skeleton update, not the
			# previous frame's hand or an unblended IK target.
			view.follow_pliers(self,pose)
	bench.tool.global_transform=pose.interpolate_with(bench.global_transform*bench.tray,move(10.6,RETURN_AT))
	look_at_work()
	bench.patch(plug_goal)
	bench.replace_tip(t-CUT_AT)
	if prior>=0. and t-prior<.38:
		for cue in [CATCH_AT,CUT_AT,CRIMP_AT,CONNECT_AT,RETURN_AT]:
			if prior>=cue or t<cue: continue
			var sound=bench.clack if cue==RETURN_AT else bench.click
			sound.position=plug_goal.origin if cue==CONNECT_AT else bench.tool.position
			sound.pitch_scale=.78 if cue==CATCH_AT else .91 if cue==CRIMP_AT else 1.28 if cue==CUT_AT else 1.12
			sound.play()
	# A backwards network correction cannot rack the same latch twice.
	prior=maxf(prior,t)
