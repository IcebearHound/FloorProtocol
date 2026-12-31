extends SkeletonModifier3D
## Runs after EquipmentPose on the existing rig. Only final skinned contacts
## certify support; the scene case follows the original palm, not the pawn.
var _route: WeakRef
var route:
	get: return _route.get_ref() if _route else null
var player
var rig: Skeleton3D
var equipment
var surfaces=[]
var snapshot={}
var targets={}
var approach={}
var pose_role=""
var case_side="right"
var arm_root: Node3D
var arm_meshes=[]
var view_rigs={}
var view_targets={}

static func closest_triangle(point: Vector3,a: Vector3,b: Vector3,c: Vector3) -> Vector3:
	# Closest point in each Voronoi region of the original visible triangle.
	var ab=b-a; var ac=c-a; var ap=point-a; var d1=ab.dot(ap); var d2=ac.dot(ap)
	if d1<=0 and d2<=0: return a
	var bp=point-b; var d3=ab.dot(bp); var d4=ac.dot(bp)
	if d3>=0 and d4<=d3: return b
	var vc=d1*d4-d3*d2
	if vc<=0 and d1>=0 and d3<=0: return a+ab*(d1/(d1-d3))
	var cp=point-c; var d5=ab.dot(cp); var d6=ac.dot(cp)
	if d6>=0 and d5<=d6: return c
	var vb=d5*d2-d1*d6
	if vb<=0 and d2>=0 and d6<=0: return a+ac*(d2/(d2-d6))
	var va=d3*d6-d5*d4
	if va<=0 and d4-d3>=0 and d5-d6>=0: return b+(c-b)*((d4-d3)/((d4-d3)+(d5-d6)))
	var denominator=1/(va+vb+vc)
	return a+ab*(vb*denominator)+ac*(vc*denominator)

func build(owner,p):
	_route=weakref(owner); player=p; equipment=p.equipment; rig=equipment.rig; name="EvacuationHandContacts"
	cache_skin()
	rig.skeleton_updated.connect(capture)

func usable() -> bool:
	return route!=null and route.e!=null and is_instance_valid(route.props) and route.props.is_inside_tree() and route.e.c.active and route.e.active(route.e.c.public) and route.live_player(player,true) and is_instance_valid(equipment) and is_instance_valid(rig) and player.equipment==equipment and equipment.rig==rig

func descendant(bone: int,ancestor: int) -> bool:
	while bone>=0:
		if bone==ancestor: return true
		bone=rig.get_bone_parent(bone)
	return false

