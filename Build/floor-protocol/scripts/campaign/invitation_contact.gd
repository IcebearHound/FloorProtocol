extends RefCounted
## Shared world targets and original capsules. Host latches story contact only
## after the rendered rig has reached the actual original player's forearm.
const Pose=preload("res://scripts/campaign/invitation_grip_pose.gd")
const Arm=preload("res://scripts/campaign/invitation_player_arm.gd")
var invitation_ref: WeakRef
var receiver_pose
var aunt_pose
var receiving_player: WeakRef
var arm_mesh
var aunt_surface
var last_error=""
var receiver_model_id=0
var aunt_model_id=0
var cached_lane=[]
var cached_player_at=Vector3.INF
# Render-only, identity-bound constraint. Never serialized or used as contact
# success: original rig reach and actual Skin triangles still decide the hold.
var grip_binding={}
# Holding consumes a complete receiver -> aunt rendered geometry verdict.
# -1 is unknown, 0 is actual negative, 1 is actual positive. Unknown never
# accrues effort; stale real Skin waits for fresh paired rendering or original
# physical/identity/phase/lifecycle failure. No new deadline.
var paired_geometry=-1
var paired_failure=false
var paired_receiver_serial=-1
var paired_aunt_serial=-1
var paired_observed_at=-1
var completed_aunt_modification=-1
var refresh_stage=0 # 0 idle, 1 receiver queued, 2 aunt queued
func presentation_state() -> Dictionary:
	var invite=owner()
	if not invite or not invite.c: return {}
	# Host mutation/validation continues using its original private model.
	if invite.c.game.authority: return invite.state()
	# Remote _boot/_update authority RPCs populate only the real public view.
	return invite.c.public.get("five_day",{}).get("world",{}).get("invitation",{})
func presentation_identity_matches(id: int,token: String) -> bool:
	var invite=owner()
	if not invite or not invite.c: return false
	var c=invite.c
	var p=c.game.players.get(id)
	if id<=0 or token.length()!=64 or not c.game.roster.has(id) or not is_instance_valid(p) or int(p.peer_id)!=id: return false
	if c.game.authority: return token==c.member_tokens.get(id,"!")
	if p.local: return token==str(c.game.reconnect_token).sha256_text()
	# Older views may lack the bag roster. When it is present, don't pose a
	# replacement resident as the previous occupant of this numeric slot.
	var members=c.public.get("physical_items",{}).get("members",{})
	return members.is_empty() or members.get(str(id),"")==token
func binding_valid() -> bool:
	if grip_binding.is_empty(): return false
	var invite=owner(); var p=receiving_player.get_ref() if receiving_player else null
	if not invite or not is_instance_valid(p) or p.downed or not is_instance_valid(p.avatar) or not is_instance_valid(p.avatar.model): return false
	var s=presentation_state(); var id=int(s.get("grabbed",0)) if int(s.get("grabbed",0))>0 else int(s.get("pending",0))
	var token=str(s.get("grab_token","")) if int(s.get("grabbed",0))>0 else str(s.get("pending_token",""))
	var aunt=invite.w.actors.get("aunt")
	if not is_instance_valid(aunt) or not is_instance_valid(aunt.avatar) or not is_instance_valid(aunt.avatar.model) or aunt.avatar.model.get_instance_id()!=int(grip_binding.aunt_model_id): return false
	return str(s.get("contact_phase","")) in ["approach","holding"] and id==int(grip_binding.id) and token==str(grip_binding.token) and presentation_identity_matches(id,token) and p.avatar.model.get_instance_id()==int(grip_binding.model_id)
func clear_binding():
	if not grip_binding.is_empty():
		var model=grip_binding.model.get_ref()
		if is_instance_valid(model): model.rotation.y=float(grip_binding.local_yaw)
	grip_binding={}
	paired_geometry=-1; paired_receiver_serial=-1; paired_aunt_serial=-1
	paired_observed_at=-1; completed_aunt_modification=-1; refresh_stage=0; paired_failure=false
