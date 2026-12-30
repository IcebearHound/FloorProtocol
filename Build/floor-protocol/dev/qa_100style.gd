extends SceneTree
## Run in the coordinated test round. Exercise the production player and
## displacement clock rather than accepting a list of imported take names.
const Avatar=preload("res://scripts/staff_avatar.gd")
const Motion=preload("res://scripts/actor_motion.gd")
const Style=preload("res://scripts/style_motion.gd")
const SUITS="cast/radiation/Radiation Workers – Retro PSX Character Pack/"
const BODIES=["characters/security","cast/psx/Character_35_Female",
	"cast/wrapper/MonsterPSX",SUITS+"light hazmat suit"]
var faults=0

func _initialize(): run.call_deferred()

func check(ok: bool,what: String):
	if not ok:
		faults+=1
		push_error("100STYLE: "+what)

func library(a):
	var player=a.animation
	for key in Motion.DURATIONS:
		var label=a.appearance+" "+key
		var clip=player.get_animation("motion/"+key)
		if not clip:
			check(false,"missing "+label)
			continue
		check(clip.get_meta("capture_take","")==Style.source(key,a.uncanny),label+" capture")
		check((clip.loop_mode==Animation.LOOP_LINEAR)==(key in Motion.LOOPS),label+" repeat")
		check(is_equal_approx(clip.length,Motion.DURATIONS[key]),label+" duration")
		var moving_head=false
		for i in clip.get_track_count():
			var path=clip.track_get_path(i)
			if clip.track_get_type(i)!=Animation.TYPE_ROTATION_3D or path.get_subname_count()!=1: continue
			var role=Motion.tag(str(path.get_subname(0)))
			if role!="head": continue
			var first=clip.track_get_key_value(i,0)
			for k in clip.track_get_key_count(i):
				var turn=clip.track_get_key_value(i,k)
				check(turn.is_finite(),label+" finite head")
				if first.angle_to(turn)>.001: moving_head=true
		if key in Motion.GAITS or key in ["idle","jump","land","climb","seated","board","bike","pillion"]:
			check(moving_head,label+" animated head")
	check(not a.native_player or not a.native_player.active,a.appearance+" no competing imported mixer")

func ankle(a,index: int,frame: int) -> Vector3:
	a.animation.seek(a.animation.current_animation_length*frame/Style.FRAMES,true)
	return a.to_local(a.skeleton.global_transform*a.skeleton.get_bone_global_pose(index).origin)

func directions(a):
	var legs={}
	for i in a.skeleton.get_bone_count():
		var role=Motion.tag(a.skeleton.get_bone_name(i))
		if role in ["left_foot","right_foot"]: legs[role]=i
	if legs.size()!=2:
		check(false,"ankle pair "+a.appearance)
		return
	var root_pose=a.global_transform
	for key in Motion.GAITS:
		var direction=Vector3.BACK
		if key.ends_with("_back"): direction=Vector3.FORWARD
		if key.ends_with("_left"): direction=Vector3.RIGHT
		if key.ends_with("_right"): direction=Vector3.LEFT
		a.animation.play("motion/"+key,0.)
		var scale_factor=a.animation.get_animation("motion/"+key).get_meta("leg_scale")
		var expected=Style.stride(key)*scale_factor*3./Style.FRAMES
		for side in legs:
			var start=10 if side=="left_foot" else 26
			var first=ankle(a,legs[side],start)
			var last=ankle(a,legs[side],start+3)
			check(absf((first-last).dot(direction)-expected)<.016,a.appearance+" "+key+" "+side+" support speed")
			check(absf(first.y-last.y)<.012,key+" planted height")
		check(a.global_transform==root_pose,key+" does not move capsule")