func cache_skin():
	if player.local: build_view_rigs()
	var meshes=[]; player.avatar.Motion.collect_meshes(player.avatar.model,meshes)
	for mesh in meshes:
		if not mesh.mesh or not mesh.skin or mesh.get_node_or_null(mesh.skeleton)!=rig: continue
		var binds=[]
		for bind in mesh.skin.get_bind_count():
			var bone=mesh.skin.get_bind_bone(bind)
			if bone<0: bone=rig.find_bone(mesh.skin.get_bind_name(bind))
			binds.append(bone)
		for surface in mesh.mesh.get_surface_count():
			if mesh.mesh.surface_get_primitive_type(surface)!=Mesh.PRIMITIVE_TRIANGLES: continue
			var arrays=mesh.mesh.surface_get_arrays(surface); var vertices=arrays[Mesh.ARRAY_VERTEX]; var bones=arrays[Mesh.ARRAY_BONES]; var weights=arrays[Mesh.ARRAY_WEIGHTS]
			if vertices==null or vertices.is_empty() or bones==null or weights==null: continue
			var stride=int(bones.size()/vertices.size())
			if stride not in [4,8] or weights.size()!=bones.size(): continue
			var rows=[]; var keep={}; var used={}; var source_indices=arrays[Mesh.ARRAY_INDEX]
			if source_indices!=null and not source_indices.is_empty():
				for vertex in source_indices: used[int(vertex)]=true
			for vertex in vertices.size():
				if not used.is_empty() and not used.has(vertex): continue
				var parts=[]; var tags={}; var valid=true
				for j in stride:
					var slot=vertex*stride+j; var weight=float(weights[slot]); var bind=int(bones[slot])
					if weight<=0: continue
					if bind<0 or bind>=binds.size() or binds[bind]<0 or binds[bind]>=rig.get_bone_count(): valid=false; break
					var bone=int(binds[bind]); parts.append([bone,mesh.skin.get_bind_pose(bind)*vertices[vertex],weight])
					for side in equipment.chains:
						if descendant(bone,equipment.chains[side].arm): tags[side]=float(tags.get(side,0))+weight
						if descendant(bone,equipment.chains[side].hand): tags[side+"_hand"]=float(tags.get(side+"_hand",0))+weight
						if bone==equipment.chains[side].hand: tags[side+"_palm"]=float(tags.get(side+"_palm",0))+weight
				if not valid or not tags.values().any(func(weight): return weight>=.35): continue
				rows.append({"parts":parts,"tags":tags}); keep[vertex]=0
				for side in equipment.chains:
					if float(tags.get(side,0))>=.35: keep[vertex]|=1 if side=="left" else 2
			if rows.is_empty(): continue
			surfaces.append(ContactSurface.new(mesh,rows))
			# First person uses the same source Skin and arm triangles; the body
			# itself retains its original camera layer and material assignments.
			if not player.local: continue
			if not is_instance_valid(arm_root): arm_root=Node3D.new(); arm_root.name="EvacuationOriginalArms"; player.add_child(arm_root)
			var indices=arrays[Mesh.ARRAY_INDEX]
			if indices==null or indices.is_empty():
				indices=PackedInt32Array()
				for vertex in vertices.size(): indices.append(vertex)
			for side in view_rigs:
				var bit=1 if side=="left" else 2; var selected=PackedInt32Array()
				for triangle in int(indices.size()/3):
					var a=int(indices[triangle*3]); var b=int(indices[triangle*3+1]); var c=int(indices[triangle*3+2])
					if int(keep.get(a,0))&int(keep.get(b,0))&int(keep.get(c,0))&bit: selected.append_array(PackedInt32Array([a,b,c]))
				if selected.is_empty(): continue
				var shown_arrays=arrays.duplicate(); shown_arrays[Mesh.ARRAY_INDEX]=selected
				preload("res://scripts/campaign/palm_relief.gd").mark(mesh.mesh,surface,shown_arrays)
				var extracted=ArrayMesh.new(); extracted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,shown_arrays,[],{},mesh.mesh.surface_get_format(surface)&Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
				var copy=MeshInstance3D.new(); arm_root.add_child(copy); copy.mesh=extracted; copy.skin=mesh.skin; copy.skeleton=copy.get_path_to(view_rigs[side].rig); copy.layers=1; copy.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				copy.set_surface_override_material(0,mesh.get_active_material(surface)); arm_meshes.append({"source":weakref(mesh),"copy":copy,"surface":surface,"side":side})
	if is_instance_valid(arm_root): arm_root.hide()

# Palm, finger and sleeve sets overlap. Pre-index the original vertex order
# once; a skeleton_updated receipt then evaluates each bind only once. Keep
# the original 4/8-weight order and sum in mesh space before going to world.
class ContactSurface:
	var source: WeakRef
	var mesh: Mesh
	var skin: Skin
	var ends:=PackedInt32Array([0])
	var bone_index:=PackedInt32Array()
	var rest:=PackedVector3Array()
	var weight:=PackedFloat64Array()
	var used:=PackedInt32Array()
	var primary_for: Dictionary={}
	var groups: Dictionary={}

	func _init(node: MeshInstance3D,rows: Array):
		source=weakref(node)
		mesh=node.mesh
		skin=node.skin
		var active={}
		for i in rows.size():
			var vertex=rows[i]
			for part in vertex.parts:
				active[part[0]]=true
				bone_index.append(part[0])
				rest.append(part[1])
				weight.append(part[2])
			ends.append(bone_index.size())
			for tag in vertex.tags:
				var strength=float(vertex.tags[tag])
				if strength<.35: continue
				if not groups.has(tag): groups[tag]=PackedInt32Array()
				groups[tag].append(i)
				if strength>=.5 and tag.ends_with("_hand"):
					primary_for[tag.trim_suffix("_hand")]=true
		used=PackedInt32Array(active.keys())

	func collect(rig: Skeleton3D,tags: Array,result: Dictionary):
		var node:=source.get_ref() as MeshInstance3D
		if not is_instance_valid(node) or node.mesh!=mesh or node.skin!=skin: return
		var selection:=PackedInt32Array()
		var single:=tags.size()==1
		if single:
			if not groups.has(tags[0]): return
			selection=groups[tags[0]]
		var poses: Array[Transform3D]=[]
		poses.resize(rig.get_bone_count())
		for bone in used: poses[bone]=rig.get_bone_global_pose(bone)
		var points:=PackedVector3Array()
		points.resize(selection.size() if single else ends.size()-1)
		for i in points.size():
			var j:=selection[i] if single else i
			var point:=Vector3.ZERO
			for k in range(ends[j],ends[j+1]):
				point+=(poses[bone_index[k]]*rest[k])*weight[k]
			points[i]=point
		points=node.global_transform*points
		if single:
			result[tags[0]].append_array(points)
			return
		for tag in tags:
			if not groups.has(tag): continue
			var pick: PackedInt32Array=groups[tag]
			var selected:=PackedVector3Array()
			selected.resize(pick.size())
			for i in pick.size(): selected[i]=points[pick[i]]
			result[tag].append_array(selected)

