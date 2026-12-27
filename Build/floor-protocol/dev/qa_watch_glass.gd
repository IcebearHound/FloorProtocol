extends SceneTree
## Pose and skin-space regression for the corridor watcher. The optional
## rendered contact sheet uses the same character, not an export-only proxy.
const Avatar=preload("res://scripts/staff_avatar.gd")
const Watch=preload("res://scripts/watch_glass.gd")
var failures=0

func expect(ok: bool,label: String):
	if not ok:
		print("GRIP_FAIL ",label)
		failures+=1

# Raycast the deformed right hand, not its rest AABB. Sample the two
# opposing skin walls across the actual wooden section at its midpoint.
func channel(body,rig,origin: Vector3,direction: Vector3) -> Vector2:
	var best=Vector2(INF,INF)
	var poses=[]
	for i in body.skin.get_bind_count():
		var bone=body.skin.get_bind_bone(i)
		if bone<0: bone=rig.find_bone(body.skin.get_bind_name(i))
		poses.append(rig.global_transform*rig.get_bone_global_pose(bone)*body.skin.get_bind_pose(i))
	for n in body.mesh.get_surface_count():
		var a=body.mesh.surface_get_arrays(n)
		var vv=a[Mesh.ARRAY_VERTEX]; var index=a[Mesh.ARRAY_INDEX]
		var bones=a[Mesh.ARRAY_BONES]; var weights=a[Mesh.ARRAY_WEIGHTS]
		var stride=int(bones.size()/vv.size())
		var points=PackedVector3Array()
		for i in vv.size():
			var v=Vector3.ZERO
			for k in stride:
				var j=stride*i+k
				if weights[j]>.00001: v+=(poses[bones[j]]*vv[i])*weights[j]
			points.append(v)
		for i in range(0,index.size(),3):
			for side in 2:
				var hit=Geometry3D.ray_intersects_triangle(origin,direction*(1. if side==0 else -1.),points[index[i]],points[index[i+1]],points[index[i+2]])
				if hit!=null: best[side]=minf(best[side],origin.distance_to(hit))
	return best

func _initialize():
	call_deferred("measure")

func measure():
	var actor=Avatar.new()
	root.add_child(actor)
	actor.build(true,3,Watch.KEY)
	actor.set_process(false)
	var model=actor.model
	var clips=actor.animation
	var weapon=actor.weapon
	clips.speed_scale=0.
	var rig=weapon.rig
	var prop=weapon.get_child(0)
	var body=model.find_child("Cube_008",true,false)
	var lens=model.find_child("ReverseGlass",true,false)
	var free_hand=false
	expect(is_instance_valid(lens) and lens.get_parent().bone_name=="mixamorig_Head","viewer follows the head")
	for child in model.find_children("*","MeshInstance3D",true,false):
		if child.name=="Cylinder": free_hand=not child.visible
	expect(free_hand,"left hand is free")
	expect(body.mesh.get_surface_count()==4 and body.get_active_material(0) is ShaderMaterial,"fitted hood and coat")
	var previous=Vector3.INF
	var total=0
	var max_slip=0.
	var max_tip=0.
	var max_anchor=0.
	for action in ["idle","walk","run","attack","kill_grab","kill_rake","kill_slam"]:
		clips.play("motion/"+action,0)
		for t in [0.,.12,.37,.78,1.43,2.1]:
			clips.seek(minf(t,clips.current_animation_length-.001),true)
			# BoneAttachment3D consumes the deferred skeleton update at frame end.
			await process_frame
			weapon.sync()
			if is_instance_valid(lens):
				var head=rig.global_transform*rig.get_bone_global_pose(lens.get_parent().bone_idx)
				var expected=head.origin+head.basis.orthonormalized()*Vector3(0,.233,.222)
				expect(lens.global_position.distance_to(expected)<.001,"lens socket follows "+action)
			var wrist=rig.global_transform*rig.get_bone_global_pose(weapon.hand)
			var grip=prop.global_transform*Vector3(-.0026,.0163,0)
			var local=wrist.basis.orthonormalized().inverse()*(grip-wrist.origin)
			if previous==Vector3.INF:
				previous=local
				var gaps=channel(body,rig,grip,prop.global_basis.z.normalized())
				print("GRIP_CHANNEL wrist_mm=",local*1000.," gap_mm=",gaps*1000.," handle_half_mm=",prop.global_basis.z.length()*18.26)
				expect(gaps.x>.008 and gaps.y>.008 and gaps.x<.03 and gaps.y<.03,"inside curled fist")
				expect(prop.global_basis.y.normalized().y<-.55,"reverse grip hangs down")
			max_slip=maxf(max_slip,local.distance_to(previous))
			max_anchor=maxf(max_anchor,wrist.origin.distance_to(weapon.global_position))
			var tip=prop.global_transform*Vector3(0,.3526,0)
			max_tip=maxf(max_tip,tip.distance_to(weapon.tip()))
			if action=="kill_grab" and t in [.12,.78,1.43]:
				weapon.execution_time(t)
				max_tip=maxf(max_tip,tip.distance_to(weapon.particles.global_position))
				print("GRIP_STRIKE ",t," axis=",prop.global_basis.y.normalized())
				expect(prop.global_basis.y.normalized().z>.65,"grab reaches forward")
			total+=1
	expect(weapon.burst_count==3,"three unchanged strikes")
	expect(max_anchor<.0001 and max_slip<.0001 and max_tip<.0001,"attachment and blade tip")
	if DisplayServer.get_name()!="headless" and OS.has_environment("FLOOR_PROTOCOL_QA_DIR"):
		weapon.particles.hide()
		await pictures(actor)
	print("GRIP_DONE samples=",total," anchor_mm=",max_anchor*1000.," slip_mm=",max_slip*1000.," tip_mm=",max_tip*1000.," failures=",failures)

	actor.free()
	await process_frame
	quit(0 if failures==0 else 1)

