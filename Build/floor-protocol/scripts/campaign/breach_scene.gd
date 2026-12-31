extends RefCounted
const Beat=preload("res://scripts/campaign/breach_rhythm.gd")
const Pose=preload("res://scripts/campaign/breach_performance.gd")
const Overlay=preload("res://scripts/campaign/breach_overlay.gd")
const Blocking=preload("res://scripts/campaign/breach_blocking.gd")
var plan=Blocking.new()
var _encounter: WeakRef
var b:
	get: return _encounter.get_ref() if _encounter else null
var c
var lead
var rig
var settings={}
var stage: Node3D
var camera: Camera3D
var front_light: OmniLight3D
var rim: OmniLight3D
var sidelight: OmniLight3D
var layer: CanvasLayer
var mask: Overlay
var vignette: ColorRect
var fracture: MultiMeshInstance3D
var shards=[]
var previous=-100.
var take=0
var old_ui=true
var owns_ui=false
var last_grade=""
var old_phase=""
var old_riders=0
var spring
var prior_spring=0.

func setup(owner):
	_encounter=weakref(owner); c=owner.c
	plan.survey(c)

func bind_actor(body,s: Dictionary):
	if is_instance_valid(lead) and body==lead and take==s.take: return
	if take!=0: restore()
	take=s.take
	previous=s.time-.016
	lead=body
	plan.open_start=s.opened
	settings={"idle":body.avatar.locomotion,"speed":body.travel_speed}
	plan.apply(body,s,s.time)

func advance_actor(s: Dictionary):
	if not is_instance_valid(lead): return
	plan.apply(lead,s,s.time)

func lamp(color: Color,reach: float) -> OmniLight3D:
	var node=OmniLight3D.new()
	stage.add_child(node)
	node.light_color=color; node.omni_range=reach; node.light_energy=0.
	node.omni_attenuation=1.46
	return node

func build():
	stage=Node3D.new(); stage.name="RefugeBreach"; b.w.root.add_child(stage)
	camera=Camera3D.new(); camera.name="ThroughTheHouse"; camera.near=.027
	camera.far=54.; camera.cull_mask=1048571; camera.environment=c.environment
	stage.add_child(camera)
	front_light=lamp(Color("ffd3a0"),4.8)
	front_light.global_position=plan.front+Vector3(-.51,2.14,-1.49)
	rim=lamp(Color("a6cdff"),5.15)
	rim.global_position=plan.front+Vector3(.26,2.05,1.29)
	sidelight=lamp(Color("ffd2a7"),3.38)
	sidelight.global_position=plan.bath+Vector3(.8,1.89,.22)
	layer=CanvasLayer.new(); layer.name="ThresholdClock"; layer.layer=19; stage.add_child(layer)
	vignette=ColorRect.new(); layer.add_child(vignette)
	vignette.mouse_filter=Control.MOUSE_FILTER_IGNORE
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var grade=ShaderMaterial.new()
	grade.shader=preload("res://shaders/threshold_falloff.gdshader")
	vignette.material=grade
	mask=Overlay.new(); layer.add_child(mask)
	mask.mouse_filter=Control.MOUSE_FILTER_IGNORE
	mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	spring=c.door_pivot("bath_door").get_node_or_null("ReturnSpring")
	if is_instance_valid(spring): prior_spring=spring.held
	if is_instance_valid(lead.avatar.skeleton):
		rig=Pose.new(); rig.attach(lead.avatar)
	if not plan.open_start and previous<Beat.SNAP+.82: splinters()

# One draw call, deterministic release times, ballistic centre of mass and
# a smaller second flight on the tile. No rigid bodies or debris saved.
func splinters():
	var chip=PrismMesh.new()
	chip.size=Vector3.ONE
	var finish=StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo=true; finish.roughness=.36
	chip.material=finish
	var set_pieces=MultiMesh.new()
	set_pieces.transform_format=MultiMesh.TRANSFORM_3D
	set_pieces.use_colors=true; set_pieces.mesh=chip; set_pieces.instance_count=64
	var rng=RandomNumberGenerator.new(); rng.seed=741
	for i in set_pieces.instance_count:
		var timber=i<24
		var length=rng.randf_range(.043,.169) if timber else rng.randf_range(.015,.055)
		set_pieces.set_instance_color(i,[Color("b37544"),Color("e6b777"),Color("744026")][i%3] if timber else Color("acd3ed").lightened(rng.randf()*.38))
		var axis=Vector3(rng.randf_range(-1.,1.),rng.randf_range(-1.,1.),rng.randf_range(-1.,1.)).normalized()
		var start=Vector3(rng.randf_range(-.052,.045),rng.randf_range(.94,1.34) if timber else rng.randf_range(1.12,1.92),-.074)
		var speed=Vector3(rng.randf_range(-1.35,2.05),rng.randf_range(-.8,2.4),-rng.randf_range(1.13,4.48))
		var land=(speed.y+sqrt(speed.y*speed.y+19.6*start.y))/9.8
		shards.append([start,speed,land,Vector3(.19*length,.084*length,length),axis,rng.randf_range(7.,21.)])
	fracture=MultiMeshInstance3D.new(); fracture.name="LatchAndGlass"; fracture.multimesh=set_pieces
	fracture.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(fracture); fracture.global_position=plan.jamb; fracture.hide()

