extends "res://scripts/campaign/five_day_board_hands.gd"
## Keep every contact on the diner's Skin. The local view has its own jacket.
var _meal: WeakRef
var meal:
	get: return _meal.get_ref() if _meal else null

func build(owner,p):
	_meal=weakref(owner); player=p; equipment=p.equipment; rig=equipment.rig
	name="PizzaOriginalHandContacts"; rig.skeleton_updated.connect(capture)
	fit_hands()

func usable() -> bool:
	return meal!=null and meal.w!=null and is_instance_valid(player) and is_instance_valid(equipment) and player.equipment==equipment and equipment.rig==rig and meal.seated(player.peer_id) and not player.downed and not player.hidden and not player.captured

# In the actor's frame +Z is forward, so a diner's right is -X.
# Keep the crust in the hand: only the tip recedes with each bite.
const RADIAL=Vector3(-.8,0,.6)
const BOARD=Basis(RADIAL,Vector3.UP,Vector3(-.6,0,-.8))
const GRIP=Vector3(.176,0,0)
# Original low-detail hand without the fitted palm panel.
const PALM_AXIS=Vector3(-.96,0,-.28)
var support_error=INF
var lip_error=INF
var palm=Vector3.ZERO
var lip=Vector3.ZERO
var captured_frame=-1
var cup_error=INF

# The fitted Skin stores width and length down the hand in UV2 (cast/hand.py).
# Recover their gradients in wrist space. The same sleeve can be bound with
# opposite wrist roll, a single Index fan, a separate thumb or five chains.
var grips={}
var jacket
var seat_vertex=[]
var dish=Basis.IDENTITY
const CUP_WRIST=Vector3(.093,.061,-.087)
const UNDER=Vector3(0,.0028,0)
const FAN=[Vector3(0,55,4),Vector3(0,104,0),Vector3(0,143,12)]
const THUMB=[Vector3(15,35,16),Vector3(33,60,19),Vector3(57,76,25)]

func fit_hands():
	var body=player.avatar.detailed_face
	if not is_instance_valid(body) or not body.mesh is ArrayMesh or body.mesh.surface_get_name(0)!="garment": return
	var data=body.mesh.surface_get_arrays(0)
	for side in ["right","left"]:
		if not equipment.palms.has(side): continue
		var hand=equipment.chains[side].hand
		for slot in body.skin.get_bind_count():
			var bone=body.skin.get_bind_bone(slot)
			if bone<0: bone=rig.find_bone(body.skin.get_bind_name(slot))
			if bone!=hand: continue
			for panel in equipment.palms[side].panels:
				if panel[0]==body.mesh and panel[1]==0:
					fit_hand(side,hand,body.skin.get_bind_pose(slot),data,panel[2])
					if grips.has(side): grips[side].slot=slot
			break

