extends Node3D

const Motion=preload("res://scripts/actor_motion.gd")
const WatchGlass=preload("res://scripts/watch_glass.gd")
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
var native_clips={}
var dialogue_camera: Camera3D
var dialogue_yaw=0.0
var dialogue_active=false
var animation_sleeping=false
var animation_sleep_time=0.0
var animation_resume_active=true
var animation_resume_mode=Node.PROCESS_MODE_INHERIT
var motion_visibility: VisibleOnScreenNotifier3D
var detailed_face: MeshInstance3D
var blink_at=0.
var blink_amount=0.
var glance_at=0.
var previous_mark=Vector3.INF
var step_rate=1.
# Measured stride of an actor-specific capture. Ordinary locomotion uses Motion.GAITS.
var run_metres=0.
var run_phase=0.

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

func build(threat: bool=false,role: int=0,skin: String="",idle_only: bool=false):
	animation_sleeping=false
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
	# Generated clips are fully in-place and share timing with server hit windows.
	model.set_meta("equipment_rest_transform",model.transform)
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

func install_detail(include_headless: bool=false):
	# Keep the original fit, bone binds, clips and gameplay anchors. Both
	# prepacked residents and dynamically built visitors use this same mesh.
	detailed_face=null
	if not appearance.begins_with("cast/psx/Character_"): return
	if not include_headless and DisplayServer.get_name()=="headless": return
	var path="res://assets/cast_detail/"+appearance.get_file().trim_prefix("Character_")+".res"
	var detailed=ResourceLoader.exists(path)
	for body in model.find_children("*","MeshInstance3D",true,false):
		if not body.skin or not body.mesh: continue
		if detailed:
			var original=body.get_active_material(0)
			body.mesh=load(path)
			if body.mesh.surface_get_material(0) is ShaderMaterial:
				body.set_surface_override_material(0,null)
				detailed_face=body
				blink_amount=0.
				blink_at=clock+1.7+float(get_instance_id()%263)*.011
				glance_at=blink_at-.92
				return
			body.set_surface_override_material(0,original)
		preload("res://scripts/campaign/surface_finish.gd").clothing(body)
		break

func animate_eyes():
	# Drive only this mesh instance, without advancing gameplay randomness or
	# writing shader parameters on every frame between blinks.
	var closed=locomotion in ["sleep","death"] or action in ["sleep","death"]
	if not closed and clock>=glance_at:
		# Sub-millimetre eye movement, smaller when facing the dialogue camera.
		var phase=clock+float(get_instance_id()%97)
		var offset=Vector2(sin(phase*3.8)*.71,cos(phase*2.6)*.31)
		detailed_face.set_instance_shader_parameter("glance",offset*(.36 if dialogue_active else 1.))
		glance_at=clock+1.16+sin(phase)*.59
	if not closed and clock<blink_at and blink_amount==0.: return
	var t=clock-blink_at
	var amount=1. if closed else smoothstep(.0,.074,t)*(1.-smoothstep(.091,.204,t))
	if not closed and t>=.204: blink_at=clock+3.7+sin(clock*2.1)*1.12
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
	for c in get_children():
		# Gameplay anchors belong to the actor, not to the replaceable costume.
		if c is CollisionObject3D or c.has_meta("preserve_on_appearance"): continue
		remove_child(c)
		c.queue_free()
	animation=null; skeleton=null; native_player=null; weapon=null
	action=""; action_until=0
	build(threat,3,key)

func play_action(value: String,duration: float=-1.0):
	if not Motion.DURATIONS.has(value): return
	if action==value and clock<action_until: return
	action=value
	action_until=clock+(Motion.DURATIONS[value] if duration<0 else duration)
	if animation:
		if animation_sleeping: animation_sleep_time=clock
		animation.play("motion/"+value,.035 if value in ["windup","attack"] else .07)
		animation.speed_scale=Motion.DURATIONS[value]/maxf(.05,action_until-clock)

func begin_dialogue(view: Camera3D):
	if not dialogue_active: dialogue_yaw=rotation.y
	dialogue_active=true
	dialogue_camera=view
	face_dialogue()

func end_dialogue():
	if dialogue_active: rotation.y=dialogue_yaw
	dialogue_camera=null; dialogue_active=false

func face_dialogue():
	if not is_instance_valid(dialogue_camera):
		if dialogue_active: end_dialogue()
		return
	var toward=dialogue_camera.global_position-global_position; toward.y=0
	if toward.length_squared()>.0001:
		# Staff rigs use +Z as their authored forward axis; yaw only keeps feet level.
		global_rotation.y=atan2(toward.x,toward.z)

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

func _process(delta):
	clock+=delta
	var rendered=true
	if animation:
		rendered=animation_visible()
		if not rendered:
			if not animation_sleeping:
				animation_sleeping=true; animation_sleep_time=clock; animation_resume_active=animation.active
				# In 4.5, inactive mixers discard every bone-track cache. Pausing
				# only automatic processing keeps CCTV's short wakes inexpensive.
				animation_resume_mode=animation.process_mode
				animation.process_mode=Node.PROCESS_MODE_DISABLED
		elif animation_sleeping:
			animation_sleeping=false; animation.process_mode=animation_resume_mode; animation.active=animation_resume_active
			# Generated clips contain pose tracks only. Catch up the current
			# clip before showing it; story/action deadlines kept advancing.
			if animation_resume_active: animation.advance(maxf(0,clock-animation_sleep_time))
	if rendered:
		face_dialogue()
		if is_instance_valid(detailed_face): animate_eyes()
	if not animation: return
	if clock<action_until:
		previous_mark=Vector3.INF
		return
	action=""
	var next=locomotion if locomotion!="idle" else "walk" if moving else "idle"
	if is_instance_valid(dialogue_camera) and next not in ["offer","seated","death","stun"]: next="interact"
	if not Motion.DURATIONS.has(next): next="idle"
	if not moving and next in ["crouch","carry"]: next+="_idle"
	if rendered and Motion.GAITS.has(next):
		var at=global_position
		if previous_mark.is_finite() and delta>.0001:
			var speed=Vector2(at.x-previous_mark.x,at.z-previous_mark.z).length()/delta
			# A teleport or late network sample isn't a stride.
			if speed<10.:
				var rate=Motion.cadence(next,speed)
				if next=="run" and run_metres>0.:
					rate=clampf(speed*animation.get_animation("motion/run").length/run_metres,.62,1.34)
				step_rate=lerpf(step_rate,rate,1.-exp(-delta*12.))
		previous_mark=at
	else:
		previous_mark=Vector3.INF
		step_rate=1.
	animation.speed_scale=step_rate
	if animation.current_animation!="motion/"+next or not animation.is_playing():
		if animation_sleeping: animation_sleep_time=clock
		animation.play("motion/"+next,.16)
		if next=="run" and run_metres>0.: animation.seek(run_phase*animation.current_animation_length)
