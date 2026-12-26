extends "res://scripts/actor_equipment.gd"
## A visual offer, never an exchange: the real carton stays with its
## carrier until the host accepts a drop or storage. Yield both arms to
## the existing invitation contact, walk and pursuit animations.
const Cast=preload("res://scripts/campaign/casting_surface.gd")
const CORD=Color("a52e21")
var head_joint=-1
var chest_joint=-1
var elapsed=0.
var listener=Vector3.INF
var parcel=Vector3.INF
var extend_to=0.
var reach=0.
var released=false
var show_key=false
var rung=false
var gripped=false
var delay=-1.
var startled=-1.
var listen_side=1.

# The phone is behind the closed door. Her pupils move first, the
# shoulder follows, then she looks back at the person holding the box.
func overhear(at: Vector3):
	var side=actor.to_local(at).x
	listen_side=signf(side) if absf(side)>.12 else 1.
	startled=0.

func flinch(lag=0.) -> float:
	var t=startled-lag
	return smoothstep(.05,.31,t)*(1.-smoothstep(.68,1.14,t))
var pair: AudioStreamPlayer3D
var band: MeshInstance3D
var pendant: MeshInstance3D

func attach(avatar):
	actor=avatar
	rig=avatar.skeleton
	for side in ["left","right"]:
		var arm={}
		for i in rig.get_bone_count():
			var tag=avatar.Motion.tag(rig.get_bone_name(i))
			if tag.begins_with(side+"_"): arm[tag.trim_prefix(side+"_")]=i
		if arm.has("arm") and arm.has("forearm") and arm.has("hand"): chains[side]=arm
	influence=0.
	rig.add_child(self)
	name="EmptyHands"
	process_priority=178
	if chains.size()!=2: return
	for bone in rig.get_bone_count():
		var role=avatar.Motion.tag(rig.get_bone_name(bone))
		if role=="head": head_joint=bone
		elif role=="chest": chest_joint=bone
	for side in chains: fit_palm(chains[side])
	# A red knot above the hand and two keys on a small brass ring.
	var loop=Cast.new()
	# Two complete, round cords in place of the open-sided ribbon.
	for y in [-.003,.002]:
		var braid=[]
		for i in 9:
			var a=i*TAU/8.
			braid.append(Vector2(.0325+.0028*cos(a),.0028*sin(a)))
		loop.turn(Vector3(0,y,0),braid,CORD if y>0 else Color("831c19"),Cast.CLOTH,28)
	for i in [-1,1]:
		loop.soft(Vector3(i*.003,0,.034),Vector3(.008,.018,.011),.0035,CORD,Cast.CLOTH,Basis(Vector3.BACK,i*.4))
	loop.turn(Vector3(0,0,.036),[Vector2(.007,-.002),Vector2(.008,-.001),Vector2(.008,.001),Vector2(.007,.002)],Color("f4dca2"),Cast.COPPER,16)
	band=loop.attach(actor,"RedKnot")
	var brass=Cast.new()
	brass.turn(Vector3.ZERO,[Vector2(.018,-.002),Vector2(.021,.001),Vector2(.017,.003),Vector2(.015,0),Vector2(.018,-.002)],Color.WHITE,Cast.COPPER,18,Cast.FACE)
	for i in 2:
		brass.pose=Transform3D(Basis(Vector3.BACK,.21 if i else -.22),Vector3(0,-.027,.005 if i else -.005))
		var finish=Cast.ZINC if i else Cast.COPPER
		brass.turn(Vector3.ZERO,[Vector2(.015,-.002),Vector2(.015,.002),Vector2(.005,.002),Vector2(.005,-.002),Vector2(.015,-.002)],Color.WHITE,finish,14,Cast.FACE)
		brass.box(Vector3(0,-.034,0),Vector3(.009,.049,.0038),Color.WHITE,finish)
		for j in 3:
			brass.box(Vector3(.005,-.037-j*.009,0),Vector3(.014 if j!=1 else .009,.005,.004),Color.WHITE,finish)
	pendant=brass.attach(actor,"Keys101")
	band.hide(); pendant.hide()
	pair=AudioStreamPlayer3D.new()
	pair.stream=preload("res://assets/five-day/authored/laundry-bolt.wav")
	pair.bus="SFX"; pair.volume_db=-19.
	pair.unit_size=3.; pair.max_distance=12.
	pair.max_polyphony=2
	pendant.add_child(pair)
	rig.skeleton_updated.connect(hand_frame)