func bind_grip(body,p) -> bool:
	# Only final rendered contact may establish the temporary orientation and
	# hand anchor. Reconnection/restore cannot inherit an unverified binding.
	if not contact_ready(body,p) or not receiver_pose.observed_poses.has(receiver_pose.chains.right.hand): return false
	var s=presentation_state(); var id=int(s.get("grabbed",0)) if int(s.get("grabbed",0))>0 else int(s.get("pending",0))
	var token=str(s.get("grab_token","")) if int(s.get("grabbed",0))>0 else str(s.get("pending_token",""))
	if id!=int(p.peer_id) or not presentation_identity_matches(id,token): return false
	var model=p.avatar.model
	var hand=receiver_pose.observed_world_pose(receiver_pose.chains.right.hand).origin
	grip_binding={"id":id,"token":token,"model_id":model.get_instance_id(),"aunt_model_id":body.avatar.model.get_instance_id(),"model":weakref(model),"local_yaw":model.rotation.y,"world_yaw":model.global_rotation.y,"hand_offset":hand-p.global_position,"body_offset":body.global_position-p.global_position,"forward":p.avatar.global_basis.z.normalized(),"right":p.avatar.global_basis.x.normalized()}
	cached_lane=[]; cached_player_at=Vector3.INF
	# Initial binding already required the actual original .04 rendered contact.
	paired_geometry=-1; paired_receiver_serial=-1; paired_aunt_serial=-1
	paired_observed_at=mini(receiver_pose.observed_at,aunt_pose.observed_at)
	completed_aunt_modification=-1; refresh_stage=0; paired_failure=false
	return true
func orient_bound_receiver():
	if not binding_valid(): clear_binding(); return
	# Counter only view yaw in the original visual model. No collision body,
	# input, camera, root position or bone scale is frozen or overwritten.
	var model=grip_binding.model.get_ref()
	model.global_rotation.y=float(grip_binding.world_yaw)
func bound_receiver_hand() -> Vector3:
	if not binding_valid(): clear_binding(); return Vector3.INF
	var p=receiving_player.get_ref()
	return p.global_position+Vector3(grip_binding.hand_offset)

func setup(invitation): invitation_ref=weakref(invitation)
func owner(): return invitation_ref.get_ref() if invitation_ref else null
func contact_normal(at: Vector3) -> Vector3:
	if not is_instance_valid(aunt_pose) or not aunt_pose.chains.has("right") or not aunt_pose.has_recent_pose(): return Vector3.ZERO
	return (aunt_pose.observed_world_pose(aunt_pose.chains.right.arm).origin-at).normalized()
func forearm_target(aunt_shoulder: Vector3=Vector3.INF) -> Dictionary:
	if not is_instance_valid(receiver_pose) or not is_instance_valid(arm_mesh): return {}
	var target=receiver_pose.contact_surface(aunt_shoulder)
	if target.is_empty(): return {}
	var surface=arm_mesh.surface_target(target.point)
	if surface.is_empty(): return {}
	target.point=surface.point; target.normal=surface.normal; target["original_skinned_surface"]=true
	return target
