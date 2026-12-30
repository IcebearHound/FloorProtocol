extends Node3D

const Motion=preload("res://scripts/actor_motion.gd")
const WatchGlass=preload("res://scripts/watch_glass.gd")
const ConversationPose=preload("res://scripts/dialogue/conversation_pose.gd")
var weapon: Node3D
var moving=false
var uncanny=false
var head: Node3D
var skeleton: Skeleton3D
var model: Node3D
var appearance=""
var animation: AnimationPlayer
@export var locomotion="idle"
var action=""
var action_until=0.0
var clock=0.0
var animated_bones=0
var native_player: AnimationPlayer
var dialogue_camera: Camera3D
var dialogue_yaw=0.0
var dialogue_active=false
var conversation_pose: ConversationPose
var animation_sleeping=false
var animation_skipped=0.
var drives_view=false
var animation_resume_active=true
var animation_resume_mode=Node.PROCESS_MODE_INHERIT
var motion_visibility: VisibleOnScreenNotifier3D
var detailed_face: MeshInstance3D
var blink_at=0.
var blink_amount=0.
var second_blink=false
var glance_at=0.
var glance_start=-1.
var glance_from=Vector2.ZERO
var glance_goal=Vector2.ZERO
var previous_mark=Vector3.INF
var step_rate=1.
var step_seconds=0.
var gait_suffix=""
var last_support=-1.
var stopped_at=-1.
var outgoing_period=1.
var air_start=-1.
var landing_until=0.
# Measured stride of an actor-specific capture. Ordinary locomotion uses Motion.GAITS.
var run_metres=0.
var run_phase=0.
var run_cursor=0.

func _ready():
	add_to_group("dialogue_actors")
	process_priority=100 # Apply view-facing pose after scene/network presentation updates.
	# Packed NPCs already contain their model and baked clips. Restore transient
	# references without rebuilding meshes or animation libraries on scene entry.
	if animation: return
	var baked=get_node_or_null("Motion") as AnimationPlayer
	if not baked: return # Runtime actors call build() after add_child().
	for child in get_children():
		if child is Node3D and child.has_meta("asset_key"):
			model=child; appearance=str(child.get_meta("asset_key")); break
	if not model: return
	find_nodes(model)
	animation=baked
	var rigs=[]; Motion.find_rigs(model,rigs)
	for rig in rigs:
		for bone in rig.get_bone_count():
			if Motion.tag(rig.get_bone_name(bone))!="": animated_bones+=1
	if native_player:
		native_player.stop(); native_player.active=false
	# Older packed seated actors can contain an already-lowered model root.
	# Rebuilding from that pose subtracts the seated drop for a second time.
	var legacy_seated=locomotion=="seated" and not model.has_meta("equipment_rest_transform")
	var refit=not is_equal_approx(Motion.arm_clearance(appearance),baked.get_meta("relaxed_arms",0.))
	if int(baked.get_meta("motion_revision",0))<Motion.REVISION or legacy_seated or refit:
		baked.stop(); remove_child(baked); baked.queue_free()
		for rig in rigs: rig.reset_bone_poses()
		if model.has_meta("equipment_rest_transform"):
			model.transform=model.get_meta("equipment_rest_transform")
		else:
			# Keep the fitted scale and horizontal placement. Only recover the
			# original standing floor baseline before generating action offsets.
			var bounds=preload("res://scripts/cast.gd").posed_bounds(model,self)
			if bounds.size.length_squared()>.0001: model.position.y-=bounds.position.y
			model.set_meta("equipment_rest_transform",model.transform)
		var refreshed=Motion.build(self)
		animation=refreshed.player; animated_bones=refreshed.bones
	install_detail()
	if animation.has_animation("motion/"+locomotion):
		animation.play("motion/"+locomotion); animation.seek(0,true)

func mount_model(threat: bool,role: int,skin: String):
	animation_sleeping=false
	animation_skipped=0.
	var trace=preload("res://scripts/campaign/loading_trace.gd").new("avatar "+skin)
	uncanny=threat
	head=Node3D.new()
	add_child(head)
	appearance=skin if skin!="" else "characters/"+["receptionist","security","technician","employee"][role%4]
	model=load("res://scripts/asset_library.gd").new().instantiate(appearance)
	model.set_meta("asset_key",appearance)
	add_child(model)
	trace.mark("model")
	if appearance.begins_with("cast/"): load("res://scripts/cast.gd").fit(model,appearance,2.05 if threat and not load("res://scripts/cast.gd").allowed(appearance) else 1.82)
	trace.mark("fit")
	find_nodes(model)
	if native_player:
		native_player.stop()
		native_player.active=false
	model.set_meta("equipment_rest_transform",model.transform)
	return trace