func primary(side: String):
	for surface in surfaces:
		var source=surface.source.get_ref()
		if is_instance_valid(source) and surface.primary_for.has(side): return source
	return null

func sample_points(tags: Array) -> Dictionary:
	var result={}
	for tag in tags: result[tag]=PackedVector3Array()
	for surface in surfaces: surface.collect(rig,tags,result)
	return result

# Gate IK can change bones between hands. One request always resamples
# that exact pose, even within the same render frame.
func final_points(tag: String) -> PackedVector3Array:
	return sample_points([tag])[tag]

func nearest(points: PackedVector3Array,to: Vector3) -> Vector3:
	var result=points[0]; var distance=INF
	for point in points:
		var gap=point.distance_squared_to(to)
		if gap<distance: distance=gap; result=point
	return result

func skin_hand(side: String) -> Transform3D:
	var source=primary(side)
	return source.global_transform*rig.get_bone_global_pose(equipment.chains[side].hand) if is_instance_valid(source) else Transform3D.IDENTITY

func skin_shoulder(side: String) -> Vector3:
	var source=primary(side)
	return (source.global_transform*rig.get_bone_global_pose(equipment.chains[side].arm)).origin if is_instance_valid(source) else player.global_position+Vector3.UP

func hard_grip(side: String) -> bool:
	return (side==case_side and pose_role.begins_with("carry")) or (side=="left" and pose_role.ends_with("support") and route.e.c.game.players.size()==1)

# Roll the two forearm bones towards the grip together. The wrist can turn
# independently without folding the Skin down to a point at the joint.
func align_hand(solver,side: String,wrist: Basis):
	var chain=equipment.chains[side]
	var elbow=solver.world_pose(chain.forearm)
	var hand=solver.world_pose(chain.hand)
	var axis=(hand.origin-elbow.origin).normalized()
	var across=equipment.palms[side].frame.x
	var now=(hand.basis.orthonormalized()*across).slide(axis)
	var desired=(wrist*across).slide(axis)
	if now.length_squared()>.01 and desired.length_squared()>.01:
		var roll=now.signed_angle_to(desired,axis)
		solver.orient(chain.forearm,Basis(axis,roll*.71)*elbow.basis.orthonormalized())
	solver.orient(chain.hand,wrist)