func update_visuals():
	var invite=owner()
	if not invite or not invite.c: return
	var f=invite.c.public.get("five_day",{})
	if f.get("event","")!="D1-02": clear(); return
	var s=f.get("world",{}).get("invitation",{})
	var phase=str(s.get("contact_phase","holding" if int(s.get("grabbed",0))>0 else "released"))
	var id=int(s.get("grabbed",0)) if int(s.get("grabbed",0))>0 else int(s.get("pending",0))
	var p=invite.c.game.players.get(id)
	var token=str(s.get("grab_token","")) if int(s.get("grabbed",0))>0 else str(s.get("pending_token",""))
	var active=phase in ["approach","holding"] and is_instance_valid(p) and presentation_identity_matches(id,token) and not p.downed
	var old=receiving_player.get_ref() if receiving_player else null
	if active and (not is_instance_valid(p.avatar) or not is_instance_valid(p.avatar.model)):
		last_error="Original player avatar/model unavailable"; return
	if active and (old!=p or not is_instance_valid(receiver_pose) or not is_instance_valid(receiver_pose.rig) or receiver_model_id!=p.avatar.model.get_instance_id()):
		clear(); receiving_player=weakref(p)
		receiver_model_id=p.avatar.model.get_instance_id()
		receiver_pose=Pose.new(); receiver_pose.configure(self,p.avatar,true)
		if not is_instance_valid(receiver_pose.rig) or not receiver_pose.chains.has("right"):
			last_error="Original player right arm chain unavailable"; return
		arm_mesh=Arm.new(); arm_mesh.process_priority=210 # Sync original copy after yaw constraint.
		if not arm_mesh.setup(p,receiver_pose.rig,"right"): last_error=arm_mesh.error
		# Connect after Pose and Skin capture so the receiver target is complete.
		receiver_pose.rig.skeleton_updated.connect(receiver_rendered)
	var aunt=invite.w.actors.get("aunt")
	if active and (not is_instance_valid(aunt) or not is_instance_valid(aunt.avatar) or not is_instance_valid(aunt.avatar.model)):
		last_error="Original aunt avatar/model unavailable"; return
	if active and is_instance_valid(aunt) and (not is_instance_valid(aunt_pose) or not is_instance_valid(aunt_pose.rig) or aunt_model_id!=aunt.avatar.model.get_instance_id()):
		if is_instance_valid(aunt_pose):
			if is_instance_valid(aunt_pose.rig) and aunt_pose.rig.skeleton_updated.is_connected(aunt_rendered): aunt_pose.rig.skeleton_updated.disconnect(aunt_rendered)
			aunt_pose.queue_free()
		if is_instance_valid(aunt_surface): aunt_surface.queue_free()
		aunt_pose=Pose.new(); aunt_pose.configure(self,aunt.avatar,false)
		aunt_model_id=aunt.avatar.model.get_instance_id()
		if not is_instance_valid(aunt_pose.rig) or not aunt_pose.chains.has("right"): last_error="Original aunt arm chain unavailable"
		else:
			aunt_surface=Arm.new()
			if not aunt_surface.setup(aunt,aunt_pose.rig,"right",true): last_error="Original aunt hand Skin unavailable"
			aunt_surface.hide() # Original full aunt model remains the rendered hand.
			aunt_pose.rig.skeleton_updated.connect(aunt_rendered)
	if not active: clear_binding()
	elif phase=="holding" and grip_binding.is_empty() and is_instance_valid(aunt):
		bind_grip(aunt,p) # Cosmetic relatch also requires this peer's actual rig.
	if is_instance_valid(receiver_pose): receiver_pose.active_pose=active
	if is_instance_valid(aunt_pose): aunt_pose.active_pose=active
	# Keep the bound original rigs rendering while their idle pose is unchanged.
	# The queued receiver-to-aunt pass coalesces; every verdict still needs real Skin.
	if active and phase=="holding": request_rendered_pair()
	if is_instance_valid(arm_mesh): arm_mesh.visible=is_instance_valid(p) and p.local and (active or (is_instance_valid(receiver_pose) and receiver_pose.pose_blend>0))
func holding_binding_active() -> bool:
	return binding_valid() and str(presentation_state().get("contact_phase",""))=="holding"
func request_rendered_pair():
	if refresh_stage!=0 or not holding_binding_active() or not is_instance_valid(receiver_pose) or not is_instance_valid(receiver_pose.rig): return
	refresh_stage=1
	# Public advance coalesces pending modifier work in Godot's deferred queue.
	# Zero delta does not advance animation, blend, effort or story clocks.
	receiver_pose.rig.advance(0.0)
func receiver_rendered():
	if not holding_binding_active():
		var s=presentation_state(); var p=receiving_player.get_ref() if receiving_player else null
		if str(s.get("contact_phase",""))=="approach" and is_instance_valid(p) and not p.downed and int(s.get("pending",0))==int(p.peer_id) and presentation_identity_matches(int(p.peer_id),str(s.get("pending_token",""))) and is_instance_valid(p.avatar) and is_instance_valid(p.avatar.model) and p.avatar.model.get_instance_id()==receiver_model_id and is_instance_valid(receiver_pose) and receiver_pose.active_pose and is_instance_valid(aunt_pose) and aunt_pose.active_pose and is_instance_valid(aunt_pose.rig):
			# Complete the original receiver Skin before solving the original aunt arm.
			# Zero delta changes no animation, contact effort or story clock.
			aunt_pose.rig.advance(0.0)
		return
	paired_geometry=-1
	if not is_instance_valid(aunt_pose) or not is_instance_valid(aunt_pose.rig): return
	refresh_stage=2
	# One-way dependency only. Normal automatic work remains enabled; advance
	# merges if pending, or queues a genuine modifier/Skin pass if already done.
	# Never manually emit skeleton_updated, capture working poses, or force 50.
	aunt_pose.rig.advance(0.0)
