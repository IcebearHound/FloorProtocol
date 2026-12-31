extends SkeletonModifier3D
## Apply hand targets after the locomotion animation, using each source rig's
## own joint axes. Item contacts are measured from the skinned hand, rather
## than putting the item's center inside the wrist.
const Props=preload("res://scripts/held_prop_factory.gd")
const Grip=preload("res://scripts/equipment_grip.gd")
const Document=preload("res://scripts/story_document_model.gd")
const Signing=preload("res://scripts/campaign/form_signature.gd")
var signature
# Published only from the final original Skeleton3D/Skin callback.
var flashlight_pose={}
var grip_pose=Grip.new()
var pizza_face_cache={}
var player
var actor: Node3D
var rig: Skeleton3D
var rest_motion
var chains={}
var items={}
var current_item="":
	set(key):
		if key==current_item: return
		current_item=key
		if key=="flashlight" or grip_pose.torch.active:
			grip_pose.torch.select(self,key=="flashlight")
var hatch_contact: SkeletonModifier3D
var carrying=false
var hand_error=0.0
var palms={}
var grip_bounds={}
var push=preload("res://scripts/campaign/ward_push.gd").new()
var well_palm_surfaces=[]
var well_palm_cached=false
var library=preload("res://scripts/asset_library.gd").new()

const STARTING_GEAR=["flashlight","badge","terminal","powerbank"]

func build(p,skeleton: Skeleton3D):
	player=p; actor=p.avatar; rig=skeleton; name="EquipmentPose"
	for side in ["left","right"]:
		var indices={}
		for i in range(rig.get_bone_count()):
			var tag=actor.Motion.tag(rig.get_bone_name(i))
			if tag.begins_with(side+"_"): indices[tag.trim_prefix(side+"_")]=i
		if indices.has("arm") and indices.has("forearm") and indices.has("hand"): chains[side]=indices
	for key in STARTING_GEAR:
		var holder=Props.create(key,library)
		actor.add_child(holder); holder.hide(); items[key]=holder
	cache_palms()
	if chains.has("right"): grip_pose.fit(self)
	rig.skeleton_updated.connect(capture_final_pose)

func arm_bone(bone: int,side: String="right") -> bool:
	return chains.has(side) and belongs_to(bone,chains[side].arm)

func belongs_to(bone: int,root: int) -> bool:
	while bone>=0:
		if bone==root: return true
		bone=rig.get_bone_parent(bone)
	return false

func arm_surface_count(mesh: Mesh) -> int:
	# Detailed cast skins keep both arms, hands and all sleeve weights in
	# the garment. Do not scan the much denser head, glasses and hair.
	if mesh is ArrayMesh and mesh.get_surface_count()>0 and mesh.surface_get_name(0)=="garment":
		return 1
	return mesh.get_surface_count()

func build_well_arm_mesh(source: MeshInstance3D,side: String="right",insulated: bool=false,rolled: bool=false) -> Dictionary:
	var allowed=PackedByteArray()
	var root=-1
	if chains.has(side): root=chains[side].forearm if insulated else chains[side].arm
	for bind in source.skin.get_bind_count():
		var bone=source.skin.get_bind_bone(bind)
		if bone<0: bone=rig.find_bone(source.skin.get_bind_name(bind))
		allowed.append(int(bone>=0 and bone<rig.get_bone_count() and belongs_to(bone,root)))
	return select_skin(source,allowed,insulated,rolled)

# Shared by the work gloves and the rider's eye view. The mask is indexed
# by Skin bind (not Skeleton bone); retain the original vertex attributes.
func select_skin(source: MeshInstance3D,allowed: PackedByteArray,insulated: bool=false,rolled: bool=false) -> Dictionary:
	var result=ArrayMesh.new(); var surfaces=[]
	for surface in arm_surface_count(source.mesh):
		if source.mesh.surface_get_primitive_type(surface)!=Mesh.PRIMITIVE_TRIANGLES: continue
		var arrays=source.mesh.surface_get_arrays(surface)
		var vertices=arrays[Mesh.ARRAY_VERTEX]; var bones=arrays[Mesh.ARRAY_BONES]; var weights=arrays[Mesh.ARRAY_WEIGHTS]
		if vertices==null or vertices.is_empty() or bones==null or weights==null: continue
		var stride=int(bones.size()/vertices.size())
		if stride not in [4,8] or weights.size()!=bones.size(): continue
		var keep=PackedByteArray(); keep.resize(vertices.size())
		# Only the service view wears a second, opaque sleeve. Keep the
		# original hand and sewn wrist; no shirt or shoulder inside it.
		var panel=insulated and source.mesh is ArrayMesh and source.mesh.surface_get_name(surface)=="garment"
		for vertex in contact_vertices(bones,weights,stride,allowed,false):
			if not panel or arrays[Mesh.ARRAY_TEX_UV2][vertex].y<0.: keep[vertex]=1
		var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
		if indices.is_empty():
			for vertex in vertices.size(): indices.append(vertex)
		var selected=PackedInt32Array()
		for i: int in range(0,indices.size()-2,3):
			var a:=indices[i]; var b:=indices[i+1]; var c:=indices[i+2]
			if keep[a] and keep[b] and keep[c]:
				selected.append(a); selected.append(b); selected.append(c)
		if selected.is_empty(): continue
		# Keep source vertices, weights, bind indices, UVs and outfit colors.
		# Only the triangle index list changes; no replacement hand geometry.
		arrays=arrays.duplicate(); arrays[Mesh.ARRAY_INDEX]=selected
		preload("res://scripts/campaign/palm_relief.gd").mark(source.mesh,surface,arrays,rolled)
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},source.mesh.surface_get_format(surface)&Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		result.surface_set_material(result.get_surface_count()-1,source.get_active_material(surface))
		surfaces.append(surface)
	return {"mesh":result,"surfaces":surfaces}