func fit_hand(side: String,hand: int,bind: Transform3D,data: Array,panel: Dictionary):
	var unit=.001/equipment.world_pose(hand).basis.x.length()
	var vertices: PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var mark: PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
	var xx=Vector3.ZERO; var xy=Vector3.ZERO; var xz=Vector3.ZERO
	var width=Vector3.ZERO; var lengthwise=Vector3.ZERO
	var base=Vector3.ZERO; var label=Vector2.ZERO
	var mid=Vector3.ZERO; var count=0; var longest=0.
	var heel=0.
	var crease=[]
	for i in panel:
		if mark[i].y>=-2.: continue
		var v=-1.-mark[i].y
		var point=(bind*vertices[i])/unit
		if v>80. and v<132. and mark[i].x<35.:
			mid+=point; count+=1
			for part in equipment.palms[side].skin[panel[i]]:
				if part[0]==hand: heel+=part[2]
			if absf(mark[i].x)<21. and v>88.: crease.append(panel[i])
		longest=maxf(longest,v)
		if base==Vector3.ZERO:
			base=point; label=mark[i]
		var d=point-base
		xx+=d*d.x; xy+=d*d.y; xz+=d*d.z
		width+=d*(mark[i].x-label.x)
		lengthwise+=d*(label.y-mark[i].y)
	if count==0 or crease.is_empty(): return
	# UV2 gradients are linear over the sculpt. Solve once, in millimetres,
	# rather than searching the whole animated hand on every camera frame.
	var inverse=Basis(xx,xy,xz).inverse()
	width=inverse*width; lengthwise=inverse*lengthwise
	var x=width.normalized()
	var y=lengthwise.slide(x).normalized()
	var z=x.cross(y)*(1. if side=="right" else -1.)
	var axes=Basis(x,y,z)
	var origin=base-x*label.x/width.length()+y*(1.+label.y)/lengthwise.length()
	origin+=z*z.dot(mid/count-origin)
	var roots={}
	for child in rig.get_bone_children(hand):
		var tag=rig.get_bone_name(child).to_lower()
		for digit in ["thumb","index","middle","ring","pinky"]:
			if digit in tag: roots[digit]=child
	if not roots.has("index"): return
	var full=roots.has("middle")
	var shared=not roots.has("thumb")
	var distal=shared and heel/count>.65
	var profile=hold(side,full,shared,longest>217.,distal)
	# Cuffs differ even between wearers of the same digit rig. Keep the
	# bearing surface fixed, without pulling the wrist off its cup mark.
	var datum=Vector3(-1,-21.7,8.3)
	if full: datum=Vector3(1,-20,14)
	elif distal: datum=Vector3(.45,-17,8.7)
	elif shared: datum=Vector3(1,-8,11) if longest>217. else Vector3(-.7,-7.2,2.1)
	var adjust=(datum-axes.transposed()*origin)*.001
	if side=="left":
		profile.offset=(profile.offset+cup_frame(profile.roll)*adjust).limit_length(.01)
	else:
		profile.frame=Basis(Vector3.RIGHT,Vector3.FORWARD,Vector3.UP)*fold_basis(profile.roll)
		profile.offset+=profile.frame*adjust
	var frame=Transform3D(axes,origin*unit)
	var joints=[]
	for digit in roots:
		var pivots=THUMB if digit=="thumb" else FAN
		var angles=profile.thumb if digit=="thumb" else profile.fingers
		var joint=roots[digit]
		var parent=Transform3D.IDENTITY
		for i in 3:
			var at=pivots[i]
			if full:
				at=Vector3(at.x,[45,66,91][i],at.z) if digit=="thumb" else [Vector3(0,107,0),Vector3(0,149,5),Vector3(0,174,14)][i]
			elif distal:
				at=[Vector3(0,115,2),Vector3(0,148,7),Vector3(0,169,19)][i]
			var pivot=frame*(at*unit)
			var bend=axes*fold_basis(angles[i])*axes.transposed()
			var rest=rig.get_bone_rest(joint)
			var folded=parent.affine_inverse()*Transform3D(bend,pivot-bend*pivot)*parent*rest
			joints.append([joint,rest,folded])
			parent*=rest
			var children=rig.get_bone_children(joint)
			if children.is_empty(): break
			joint=children[0]
	profile.joints=joints
	profile.axes=axes
	profile.cuff=frame
	# Like the finger pivots, the 3 mm inset needs the cuff's bind-space origin.
	profile.lining=frame*(Vector3.BACK*(3.*unit))
	profile.crease=crease
	grips[side]=profile

static func fold_basis(v: Vector3) -> Basis:
	return Basis(Vector3.BACK,v.z)*Basis(Vector3.UP,v.y)*Basis(Vector3.RIGHT,v.x)

static func cup_frame(roll: Vector3) -> Basis:
	return Basis(Vector3.UP,roll.z)*Basis(Vector3.UP,Vector3.BACK,Vector3.LEFT)*fold_basis(Vector3(roll.x,roll.y,0))