# A cinematic double gets just its fitted take from the shot. Creating
# and grounding a second, never-played idle clip for every extra would
# add work during the phone call and unused tracks on every mixer.
func build_double(skin: String):
	mount_model(false,3,skin)
	remove_from_group("dialogue_actors")
	set_process(false)
	animation=AnimationPlayer.new()
	animation.name="Motion"
	animation.root_node=NodePath("..")
	animation.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	add_child(animation)
	animation.add_animation_library("motion",AnimationLibrary.new())
	install_detail()

func build(threat: bool=false,role: int=0,skin: String="",idle_only: bool=false):
	var trace=mount_model(threat,role,skin)
	# 100STYLE is retargeted in-place; actions retain the server hit windows.
	var result=Motion.build(self,idle_only)
	trace.mark("motion")
	animation=result.player
	animated_bones=result.bones
	if not skeleton:
		var rigs=[]; Motion.find_rigs(model,rigs)
		if not rigs.is_empty(): skeleton=rigs[0]
	animation.play("motion/idle")
	animation.seek(0,true)
	install_detail()
	if threat:
		if appearance==WatchGlass.KEY: WatchGlass.fit(self)
		weapon=load("res://scripts/actor_weapon.gd").new(); add_child(weapon); weapon.build(self)

static func detail_path(skin: String) -> String:
	return "res://assets/cast_detail/"+skin.get_file().trim_prefix("Character_")+".res"

func install_detail(include_headless: bool=false):
	# Keep the original fit, bone binds, clips and gameplay anchors. Both
	# prepacked residents and dynamically built visitors use this same mesh.
	release_conversation_pose()
	detailed_face=null
	if not appearance.begins_with("cast/psx/Character_"): return
	if not include_headless and DisplayServer.get_name()=="headless": return
	var path=detail_path(appearance)
	var detailed=ResourceLoader.exists(path)
	for body in model.find_children("*","MeshInstance3D",true,false):
		if not body.skin or not body.mesh: continue
		if detailed:
			var original=body.get_active_material(0)
			body.mesh=load(path)
			if body.mesh.surface_get_material(0) is ShaderMaterial:
				body.set_surface_override_material(0,null)
				detailed_face=body
				blink_amount=0.; second_blink=false
				blink_at=clock+1.7+float(get_instance_id()%263)*.011
				glance_at=blink_at-.92
				glance_start=-1.; glance_goal=Vector2.ZERO
				return
			body.set_surface_override_material(0,original)
		preload("res://scripts/campaign/surface_finish.gd").clothing(body)
		break

func animate_eyes():
	# Drive only this mesh instance, without advancing gameplay randomness or
	# writing shader parameters on every frame between blinks.
	if detailed_face.has_meta(&"fixed_stare"): return
	var closed=locomotion in ["sleep","death"] or action in ["sleep","death"]
	if not closed and clock>=glance_at:
		# Saccades last a few frames, with a still fixation in between.
		var phase=clock+float(get_instance_id()%97)
		glance_from=glance_goal
		glance_goal=Vector2(sin(phase*3.8)*.83,cos(phase*2.6)*.35)
		if dialogue_active: glance_goal*=.34
		glance_start=clock
		glance_at=clock+1.19+sin(phase)*.53
	if not closed and glance_start>=0.:
		var ratio=smoothstep(.0,.078,clock-glance_start)
		detailed_face.set_instance_shader_parameter(&"glance",glance_from.lerp(glance_goal,ratio))
		if ratio>=1.: glance_start=-1.
	if not closed and clock<blink_at and blink_amount==0.: return
	var t=clock-blink_at
	var reopen=.178 if second_blink else .221
	var amount=1. if closed else smoothstep(.0,.071,t)*(1.-smoothstep(.092,reopen,t))
	if not closed and t>=reopen:
		var phase=clock*2.1+float(get_instance_id()%83)
		second_blink=not second_blink and t<.32 and cos(phase)>.91
		blink_at=clock+(.115 if second_blink else 3.72+sin(phase)*1.14)
	if amount!=blink_amount:
		blink_amount=amount
		detailed_face.set_instance_shader_parameter("blink",amount)

