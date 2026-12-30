extends RefCounted
## Measurements are in the character's own right-palm frame: X out of
## the palm, Y towards the knuckles, Z towards the little finger.
const Props=preload("res://scripts/held_prop_factory.gd")
const FLAT=Basis(Vector3.UP,Vector3.LEFT,Vector3.BACK)
const READER_THUMB=[Vector3(-.16,.43,-.83),Vector3(-.14,.80,-.56),Vector3(-.93,.40,-.26)]
const LONG_THUMB=[Vector3(-.24,.89,-.37),Vector3(0,.94,-.30),Vector3(-.73,.56,.25)]
const PLIERS_THUMB=[Vector3(.05,.8,-.45),Vector3(-.15,.76,-.56),Vector3(-.88,.27,.08)]
const BOTTLE_THUMB=[Vector3(.79,.49,-.37),Vector3(.71,.72,-.23),Vector3(.2,.82,-.05)]
const CELL_THUMB=[Vector3(.66,.49,-.63),Vector3(.21,.72,-.56),Vector3(-.63,.78,-.19)]
const CRADLE_THUMB=[Vector3(-.57,.52,-.73),Vector3(-.13,.7,-.59),Vector3(-.5,.69,-.48)]
const CRADLE_PINCH=[Vector3(.48,.74,-.45),Vector3(.75,.56,.26),Vector3(.34,.37,.82)]
const TORCH_THUMB=[Vector3(.63,.58,-.52),Vector3(.27,.78,-.53),Vector3(-.4,.7,-.53)]
# Each cylinder uses the same cross section. -Z runs to the lens,
# bottle cap or cell terminal. +Y points into the barrel from the palm.
const ROUND={
	"flashlight":Basis.IDENTITY,
	"water":Basis(Vector3.BACK,Vector3.LEFT,Vector3.DOWN),
	"battery":Basis(Vector3.BACK,Vector3.UP,Vector3.LEFT),
	"fuse":Basis(Vector3.BACK,Vector3.UP,Vector3.LEFT)
}
const READERS=["powerbank","detector","lure","tool","repair_pliers"]
# The shared finger bones on the PSX cast need different targets from
# individual fingers. Classify by the actual skeleton, not outfit ID.
enum Hand {CRADLE, SPLIT, SHORT, PINCH, MITT}
var hand_type: Hand
var rigid_thumb=false
var digits=[]
var thumb=[]
# First phalanx bone -> three bend angles (radians).
var knuckles={}
var lamp_frame: Basis
var torch=preload("res://scripts/torch_palm.gd").new()
var pad: Vector3
var reach=0.

static func supports(key: String) -> bool:
	return key in Props.SLEEVED and key not in ["revival","defibrillator","phone"]

