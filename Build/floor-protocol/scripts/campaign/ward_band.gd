extends Node3D
## A public die on the actual right forearm. Read the final IK pose, never
## drive the hand (the same actor may be lifting a bowl, radio or ticket).
const Print=preload("res://scripts/campaign/safe07_reception_print.gd")
const Digits=preload("res://scripts/campaign/safe07_digits.gd")
const Motion=preload("res://scripts/actor_motion.gd")
static var casting: ArrayMesh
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
	if not casting:
		var mould=preload("res://scripts/campaign/intake_strap.gd").new()
		mould.bracelet()
		casting=mould.bake()
	var shell=MeshInstance3D.new()
	shell.mesh=casting
	shell.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shell)
	Print.inset(self,Vector3(.003,0,.0524),Vector2(.069,.034),true)
	number=Digits.put(self,Vector3(.003,.0005,.0528),serial,.0132,Color("092654"),.049)
	rig.skeleton_updated.connect(follow)
	follow()

func follow():
	if not is_inside_tree() or not rig.is_inside_tree(): return
	var wrist=rig.to_global(rig.get_bone_global_pose(hand).origin)
	var forearm=rig.to_global(rig.get_bone_global_pose(elbow).origin)
	var axis=(wrist-forearm).normalized()
	if axis.length_squared()<.9: return
	var axes=get_parent().global_basis.orthonormalized()
	var front=(axes.z+axes.y*.42).slide(axis)
	if front.length_squared()<.01: front=axes.x.slide(axis)
	front=front.normalized()
	global_transform=Transform3D(Basis(axis.cross(front),axis,front),wrist-axis*.062)
	show()