func copy_arm(side: String,mount: Node3D,meshes: Array):
	var sources=[]; actor.Motion.collect_meshes(actor.model,sources)
	for source in sources:
		if not source.mesh or not source.skin or source.get_node_or_null(source.skeleton)!=rig: continue
		var extracted=build_well_arm_mesh(source,side)
		if extracted.mesh.get_surface_count()==0: continue
		var copy=MeshInstance3D.new(); mount.add_child(copy)
		copy.name=("OriginalRightArm_" if side=="right" else "OriginalLeftArm_")+str(meshes.size())
		copy.mesh=extracted.mesh; copy.skin=source.skin; copy.skeleton=copy.get_path_to(rig); copy.layers=1
		copy.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		copy.global_transform=source.global_transform
		meshes.append({"side":side,"source":weakref(source),"copy":copy,"mesh":source.mesh,"skin":source.skin,"surfaces":extracted.surfaces})

func refresh_arms(meshes: Array):
	for row in meshes:
		var source=row.source.get_ref(); var copy: MeshInstance3D=row.copy
		if not is_instance_valid(source): copy.hide(); continue
		if source.mesh!=row.mesh or source.skin!=row.skin:
			var extracted=build_well_arm_mesh(source,row.side)
			copy.mesh=extracted.mesh; copy.skin=source.skin
			row.mesh=source.mesh; row.skin=source.skin; row.surfaces=extracted.surfaces
		copy.global_transform=source.global_transform; copy.layers=1
		copy.visible=source.is_visible_in_tree() and copy.mesh.get_surface_count()>0
		for surface in row.surfaces.size(): copy.set_surface_override_material(surface,source.get_active_material(row.surfaces[surface]))

func _exit_tree():
	if grip_pose.torch.active: grip_pose.torch.select(self,false)
	push.release()

func ensure_palm_skin():
	var stale=not well_palm_cached
	for row in well_palm_surfaces:
		var source=row.source.get_ref()
		if not is_instance_valid(source) or source.mesh!=row.mesh or source.skin!=row.skin: stale=true; break
	if stale: cache_well_palm_skin()

func cache_well_palm_skin():
	well_palm_surfaces=[]; well_palm_cached=true
	var sources=[]; actor.Motion.collect_meshes(actor.model,sources)
	for source in sources:
		if not source.mesh or not source.skin or source.get_node_or_null(source.skeleton)!=rig: continue
		var binds=PackedInt32Array(); var members=PackedByteArray()
		for bind in source.skin.get_bind_count():
			var bone=source.skin.get_bind_bone(bind)
			if bone<0: bone=rig.find_bone(source.skin.get_bind_name(bind))
			if bone>=rig.get_bone_count(): bone=-1
			binds.append(bone)
			# The arm needs every positive influence; the palm needs exact
			# skin points, even at the half-weight boundary.
			members.append(int(arm_bone(bone)) | (int(belongs_to(bone,chains.right.hand))<<1))
		for surface in arm_surface_count(source.mesh):
			if source.mesh.surface_get_primitive_type(surface)!=Mesh.PRIMITIVE_TRIANGLES: continue
			var arrays=source.mesh.surface_get_arrays(surface)
			var vertices=arrays[Mesh.ARRAY_VERTEX]; var bones=arrays[Mesh.ARRAY_BONES]; var weights=arrays[Mesh.ARRAY_WEIGHTS]
			if vertices==null or vertices.is_empty() or bones==null or weights==null: continue
			var stride=int(bones.size()/vertices.size()); var captured=[]
			if stride not in [4,8] or weights.size()!=bones.size(): continue
			var used=PackedByteArray(); var indices=arrays[Mesh.ARRAY_INDEX]
			if indices!=null and not indices.is_empty():
				used.resize(vertices.size())
				for index in indices: used[index]=1
			for vertex in contact_vertices(bones,weights,stride,members):
				if not used.is_empty() and not used[vertex]: continue
				var amount=0.0; var parts=[]; var valid=true
				for influence in stride:
					var index=vertex*stride+influence; var weight=float(weights[index]); var bind=int(bones[index])
					if weight<=0: continue
					if bind<0 or bind>=binds.size() or binds[bind]<0: valid=false; break
					if members[bind]&2: amount+=weight
					parts.append([binds[bind],source.skin.get_bind_pose(bind)*vertices[vertex],weight,bind])
				if valid and amount>=.5: captured.append(parts)
			if captured.is_empty(): continue
			# Hand weights often stop at the heel. Keep the proximal crease
			# separately, excluding curled tips and the opposing thumb. These
			# weights are fixed by the Skin, not the current animation frame.
			var palm=[]; var crease=[]
			for vertex in captured:
				var heel=0.; var proximal=0.
				for part in vertex:
					if part[0]==chains.right.hand: heel+=part[2]
					elif grip_pose.knuckles.has(part[0]): proximal+=part[2]
				if heel>=.5: palm.append(vertex)
				if heel+proximal>=.09: crease.append(vertex)
			well_palm_surfaces.append({"source":weakref(source),"mesh":source.mesh,"skin":source.skin,"vertices":captured,"palm":palm,"crease":crease,"surface":surface})

func capture_final_pose():
	# A replaced costume can still flush its last skeleton update before queue_free.
	if not is_inside_tree(): return
	push.present(self)
	sync_items(true)
	if player.local and is_instance_valid(player.held_arms):
		player.arm_motion.bind_sleeve(self)