func fit(e):
	var rig: Skeleton3D=e.rig
	var hand=e.chains.right.hand
	var scale_basis=e.world_pose(hand).basis
	for root in rig.get_bone_children(hand):
		var chain=[root]
		while chain.size()<4:
			var children=rig.get_bone_children(chain.back())
			if children.is_empty(): break
			chain.append(children[0])
		if "thumb" in rig.get_bone_name(root).to_lower(): thumb=chain
		else: digits.append(chain)
	# Some of the PSX mitts have one shared chain. Its first pivot can
	# be in the palm, at the knuckle, or even beyond the movable fingers.
	var index=digits.front() if not digits.is_empty() else []
	reach=(scale_basis*rig.get_bone_rest(index[0]).origin).length() if not index.is_empty() else 0.
	var tilt=40.; var cant=3.
	var curl: Vector3
	var segment_length=(scale_basis*rig.get_bone_rest(index[2]).origin).length() if index.size()>=3 else 0.
	if reach>.145 or index.size()<4:
		hand_type=Hand.CRADLE
		# With a reversed or missing hinge, support the lamp lengthwise.
		tilt=36.; cant=67.
		pad=Vector3(.008,.102,.002)
		curl=Vector3(.80,.51,.44)
		if digits.size()==1:
			tilt=28.; cant=52.
			curl=Vector3(-.28,.04,.12)
	elif digits.size()>1:
		hand_type=Hand.SPLIT
		tilt=46.; cant=-10.
		pad=Vector3(.008,reach-.031,.003)
		curl=Vector3(.79,.95,.87)
	elif segment_length<.045 and thumb.is_empty():
		hand_type=Hand.SHORT
		tilt=22.; cant=0.
		pad=Vector3(.009,reach-.014,.001)
		curl=Vector3(.08,1.16,1.09)
	elif not thumb.is_empty():
		hand_type=Hand.PINCH
		pad=Vector3(.018,reach-.013,-.012)
		curl=Vector3(.51,1.36,1.24)
	else:
		hand_type=Hand.MITT
		var long_fingers=segment_length>.06
		tilt=37.; cant=0.
		pad=Vector3(.021,reach-(.034 if long_fingers else .015),.003)
		# Absolute directions around the barrel, independent of pre-curl
		# in the imported rest pose.
		curl=(Vector3(69,168,244) if long_fingers else Vector3(60,158,231))*(PI/180.)
		# On a long first segment the rigid thumb points over the lens.
		# Approach from the side so it stays against the housing instead.
		rigid_thumb=not long_fingers and (scale_basis*rig.get_bone_rest(index[1]).origin).length()>.042
		if rigid_thumb:
			tilt=20.; cant=30.
			curl=Vector3(55,160,228)*(PI/180.)
	# Some imports put a ring or index pivot beyond the end of the
	# digit. It must follow its neighbours without folding back into them.
	for chain in digits:
		var root=chain[0]
		knuckles[root]=curl
		if digits.size()==1 or chain.size()<2: continue
		var segment=rig.get_bone_rest(root).basis*rig.get_bone_rest(chain[1]).origin
		if segment.dot(e.palms.right.frame.y)<0.:
			knuckles[root]=Vector3(.21,.04,.12)
		elif "pinky" in rig.get_bone_name(root).to_lower():
			knuckles[root]=Vector3(.98,.79,.62) if hand_type==Hand.CRADLE else Vector3(.28,.73,1.11)
	lamp_frame=Basis(Vector3.BACK,deg_to_rad(-tilt))*Basis(Vector3.UP,deg_to_rad(-cant))*FLAT

# Turn the entire grip (including the thumb and contact normal) around
# the item's long axis. A bottle presents the thumb, a torch the knuckles.
func barrel_frame(key: String) -> Basis:
	var turn=0.
	if key=="water":
		match hand_type:
			Hand.PINCH: turn=1.04
			Hand.MITT: turn=-.91
			Hand.SPLIT: turn=.2
	elif key!="flashlight": turn=.81 if rigid_thumb else -.07
	return ROUND[key]*Basis(Vector3.BACK,turn)

func palm_in_item(key: String) -> Basis:
	if key in Props.BOTTLE_GRIP: key="water"
	if key=="flashlight" and torch.active: return torch.frame
	if key in ROUND:
		var socket=lamp_frame
		if hand_type==Hand.PINCH:
			if key=="water": socket=Basis(Vector3.BACK,-.90)*FLAT
			elif key!="flashlight": socket=Basis(Vector3.BACK,-.34)*Basis(Vector3.UP,.32)*FLAT
		elif hand_type==Hand.CRADLE:
			if key=="water":
				socket=Basis(Vector3.BACK,-.81)*Basis(Vector3.UP,-.29)*FLAT if digits.size()==1 else Basis(Vector3.BACK,-.48)*Basis(Vector3.UP,-.39)*FLAT
			elif key!="flashlight": return Basis(Vector3.UP,-.88 if digits.size()==1 else -.99)*FLAT
		elif rigid_thumb and key!="flashlight" and key!="water":
			socket=Basis(Vector3.BACK,-.84)*Basis(Vector3.UP,.45)*FLAT
		return barrel_frame(key)*socket
	if key=="portable_power": return Basis(Vector3.UP,PI-.32)*FLAT
	if key in READERS: return Basis(Vector3.UP,-.07)*FLAT
	return Basis(Vector3.UP,-.40)*FLAT