func fit_palm(chain: Dictionary):
	# On the fitted 101 rig local +Y runs wrist to index, with mirrored
	# palm normals along Z. Bind the actual three joints under each hand.
	if not is_instance_valid(actor.detailed_face): return
	for index in rig.get_bone_children(chain.hand):
		if not "index1" in rig.get_bone_name(index).to_lower(): continue
		var pad=Vector3.BACK if chain.hand==chains.right.hand else Vector3.FORWARD
		var forward=Vector3.UP
		chain.local=Basis(pad,forward,pad.cross(forward)).orthonormalized()
		chain.digits=[]
		var joint=index
		for i in 3:
			var children=rig.get_bone_children(joint)
			if children.is_empty(): break
			chain.digits.append(joint)
			joint=children[0]
		return

func cue(toward: float,letting_go: bool,nearby: bool,phase: String,eyes:=Vector3.INF,box:=Vector3.INF):
	if eyes.is_finite(): listener=eyes
	if box.is_finite() or eyes.is_finite(): parcel=box
	# Let the same key ring locate the hand even outside the field of view.
	if nearby and is_instance_valid(pair) and ((phase=="holding" and not gripped) or (gripped and phase=="released")):
		pair.pitch_scale=1.22 if gripped else .96
		pair.play()
	gripped=phase=="holding"
	show_key=nearby
	released=letting_go
	extend_to=toward if not released else 0.

func _process(delta: float):
	if not is_instance_valid(pair): return
	if startled>=0.:
		startled+=delta
		if startled>1.38 or released: startled=-1.
	var returning=reach>0.
	reach=move_toward(reach,extend_to,delta*(5.5 if released else 1.06))
	influence=smoothstep(.0,.84,reach)
	if reach<=0.:
		if returning and is_instance_valid(actor.detailed_face):
			actor.detailed_face.set_instance_shader_parameter(&"offer",Vector4.ZERO)
		elapsed=0.
		if not show_key: band.hide(); pendant.hide()
		delay=-1.
		return
	# Don't spend the entire look-down beat while the carrier is still
	# across the courtyard. Begin at the sound of the raised keys.
	if elapsed>0. or reach>.68: elapsed+=delta
	if not rung and reach>.68:
		rung=true; delay=.106
		pair.pitch_scale=1.66; pair.play()
	elif delay>=0.:
		delay-=delta
		if delay<0.:
			pair.pitch_scale=1.96; pair.play()

func look_down(t: float) -> float:
	# Read the address once. The eyes return first; the head follows.
	if not parcel.is_finite(): return 0.
	return smoothstep(.22,.47,t)*(1.-smoothstep(1.03,1.28,t))

func invite():
	if head_joint<0 or chest_joint<0: return
	var frame=actor.global_basis.orthonormalized()
	var lead=smoothstep(.0,.74,reach)
	var tilt=.031*sin(elapsed*1.93)
	var turning=flinch(.076)
	var body=Basis.from_euler(Vector3(.089+tilt*.34,.145+.28*listen_side*flinch(.151),.031))
	orient(chest_joint,frame*body*frame.inverse()*world_pose(chest_joint).basis.orthonormalized())
	var follow=look_down(elapsed-.16)
	var nod=.065+.145*follow+.042*sin(elapsed*3.7)*(1.-smoothstep(.7,2.2,elapsed))
	if listener.is_finite():
		var offset=actor.to_local(listener)-Vector3.UP*1.69
		nod+=clampf(-offset.y/maxf(.5,offset.z)*.46,-.09,.25)
	var glance=Basis.from_euler(Vector3(nod*(1.-turning),-.043+tilt+1.08*listen_side*turning,.095*lead+tilt*.5))
	orient(head_joint,frame*glance*body.inverse()*frame.inverse()*world_pose(head_joint).basis.orthonormalized())

