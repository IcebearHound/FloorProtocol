extends RefCounted
## Presentation only. Injury identity and dressing consumption remain host owned.
const Contact=preload("res://scripts/campaign/hatch_contact.gd")
const Lip=preload("res://scripts/campaign/hatch_lip.gd")
var contact
const Identity=preload("res://scripts/campaign/five_day_care_identity.gd")
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
var surface_root: Node3D
var palm_pose:=Transform3D.IDENTITY
var grip: Node3D
var guard: MeshInstance3D
var fingers
var forearm: Node3D
var dressing: Node3D
var view_light: OmniLight3D
# Use the player's imported Skin and the existing right-arm extraction. Only
# this first-person pose is separate; the original actor is not re-posed.
var press_arm
var press_amount=0.
const Jacket=preload("res://scripts/campaign/insulating_cuff.gd")
var rolled=[]
var patient_arm: Node3D
var view_rig: Skeleton3D
var view_solver: SkeletonModifier3D
var source_rig: Skeleton3D
var meshes := []
var bend_bones := []
var pad_profiles := {}
# Reuse only the program across the train handoff. Coverage and the fitted
# geometry are specific to this arm and must not follow the next patient.
static var gauze_program: Shader
var local_cloth: MeshInstance3D
var inspection:=0.
var local_layers := false
var skin_mark: StandardMaterial3D
var peer_mark: ArrayMesh
var thumb_joints := []
const HAND_ROLL=.17
const Layers=preload("res://scripts/render_layers.gd")
var lit_bottle: Node3D
var bottle_box: AABB
var bottle_layers := {}
var bottle_contact := Vector3.ZERO
const DRESS_SECONDS=6.0
var last_progress=-1.0
var dress_stamp=-1000.0
# Use the seat's real knees and hands, including the already rolled and
# dyed arm. Only this cut is visible to our eyes; the full actor stays on
# its normal layer for mirrors, phones and other players.
class Lap extends "res://scripts/campaign/ride_body.gd":
	var visuals: WeakRef
	var eq
	var cuffs=[]
	var seam=Vector3.ZERO

	func member(e,bone: int) -> bool:
		return super.member(e,bone) and not e.arm_bone(bone,"right")

	func fit(e):
		eq=e
		super.fit(e)
		var arm=visuals.get_ref()
		if cuffs.is_empty(): cuffs=arm.Jacket.roll(self)
		for row in arm.meshes:
			attach_skin(row.source.get_ref(),row.copy.mesh,[])

	# Sample AFTER the seated clip and RestMotion have both run. A camera
	# arm overlaid on the knees would slip every time the player breathes.
	func align_skin():
		if not visible or not is_instance_valid(eq) or not eq.rest_motion: return
		super.align_skin()
		var arm=visuals.get_ref()
		if arm==null or arm.source_rig!=rig: return
		arm.Jacket.push_up(cuffs,eq,"right")
		var chain=eq.chains.right
		var joint: Transform3D=eq.world_pose(chain.forearm)
		var wrist: Vector3=eq.world_pose(chain.hand).origin
		var axis=joint.origin.direction_to(wrist)
		var point=joint.origin.lerp(wrist,.52)
		# Cache the seam in forearm space. Turning toward the door must
		# not spin the weave or its stain around the wrist.
		if seam.is_zero_approx():
			var outward: Vector3=(eq.player.camera.global_position-point).slide(axis)
			if outward.length_squared()<.0001:
				outward=(Vector3.UP if absf(axis.y)<.9 else Vector3.RIGHT).slide(axis)
			seam=joint.basis.inverse()*outward.normalized()
		var face=(joint.basis*seam).slide(axis).normalized()
		var pose=Transform3D(Basis(axis.cross(face),axis,face),point)
		if not arm.pad_profiles.has("lap") or not arm.local_cloth.visible or arm.local_cloth.mesh!=arm.pad_profiles.lap.cloth:
			arm.local_dressing(pose,"lap",1.,true)
		else:
			arm.dressing.global_transform=pose

var lap: Lap

func setup(world):
	_world=weakref(world)
	grip=w.Assets.instantiate("hatch_grip"); w.root.add_child(grip)
	fingers=preload("res://scripts/campaign/hatch_grasp.gd").new()
	fingers.build(grip)
	for part in grip.get_children(): part.visible=part==fingers
	grip.hide()
	setup_arm(w.root)

# A later examination can use the same skin, wrap and palm without loading
# the apartment or constructing the hatch and its grip.
func setup_arm(root: Node3D):
	surface_root=root
	const Assets=preload("res://scripts/campaign/five_day_assets.gd")
	forearm=Assets.instantiate("injury_forearm"); root.add_child(forearm)
	dressing=Assets.instantiate("forearm_dressing"); root.add_child(dressing)
	# The sealed pack stays on the table. Only unwound gauze belongs on an arm.
	dressing.get_node("SealedPad").hide()
	# The close-up injury shares the first-person layer, but remains in this
	# world rather than the equipment viewport's separately lit world.
	view_light=OmniLight3D.new(); root.add_child(view_light)
	view_light.light_color=Color("e4e3c7"); view_light.light_energy=.85
	view_light.omni_range=.85; view_light.shadow_enabled=false; view_light.light_cull_mask=2
	view_light.hide()
	forearm.hide(); dressing.hide()