func find_nodes(n: Node):
	if n is MeshInstance3D: preload("res://scripts/asset_library.gd").bind_parent_skin(n)
	if n is Skeleton3D: skeleton=n
	if n is AnimationPlayer: native_player=n
	for c in n.get_children(): find_nodes(c)

func change_appearance(key: String,threat: bool=false):
	if key==appearance: return
	release_conversation_pose()
	for c in get_children():
		# Gameplay anchors belong to the actor, not to the replaceable costume.
		if c is CollisionObject3D or c.has_meta("preserve_on_appearance"): continue
		remove_child(c)
		c.queue_free()
	animation=null; skeleton=null; native_player=null; weapon=null
	action=""; action_until=0
	run_metres=0.; run_phase=0.; run_cursor=0.
	reset_stride()
	last_support=-1.
	air_start=-1.; landing_until=0.
	build(threat,3,key)

func play_action(value: String,duration: float=-1.0):
	if not Motion.DURATIONS.has(value): return
	if animation and not animation.has_animation("motion/"+value): return
	if action==value and clock<action_until: return
	last_support=-1.
	air_start=-1.; landing_until=0.
	action=value
	action_until=clock+(Motion.DURATIONS[value] if duration<0 else duration)
	if animation:
		animation_skipped=0.
		animation.play("motion/"+value,.035 if value in ["windup","attack"] else .07)
		animation.speed_scale=Motion.DURATIONS[value]/maxf(.05,action_until-clock)

func begin_dialogue(view: Camera3D):
	if not dialogue_active:
		dialogue_yaw=rotation.y
		# Break the previous fixation on the first syllable only. Captions
		# may call begin_dialogue again on every frame of the same line.
		glance_at=clock
	dialogue_active=true
	dialogue_camera=view
	face_dialogue()

func end_dialogue():
	release_conversation_pose()
	if dialogue_active: rotation.y=dialogue_yaw
	dialogue_camera=null; dialogue_active=false

func release_conversation_pose():
	if is_instance_valid(conversation_pose): conversation_pose.close()
	conversation_pose=null

func face_dialogue():
	if not is_instance_valid(dialogue_camera):
		if dialogue_active: end_dialogue()
		return
	var toward=dialogue_camera.global_position-global_position; toward.y=0
	if toward.length_squared()>.0001:
		# Staff rigs use +Z as their authored forward axis; yaw only keeps feet level.
		global_rotation.y=atan2(toward.x,toward.z)
	if animation_sleeping or toward.length_squared()>=36.:
		release_conversation_pose()
	elif not is_instance_valid(conversation_pose) and not uncanny and not drives_view and is_instance_valid(skeleton):
		if is_instance_valid(detailed_face) and detailed_face.mesh.has_meta(&"lip_socket") and not detailed_face.has_meta(&"fixed_stare"):
			conversation_pose=ConversationPose.new()
			conversation_pose.bind(self)

func animation_visible() -> bool:
	if not is_visible_in_tree(): return false
	if not is_instance_valid(model): return true
	if not is_instance_valid(motion_visibility) or motion_visibility.get_parent()!=self:
		motion_visibility=get_node_or_null("__AnimationVisibility") as VisibleOnScreenNotifier3D
		if not is_instance_valid(motion_visibility):
			motion_visibility=VisibleOnScreenNotifier3D.new(); motion_visibility.name="__AnimationVisibility"
			# Imported bind bounds can be sideways. Also include the fitted body
			# and generous action reach, so a visible head/hand never sleeps.
			var library=preload("res://scripts/asset_library.gd").new()
			var bounds=library.bounds(model).merge(AABB(Vector3(-1,-.7,-1),Vector3(2,3.6,2)))
			if is_instance_valid(weapon):
				for child in weapon.get_children():
					if child is Node3D and not child is CPUParticles3D: bounds=bounds.merge(library.bounds(child,weapon.transform))
			motion_visibility.aabb=bounds.grow(.75)
			# Any active viewport may observe this rig, including CCTV and phone
			# cameras with different layer masks in the same World3D.
			motion_visibility.layers=(1<<20)-1
			add_child(motion_visibility)
		motion_visibility.set_meta("grace_frame",Engine.get_process_frames())
		return true
	# The renderer needs a frame to assess a newly registered notifier.
	if Engine.get_process_frames()-int(motion_visibility.get_meta("grace_frame",0))<2: return true
	return motion_visibility.is_on_screen()

