extends "res://scripts/campaign/five_day_evacuation_hands.gd"
## Same imported Skin on the rotating drive, side bolt and moving handle.
var _gate: WeakRef
var gate:
	get: return _gate.get_ref() if _gate else null
var error=0.
var sampled=""
var frame=-1
var contacts={}
var spine=-1
var hips=-1
var body_error=0.
const Lift=preload("res://scripts/campaign/curb_rescue.gd")

func build(owner,p):
	_gate=weakref(owner); player=p; equipment=p.equipment; rig=equipment.rig
	name="GateHandContacts"; cache_skin(); rig.skeleton_updated.connect(capture)
	for i in rig.get_bone_count():
		match player.avatar.Motion.tag(rig.get_bone_name(i)):
			"hips": hips=i
			"spine": if spine<0: spine=i

func usable() -> bool:
	return gate!=null and is_instance_valid(gate.fittings) and is_instance_valid(player) and is_instance_valid(equipment) and equipment.rig==rig and player.equipment==equipment and not player.hidden and not player.downed and not player.captured and not gate.operating(player.peer_id).is_empty()

func _process_modification_with_delta(_delta: float):
	contacts.clear()
	if not usable(): return
	var job=gate.operating(player.peer_id)
	var fit=gate.fittings
	var down=Vector3.DOWN
	body_error=0.
	if job=="track":
		var delta=gate.cart.to_local(player.global_position)-Vector3.BACK*gate.PUSH_FROM
		delta.y=0.
		if delta.length()>.268: return
		if spine>=0:
			var bend=clampf(.656+delta.z*1.3,.25,.91)
			equipment.orient(spine,Basis(gate.cart.global_basis.x,-bend)*equipment.world_pose(spine).basis.orthonormalized())
	if job=="survivor":
		if not is_instance_valid(gate.relief) or gate.reach_time<=0.: return
		if hips>=0:
			var feet={}
			for leg in equipment.chains:
				if equipment.chains[leg].has("foot"): feet[leg]=equipment.world_pose(equipment.chains[leg].foot).origin
			# The replicated body must also lean over the wrist. Correct
			# the hip in the rig, not just the camera-space sleeves.
			var lean=player.avatar.global_basis*Vector3(0,-.422+.38*gate.rise,.244-.081*sin(PI*gate.rise))*smoothstep(0.,.23,gate.reach_time)
			Lift.lower_body(equipment,hips,lean,feet)
	for side in ["left","right"]:
		if not equipment.chains.has(side) or not equipment.palms.has(side): continue
		var right=side=="right"
		var front=-gate.HANDLE if job=="track" else Vector3.RIGHT
		var palm=down; var fingers=front
		var at: Vector3
		if job=="survivor":
			var helper=gate.relief
			var frame=helper.actor.global_basis
			var offered=helper.offer()
			# Take her hand with the near palm, then support the forearm.
			var rest=player.avatar.to_global(Vector3(-.225 if right else .225,1.,.275))
			var grasp=offered+frame*(Vector3(.048,-.05,-.054) if right else Vector3(-.011,.035,.056))
			at=rest.lerp(grasp,smoothstep(.066 if right else 0.,.333 if right else .242,gate.reach_time))
			palm=(-frame.x+frame.y).normalized() if right else down
			fingers=-frame.z
		elif job=="track": at=gate.cart.to_global(Vector3(.102 if right else -.102,.853,.27))
		elif job=="lock": at=fit.latch.to_global(Vector3(.083 if right else -.083,.027,.065))
		elif right:
			at=fit.wheel.to_global(Vector3(0,.212,.092))+Vector3.BACK*.028
			palm=Vector3.FORWARD; fingers=down
		else:
			at=fit.wheel.get_parent().to_global(Vector3(-.334,.07,.092))
		var source=primary(side)
		if not is_instance_valid(source): continue
		var chain=equipment.chains[side]
		var local=rig.global_transform*source.global_transform.affine_inverse()
		var axes=Basis(palm,fingers,palm.cross(fingers))
		var wrist_basis=(local.basis*axes*equipment.palms[side].frame.inverse()).orthonormalized()
		if job=="track":
			# Both hands use the same real knuckles as H03, but this
			# rail is 60 mm across instead of 45.6. Solve before reaching.
			var pad=equipment.push.over_rail(equipment,side,1.,.03)
			var wrist=at-palm*pad.x-fingers*pad.y
			var dest=local*wrist
			equipment.reach_with_clavicle(chain,dest)
			equipment.solve(side,dest)
			equipment.orient(chain.hand,wrist_basis)
			body_error=maxf(body_error,equipment.world_pose(chain.hand).origin.distance_to(dest))
			contacts[side]=[dest,at,wrist_basis,wrist]
			continue
		equipment.orient(chain.hand,wrist_basis)
		# Choose a point on the actual weighted palm, not the wrist pivot.
		var points=final_points(side+"_palm")
		if points.is_empty(): continue
		var bounds=AABB(points[0],Vector3.ZERO)
		for point in points: bounds=bounds.expand(point)
		var touch=nearest(points,bounds.get_center()+palm*.04)
		var wrist=at+skin_hand(side).origin-touch
		var dest=local*wrist
		equipment.reach_with_clavicle(chain,dest)
		equipment.solve(side,dest)
		equipment.orient(chain.hand,wrist_basis)
		body_error=maxf(body_error,equipment.world_pose(chain.hand).origin.distance_to(dest))
		for finger in equipment.palms[side].fingers:
			var bone=int(finger[0])
			rig.set_bone_pose_rotation(bone,rig.get_bone_rest(bone).basis.orthonormalized().get_rotation_quaternion())
			var axis=(local.basis*(-axes.z)).normalized()
			equipment.orient(bone,Basis(axis,[0,.46,.67,.32][mini(int(finger[1]),3)])*equipment.world_pose(bone).basis.orthonormalized())
		contacts[side]=[dest,at,wrist_basis,wrist]