func reach(side: String,point: Vector3,normal: Vector3):
	if not equipment.chains.has(side) or not equipment.palms.has(side): return
	var source=primary(side)
	if not is_instance_valid(source): return
	var hand=skin_hand(side); var old=snapshot.get("hands",{}).get(side,{})
	var offset=old.get("offset",Vector3.ZERO)
	var fingers=player.avatar.global_basis*Vector3.BACK
	fingers=(fingers-normal*fingers.dot(normal)).normalized()
	if fingers.length_squared()<.5: fingers=normal.cross(Vector3.UP).normalized()
	var solid=hard_grip(side)
	if solid:
		# Lean over the handle. On the rail the wrist follows the bridge,
		# even when the camera turns back towards the landing.
		var along=player.avatar.global_basis*Vector3.BACK if side==case_side else Vector3(-1,0,.62)
		along=along.slide(Vector3.UP).normalized()
		var pitch=.21 if side==case_side else .08
		fingers=along*cos(pitch)+Vector3.DOWN*sin(pitch)
		normal=Vector3.DOWN*cos(pitch)-along*sin(pitch)
	else:
		# Brace the near shoulder with the fingers turned up, cradle the
		# forearm with the other hand. The helper's view can turn freely;
		# do not project the view ray onto the patient's arm (singular
		# precisely when the helper is looking straight at it).
		var patient=route.support_patient()
		if is_instance_valid(patient):
			var forward=patient.avatar.global_basis.z
			var along=Vector3.UP+.83*forward if side=="right" else .67*Vector3.UP-.81*forward
			if along.slide(normal).length()>.14: fingers=along.slide(normal).normalized()
	var frame=Basis(normal,fingers,normal.cross(fingers)).orthonormalized()
	var wrist_basis=frame*equipment.palms[side].frame.inverse()*Basis.from_scale(hand.basis.get_scale())
	var wrist=point-wrist_basis*offset
	# Animate only the initial reach. Starting from the locomotion wrist
	# afresh every frame would stop the hand permanently short of contact.
	if not approach.has(side): approach[side]={"from":player.to_local(hand.origin),"ticks":Time.get_ticks_msec()}
	var fraction=clampf((Time.get_ticks_msec()-int(approach[side].ticks))/250.0,0,1)
	wrist=player.to_global(approach[side].from).lerp(wrist,smoothstep(0,1,fraction))
	var converted=rig.global_transform*(source.global_transform.affine_inverse()*wrist)
	if pose_role=="support" and route.e.c.game.players.size()>1:
		equipment.reach_with_clavicle(equipment.chains[side],converted)
	equipment.solve(side,converted)
	var solved=(rig.global_basis*source.global_basis.inverse()*wrist_basis).orthonormalized()
	align_hand(equipment,side,solved)
	for finger in equipment.palms[side].fingers:
		# Start from source joint rests, rather than accumulating last frame's
		# curl or a competing equipment grip on the same finger chain.
		rig.set_bone_pose_rotation(finger[0],rig.get_bone_rest(finger[0]).basis.orthonormalized().get_rotation_quaternion())
	for finger in equipment.palms[side].fingers:
		var axis=(rig.global_basis*source.global_basis.inverse()*(-frame.z)).normalized()
		var turns=[0,.48,1.03,.66] if solid and side==case_side else [0,.35,.76,.42] if solid else [0,.20,.50,.30]
		equipment.orient(finger[0],Basis(axis,turns[mini(int(finger[1]),3)])*equipment.world_pose(finger[0]).basis.orthonormalized())
	targets[side]=point

func _process_modification_with_delta(_delta: float):
	targets={}
	if not usable(): return
	var f=route.e.c.public.five_day; var s=f.world.get("evacuation",{}).get("route",{})
	if f.event not in ["E-01","E-02"] or s.is_empty(): return
	var token=route.e.identity(route.e.c.public,player.peer_id)
	var carrying=s.cargo.mode=="held" and s.cargo.holder==token and player.inventory.equipped=="evac_toolbox"
	var role=("carry" if carrying else "")+("support" if s.support==token else "")
	if role!=pose_role: approach={}; pose_role=role
	# Keep the case on the outside of the pair, away from the two
	# supporting hands. The solo rail always reserves the left hand.
	var mate=route.pair.partner(player) if carrying and not s.support.is_empty() and s.support!=token else null
	var ladder=route.e.c.access.drain(player) if player.traversing else null
	case_side="left" if not ladder and mate and mate.position.z<player.position.z else "right"
	if carrying and equipment.chains.has(case_side):
		var sign_x=signf(player.avatar.to_local(equipment.world_pose(equipment.chains[case_side].arm).origin).x)
		var grip=Vector3(sign_x*.245,1.10-(.35 if player.crouching else 0),.355)
		if ladder:
			var tuck=smoothstep(0.,.38,ladder.opened)*(1.-smoothstep(.22,1.,ladder.shut))
			grip=grip.lerp(Vector3(sign_x*.245,.88-.34*ladder.lean,.06),tuck)
		reach(case_side,player.avatar.to_global(grip),player.avatar.global_basis*Vector3.DOWN)
	if s.support==token:
		var contacts=route.support_targets(player,true)
		for side in contacts: reach(side,contacts[side].point,contacts[side].normal)
	for side in approach.keys():
		if not targets.has(side): approach.erase(side)

