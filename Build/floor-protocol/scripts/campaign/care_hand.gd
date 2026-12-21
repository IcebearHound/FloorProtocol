extends Node3D
## The patient's right arm stays protected. Support each real object on
## the other palm, using this player's own skin and joint lengths.
var original: Skeleton3D
var rig: Skeleton3D
var solver
var copies=[]
var contact: Vector3
var dorsal=Vector3.ZERO
var mark=Vector3.ZERO
var roll=-1.

const Jacket=preload("res://scripts/campaign/insulating_cuff.gd")
var cuff=[]

func build(p):
	hide()
	var equipment=p.equipment
	original=equipment.rig
	if not equipment.chains.has("left") or not equipment.palms.has("left"): return
	cuff=Jacket.install(self)
	for piece in cuff:
		piece.layers=2
		piece.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	rig=Skeleton3D.new()
	add_child(rig)
	for bone in original.get_bone_count():
		rig.add_bone(original.get_bone_name(bone))
		rig.set_bone_parent(bone,original.get_bone_parent(bone))
		rig.set_bone_rest(bone,original.get_bone_rest(bone))
	rig.reset_bone_poses()
	solver=equipment.get_script().new()
	rig.add_child(solver)
	solver.active=false; solver.process_mode=Node.PROCESS_MODE_DISABLED
	solver.rig=rig; solver.actor=p.camera
	solver.chains={"left":equipment.chains.left}
	solver.palms={"left":equipment.palms.left}
	for source in p.avatar.model.find_children("*","MeshInstance3D",true,false):
		if not source.mesh or not source.skin or source.get_node_or_null(source.skeleton)!=original: continue
		var nails=preload("res://scripts/campaign/palm_relief.gd").nail_axis(source,original,equipment.chains.left.hand)
		if not nails.is_zero_approx():
			dorsal=nails
			roll=signf(nails.dot(equipment.palms.left.frame.x))
		var mesh=equipment.build_well_arm_mesh(source,"left").mesh
		if not mesh.get_surface_count(): continue
		var skin=MeshInstance3D.new()
		add_child(skin)
		skin.mesh=mesh; skin.skin=source.skin; skin.skeleton=skin.get_path_to(rig)
		skin.layers=2; skin.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		skin.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		copies.append([source,skin])

func support(p,model: Node3D,base: Basis,box: AABB,item: String):
	if copies.is_empty(): return
	var chain=solver.chains.left
	var eye: Transform3D=p.camera.global_transform
	var at=Vector3(-.275,-.20,-.44)
	if item=="dressing": at=Vector3(-.194,-.113,-.337)
	elif item=="dirty_canvas": at=Vector3(-.312,-.167,-.49)
	at.y+=.004*sin(p.game.campaign.public.total_time*3.2)
	rig.reset_bone_poses()
	rig.global_transform=eye*Transform3D(Basis(Vector3.UP,PI),Vector3.ZERO)*p.avatar.global_transform.affine_inverse()*original.global_transform
	rig.global_position+=eye*Vector3(-.392,-.24,-.134)-solver.world_pose(chain.arm).origin
	solver.solve("left",eye*at)
	var frame=eye.basis*Basis.from_euler(Vector3(.34,-.12,.085))
	var forward: Vector3=frame*Vector3(.68,0.,-.733).normalized()
	var normal=-frame.y*roll
	var palm=Basis(normal,forward,normal.cross(forward))
	var anatomy=solver.palms.left
	solver.orient(chain.hand,palm*anatomy.frame.inverse())
	for finger in anatomy.fingers:
		var angle=[0.,.12,.16,.12][mini(int(finger[1]),3)]
		solver.orient(finger[0],Basis(palm.z,angle*roll)*solver.world_pose(finger[0]).basis.orthonormalized())
	Jacket.follow(cuff,{"shoulder":solver.world_pose(chain.arm),"forearm":solver.world_pose(chain.forearm),"skin_hand":solver.world_pose(chain.hand),"palm":Transform3D(frame,Vector3.ZERO)})
	for row in copies:
		row[1].global_transform=rig.global_transform*original.global_transform.affine_inverse()*row[0].global_transform
		row[1].visible=row[0].visible
	contact=solver.world_pose(chain.hand).origin+frame*solver.palm_contact("left",frame,1,1)
	var scale_factor=.63 if item=="dirty_canvas" else 1.
	var foot=Vector3(box.get_center().x,box.position.y,box.get_center().z)
	var support_frame=frame.scaled(Vector3.ONE*scale_factor)
	model.global_transform=Transform3D(support_frame*base,contact-support_frame*foot)
	show()

# Work along the fitted cloth, rather than animating in screen pixels.
# source is the original player's left sleeve, skin and palm.
func wrap(p,arm: Transform3D,progress: float,amount: float,edge: Vector3):
	if copies.is_empty(): return
	var eye: Transform3D=p.camera.global_transform
	var chain=solver.chains.left
	rig.reset_bone_poses()
	rig.global_transform=eye*Transform3D(Basis(Vector3.UP,PI),Vector3.ZERO)*p.avatar.global_transform.affine_inverse()*original.global_transform
	rig.global_position+=eye*Vector3(-.29,-.32,-.18)-solver.world_pose(chain.arm).origin
	var phase=TAU*6.*progress
	var forward: Vector3=(eye.basis*Vector3(.88,.32+.14*sin(phase),-.38)).normalized()
	var target=edge-forward*.078
	var lowered=eye*Vector3(-.16,-.54,-.21)
	solver.solve("left",lowered.lerp(target,smoothstep(0.,1.,amount)))
	var normal=arm.basis.z.slide(forward).normalized()*roll
	var frame=Basis(normal,forward,normal.cross(forward))
	var anatomy=solver.palms.left
	solver.orient(chain.hand,frame*anatomy.frame.inverse())
	for finger in anatomy.fingers:
		var angle=[0.,.074,.18,.12][mini(int(finger[1]),3)]
		solver.orient(finger[0],Basis(frame.z,angle*roll)*solver.world_pose(finger[0]).basis.orthonormalized())
	# Translate the isolated view rig by the residual, preserving the elbow
	# bend and all finger rotations. Skin contact follows the growing lap.
	mark=edge
	var actual=solver.world_pose(chain.hand).origin+arm.basis*solver.palm_contact("left",arm.basis,2,-1.)
	rig.global_position+=(edge-actual)*smoothstep(0.,1.,amount)
	Jacket.follow(cuff,{"shoulder":solver.world_pose(chain.arm),"forearm":solver.world_pose(chain.forearm),"skin_hand":solver.world_pose(chain.hand),"palm":Transform3D(frame,Vector3.ZERO)})
	for row in copies:
		row[1].global_transform=rig.global_transform*original.global_transform.affine_inverse()*row[0].global_transform
		row[1].visible=row[0].visible
	show()