func first_person_layers(local: bool):
	local_layers=local
	view_light.light_cull_mask=2 if local else 1
	view_light.omni_range=.85 if local else 1.25
	for object in [grip,forearm,dressing]:
		if not is_instance_valid(object): continue
		for mesh in object.find_children("*","MeshInstance3D",true,false):
			preload("res://scripts/render_layers.gd").set_mask(mesh,2 if local else 1)
			mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if local else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
func locomotion(p,normal: String) -> String:
	if w==null or w.c==null: return normal
	var f=w.c.public.get("five_day",{}); var injury=f.get("injury",{})
	if injury.is_empty(): return normal
	var hurt=int(injury.get("actor",0))==p.peer_id
	var hold=f.get("holds",{}).get("dress",{})
	if f.get("event","")=="D5-07" and float(hold.get("progress",0))>0 and Time.get_ticks_msec()/1000.0-dress_stamp<.4 and not injury.get("treated",false):
		if hurt: return "bandage_patient"
		if int(hold.get("actor",0))==p.peer_id: return "bandage_helper"
	if hurt and normal=="idle" and not injury.get("treated",false): return "injured_guard"
	return normal
func detach_contact():
	if is_instance_valid(contact): contact.detach()
	contact=null

func peer_view(p,s: Dictionary,insertion: float,trapped: bool,treated: bool,progress: float):
	release_bottle()
	if not is_instance_valid(p.equipment) or not p.avatar.is_visible_in_tree() or p.hidden or p.traversing or p.captured or p.downed:
		detach_contact()
		return
	if not is_instance_valid(contact) or contact.equipment!=p.equipment:
		detach_contact()
		contact=Contact.new()
		contact.attach(p.equipment,self)
		first_person_layers(false)
		original_dressing()
	var pin: Vector3=w.c.targets.five_final_pin.global_position
	contact.update(pin,insertion,trapped,s.get("escape",{}),w.c.public.total_time)
	if insertion>0. or trapped:
		grip.visible=trapped
		view_light.light_energy=.42
		view_light.global_position=pin+Vector3(-.19,.47,.27)
		view_light.show()
		return
	present_arm(p,progress)
	for part in ["Sleeve","Forearm","Hand"]: forearm.get_node(part).hide()
	forearm.get_node("Wound").show()
	forearm.visible=not treated
	dressing.visible=treated or progress>0.
	dressing.scale=Vector3(1,1 if treated else clampf(progress,.08,1),1)

func present_arm(p,progress: float):
	var f=w.c.public.five_day
	var hold=f.holds.get("dress",{})
	var operator_id=int(hold.get("actor",0))
	var direction=Vector3.ZERO
	if f.event=="D5-07" and f.done.has("kit") and not f.done.has("record") and p.inventory.equipped=="none" and not p.dev_third_person and p.velocity.length_squared()<.05:
		var nearest=1.91
		for id in w.c.game.players:
			var helper=w.c.game.players[id]
			if helper==p or helper.hidden or helper.downed or helper.traversing: continue
			var offset: Vector3=helper.global_position-p.global_position
			if offset.length()>nearest: continue
			direction=offset.slide(Vector3.UP)
			nearest=offset.length()
			if id==operator_id and not hold.get("released",false): break
	contact.bedside(direction,progress,operator_id==p.peer_id and not hold.get("released",false))

func press_cloth(p,pose: Transform3D,progress: float,hold: Dictionary,seam: PackedVector3Array):
	var moving=progress>0. and not hold.get("released",false) and int(hold.get("actor",0))==p.peer_id and Time.get_ticks_msec()/1000.0-dress_stamp<.31
	press_amount=move_toward(press_amount,1. if moving else 0.,w.root.get_process_delta_time()*5.)
	if press_amount==0.: return
	if not is_instance_valid(press_arm) or press_arm.original!=p.equipment.rig:
		if is_instance_valid(press_arm): press_arm.queue_free()
		press_arm=preload("res://scripts/campaign/care_hand.gd").new()
		surface_root.add_child(press_arm)
		press_arm.build(p)
	var along=lerpf(-.047,.047,clampf(progress-.056,0.,1.))
	var contact=seam[0]
	for i in range(1,seam.size()):
		if along<=seam[i].y:
			contact=seam[i-1].lerp(seam[i],inverse_lerp(seam[i-1].y,seam[i].y,along))
			break
	press_arm.wrap(p,pose,progress,press_amount,pose*contact)