func capture():
	if not usable(): snapshot={}; update_arms(false); return
	var hands={}; var body={}
	var tags=[]
	for side in equipment.chains:
		tags.append(side)
		tags.append(side+("_hand" if targets.has(side) else "_palm"))
	var pose=sample_points(tags)
	for side in equipment.chains:
		# The knuckle end of this Skin shares weights with the first finger
		# bones. Include that geometry for a grip; the palm-only vertices
		# end just 18 mm from the wrist, inside the sleeve on some skins.
		var grip=targets.has(side)
		var points=pose[side+("_hand" if grip else "_palm")]; var hand=skin_hand(side)
		if points.is_empty(): continue
		var reference=targets.get(side,hand.origin+player.avatar.global_basis*Vector3(0,.025,.025))
		# A nearest-to-target search at the start of a lift catches the
		# heel of the hand. Keep the bar under the centre of the real palm.
		if grip:
			reference=hand.origin+hand.basis.orthonormalized()*equipment.palms[side].frame*Vector3(.021,.063,0)
		var center=nearest(points,reference)
		hands[side]={"point":center,"offset":hand.basis.inverse()*(center-hand.origin),"target":targets.get(side,center),"error":center.distance_to(targets.get(side,center))}
		var arm_points=pose[side]
		if not arm_points.is_empty():
			var source=primary(side)
			body[side]={"points":arm_points,"shoulder":(source.global_transform*rig.get_bone_global_pose(equipment.chains[side].arm)).origin,"forearm":(source.global_transform*rig.get_bone_global_pose(equipment.chains[side].forearm)).origin}
	snapshot={"hands":hands,"body":body,"ticks":Time.get_ticks_msec(),"rig":rig.get_instance_id(),"targets":targets.duplicate()}
	var f=route.e.c.public.five_day; var s=f.world.get("evacuation",{}).get("route",{}); var token=route.e.identity(route.e.c.public,player.peer_id)
	var carrying=not s.is_empty() and s.cargo.mode=="held" and s.cargo.holder==token and player.inventory.equipped=="evac_toolbox"
	var engaged=f.event in ["E-01","E-02"] and not s.is_empty() and (carrying or s.support==token)
	if engaged and carrying and hands.has(case_side): route.bind_case(player,hands[case_side].point)
	if engaged and s.support==token:
		# Both original hands belong to the shoulder/forearm contact here;
		# their previously selected handheld equipment resumes on release.
		for holder in equipment.items.values(): holder.hide()
	update_arms(engaged)

func fresh() -> bool:
	return usable() and not snapshot.is_empty() and snapshot.rig==rig.get_instance_id() and Time.get_ticks_msec()-int(snapshot.ticks)<250

func touching(required: Array) -> bool:
	if not fresh(): return false
	for side in required:
		if not snapshot.targets.has(side) or not snapshot.hands.has(side) or float(snapshot.hands[side].error)>.055: return false
	return true

func build_view_rigs():
	arm_root=Node3D.new(); arm_root.name="EvacuationOriginalArms"; player.add_child(arm_root)
	for side in equipment.chains:
		var skeleton=Skeleton3D.new(); arm_root.add_child(skeleton)
		for bone in rig.get_bone_count():
			skeleton.add_bone(rig.get_bone_name(bone)); skeleton.set_bone_parent(bone,rig.get_bone_parent(bone)); skeleton.set_bone_rest(bone,rig.get_bone_rest(bone))
		var solver=equipment.get_script().new(); skeleton.add_child(solver)
		solver.active=false; solver.process_mode=Node.PROCESS_MODE_DISABLED; solver.rig=skeleton; solver.actor=player.camera; solver.chains=equipment.chains
		view_rigs[side]={"rig":skeleton,"solver":solver,"delta":Transform3D.IDENTITY,"cuffs":[]}

