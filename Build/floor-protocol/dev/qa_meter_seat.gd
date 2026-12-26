extends "res://dev/qa_equipment_binding.gd"
## Original Skin vertices in millimetres, at skeleton_updated, not restored
## bind transforms or the actor's wrist pivot. The PSX cast shares neither
## a thumb hierarchy nor a uniform palm depth.
var measured={}

static func imprint(equipment) -> Dictionary:
	var holder=equipment.items.detector
	var inverse=holder.global_transform.affine_inverse()
	var skin=equipment.rig
	var samples_mm=[]
	var poses={}
	var clearance=INF
	var through=0
	var over=0
	for row in equipment.well_palm_surfaces:
		var basis=inverse*row.source.get_ref().global_transform
		for vertex in row.vertices:
			var local=Vector3.ZERO
			var weight=0.
			var bone=0
			for part in vertex:
				if not poses.has(part[0]): poses[part[0]]=skin.get_bone_global_pose(part[0])
				local+=(poses[part[0]]*part[1])*part[2]
				if part[2]>weight:
					weight=part[2]
					bone=part[0]
			var at=(basis*local)*1000.
			if "--surfaces" in OS.get_cmdline_user_args():
				samples_mm.append([snappedf(at.x,.1),snappedf(at.y,.1),snappedf(at.z,.1),bone])
			if absf(at.x)<33. and at.z< -34. and at.z> -101. and at.y>1.: through+=1
			if absf(at.x)<24. and at.z> -33. and at.z<31. and at.y>18. and at.y<22.: over+=1
			if absf(at.x)<25. and at.z> -33. and at.z<55.: clearance=minf(clearance,absf(at.y))
	var grip=equipment.grip_pose
	return {"skin":equipment.actor.appearance,"type":grip.Hand.keys()[grip.hand_type],"thumb":grip.thumb,"hinges":grip.digits.size(),"reach":snappedf(grip.reach*1000.,.1),"heel_mm":snappedf(clearance,.1),"hood":through,"face":over,"points":samples_mm}

func observe(equipment):
	if not measured.is_empty() or equipment.current_item!="detector" or not equipment.items.has("detector"): return
	super.observe(equipment)
	if observed.get("key","")=="detector": measured=imprint(equipment)

func run():
	output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if output.is_empty(): quit(2); return
	DirAccess.make_dir_recursive_absolute(output)
	camera=Camera3D.new(); root.add_child(camera); camera.current=true
	var env=WorldEnvironment.new(); env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR; env.environment.background_color=Color("30373b")
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color=Color.WHITE
	env.environment.ambient_light_energy=.63; root.add_child(env)
	var light=DirectionalLight3D.new(); root.add_child(light); light.rotation_degrees=Vector3(-60,-30,0)
	for skin in SKINS:
		var player=PlayerStub.new(); root.add_child(player); player.position=Vector3(4,0,7)
		var avatar=preload("res://scripts/staff_avatar.gd").new(); player.add_child(avatar); player.avatar=avatar
		avatar.build(false,3,skin); avatar.set_process(false); avatar.animation.pause()
		var equipment=preload("res://scripts/actor_equipment.gd").new(); avatar.skeleton.add_child(equipment); equipment.build(player,avatar.skeleton)
		avatar.skeleton.skeleton_updated.connect(observe.bind(equipment))
		player.hold("detector")
		for pose in [["idle",0.],["run",.4]]:
			measured={}
			avatar.animation.play("motion/"+pose[0]); avatar.animation.pause(); avatar.animation.seek(pose[1],true); avatar.animation.advance(0)
			await settle()
			var label=skin+" "+pose[0]
			check(not measured.is_empty(),label+" final skin available")
			if measured.is_empty(): continue
			var points=measured.points
			measured.erase("points")
			measured.pose=pose[0]
			print("GAUGE ",JSON.stringify(measured))
			samples.append(measured)
			check(observed.distance<.025 and measured.heel_mm<2.5,label+" reader sits on palm")
			check(measured.hood==0 and measured.face==0,label+" thumb clears dial and neck")
			if pose[0]=="idle":
				if not points.is_empty():
					FileAccess.open(output.path_join(skin.get_file()+".json"),FileAccess.WRITE).store_string(JSON.stringify(points))
				var item=equipment.items.detector
				camera.fov=38.; camera.near=.01; camera.global_position=item.to_global(Vector3(-.19,.29,.088))
				camera.look_at(item.global_position,-item.global_basis.z)
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_webp(output.path_join(skin.get_file()+".webp"),false,.95)
		player.free()
		await process_frame
	FileAccess.open(output.path_join("grips.json"),FileAccess.WRITE).store_string(JSON.stringify(samples,"  "))
	print("GAUGES_COMPLETE checks=",checks.size()," samples=",samples.size()," failures=",failures.size())
	quit(0 if failures.is_empty() else 1)
