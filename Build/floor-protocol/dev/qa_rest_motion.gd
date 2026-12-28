extends SceneTree
## Measure the actual modifier output; reading the skeleton outside
## skeleton_updated would inspect the uncorrected, generic animation.
const Player=preload("res://scripts/player.gd")
const Cast=preload("res://scripts/cast.gd")
const Furniture=preload("res://scripts/campaign/furniture_interaction.gd")
class Game extends Node:
	var campaign
	var state={}

var failures=[]
var joints={}
var tests=0

func _initialize(): call_deferred("run")

func check(condition: bool,label: String):
	tests+=1
	if not condition: failures.append(label)

func sample(e):
	var motion=e.rest_motion
	if not motion: return
	for tag in ["hips","head","left_thigh","left_shin","left_foot","right_foot","left_forearm","right_forearm","left_hand","right_hand"]:
		joints[tag]=e.world_pose(motion.bones[tag]).origin
	var head=motion.bones.head
	joints.face=(e.world_pose(head).basis.orthonormalized()*motion.rest[head].basis.orthonormalized().inverse()).z

func exercise(p,key: String,yaw: float,bed: bool):
	var furniture=Furniture.new()
	var origin=Vector3(2988.,0,-22.)
	var center=origin+Vector3.UP*(.92 if bed else .635)
	var feet=Basis(Vector3.UP,yaw).z
	var start=origin+Vector3.BACK*1.39
	p.position=start; p.face_yaw(0.)
	var standing=p.avatar.transform
	furniture.furniture[key]={"key":key,"point":center,"yaw":yaw,"bed":bed,"bounds":AABB(center,Vector3(2.5,1.3,1.66))}
	var row={"key":key,"point":[center.x,center.y,center.z],"exit":[start.x,start.y,start.z],"bed":bed,"yaw":yaw,"started":5.}
	furniture.c={"game":{"players":{1:p}},"map":null,"public":{"furniture_sessions":{"1":row}},"life_view":{"sleeping":false}}
	var old={}
	var label=p.skin+" "+key
	for i in (66 if bed else 34):
		var t=i/30.
		furniture.c.public.total_time=5.+t
		furniture.pose(p)
		p.avatar.animation.play("motion/"+p.avatar.locomotion,0.)
		p.avatar.animation.seek(t,true)
		joints.clear()
		p.avatar.skeleton.advance(1./30.)
		await process_frame
		if joints.is_empty(): check(false,label+": no evaluated skeleton"); return
		if not old.is_empty():
			check(joints.hips.distance_to(old.hips)<.18 and joints.head.distance_to(old.head)<.23,label+": no snap at "+str(t))
		if i==23:
			check(joints.head.y-joints.hips.y>.42 and joints.left_shin.y<joints.hips.y+.11,label+": sit before reclining")
		old=joints.duplicate()
	var motion=p.equipment.rest_motion
	var view=motion.view(Transform3D.IDENTITY,2.3)
	if bed:
		var foot=(joints.left_foot+joints.right_foot)*.5
		check(joints.face.y>.94 and (foot-joints.head).normalized().dot(feet)>.98,label+": face up, head against headboard")
		check(absf(joints.left_shin.y-joints.hips.y)<.085 and absf(foot.y-joints.hips.y)<.085,label+": legs flat")
		check(joints.head.distance_to(motion.pillow)<.09,label+": head on pillow")
		for elbow in [joints.left_forearm,joints.right_forearm]:
			check(absf((elbow-joints.hips).dot(motion.axis.x))<.26 and elbow.y>motion.surface+.04,label+": elbows clear of neighbour and mattress")
		check(-view.basis.z.y>.8 and -view.basis.z.dot(feet)>.3 and view.origin.distance_to(joints.head)<.21,label+": pillow camera faces up toward toes")
	else:
		check(joints.face.dot(-feet)>.97 and (joints.left_shin-joints.left_thigh).dot(-feet)>.29,label+": knees clear of backrest")
		check(joints.left_foot.y<.64 and joints.right_foot.y<.64 and absf(joints.hips.y-1.10)<.04,label+": contact with rug and seat")
		check(joints.left_hand.y<joints.hips.y+.14 and joints.right_hand.y<joints.hips.y+.14,label+": both hands on lap")
	furniture.restore(p)
	check(p.equipment.rest_motion==null and p.avatar.transform.is_equal_approx(standing) and p.collision_mask==9 and not p.avatar.get_meta("sleep_pose"),label+": stand restores equipment and body")

func run():
	var game=Game.new(); root.add_child(game)
	for code in ["20_Female_Police","Male_37","17_Police","Female_15"]:
		var p=Player.new(); root.add_child(p); p.game=game; p.skin=Cast.PREFIX+code
		p.set_process(false); p.set_physics_process(false); p.build(); p.avatar.set_process(false)
		p.avatar.skeleton.skeleton_updated.connect(sample.bind(p.equipment))
		await exercise(p,"furniture_a02_Armchair_17_001",-PI*.5,false)
		await exercise(p,"furniture_a02_bed_01",PI*.5,true)
		await exercise(p,"furniture_a02_bed_02",-PI*.5,true)
		p.free()
	game.free()
	print("REST_MOTION ",tests," checks ",failures.size()," failures ",failures.slice(0,8))
	quit(0 if failures.is_empty() else 1)
