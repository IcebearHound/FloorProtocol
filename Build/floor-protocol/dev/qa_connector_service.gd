extends SceneTree
## Real fitted worker and shelf, isolated from UI and network. Inspect the
## final skinned poses at the two contacts, the latch and the return.
const Bench=preload("res://scripts/campaign/service_router.gd")
const Hands=preload("res://scripts/campaign/service_hands.gd")
const Repair=preload("res://scripts/campaign/five_day_repair_tool.gd")
const Residents=preload("res://scripts/campaign/residential_cast.gd")
var failures=[]
var checks=0
var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
var camera: Camera3D
var view: SubViewport
var worker
var bench
var hands
var cabinet
var skin_gap=INF
var grip_gap=INF

func check(ok: bool,label: String):
	checks+=1; print("PASS " if ok else "FAIL ",label)
	if not ok: failures.append(label)

func _initialize(): call_deferred("run")

func expose(key: String,at: Vector3,target: Vector3,fov: float):
	camera.global_position=bench.to_global(at)
	camera.look_at(bench.to_global(target))
	camera.fov=fov
	for i in 3: await RenderingServer.frame_post_draw
	if folder!="":
		var image=view.get_texture().get_image()
		if image.save_webp(folder.path_join(key+".webp"),true,.95)!=OK: push_error("shot "+key)


func observe():
	if hands.final_pose.is_empty(): return
	grip_gap=bench.tool.to_global(Bench.Crimper.GRIP).distance_to(hands.final_pose.right.origin)
	var wrist=hands.world_pose(hands.chains.right.hand)
	var delta=bench.tool.to_local(wrist.origin)
	skin_gap=INF
	for point in hands.palm_points("right",bench.tool.global_basis):
		var p=point+delta
		if p.x>-.03 or p.x<-.118: continue
		for jaw in bench.tool.arms:
			var q=jaw.transform.affine_inverse()*p
			var sign_=-1. if jaw==bench.tool.arms[0] else 1.
			var y=sign_*(.015-(q.x+.08)*.052)
			skin_gap=minf(skin_gap,Vector2(q.y-y,q.z).length()-.011)

func cue(t: float):
	hands.t=t
	hands.update(false,true,t,cabinet.to_global(Vector3(.476,1.55,.992)))
	hands._process(.6)
	bench.signal_state(false,t>=Hands.CONNECT_AT,t)
	for i in 3: await RenderingServer.frame_post_draw
	print("CONTACT ",t," right/left errors ",hands.chains.right.error,"/",hands.chains.left.error," grip ",grip_gap," nearest rubber ",skin_gap," tool ",bench.tool.position," plug ",bench.plug.position," hips ",bench.to_local(hands.final_pose.hips.origin)," head ",bench.to_local(hands.final_pose.head.origin))

