extends "res://scripts/campaign/paired_arm_view.gd"
## The bound cloth is a single world object. Each participant solves
## both hands against its webbing, including the remote avatar in CCTV.
const Bundle=preload("res://scripts/campaign/quarantine_bundle.gd")
const Palm=preload("res://scripts/campaign/palm_relief.gd")
var owner_ref: WeakRef
var contact={}
var roll={}

func build(director,p):
	owner_ref=weakref(director)
	player=p; equipment=p.equipment; rig=equipment.rig
	name="ClothContacts"; view_name="QuarantineSleeves"
	for side in ["left","right"]:
		if not equipment.chains.has(side) or not equipment.palms.has(side): continue
		roll[side]=-1.
		for mesh in player.avatar.model.find_children("*","MeshInstance3D",true,false):
			if not mesh.skin or mesh.get_node_or_null(mesh.skeleton)!=rig: continue
			var dorsal=Palm.nail_axis(mesh,rig,equipment.chains[side].hand)
			if dorsal.is_zero_approx(): continue
			roll[side]=signf(dorsal.dot(equipment.palms[side].frame.x))
			break
	rig.skeleton_updated.connect(capture)

func usable() -> bool:
	if not owner_ref or not is_instance_valid(player) or not is_instance_valid(equipment) or equipment!=player.equipment or rig!=equipment.rig or roll.size()!=2: return false
	if player.inventory.equipped!="contaminated_parcel" or player.downed or player.hidden or player.captured or player.traversing: return false
	var director=owner_ref.get_ref()
	return director!=null and is_instance_valid(director.package) and director.carrying(player.peer_id)

func _process_modification_with_delta(_delta: float):
	if not usable(): return
	var pose=owner_ref.get_ref().cradle(player)
	var support=pose.basis*Basis(Vector3.RIGHT,Bundle.CRADLE)
	for side in roll:
		var chain=equipment.chains[side]
		var sign_x=signf(player.avatar.to_local(equipment.world_pose(chain.arm).origin).x)
		var up=support.y
		var fingers=(support.z-support.x*sign_x*.137).normalized()
		var face=up*(-roll[side])
		cup(side,face,fingers)
		var bearing=Bundle.foot(sign_x)
		# The base of the thumb is also weighted to the forearm.
		# Reseat the nearest skin point after pronating the wrist.
		for pass_id in 3:
			var rest=equipment.palm_contact(side,support,1,1.)
			var at=pose*bearing-support*rest
			if pass_id and at.distance_squared_to(equipment.world_pose(chain.hand).origin)<.000001: break
			if not pass_id: equipment.reach_with_clavicle(chain,at)
			equipment.solve(side,at)
			cup(side,face,fingers)
		contact[side]=bearing

func capture():
	if not usable():
		contact.clear()
		if is_instance_valid(arms): arms.hide()
		return
	var director=owner_ref.get_ref()
	director.package.global_transform=director.cradle(player)
	show_hands()

func cup(side: String,face: Vector3,fingers: Vector3):
	open_hand(side,face,fingers)
	for index in equipment.palms[side].fingers:
		var axis=face.cross(fingers)
		var curl=[0.,.085,.29,.24][mini(3,int(index[1]))]
		equipment.orient(index[0],Basis(axis,curl*roll[side])*equipment.world_pose(index[0]).basis.orthonormalized())