func build_patient_arm(p) -> bool:
	if is_instance_valid(lap):
		lap.hide(); lap.queue_free(); lap=null
	if is_instance_valid(patient_arm):
		patient_arm.hide()
		patient_arm.queue_free()
	patient_arm=null; meshes.clear(); bend_bones.clear(); thumb_joints.clear(); pad_profiles.clear()
	var equipment=p.equipment
	source_rig=equipment.rig if is_instance_valid(equipment) else null
	if not is_instance_valid(source_rig) or not equipment.chains.has("right") or not equipment.palms.has("right"): return false
	var chain=equipment.chains.right
	patient_arm=Node3D.new(); patient_arm.name="InjuryOriginalRightArm"; surface_root.add_child(patient_arm); patient_arm.hide()
	rolled=Jacket.roll(patient_arm)
	view_rig=Skeleton3D.new(); patient_arm.add_child(view_rig)
	for bone in source_rig.get_bone_count():
		view_rig.add_bone(source_rig.get_bone_name(bone))
		view_rig.set_bone_parent(bone,source_rig.get_bone_parent(bone))
		view_rig.set_bone_rest(bone,source_rig.get_bone_rest(bone))
	view_rig.reset_bone_poses()
	view_solver=equipment.get_script().new(); view_rig.add_child(view_solver)
	view_solver.active=false; view_solver.process_mode=Node.PROCESS_MODE_DISABLED
	view_solver.rig=view_rig; view_solver.actor=p.camera; view_solver.chains={"right":chain}
	view_solver.palms={"right":equipment.palms.right}
	for key in ["arm","forearm","hand"]: bend_bones.append(chain[key])
	for finger in equipment.palms.right.fingers: bend_bones.append(finger[0])
	for bone in view_rig.get_bone_count():
		# The imported PSX thumb is separate from its grouped four-finger
		# mesh. Let it curl toward the palm rather than sticking out at rest.
		var label:=view_rig.get_bone_name(bone).to_lower()
		if not ("righthandthumb1" in label or "righthandthumb2" in label): continue
		thumb_joints.append(bone); bend_bones.append(bone)
	for source in p.avatar.model.find_children("*","MeshInstance3D",true,false):
		if not source.mesh or not source.skin or source.get_node_or_null(source.skeleton)!=source_rig: continue
		var extracted=equipment.build_well_arm_mesh(source,"right",false,true)
		if extracted.mesh.get_surface_count()==0: continue
		var copy=MeshInstance3D.new(); patient_arm.add_child(copy)
		copy.mesh=extracted.mesh; copy.skin=source.skin; copy.skeleton=copy.get_path_to(view_rig)
		copy.layers=2; copy.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; copy.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		meshes.append({"copy":copy,"source":weakref(source)})
	return not meshes.is_empty()