# Closest unit direction which covers a given distance along a plane normal.
# Work back from the fixed grip; neither segment is stretched.
static func cover(direction: Vector3,normal: Vector3,projection: float) -> Vector3:
	if direction.dot(normal)>=projection: return direction
	if projection>=1.: return normal
	var tangent=direction.slide(normal).normalized()
	if tangent.is_zero_approx(): return normal
	return normal*projection+tangent*sqrt(1.-projection*projection)

func update_view_rigs():
	var camera=player.camera; var size=camera.get_viewport().get_visible_rect().size
	var horizontal=tan(deg_to_rad(camera.fov)*.5)*(size.x/maxf(size.y,1) if camera.keep_aspect==Camera3D.KEEP_HEIGHT else 1.0)
	var rotation=camera.global_basis*player.global_basis.inverse()
	for side in view_rigs:
		var chain=equipment.chains[side]; var hand=equipment.world_pose(chain.hand); var shoulder=equipment.world_pose(chain.arm).origin
		view_targets[side]=hand
		var side_x=signf(camera.to_local(shoulder).x); var local_hand=camera.to_local(hand.origin)
		# Keep the complete sleeve opening beyond the side frustum. Choose a
		# reachable shoulder there rather than stretching or clipping its mesh.
		var normal=Vector3(side_x,0,horizontal)
		var closest=local_hand+normal*maxf(0,(.14-normal.dot(local_hand))/normal.length_squared())
		var reach=shoulder.distance_to(equipment.world_pose(chain.forearm).origin)+equipment.world_pose(chain.forearm).origin.distance_to(hand.origin)-.005
		var rest=Vector3(side_x*.40,-.22,-.16)
		if pose_role.begins_with("carry"):
			rest=local_hand+Vector3(side_x*.36,-.27,.22)
		var tangent=rest-closest; tangent-=normal*(tangent.dot(normal)/normal.length_squared())
		var radius=sqrt(maxf(0,reach*reach-closest.distance_squared_to(local_hand)))
		var anchor=camera.to_global(closest+tangent.limit_length(radius))
		var grip=targets.has(side)
		var joint=Vector3.ZERO
		if grip:
			# Solve backwards from the same final wrist. Give the elbow
			# space behind the hand, instead of a right angle at the grip.
			var source_elbow=equipment.world_pose(chain.forearm).origin
			var along=hand.basis.orthonormalized()*equipment.palms[side].frame.y
			var outward=player.avatar.global_basis.x*signf(player.avatar.to_local(shoulder).x)
			var look=-camera.global_basis.z
			var aside=smoothstep(.26,.9,look.dot(outward))
			var pole=(outward*.37-along+Vector3.UP*.12).normalized()
			if not hard_grip(side):
				pole=(camera.global_basis*Vector3(-.46 if side=="left" else .28,-.38,.74)-along*.75).normalized()
			var near_lens=camera.global_basis*Vector3(0,-.57,.82)
			pole=pole.lerp(near_lens,aside*.48).normalized()
			var upper=shoulder.distance_to(source_elbow)
			var lower=source_elbow.distance_to(hand.origin)
			# Looking along the rail puts the cuff outside the side edge.
			# Looking straight at one hand needs the lower edge instead.
			var edge=camera.global_basis*Vector3(-1 if side=="left" else 1,0,horizontal).normalized()
			var floor_edge=camera.global_basis*Vector3(0,-1,horizontal*size.y/maxf(size.x,1.)).normalized()
			var exit_plane=edge.lerp(floor_edge,aside).normalized()
			var needed=.142-(hand.origin-camera.global_position).dot(exit_plane)
			pole=cover(pole,exit_plane,(needed-upper*.97)/lower)
			joint=hand.origin+pole*lower
			var sleeve=(outward*.78-Vector3.UP*.75-player.avatar.global_basis.z*.49).normalized()
			sleeve=sleeve.lerp(near_lens,aside).normalized()
			anchor=joint+cover(sleeve,exit_plane,(needed-pole.dot(exit_plane)*lower)/upper)*upper
		var delta=Transform3D(rotation,anchor-rotation*shoulder); var entry=view_rigs[side]; var skeleton: Skeleton3D=entry.rig
		entry.delta=delta; skeleton.global_transform=delta*rig.global_transform
		for bone in rig.get_bone_count():
			skeleton.set_bone_pose_position(bone,rig.get_bone_pose_position(bone)); skeleton.set_bone_pose_rotation(bone,rig.get_bone_pose_rotation(bone)); skeleton.set_bone_pose_scale(bone,rig.get_bone_pose_scale(bone))
		if grip:
			entry.solver.swing(chain.arm,chain.forearm,joint)
			entry.solver.swing(chain.forearm,chain.hand,hand.origin)
			align_hand(entry.solver,side,hand.basis.orthonormalized())
		else:
			solve_view_arm(entry,side,hand.origin)
			entry.solver.orient(chain.hand,hand.basis.orthonormalized())

		# Bind canvas to the projected bones of each active arm. Skin,
		# handle and support contacts still come from the original mesh.
		const Cuff=preload("res://scripts/campaign/insulating_cuff.gd")
		if grip and entry.cuffs.is_empty():
			entry.cuffs=Cuff.install(arm_root)
		for part in entry.cuffs: part.visible=grip
		if grip:
			var arm=entry.solver.world_pose(chain.arm)
			var elbow=entry.solver.world_pose(chain.forearm)
			var joint_hand=entry.solver.world_pose(chain.hand)
			var across=(joint_hand.basis.orthonormalized()*equipment.palms[side].frame).x
			Cuff.align(entry.cuffs[0],joint_hand.origin,elbow.origin,across,.232)
			Cuff.align(entry.cuffs[1],elbow.origin,arm.origin,across,.271)

