extends Node3D
## A public die on the actual right forearm. Read the final IK pose, never
## drive the hand (the same actor may be lifting a bowl, radio or ticket).
const Strap=preload("res://scripts/campaign/intake_strap.gd")
const Digits=preload("res://scripts/campaign/safe07_digits.gd")
const Motion=preload("res://scripts/actor_motion.gd")
var strap=Strap.new()
var outward: Vector3
var distance: float
var rig: Skeleton3D
var elbow=-1
var hand=-1
var number: Digits

static func wear(actor,serial: String):
	if not is_instance_valid(actor) or not is_instance_valid(actor.skeleton): return null
	var band=new()
	actor.add_child(band)
	band.fit(actor.skeleton,serial)
	return band

func fit(skeleton: Skeleton3D,serial: String):
	name="AdmissionBand"
	rig=skeleton
	hide()
	for i in rig.get_bone_count():
		match Motion.tag(rig.get_bone_name(i)):
			"right_forearm": elbow=i
			"right_hand": hand=i
	if hand<0 or elbow<0: return
	number=strap.install(self,serial)
	# Bind the window to the forearm in rest space. Projecting the actor's
	# forward vector every frame flips the number when the arm points ahead.
	var fore=rig.global_transform*rig.get_bone_global_rest(elbow)
	var span=rig.to_global(rig.get_bone_global_rest(hand).origin)-fore.origin
	distance=Strap.setback(span.length())
	var radius=clampf(span.length()*.149,.031,.039)
	strap.resize(Vector2(radius,radius*.93))
	var top=get_parent().global_basis.orthonormalized().z.slide(span.normalized())
	if top.length_squared()<.01: top=get_parent().global_basis.y.slide(span.normalized())
	outward=fore.basis.inverse()*top.normalized()
	rig.skeleton_updated.connect(follow)
	follow()

func follow():
	if not is_inside_tree() or not rig.is_inside_tree(): return
	var wrist=rig.to_global(rig.get_bone_global_pose(hand).origin)
	var forearm=rig.global_transform*rig.get_bone_global_pose(elbow)
	var axis=(wrist-forearm.origin).normalized()
	if axis.length_squared()<.9: return
	var front=(forearm.basis*outward).slide(axis).normalized()
	global_transform=Transform3D(Basis(axis.cross(front),axis,front),wrist-axis*distance)
	show()