func patient_arm_pose(p,progress: float,treated: bool,resting: bool,bottle: Node3D=null,reach: Vector3=Vector3.ZERO,supporting: bool=false,lens: Node3D=null,tuck: float=0.,show_bite: float=0.) -> Transform3D:
	var palm_up:=supporting or bottle!=null
	var eye: Transform3D=lens.global_transform if lens else p.camera.global_transform
	view_solver.actor=lens if lens else p.camera
	var equipment=p.equipment
	var chain=equipment.chains.right; var anatomy=equipment.palms.right
	var arm: int=chain.arm; var elbow: int=chain.forearm; var hand: int=chain.hand
	var avatar_frame: Transform3D=p.avatar.global_transform.affine_inverse()*source_rig.global_transform
	view_rig.global_transform=eye*Transform3D(Basis(Vector3.UP,PI),Vector3.ZERO)*avatar_frame
	# The off-screen right shoulder holds the upper arm. The elbow stays
	# low and outboard; the original wrist, palm and fingers turn inward.
	for bone in bend_bones: view_rig.reset_bone_pose(bone)
	var shoulder: Vector3=view_solver.world_pose(arm).origin
	var raised:=.035 if progress>0.0 and not treated else 0.0
	var low:=.034 if resting else 0.0
	var shoulder_at=Vector3(.355,-.24,-.17)+Vector3(.041,-.074,.026)*tuck
	if reach!=Vector3.ZERO:
		# Keep the cut at the shoulder outside the lens, even at full reach.
		shoulder_at=Vector3(.401,-.244,-.121)+reach*.19
	var protect=Vector3(.082,-.31,.19)*tuck
	var wrist_target=Vector3(.215,-.160+raised-low-(.045 if bottle else 0.0),-.52)+reach+protect
	var pole:=Vector3(.65,-1.,-.18)
	if show_bite>0.:
		# The point the dressing actually wraps, not the wrist joint, is
		# brought under the reticle. Use this actor's two real bone lengths.
		var joint: Vector3=view_solver.world_pose(elbow).origin
		var length_upper:=joint.distance_to(shoulder)
		var length_lower:=joint.distance_to(view_solver.world_pose(hand).origin)
		var across:=Vector3(-.89,.38,-.205).normalized()*length_lower
		var bend_at:=Vector3(.025,-.028,-.385)-across*.52
		var back:=Vector3(.56,-.26,.87).normalized()
		shoulder_at=shoulder_at.lerp(bend_at+back*length_upper,show_bite)
		wrist_target=wrist_target.lerp(bend_at+across,show_bite)
		pole=pole.lerp(-back,show_bite)
	view_rig.global_position+=eye*shoulder_at-shoulder
	if show_bite>0.:
		view_solver.bend(arm,elbow,hand,eye*wrist_target,eye.basis*pole)
	else:
		view_solver.solve("right",eye*wrist_target)
	var elbow_at: Vector3=view_solver.world_pose(elbow).origin
	var wrist_at: Vector3=view_solver.world_pose(hand).origin
	var axis: Vector3=(wrist_at-elbow_at).normalized()
	var y: Vector3=(axis+eye.basis*Vector3(-.62,.19,0)).normalized()
	var top: Vector3=(eye.origin-wrist_at).normalized()
	var x: Vector3=(Basis(y,HAND_ROLL+.28*tuck)*(top-y*top.dot(y))).normalized()
	# Imported palm frame x points inward. In this pose the back of the
	# original hand is toward the eyes, the thumb is on the medial side.
	var hand_frame:=Basis(-x,y,(-x).cross(y)).orthonormalized()
	if palm_up:
		# Turn the same palm upwards to cradle the real bottle base. The
		# uninjured scene equipment or a second authored hand is not needed.
		y=(eye.basis*Vector3(-.83,.08,-.55)).normalized()
		var support: Vector3=eye.basis*Vector3(.015,.92,.39)
		var normal: Vector3=(support-y*support.dot(y)).normalized()
		hand_frame=Basis(normal,y,normal.cross(y)).orthonormalized()
	if reach!=Vector3.ZERO or not palm_up:
		# Share the twist on both the hatch reach and the inward bedside
		# turn. The bottle pose already follows the solved palm.
		var current: Vector3=view_solver.world_pose(hand).basis.orthonormalized()*anatomy.frame.x
		var turn=current.slide(axis).signed_angle_to(hand_frame.x.slide(axis),axis)
		var forearm_basis: Basis=view_solver.world_pose(elbow).basis.orthonormalized()
		view_solver.orient(elbow,Basis(axis,turn*.72)*forearm_basis)
	view_solver.orient(hand,hand_frame*anatomy.frame.inverse())
	for i in thumb_joints.size():
		var bone: int=thumb_joints[i]
		var rest:=view_rig.get_bone_pose_rotation(bone)
		view_rig.set_bone_pose_rotation(bone,rest*Quaternion(Vector3.RIGHT,deg_to_rad((-25.0 if i==0 else 11.0) if palm_up else (-8.0 if i==0 else 15.0))))
	for finger in anatomy.fingers:
		var bone: int=finger[0]
		var angle: float=([0.0,.12,.29,.19] if palm_up else [0.0,.13,.27,.20])[mini(int(finger[1]),3)]
		angle+=show_bite*[0.,.11,.14,.055][mini(int(finger[1]),3)]
		view_solver.orient(bone,Basis(-hand_frame.z,angle)*view_solver.world_pose(bone).basis.orthonormalized())
	for row in meshes:
		var source: MeshInstance3D=row.source.get_ref()
		row.copy.global_transform=view_rig.global_transform*(source_rig.global_transform.affine_inverse()*source.global_transform)
		row.copy.visible=source.visible
	Jacket.push_up(rolled,view_solver,"right")
	patient_arm.show()
	if palm_up:
		var up:=hand_frame.x
		var front: Vector3=(eye.basis.z-up*eye.basis.z.dot(up)).normalized()
		var basis:=Basis(up.cross(front),up,front)
		var palm: Vector3=view_solver.palm_contact("right",basis,1,1)
		palm_pose=Transform3D(basis,wrist_at+basis*(palm+Vector3.UP*.001))
		if bottle: bind_bottle(bottle)
	var point: Vector3=elbow_at.lerp(wrist_at,.52)
	var toward: Vector3=eye.origin-point
	var normal: Vector3=(toward-axis*toward.dot(axis)).normalized()
	return Transform3D(Basis(axis.cross(normal),axis,normal),point)

func held_bottle(f: Dictionary,p) -> Node3D:
	var row=f.get("world",{}).get("medical_care",{}).get("supplies",{}).get("water",{})
	if row.get("mode","")!="held" or p.inventory.equipped!="care_water": return null
	var token:=Identity.token(w.c,p.peer_id)
	if token.is_empty() or row.get("holder","")!=token: return null
	var model=w.medical_care.models.get("water")
	return model if is_instance_valid(model) and model.is_visible_in_tree() else null

func release_bottle():
	if is_instance_valid(lit_bottle):
		for mesh in bottle_layers:
			if is_instance_valid(mesh): Layers.set_mask(mesh,bottle_layers[mesh])
	lit_bottle=null; bottle_layers.clear()

func bind_bottle(bottle: Node3D):
	if bottle!=lit_bottle:
		release_bottle()
		lit_bottle=bottle
		bottle_box=w.medical_care.supplies.mesh_bounds(bottle,bottle.transform.affine_inverse())
		for mesh in bottle.find_children("*","MeshInstance3D",true,false):
			bottle_layers[mesh]=mesh.layers; Layers.set_mask(mesh,2)
	# Move the one original visible world bottle to the measured surface of
	# this pose's own palm. Neither its target volume nor its custody changes.
	var scale:=bottle.global_basis.get_scale()
	var contact:=Vector3(bottle_box.get_center().x,bottle_box.position.y,bottle_box.get_center().z)*scale
	bottle_contact=palm_pose.origin
	bottle.global_transform=Transform3D(palm_pose.basis.scaled_local(scale),palm_pose*(-contact))