func capture():
	if not usable() or contacts.is_empty():
		update_arms(false)
		return
	update_arms(true)
	frame=Engine.get_process_frames()
	sampled=gate.operating(player.peer_id)

func update_view_rigs():
	# Use each sleeve's own length. The shirt opening is below the camera
	# frustum, while the wrist stays on the moving handle, not on the HUD.
	var camera=player.camera
	var viewport=camera.get_viewport().get_visible_rect().size
	var bottom=tan(deg_to_rad(camera.fov)*.5)
	if camera.keep_aspect==Camera3D.KEEP_WIDTH: bottom*=viewport.y/viewport.x
	var normal=Vector3(0,-1,bottom)
	error=0.
	for side in view_rigs:
		if not contacts.has(side):
			for part in view_rigs[side].cuffs: part.hide()
			continue
		var entry=view_rigs[side]; var skeleton=entry.rig; var solver=entry.solver
		var chain=equipment.chains[side]; var shoulder=equipment.world_pose(chain.arm).origin
		var hand=contacts[side]; var source=primary(side)
		var local=camera.to_local(hand[3])
		var edge=local+normal*maxf(0.,(.133-normal.dot(local))/normal.length_squared())
		var reach=shoulder.distance_to(equipment.world_pose(chain.forearm).origin)+equipment.world_pose(chain.forearm).origin.distance_to(equipment.world_pose(chain.hand).origin)-.006
		var tangent=Vector3(.38 if side=="right" else -.38,-.42,-.06)-edge
		if gate.operating(player.peer_id)=="survivor":
			tangent=Vector3(.24 if side=="right" else -.27,-.66,.085)-edge
		tangent-=normal*tangent.dot(normal)/normal.length_squared()
		var anchor=camera.to_global(edge+tangent.limit_length(sqrt(maxf(0.,reach*reach-edge.distance_squared_to(local)))))
		var shift=anchor-skin_shoulder(side)
		var shift_rig=rig.global_basis*source.global_basis.inverse()*shift
		entry.delta=Transform3D(Basis.IDENTITY,shift)
		skeleton.global_transform=entry.delta*rig.global_transform
		for bone in rig.get_bone_count(): skeleton.set_bone_pose(bone,rig.get_bone_pose(bone))
		var dest=hand[0]+shift-shift_rig
		if gate.operating(player.peer_id)=="survivor":
			var pole=camera.global_basis*Vector3(.72 if side=="right" else -.72,-1.,.18)
			solver.bend(chain.arm,chain.forearm,chain.hand,dest,pole)
		else: solve_view_arm(entry,side,dest)
		solver.orient(chain.hand,hand[2])
		var final=entry.delta*source.global_transform*skeleton.get_bone_global_pose(chain.hand)
		error=maxf(error,final.origin.distance_to(hand[3]))
		# Draw on the actual view skin, not the unshifted solver. The two
		# hands take different projections around the valve and helper.
		const Cuff=preload("res://scripts/campaign/insulating_cuff.gd")
		if entry.cuffs.is_empty(): entry.cuffs=Cuff.install(arm_root)
		for part in entry.cuffs: part.show()
		var elbow=entry.delta*source.global_transform*skeleton.get_bone_global_pose(chain.forearm)
		var arm=entry.delta*source.global_transform*skeleton.get_bone_global_pose(chain.arm)
		var across=(final.basis.orthonormalized()*equipment.palms[side].frame).x
		Cuff.align(entry.cuffs[0],final.origin,elbow.origin,across,.232)
		Cuff.align(entry.cuffs[1],elbow.origin,arm.origin,across,.271)