func run():
	preload("res://scripts/sound.gd").ensure_buses()
	root.unfocusable=true; root.position=Vector2i(-32000,-32000)
	view=SubViewport.new(); view.own_world_3d=true
	view.size=Vector2i(1200,880); view.msaa_3d=Viewport.MSAA_4X
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	camera=Camera3D.new(); view.add_child(camera)
	var env=Environment.new(); env.background_mode=Environment.BG_COLOR
	env.background_color=Color("242a2b")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("dae6ff"); env.ambient_light_energy=.48
	camera.environment=env
	var window=DirectionalLight3D.new()
	window.rotation_degrees=Vector3(-33,42,0); window.light_energy=1.53
	view.add_child(window)
	var map=Node3D.new(); view.add_child(map)
	map.position=Vector3(2989.883,.467859,-21.55766)
	var fixtures=Node3D.new(); fixtures.name="Cabinets"; map.add_child(fixtures)
	cabinet=preload("res://scripts/cabinet_rig.gd").new()
	fixtures.add_child(cabinet); cabinet.name=Repair.CABINET
	cabinet.rotation.y=PI*.5; cabinet.opening=1.
	var m=StandardMaterial3D.new(); m.albedo_color=Color("343944")
	cabinet.build(Repair.CABINET,Vector3(1.2,2.,.9),m)
	preload("res://scripts/campaign/residential_finish.gd").network_shelf(map,1)
	bench=Bench.new()
	var source=cabinet.to_global(Vector3(0,.65,-.54))+Vector3(.12,-.13,.10)
	bench.build(cabinet,source)
	var before=preload("res://scripts/campaign/five_day_assets.gd").instantiate("router")
	cabinet.add_child(before); before.position=bench.position
	var old=preload("res://scripts/campaign/five_day_assets.gd").instantiate("pliers")
	cabinet.add_child(old); old.global_position=source
	bench.hide()
	var eye=Vector3(.046,.27,.66)
	await expose("original",eye,Vector3.ZERO,40.)
	bench.show(); old.hide(); before.hide()
	await expose("fault",eye,Vector3.ZERO,40.)
	check(bench.fault.visible and not bench.lamp.visible,"visible WAN fault before the request")
	worker=preload("res://scripts/campaign/five_day_actor.gd").new()
	view.add_child(worker)
	worker.position=cabinet.to_global(Vector3(-.103,-.0216,.7735)); worker.rotation.y=-PI*.5
	worker.build(Residents.SKINS[2])
	var avatar=worker.avatar
	avatar.set_process(false); avatar.animation.pause()
	worker.play_action("tool",3.)
	hands=Hands.new(); hands.attach(avatar,bench); hands.set_process(false)
	check(hands.ready_to_work,"Zhou binds to his original skeleton")
	hands.cache_palms()
	hands.rig.skeleton_updated.connect(observe)
	print("HAND SOURCE ",hands.chains," points ",hands.palms.right.skin.size()," root ",hands.socket[hands.body.hips]," ankle ",hands.socket[hands.chains.right.foot])
	await cue(.22)
	await expose("take",Vector3(.82,.98,1.69),Vector3(-.01,.68,1.23),58.)
	await cue(2.55)
	check(absf(skin_gap)<.004,"opening the pliers retains hand contact")
	await expose("reach",Vector3(.98,.64,1.52),Vector3(0,.15,.61),62.)
	for t in [Hands.CUT_AT,Hands.CRIMP_AT]:
		await cue(t)
		var point=Bench.Crimper.CUT if t==Hands.CUT_AT else Bench.Crimper.DIE
		var target=Vector3(0,0,.043 if t==Hands.CUT_AT else .012)
		var gap=bench.tool.to_global(point).distance_to(bench.plug.to_global(target))
		var pinch=hands.final_pose.left.origin.distance_to(bench.plug.to_global(Vector3(0,0,.077)))
		check(grip_gap<.003 and absf(skin_gap)<.004,"rubber against original skin; final wrist socket, not a body offset")
		check(pinch<.008,"left hand seated on cable boot: %.4f m"%pinch)
		check(gap<.007,"jaws meet the correct section of the lead: %.4f m"%gap)
		check(bench.tool.closure>.99 and hands.final_pose.hips.origin.y-worker.global_position.y<.58,"low stance and jaw pressure together")
		await expose("cut" if t==Hands.CUT_AT else "press",Vector3(.211,.473,.167),Vector3(.018,.164,.48),45.)
	await expose("profile",Vector3(.77,.93,1.31),Vector3(0,.16,.558),63.)
	var previous=bench.tool.global_transform
	for i in 6: await RenderingServer.frame_post_draw
	check(previous.origin.distance_to(bench.tool.global_position)<.003,"frozen clock keeps the original casting in place")
	cabinet.opening=0.
	await cue(Hands.CRIMP_AT)
	check(bench.tool.position.z>.68 and bench.plug.position.distance_to(Bench.REST)<.002 and grip_gap<.003,"closing: withdraw both wrists without releasing the tool")
	cabinet.opening=1.
	await cue(Hands.CRIMP_AT)
	check(bench.tool.global_position.distance_to(previous.origin)<.003,"reopen: resume the exact saved crimp")
	await cue(Hands.CONNECT_AT)
	check(bench.plug.position.distance_to(Bench.PORT)<.002 and not bench.lamp.visible,"a seated plug alone cannot claim service")
	await expose("insert",Vector3(.44,.37,.632),Vector3(-.034,.036,.17),52.)
	await cue(10.59)
	await expose("lower",Vector3(.48,.207,.742),Vector3(.019,.004,.21),51.)
	await cue(Hands.RETURN_AT)
	await expose("stow",Vector3(.476,.98,1.53),Vector3(0,.11,.55),49.)
	check(grip_gap<.008 and bench.tool.position.distance_to(bench.tray.origin)<.002,"tool reaches the tray before fingers release")
	await cue(11.59)
	check(bench.tool.position.distance_to(bench.tray.origin)<.002 and grip_gap>.13,"the returning hand is empty")
	hands.update(false,false,0.,Vector3.INF)
	bench.signal_state(true,true,15.)
	check(bench.lamp.visible and bench.activity.visible and not bench.fault.visible,"only the committed repair changes LOSS to LINK")
	await expose("link",eye,Vector3.ZERO,40.)
	print("SERVICE_TEST ",checks," checks ",failures.size()," failures")
	view.queue_free(); await process_frame; await process_frame
	quit(0 if failures.is_empty() else 1)