func solve_view_arm(entry: Dictionary,side: String,target: Vector3):
	var chain=equipment.chains[side]; var solver=entry.solver
	var shoulder=solver.world_pose(chain.arm).origin; var elbow=solver.world_pose(chain.forearm).origin; var wrist=solver.world_pose(chain.hand).origin
	var a=shoulder.distance_to(elbow); var b=elbow.distance_to(wrist); var vector=target-shoulder; var direction=vector.normalized()
	var distance=clampf(vector.length(),absf(a-b)+.002,a+b-.002); var along=(a*a-b*b+distance*distance)/(2*distance); var height=sqrt(maxf(0,a*a-along*along))
	# Approach the handle from its outer/top side, keeping the forearm clear
	# of the same physical case while its final wrist/palm retain source pose.
	var side_x=signf(player.camera.to_local(shoulder).x)
	var pole=player.camera.global_basis*Vector3(side_x*1.5,.45,.1)
	if pose_role.begins_with("carry"): pole=player.camera.global_basis*Vector3(side_x*1.52,.05 if side==case_side else -.52,.45)
	pole=(pole-direction*pole.dot(direction)).normalized()
	solver.swing(chain.arm,chain.forearm,shoulder+direction*along+pole*height); solver.swing(chain.forearm,chain.hand,target)

func update_arms(engaged: bool):
	if not is_instance_valid(arm_root): return
	arm_root.visible=engaged and player.local and not player.dev_third_person and player.get_viewport().get_camera_3d()==player.camera and player.avatar.is_visible_in_tree()
	if not arm_root.visible: return
	# The case stays on the real right wrist; the free hand still has
	# to catch the ladder. Do not blank its first-person projection.
	var ladder=route.e.c.access.drain(player) if player.traversing else null
	if not ladder: player.arm_motion.conceal()
	update_view_rigs()
	for row in arm_meshes:
		var source=row.source.get_ref()
		if not is_instance_valid(source): row.copy.hide(); continue
		row.copy.global_transform=view_rigs[row.side].delta*source.global_transform; row.copy.set_surface_override_material(0,source.get_active_material(row.surface)); row.copy.visible=source.is_visible_in_tree() and (not pose_role.begins_with("carry") or targets.has(row.side))
		if ladder and (row.side!=case_side or not targets.has(row.side)): row.copy.hide()

func release():
	targets={}; snapshot={}; approach={}; pose_role=""
	update_arms(false)
	if is_instance_valid(rig) and rig.skeleton_updated.is_connected(capture): rig.skeleton_updated.disconnect(capture)
	active=false

func _exit_tree():
	if is_instance_valid(rig) and rig.skeleton_updated.is_connected(capture): rig.skeleton_updated.disconnect(capture)
	if is_instance_valid(arm_root): arm_root.queue_free()