func finger_angles(key: String,curl: Vector3) -> Vector3:
	if key=="flashlight": return curl
	if hand_type==Hand.CRADLE:
		if key not in ROUND and key not in READERS: return Vector3.ZERO
		return Vector3(.62,.36,.21) if digits.size()==1 else curl*.68
	if key in ROUND:
		if hand_type==Hand.MITT:
			if key=="water": return Vector3(68,138,226)*(PI/180.)
			return (Vector3(79,162,242) if rigid_thumb else Vector3(62,145,232))*(PI/180.)
		if hand_type==Hand.PINCH: return Vector3(.24,.99,.98) if key=="water" else Vector3(.46,1.36,.98)
		return curl*.67 if key=="water" else curl
	if key=="repair_pliers": return Vector3(.06,1.21,1.53)
	if key in READERS: return Vector3(-.13,.86,1.12)
	if key in ["muffin","repair_stock"]: return Vector3(-.13,.36,.42)
	return Vector3(-.23,.05,.12)

func thumb_path(key: String) -> Array:
	if hand_type==Hand.CRADLE:
		if key=="flashlight": return CRADLE_THUMB
		return CRADLE_PINCH if key in ROUND or key in READERS else []
	if key in ROUND:
		if hand_type==Hand.SPLIT: return LONG_THUMB
		if key=="water": return BOTTLE_THUMB
		return TORCH_THUMB if key=="flashlight" else CELL_THUMB
	if key=="repair_pliers": return PLIERS_THUMB
	if key in READERS: return READER_THUMB
	return []

# Rotate the forearm about its own length, then give the wrist just the
# remaining bend. Twisting the hand alone pinches the cuff down to a point.
static func align_wrist(e,c: Dictionary,target: Basis):
	var elbow=e.world_pose(c.forearm)
	var axis=(e.world_pose(c.hand).origin-elbow.origin).normalized()
	var neutral=(elbow.basis*e.rig.get_bone_rest(c.hand).basis).orthonormalized()
	var delta=(target*neutral.inverse()).get_rotation_quaternion()
	var twist=2.*atan2(axis.dot(Vector3(delta.x,delta.y,delta.z)),delta.w)
	e.orient(c.forearm,Basis(axis,twist)*elbow.basis.orthonormalized())
	e.orient(c.hand,target)