func aunt_rendered():
	if not holding_binding_active(): return
	paired_geometry=-1
	if not is_instance_valid(receiver_pose) or not is_instance_valid(aunt_pose): return
	# A pose-only update must not masquerade as a fresh modifier verdict.
	if aunt_pose.modification_serial<=completed_aunt_modification: return
	completed_aunt_modification=aunt_pose.modification_serial
	refresh_stage=0
	if aunt_pose.target_receiver_serial!=receiver_pose.rendered_serial: request_rendered_pair(); return
	if not receiver_pose.rendered_rig_transform.is_equal_approx(receiver_pose.rig.global_transform): request_rendered_pair(); return
	var p=receiving_player.get_ref() if receiving_player else null
	if not is_instance_valid(p): return
	# Expired rendered evidence is unknown, exactly as the holding verdict.
	# A real fresh negative still latches paired_failure and releases contact.
	if not receiver_pose.has_recent_pose() or not aunt_pose.has_recent_pose(): request_rendered_pair(); return
	var now=Time.get_ticks_msec()
	if is_instance_valid(arm_mesh) and (arm_mesh.observed_at<0 or now-arm_mesh.observed_at>120): request_rendered_pair(); return
	if is_instance_valid(aunt_surface) and (aunt_surface.observed_at<0 or now-aunt_surface.observed_at>120): request_rendered_pair(); return
	paired_receiver_serial=receiver_pose.rendered_serial
	paired_aunt_serial=aunt_pose.rendered_serial
	paired_geometry=1 if geometry_ready(p,.12) else 0
	if paired_geometry==0: paired_failure=true # An actual negative cannot become unknown.
	paired_observed_at=mini(receiver_pose.observed_at,aunt_pose.observed_at)
func holding_contact_verdict(body,p) -> int:
	if not holding_binding_active() or paired_failure or paired_geometry==0: return 0
	if not is_instance_valid(receiver_pose) or not is_instance_valid(aunt_pose): return 0
	if not is_instance_valid(receiver_pose.rig) or not is_instance_valid(aunt_pose.rig): return 0
	# Current bodies/support can fail independently of missing rendered Skin.
	if not physical_body_ready(body,p): return 0
	# Old rendered evidence is unknown; request an actual original modifier pass.
	# No geometry/contact is accepted, effort accrues only after a fresh real pair.
	if paired_observed_at<0 or Time.get_ticks_msec()-paired_observed_at>120 or not receiver_pose.has_recent_pose() or not aunt_pose.has_recent_pose():
		request_rendered_pair(); return -1
	if not physical_ready(body,p): return 0
	# Remote campaign RPC acceptance can move the root discontinuously between
	# render passes. The previous pair cannot certify that newly accepted pose.
	# Local swept movement consumes real recent pairs as the original guard did;
	# requiring its current root to equal last render would starve every tick.
	if not p.local and not receiver_pose.rendered_rig_transform.is_equal_approx(receiver_pose.rig.global_transform):
		paired_geometry=-1
	if paired_geometry<0 or paired_receiver_serial!=receiver_pose.rendered_serial or paired_aunt_serial!=aunt_pose.rendered_serial:
		request_rendered_pair(); return -1
	if paired_geometry==0: return 0
	# Only a real matched positive geometry verdict can reach effort accrual.
	return 1
