extends SceneTree
## Run with the project renderer. Exercise both actor entry points, a real
## wardrobe cycle and simultaneous expressions on a shared character mesh.
## --hair-study only: full-resolution black / silver / brown comb comparison.
const Staff=preload("res://scripts/staff_avatar.gd")
const Residents=preload("res://scripts/campaign/residential_cast.gd")
const Cast=preload("res://scripts/cast.gd")
const Face=preload("res://scripts/campaign/five_day_face_motion.gd")
var failures=[]
var view: SubViewport
var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")

func check(ok: bool,label: String):
	if not ok: failures.append(label); push_error(label)

func _initialize(): call_deferred("run")

func photograph(label: String,lossy: bool=true):
	for i in 4: await RenderingServer.frame_post_draw
	if folder!="":
		var img=view.get_texture().get_image()
		check(img.save_webp(folder.path_join(label+".webp"),lossy,.96)==OK,"saving "+label)

func hair_study(camera: Camera3D):
	# One frame, one pair of lights and the same mm per pixel across
	# the three imported heads. No MSAA to conceal broken hair tips.
	view.msaa_3d=Viewport.MSAA_DISABLED
	view.size=Vector2i(2160,800)
	camera.size=.32
	camera.position=Vector3(0.,1.65,1.13)
	var heads=[]
	var ward=load("res://scripts/campaign/clinic_handover.gd")
	for key in [Residents.SKINS[2],Residents.SKINS[0],ward.SKIN]:
		var actor=Staff.new()
		view.add_child(actor)
		actor.build_double(key)
		var face: MeshInstance3D=actor.detailed_face
		if not face:
			check(false,"missing portrait "+key)
			continue
		var slot=face.mesh.surface_find_by_name("hair")
		var comb=face.get_active_material(slot) as ShaderMaterial if slot>=0 else null
		check(comb and comb.shader==preload("res://shaders/cast_hair.gdshader"),"fitted comb "+key)
		var rig: Skeleton3D=actor.skeleton
		for i in rig.get_bone_count():
			if actor.Motion.tag(rig.get_bone_name(i))!="head": continue
			var rest=rig.get_bone_global_pose(i)
			var mouth: Transform3D=face.mesh.get_meta(&"lip_socket")
			var centre=rig.global_transform*rest*mouth*Vector3(0.,.091,-.082)
			actor.position+=Vector3((heads.size()-1)*.284,1.65,0.)-centre
			heads.append([rig,i,rest])
			break
	check(heads.size()==3,"three fitted heads")
	for shot in [["front",0.,0.],["side",.79,0.],["down",.08,.56],["step",.095,.575],["range",.08,.56]]:
		if shot[0]=="range":
			view.size=Vector2i(1440,640)
			camera.size=.59
		var turn=Basis.from_euler(Vector3(shot[2],shot[1],0.))
		for item in heads:
			var rig: Skeleton3D=item[0]
			var rest: Transform3D=item[2]
			var pose=Transform3D(rig.global_basis.inverse()*turn*rig.global_basis*rest.basis,rest.origin)
			rig.set_bone_global_pose(item[1],pose)
		await photograph("groom-"+shot[0],false)

func check_mouth(actor):
	var face=Face.new(); actor.add_child(face); face.set_process(false); face.bind(actor)
	var contact=preload("res://scripts/actor_equipment.gd").new()
	contact.actor=actor; contact.rig=actor.skeleton
	for yaw in [0.,1.15]:
		actor.rotation.y=yaw
		face.follow_lips(actor)
		var held=contact.pizza_mouth()
		check(face.head_bone>=0 and held.get("source")=="articulated_skin_lip_seam","live lip anchor "+actor.appearance)
		check(held.get("point",Vector3.ZERO).distance_to(face.global_transform*Vector3(0,0,.008))<.001,"food follows lips "+actor.appearance)
	actor.rotation.y=0.
	contact.free()
	face.free()