func cup_palm(chain: Dictionary,sense: float,ask: float):
	if not chain.has("local"): return
	var lead=sense<0.
	var wrist=world_pose(chain.hand)
	var elbow=world_pose(chain.forearm)
	var axis=(wrist.origin-elbow.origin).normalized()
	var up=.34+.25*ask if lead else .84
	var pad=actor.global_basis*Vector3(-sense*sqrt(1.-up*up),up,-.35 if lead else -.19).normalized()
	var tip=actor.global_basis*Vector3(-sense*.15,.075+.16*ask if lead else -.08,1.)
	var frame=Basis(pad,tip,pad.cross(tip)).orthonormalized()
	var source=wrist.basis.orthonormalized()*chain.local.x
	var roll=source.slide(axis).signed_angle_to(pad.slide(axis),axis)
	orient(chain.forearm,Basis(axis,roll*.61)*elbow.basis.orthonormalized())
	orient(chain.hand,frame*chain.local.inverse())
	for i in chain.digits.size():
		var bone=chain.digits[i]
		var curl=[.061,.25,.16][i]*(.75+ask*1.9 if lead else 1.17)
		orient(bone,Basis(-frame.z,curl)*world_pose(bone).basis.orthonormalized())

func _process_modification_with_delta(_delta: float):
	if reach<=0. or chains.size()!=2: return
	hand_error=0.
	invite()
	# The keys come up first, then the supporting hand. A small second
	# beckon dies away instead of repeating a perfectly periodic idle.
	var ask=smoothstep(1.84,2.13,elapsed)*(1.-smoothstep(2.25,2.68,elapsed))
	for side in chains:
		var chain=chains[side]
		var shoulder=world_pose(chain.arm).origin
		var sense=signf(actor.to_local(shoulder).x)
		var lead=side=="right"
		var lift=smoothstep(.0 if lead else .37,.9,reach)
		var advance=lerpf(.244,.377,lift)-(.017*ask if lead else .047)
		var drop=lerpf(.35,.17 if lead else .234,lift)
		drop+=.012*cos(elapsed*2.6+sense)-(.026*ask if lead else 0.)
		advance-=.038*flinch(.2)
		var out=.098 if lead else .083
		var target=shoulder+actor.global_basis*Vector3(sense*out,-drop,advance).limit_length(.418)
		solve(side,target)
		cup_palm(chain,sense,ask)

func eyes_on_carrier():
	if reach<=0. or head_joint<0 or not is_instance_valid(actor.detailed_face): return
	var mesh=actor.detailed_face.mesh
	var mouth=world_pose(head_joint)*mesh.get_meta("lip_socket")
	var point=listener
	if listener.is_finite() and parcel.is_finite(): point=listener.lerp(parcel,look_down(elapsed))
	var aim=mouth.affine_inverse()*point-Vector3(0,.067,-.013) if point.is_finite() else Vector3.BACK
	var gaze=aim.normalized()*12.
	var eye_shift=flinch()
	gaze.x=lerpf(gaze.x,3.2*listen_side,eye_shift)
	gaze.y=lerpf(gaze.y,.18,eye_shift)
	var ease_in=smoothstep(.0,.8,reach)
	var smile=smoothstep(.69,1.71,elapsed)*(.78+.1*sin(elapsed*1.4))*(1.-.94*flinch(.09))
	var cue=Vector4(clampf(gaze.x,-3.2,3.2),clampf(gaze.y,-2.75,1.94),smile,.39/maxf(.69,aim.length()))
	actor.detailed_face.set_instance_shader_parameter(&"offer",cue*ease_in)

func hand_frame():
	# Read the blended hand after all other modifiers, including the grip.
	# The ring hangs vertically instead of twisting with the forearm roll.
	if not show_key or not actor.visible: return
	eyes_on_carrier()
	var arm=chains.right
	var wrist=world_pose(arm.hand).origin
	var axis=(wrist-world_pose(arm.forearm).origin).normalized()
	var side=actor.global_basis.x
	if actor.to_local(wrist).x<0: side=-side
	var along=axis.cross(side)
	if along.length_squared()<.001: return
	along=along.normalized()
	var knot=along.cross(axis)
	band.global_transform=Transform3D(Basis(along,axis,knot),wrist-axis*.037)
	var hang=band.global_position+knot*.039
	var swing=sin(reach*PI)*.55+sin(actor.clock*2.53)*.075
	var frame=actor.global_basis.orthonormalized()*Basis(Vector3.RIGHT,swing)
	pendant.global_transform=Transform3D(frame,hang-frame.y*.018)
	band.show(); pendant.show()