# Folds around the centres of the weighted sections, in radians. For a
# single shared chain the first oblique fold seats the web instead of
# rotating the thumb through the other fingers. Wrist offsets are in mm.
static func hold(side: String,full: bool,shared: bool,long_hand: bool,distal: bool) -> Dictionary:
	var left=side=="left"
	var offset: Vector3; var roll: Vector3; var first: Vector3; var curl: Vector2
	var thumb=[]
	if left:
		offset=Vector3(-5.4,-1.3,6.2); roll=Vector3(.062,-.103,-.015)
		first=Vector3(.03,.11,-.032); curl=Vector2(.308,.112)
		thumb=[Vector3(.625,-.39,.102),Vector3(-.084,-.194,-.564),Vector3(.062,-.371,.303)]
		if full:
			offset=Vector3(-5.55,-5.19,2.59); roll=Vector3(.122,-.259,-.10)
			first=Vector3(.048,.219,-.114); curl=Vector2(.473,.196)
			thumb=[Vector3(.006,-.169,.115),Vector3(-.83,-.353,-.962),Vector3(-.07,-.219,.51)]
		elif distal:
			offset=Vector3(2.34,-8.28,-2.75); roll=Vector3(.127,.08,-.14)
			first=Vector3(-.185,-.278,.005); curl=Vector2(.507,.127)
		elif shared:
			offset=Vector3(.38,-7.24,-3.69) if long_hand else Vector3(-3.2,-7.41,-.28)
			roll=Vector3(.275,-.357,-.083) if long_hand else Vector3(.264,-.331,-.206)
			first=Vector3(-.316,.491,-.411) if long_hand else Vector3(-.257,.334,-.348)
			curl=Vector2(.221,.325) if long_hand else Vector2(-.283,.573)
	else:
		offset=Vector3(171.5,-36.5,78.9); roll=Vector3(-.004,.119,-.018)
		first=Vector3(.36,-.262,.071); curl=Vector2(-.746,.067)
		thumb=[Vector3(.174,-.32,.172),Vector3(.171,-.515,-.054),Vector3(.137,-1.156,.599)]
		if full:
			offset=Vector3(182.4,-44.3,81.5); roll=Vector3(.133,.202,-.037)
			first=Vector3(-.109,-.404,.504); curl=Vector2(-.485,-.402)
			thumb=[Vector3(.062,-.535,.07),Vector3(.304,-1.308,.081),Vector3(.6,-.763,.457)]
		elif distal:
			offset=Vector3(151.8,-48.6,82.7); roll=Vector3(.294,-.07,-.119)
			first=Vector3(-.662,-.161,-.051); curl=Vector2(-.145,.727)
		elif shared:
			offset=Vector3(155.5,-47.9,88.5) if long_hand else Vector3(157.5,-32.2,90.3)
			roll=Vector3(-.14,.129,.066) if long_hand else Vector3(.001,.045,.003)
			first=Vector3(.827,-.31,-.355) if long_hand else Vector3(.352,-.285,-.187)
			curl=Vector2(-.737,-.142) if long_hand else Vector2(-.643,.023)
	return {"offset":offset*.001,"roll":roll,"thumb":thumb,"fingers":[first,Vector3.RIGHT*curl.x,Vector3.RIGHT*curl.y]}

func shape(side: String,frame: Basis,close: float):
	var fit=grips[side]
	var chain=equipment.chains[side]
	var goal=frame*fit.axes.transposed()
	var wrist=equipment.world_pose(chain.hand)
	var forearm=equipment.world_pose(chain.forearm)
	var axis=(wrist.origin-forearm.origin).normalized()
	var from=wrist.basis.orthonormalized()*fit.axes.z
	var roll=from.slide(axis).signed_angle_to(frame.z.slide(axis),axis)
	equipment.orient(chain.forearm,Basis(axis,roll*.54)*forearm.basis.orthonormalized())
	equipment.orient(chain.hand,goal)
	for entry in fit.joints:
		var pose=entry[2] if close>=1. else entry[1].interpolate_with(entry[2],close)
		rig.set_bone_pose_position(entry[0],pose.origin)
		rig.set_bone_pose_rotation(entry[0],pose.basis.orthonormalized().get_rotation_quaternion())

func lift_cup(basis: Basis,s: Dictionary):
	var seat=int(s.seats[str(player.peer_id)])
	var cup=meal.drinks.motion(s,seat)
	var take=meal.drinks.grasp(s,seat)
	var grip=cup*CUP_WRIST
	var at=Vector3(.206,.864,.366).lerp(grip,take)
	if grips.has("left"):
		# Clear the near side on the way out and back; close only after the
		# fingers have passed the sleeve. The tilted cup stays authoritative.
		var start=meal.drinks.base(seat)+Vector3(.033,.056,-.234)
		at=start.lerp(cup*(CUP_WRIST+grips.left.offset),take)
		at+=Vector3(.065+.027*take,.014,.012)*sin(PI*take)
	var goal=player.avatar.to_global(at)
	equipment.reach_with_clavicle(equipment.chains.left,goal)
	equipment.solve("left",goal)
	if grips.has("left"):
		var roll=grips.left.roll*smoothstep(.12,.87,take)
		var open=Basis(Vector3.BACK,PI*.5*(1.-smoothstep(0.,.73,take)))
		var frame=open*cup_frame(roll)
		shape("left",basis*cup.basis*frame,smoothstep(.56,1.,take))
	else:
		equipment.orient_grip("left",basis*cup.basis*Basis(Vector3.UP,-.79*take)*Basis(Vector3.BACK,-PI*.5*take)*Basis(Vector3.DOWN,Vector3.BACK,Vector3.LEFT))
	cup_error=equipment.world_pose(equipment.chains.left.hand).origin.distance_to(player.avatar.to_global(grip)) if take>.999 else INF

# Keep one bearing vertex on the palm crease for all three bites. Re-skin
# the same influences as the visible arm, not the heel or a wrist socket.
func crust_pad() -> Vector3:
	var point=Vector3.ZERO
	for part in seat_vertex:
		point+=(rig.get_bone_global_pose(part[0])*part[1])*part[2]
	return player.avatar.detailed_face.global_transform*point