func pictures(actor):
	var stage=Node3D.new()
	root.add_child(stage)
	var view=Camera3D.new()
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("242426")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("a4bdcc"); env.ambient_light_energy=.42
	view.environment=env
	stage.add_child(view); view.make_current()
	for item in [[Vector3(-1.3,2.74,1.88),Color("fff0d8"),4.4],[Vector3(1.24,2.17,-1.53),Color("89d6ff"),4.8]]:
		var bulb=OmniLight3D.new()
		stage.add_child(bulb); bulb.position=item[0]; bulb.light_color=item[1]; bulb.light_energy=item[2]; bulb.omni_range=6.
	var poses=[
		["whole","idle",.52,Vector3(.05,1.41,2.62),Vector3(.02,1.04,-.34),47.],
		["side","walk",.25,Vector3(1.43,1.6,1.),Vector3(0,1.44,-.26),43.],
		["close","idle",.54,Vector3(-.1,1.7,.93),Vector3(-.03,1.71,-.3),35.],
		["lunge","kill_grab",.78,Vector3(-.53,1.7,1.42),Vector3(0,1.45,-.21),52.]]
	for pose in poses:
		actor.animation.play("motion/"+pose[1],0.)
		actor.animation.seek(pose[2],true)
		actor.animation.pause()
		await process_frame
		view.position=pose[3]; view.look_at(pose[4]); view.fov=pose[5]
		for frame in 3: await RenderingServer.frame_post_draw
		var image=root.get_texture().get_image()
		if pose[0]=="close":
			# A raw FBX box put the skinned body below the frustum and left
			# only a floating lens. Sample the center of the bib below it.
			var bg=image.get_pixel(0,0)
			var visible=0
			var size=Vector2(image.get_size())
			for i in 12:
				var point=Vector2i(size*Vector2(.45+.01*i,.86))
				var color=image.get_pixelv(point)
				if absf(color.r-bg.r)+absf(color.g-bg.g)+absf(color.b-bg.b)>.045: visible+=1
			expect(visible>=8,"canvas hood stays on screen at arm's length")
		var error=image.save_webp(OS.get_environment("FLOOR_PROTOCOL_QA_DIR")+"/"+pose[0]+".webp",true,.94)
		expect(error==OK,"record "+pose[0])
	stage.free()
