extends "res://dev/qa_hallway_hud.gd"
## Use an isolated profile and FLOOR_PROTOCOL_QA_DIR, as in qa_hallway_hud.
## Only the presentation state and camera positions are staged here.
const Map=preload("res://scripts/campaign/phone_map.gd")
const Signs=preload("res://scripts/campaign/wayfinding.gd")

func snap(tag: String):
	for i in 8: await process_frame
	await floor_test.shot(tag)

func current_map():
	for control in c.panel_body.find_children("*","Control",true,false):
		if control.get_script()==Map: return control
	return null

func layout_ok(view) -> bool:
	for i in view.occupied_labels.size():
		for j in range(i):
			if view.occupied_labels[i].intersects(view.occupied_labels[j]): return false
	return true

func chart_fits(view,expected: Rect2) -> bool:
	var frame=c.panel_body.get_parent().get_global_rect()
	var tools=c.panel_body.find_child("MapTools",true,false)
	if not tools or not frame.encloses(tools.get_global_rect()): return false
	if not view.get_global_rect().is_equal_approx(expected) or not frame.encloses(expected): return false
	return tools.get_child_count()==6 and tools.get_children().all(func(b):
		var skin=b.get_theme_stylebox("normal")
		return b.is_visible_in_tree() and not b.get_global_rect().intersects(expected) and skin is StyleBoxTexture and skin.texture is AtlasTexture)

func check_storeys(view):
	var previous=view.live_route
	var origin=view.origin_position
	view.origin_position=Vector3(2.,.15,3.)
	view.live_route={"goal":c.map.to_global(view.origin_position),"final_goal":c.map.to_global(view.origin_position+Vector3.UP*4.)}
	check("目标在楼上" in view.route_readback().note,"a lift leg directly below the destination still identifies the upper floor")
	view.origin_position+=Vector3.UP*8.
	check("目标在楼下" in view.route_readback().note,"same map pixel on a lower floor is not arrival")
	view.origin_position=origin; view.live_route=previous

func check_pickup():
	var book=c.handbook
	var delivery=c.five_day.delivery
	var f=c.public.five_day
	var former=f.get("delivery")
	f.delivery=delivery.initial()
	var order={"number":"HY230001","id":1,"status":"station"}
	f.delivery.orders=[order,{"number":"HY230002","id":2,"status":"station"}]
	var receipt=VBoxContainer.new()
	delivery.order_actions(book.phone.apps,order,receipt)
	var buttons=receipt.find_children("*","Button",true,false)
	if not check(not buttons.is_empty(),"real pickup action available"):
		receipt.free()
		if former==null: f.erase("delivery")
		else: f.delivery=former
		return
	var button=buttons.front()
	book.tracked_event=f.event
	button.pressed.emit()
	check(book.tracked_event.is_empty() and book.destination()==delivery.PICKUP,"station navigation supersedes a story-bound waypoint")
	order.status="claimed"; delivery.visuals()
	check(book.tracked_place==delivery.PICKUP,"another station order remains")
	f.delivery.orders[1].status="queued"; delivery.visuals()
	check(book.tracked_place.is_empty(),"clear pickup when the last order leaves the counter")
	button.pressed.emit()
	check(book.tracked_place.is_empty(),"a stale receipt cannot restore completed pickup")
	receipt.free()
	if former==null: f.erase("delivery")
	else: f.delivery=former
	delivery.visuals()