# Keep the decoded streams only for this fitting. Both hands (and the
# visitor's forearm) share them without retaining a mesh readback per actor.
func grip_surfaces(mesh: Mesh,cache: Dictionary) -> Array:
	if not cache.has(mesh):
		var streams=[]
		for i in arm_surface_count(mesh): streams.append(mesh.surface_get_arrays(i))
		cache[mesh]=streams
	return cache[mesh]

# Bone ancestry belongs to a bind slot, not to each vertex. Select the
# contact patch before constructing per-influence transforms and arrays.
static func contact_vertices(bones: PackedInt32Array,weights: PackedFloat32Array,stride: int,members: PackedByteArray,inclusive: bool=true) -> PackedInt32Array:
	var selected=PackedInt32Array()
	if stride<=0: return selected
	var count:=members.size()
	for vertex: int in int(bones.size()/stride):
		var first:=vertex*stride; var amount:=0.0
		for i: int in stride:
			var slot:=bones[first+i]
			if slot>=0 and slot<count and members[slot]: amount+=weights[first+i]
		if amount>.5 or (inclusive and amount==.5): selected.append(vertex)
	return selected

func cache_palms(surface_cache: Dictionary={}):
	if chains.is_empty(): return
	var meshes=[]; actor.Motion.collect_meshes(actor.model,meshes)
	for side in chains:
		var hand=chains[side].hand; var pose=world_pose(hand); var forward=Vector3.ZERO
		for word in ["middle","index"]:
			for child in rig.get_bone_children(hand):
				if word in rig.get_bone_name(child).to_lower(): forward=pose.basis.inverse()*(world_pose(child).origin-pose.origin); break
			if forward.length_squared()>.000001: break
		if forward.length_squared()<.000001: forward=Vector3.UP
		forward=forward.normalized()
		var normal=pose.basis.inverse()*(actor.global_basis*Vector3.BACK)
		normal=(normal-forward*normal.dot(forward)).normalized()
		if normal.length_squared()<.5: normal=forward.cross(Vector3.RIGHT).normalized()
		palms[side]={"frame":Basis(normal,forward,normal.cross(forward)).orthonormalized(),"points":PackedVector3Array(),"skin":[],"fingers":[],"panels":[]}
		for bone in rig.get_bone_count():
			var label=rig.get_bone_name(bone).to_lower()
			if not ["index","middle","ring","pinky"].any(func(word): return word in label) or rig.get_bone_children(bone).is_empty(): continue
			var depth=0; var ancestor=bone
			while ancestor>=0 and ancestor!=hand: ancestor=rig.get_bone_parent(ancestor); depth+=1
			if ancestor==hand and depth<=3: palms[side].fingers.append([bone,depth])
		for mesh in meshes:
			if not mesh.skin or mesh.get_node_or_null(mesh.skeleton)!=rig: continue
			var binds=[]; var indices=[]; var members=PackedByteArray()
			for bind in mesh.skin.get_bind_count():
				var bone=mesh.skin.get_bind_bone(bind)
				if bone<0: bone=rig.find_bone(mesh.skin.get_bind_name(bind))
				members.append(int(belongs_to(bone,hand)))
				indices.append(bone); binds.append(pose.affine_inverse()*world_pose(bone)*mesh.skin.get_bind_pose(bind) if bone>=0 else Transform3D.IDENTITY)
			if not members.has(1): continue
			var streams=grip_surfaces(mesh.mesh,surface_cache)
			for surface in streams.size():
				var arrays=streams[surface]; var vertices=arrays[Mesh.ARRAY_VERTEX]; var bones=arrays[Mesh.ARRAY_BONES]; var weights=arrays[Mesh.ARRAY_WEIGHTS]
				if bones==null or weights==null or vertices.is_empty(): continue
				var stride=int(bones.size()/vertices.size())
				# Keep only the indices belonging to this hand. A transverse rail
				# can cut the long edges of a mitten without touching any vertex.
				var panel={}
				for v in contact_vertices(bones,weights,stride,members):
					var point=Vector3.ZERO; var parts=[]
					for j in stride:
						var slot=bones[v*stride+j]; var part=weights[v*stride+j]
						if slot>=binds.size(): continue
						point+=(binds[slot]*vertices[v])*part
						if part>.0001 and indices[slot]>=0: parts.append([indices[slot],mesh.skin.get_bind_pose(slot)*vertices[v],part])
					panel[v]=palms[side].skin.size()
					palms[side].points.append(point)
					palms[side].skin.append(parts)
				if not panel.is_empty(): palms[side].panels.append([mesh.mesh,surface,panel])
		# Generated rigs without separate hand weights still get a palm surface.
		if palms[side].points.is_empty():
			for x in [-.022,.022]:
				for y in [.01,.07]:
					for z in [-.026,.026]: palms[side].points.append(palms[side].frame*Vector3(x,y,z))
		else:
			# The actor's forward axis can run across an imported palm rather
			# than out of it. Use the skinned hand's thinner transverse axis as
			# its normal, so wrist roll and finger curl use the actual palm face.
			var box=AABB(); var first=true; var inverse=palms[side].frame.inverse()
			for point in palms[side].points:
				var local=inverse*point
				box=AABB(local,Vector3.ZERO) if first else box.expand(local); first=false
			if box.size.z<box.size.x: normal=palms[side].frame.z
			var inward=actor.global_basis*Vector3(-signf(actor.to_local(pose.origin).x),0,0)
			if (pose.basis*normal).dot(inward)<0: normal=-normal
			palms[side].frame=Basis(normal,forward,normal.cross(forward)).orthonormalized()

func sharing_phone() -> bool:
	return current_item=="phone" and not str(player.game.campaign.social.views.get(player.peer_id,{}).get("kind","")).is_empty()

