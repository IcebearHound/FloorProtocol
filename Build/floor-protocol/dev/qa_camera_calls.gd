extends "res://dev/qa_five_day_continuous.gd"
## D2-01 with the real courier, actual grey box and original pair of cameras.
## The hand-off runs normally. No inventory writes or scene overrides.
var quiet=["living","south","west","elevator"]
var verified=false

func sockets_off(names: Array) -> bool:
	for site in names:
		var tag="camera_"+site
		var target=c.targets.get(tag)
		if not check(target is Area3D and target.collision_layer==0 and c.actions.hints(tag).is_empty() and c.five_day.preparation.surveillance.hint(tag).is_empty(),"nothing to use at "+tag): return false
	return true

func route():
	if not check(c.public.five_day.event=="D2-01" and not c.public.five_day.done.has("receive") and c.public.cameras.is_empty() and int(c.public.supplies.camera)==0,"no parcel in hand at dawn"): return
	if not sockets_off(quiet+["entry","backyard"]): return
	var home=c.map.get_node("Buildings/HouseA")
	var sockets=home.get_node("Gameplay").get_children().filter(func(n):return str(n.name).begins_with("CameraSocket_"))
	var planted=true
	for base in sockets:
		var post=base.get_node("SlipClutch")
		if post.mesh!=preload("res://scripts/campaign/patrol_lens.gd").riser or absf(post.get_aabb().position.y)>.0005: planted=false
	if not check(planted and not sockets.is_empty(),"permanent sockets and their gaskets stay flush with the supports"): return
	var foyer=home.get_node("Gameplay/CameraSocket_foyer")
	var space=c.map.get_world_3d().direct_space_state
	var error=0.
	for i in 13:
		var axis=-foyer.global_basis.y
		var edge=Vector3.ZERO if not i else Vector3(cos(i*PI/6.),0,sin(i*PI/6.))*.108
		var ring=foyer.to_global(edge)
		var hit=space.intersect_ray(PhysicsRayQueryParameters3D.create(ring+axis*.28,ring-axis*.28,1))
		if hit.is_empty() or hit.normal.dot(axis)<.99: error=INF
		else: error=maxf(error,hit.position.distance_to(ring))
	print("FOYER bearing_mm=",error*1000.)
	if not check(error<.002 and foyer.global_position.distance_to(c.targets.camera_entry.global_position)<.0006,"the whole entrance camera foot rests on masonry and matches the target"):return
	await optics(foyer.global_position,Vector3(-.218,-.344,.823),Vector3(0,0,.155),"clutch")
	await super.route()
	check(verified and c.public.five_day.event=="D2-02","both lenses live on departure for laundry")

func physical(task_id: String,move_to_station: bool=true) -> bool:
	if not await super.physical(task_id,move_to_station): return false
	if task_id=="receive":
		await step(5)
		if not check(c.targets.camera_entry.collision_layer!=0 and c.targets.camera_backyard.collision_layer!=0 and int(c.public.supplies.camera)==2,"grey box gives exactly two work positions"): return false
		if not sockets_off(quiet): return false
	if task_id not in ["entry_camera","side_camera"]: return true
	const Seal=preload("res://scripts/campaign/patrol_lens.gd")
	var head=c.cameras["entry" if task_id=="entry_camera" else "backyard"]
	var visor=head.find_child("WeatherSeal",true,false)
	if not check(is_instance_valid(visor) and visor.get_parent().mesh==Seal.enclosure and visor.mesh==Seal.trim,"weather seal retains the original pivot and lens"): return false
	var optic=c.CameraMount.lens_position(head)
	var forward=visor.global_basis.z.normalized()
	var first=forward.dot(visor.to_global(Vector3(0,0,188))-optic)
	if not check(first>0. and first<.027,"convex iris stays behind the camera near plane"): return false
	var front=task_id=="entry_camera"
	var site="entry" if front else "backyard"
	var rim=visor.global_position
	var face=visor.global_basis.orthonormalized()
	if front:
		var socket=c.map.get_node("Buildings/HouseA/Gameplay/CameraSocket_foyer")
		if not check(head.global_position.distance_to(socket.global_position)<.0006 and head.global_basis.y.dot(socket.global_basis.y)>.999,"the mechanical pivot stays on the same mounting disk after fitting"):return false
		await optics(rim,Vector3(-.274,-.27,.676),Vector3(.063,.027,-.06),site+"-cover")
	else:
		await optics(rim,face*Vector3(.36,.093,.603),face*Vector3(0,.035,.026),site+"-cover")
	var tag="camera_"+site
	var socket=c.targets[tag]
	await aim(socket); await step(12)
	var frame=c.prompt.text
	print("FITTED ",tag," aim=",c.aim()," ",frame)
	if not check(c.aim()==tag and "查看监控" in frame and ("拆回" in frame)!=front and "安装摄像头" not in frame,"controls match that lens: "+tag): return false
	await capture_endpoint(site+"-controls")
	if front:
		dispatched_key(KEY_E); dispatched_key(KEY_E,false); await step(10)
		return check(c.public.cameras.has("entry") and int(c.public.supplies.camera)==1 and not game.ui_block,"fixed front lens cannot be removed by a second E")
	var stamp=c.public.five_day.done.duplicate(true)
	var before=c.public.cameras.entry.duplicate(true)
	dispatched_key(KEY_E); dispatched_key(KEY_E,false); await step(12)
	if not check(not c.public.cameras.has(site) and c.public.cameras.has("entry") and int(c.public.supplies.camera)==1 and "拆回" not in c.prompt.text,"detachable unit back in the bag"): return false
	for i in 2:
		if c.camera_install.key==tag: break
		dispatched_key(KEY_E); dispatched_key(KEY_E,false); await step(34)
	if not check(c.camera_install.key==tag,"put the same unit back in the original preview"): return false
	dispatched_key(KEY_ENTER); dispatched_key(KEY_ENTER,false); await step(25)
	if not check(int(c.public.supplies.camera)==0 and c.public.cameras.has("backyard") and c.public.cameras.entry.installed_at==before.installed_at and c.public.five_day.done==stamp,"two units, no duplication and no repeated task"): return false
	dispatched_key(KEY_R); dispatched_key(KEY_R,false); await step(29)
	if not check(c.handbook.page=="monitor" and c.channel==site and is_instance_valid(c.camera_view) and c.camera_view==c.optical_views[site],"R goes directly to the selected feed"): return false
	await capture_endpoint("backyard-live")
	key(KEY_TAB); key(KEY_TAB,false); await step(18)
	verified=not game.ui_block
	return verified

func optics(origin: Vector3,offset: Vector3,target: Vector3,label: String):
	var lens=p.camera
	var saved=lens.global_transform
	var mode=game.process_mode
	game.process_mode=Node.PROCESS_MODE_DISABLED
	lens.global_position=origin+offset
	lens.look_at(origin+target)
	for i in 7: await process_frame
	await capture_endpoint(label)
	lens.global_transform=saved; game.process_mode=mode
