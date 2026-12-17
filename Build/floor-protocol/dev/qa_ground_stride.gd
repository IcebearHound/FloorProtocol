extends SceneTree
const Actor=preload("res://scripts/staff_avatar.gd")
const Motion=preload("res://scripts/actor_motion.gd")
const Cast=preload("res://scripts/cast.gd")
const TESTS=["cast/psx/Character_35_Female","cast/psx/Character_03","cast/psx/Character_24_Female_Doctor","characters/security"]
var failures=0

func _initialize(): run.call_deferred()
func check(ok: bool,msg: String):
	if not ok:
		failures+=1
		push_error("FAIL "+msg)
func run():
	for body in TESTS:
		var actor=Actor.new()
		root.add_child(actor)
		actor.build(false,3,body)
		actor.set_process(false)
		var skin=actor.skeleton
		var pair=[]
		for i in skin.get_bone_count():
			var role=Motion.tag(skin.get_bone_name(i))
			if role.ends_with("_foot"): pair.append(i)
			if role in ["left_foot","left_shin","left_thigh"]: print("BONE ",role," ",actor.to_local(skin.global_transform*skin.get_bone_global_pose(i).origin))
		check(pair.size()==2,body+" has two feet")
		if pair.size()==2: await measure(actor,pair)
		actor.free()
		await process_frame
	print("GAIT_QA failures=",failures)
	quit(0 if failures==0 else 1)

func measure(actor,pair):
	var anim=actor.animation
	var rig=actor.skeleton
	var start=actor.transform
	var support=Cast.posed_bounds(actor.model,actor).position.y
	for key in ["walk","run","carry","crouch"]:
		var low=INF; var high=-INF; var min_ankle=INF; var max_ankle=-INF
		var travel=0.; var reach=0.
		anim.play("motion/"+key,0.)
		anim.pause()
		for k in 32:
			anim.seek(k/32.*Motion.DURATIONS[key],true); anim.advance(0.)
			var actual=Cast.posed_bounds(actor.model,actor).position.y
			low=minf(low,actual); high=maxf(high,actual)
			var lf=actor.to_local(rig.global_transform*rig.get_bone_global_pose(pair[0]).origin)
			var rf=actor.to_local(rig.global_transform*rig.get_bone_global_pose(pair[1]).origin)
			min_ankle=minf(min_ankle,minf(lf.y,rf.y))
			max_ankle=maxf(max_ankle,minf(lf.y,rf.y))
			travel=maxf(travel,absf(lf.z-rf.z))
			reach=maxf(reach,absf(lf.y-rf.y))
			if k%4==0: await process_frame
		print("GAIT ",actor.appearance," ",key," sole=",Vector2(low,high)," rest=",support," ankle=",Vector2(min_ankle,max_ankle)," stride=",Vector2(travel,reach))
		check(actor.transform==start,"pose never displaces the capsule root")
		check(low>-.014 and high<(.035 if key=="run" else .014),actor.appearance+" "+key+" visible shoe stays on the pavement")
		check(travel>.42 and reach>.06 and min_ankle>.024 and max_ankle<.14,key+" advances one foot at a time with the supporting ankle above ground")
	# A stationary resident must not mime walking in place while carrying.
	for key in ["carry","crouch"]:
		actor.locomotion=key
		actor.moving=false; actor._process(.016)
		check(anim.current_animation=="motion/"+key+"_idle",key+" settles on a stationary pose")
		anim.pause()
		var samples=[]
		for i in 4:
			anim.seek(.6*i,true); anim.advance(0.)
			samples.append(rig.global_transform*rig.get_bone_global_pose(pair[1]).origin)
		check(samples.all(func(pos):return pos.distance_to(samples[0])<.003),key+" does not shuffle when stopped")
		check(absf(Cast.posed_bounds(actor.model,actor).position.y)<.015,key+" both soles planted")
		actor.moving=true; actor._process(.016)
		check(anim.current_animation=="motion/"+key,key+" resumes its walking loop")
	actor.play_action("windup",.72)
	actor._process(.07)
	check(anim.current_animation=="motion/windup" and absf(anim.speed_scale-Motion.DURATIONS.windup/.72)<.002,"approach speed cannot retime the attack")