func portrait_lens():
	if not player.local or sharing_phone(): return null
	var app=player.game.campaign.handbook.phone.camera_app
	return app.portrait if is_instance_valid(app) and app.live and app.front else null

func orient_grip(side: String,frame_override: Variant=null):
	if not palms.has(side) or carrying: return
	if side=="right" and frame_override==null and (current_item in Props.ON_PALM or (current_item=="pizza" and pizza_equipment_pose())): orient_pizza_grip(); return
	if side=="right" and frame_override==null and Document.supports(current_item):
		var face=Document.reading_basis(actor)
		var frame=face*Document.pinch()
		var chain=chains.right
		var wrist=world_pose(chain.hand)
		var elbow=world_pose(chain.forearm)
		var axis=(wrist.origin-elbow.origin).normalized()
		var old=wrist.basis.orthonormalized()*palms.right.frame.x
		var roll=old.slide(axis).signed_angle_to(frame.x.slide(axis),axis)
		orient(chain.forearm,Basis(axis,roll*.7)*elbow.basis.orthonormalized())
		orient(chain.hand,frame*palms.right.frame.inverse())
		for finger in palms.right.fingers:
			rig.reset_bone_pose(finger[0])
			orient(finger[0],Basis(-frame.z,[0.,.11,-.08,.04][finger[1]])*world_pose(finger[0]).basis.orthonormalized())
		return
	var normal=actor.global_basis*Vector3.UP
	var fingers=actor.global_basis*Vector3.BACK
	if current_item=="phone":
		normal=player.global_basis*Vector3(0,0,-1 if sharing_phone() else 1)
		fingers=player.global_basis*Vector3.UP
		var aim=(world_pose(chains[side].hand).origin-world_pose(chains[side].forearm).origin).normalized()
		fingers=fingers.slerp(aim,smoothstep(0,1,player.held_item.lowered)).normalized()
		normal=(normal-fingers*normal.dot(fingers)).normalized()
	var frame: Basis=frame_override if frame_override is Basis else Basis(normal.normalized(),fingers.normalized(),normal.cross(fingers).normalized())
	orient(chains[side].hand,frame*palms[side].frame.inverse())
	# Bend the actual finger joints into a relaxed grip, using the palm's
	# measured axes rather than assuming imported bones rotate around X.
	var angles=[0,.12,.35,.20] if current_item=="phone" else [0,.25,.65,.45]
	for finger in palms[side].fingers:
		orient(finger[0],Basis(-frame.z.normalized(),angles[finger[1]])*world_pose(finger[0]).basis.orthonormalized())

# The housing map sits 3 km from the origin. Quantized weights can sum
# slightly below one: blending world positions there can move a grip by
# an entire hand. Skin around the wrist before returning to world space.
func palm_points(side: String,basis: Basis) -> PackedVector3Array:
	var wrist=world_pose(chains[side].hand); var inverse=basis.inverse()
	var points=PackedVector3Array(); var poses={}
	for vertex in palms[side].skin:
		var point=Vector3.ZERO; var total=0.0
		for part in vertex:
			if not poses.has(part[0]):
				var bone=world_pose(part[0]); bone.origin-=wrist.origin
				poses[part[0]]=bone
			point+=(poses[part[0]]*part[1])*part[2]; total+=float(part[2])
		if total>0: points.append(inverse*(point/total))
	if points.is_empty():
		for point in palms[side].points: points.append(inverse*(wrist.basis*point))
	return points

func palm_bounds(side: String,basis: Basis) -> AABB:
	return contact_bounds(palm_points(side,basis))

static func contact_bounds(points: PackedVector3Array) -> AABB:
	var result=AABB(); var first=true
	for point in points:
		if first: result=AABB(point,Vector3.ZERO); first=false
		else: result=result.expand(point)
	return result

func palm_contact(side: String,basis: Basis,axis: int,direction: float) -> Vector3:
	var points=palm_points(side,basis); var box=AABB(points[0],Vector3.ZERO)
	for point in points: box=box.expand(point)
	var center=box.get_center(); var nearest=INF
	for point in points:
		var offset=point-center; offset[axis]=0
		nearest=minf(nearest,offset.length_squared())
	var contact=points[0]; var surface=-INF
	# Select a real surface near the palm center, not an AABB corner
	# assembled from unrelated fingertips (which floats thin props in midair).
	for point in points:
		var offset=point-center; offset[axis]=0
		if offset.length_squared()>nearest+.000144: continue
		if point[axis]*direction>surface: contact=point; surface=point[axis]*direction
	return contact

func world_pose(index: int) -> Transform3D: return rig.global_transform*rig.get_bone_global_pose(index)
func orient(index: int,world_basis: Basis):
	var parent=rig.get_bone_parent(index)
	var basis=rig.global_basis if parent<0 else world_pose(parent).basis
	rig.set_bone_pose_rotation(index,(basis.inverse()*world_basis).orthonormalized().get_rotation_quaternion())
func swing(index: int,child: int,to: Vector3):
	var at=world_pose(index)
	var before=(world_pose(child).origin-at.origin).normalized()
	var after=(to-at.origin).normalized()
	orient(index,Basis(Quaternion(before,after))*at.basis.orthonormalized())
