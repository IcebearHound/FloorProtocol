extends SceneTree
## Play the recording on both the compact rig and the full employee rig.
const Avatar=preload("res://scripts/staff_avatar.gd")
const Motion=preload("res://scripts/actor_motion.gd")
const Performer=preload("res://scripts/campaign/surveillance_impostor.gd")
var failures=0

func _initialize(): call_deferred("run")

func check(ok: bool,label: String):
	if not ok:
		failures+=1
		printerr("FAIL ",label)

func build(camera: Camera3D,compact: bool):
	var visitor=Avatar.new(); root.add_child(visitor)
	visitor.build(false,3,Performer.APPEARANCE,compact)
	var shot=Performer.new()
	shot.setup(visitor,camera)
	return shot

func same_pose(a,b) -> bool:
	if a.phase!=b.phase or a.smile_amount!=b.smile_amount or a.actor.visible!=b.actor.visible: return false
	if not a.actor.global_transform.is_equal_approx(b.actor.global_transform): return false
	if not a.actor.model.transform.is_equal_approx(b.actor.model.transform): return false
	var left=a.actor.skeleton; var right=b.actor.skeleton
	if left.get_bone_count()!=right.get_bone_count() or left.get_bone_count()==0: return false
	for i in left.get_bone_count():
		if not left.get_bone_global_pose(i).is_equal_approx(right.get_bone_global_pose(i)): return false
	return true

func run():
	var camera=Camera3D.new(); root.add_child(camera)
	camera.position=Vector3(1.62,2.7,3.0); camera.look_at(Vector3(-.65,1.0,-2.25))
	var initial=Motion.library_cache.duplicate()
	var tape=build(camera,true)
	check(Motion.library_cache==initial,"the recording never publishes a partial motion library")
	var employee=build(camera,false)
	var player=employee.actor.animation
	check(player.has_animation("motion/walk") and player.has_animation("motion/hide_crouch"),"a later employee still has the full action set")
	var warm=Motion.library_cache.duplicate()
	var second=build(camera,true)
	check(Motion.library_cache==warm and second.actor.animation.get_animation_list().size()==2,"reopening preserves all cached clips and still builds just two actions")
	var frames=ceili(Performer.VANISH_AT*60.)+1
	for i in frames:
		var seconds=i/60.
		for shot in [tape,employee,second]: shot.pose(seconds)
		check(same_pose(tape,employee) and same_pose(second,employee),"replay pose at frame "+str(i))
	for shot in [tape,employee,second]: shot.actor.free()
	camera.free()
	load("res://scripts/resource_cache_lifecycle.gd").release()
	print("REPLAY_MOTION ",frames," frames ",failures," failures")
	quit(1 if failures else 0)
