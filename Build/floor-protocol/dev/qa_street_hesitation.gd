extends "res://dev/qa_street_footing.gd"
## Real fitted meshes and Motion clips, the window-shot fixture's original
## physics/camera/visuals path. No live save, timetable or player session.
const Roles=preload("res://scripts/campaign/residential_cast.gd")
const Cast=preload("res://scripts/cast.gd")
const Film=preload("res://scripts/campaign/five_day_broadcast.gd")
const PLACES={"siege_1":Vector3(2.58,.185,.20),"siege_2":Vector3(4.37,.185,-.28),"siege_9":Vector3(.26,.185,2.32)}

class Avatar extends Node3D:
	const Motion=preload("res://scripts/actor_motion.gd")
	var model
	var native_player
	var animation
	var skeleton
	var appearance=""
	var uncanny=false
	var detailed_face
	var action=""

var samples={}
var poses={}
var clips={}
var elbows={}

func install(key:String):
	var pos=PLACES[key]
	var body=Resident.new(); body.position=pos; c.map.add_child(body)
	body.rotation.y=atan2(siege.aperture.x-pos.x,siege.aperture.z-pos.z)
	crowd.actors[key]=body
	c.public.five_day.world.actors[key]={"home":[pos.x,pos.y,pos.z],"phase":"siege_wait","moving":false,"chasing":false}
	var actor=Avatar.new(); body.add_child(actor); body.avatar=actor
	var child=Node3D.new(); child.name="AuthoredSilentMouth"; actor.add_child(child)
	actor.appearance=Roles.SKINS[int(key.trim_prefix("siege_"))%6]
	actor.set_meta("visitor_tell",true)
	var model=load("res://assets/library/"+actor.appearance+".fbx").instantiate()
	actor.add_child(model); actor.model=model
	for mesh in model.find_children("*","MeshInstance3D",true,false):
		if mesh.skin and mesh.skeleton.is_empty() and mesh.get_parent() is Skeleton3D: mesh.skeleton=NodePath("..")
	Cast.fit(model,actor.appearance,1.82)
	actor.skeleton=model.find_children("*","Skeleton3D",true,false)[0]
	actor.animation=actor.Motion.build(actor).player
	actor.animation.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for mesh in model.find_children("*","MeshInstance3D",true,false):
		if not mesh.skin or not mesh.mesh: continue
		mesh.mesh=load("res://assets/cast_detail/"+actor.appearance.get_file().trim_prefix("Character_")+".res")
		actor.detailed_face=mesh
		break
	actor.skeleton.skeleton_updated.connect(read_pose.bind(key,actor))

func read_pose(key,actor):
	var rig=actor.skeleton
	var frame=actor.Motion.local_transform(rig,actor)
	var hand="LeftHand" if key=="siege_2" else "RightHand"
	var p={}
	for bone in [hand,"LeftFoot","RightFoot","Hips","Head"]:
		var joint=rig.find_bone("mixamorig_"+bone)
		p["wrist" if bone==hand else bone]=frame*rig.get_bone_global_pose(joint)
	samples[key]=p

func seek(time:float):
	# Seek the fixture to a broadcast frame, never synthesize a knock sound.
	c.public.five_day.world.broadcast.elapsed=8.+siege.knock_time()+time
	siege.last_time=-INF
	for body in crowd.actors.values():
		body.avatar.animation.play("motion/idle")
		body.avatar.animation.seek(.23,true)
	siege.visuals()
	await process_frame
	return samples.duplicate(true)

