extends "res://scripts/actor_equipment.gd"
## A single right hand offers the loaves. The apron, belt and headwear
## follow the staff skeleton even outside the last daylight shopping route.
const Tailor=preload("res://scripts/campaign/flour_apron.gd")
var head=-1
var hip=-1
var neck=-1
var fingertip=-1
var second=-1
var hat: MeshInstance3D
var apron: MeshInstance3D
var offer=0.
var show_stock=false
var grip=Transform3D.IDENTITY
var palm_contact_ready=false

static func uniform(avatar):
	var skeleton=avatar.skeleton
	if not is_instance_valid(skeleton): return null
	var current=skeleton.get_node_or_null("DinerShift")
	if current: return current
	var cook=new()
	cook.attach(avatar)
	return cook

func attach(avatar):
	actor=avatar; rig=avatar.skeleton
	chains={"right":{},"left":{}}
	for i in rig.get_bone_count():
		var tag=actor.Motion.tag(rig.get_bone_name(i))
		if tag=="head": head=i
		elif tag=="hips": hip=i
		elif tag=="neck": neck=i
		elif "_" in tag: chains[tag.get_slice("_",0)][tag.get_slice("_",1)]=i
		var joint=rig.get_bone_name(i).to_lower()
		if joint.ends_with("righthandindex1"): fingertip=i
		elif joint.ends_with("righthandindex2"): second=i
	name="DinerShift"
	active=false
	rig.add_child(self)
	set_process(false)
	if not chains.right.has_all(["arm","forearm","hand"]) or not chains.left.has("arm") or mini(hip,mini(head,neck))<0: return
	var cut=Tailor.new()
	cut.hat()
	hat=cut.mount(self,"LinenCap",1,30.)
	cut=Tailor.new()
	cut.bib()
	apron=cut.mount(self,"FlourApron",1,30.)
	rig.skeleton_updated.connect(stitch)
	stitch()

func hand_over(stock: bool,draw: float,delta: float):
	show_stock=stock
	offer=move_toward(offer,draw,delta*(3.6 if stock else 2.4))
	active=stock or offer>0.

func _process_modification_with_delta(_delta: float):
	if not is_instance_valid(apron): return
	var arm=chains.right
	var h=smoothstep(.0,1.,offer)
	var target=Vector3(-.308,1.029,.145).lerp(Vector3(-.122,1.304,.422),h)
	var wrist=world_pose(arm.hand).origin
	var blend=1. if show_stock else smoothstep(0.,.94,offer)
	solve("right",wrist.lerp(actor.to_global(target),blend))
	if fingertip<0: return
	wrist=world_pose(arm.hand).origin
	var first=world_pose(fingertip).origin
	var tip=wrist+actor.global_basis*Vector3(.026,-.048,.034)
	swing(arm.hand,fingertip,first.lerp(tip,blend))
	if second>=0:
		first=world_pose(fingertip).origin
		var bend_to=first+actor.global_basis*Vector3(.03,-.021,-.022)
		swing(fingertip,second,world_pose(second).origin.lerp(bend_to,blend))

func stitch():
	# Read *after* the modifier, the same joints consumed by Skin.
	if not is_instance_valid(hat) or not actor.visible: return
	var center=world_pose(hip).origin
	var upright=(world_pose(neck).origin-center).normalized()
	var across=world_pose(chains.left.arm).origin-world_pose(chains.right.arm).origin
	var lateral=across.slide(upright).normalized()
	var scale_in_world=actor.global_basis.get_scale().abs()
	apron.global_transform=Transform3D(Basis(lateral,upright,lateral.cross(upright)).scaled_local(scale_in_world),center)
	var crown=world_pose(head)
	var base=(rig.global_basis*rig.get_bone_global_rest(head).basis).orthonormalized()
	var turn=crown.basis.orthonormalized()*base.inverse()
	var cap_pose=turn*actor.global_basis
	hat.global_transform=Transform3D(cap_pose.scaled_local(Vector3(.968,.79,.964)),crown.origin+cap_pose*Vector3(0,.056,-.002))
	if fingertip>=0:
		var hook=world_pose(fingertip).origin
		if second>=0: hook=hook.lerp(world_pose(second).origin,.38)
		grip=Transform3D(Basis(Vector3.UP,actor.global_rotation.y),hook)
		palm_contact_ready=true
