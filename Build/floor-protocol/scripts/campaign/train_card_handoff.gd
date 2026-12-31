extends SkeletonModifier3D
## The last modifier on the seated actor owns hand contact. There is no
## camera-relative shoulder: the eyes, the card and the train can all turn
## independently. Time comes from the saved journey, including after rejoin.
const Form=preload("res://scripts/campaign/five_day_medical_card.gd")
const Wound=preload("res://scripts/campaign/five_day_wound_visuals.gd")
const Seat=preload("res://scripts/campaign/train_seat_pose.gd")
const REST=Vector3(.213,.718,-.192)
const CATCH=Vector3(.274,.89,-.351)
const READ=Vector3(.198,.865,-.323)
# Keep the near edge 53 mm beyond the wrist, over the palm rather than
# across the sleeve. The right corner stays inside the finger fan.
const CORNER=Vector3(-.134,.03,-.148)
const CONTACT=3.92
const RELEASE=4.28
var eq
var paper: Node3D
var mount: Node3D
var wrap=Wound.new()
var seconds:=0.
var giver: Giver
var thumb:=PackedInt32Array()
var seam:=Vector3.ZERO

# The riding skin normally stops below the collarbones. Include the whole
# shirt and both shoulder binds; only the head/neck stay out of the lens.
class SeatedBody extends "res://scripts/campaign/ride_body.gd":
	func member(e,bone: int) -> bool:
		if bone<0 or bone>=e.rig.get_bone_count(): return false
		while bone>=0:
			if e.actor.Motion.tag(e.rig.get_bone_name(bone)) in ["head","neck"]: return false
			bone=e.rig.get_bone_parent(bone)
		return true

# Place the underside against the highest real pad in the paper footprint,
# not the wrist origin or a fingertip outside the page.
class Page:
	const Palm=preload("res://scripts/campaign/ward_push.gd")

	static func support(solver,points: PackedVector3Array,center: Vector3) -> float:
		var half:=Form.SIZE*.5
		var top: float=-INF
		for point in points:
			if absf(point.x-center.x)<=half.x and absf(point.z-center.z)<=half.y:
				top=maxf(top,point.y)
		# The trim can cross a long facet between the wrist and a knuckle.
		# Cache topology, not the position of an animated hand.
		var skin: Dictionary=solver.palms.right
		if not skin.has("page_edges"): skin.page_edges=Palm.edges(skin)
		for pair: Vector2i in skin.page_edges:
			var a:=points[pair.x]-center
			var b:=points[pair.y]-center
			if maxf(a.y,b.y)+center.y<=top: continue
			for edge in [-1.,1.]:
				var x: float=edge*half.x
				var z: float=edge*half.y
				if (a.x<x)!=(b.x<x):
					var cut:=a.lerp(b,(x-a.x)/(b.x-a.x))
					if absf(cut.z)<=half.y: top=maxf(top,cut.y+center.y)
				if (a.z<z)!=(b.z<z):
					var cut:=a.lerp(b,(z-a.z)/(b.z-a.z))
					if absf(cut.x)<=half.x: top=maxf(top,cut.y+center.y)
		return top

	static func on_palm(solver,heel: Vector3,axes: Basis,center: Vector3) -> Transform3D:
		var top:=support(solver,solver.palm_points("right",axes),center)
		if is_finite(top): center.y=top+.002
		return Transform3D(axes,heel+axes*center)

# The helper keeps the seated clip (a full-body "offer" would stand them
# up). The nurse can lean from the hips without unplanting either shoe.
class Giver extends "res://scripts/campaign/clinic_hands.gd":
	var seat: Node3D
	var approach:=Transform3D.IDENTITY
	var letting_go:=0.
	var reaching:=0.
	var presented:=Transform3D.IDENTITY

	func _process_modification_with_delta(_delta: float):
		if not is_instance_valid(seat) or not palms.has("right"): return
		var page: Transform3D=seat.global_transform*approach
		var tilt: float=(.09 if seated else .18+.32*reaching)*(1.-letting_go)
		lean(tilt)
		look_at_work(page.origin,tilt,1.-letting_go)
		# Present the far edge; leave the near right corner for the
		# patient's fingers, even while both palms are under the sheet.
		var corner:=Vector3(.023,-.029,-.134)
		var at:=page*corner
		if seated:
			# Across a wide aisle, extend only as far as the real arm allows.
			at=actor.to_global(Vector3(-.17,.749,.242)).lerp(at,reaching)
		var back:=actor.to_global(Vector3(-.19,.715,.214) if seated else Vector3(-.25,.91,.095))
		at=at.lerp(back,letting_go)+page.basis*Vector3(.063,-.052,-.043)*sin(PI*letting_go)
		var fingers: Vector3=page.basis*Vector3(-.76,0.,.65).normalized()
		cradle("right",at,fingers,page.basis.y)
		# Store seat space, never last frame's world position on a moving train.
		page=Page.on_palm(self,world_pose(chains.right.hand).origin,page.basis,-corner)
		presented=seat.global_transform.affine_inverse()*page