func run():
	var view=SubViewport.new(); view.size=Vector2i(1440,900); view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	root.add_child(view); view.add_child(c); c.add_child(c.map); c.map.position=c.ORIGIN; c.residential_space=c
	var p=Viewer.new(); c.map.add_child(p); c.game.local_player=p
	var lens=Camera3D.new(); c.map.add_child(lens); lens.fov=58; lens.current=true
	crowd.tv.cinema.camera=lens; crowd.tv.cinema.finder.street=true
	crowd.tv.Film=Film; crowd.tv.LEAD=8.
	c.public.five_day.codes=Film.Media.codes(); c.public.five_day.world.broadcast={"elapsed":0.}
	siege.c=c; siege._world=weakref(crowd)
	siege.view_origin=Vector3(2.89,2.19,-3.9); siege.aperture=siege.view_origin+Vector3(0,0,.092)
	lens.global_transform=siege.view_pose()
	slab(Vector3(2,.05,0),Vector3(14,.2,12))
	for key in PLACES: install(key)
	await physics_frame; await physics_frame
	await seek(-2.)
	var original=await seek(-1.)
	check(crowd.actors.siege_1.get_meta("listening_pose",false) and siege.neighbours.poses.is_empty(),"the existing listener tilt precedes the replies")
	var actors=c.public.five_day.world.actors.duplicate(true)
	for key in PLACES:
		var body=crowd.actors[key]
		poses[key]=body.transform
		clips[key]=body.avatar.animation.get_animation("motion/idle")
		var rig=body.avatar.skeleton
		var bone=rig.find_bone("mixamorig_LeftForeArm" if key=="siege_2" else "mixamorig_RightForeArm")
		elbows[key]=[bone,rig.get_bone_pose_rotation(bone)]
	var nod=await seek(.97)
	var knock=await seek(1.74)
	var reach=await seek(2.45)
	var held=await seek(3.5)
	var late=await seek(162.)
	check(siege.neighbours.poses.size()==3,"only the three near witnesses receive modifiers")
	check(nod.siege_9.Head.basis.x.normalized().y<-.2 and held.siege_9.Head.is_equal_approx(original.siege_9.Head),"one dip returns to the common stare")
	check(knock.siege_1.wrist.origin.y>1.31 and held.siege_1.wrist.origin.y<1.20 and knock.siege_1.Head.is_equal_approx(original.siege_1.Head),"coat sleeve rises, checks and settles independently of the listening tilt")
	check(knock.siege_2.wrist.is_equal_approx(original.siege_2.wrist) and reach.siege_2.wrist.origin.x>.38 and held.siege_2.wrist.origin.x<.36,"last observer catches his hand at the hip")
	for key in PLACES:
		var body=crowd.actors[key]
		for sample in [nod,knock,reach,held,late]:
			for joint in ["LeftFoot","RightFoot","Hips"]:
				check(sample[key][joint].is_equal_approx(original[key][joint]),"unchanged stance "+key+" "+joint)
			check(sample[key].wrist.origin.y<sample[key].Head.origin.y-.20 and absf(sample[key].wrist.origin.x)>.20,"wrist clear of face and trunk "+key)
		check(body.avatar.skeleton.get_bone_pose_rotation(elbows[key][0]).is_equal_approx(elbows[key][1]),"original arm pose restored after skeleton draw "+key)
		check(late[key].wrist.is_equal_approx(held[key].wrist) and body.avatar.animation.get_animation("motion/idle")==clips[key],"the stopped gesture does not drift or replace clips "+key)
		check(body.transform==poses[key] and is_equal_approx(body.avatar.position.y,-.032),"capsule and sole correction preserved "+key)
	check(c.public.five_day.world.actors==actors,"no public pose state changed")
	crowd.actors.siege_1.moving=true
	c.public.five_day.world.actors.siege_2.chasing=true
	c.public.five_day.world.actors.siege_9["tell"]={"phase":"windup"}
	var released=await seek(163.)
	for key in PLACES:
		check(released[key].wrist.is_equal_approx(original[key].wrist) and siege.neighbours.poses.has(key) and not siege.neighbours.poses[key].active,"motion and attacks take immediate precedence "+key)
	crowd.actors.siege_1.moving=false
	c.public.five_day.world.actors=actors
	crowd.tv.cinema.finder.street=false
	await seek(164.)
	check(siege.neighbours.poses.is_empty(),"indoor camera releases every modifier")
	crowd.tv.cinema.finder.street=true
	var resumed=await seek(165.)
	for key in PLACES: check(resumed[key].wrist.origin.distance_to(held[key].wrist.origin)<.001,"re-entry holds instead of replaying "+key)
	lens.free()
	check(siege.neighbours.poses.is_empty(),"leaving the tree releases the shot")
	view.free()
	if failures==0: print("PASS street_hesitation: 3 fitted neighbours")
	quit(int(failures!=0))