func fracture_at(age: float):
	if not is_instance_valid(fracture) or age<0.: return
	if fracture.visible and age>1.55: return
	fracture.show()
	for i in shards.size():
		var a=shards[i]
		var start: Vector3=a[0]
		var speed: Vector3=a[1]
		var land: float=a[2]
		var t=clampf(age-(i%8)*.006,0.,land)
		var at=start+speed*t+Vector3.DOWN*4.9*t*t
		var after=clampf(age-(i%8)*.006-land,0.,.28)
		at+=(Vector3(speed.x,0.,speed.z)*.27+Vector3.UP*(1.372-4.9*after))*after
		var turn=Quaternion(a[4],float(a[5])*(t+after*.52))
		var rest=Quaternion(Vector3.UP,float(a[5]))
		var basis=Basis(turn.slerp(rest,smoothstep(.13,.28,after)))*Basis.from_scale(a[3])
		at.y=maxf(at.y,.004)
		fracture.multimesh.set_instance_transform(i,Transform3D(basis,at))

func mood(s: Dictionary,t: float):
	var lit=t<0.
	var pulse=Beat.impact(s,t)
	var spring_pressure=0.
	if lit:
		var entry=1.-smoothstep(-4.67,-3.2,t)
		front_light.light_energy=(.64+.24*absf(pulse))*entry
		rim.light_energy=(2.1 if s.opened else .22+smoothstep(Beat.SNAP,Beat.SNAP+.14,t)*2.17)*entry
		var pool=smoothstep(-5.,-4.16,t)
		var key_light=lead.global_position+Vector3(.83,1.97,-.63)
		key_light.z=maxf(plan.bath.z+.25,key_light.z)
		sidelight.global_position=key_light
		sidelight.light_energy=(.77+.06*sin(t*6.)-.34*smoothstep(-1.34,-.27,t))*pool
		spring_pressure=.19*smoothstep(-.39,-.02,t)
	else:
		front_light.light_energy=0.; rim.light_energy=0.
		var under=s.runners.has(c.game.local_player.peer_id)
		sidelight.global_position=c.game.local_player.global_position+Vector3(0,1.38,.08) if under else plan.bath+Vector3(-.31,1.91,-1.12)
		sidelight.light_color=Color("aacfff") if under else Color("ffd2a7")
		sidelight.light_energy=(.29 if under else .53)+absf(pulse)*.15
		spring_pressure=.19*(1.-smoothstep(.0,.45,t))+.21*absf(pulse)
		if s.phase=="brace": spring_pressure+=.08*(1.-smoothstep(.0,.46,absf(t-Beat.STRIKES[s.wave])))
	if is_instance_valid(spring): spring.press(maxf(spring_pressure,prior_spring))
	vignette.material.set_shader_parameter("light_falloff",.48 if lit else .26)
	vignette.material.set_shader_parameter("shock",absf(pulse)*(.68 if lit else 1.))
	fracture_at(t-Beat.SNAP)

func crossed(at: float,t: float) -> bool:
	return previous<at and t>=at and t-at<.23