# The short-armed rigs need a natural shoulder reach at the service rack.
# Rotate the clavicle just enough for the existing two-link solver; do not
# stretch a bone, move the object, or relax the physical contact tolerance.
func reach_with_clavicle(chain: Dictionary,target: Vector3):
	var clavicle=rig.get_bone_parent(chain.arm)
	if clavicle<0 or not "shoulder" in rig.get_bone_name(clavicle).to_lower(): return
	var pivot=world_pose(clavicle)
	var shoulder=world_pose(chain.arm).origin
	var elbow=world_pose(chain.forearm).origin
	var reach=shoulder.distance_to(elbow)+elbow.distance_to(world_pose(chain.hand).origin)-.008
	if shoulder.distance_to(target)<=reach: return
	var lever=shoulder-pivot.origin; var goal=target-pivot.origin
	var axis=lever.cross(goal)
	if axis.length_squared()<.00000001: return
	var cosine=(lever.length_squared()+goal.length_squared()-reach*reach)/(2.0*lever.length()*goal.length())
	var angle=clampf(lever.angle_to(goal)-acos(clampf(cosine,-1.0,1.0)),0.0,.65)
	orient(clavicle,Basis(axis.normalized(),angle)*pivot.basis.orthonormalized())

func bend(start: int,middle: int,end: int,target: Vector3,pole: Vector3):
	var shoulder=world_pose(start).origin; var elbow=world_pose(middle).origin; var hand=world_pose(end).origin
	var a=shoulder.distance_to(elbow); var b=elbow.distance_to(hand)
	var vector=target-shoulder; var direction=vector.normalized(); var distance=clampf(vector.length(),absf(a-b)+.002,a+b-.002)
	var along=(a*a-b*b+distance*distance)/(2*distance); var height=sqrt(maxf(0,a*a-along*along))
	pole=pole.slide(direction).normalized()
	swing(start,middle,shoulder+direction*along+pole*height); swing(middle,end,target)

func solve(side: String,target: Vector3):
	if not chains.has(side): return
	var c=chains[side]
	var side_sign=signf(actor.to_local(world_pose(c.arm).origin).x)
	var pole=Vector3(side_sign*.65,-1,-.18)
	bend(c.arm,c.forearm,c.hand,target,actor.global_basis*pole)
	# Retain source wrist roll and align it with the forearm, avoiding a fold.
	var hand_basis=world_pose(c.hand).basis.orthonormalized()
	var palm=-1
	for child in rig.get_bone_children(c.hand):
		# Imported child order commonly starts with the thumb. Using it as the
		# palm axis rolled the wrist sideways and detached the visible grip.
		if "middle" in rig.get_bone_name(child).to_lower(): palm=child; break
	if palm>=0:
		var finger_axis=(world_pose(palm).origin-world_pose(c.hand).origin).normalized()
		var aim=(world_pose(c.hand).origin-world_pose(c.forearm).origin).normalized()
		if finger_axis.length()>.5: orient(c.hand,Basis(Quaternion(finger_axis,aim))*hand_basis)
	hand_error=maxf(hand_error,world_pose(c.hand).origin.distance_to(target))

func prepare_carried(key: String):
	if items.has(key): return
	var prop=Props.carried(key,library,player)
	prop.hide()
	actor.add_child(prop)
	items[key]=prop
	if player.local and player.game.campaign.enabled: player.game.campaign.mesh_layers(prop,4)

func _process_modification_with_delta(_delta: float):
	if not is_instance_valid(player) or not is_instance_valid(actor): return
	var form=Signing.current(player)
	if not form.is_empty() and chains.has("left") and chains.has("right"):
		current_item=""; carrying=false; sync_items()
		if not is_instance_valid(signature):
			signature=Signing.new(); signature.mount(actor,4 if player.local else 1)
		signature.present(player,form,_delta,false)
		signature.world_hands(self)
		return
	if is_instance_valid(signature) and signature.sheet.visible: signature.lower()
	if actor.has_meta("refuge_pose"):
		current_item=""; carrying=false; sync_items(); return
	if rest_motion:
		current_item=""; carrying=false; sync_items()
		rest_motion.apply(self)
		return
	if player.perch.active() or player.perch.amount>0.:
		current_item=""; carrying=false; sync_items()
		player.perch.pose(self)
		return
	if player.traversing and is_instance_valid(player.game.campaign) and player.game.campaign.active and player.game.campaign.fence_vault.hands(self):
		current_item=""; carrying=false; sync_items(); return
	if player.traversing and is_instance_valid(player.game.campaign) and player.game.campaign.active:
		var drain=player.game.campaign.access.drain(player)
		if drain:
			current_item=""; carrying=false; sync_items()
			drain.skeleton(self)
			return
	if player.traversing and is_instance_valid(player.game.campaign) and player.game.campaign.active and player.game.campaign.rides.pose(self):
		current_item=""; carrying=false; sync_items(); return
	if is_instance_valid(player.game.campaign) and player.game.campaign.active and player.game.campaign.rides.service.third_person(self):
		current_item=""; carrying=false; sync_items(); return
	if push.pose(self):
		current_item=""; carrying=false; sync_items(); return
	if player.traversing and (actor.locomotion=="seated" or (is_instance_valid(player.game.campaign) and player.game.campaign.active and player.game.campaign.five_day.evacuation.ride.active(player.game.campaign.public))):
		current_item=""; carrying=false; sync_items(); return
	if (is_instance_valid(hatch_contact) and hatch_contact.at_cover()) or actor.get_meta("sleep_pose",false) or (is_instance_valid(player.game.campaign) and player.game.campaign.active and (player.game.campaign.five_day.pizza.seated(player.peer_id) or not player.game.campaign.five_day.camp.operating(player.peer_id).is_empty())):
		current_item=""; carrying=false; sync_items(); return
	if is_instance_valid(player.game.campaign) and player.game.campaign.active and player.inventory.equipped=="window_boards" and preload("res://scripts/campaign/five_day_emergency_boards.gd").carrying(player.game.campaign.public,player.peer_id):
		current_item="window_boards"; carrying=false; hand_error=0.0
		# The subsequent board modifier poses the existing hands and moves the
		# scene kit. Creating an inventory prop here would duplicate its timber.
		sync_items(); return
	# The social swing uses the free left arm. Let the normal right-hand
	# solver finish the actual equipped item on this modified torso.
	var chapter=player.game.campaign
	if is_instance_valid(chapter) and chapter.active and is_instance_valid(chapter.slap.palm) and chapter.slap.palm.visible:
		chapter.slap.palm.pose(self)
	var state=player.game.state; var bag=player.inventory
	carrying=player.held_item.shows("cargo")
	var held=player.held_item.current
	current_item=held if player.held_item.lowered<.999 and held!="well_bypass" else ""
	if not items.has(current_item) and current_item not in ["","none","phone","nutrition","cargo"]:
		prepare_carried(current_item)
	if not items.has(current_item) and not carrying: sync_items(); return
	hand_error=0
	if not carrying and chains.has("right") and Grip.supports(current_item):
		grip_pose.pose(self)
		return
	if current_item=="medical_card" and not carrying and is_instance_valid(chapter) and chapter.active:
		var writing=items[current_item].get_node("BedsideWriting")
		if writing.sync(chapter,player.peer_id,_delta,false) and chains.has("left") and chains.has("right"):
			writing.world_hands(self)
			return
	for side in chains:
		if side=="left" and not carrying and current_item!="terminal": continue
		var sign_x=signf(actor.to_local(world_pose(chains[side].arm).origin).x)
		var at=Vector3(sign_x*(.22 if carrying else .23),1.10 if carrying else 1.19,.32 if carrying else .33)
		at.y-=.36 if player.crouching else 0.0
		at.y-=.45*smoothstep(0,1,player.held_item.lowered)
		if current_item=="phone":
			at+=Vector3(0,.25+(.05 if sharing_phone() else 0),-.08)*(1-player.held_item.lowered)
			var portrait=portrait_lens()
			if portrait!=null:
				portrait.pose(self,at)
				continue
		if current_item in ["revival","defibrillator"]: at+=Vector3(0,-.12,.13)
		if bag.busy(player): at+=Vector3(0,.04,-.035)*sin(bag.progress(player)*PI)
		solve(side,actor.to_global(at))
		orient_grip(side)