# Captured residents move in physics ticks on the host and interpolated
# samples on peers. Integrate metres, not a clamped per-render-frame speed:
# a frame with no physics tick must not advance the planted shoe.
func captured_run(rendered: bool):
	var at=global_position
	if animation.current_animation!="motion/run" or not animation.is_playing():
		animation_skipped=0.
		animation.play("motion/run",0.)
		animation.speed_scale=0.
		run_cursor=run_phase
	elif previous_mark.is_finite():
		var distance=Vector2(at.x-previous_mark.x,at.z-previous_mark.z).length()
		if distance<1.5: run_cursor=fposmod(run_cursor+distance/run_metres,1.)
	previous_mark=at
	if rendered: animation.seek(run_cursor*animation.current_animation_length,true)

func reset_stride():
	previous_mark=Vector3.INF
	step_seconds=0.; step_rate=1.; gait_suffix=""

# Measure the presented body, including remote interpolation. Keep time
# across render frames without a physics tick instead of halving the pace.
func stride_clip(next: String,delta: float) -> String:
	var at=global_position
	if not previous_mark.is_finite():
		previous_mark=at
		return next
	step_seconds+=delta
	var directional=next in Motion.Style.FORWARD and run_metres<=0.
	var motion=at-previous_mark
	motion.y=0.
	var speed=0.
	if step_seconds>.0001 and (motion.length_squared()>.0000001 or step_seconds>.1):
		speed=motion.length()/step_seconds
		var dt=step_seconds
		step_seconds=0.; previous_mark=at
		if speed<10.:
			# +X is the actor's left. Hysteresis keeps a diagonal from
			# cycling between clips as the mouse or a network sample turns.
			if speed>.1 and directional:
				var path=global_basis.orthonormalized().inverse()*motion
				var lateral=absf(path.x)>absf(path.z)*(.86 if gait_suffix in ["_left","_right"] else 1.14)
				gait_suffix=("_left" if path.x>0. else "_right") if lateral else "_back" if path.z<0. else ""
			var key=next+gait_suffix if directional else next
			var clip=animation.get_animation("motion/"+key)
			var rate=Motion.cadence(key,speed,float(clip.get_meta("leg_scale",1.))*global_basis.y.length())
			step_rate=lerpf(step_rate,rate,1.-exp(-dt*12.))
	return next+gait_suffix if directional else next

# The first-person camera, equipment and shoulder rider follow this clock
# even when the renderer has put the full-body skeleton to sleep.
func clip_phase() -> float:
	if not animation or animation.current_animation_length<=0.: return 0.
	return (animation.current_animation_position+animation_skipped)/animation.current_animation_length

func stride_lift() -> float:
	if not animation or not animation.is_playing(): return 0.
	var key=String(animation.current_animation).trim_prefix("motion/")
	if key not in Motion.GAITS: return 0.
	var data=Motion.Style.take(key)
	var height=Motion.Style.sample(data.root,fposmod(clip_phase(),1.)).y
	return clampf((height-data.mean_y)*30.,-1.,1.)

func view_sway() -> Vector3:
	if not animation or not animation.is_playing() or animation.current_animation_length<=0.: return Vector3.ZERO
	var key=String(animation.current_animation).trim_prefix("motion/")
	if key not in Motion.GAITS and key not in ["idle","carry_idle","crouch_idle","jump","land"]: return Vector3.ZERO
	var phase=clip_phase()
	if key in Motion.LOOPS: phase=fposmod(phase,1.)
	var data=Motion.Style.take(key)
	var root=Motion.Style.sample(data.root,phase)
	var shoulder=Motion.Style.sample(data.right_arm,phase)
	var chest=Motion.Style.sample(data.spine,phase)
	return Vector3(-root.x*.094,clampf(root.y*.055-chest.x*.021,-.009,.005),shoulder.x*.012)