func bind(e,frame: Node3D,sheet: Node3D,body: SeatedBody) -> void:
	eq=e
	paper=sheet
	name="TrainPatientGrip"
	mount=Node3D.new()
	mount.name="SeatedPatient"
	frame.add_child(mount)
	wrap.setup_arm(mount)
	wrap.view_rig=eq.rig
	for i in eq.rig.get_bone_count():
		var joint: String=eq.rig.get_bone_name(i).to_lower()
		if "righthandthumb1" in joint or "righthandthumb2" in joint: thumb.append(i)
	# Only the bandage cutter needs the right-arm subset. Never render it.
	eq.copy_arm("right",mount,wrap.meshes)
	for row in wrap.meshes: row.copy.hide()
	if body:
		wrap.patient_arm=body
		wrap.first_person_layers(true)
		wrap.view_light.position=Vector3(.03,.085,-.235)
		wrap.view_light.show()
	eq.rig.add_child(self)

func detach() -> void:
	active=false
	if is_instance_valid(mount): mount.hide()
	if is_instance_valid(giver): giver.active=false
	queue_free()

func _exit_tree() -> void:
	# A disconnected player can take the skeleton out of the tree before
	# the train gets another visuals tick. The frame and giver outlive it.
	release_giver()
	if is_instance_valid(mount): mount.queue_free()

func release_giver() -> void:
	if is_instance_valid(giver):
		giver.active=false
		giver.queue_free()
	giver=null

func sync(t: float,donor) -> void:
	seconds=t
	var p=eq.player
	mount.global_transform=p.global_transform.translated_local(Vector3.UP*Seat.EYE)
	if is_instance_valid(wrap.patient_arm):
		wrap.view_light.light_energy=.08+.17*raised(t)
	var peer:=donor is CharacterBody3D
	var avatar=donor.avatar if peer else donor
	if is_instance_valid(giver) and (not is_instance_valid(avatar) or giver.actor!=avatar or t>=5.15):
		release_giver()
	if not is_instance_valid(avatar) or not is_instance_valid(avatar.skeleton) or t>=5.15: return
	if not is_instance_valid(giver):
		giver=Giver.new()
		giver.seat=p
		giver.seated=peer
		giver.bind(avatar)
		giver.prepare()
		giver.presented=offer(t)
	giver.approach=offer(t)
	giver.reaching=smoothstep(1.52,3.52,t)
	giver.letting_go=smoothstep(RELEASE,5.15,t)
	giver.influence=1.-smoothstep(4.76,5.15,t)

static func offer(t: float) -> Transform3D:
	var reach:=smoothstep(1.52,3.52,t)
	var at:=Vector3(.441,1.075,-.608).lerp(CATCH+Basis(Vector3.RIGHT,.19)*CORNER,reach)
	at.y+=.044*sin(PI*reach)
	return Transform3D(Basis(Vector3.RIGHT,lerpf(.07,.19,reach)),at)

static func raised(t: float) -> float:
	return smoothstep(1.84,3.66,t)*(1.-smoothstep(9.5,11.44,t))

static func wrist(t: float) -> Vector3:
	var pull:=smoothstep(RELEASE,5.78,t)
	var lift:=raised(t)
	var at:=REST.lerp(CATCH.lerp(READ,pull),lift)
	at.x+=.043*sin(PI*lift)
	at.y+=.046*sin(PI*lift)+.058*sin(PI*pull)
	# Take the weight before drawing the card in, then breathe at rest.
	at.y-=.012*sin(PI*smoothstep(CONTACT,RELEASE,t))
	at.y+=.0025*sin(t*2.35)
	return at