func flashlight_skin_to_rig() -> Basis:
	ensure_palm_skin()
	var primary: MeshInstance3D; var best=0
	var fitted=Grip.supports(current_item)
	for row in well_palm_surfaces:
		var count=row.crease.size() if fitted else row.palm.size()
		if count>best: best=count; primary=row.source.get_ref()
	return (rig.global_basis*primary.global_basis.inverse()).orthonormalized() if is_instance_valid(primary) else Basis.IDENTITY

func flashlight_skin_contact(seat_only: bool=false) -> Dictionary:
	# Preserve the source bind identities, positive influences and source mesh.
	ensure_palm_skin()
	var points=PackedVector3Array(); var spans=[]; var poses={}
	var primary: MeshInstance3D; var primary_count=0
	var fitted=Grip.supports(current_item)
	var closed=grip_pose.torch.active
	for row in well_palm_surfaces:
		var source: MeshInstance3D=row.source.get_ref()
		var eligible=row.crease if fitted else row.palm
		# A single digit hinge can carry even the palm crease. Find the
		# closest vertex once on the closed mesh, then re-skin that same
		# vertex on every skeleton_updated. Never cache a world position.
		if closed: eligible=row.get("torch_seat",row.vertices) if seat_only else row.vertices
		if eligible.is_empty(): continue
		if eligible.size()>primary_count: primary=source; primary_count=eligible.size()
		spans.append([points.size(),source,row,eligible])
		for vertex in eligible:
			var local=Vector3.ZERO
			for part in vertex:
				if not poses.has(part[0]): poses[part[0]]=rig.get_bone_global_pose(part[0])
				local+=(poses[part[0]]*part[1])*part[2]
			points.append(source.global_transform*local)
	if not is_instance_valid(primary) or points.is_empty(): return {}
	var hand=primary.global_transform*rig.get_bone_global_pose(chains.right.hand)
	var frame=hand.basis.orthonormalized()*palms.right.frame
	var basis=Basis(frame.y,frame.x,-frame.z)
	var selected=-1; var nearest=INF
	if fitted:
		basis=frame*grip_pose.palm_in_item(current_item).inverse()
		var pad=hand.origin+frame*(grip_pose.torch.pad if closed else grip_pose.pad)
		for index in points.size():
			var distance=points[index].distance_squared_to(pad)
			if distance<nearest: selected=index; nearest=distance
	else:
		var inverse=basis.inverse(); var locals=PackedVector3Array(); var box=AABB()
		for point in points:
			var local=inverse*(point-hand.origin); locals.append(local)
			box=AABB(local,Vector3.ZERO) if locals.size()==1 else box.expand(local)
		var center=box.get_center(); var height=-INF
		for point in locals:
			var transverse=point-center; transverse.y=0; nearest=minf(nearest,transverse.length_squared())
		for index in locals.size():
			var point=locals[index]; var transverse=point-center; transverse.y=0
			if transverse.length_squared()<=nearest+.000144 and point.y>height: selected=index; height=point.y
	# Build evidence only for the selected vertex, not every palm vertex.
	var record={}
	var remember=closed and seat_only and points.size()>1
	if remember:
		# Mesh or Skin changes rebuild these rows in ensure_palm_skin().
		for span in spans: span[2].torch_seat=[]
	for span in spans:
		var offset=int(span[0]); var row=span[2]
		if selected<offset or selected>=offset+span[3].size(): continue
		var source: MeshInstance3D=span[1]
		record={"mesh_world":source.global_transform,"skin":row.skin,"parts":span[3][selected-offset],"surface":row.surface,"mesh_id":source.get_instance_id()}
		if remember:
			row.torch_seat=[record.parts]
			points=PackedVector3Array([points[selected]])
			selected=0
		break
	# One real deformed original vertex, plus the existing 1 mm clearance.
	return {"basis":basis,"contact":points[selected]+basis*Vector3(0,.001,0),"vertex":points[selected],"record":record,"bone_local":poses,"skin_hand":hand,"rig_world":rig.global_transform,"points":points}