func conversation(actor,other,camera):
	var saved=camera.transform
	var yaw=actor.rotation.y
	var face=actor.detailed_face
	actor.begin_dialogue(camera)
	var pose=actor.conversation_pose
	check(is_instance_valid(pose),"conversation follows the detailed skeleton")
	if not is_instance_valid(pose):
		actor.end_dialogue()
		return
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	actor.begin_dialogue(camera)
	check(actor.conversation_pose==pose,"repeated captions keep one modifier")
	actor.clock+=.63
	var focus=actor.global_position+Vector3.UP*1.60
	var low=Vector4.ZERO
	for height in [-.79,.79]:
		camera.position=saved.origin+Vector3.UP*height
		camera.look_at(focus)
		await photograph("listening-low" if height<0 else "listening-high")
		var cue=face.get_instance_shader_parameter(&"attention")
		check(cue is Vector4 and cue.w>0.,"close binocular gaze")
		if height<0: low=cue
		else: check(cue.y>low.y,"eyes compensate for the final neck and head pose")
	check(other.detailed_face.get_instance_shader_parameter(&"attention")==Vector4.ZERO,"same costume, independent gaze")
	camera.transform=saved
	pose.voiced(); actor.clock+=.22
	await photograph("speaking-accent")
	check(face.get_instance_shader_parameter(&"attention").z>.9,"one stress after silence")
	actor.locomotion="offer"
	var service=Vector4(.61,-.32,.1,.2)
	face.set_instance_shader_parameter(&"offer",service)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	check(face.get_instance_shader_parameter(&"attention")==Vector4.ZERO,"contact suspends conversation")
	actor.end_dialogue()
	check(face.get_instance_shader_parameter(&"offer")==service and is_equal_approx(actor.rotation.y,yaw),"release restores yaw and preserves the worker's target")
	face.set_instance_shader_parameter(&"offer",Vector4.ZERO)
	actor.locomotion="idle"

