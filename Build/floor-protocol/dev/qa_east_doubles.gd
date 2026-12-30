extends SceneTree
## Compare all 42 pre-fitted performances to the live retargeter at the
## same phase. Run with --photos and FLOOR_PROTOCOL_QA_DIR for matched
## dress rehearsals; the regular supper route checks entrance and release.
const Crowd=preload("res://scripts/campaign/east_arrivals.gd")
const Staff=preload("res://scripts/staff_avatar.gd")
const Street=Crowd.Street
var checks=0
var failed=0
var worst=0.
var poses=0
var view: SubViewport
var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")

func check(ok: bool,what: String) -> bool:
	checks+=1
	if not ok:
		failed+=1
		printerr("FAIL ",what)
	return ok

func _initialize(): call_deferred("run")

func stage():
	view=SubViewport.new()
	view.own_world_3d=true
	view.size=Vector2i(1440,704)
	view.msaa_3d=Viewport.MSAA_4X
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var lens=Camera3D.new()
	lens.position=Vector3(0,1.03,3.45)
	lens.projection=Camera3D.PROJECTION_ORTHOGONAL
	lens.size=2.24
	var env=Environment.new()
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("dae6ff")
	env.ambient_light_energy=.57
	lens.environment=env
	view.add_child(lens)
	var key=DirectionalLight3D.new()
	key.rotation_degrees=Vector3(-31,-38,0)
	key.light_energy=1.45
	view.add_child(key)
	var rim=DirectionalLight3D.new()
	rim.rotation_degrees=Vector3(-12,139,0)
	rim.light_energy=1.9
	rim.light_color=Color("acd6fb")
	view.add_child(rim)

func pose(row,ref_actor,dressed):
	var code=row[0]
	var left=ref_actor.skeleton
	var right=dressed.skeleton
	if not check(left.get_bone_count()==right.get_bone_count() and absf(ref_actor.run_metres-dressed.run_metres)<.0001,code+" rig and stride"):
		return
	var ref_mesh=ref_actor.detailed_face.mesh
	var copy=dressed.detailed_face.mesh
	if not check(copy.get_surface_count()==ref_mesh.get_surface_count(),code+" costume parts"): return
	for k in copy.get_surface_count():
		var label=ref_mesh.surface_get_name(k)
		var original=ref_mesh.surface_get_array_len(k)
		var count=copy.surface_get_array_len(k)
		var fitted=count>0 and count<original if label in ["portrait","hair"] else count==original
		check(fitted and label==copy.surface_get_name(k),code+" "+label)
	var glance=row[1]==Street.VEER
	check(right.has_node("ShoulderCheck")==glance,code+" glance")
	if glance: check(right.get_node("ShoulderCheck").joints==left.get_node("ShoulderCheck").joints,code+" glance bones")
	for body in [ref_actor,dressed]:
		body.animation.play("motion/run")
		body.rotation.y+=.51 if int(code.length())%2 else -.91
	for t in [0.,.33,.67,row[3]]:
		for body in [ref_actor,dressed]:
			body.animation.seek(t*row[1].period,true)
		var peak=0.
		for i in left.get_bone_count():
			var a=left.global_transform*left.get_bone_global_pose(i)
			var b=right.global_transform*right.get_bone_global_pose(i)
			peak=maxf(peak,a.origin.distance_to(b.origin))
		check(peak<.0005,code+" phase "+str(t)+" max mm "+str(peak*1000.))
		worst=maxf(worst,peak)
		poses+=1

func plates(sheet: int,sets: Array):
	var original: Image
	for take in 2:
		for duo in sets:
			duo[0].visible=take==0
			duo[1].visible=take==1
		for frame in 4: await RenderingServer.frame_post_draw
		var shot=view.get_texture().get_image()
		var file="runners-%02d-%s.webp"%[sheet,"cast" if take==0 else "street"]
		check(shot.save_webp(folder.path_join(file),true,.95)==OK,file)
		if take==0: original=shot
		else: print("RUNNER_PLATE ",sheet," ",JSON.stringify(original.compute_image_metrics(shot,true)))

func run():
	var photos="--photos" in OS.get_cmdline_user_args()
	if photos and (folder.is_empty() or DisplayServer.get_name()=="headless"):
		printerr("Set FLOOR_PROTOCOL_QA_DIR and use a graphical renderer for --photos")
		quit(2)
		return
	stage()
	var sets=[]
	var queued: Array[String]=[]
	Crowd.queue_arrivals(queued)
	for i in Crowd.GROUPS.size():
		var row=Crowd.GROUPS[i]
		var path=Crowd.costume(row[0])
		if not check(queued.count(path)==1 and ResourceLoader.exists(path),path): continue
		for dep in ResourceLoader.get_dependencies(path):
			check(not dep.ends_with(".fbx") and not dep.ends_with("/"+row[0]+".res"),"independent "+path+" "+dep)
		var dressed=load(path).instantiate()
		view.add_child(dressed)
		if not check(dressed.animation!=null and dressed.skeleton!=null and dressed.detailed_face!=null and dressed.animation.has_animation("motion/run"),row[0]+" fitted set"):
			dressed.free()
			continue
		var actor=Staff.new()
		view.add_child(actor)
		actor.build_double(Street.CAST+row[0])
		if not actor.detailed_face: actor.install_detail(true)
		Street.dress(actor,{"take":row[1],"height":row[2],"phase":row[3]})
		actor.position.x=(i%4-1.5)*1.035
		dressed.position=actor.position
		pose(row,actor,dressed)
		sets.append([actor,dressed])
		if sets.size()==4 or i==Crowd.GROUPS.size()-1:
			if photos: await plates(int(i/4),sets)
			for pair in sets:
				for body in pair: body.free()
			sets.clear()
			await process_frame
	check(poses==4*Crowd.GROUPS.size(),"matched every pose")
	view.free()
	for frame in 4: await process_frame
	print("EAST_WARDROBE ",checks," failures=",failed," poses=",poses," worst_mm=",worst*1000.)
	quit(0 if failed==0 else 1)