func sync_items(final_pose: bool=false):
	if final_pose: flashlight_pose={}

	for key in items:
		var item=items[key]; item.visible=key==current_item and not carrying and not actor.get_meta("sleep_pose",false)
		if not item.visible or not chains.has("right"): continue
		if Document.supports(key):
			if not final_pose: continue
			if is_instance_valid(player.game.campaign) and player.game.campaign.active: Document.update(item,player.game.campaign.public)
			if key=="medical_card" and chains.has("left"):
				var writing=item.get_node("BedsideWriting")
				if writing.visible and writing.pen.visible: continue # Both wrists already solved about the writing surface.
			Document.present(self,item,key)
			continue
		if key=="flashlight":
			# Intermediate modifier passes set visibility only. Position and evidence
			# come from the final skeleton_updated pose consumed by original Skin.
			if not final_pose: continue
			var pose=flashlight_skin_contact(true)
			if pose.is_empty(): item.hide(); continue
			item.global_transform=Props.at_grip(item,pose.basis,pose.contact)
			pose.item_world=item.global_transform
			pose.grip_world=item.global_transform*Props.marker_transform(item,"Grip")
			pose.source="skeleton_updated"; pose.frame=Engine.get_process_frames()
			flashlight_pose=pose; continue
		if Grip.supports(key):
			if not final_pose and key not in Props.BOTTLE_GRIP: continue
			var seat=flashlight_skin_contact()
			if seat.is_empty(): item.hide(); continue
			if key=="portable_power" and is_instance_valid(player.game.campaign) and player.game.campaign.active:
				preload("res://scripts/campaign/five_day_charge_panel.gd").readout(item.get_child(0),player.game.campaign.public)
			if not grip_bounds.has(key): grip_bounds[key]=library.bounds(item,item.transform.affine_inverse())
			item.global_transform=grip_pose.mount(key,seat,grip_bounds[key])
			if key=="powerbank": preload("res://scripts/powerbank_link.gd").sync(item,player)
			elif key=="detector":
				const Meter=preload("res://scripts/campaign/induction_meter.gd")
				Meter.seat(item,grip_pose)
				if "emf_until" in player: Meter.sense(item,player)
			continue
		if key=="revival":
			if not final_pose: continue
			var palm=flashlight_skin_contact()
			if palm.is_empty(): item.hide(); continue
			preload("res://scripts/campaign/echo_charm.gd").hang(item,actor.global_basis.orthonormalized(),palm.points,player.revive_progress)
			continue
		if key in Props.ON_PALM or (key=="pizza" and pizza_equipment_pose()):
			if not final_pose: continue
			var basis=actor.global_basis.orthonormalized()
			var support=pizza_skin_support(basis)
			if support.is_empty(): item.hide(); continue
			if key=="defibrillator": preload("res://scripts/campaign/relay_monitor.gd").update(item,player.revive_progress)
			var box=library.bounds(item,item.transform.affine_inverse())
			var seat=box.get_center(); seat.y=box.position.y
			if key=="pizza": seat.x=box.end.x-.025
			item.global_transform=Transform3D(basis,support.point-basis*seat); continue
		var hand=world_pose(chains.right.hand).origin
		# Derive the item's axes from the final modified wrist. Actor-space
		# axes leave props upright when another pose rolls the hand.
		var frame=world_pose(chains.right.hand).basis.orthonormalized()*palms.right.frame
		var basis=Basis(-frame.z,frame.x,-frame.y)
		if not grip_bounds.has(key): grip_bounds[key]=library.bounds(item,item.transform.affine_inverse())
		var bounds: AABB=grip_bounds[key]
		if key=="phone":
			var chapter=player.game.campaign
			# The glass normal (+Z) points along the player's forward (-Z) for sharing.
			basis=Basis(-frame.z,frame.y,frame.x)
			# Touch the lower side rail with the thumb; keep all hand geometry
			# outside the handset instead of burying an open palm in its glass.
			var contact=palm_contact("right",basis,0,-1)-Vector3(bounds.end.x-.0005,bounds.position.y+.035,bounds.get_center().z)
			item.global_transform=Transform3D(basis,hand+basis*contact)
			if final_pose:
				var portrait=portrait_lens()
				if portrait!=null: portrait.frame(self,item)
			if player.local and not chapter.handbook.phone.juxin.world_show and not chapter.handbook.phone.camera_app.live and not chapter.spiderbot.viewing(): item.hide()
		else:
			var grip=Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)
			var contact=palm_contact("right",basis,1,1)+Vector3(0,.001,0)-grip
			item.global_transform=Transform3D(basis,hand+basis*contact)

func pizza_equipment_pose() -> bool:
	# Shared dining owns its authored hands/three bites. Only ordinary held
	# inventory and nutrition use this flat-slice support pose.
	var chapter=player.game.campaign
	return not (is_instance_valid(chapter) and chapter.active and chapter.five_day.pizza.seated(player.peer_id))