func approach_contact_verdict(body,p) -> int:
	if not physical_body_ready(body,p): return 0
	# Finish the legal approach stance before latching a moving forearm.
	# Early contact from the doorway flank can put the actor in the retreat path.
	if not cached_lane.is_empty():
		if not body.near(cached_lane[-1],.08): return 0
	else:
		# The player can finish their ordinary crossing while the arm blends.
		# Re-planning may then lose its waypoint at the table even though the
		# actual supported bodies and rendered hand are already in contact.
		# Accept only a stationary room-side flank, clear of the outward path;
		# every original Skin, support, separation and ray test still applies.
		var invite=owner()
		if not invite or body.moving or invite.local_at(body).x>invite.local_at(p).x+.10: return 0
	if not is_instance_valid(receiver_pose) or not is_instance_valid(aunt_pose) or not last_error.is_empty(): return 0
	if not is_instance_valid(receiver_pose.rig) or not is_instance_valid(aunt_pose.rig) or not is_instance_valid(arm_mesh) or not is_instance_valid(aunt_surface): return 0
	if receiver_pose.pose_blend<.98 or aunt_pose.pose_blend<.98: return 0
	# Expired rendered Skin is unknown: no contact time earned or fabricated.
	# Current physical or fresh rendered rejection still resets the approach.
	if not receiver_pose.has_recent_pose() or not aunt_pose.has_recent_pose(): return -1
	var now=Time.get_ticks_msec()
	if arm_mesh.observed_at<0 or now-arm_mesh.observed_at>120 or aunt_surface.observed_at<0 or now-aunt_surface.observed_at>120: return -1
	if aunt_pose.target_receiver_serial!=receiver_pose.rendered_serial: return -1
	if not receiver_pose.rendered_rig_transform.is_equal_approx(receiver_pose.rig.global_transform) or not aunt_pose.rendered_rig_transform.is_equal_approx(aunt_pose.rig.global_transform): return -1
	return 1 if contact_ready(body,p) else 0
func contact_ready(body,p,max_error: float=.04) -> bool:
	return geometry_ready(p,max_error) and physical_ready(body,p)
func geometry_ready(p,max_error: float) -> bool:
	if not is_instance_valid(receiver_pose) or not is_instance_valid(aunt_pose) or not last_error.is_empty(): return false
	if receiver_pose.pose_blend<.98 or aunt_pose.pose_blend<.98 or not receiver_pose.has_recent_pose() or not aunt_pose.has_recent_pose(): return false
	if p.local and (not is_instance_valid(arm_mesh) or arm_mesh.copies.is_empty()): return false
	var target=forearm_target()
	if target.is_empty() or not aunt_pose.chains.has("right"): return false
	if not is_instance_valid(aunt_surface): return false
	var palm=aunt_surface.surface_target(target.point)
	if palm.is_empty() or palm.point.distance_to(target.point)>max_error: return false
	var chain=aunt_pose.chains.right
	var shoulder=aunt_pose.observed_world_pose(chain.arm).origin
	var elbow=aunt_pose.observed_world_pose(chain.forearm).origin
	var hand=aunt_pose.observed_world_pose(chain.hand).origin
	var reach=shoulder.distance_to(elbow)+elbow.distance_to(hand)
	if shoulder.distance_to(target.point)>reach-.005 or hand.distance_to(target.point)>.12: return false
	return true
func capsule_bottom(body: CharacterBody3D) -> float:
	if not is_instance_valid(body): return INF
	var bottom=INF
	for shape_owner in body.get_shape_owners():
		if body.is_shape_owner_disabled(shape_owner): continue
		var at=body.global_transform*body.shape_owner_get_transform(shape_owner)
		if not at.origin.is_finite() or not at.basis.is_finite(): return INF
		for index in body.shape_owner_get_shape_count(shape_owner):
			var shape=body.shape_owner_get_shape(shape_owner,index)
			if not shape is CapsuleShape3D: continue
			var radius=float(shape.radius)
			var projected_radius=radius*Vector3(at.basis.x.y,at.basis.y.y,at.basis.z.y).length()
			var projected_axis=maxf(0.0,float(shape.height)*.5-radius)*absf(at.basis.y.y)
			bottom=minf(bottom,at.origin.y-projected_radius-projected_axis)
	return bottom
func physical_ready(body,p) -> bool:
	var target=forearm_target()
	if target.is_empty() or not is_instance_valid(aunt_pose) or not aunt_pose.chains.has("right"): return false
	var shoulder=aunt_pose.observed_world_pose(aunt_pose.chains.right.arm).origin
	var diff=body.global_position-p.global_position
	var body_bottom=capsule_bottom(body); var player_bottom=capsule_bottom(p)
	if not is_finite(body_bottom) or not is_finite(player_bottom) or absf(body_bottom-player_bottom)>.2 or Vector2(diff.x,diff.z).length()<.54 or Vector2(diff.x,diff.z).length()>.85: return false
	var query=PhysicsRayQueryParameters3D.create(shoulder,target.point,9)
	if not p.get_world_3d().direct_space_state.intersect_ray(query).is_empty(): return false
	return body.step_guard.supported(body,body.global_position) and p.motion_guard.supported(p,p.global_position)