func sound(s: Dictionary,t: float):
	var soundscape=c.game.sound
	var front=plan.jamb+Vector3.UP*1.14
	var inner=plan.bath+Vector3.UP*1.15
	if t<0.:
		if not s.opened:
			for beat in Beat.KNOCKS:
				if crossed(beat,t): soundscape.spatial("door_pound",front,-3 if beat==Beat.SNAP else -9)
			if crossed(Beat.SNAP+.06,t):
				soundscape.spatial("five_glass",front,-12)
				soundscape.spatial("door",front,-10)
			if crossed(Beat.SNAP+.23,t): soundscape.spatial("locker_rattle",plan.front,-10)
		elif crossed(-6.7,t): soundscape.spatial("step_scrape",plan.front,-10)
		if crossed(-5.52,t): b.w.media.one_shot("glass-steps","glass-footsteps.wav",plan.front+Vector3.FORWARD*.76,-11)
		for beat in plan.STEPS:
			if crossed(beat,t): soundscape.spatial("step_heavy" if beat in [-3.72,-1.39,-.29] else "step",lead.global_position,-12 if beat> -2 else -17)
		if crossed(-1.32,t): soundscape.spatial("attack_breath",lead.global_position+Vector3.UP*1.56,-15)
		if crossed(-.22,t): soundscape.spatial("spindle_stop",inner,-10)
	elif s.phase=="brace":
		var i=int(s.wave)
		var id=c.game.local_player.peer_id
		if crossed(Beat.cue(i),t) and s.held.has(id):
			last_grade=""
			soundscape.skill_check_sound("warning")
		if crossed(Beat.STRIKES[i],t): soundscape.spatial("door_pound",inner,-6 if i<4 else -3)
		if crossed(Beat.STRIKES[i]+.09,t): soundscape.spatial("spindle_return",inner,-12)
		if s.picks.has(id) and last_grade!="%d:%s"%[i,s.picks[id]]:
			last_grade="%d:%s"%[i,s.picks[id]]
			soundscape.skill_check_sound("good" if s.picks[id]=="hit" else "miss")
	elif s.phase=="quiet":
		if crossed(s.changed+.56,t): soundscape.spatial("step_scrape",plan.bath,-14)
		if crossed(s.changed+1.27,t): soundscape.spatial("step",plan.points[plan.BEND],-16)
		if crossed(s.changed+1.84,t): soundscape.spatial("step",plan.points[plan.BEND-1],-22)
	elif s.phase=="last" and crossed(s.changed+1.16,t): soundscape.spatial("door_pound",inner,-4)
	if old_phase!=s.phase:
		if s.phase=="last": soundscape.spatial("locker_rattle",inner,-5)
		if s.phase=="lost": soundscape.spatial("door_pound",inner,-2)
		if s.phase=="quiet": soundscape.spatial("spindle_return",inner,-14)
		old_phase=s.phase
	if s.runners.size()>old_riders:
		soundscape.spatial("lock_slide" if old_riders==0 else "step_metal",b.crew.center,-14)
	old_riders=s.runners.size()
	previous=t

func leave_camera():
	if not is_instance_valid(camera) or not camera.current: return
	camera.current=false
	if is_instance_valid(c.game.local_player): c.game.local_player.camera.current=true

func present(s: Dictionary,t: float,_delta: float):
	var body=b.w.actors.get(s.actor)
	if not is_instance_valid(body) or not is_instance_valid(c.game.local_player): return
	if take!=s.take or not is_instance_valid(lead): bind_actor(body,s)
	if not is_instance_valid(stage): build()
	stage.show(); layer.show()
	if not owns_ui:
		old_ui=c.ui.visible
		owns_ui=true
	c.ui.hide()
	if not c.game.authority: plan.apply(lead,s,t)
	if is_instance_valid(rig):
		var lever=spring.to_global(Vector3(-.14,.045,.118)) if is_instance_valid(spring) else plan.bath+Vector3(.245,.955,.118)
		rig.intruder(s,t,plan.front,plan.bath,lever)
	if s.phase=="film":
		plan.shot(camera,t); camera.current=true
	else:
		leave_camera()
	mood(s,t)
	sound(s,t)
	mask.show_frame(b,s,t)

func suspend():
	if is_instance_valid(layer): layer.hide()
	if is_instance_valid(stage): stage.hide()
	leave_camera()
	if owns_ui and is_instance_valid(c) and is_instance_valid(c.ui): c.ui.visible=old_ui
	owns_ui=false

func restore():
	suspend()
	if is_instance_valid(spring): spring.press(prior_spring)
	if is_instance_valid(rig):
		rig.influence=0.; rig.queue_free()
	if is_instance_valid(lead) and is_instance_valid(lead.avatar) and not settings.is_empty():
		lead.avatar.locomotion=settings.idle; lead.travel_speed=settings.speed
	if is_instance_valid(stage): stage.queue_free()
	lead=null; stage=null; rig=null; camera=null; layer=null; spring=null
	settings={}; take=0; previous=-100.; old_phase=""; old_riders=0; last_grade=""
	fracture=null; mask=null; vignette=null
	shards.clear()