func state_changes(a):
	a.rotation.y=PI
	a.drives_view=true
	a.moving=true; a.locomotion="walk"
	a._process(.016)
	for entry in [[Vector3.BACK,"walk"],[Vector3.RIGHT,"walk_left"],[Vector3.LEFT,"walk_right"],[Vector3.FORWARD,"walk_back"]]:
		a.position+=a.basis*entry[0]*.05
		a._process(.02)
		check(a.animation.current_animation=="motion/"+entry[1],"actor-space "+entry[1])
	a.animation.seek(.37*a.animation.current_animation_length,true)
	a.locomotion="run"; a.position+=a.basis.z*.1
	a._process(.02)
	check(a.animation.current_animation=="motion/run" and absf(a.clip_phase()-.37)<.002,"walk/run phase continuity")
	a.hide(); a._process(.016)
	var phase=a.clip_phase()
	a.position+=a.basis.z*.25; a._process(.05)
	check(a.animation_sleeping and a.clip_phase()>phase and a.view_sway().is_finite(),"masked first-person movement")
	phase=a.clip_phase()
	a.show(); a._process(.0)
	check(not a.animation_sleeping and absf(a.clip_phase()-phase)<.002,"wake at displayed phase")
	a.locomotion="jump"; a._process(.016)
	check(a.animation.current_animation=="motion/jump","takeoff")
	a.animation.advance(Motion.DURATIONS.jump+.2); a._process(Motion.DURATIONS.jump+.2)
	check(not a.animation.is_playing(),"long fall never launches again")
	a.locomotion="walk"; a._process(.016)
	check(a.animation.current_animation=="motion/land","ground contact")
	a._process(Motion.DURATIONS.land)
	check(a.animation.current_animation=="motion/walk","stride after landing")
	for stance in ["crouch","carry"]:
		a.locomotion=stance
		a.moving=true; a.position+=a.basis.x*.03; a._process(.02)
		check(a.animation.current_animation=="motion/"+stance+"_left",stance+" lateral step")
		a.moving=false; a._process(.02)
		check(a.animation.current_animation=="motion/"+stance+"_idle",stance+" planted stop")
		a.moving=true; a._process(.02); a.position-=a.basis.z*.03; a._process(.02)
		check(a.animation.current_animation=="motion/"+stance+"_back",stance+" backing up")
	a.locomotion="jump"; a._process(.016); a._process(.2)
	a.locomotion="bike"; a.moving=false; a._process(.016)
	check(a.animation.current_animation=="motion/bike","mount suppresses stale landing")
	a.play_action("attack",.42); a._process(.1)
	check(a.animation.current_animation=="motion/attack" and absf(a.animation.speed_scale-.65/.42)<.001,"action owns server time")

func speaking_stride(a):
	var lens=Camera3D.new(); root.add_child(lens)
	lens.position=Vector3(0,1.63,2.)
	a.moving=false; a.locomotion="idle"; a._process(.02)
	a.begin_dialogue(lens); a._process(.02)
	check(a.animation.current_animation=="motion/idle","ordinary speech leaves both arms free")
	a.moving=true; a._process(.02)
	check(a.animation.current_animation=="motion/walk","speech preserves a moving actor's gait")
	a.animation.seek(.62*a.animation.current_animation_length,true)
	a.moving=false; a._process(.02)
	check(a.animation.current_animation=="motion/idle","planted pause during speech")
	a.moving=true; a._process(.06)
	check(absf(a.clip_phase()-(.62+.06/Motion.DURATIONS.walk))<.002,"resume the fading foot instead of restarting the left step")
	a.moving=false; a.locomotion="interact"; a._process(.02)
	check(a.animation.current_animation=="motion/interact","explicit work pose still wins")
	a.end_dialogue(); lens.free()

func run():
	for channel in Style.take("jump"):
		check(Style.take("jump")[channel][-1]==Style.take("land")[channel][0],"landing seam "+channel)
	for body in BODIES:
		var actor=Avatar.new()
		root.add_child(actor)
		actor.build(body.begins_with("cast/wrapper/"),3,body)
		actor.set_process(false)
		actor.animation.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		library(actor)
		directions(actor)
		if body==BODIES[0]: state_changes(actor)
		if body==BODIES[1]: speaking_stride(actor)
		actor.free()
		await process_frame
	print("100STYLE bodies=",BODIES.size()," clips=",Motion.DURATIONS.size()," faults=",faults)
	quit(1 if faults else 0)