func sample_skin(pose: Transform3D,seated:=false) -> Dictionary:
	# Intersect the actual visible Skin with cross planes at the wrap edges.
	# Cache fixed poses per source rig, never scan per transition frame.
	var levels=[-.047,0.0,.047]
	var cuts: Array=[[],[],[]]
	var foreground := PackedVector3Array()
	var inverse=pose.affine_inverse()
	var skeleton=source_rig if seated else view_rig
	for row in meshes:
		var copy: MeshInstance3D=row.copy
		var frame: Transform3D=row.source.get_ref().global_transform if seated else copy.global_transform
		var binds := []
		for i in copy.skin.get_bind_count():
			var bone:=copy.skin.get_bind_bone(i)
			if bone<0: bone=skeleton.find_bone(copy.skin.get_bind_name(i))
			binds.append(inverse*frame*skeleton.get_bone_global_pose(bone)*copy.skin.get_bind_pose(i) if bone>=0 else Transform3D.IDENTITY)
		for surface in copy.mesh.get_surface_count():
			var geo=copy.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array=geo[Mesh.ARRAY_VERTEX]
			var ids: PackedInt32Array=geo[Mesh.ARRAY_INDEX]
			var slots: PackedInt32Array=geo[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array=geo[Mesh.ARRAY_WEIGHTS]
			var stride:=int(slots.size()/vertices.size())
			var seen := {}
			for v in ids:
				if seen.has(v): continue
				var point:=Vector3.ZERO
				for i in stride:
					var j:=v*stride+i
					if weights[j]>0: point+=(binds[slots[j]]*vertices[v])*weights[j]
				seen[v]=point
			for t in range(0,ids.size(),3):
				var a0: Vector3=seen[ids[t]]; var b0: Vector3=seen[ids[t+1]]; var c0: Vector3=seen[ids[t+2]]
				if minf(a0.y,minf(b0.y,c0.y))<.054 and maxf(a0.y,maxf(b0.y,c0.y))>-.051:
					foreground.append_array(PackedVector3Array([a0,b0,c0]))
				for edge in 3:
					var a: Vector3=seen[ids[t+edge]]
					var b: Vector3=seen[ids[t+(edge+1)%3]]
					for i in levels.size():
						var y: float=levels[i]
						if (a.y<y)==(b.y<y): continue
						cuts[i].append(a.lerp(b,(y-a.y)/(b.y-a.y)))
	var profiles := []
	for cut in cuts:
		if cut.is_empty(): return {}
		var box:=AABB(cut[0],Vector3.ZERO)
		for point in cut: box=box.expand(point)
		profiles.append(box)
	return {"sections":profiles,"foreground":foreground}

func create_wound_patch(triangles: PackedVector3Array,center: Vector3) -> ArrayMesh:
	# Reuse the actual deformed skin triangles directly. The transparent
	# pigment sits fractionally above the source surface on both renderers,
	# not on the wraps, equipment or a standalone circular prop.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count:=0
	for i in range(0,triangles.size(),3):
		var a:=triangles[i]; var b:=triangles[i+1]; var c:=triangles[i+2]
		var normal: Vector3=(c-a).cross(b-a).normalized()
		if normal.z<.1: continue
		if minf(a.x,minf(b.x,c.x))>center.x+.037 or maxf(a.x,maxf(b.x,c.x))<center.x-.037: continue
		for hit in [a,b,c]:
			var p: Vector3=hit-center
			st.set_uv(Vector2(p.x/.072+.5,.5-p.y/.086))
			st.set_normal(normal)
			st.add_vertex(p+Vector3(0,0,.0007))
			count+=1
	return st.commit() if count>0 else null

func create_cloth(section: Array) -> ArrayMesh:
	# A continuous fabric cuff follows the measured tapered forearm. Thin
	# laps change its silhouette, instead of separate hovering torus rings.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array=[Vector2(-.047,.0005),Vector2(-.044,.002)]
	for y in [-.029,-.014,.001,.016,.031]:
		rows.append(Vector2(y-.001,.002)); rows.append(Vector2(y,.0034))
	rows.append(Vector2(.045,.002)); rows.append(Vector2(.047,.0005))
	for i in rows.size()-1:
		for j in 24:
			for offset in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,0),Vector2i(1,1),Vector2i(0,1)]:
				var row: Vector2=rows[i+offset.y]
				var a:=TAU*float(j+offset.x)/24.0
				var left: AABB=section[0 if row.x<0 else 1]
				var right: AABB=section[1 if row.x<0 else 2]
				var t:=(row.x-left.position.y)/(right.position.y-left.position.y)
				var center:=left.get_center().lerp(right.get_center(),t)
				var size:=left.size.lerp(right.size,t)
				# The source wrist is not perfectly round: leave only a thin
				# elliptical margin for the actual edges of the PSX skin.
				var radius:=size*.5+Vector3.ONE*(row.y+.002)
				st.set_uv(Vector2(float(j+offset.x)/24.0,(row.x+.047)/.094))
				st.add_vertex(Vector3(center.x+sin(a)*radius.x,row.x,center.z+cos(a)*radius.z))
	st.generate_normals()
	return st.commit()