func physical_body_ready(body,p) -> bool:
	if not is_instance_valid(body) or not is_instance_valid(p): return false
	var diff=body.global_position-p.global_position
	var body_bottom=capsule_bottom(body); var player_bottom=capsule_bottom(p)
	if not is_finite(body_bottom) or not is_finite(player_bottom) or absf(body_bottom-player_bottom)>.2 or Vector2(diff.x,diff.z).length()<.54 or Vector2(diff.x,diff.z).length()>.85: return false
	return body.step_guard.supported(body,body.global_position) and p.motion_guard.supported(p,p.global_position)

func clear_segment(body,start: Vector3,end: Vector3,p=null) -> bool:
	var pose=body.global_transform; pose.origin=start
	if body.test_move(pose,end-start): return false
	var count=maxi(1,ceili(start.distance_to(end)/.10))
	var previous_gap=0.0
	if is_instance_valid(p):
		var initial=start-p.global_position; previous_gap=Vector2(initial.x,initial.z).length()
		var final=end-p.global_position
		if Vector2(final.x,final.z).length()<.54: return false
	for sample in range(count+1):
		var at=start.lerp(end,float(sample)/count)
		if not body.step_guard.supported(body,at): return false
		if is_instance_valid(p):
			var gap=at-p.global_position
			var distance=Vector2(gap.x,gap.z).length()
			# Original actors omit layer 2 from masks. A preexisting overlap may
			# only be exited monotonically, with all static sweeps still intact.
			if distance<.54 and distance+0.0001<previous_gap: return false
			if previous_gap>=.54 and distance<.54: return false
			previous_gap=distance
	return true