func _process_modification_with_delta(_delta: float) -> void:
	if not is_instance_valid(eq) or not is_instance_valid(paper) or not is_instance_valid(mount): return
	var p=eq.player
	if not is_instance_valid(p) or not p.traversing: return
	var seat: Transform3D=p.global_transform
	var chain: Dictionary=eq.chains.right
	var goal:=seat*wrist(seconds)
	eq.reach_with_clavicle(chain,goal)
	eq.bend(chain.arm,chain.forearm,chain.hand,goal,seat.basis*Vector3(.78,-1.,.21))
	var elbow: Vector3=eq.world_pose(chain.forearm).origin
	var heel: Vector3=eq.world_pose(chain.hand).origin
	var axis:=elbow.direction_to(heel)
	var study:=smoothstep(RELEASE,5.84,seconds)*(1.-smoothstep(9.42,11.18,seconds))
	var pitch:=.065+.125*raised(seconds)+.43*study
	var page:=seat.basis*Basis(Vector3.RIGHT,pitch)*Basis(Vector3.FORWARD,.044*study)
	var palm:=page*Basis(Vector3.RIGHT,-.045)
	var fingers: Vector3=palm*Vector3(-.5,0.,-.866).normalized()
	var anatomy: Dictionary=eq.palms.right
	var current: Vector3=eq.world_pose(chain.hand).basis.orthonormalized()*anatomy.frame.x
	var roll:=current.slide(axis).signed_angle_to(palm.y.slide(axis),axis)
	eq.orient(chain.forearm,Basis(axis,roll*.72)*eq.world_pose(chain.forearm).basis.orthonormalized())
	eq.orient(chain.hand,Basis(palm.y,fingers,palm.y.cross(fingers))*anatomy.frame.inverse())
	for i in thumb.size():
		var rest: Quaternion=eq.rig.get_bone_rest(thumb[i]).basis.get_rotation_quaternion()
		var fold:=deg_to_rad(-25. if i==0 else 11.)*(.5+.5*raised(seconds))
		eq.rig.set_bone_pose_rotation(thumb[i],rest*Quaternion(Vector3.RIGHT,fold))
	for finger in anatomy.fingers:
		var curl: float=[0.,.087,.18,.105][finger[1]]*(1.-.65*raised(seconds))
		eq.orient(finger[0],Basis(-palm.y.cross(fingers),curl)*eq.world_pose(finger[0]).basis.orthonormalized())
	dress(elbow,heel)
	var supported:=Page.on_palm(eq,heel,page,CORNER)
	var across:=is_instance_valid(giver) and giver.seated
	var pass_amount:=smoothstep(2.26 if across else 3.12,CONTACT,seconds)
	if pass_amount>=1.:
		paper.global_transform=supported
	else:
		var source: Transform3D=seat*(giver.presented if is_instance_valid(giver) else offer(seconds))
		var sheet:=source.interpolate_with(supported,pass_amount)
		sheet.origin.y+=(.048 if across else .008)*sin(PI*pass_amount)
		# While both hands are under the paper its interpolated plane can
		# still dip through an approaching fingertip before full contact.
		if seconds>=1.84:
			var offset:=sheet.basis.inverse()*(sheet.origin-heel)
			var top:=Page.support(eq,eq.palm_points("right",sheet.basis),offset)
			if top+.002>offset.y: sheet.origin+=sheet.basis.y*(top+.002-offset.y)
		paper.global_transform=sheet

func dress(elbow: Vector3,heel: Vector3) -> void:
	var axis:=elbow.direction_to(heel)
	var center:=elbow.lerp(heel,.52)
	# The original fitted cloth turns with the forearm, not the lens.
	var joint: Basis=eq.world_pose(eq.chains.right.forearm).basis
	if seam.is_zero_approx():
		seam=joint.inverse()*(mount.global_position-center).slide(axis).normalized()
	var out: Vector3=(joint*seam).slide(axis).normalized()
	var pose:=Transform3D(Basis(axis.cross(out),axis,out),center)
	# Sample at the same root height as this frame's seated animation.
	var fitting: bool=not wrap.meshes.is_empty()
	if fitting:
		for row in wrap.meshes: row.copy.global_transform=row.source.get_ref().global_transform
	elif not wrap.pad_profiles.has("seated"): return
	wrap.local_dressing(pose,"seated",1.,true)
	if fitting:
		for row in wrap.meshes: row.copy.queue_free()
		wrap.meshes.clear()
		if not eq.player.local: wrap.first_person_layers(false)