func wound_texture() -> Texture2D:
	# Two broken arcs of pressure marks, bruising and short dragging grazes.
	# Leave a transparent margin on every side for the clamped projection.
	var pixels:=Image.create_empty(96,96,true,Image.FORMAT_RGBA8)
	const PRINTS=[Vector2(-.57,-.14),Vector2(-.37,-.38),Vector2(-.09,-.48),Vector2(.20,-.44),Vector2(.49,-.24),Vector2(-.51,.28),Vector2(-.23,.43),Vector2(.08,.46),Vector2(.37,.32),Vector2(.55,.11)]
	for y in 96:
		for x in 96:
			var at:=Vector2(x-47.5,y-47.5)/47.5
			var noise:=sin(at.x*37.+at.y*11.)*sin(at.y*34.-at.x*9.)
			var p:=Vector2(at.x+.12*at.y,at.y*1.17)
			var rim:=p.length()+noise*.032
			var bruise:=1.-smoothstep(.06,.41,absf(rim-.54))
			var pressure:=0.
			var graze:=0.
			for i in PRINTS.size():
				var delta: Vector2=at-PRINTS[i]
				delta.x+=delta.y*.32
				var cut:=Vector2(delta.x,delta.y*1.4).length()+noise*.023
				pressure=maxf(pressure,1.-smoothstep(.066,.164 if i%3 else .20,cut))
				if i in [0,3,6,8]:
					delta.y-=clampf(delta.y,0.,.13 if i!=6 else .29)
					graze=maxf(graze,1.-smoothstep(.014,.065,delta.length()+noise*.012))
			var mark:=maxf(graze*.80,pressure)
			var pigment:=Color("723342").lerp(Color("a23523"),bruise).lerp(Color("531613"),mark)
			pigment.a=maxf(.61*bruise,.97*mark)*(1.-smoothstep(.86,.99,maxf(absf(at.x),absf(at.y))))
			pixels.set_pixel(x,y,pigment)
	pixels.generate_mipmaps()
	return ImageTexture.create_from_image(pixels)

func mark_material() -> StandardMaterial3D:
	if not is_instance_valid(skin_mark):
		skin_mark=StandardMaterial3D.new(); skin_mark.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		skin_mark.albedo_texture=wound_texture(); skin_mark.texture_repeat=false; skin_mark.roughness=.94
		skin_mark.cull_mode=BaseMaterial3D.CULL_DISABLED
	return skin_mark

func local_dressing(pose: Transform3D,mode: String,progress: float,treated: bool):
	var wound:=forearm.get_node("Wound") as MeshInstance3D
	if not pad_profiles.has(mode):
		var profile=sample_skin(pose,mode=="lap")
		if profile.is_empty(): return
		var sections: Array=profile.sections
		var box: AABB=sections[1]
		var center:=Vector3(box.get_center().x,.002,box.end.z)
		var gauze=create_cloth(sections)
		# Vertex zero of the first quad in each row sits on the outer
		# generator (a=0). Save that seam once, not a readback per frame.
		var xyz=gauze.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var outside=PackedVector3Array()
		for i in range(0,xyz.size(),24*6): outside.append(xyz[i])
		outside.append(xyz[xyz.size()-24*6+5])
		pad_profiles[mode]={"cloth":gauze,"seam":outside,"bite":create_wound_patch(profile.foreground,center),"center":center}
	if not is_instance_valid(local_cloth):
		local_cloth=MeshInstance3D.new(); local_cloth.name="FittedCloth"; dressing.add_child(local_cloth)
		if not gauze_program:
			gauze_program=Shader.new()
			gauze_program.code="""shader_type spatial;
render_mode cull_disabled;
uniform float wound_coverage = 1.0;
uniform sampler2D weave : source_color, repeat_disable, filter_linear_mipmap;
void fragment() {
	if (UV.y > wound_coverage) { discard; }
	// Only the unprinted muslin side of the very same dressing pack.
	float lap = UV.y*6.0 - UV.x + 0.088*sin(UV.x*18.84956);
	float cotton = texture(weave,vec2(.027+.419*UV.x,.084+.825*UV.y)).r;
	if (OUTPUT_IS_SRGB) { cotton *= cotton; }
	float ridge = fract(lap);
	float edge = 1.0-smoothstep(.025,.147,ridge);
	float thread = smoothstep(.81,.89,ridge)*(1.0-smoothstep(.9,.99,ridge));
	float loose = exp2(-58.0*min(UV.y,1.0-UV.y));
	float stain = smoothstep(.63,.98,cos(6.283185*UV.x-.38))*(1.-smoothstep(.05,.35,abs(UV.y-.57)));
	vec3 dye = mix(vec3(.97,.96,.89),vec3(.64,.42,.27),stain*(.31+smoothstep(.4,.77,cotton)));
	ALBEDO = dye*(.26+cotton*.63)*(1.0-.38*edge+.17*thread-.16*loose);
	if (OUTPUT_IS_SRGB) { ALBEDO = sqrt(ALBEDO); }
	ROUGHNESS = .95;
	SPECULAR = .12;
}
"""
		var cloth:=ShaderMaterial.new()
		cloth.shader=gauze_program
		cloth.set_shader_parameter("weave",preload("res://assets/fieldwork/clinic_linen.png"))
		local_cloth.material_override=cloth
		first_person_layers(true)
	var fit=pad_profiles[mode]
	local_cloth.mesh=fit.cloth
	for i in 6: dressing.get_node("Wrap"+str(i)).hide()
	local_cloth.show()
	wound.mesh=fit.bite; wound.material_override=mark_material()
	wound.position=fit.center; wound.scale=Vector3.ONE
	if treated or progress>0:
		dressing.show(); dressing.global_transform=pose
		var coverage:=1.0 if treated else clampf(progress,.08,1)
		dressing.scale=Vector3(1,coverage,1)
		# Reveal the proximal wraps in order, without shrinking the fitted
		# contour into the skin. The unwrapped bite remains visible mid-hold.
		local_cloth.scale.y=1.0/coverage
		local_cloth.material_override.set_shader_parameter("wound_coverage",coverage)