func approach_lane(body,p) -> Array:
	var invite=owner()
	if not invite or not is_instance_valid(p) or not is_instance_valid(p.avatar): return []
	if holding_binding_active():
		# Follow from the flank where the original hand actually latched.
		# Re-selecting an approach flank can route through the receiving player.
		var stance=p.global_position+Vector3(grip_binding.body_offset); stance.y=body.global_position.y
		var local=invite.unit.to_local(stance)
		cached_lane=[]
		if local.x< -9.9 or local.z< -3.9 or local.z>3.3: return []
		if not clear_segment(body,body.global_position,stance,p): return []
		cached_lane=[stance]; cached_player_at=p.global_position
		return cached_lane.duplicate()
	if not holding_binding_active() and not cached_lane.is_empty() and cached_player_at.distance_to(p.global_position)<.12:
		# Arrival is still the contact stance. Consuming its final waypoint
		# leaves approach_contact_verdict with no endpoint and can prevent a
		# real, fully rendered grip from ever earning its original .10 seconds.
		# Keep only an actually reached, physically valid original endpoint;
		# the unchanged Skin, ray, support and identity checks still latch it.
		if body.near(cached_lane[-1],.08) and physical_body_ready(body,p):
			cached_lane=[cached_lane[-1]]
			return cached_lane.duplicate()
		while not cached_lane.is_empty() and body.near(cached_lane[0],.08): cached_lane.pop_front()
		var at=body.global_position; var valid=true
		for end in cached_lane:
			if not clear_segment(body,at,end,p): valid=false; break
			at=end
		if valid and not cached_lane.is_empty(): return cached_lane.duplicate()
	cached_lane=[]
	var forward=p.avatar.global_basis.z.normalized(); forward.y=0; forward=forward.normalized()
	var right=p.avatar.global_basis.x.normalized(); right.y=0; right=right.normalized()
	if binding_valid():
		forward=Vector3(grip_binding.forward); forward.y=0; forward=forward.normalized()
		right=Vector3(grip_binding.right); right.y=0; right=right.normalized()
	# Measured aunt upper+forearm=.4378m; positions still require original
	# capsule sweeps and the live rig reach check, never a stretched arm.
	for side in [-1.0,1.0]:
		var stance=p.global_position+forward*.40+right*(side*.46); stance.y=body.global_position.y
		var local=invite.unit.to_local(stance)
		if (local.x> -2.35 and not holding_binding_active()) or local.x< -9.9 or local.z< -3.9 or local.z>3.3: continue
		if clear_segment(body,body.global_position,stance,p):
			cached_lane=[stance]; cached_player_at=p.global_position; return cached_lane.duplicate()
		# Keep longitudinal position while passing the table corner laterally,
		# then advance to the same measured stance. Both original sweeps and
		# support/separation samples certify every physically reached segment.
		var side_stop=body.global_position+right*((stance-body.global_position).dot(right))
		if clear_segment(body,body.global_position,side_stop,p) and clear_segment(body,side_stop,stance,p):
			var short_path=[side_stop,stance]
			while not short_path.is_empty() and body.near(short_path[0],.08): short_path.pop_front()
			cached_lane=short_path; cached_player_at=p.global_position; return cached_lane.duplicate()
		# Walk around the receiving capsule when a chord would cross it.
		# Every radial/arc segment uses the same collision/support checks.
		var around=body.global_position-p.global_position; around.y=0
		var final_radial=stance-p.global_position; final_radial.y=0
		if around.length_squared()>.0001 and final_radial.length_squared()>.0001:
			var radial_stop=p.global_position+around.normalized()*.64; radial_stop.y=body.global_position.y
			var angle=around.signed_angle_to(final_radial,Vector3.UP)
			var arc_steps=maxi(1,ceili(absf(angle)/deg_to_rad(15.0)))
			var arc=[radial_stop]; var arc_at=body.global_position; var arc_safe=true
			for step in range(1,arc_steps+1):
				var next=p.global_position+around.normalized().rotated(Vector3.UP,angle*float(step)/arc_steps)*.64
				next.y=body.global_position.y; arc.append(next)
			arc.append(stance)
			for next in arc:
				if not clear_segment(body,arc_at,next,p): arc_safe=false; break
				arc_at=next
			if arc_safe:
				while not arc.is_empty() and body.near(arc[0],.08): arc.pop_front()
				if not arc.is_empty():
					cached_lane=arc; cached_player_at=p.global_position; return cached_lane.duplicate()
		# A player can cross into the approach capsule between replicated updates.
		# First leave that existing overlap, then reach the same measured stance.
		var radial=body.global_position-p.global_position; radial.y=0
		if radial.length_squared()>.0001 and radial.length()<.54:
			var retreat=p.global_position+radial.normalized()*.64; retreat.y=body.global_position.y
			if clear_segment(body,body.global_position,retreat,p) and clear_segment(body,retreat,stance,p):
				cached_lane=[retreat,stance]; cached_player_at=p.global_position; return cached_lane.duplicate()
		var door=invite.entry-invite.unit.global_basis.x*.40; door.y=body.global_position.y
		var side_lane=door+invite.unit.global_basis.z*(side*.75)
		var path=[door,side_lane,stance]; var at=body.global_position; var safe=true
		for end in path:
			if not clear_segment(body,at,end,p): safe=false; break
			at=end
		if safe:
			while not path.is_empty() and body.near(path[0],.08): path.pop_front()
			cached_lane=path; cached_player_at=p.global_position; return cached_lane.duplicate()
	return []
func clear():
	# RefCounted helper survives pose recreation; detach callbacks from live rigs.
	if is_instance_valid(receiver_pose) and is_instance_valid(receiver_pose.rig) and receiver_pose.rig.skeleton_updated.is_connected(receiver_rendered): receiver_pose.rig.skeleton_updated.disconnect(receiver_rendered)
	if is_instance_valid(aunt_pose) and is_instance_valid(aunt_pose.rig) and aunt_pose.rig.skeleton_updated.is_connected(aunt_rendered): aunt_pose.rig.skeleton_updated.disconnect(aunt_rendered)
	clear_binding()
	for node in [receiver_pose,aunt_pose,arm_mesh,aunt_surface]:
		if is_instance_valid(node):
			if node is Pose: node.active_pose=false; node.influence=0.0
			node.queue_free()
	receiver_pose=null; aunt_pose=null; arm_mesh=null; aunt_surface=null; receiving_player=null; last_error=""
	receiver_model_id=0; aunt_model_id=0; cached_lane=[]; cached_player_at=Vector3.INF