func drill():
	game.set_physics_process(false); p.set_physics_process(false); c.set_physics_process(false)
	for kind in Signs.PATHS:
		var mask=Signs.icon(kind)
		if not check(mask!=null and mask.get_size()==Vector2(96,96) and mask.get_image().get_used_rect().has_area(),"stencil "+kind): return
	var labels=c.map.find_children("WayfindingIcon","Sprite3D",true,false)
	print("ENAMEL ",labels.size())
	check(labels.size()>=40 and labels.all(func(n):return not n.no_depth_test),"depth-tested scene lettering")
	check(c.map.find_children("StreetDirectory","Node3D",true,false).size()==8,"two directories per gate")
	var hospital=c.map.get_node("Buildings/B01/HospitalUpper")
	var clinic=0
	for mark in labels:
		if not hospital.is_ancestor_of(mark): continue
		var line=mark.get_parent()
		var backing=line.get_parent().get_node("Backing").get_active_material(0).albedo_color
		if backing.get_luminance()>.8 and line.modulate.b>line.modulate.g and line.modulate.get_luminance()<.3 and mark.modulate==line.modulate:
			clinic+=1
	check(clinic>=13,"blue lettering and icons on light clinic, stair and room signs")
	var station=c.map.get_node("Underground/MetroLayoutStudy")
	var navy=station.get_node("StationSignPanel").get_active_material(0).albedo_color
	check(navy.b>navy.g and station.get_node("StationName").modulate.get_luminance()>.8,"light lettering on the blue station fascia")
	for key in c.five_day.underground.gate_labels:
		var lintel=c.five_day.underground.gate_labels[key]
		check(lintel.find_children("WayfindingIcon","Sprite3D",true,false).size()==2 and not c.five_day.underground.gates[key].is_ancestor_of(lintel),"fixed near and return panels at "+key)
	c.handbook.tracked_place="home_door"
	await snap("walk")
	# Opening the phone can equip it and request a fresh public snapshot.
	# Let the genuine equip complete before staging the display-only day.
	c.request("equip_item","phone")
	await create_timer(.55).timeout
	var f=c.public.five_day
	c.public.day=4; f.event="D4-02"; f.done={"pickup":true}
	c.handbook.tracked_place=""
	c.handbook.phone.open("map",false)
	await snap("district")
	var view=current_map()
	if not check(is_instance_valid(view),"actual phone map"): return
	check_storeys(view)
	print("STREET ",c.public.day," ",c.public.five_day.event," ",view.size," ",view.badges.map(func(m):return m.title))
	check(layout_ok(view),"district labels and symbols do not overlap")
	check(view.badges.filter(func(m):return m.kind=="gate").size()==4,"all four live gates marked")
	check(view.badges.any(func(m):return m.kind=="cctv"),"overview groups residential cameras")
	var at=Vector2(47,21)
	check(at.distance_to(view.map_point(view.screen_point(at)))<.001,"map coordinate round-trip")
	var cursor=view.screen_point(at)
	view.zoom_at(1.8,cursor)
	check(view.map_point(cursor).distance_to(at)<.001,"cursor anchored wheel zoom")
	view.reset_view()
	await click(c.panel_body.find_child("MapSwitchLayer",true,false))
	await snap("passages")
	check(view.get_node("MapDisplayedLayer").text=="地下通道" and c.panel_body.find_child("MapSwitchLayer",true,false).text=="看地面","layer caption and return key agree")
	check(view.below() and view.badges.any(func(m):return m.kind=="metro") and view.badges.any(func(m):return m.kind=="ladder"),"station and access shafts on lower layer")
	check(layout_ok(view),"passage labels and symbols do not overlap")
	await click(c.panel_body.find_child("MapLocate",true,false))
	await snap("local")
	check(not view.below() and view.zoom>=3,"locate returns to player floor and enlarges details")
	await click(c.panel_body.find_child("MapOverview",true,false))
	var bounds=view.get_global_rect()
	var smaller=c.panel_body.find_child("MapZoomOut",true,false)
	check(view.zoom==1 and smaller.disabled and chart_fits(view,bounds),"overview fits the chart and six tools without scrolling")
	await click(c.panel_body.find_child("MapZoomIn",true,false))
	check(not smaller.disabled and view.zoom>1,"zoom buttons follow the camera limits")
	await click(smaller)
	await click(c.panel_body.find_child("MapFindPlace",true,false))
	await snap("directory")
	var query=c.panel_body.find_child("MapPlaceQuery",true,false)
	var results=c.panel_body.find_child("MapPlaceList",true,false)
	check(query.is_visible_in_tree() and results.is_visible_in_tree() and chart_fits(view,bounds),"the directory scrolls without moving the chart")
	query.text="没有这条街"; query.text_changed.emit(query.text)
	await process_frame
	check(not results.visible and query.get_parent().get_node("MapNoResults").is_visible_in_tree() and chart_fits(view,bounds),"an empty search leaves navigation in place")
	query.text="北门"; query.text_changed.emit(query.text)
	await click(c.panel_body.find_child("MapControlsHelp",true,false))
	check(not query.is_visible_in_tree() and not results.is_visible_in_tree() and chart_fits(view,bounds),"help replaces only the directory")
	await tap(KEY_ESCAPE)
	if not check(view.is_visible_in_tree() and results.is_visible_in_tree() and not query.is_visible_in_tree(),"Esc closes the gesture guide, not the map"): return
	await click(c.panel_body.find_child("MapFindPlace",true,false))
	check(query.text=="北门" and query.is_visible_in_tree(),"returning to search keeps the query")
	await tap(KEY_ESCAPE)
	if not check(view.is_visible_in_tree() and not query.is_visible_in_tree() and results.is_visible_in_tree(),"Esc in the search field restores the map directory"): return
	await click(c.panel_body.find_child("MapFindPlace",true,false))
	var gates=query.get_parent().find_children("*","Button",true,false).filter(func(b):return b.is_visible_in_tree())
	check(gates.size()==1 and gates[0].icon==Signs.icon("gate") and "北门" in c.handbook.marker_title("compound_G-N"),"north-gate search, sign and route agree")
	query.text="驿站"; query.text_changed.emit(query.text)
	await snap("search")
	var places=query.get_parent().find_children("*","Button",true,false).filter(func(b):return b.is_visible_in_tree())
	if not check(places.size()==1 and places[0].icon==Signs.icon("parcel"),"station alias filters real navigation shortcuts"): return
	# A previous manual pan must not leave a newly selected place off screen.
	view.zoom=7; view.center=Vector2(103,-90); view.persist()
	await click(places[0])
	await snap("track")
	view=current_map()
	check(c.handbook.destination()=="parcel_desk" and view.route_readback().symbol=="parcel","selection drives the route and its readout")
	var sheet=Rect2(0,view.HEADER,view.size.x,view.size.y-view.HEADER).grow(-18)
	for target in [c.map.to_local(p.global_position),c.map.to_local(c.targets.parcel_desk.global_position)]:
		check(sheet.has_point(view.screen_point(Vector2(target.x,target.z))),"new tracking request fits both endpoints")
	check(Array(view.route_points).all(func(point):return sheet.has_point(view.screen_point(Vector2(point.x,point.z)))),"route bends stay inside the map")
	await click(c.panel_body.find_child("MapLocate",true,false))
	await click(c.panel_body.find_child("MapFitRoute",true,false))
	check(view.badges.any(func(mark):return mark.kind=="flag"),"route control restores destination after a manual move")
	check_pickup()
	c.close_panel()
	c.map_pins["21"]={"x":-45.,"z":70.,"name":"小林"}
	await snap("pin")
	c.map_pins.clear()
	c.handbook.tracked_place=""
	var start=p.global_transform
	for key in c.compound_gates.gates:
		var gate=c.compound_gates.gates[key]
		print("GATE ",key," ",gate.node.global_basis)
		var target=gate.node.to_global(Vector3(gate.middle,1.9,0))
		var inside=1 if key in ["compound_G-N","compound_G-W"] else -1
		floor_test.pose(target+gate.node.global_basis.z*inside*11.-Vector3.UP*1.68,target)
		await snap(key)
	for pair in [
		["north",Vector3(-34,.15,-41.8),Vector3(-36.17,3.1,-47.6)],
		["north_transit",Vector3(-26,.15,-41.8),Vector3(-24.306,3.1,-47.6)],
		["entrance",Vector3(-34,.15,-54),Vector3(-36.17,3.1,-47.6)],
		["parcel",Vector3(-38.8,.15,57.5),Vector3(-38.8,3.4,63.55)],
		["boarding",Vector3(21.35,.15,57),Vector3(21.35,2.78,62.56)],
		["metro",Vector3(-11,.17,-52),Vector3(-11,3.1,-60)],
		["station_hall",Vector3(-18,-5.88,-74),Vector3(-12.2,-3.43,-74)],
		["lift",Vector3(-42.6,.2,-19),Vector3(-42.6,2.5,-23)],
		["room",Vector3(-41.6,4.2,-20.385),Vector3(-45.8,6.95,-20.385)],
		["hospital",Vector3(-80.6,3.4,-36),Vector3(-80.6,5.2,-46)],
		["hospital_front",Vector3(-80.65,.15,-54),Vector3(-80.65,2.87,-46.64)],
		["hospital_room",Vector3(-80.65,3.4,-41.4),Vector3(-76.79,5.48,-41.41)],
		["metro_gate",Vector3(-1,-9.3,-26.1),Vector3(0,-6.6,-31.2)],
		["metro_return",Vector3(-1,-9.3,-36.4),Vector3(0,-6.6,-31.2)],
		["municipal",Vector3(-1,-9.3,-29.3),Vector3(0,-6.6,-24.)]]:
		floor_test.pose(c.map.to_global(pair[1]),c.map.to_global(pair[2]))
		await snap(pair[0])
	p.global_transform=start
	f=c.public.five_day
	f.event="D4-02"; f.done={"pickup":true}
	f.world.preparation={"stock_received":true,"alarm_energy":74.,"board_kits":8,"boarding":{}}
	c.public.cameras.entry={"online":true,"yaw":0.}
	c.handbook.phone.open("map",false)
	view=current_map()
	if not check(is_instance_valid(view),"reopen for device detail"): return
	view.locate()
	view.zoom_at(2.,view.size*.5)
	await snap("sockets")
	# An installed-camera notification can rebuild the phone on its next tick.
	view=current_map()
	if not check(is_instance_valid(view) and view.zoom>=6,"zoom survives a phone refresh"): return
	var cameras=view.badges.filter(func(m):return m.kind=="cctv")
	print("CAMERAS ",cameras.size()," of ",c.Layout.camera_views(c).size())
	check(cameras.any(func(m):return m.hollow) and cameras.any(func(m):return not m.hollow),"vacant and installed mounts at street scale")
	check(view.alarm_coverage().any(func(row):return row.kind=="fixed" and "74%" in row.label),"alarm has its own battery readout")
	check(layout_ok(view),"close-up labels and symbols do not overlap")
