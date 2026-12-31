extends "res://dev/qa_clinic_windows.gd"
## Short visual route: isolated D1 and the real optics and service rays.
## --script res://dev/qa_clinic_gallery.gd -- --development --five-day-dev
const Gallery=preload("res://scripts/campaign/clinic_gallery.gd")

func on_route(label: String,room: Node3D,at: Vector3,look: Vector3):
	p.velocity=Vector3.ZERO
	p.global_position=room.to_global(at)
	await create_timer(.18).timeout
	var d=room.to_global(look)-p.camera.global_position
	var yaw=atan2(-d.x,-d.z)
	var pitch=atan2(d.y,Vector2(d.x,d.z).length())
	p.apply_mouse_look(Vector2(wrapf(p.yaw-yaw,-PI,PI),p.pitch-pitch)/game.sensitivity)
	await create_timer(.34).timeout
	check(p.camera.current and p.global_position.distance_to(room.to_global(at))<.32,"walkable "+label)
	await capture(label)

func near_window(key: String):
	var window=c.targets[key]
	p.velocity=Vector3.ZERO
	await aim_at(window.get_parent().to_global(window.get_meta("approach")),key)
	check(c.aim()==key and c.Reach.accessible(p,window),"public ray "+key)
	await capture("near-"+key)

func panels(lobby: Node3D):
	# Read only indexed faces. The old pharmacy vertices may still be in
	# the shared buffer, but they must not draw a second printed sign.
	var ink=lobby.get_node(Gallery.INK) as MeshInstance3D
	var receiving=ink.mesh.get_faces()
	var kept=receiving.size()==6
	for point in receiving:
		kept=kept and absf(point.z-4.9955)<.002 and point.x<7.1
	check(kept and ink.is_visible_in_tree(),"only receiving desk in old ink")
	var rx=lobby.get_node("Dispensary") as MeshInstance3D
	var plate=rx.mesh.surface_get_arrays(0)
	var count=0
	var framed=true
	for i in plate[Mesh.ARRAY_INDEX]:
		var uv: Vector2=plate[Mesh.ARRAY_TEX_UV][i]
		if uv.x<1.: continue
		var v: Vector3=plate[Mesh.ARRAY_VERTEX][i]
		count+=1
		framed=framed and v.y>2.1 and v.y<2.46 and absf(v.x-9.654)<.002 and uv.x<2. and uv.y>.50 and uv.y<.75
	check(count==6 and framed and rx.is_visible_in_tree() and rx.visibility_range_end==0.,"single numbered 03 in upper rail")

func batch(room: Node3D,key: String,limit: int):
	var part=room.get_node_or_null(key) as MeshInstance3D
	if not check(is_instance_valid(part) and part.is_visible_in_tree(),"visible "+key): return
	check(part.mesh.get_surface_count()==1 and part.mesh.get_faces().size()<=3*limit,"single batch "+key)
	check(part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and part.visibility_range_end>0. and part.visibility_range_end<=16.,"bounded trim "+key)

func drill():
	if not check(DisplayServer.get_name()!="headless" and Desk.outpatient(c.public),"rendered morning"): return
	var lobby=c.map.get_node(Life.LOBBY)
	var labs=c.map.get_node(Life.LABS)
	panels(lobby)
	batch(lobby,"PublicGallery",2400)
	batch(labs,"SampleReturn",3700)
	await on_route("entry",lobby,Vector3(.12,.04,9.32),Vector3(.8,1.44,2.9))
	await vista("open-hall",Life.LOBBY,Vector3(.42,1.58,9.79),Vector3(.84,1.59,3.17),130.)
	await near_window(Desk.FRONT)
	await on_route("turn-from-01",lobby,Vector3(-4.66,.04,6.367),Vector3(7.5,1.53,7.2))
	await on_route("blue-line",lobby,Vector3(5.82,.04,7.98),Vector3(9.68,1.33,7.15))
	await vista("03-open",Life.LOBBY,Vector3(6.82,1.58,7.88),Vector3(10.,1.43,7.15),49.)
	await near_window(Desk.RX)
	await on_route("205-door",labs,Vector3(-4.31,.04,-3.85),Vector3(-6.51,1.29,-5.84))
	await vista("04-05-queue",Life.LABS,Vector3(-5.9,1.76,-2.44),Vector3(-5.93,.79,-5.82),70.)
	await vista("04-05-open",Life.LABS,Vector3(-5.9,1.57,-3.31),Vector3(-5.93,1.26,-6.13))
	await near_window(Desk.DRAW)
	await near_window(Desk.LAB)
	await vista("205-stock",Life.LABS,Vector3(-5.365,1.54,-7.76),Vector3(-6.345,1.4,-9.47))
	var saved=c.model.data.duplicate(true)
	c.State.FiveDay.enter(c.model,"D1-04")
	c.public=c.model.public_view(); c.update_stage(); c.civic_view.update(c)
	await process_frame
	check(labs.get_node("ClosedDraw").visible and labs.get_node("ClosedLab").visible and not lobby.get_node("ClosedRx").visible,"205 shutters, pharmacy still open")
	await vista("04-05-paused",Life.LABS,Vector3(-5.9,1.57,-3.31),Vector3(-5.93,1.26,-6.13))
	c.State.FiveDay.enter(c.model,"D5-01")
	c.public=c.model.public_view(); c.update_stage(); c.civic_view.update(c)
	var rx=c.targets[Desk.RX]
	await aim_at(rx.get_parent().to_global(rx.get_meta("approach")),Desk.RX)
	check(lobby.get_node("ClosedRx").visible and c.aim()!=Desk.RX and not c.Reach.accessible(p,rx),"pharmacy shutter")
	await vista("03-closed",Life.LOBBY,Vector3(6.82,1.58,7.88),Vector3(10.,1.43,7.15),49.)
	c.model.data=saved
	c.public=c.model.public_view(); c.update_stage(); c.civic_view.update(c)
	var report={"shots":shots,"checks":floor_test.checks,"failed":floor_test.failed}
	FileAccess.open(dir.path_join("clinic-gallery.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"  "))
	if floor_test.failed==0: print("CLINIC_GALLERY_OK shots=",shots.size())
	else: print("CLINIC_GALLERY_FAILED ",floor_test.failed)