func orient_pizza_grip(radial: Vector3=Vector3.RIGHT):
	if not chains.has("right") or not palms.has("right"): return
	# A flat slice rests along the original palm/fingers. Keep imported local
	# finger rests instead of applying the generic wrapping grip through it.
	var basis=actor.global_basis.orthonormalized()
	var normal=basis*Vector3.UP; var fingers=basis*(-radial)
	var frame=Basis(normal,fingers,normal.cross(fingers))
	orient(chains.right.hand,flashlight_skin_to_rig()*frame*palms.right.frame.inverse())
	var pending=Array(rig.get_bone_children(chains.right.hand))
	while not pending.is_empty():
		var bone=int(pending.pop_front()); pending.append_array(Array(rig.get_bone_children(bone)))
		var rotation=rig.get_bone_rest(bone).basis.orthonormalized().get_rotation_quaternion()
		if rig.get_bone_parent(bone)==chains.right.hand:
			var digit=rig.get_bone_name(bone).to_lower()
			rotation=rotation*Quaternion(Vector3.RIGHT,-.45 if "thumb" in digit else -.25)
		rig.set_bone_pose_rotation(bone,rotation)

func pizza_skin_support(basis: Basis) -> Dictionary:
	var skin=flashlight_skin_contact()
	if skin.is_empty(): return {}
	var points: PackedVector3Array=skin.points; var inverse=basis.inverse(); var box=AABB(inverse*points[0],Vector3.ZERO)
	for point in points: box=box.expand(inverse*point)
	var center=box.get_center(); var closest=INF
	for point in points:
		var offset=inverse*point-center; offset.y=0; closest=minf(closest,offset.length_squared())
	var selected=points[0]; var height=-INF
	for point in points:
		var local=inverse*point; var offset=local-center; offset.y=0
		if offset.length_squared()<=closest+.0001 and local.y>height: height=local.y; selected=point
	return {"point":selected+basis*Vector3(0,.001,0),"vertex":selected,"source":"original_final_Skin_hand_body","mesh_world":skin.record.mesh_world}

func pizza_mouth() -> Dictionary:
	var source=pizza_face_cache.get("source")
	var mesh=source.get_ref() if source is WeakRef else null
	if is_instance_valid(mesh) and mesh.mesh==pizza_face_cache.mesh and mesh.skin==pizza_face_cache.skin:
		var head=mesh.global_transform*rig.get_bone_global_pose(pizza_face_cache.bone)
		return {"point":head*pizza_face_cache.local,"source":pizza_face_cache.label}
	var head_bone=-1
	for bone in rig.get_bone_count():
		if actor.Motion.tag(rig.get_bone_name(bone))=="head": head_bone=bone; break
	if head_bone<0: return {}
	var meshes=[]; actor.Motion.collect_meshes(actor.model,meshes)
	for node in meshes:
		if not node.skin or node.get_node_or_null(node.skeleton)!=rig: continue
		if node.mesh and node.mesh.has_meta("lip_socket"):
			# The seam is known in head-bone space. Hair volume and posture
			# must not move food up to the nose or below the chin.
			var local=node.mesh.get_meta("lip_socket")*Vector3(0,0,.008)
			var joint=node.global_transform*rig.get_bone_global_pose(head_bone)
			pizza_face_cache={"source":weakref(node),"mesh":node.mesh,"skin":node.skin,"bone":head_bone,"local":local,"label":"articulated_skin_lip_seam"}
			return {"point":joint*local,"source":pizza_face_cache.label}
		var indices=[]; var binds=[]
		for bind in node.skin.get_bind_count():
			var bone=node.skin.get_bind_bone(bind)
			if bone<0: bone=rig.find_bone(node.skin.get_bind_name(bind))
			indices.append(bone); binds.append(node.skin.get_bind_pose(bind))
		var points=PackedVector3Array(); var poses={}
		for surface in node.mesh.get_surface_count():
			var arrays=node.mesh.surface_get_arrays(surface); var vertices=arrays[Mesh.ARRAY_VERTEX]; var bones=arrays[Mesh.ARRAY_BONES]; var weights=arrays[Mesh.ARRAY_WEIGHTS]
			if bones==null or weights==null: continue
			var stride=int(bones.size()/vertices.size())
			for vertex in vertices.size():
				var head_weight=0.0
				for part in stride:
					var slot=bones[vertex*stride+part]
					if slot<indices.size() and indices[slot]==head_bone: head_weight+=weights[vertex*stride+part]
				if head_weight<.75: continue
				var point=Vector3.ZERO
				for part in stride:
					var slot=bones[vertex*stride+part]; var weight=weights[vertex*stride+part]
					if weight<=0 or slot>=indices.size() or indices[slot]<0: continue
					var bone=indices[slot]
					if not poses.has(bone): poses[bone]=rig.get_bone_global_pose(bone)
					point+=(poses[bone]*binds[slot]*vertices[vertex])*weight
				points.append(actor.to_local(node.global_transform*point))
		if points.size()<8: continue
		var bounds=AABB(points[0],Vector3.ZERO)
		for point in points: bounds=bounds.expand(point)
		var center=bounds.get_center(); var height=bounds.position.y+bounds.size.y*.24; var front=-INF
		for point in points:
			if absf(point.x-center.x)<.025 and absf(point.y-height)<.018: front=maxf(front,point.z)
		if not is_finite(front): front=bounds.end.z-.015
		# The head joint is near the neck on the imported cast, so a negative
		# fixed head offset placed food below the chin. Fit the lower face once
		# from real head-weighted vertices and retain a source-aware head-local
		# point. The 8mm outward clearance avoids pushing through closed lips.
		var mouth=actor.to_global(Vector3(center.x,height,front+.008))
		var head=node.global_transform*rig.get_bone_global_pose(head_bone)
		pizza_face_cache={"source":weakref(node),"mesh":node.mesh,"skin":node.skin,"bone":head_bone,"local":head.affine_inverse()*mouth,"label":"original_head_Skin_lower_face_band"}
		return {"point":mouth,"source":"original_head_Skin_lower_face_band"}
	return {}