func original_dressing():
	for i in 6: dressing.get_node("Wrap"+str(i)).show()
	if is_instance_valid(local_cloth): local_cloth.hide()
	# Match the outer face of the original peer sleeve instead of pinning a
	# round marker or the unused square packaging to the victim's wrist.
	if not peer_mark:
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 12:
			for offset in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
				var u: float=(i+offset.x)/12.
				var angle: float=(u-.5)*1.79
				var normal:=Vector3(sin(angle),0.,cos(angle))
				st.set_uv(Vector2(u,1.-offset.y))
				st.set_normal(normal)
				st.add_vertex(normal*.045+Vector3(0,(offset.y-.5)*.083,-.045))
		peer_mark=st.commit()
	var wound:=forearm.get_node("Wound") as MeshInstance3D
	wound.mesh=peer_mark; wound.material_override=mark_material()
	wound.position=Vector3(0,0,.045); wound.scale=Vector3.ONE

func visuals():
	if not is_instance_valid(grip): return
	grip.hide(); forearm.hide(); dressing.hide(); view_light.hide()
	if is_instance_valid(lap): lap.hide()
	if is_instance_valid(patient_arm): patient_arm.hide()
	if is_instance_valid(press_arm): press_arm.hide()
	var f=w.c.public.get("five_day",{}); var injury=f.get("injury",{})
	var s=f.get("world",{}).get("hatch_struggle",{})
	var night=f.get("event","")=="D5-06"
	var insertion=w.hatch_struggle.fraction("pin") if night and s.get("bar","")=="carried" else 0.
	var p=w.c.game.players.get(int(s.holder if insertion>0. else injury.get("actor",0)))
	var trapped=night and s.get("grabbed",false)
	if trapped:
		fingers.extension=Lip.reach(s)
		fingers.visible=fingers.extension>0.
	var bedside=f.get("event","")=="D5-07"
	var treated: bool=injury.get("treated",false)
	var progress=float(f.get("holds",{}).get("dress",{}).get("progress",0))/DRESS_SECONDS
	if progress!=last_progress:
		last_progress=progress; dress_stamp=Time.get_ticks_msec()/1000.0
	if trapped and preload("res://scripts/campaign/second_handle.gd").collected(w.c.public):
		if not is_instance_valid(guard):
			guard=load("res://scripts/campaign/porters_cuff.gd").shell(true)
			grip.add_child(guard)
			guard.position.y=.007
			guard.name="WinchCuff"
			if local_layers: first_person_layers(true)
		guard.show()
	elif is_instance_valid(guard): guard.hide()
	if not is_instance_valid(p) or (p.local and not trapped and not bedside):
		detach_contact(); release_bottle(); return
	var local_view: bool=p.local and (not bedside or (p.get_viewport().get_camera_3d()==p.camera and not p.dev_third_person))
	if not local_view:
		inspection=0.
		peer_view(p,s,insertion,trapped,treated,progress)
		return
	detach_contact()
	var pose: Transform3D
	var resting:=false
	var left_busy:=false
	var bottle: Node3D
	if not local_layers: first_person_layers(true)
	# Use the same sleeve, wrist and wound at the hatch and at the bedside.
	if not is_instance_valid(p.equipment): return
	if not is_instance_valid(patient_arm) or source_rig!=p.equipment.rig:
		if not build_patient_arm(p): return
	if meshes.is_empty(): return
	if bedside:
		if p.hidden or p.captured or p.downed or p.traversing: release_bottle(); return
		if w.medical_care.rest.holding():
			release_bottle()
			if treated:
				if not is_instance_valid(lap):
					lap=Lap.new(); lap.name="BedsideLap"; lap.visuals=weakref(self)
					surface_root.add_child(lap)
				lap.follow(p.equipment)
				if lap.visible:
					if pad_profiles.has("lap") and local_cloth.visible and local_cloth.mesh==pad_profiles.lap.cloth: dressing.show()
					view_light.light_energy=.16
					view_light.global_position=p.camera.to_global(Vector3(.025,-.12,-.19))
					view_light.show()
			return
		if w.c.panel.visible or p.inventory.bag_open or p.monitor: release_bottle(); return
		var phone=w.c.handbook.phone.camera_app
		if is_instance_valid(phone) and phone.live: release_bottle(); return
		var action=p.arm_motion.contact
		left_busy=action.left_on_fitting()
		# A visible right-hand prop owns that wrist even before treatment.
		# The care bottle below is supported by this arm itself.
		if p.arm_motion.overlay.visible:
			var item=p.held_item.current
			var model=p.held_light if item=="flashlight" else p.held_detector if item=="detector" else p.arm_motion.item_models.get(item)
			if is_instance_valid(model) and model.is_visible_in_tree(): release_bottle(); return
		resting=f.get("world",{}).get("medical_care",{}).get("rotation",{}).get("active",false)
		bottle=held_bottle(f,p) if treated else null
		if not bottle: release_bottle()
		var tuck:=0.
		if not bottle and not resting and (treated or progress<=0.):
			# Carry the arm low when walking. Keep it steady for dressing.
			tuck=(.22 if treated else .12)+.14*smoothstep(.1,2.,p.velocity.length())
			if p.game.head_bob: tuck+=.014*sin(w.c.public.total_time*2.2)
		if left_busy and not bottle:
			var withdraw=smoothstep(0.,.09,action.age)*(1.-smoothstep(.27,action.LIFE,action.age))
			tuck=lerpf(tuck,1.,withdraw)
		var focus=not treated and not left_busy and not resting and f.done.has("kit") and w.c.presentation_aim()=="five_patient"
		inspection=move_toward(inspection,1. if focus else 0.,w.root.get_process_delta_time()*3.8)
		var lift=smoothstep(0.,1.,inspection)
		pose=patient_arm_pose(p,progress,treated,resting,bottle,Vector3.ZERO,false,null,tuck,lift)
		var pressing=clampf(press_amount,0.,1.) if not treated else 0.
		view_light.light_energy=.17 if bottle else lerpf(.33,.42,pressing)*(1.-.34*lift)
		view_light.global_position=p.camera.to_global(Vector3(.04,-.18,-.29).lerp(Vector3(-.07,.095,-.16),maxf(pressing,lift)))
	else:
		var e=f.world.hatch_struggle.get("escape",{})
		var reach=Contact.strain(e,w.c.public.total_time)+Vector3(-.055,.034,0)
		var draw_back=1.-smoothstep(0.,.57,float(s.get("load_seconds",2.)))+Lip.retreat(e)
		reach+=Vector3(.19,-.29,.05)*draw_back
		pose=patient_arm_pose(p,0.,false,false,null,reach)
		view_light.light_energy=.31
		view_light.global_position=p.camera.to_global(Vector3(-.09,.09,-.29))
	view_light.show()
	forearm.show(); forearm.global_transform=pose
	for part in ["Sleeve","Forearm","Hand"]: forearm.get_node(part).hide()
	forearm.get_node("Wound").visible=not treated
	if trapped:
		local_dressing(pose,"grip",0.,false)
		# Fingers wrap around, rather than down the length of the forearm.
		grip.show()
		grip.global_transform=pose
		fingers.loosen(s.get("escape",{}))
		fingers.anchor(w.hatch_struggle.fittings.split)
		forearm.get_node("Wound").visible=float(s.get("load_seconds",2.))>=1.16
		return
	if bedside:
		var mode="water" if bottle else "rest" if resting else "treat" if progress>0 and not treated else "guard"
		# Never cache an in-between pose as the fitted contour at full lift.
		if inspection>=1.: mode="inspect"
		elif inspection>0. and pad_profiles.has("inspect"): mode="inspect"
		elif inspection>0.: mode="guard"
		local_dressing(pose,mode,progress,treated)
		if not left_busy and not treated and p.inventory.equipped=="none" and pad_profiles.has(mode):
			press_cloth(p,pose,progress,f.get("holds",{}).get("dress",{}),pad_profiles[mode].seam)
		else: press_amount=0.
		return

func restore():
	detach_contact()
	release_bottle()
	surface_root=null; grip=null; guard=null; fingers=null; forearm=null; dressing=null; view_light=null
	press_arm=null; press_amount=0.
	if is_instance_valid(lap): lap.hide(); lap.queue_free()
	lap=null; patient_arm=null; view_rig=null; view_solver=null; source_rig=null; meshes.clear(); bend_bones.clear(); thumb_joints.clear(); pad_profiles.clear(); local_cloth=null; inspection=0.; local_layers=false; skin_mark=null; peer_mark=null
	last_progress=-1.0; dress_stamp=-1000.0