func run():
	if DisplayServer.get_name()=="headless": quit(1); return
	root.unfocusable=true; root.position=Vector2i(-32000,-32000)
	if folder!="": DirAccess.make_dir_recursive_absolute(folder)
	view=SubViewport.new(); view.own_world_3d=true; view.size=Vector2i(1440,640)
	view.msaa_3d=Viewport.MSAA_4X; view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var camera=Camera3D.new(); view.add_child(camera)
	camera.position=Vector3(0,1.605,1.9); camera.projection=Camera3D.PROJECTION_ORTHOGONAL; camera.size=.56
	var env=Environment.new(); env.background_mode=Environment.BG_COLOR; env.background_color=Color("263137")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color=Color("dae6ff"); env.ambient_light_energy=.57
	camera.environment=env
	var light=DirectionalLight3D.new(); light.rotation_degrees=Vector3(-31,-38,0); light.light_energy=1.45; view.add_child(light)
	var rim=DirectionalLight3D.new(); rim.rotation_degrees=Vector3(-12,139,0); rim.light_energy=1.9; rim.light_color=Color("acd6fb"); view.add_child(rim)
	if "--hair-study" in OS.get_cmdline_user_args():
		if folder.is_empty(): check(false,"set FLOOR_PROTOCOL_QA_DIR for hair portraits")
		else: await hair_study(camera)
		view.free()
		print("CAST_HAIR_OK" if failures.is_empty() else str(failures))
		quit(0 if failures.is_empty() else 1)
		return
	var count=0
	var entries=Cast.employees()
	for entry in entries:
		var path="res://assets/cast_detail/"+entry.key.get_file().trim_prefix("Character_")+".res"
		var mesh=load(path) as ArrayMesh
		check(mesh!=null,entry.key)
		if not mesh: continue
		var data=mesh.surface_get_arrays(0)
		check(data[Mesh.ARRAY_VERTEX].size()>3000 and data[Mesh.ARRAY_WEIGHTS].size()==8*data[Mesh.ARRAY_VERTEX].size(),"skinned detail "+entry.key)
		if mesh.surface_get_material(0) is ShaderMaterial:
			count+=1
			var slot=mesh.surface_find_by_name("portrait")
			check(slot>0 and mesh.has_meta("lip_socket"),"articulated portrait "+entry.key)
			if slot<0: continue
			var skin=mesh.surface_get_arrays(slot)
			var n=skin[Mesh.ARRAY_VERTEX].size()
			check(n>17000 and skin[Mesh.ARRAY_WEIGHTS].size()==8*n,"anatomical skin "+entry.key)
			check(skin[Mesh.ARRAY_CUSTOM0]!=null and skin[Mesh.ARRAY_CUSTOM0].size()==4*n,"lid and lip motion "+entry.key)
			check(mesh.surface_get_material(slot).get_shader_parameter("plate")!=null,"missing face plate "+entry.key)
			var fabric=mesh.surface_get_material(0)
			check(mesh.surface_get_name(0)=="garment" and fabric.get_shader_parameter("atlas")!=null,"outfit "+entry.key)
			if fabric.get_shader_parameter("style")>=0:
				check(fabric.get_shader_parameter("tailoring")!=null,"tailored skin "+entry.key)
			var masked=entry.key.get_file() in ["Character_21_Police","Character_22_Police"]
			check(mesh.surface_find_by_name("hood" if masked else "hair")>slot or entry.key.ends_with("Character_13"),"head covering "+entry.key)
			var hand_vertices=0
			for p in data[Mesh.ARRAY_TEX_UV2]:
				if p.y<0.: hand_vertices+=1
			check(hand_vertices>1000,"fitted hands "+entry.key)
			if entry.key.get_file() in ["Character_07","Character_08","Character_09"]:
				var worker=MeshInstance3D.new()
				worker.mesh=mesh
				preload("res://scripts/campaign/palm_relief.gd").fit_worker(worker)
				var fit=worker.get_instance_shader_parameter(&"counter_cut")
				var span=preload("res://scripts/torch_palm.gd").right_palm(data)
				check(fit is Vector4 and span.x>0 and int(fit.w)==span.x,"worker wrist chart "+entry.key)
				worker.free()
			var arm=data.duplicate()
			preload("res://scripts/campaign/palm_relief.gd").mark(mesh,0,arm)
			var painted=arm[Mesh.ARRAY_COLOR]
			var original=data[Mesh.ARRAY_COLOR]
			var backs=[0,0]; var pads=[0,0]; var nails=[0,0]; var changed=0
			var mid=mesh.get_aabb().get_center().y
			for i in painted.size():
				if data[Mesh.ARRAY_TEX_UV2][i].y>=0:
					if painted[i]!=original[i]: changed+=1
					continue
				var hand=int(data[Mesh.ARRAY_VERTEX][i].y>mid)
				if original[i].r>.02 or original[i].a!=painted[i].a: changed+=1
				if painted[i].r>.8:
					backs[hand]+=1
					if painted[i].a>.85: nails[hand]+=1
				elif painted[i].r>.05 and painted[i].r<.25: pads[hand]+=1
			check(changed==0,"unchanged wardrobe and nail beds "+entry.key)
			check(backs.min()>60 and pads.min()>60 and nails.min()>20,"dorsal surfaces "+entry.key+str([backs,pads,nails]))
	check(count==81 and entries.size()==81,"cast coverage")
	# The stored scenes predate current casting. Use the real director to
	# reconcile each appearance and attach its dialogue area before rendering.
	var director=preload("res://scripts/campaign/chapter_director.gd").new()
	director.game={"cast":Cast}
	director.map=Node3D.new(); view.add_child(director.map)
	director.create_npc("home")
	for actor in director.map.get_children(): actor.hide()
	for row in 2:
		var group=[]
		for col in 3:
			var i=row*3+col
			var actor=director.targets["neighbor_"+str(i)].get_parent()
			actor.position=Vector3((col-1)*.425,0,0); actor.rotation=Vector3.ZERO; actor.show()
			actor.set_process(false); actor.animation.seek(0,true); actor.animation.pause()
			check(actor.detailed_face!=null and actor.appearance==Residents.SKINS[i],"packed resident "+str(i))
			check_mouth(actor)
			group.append(actor)
		await photograph("residents-"+str(row))
		for actor in group: actor.rotation_degrees.y=85
		await photograph("profile-"+str(row))
		for actor in group:
			actor.rotation_degrees.y=48
			actor.animation.play("motion/walk"); actor.animation.seek(.23,true); actor.animation.pause()
		await photograph("walk-"+str(row))
		for actor in group: actor.hide()
	director.map.free(); director.free()
	var wardrobe=preload("res://scripts/campaign/wardrobe.gd").new()
	var actors=[]
	var faces=[]
	for i in 3:
		var actor=Staff.new(); view.add_child(actor); actor.build(false,3,Residents.SKINS[1])
		actor.position.x=(i-1)*.425; actor.set_process(false); actor.animation.pause()
		actors.append(actor)
		var face=Face.new(); actor.add_child(face); face.set_process(false); face.bind(actor)
		face.expression="silent" if i==2 else "smile"; face.shape(0. if i==0 else 1.)
		faces.append(face)
		wardrobe.apply_outfit({"avatar":actor,"home_outfit":i})
		var slot=actor.detailed_face.mesh.surface_find_by_name("portrait")
		check(actor.detailed_face.get_active_material(slot).get_shader_parameter("plate")!=null,"wardrobe preserves face")
		check(actor.detailed_face.get_instance_shader_parameter("expression")==[0.,1.,-1.][i],"isolated expression "+str(i))
	await photograph("expressions")
	var doctor=actors[0]
	doctor.clock=doctor.blink_at+.08
	doctor.animate_eyes()
	check(doctor.detailed_face.get_instance_shader_parameter("blink")==1. and actors[1].blink_amount==0.,"independent blink")
	await photograph("blink")
	doctor.clock+=.2
	doctor.animate_eyes()
	check(doctor.detailed_face.get_instance_shader_parameter("blink")==0.,"reopen eyes")
	doctor.locomotion="sleep"; doctor.animate_eyes()
	check(doctor.blink_amount==1. and actors[1].blink_amount==0.,"eyes closed while asleep")
	doctor.locomotion="idle"; doctor.animate_eyes()
	check(doctor.blink_amount==0.,"awake after sleep")
	doctor.glance_at=doctor.clock; doctor.animate_eyes()
	var before=doctor.glance_from
	doctor.clock+=.039; doctor.animate_eyes()
	check(doctor.detailed_face.get_instance_shader_parameter(&"glance").is_equal_approx(before.lerp(doctor.glance_goal,.5)),"intermediate saccade")
	doctor.clock+=.05; doctor.animate_eyes()
	check(doctor.detailed_face.get_instance_shader_parameter(&"glance").is_equal_approx(doctor.glance_goal),"stable fixation")
	await conversation(doctor,actors[1],camera)
	for i in 3:
		faces[i].free()
		check(actors[i].detailed_face.get_instance_shader_parameter("expression")==0.,"expression cleared")
		wardrobe.apply_outfit({"avatar":actors[i],"home_outfit":0})
		check(actors[i].detailed_face.mesh==actors[0].detailed_face.mesh,"restore shared skin")
	actors[1].change_appearance("cast/psx/Character_24_Female_Doctor")
	wardrobe.apply_outfit({"avatar":actors[1],"home_outfit":1})
	check(actors[1].detailed_face.get_active_material(1) is StandardMaterial3D,"glasses survive change")
	actors[0].change_appearance("cast/psx/Character_05")
	check(actors[0].detailed_face!=null and actors[0].detailed_face.mesh.surface_find_by_name("portrait")>0,"registry skin")
	await photograph("change")
	actors[0].change_appearance("characters/employee")
	check(actors[0].detailed_face==null and actors[0].model.find_children("*","MeshInstance3D",true,false)[0].get_active_material(0)!=null,"non-registry skin")
	view.free()
	print("CAST_DETAIL employees=",entries.size()," faces=",count," failures=",failures)
	quit(0 if failures.is_empty() else 1)