func lift_slice(target: Vector3):
	var fit=grips.right
	var frame=dish*fit.frame
	var arm=equipment.chains.right
	var source=player.avatar.detailed_face
	var to_rig=rig.global_transform*source.global_transform.affine_inverse()
	var orient=to_rig.basis.orthonormalized()
	if seat_vertex.is_empty():
		shape("right",orient*frame,1.)
		var offsets=equipment.palm_points("right",orient*dish)
		var nearest=INF
		for i in fit.crease:
			var gap=(fit.offset+offsets[i]).distance_squared_to(GRIP-UNDER)
			if gap<nearest:
				nearest=gap
				seat_vertex=equipment.palms.right.skin[i]
				fit.anchor=offsets[i]+UNDER
	var goal=to_rig*(target-dish*fit.anchor)
	equipment.reach_with_clavicle(arm,goal)
	equipment.solve("right",goal)
	shape("right",orient*frame,1.)

func _process_modification_with_delta(_delta: float):
	if not usable() or not equipment.palms.has("right"): return
	var s=meal.c.public.five_day.world.pizza
	var amount=meal.mouth_amount()
	var basis=player.avatar.global_basis.orthonormalized()
	var bite=meal.bite()
	var face=equipment.pizza_mouth()
	lip=face.get("point",player.avatar.to_global(Vector3(0,1.07,.15)))
	lift_cup(basis,s)
	# A bite removes geometry on the retreat. Finish that same stroke
	# before advancing the crust, so the shortening never kicks the wrist.
	var depth=meal.Slice.BITTEN[bite]
	if bite>0:
		var settle=2.6 if bite==1 else 5.
		depth=lerpf(meal.Slice.BITTEN[bite-1],depth,smoothstep(settle-.25,settle,s.elapsed))
	var lift=sin(amount*PI)
	dish=basis*BOARD*Basis(Vector3.BACK,-.092*amount)*Basis(Vector3.RIGHT,.048*lift)
	var pickup=player.avatar.to_global(Vector3(-.19,.908,.46))
	var to_mouth=lip+dish*Vector3(GRIP.x-depth,-.014,0)
	var target=pickup.lerp(to_mouth,amount)+Vector3.UP*.04*lift
	if grips.has("right"):
		lift_slice(target)
		return
	# Original non-detailed skins have no marked finger panels.
	equipment.orient_pizza_grip(PALM_AXIS)
	for i in 2:
		var support=equipment.pizza_skin_support(dish)
		if support.is_empty(): return
		var wrist=equipment.world_pose(equipment.chains.right.hand).origin
		var goal=wrist+target-support.point
		equipment.reach_with_clavicle(equipment.chains.right,goal)
		equipment.solve("right",goal)
		equipment.orient_pizza_grip(PALM_AXIS)

func build_arms():
	if grips.has_all(["left","right"]):
		player.arm_motion.fit_hand(equipment)
		jacket=preload("res://scripts/campaign/booth_sleeves.gd").new()
		jacket.cut(player.arm_motion.hand)
	super.build_arms()
	if jacket: jacket.mount(arms,copies,player.avatar.detailed_face)

func extract(source: MeshInstance3D) -> Dictionary:
	if jacket and source==player.avatar.detailed_face:
		return jacket.palms(source,grips)
	return super.extract(source)

func update_arms():
	# Seated blends the hips down 58 cm. Do not expose standing shoulders
	# above the eye during that blend or a stale pose after resuming.
	if not usable() or float(meal.c.public.five_day.world.pizza.elapsed)<.23 or captured_frame<Engine.get_process_frames()-1:
		if is_instance_valid(arms): arms.hide()
		return
	super.update_arms()

func capture():
	if not usable():
		if is_instance_valid(arms): arms.hide()
		return
	if not meal.slices.has(player.peer_id): return
	var vertex: Vector3
	if not seat_vertex.is_empty():
		vertex=crust_pad()
		palm=vertex+dish*UNDER
	else:
		var support=equipment.pizza_skin_support(dish)
		if support.is_empty(): return
		palm=support.point; vertex=support.vertex
	var pose=Transform3D(dish,palm-dish*GRIP)
	var bite=meal.bite()
	for piece in meal.slices[player.peer_id]: piece.global_transform=pose
	var held=meal.slices[player.peer_id][bite]
	support_error=(held.global_transform*GRIP).distance_to(vertex)
	lip_error=(held.global_transform*Vector3(meal.Slice.BITTEN[bite],.014,0)).distance_to(lip)
	captured_frame=Engine.get_process_frames()
	update_arms()
	if jacket and arms.visible: jacket.follow(self)