func _process(delta):
	if clock==0. and animation and animation.current_animation=="motion/idle" and animation.is_playing() and animation.has_animation("motion/walk"):
		# Stagger a row of residents without consuming the gameplay RNG.
		# Manually sampled, idle-only camera doubles keep their exact phase.
		animation.seek(float(get_instance_id()%997)/997.*animation.current_animation_length)
	clock+=delta
	var rendered=true
	if animation:
		if animation_sleeping and animation.is_playing(): animation_skipped+=delta*animation.speed_scale
		rendered=animation_visible()
		if not rendered:
			if not animation_sleeping:
				release_conversation_pose()
				animation_sleeping=true; animation_skipped=0.; animation_resume_active=animation.active
				# In 4.5, inactive mixers discard every bone-track cache. Pausing
				# only automatic processing keeps CCTV's short wakes inexpensive.
				animation_resume_mode=animation.process_mode
				animation.process_mode=Node.PROCESS_MODE_DISABLED
		elif animation_sleeping:
			animation_sleeping=false; animation.process_mode=animation_resume_mode; animation.active=animation_resume_active
			# Generated clips contain pose tracks only. Catch up the current
			# clip before showing it; story/action deadlines kept advancing.
			if animation_resume_active and animation.speed_scale>0.: animation.advance(animation_skipped/animation.speed_scale)
			animation_skipped=0.
	if rendered:
		face_dialogue()
		if is_instance_valid(detailed_face): animate_eyes()
	if not animation: return
	if clock<action_until:
		reset_stride()
		return
	action=""
	var next=locomotion if locomotion!="idle" else "walk" if moving else "idle"
	# Keep the current stance/stride while speaking. Only a caller actually
	# handling an object should request the two-handed interact clip.
	if not Motion.DURATIONS.has(next): next="idle"
	if not moving and next in ["crouch","carry"]: next+="_idle"
	if not animation.has_animation("motion/"+next): next="idle"
	# One launch per actual airborne interval. A long fall holds the last
	# flight frame. Only a return to free locomotion can trigger recovery.
	if next=="jump":
		if air_start>=0.: return
		air_start=clock; landing_until=0.
	elif next in Motion.GAITS or next in ["idle","crouch_idle","carry_idle"]:
		if air_start>=0. and clock-air_start>.1: landing_until=clock+Motion.DURATIONS.land*.7
		air_start=-1.
		if clock<landing_until: next="land"
	else:
		air_start=-1.; landing_until=0.
	if next=="run" and run_metres>0.:
		captured_run(rendered)
		return
	if (rendered or drives_view) and Motion.GAITS.has(next):
		next=stride_clip(next,delta)
	else:
		reset_stride()
	animation.speed_scale=step_rate
	if animation.current_animation!="motion/"+next or not animation.is_playing():
		var prior=String(animation.current_animation).trim_prefix("motion/")
		var sync=next in Motion.GAITS and prior in Motion.GAITS and animation.current_animation_length>0.
		var phase=fposmod(clip_phase(),1.) if sync else 0.
		var blend=.045 if next in ["jump","land"] else .11 if prior=="land" or sync else .16
		if not drives_view and run_metres<=0.:
			# A brief stop in a remote snapshot should not start every step
			# on the same shoe. Continue the fading take until it is gone.
			if next=="idle" and prior in Motion.GAITS and animation.current_animation_length>0.:
				last_support=fposmod(clip_phase(),1.)
				stopped_at=clock
				outgoing_period=animation.current_animation_length
				# Resume this resident's own weight shift, not frame zero of
				# a synchronised row when the group comes to a stop.
				phase=fposmod(clock/Motion.DURATIONS.idle+float(get_instance_id()%997)/997.,1.)
				sync=true
			elif prior=="idle" and next in Motion.GAITS and last_support>=0.:
				var rest=clock-stopped_at
				phase=fposmod(last_support+rest/outgoing_period,1.) if rest<.16 else floorf(last_support*2.)*.5
				sync=true
				blend=.095 if rest<.16 else .14
				last_support=-1.
			else: last_support=-1.
		animation_skipped=0.
		animation.play("motion/"+next,blend)
		if sync: animation.seek(phase*animation.current_animation_length)
