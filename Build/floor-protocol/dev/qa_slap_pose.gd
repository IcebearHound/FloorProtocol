extends "res://dev/qa_team_slap.gd"
## Observe original Skin in skeleton_updated, before Godot restores locomotion.
const Cast=preload("res://scripts/cast.gd")
const Uniform=preload("res://scripts/staff_avatar.gd")
const Equipment=preload("res://scripts/actor_equipment.gd")
const SKINS=["cast/psx/Character_17_Female_Police","cast/psx/Character_Male_34","characters/employee","cast/psx/Character_23_Female_Doctor"]
var seen={}
var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
var palm
var lens: Camera3D
var worst=0.

func resident(id: int,skin: String,distance: float):
	var p=add_player(id,Vector3(0,0,distance))
	p.yaw=0. if id==2 else PI; p.face_yaw(p.yaw)
	p.avatar=Uniform.new(); p.add_child(p.avatar); p.avatar.rotation.y=PI
	p.avatar.build(false,3,skin); p.avatar.set_process(false)
	# A normal headless server omits the portrait. Exercise the player
	# mesh and its independent hand skin even on a machine without a GPU.
	if DisplayServer.get_name()=="headless" and not OS.get_cmdline_user_args().has("--base-skins"):
		p.avatar.install_detail(true)
	p.avatar.animation.play("motion/idle"); p.avatar.animation.pause()
	p.avatar.animation.seek(.25,true); p.avatar.animation.advance(0.)
	p.equipment=Equipment.new()
	p.avatar.skeleton.add_child(p.equipment)
	p.equipment.build(p,p.avatar.skeleton)
	p.avatar.skeleton.skeleton_updated.connect(observe.bind(p.equipment))
	if id==2:
		p.inventory.equipped="flashlight"; p.held_item.current="flashlight"
	return p

func observe(e):
	var id=e.player.peer_id
	if id==2:
		var hand=e.world_pose(e.chains.left.hand)
		# A flexing wrist can change which triangle the grip fitter would
		# select next. Measure the nearest real skinned contact this frame.
		var tip=hand.origin
		var goal=palm.cheek()
		for offset in e.palm_points("left",Basis.IDENTITY):
			var vertex=hand.origin+offset
			if vertex.distance_squared_to(goal)<tip.distance_squared_to(goal): tip=vertex
		var light=e.flashlight_pose
		seen[id]={"hand":tip,"skin":not e.palms.left.skin.is_empty(),"seat":light.get("source","")=="skeleton_updated" and light.grip_world.origin.distance_to(light.vertex)<.002}
	else:
		var idx=e.pizza_face_cache.get("bone",-1)
		if idx>=0: seen[id]=e.world_pose(idx).basis.orthonormalized()

func sample_pose(t: float,label: String=""):
	palm.release=t
	seen.clear()
	await process_frame; await process_frame; await process_frame
	if not label.is_empty() and DisplayServer.get_name()!="headless" and not folder.is_empty():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join("palm-"+label+".png"))

func run():
	var room=Room.new(); root.add_child(room)
	room.campaign=c; c.game=room; c.survival.c=c; c.furniture.c=c
	c.model.begin_five_day(7); c.model.data.five_day.world={"actors":{}}
	c.public=c.model.public_view(); c.enabled=true; c.active=true
	palm=slap.Palm.new(); root.add_child(palm); slap.palm=palm
	palm.wind=.6; palm.hit=true; palm.mine=true; palm.who="同伴"
	lens=Camera3D.new(); root.add_child(lens); lens.position=Vector3(-1.31,1.73,.08)
	lens.look_at(Vector3(0,1.51,.37)); lens.fov=39; lens.current=true
	var light=DirectionalLight3D.new(); root.add_child(light); light.rotation_degrees=Vector3(-40,-30,0); light.light_energy=1.4
	var env=WorldEnvironment.new(); env.environment=Environment.new(); env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color("333940"); env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color.WHITE; env.environment.ambient_light_energy=.5; root.add_child(env)
	var skins=SKINS
	if "--all-skins" in OS.get_cmdline_user_args():
		skins=Cast.employees().map(func(entry): return entry.key)
		skins.append_array(["characters/receptionist","characters/technician","characters/security","characters/employee"])
	for i in skins.size():
		var skin=skins[i]
		var a=resident(2,skin,slap.SLAP_REACH)
		var b=resident(3,skins[(i+1)%skins.size()],0.)
		palm.actor=a; palm.mark=b
		var target=palm.cheek()
		var face=b.equipment.pizza_face_cache
		if face.has("mesh") and face.mesh.has_meta("lip_socket"):
			var mouth=face.mesh.get_meta("lip_socket")
			var point=mouth.affine_inverse()*face.cheek
			check(point.distance_to(Vector3(-.048,.032,-.018))<.016,b.avatar.appearance+" hits the cheek, not hair or ear")
		palm.show()
		await sample_pose(-1., "raised" if i==0 else "")
		if not seen.has(2) or not seen.has(3):
			check(false,skin+" no rendered bones")
			palm.hide(); a.free(); b.free(); continue
		var head=seen[3]
		var raised=seen[2].hand
		await sample_pose(palm.STRIKE,"touch" if i==0 else "")
		var error=seen[2].hand.distance_to(target)
		worst=maxf(worst,error)
		if error>.012: print("PAD ",skin," actual ",seen[2].hand," cheek ",target," gap ",error)
		check(seen[2].skin and error<.015,skin+" cheek contact at full reach")
		check(raised.x<seen[2].hand.x-.22,skin+" actual open-handed swing")
		check(seen[2].seat,skin+" right-hand torch stays seated")
		await sample_pose(palm.STRIKE+.095,"recoil" if i==0 else "")
		check(head.get_rotation_quaternion().angle_to(seen[3].get_rotation_quaternion())>.32,skin+" head reacts")
		check(b.yaw==PI and b.position==Vector3.ZERO,skin+" head turn stays cosmetic")
		palm.hit=false
		await sample_pose(palm.STRIKE+.095)
		check(head.get_rotation_quaternion().angle_to(seen[3].get_rotation_quaternion())<.01,skin+" no flinch on miss")
		# Long, off-centre contact on opposite sides of a shallow step.
		a.position.z=1.22; a.yaw=.45; a.face_yaw(a.yaw)
		b.position.y=.152; b.yaw=PI-.79; b.face_yaw(b.yaw)
		palm.hit=true
		await sample_pose(-1.)
		target=palm.cheek()
		await sample_pose(palm.STRIKE)
		error=seen[2].hand.distance_to(target)
		worst=maxf(worst,error)
		if error>=.015: print("STEP ",skin," contact gap ",error)
		check(error<.015 and seen[2].seat,skin+" reaches up a step without losing the torch")
		palm.hide(); a.free(); b.free()
	palm.free(); room.free(); c.free()
	print("SLAP_POSE ",checks," checks ",failures," failures, max gap m ",worst)
	quit(1 if failures else 0)