func pose(e):
	var key="water" if e.current_item in Props.BOTTLE_GRIP else e.current_item
	var c=e.chains.right
	var shoulder=e.world_pose(c.arm).origin
	var elbow=e.world_pose(c.forearm).origin
	var wrist=e.world_pose(c.hand).origin
	var lower=smoothstep(0.,1.,e.player.held_item.lowered)
	var front=e.flashlight_skin_to_rig()*e.actor.global_basis.orthonormalized()*Basis(Vector3.UP,PI)
	var item=front*Basis(Vector3.RIGHT,-1.3*lower)
	if key=="portable_power": item*=Basis(Vector3.UP,PI)
	if torch.active: item*=Basis(Vector3.BACK,-.22)
	var palm=item*palm_in_item(key)
	# Keep the elbow below and outside the grip. The two source lengths
	# stay intact even when the locomotion pose moves the shoulder.
	var upper=front*Vector3(.37,-.78,-.5).normalized()
	var fore=(palm.y+item*Vector3(.07,-.12,-.35)).normalized()
	if torch.active:
		upper=front*Vector3(.34,-.68,-.63).normalized()
		fore=(palm.y+item*Vector3(.13,.33,-.31)).normalized()
	var joint=shoulder+upper*shoulder.distance_to(elbow)
	var aim=joint+fore*elbow.distance_to(wrist)
	e.swing(c.arm,c.forearm,joint)
	e.swing(c.forearm,c.hand,aim)
	e.hand_error=e.world_pose(c.hand).origin.distance_to(aim)
	align_wrist(e,c,palm*e.palms.right.frame.inverse())
	if torch.active:
		# This grip already contains all five curls. Cancel the locomotion
		# clip on the finger chains instead of bending the closed hand twice.
		for chain in digits:
			for bone in chain: e.rig.reset_bone_pose(bone)
		for bone in thumb: e.rig.reset_bone_pose(bone)
		torch.seat(e)
		return
	var round_grip=key in ROUND
	var barrel=item*barrel_frame(key) if round_grip else item
	for chain in digits:
		var angles=finger_angles(key,knuckles[chain[0]])
		for i in mini(3,chain.size()-1):
			var bone=chain[i]
			e.rig.reset_bone_pose(bone)
			var bend=angles[i]
			if round_grip and hand_type==Hand.MITT:
				var segment=barrel.inverse()*(e.world_pose(chain[i+1]).origin-e.world_pose(bone).origin)
				bend-=atan2(segment.y,-segment.x)
			e.orient(bone,Basis(-palm.z,bend)*e.world_pose(bone).basis.orthonormalized())
	var path=thumb_path(key)
	var thumb_frame=palm if hand_type==Hand.CRADLE and key!="flashlight" else barrel
	for i in mini(3,thumb.size()-1):
		var bone=thumb[i]
		e.rig.reset_bone_pose(bone)
		if not path.is_empty():
			e.swing(bone,thumb[i+1],e.world_pose(bone).origin+thumb_frame*path[i])
		elif i==0 and hand_type!=Hand.CRADLE:
			e.orient(bone,Basis(palm.z,.6)*e.world_pose(bone).basis.orthonormalized())

func mount(key: String,skin: Dictionary,box: AABB) -> Transform3D:
	if key in Props.BOTTLE_GRIP: key="water"
	var basis=skin.basis
	var wrist=skin.skin_hand.origin
	var palm=palm_in_item(key)
	if key in ROUND:
		var section=barrel_frame(key)
		var radius=box.size.x*.5 if key=="water" else box.size.y*.5
		if hand_type in [Hand.MITT,Hand.CRADLE]:
			# The shared digit's first pivot can be inside the palm. Seat the
			# cylinder across the pad, not on the moving end of that hinge.
			var thickness=clampf((basis*palm.x).dot(skin.vertex-wrist),.014,.025)
			var at=Vector3(thickness+radius-.005,clampf(reach-.019,.037,.11),.005)
			if hand_type==Hand.CRADLE:
				if digits.size()==1: at=Vector3(thickness+radius,.151,-.009)
				elif key!="water": at=Vector3(thickness+radius-.001,.127,-.009)
			elif rigid_thumb and key!="water": at=Vector3(thickness+radius+.001,reach+.001,-.015)
			return Transform3D(basis,wrist+basis*(palm*at-box.get_center()))
		var contact=section.y*(radius+.001)
		if hand_type==Hand.PINCH: contact+=section.x*.003
		return Transform3D(basis,skin.vertex+basis*(contact-box.get_center()))
	var depth=clampf(reach-.006 if reach>.085 else reach+.021,.065,.114)
	var offset=palm.y*depth
	if hand_type==Hand.CRADLE and key in READERS: offset.x-=.063 if digits.size()==1 else .024
	if key=="repair_pliers": offset.z-=.057
	elif key in READERS:
		offset.z-=.032
		offset.x+=.012 if key=="lure" else .005
	var inverse=basis.inverse()
	var height=-INF
	for point in skin.points:
		var local=inverse*(point-wrist)
		if absf(local.z)<minf(.033,box.size.z*.5) and absf(local.x-offset.x)<box.size.x*.5:
			height=maxf(height,local.y)
	if height==-INF: height=basis.y.dot(skin.vertex-wrist)
	offset.y=height+(-.001 if key=="repair_pliers" else .001)-box.position.y
	return Transform3D(basis,wrist+basis*offset)
