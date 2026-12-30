extends "res://dev/qa_residential_finish.gd"
## Live visual regression across all campaign maps. Run with an isolated
## profile, FLOOR_PROTOCOL_QA_DIR and the --development user argument.
func fitted(parent: Node3D,names: Array):
	for key in names:
		var piece=parent.find_child(key,true,false)
		check(piece is MeshInstance3D and piece.mesh!=null and piece.mesh.get_surface_count()<=5,key+" batched")
		if piece:
			check(piece.find_children("*","CollisionObject3D",true,false).is_empty(),key+" visual only")

func follows(frame: Node3D,part: Node3D):
	var home_pose=frame.transform
	var before=part.global_position
	frame.position+=Vector3(2.,0,0)
	check(part.global_position.distance_to(before+frame.get_parent().global_basis*Vector3(2.,0,0))<.002,str(part.name)+" follows host")
	frame.transform=home_pose

func fuel_header(face: MeshInstance3D,right: bool) -> bool:
	if not face.is_visible_in_tree() or not face.mesh is QuadMesh: return false
	var ink=face.get_active_material(0) as StandardMaterial3D
	if not ink or ink.albedo_texture!=preload("res://assets/fieldwork/fuel_plates.png"): return false
	# Actual upper-left community and upper-right spares plates. Check both
	# ends of the printed span so flipped UVs cannot satisfy the heading.
	var x=.506 if right else .007
	return face.basis.is_equal_approx(Basis.IDENTITY) and ink.uv1_offset.distance_to(Vector3(x,.007,0))<.003 and ink.uv1_scale.distance_to(Vector3(.487,.169,1))<.003

func check_hatch(map: Node3D):
	var host=map.get_node("CashWindow")
	var glass=map.get_node("Buildings/B02/Glass_003")
	var original=host.global_transform.affine_inverse()*glass.global_transform*glass.get_aabb()
	var upper=host.get_node("TransomFrame")
	var fitted_top=upper.transform*upper.get_aabb()
	check(not glass.visible and absf(fitted_top.end.y-original.end.y)<.01 and absf(fitted_top.get_center().x-original.get_center().x)<.01,"service sash fits the original facade")
	var opening=AABB(Vector3(-.57,.076,-.135),Vector3(1.16,1.035,.27))
	for key in ["TillPane","SlidingSash/SlidingPane","RadioPane","TransomPane"]:
		var pane=host.get_node(key)
		check(pane.mesh==glass.mesh and not opening.intersects(pane.transform*pane.get_aabb()),key+" leaves the hand-off clear")
	var leaf=host.get_node("SlidingSash")
	var on_duty=c.State.FiveDay.active(c.public) and c.public.five_day.event=="D2-03"
	check(is_zero_approx(leaf.position.x)==on_duty and (leaf.transform*leaf.get_aabb()).intersects(opening)!=on_duty,"slide shut off shift")
	for key in ["Till","CardReader"]:
		var reader=host.get_node(key)
		check((reader.transform*reader.get_aabb()).end.z<-.12,key+" stays inside the shop")
	check(not host.has_node("ChangeTray") and fuel_header(host.get_node("ServiceSign"),false) and fuel_header(host.get_node("PriceSign"),true),"no outdoor payments; two distinct services")
	var attendant=AABB(Vector3(-.285,-1.16,-1.16),Vector3(.57,1.82,.54))
	for key in ["Management","Management_009","Gadgets_01","Candy_002","Candy_005","Candy_003"]:
		var prop=map.get_node("Buildings/B02/"+key)
		var box=host.global_transform.affine_inverse()*prop.global_transform*prop.get_aabb()
		check(not box.intersects(attendant),key+" clear of the D2-03 attendant")

func check_ward():
	for i in c.safe07.BED_POINTS.size():
		var key=c.safe07.BED_KEYS[i]
		var target=c.targets[key]
		var surface=target.get_node("Bounds")
		var bed=c.map.get_node("P/Details/cot_"+str(i))
		var point=bed.to_local(c.map.to_global(c.safe07.BED_POINTS[i]))
		check(bed.is_visible_in_tree() and not surface.disabled and surface.shape.size.z>=2.165 and target.get_meta("campaign_target")==key,key+" includes the entire aim surface")
		check(absf(point.x)<.01 and absf(point.z)<.1 and bed.find_children("*","CollisionObject3D",true,false).is_empty(),key+" centred on sleep point without extra collision")

func run():
	output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if output.is_empty() or OS.get_environment("APPDATA")!=output+"/profile" or OS.get_environment("LOCALAPPDATA")!=output+"/local" or not "--development" in OS.get_cmdline_user_args():
		push_error("Use an isolated FLOOR_PROTOCOL_QA_DIR profile."); quit(1); return
	root.unfocusable=true; root.mode=Window.MODE_MINIMIZED; RenderingServer.render_loop_enabled=false
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	view=SubViewport.new(); view.size=Vector2i(1280,800); view.own_world_3d=true; view.msaa_3d=Viewport.MSAA_4X
	view.use_occlusion_culling=true; view.render_target_update_mode=SubViewport.UPDATE_ALWAYS; root.add_child(view)
	game=load("res://scenes/main.tscn").instantiate(); view.add_child(game); await frames(2)
	game.pointer=preload("res://dev/pointer_benchmark_input.gd").new(); game.pointer.setup(game)
	c=game.campaign; c.model.save_path="user://qa-route-art.json"
	game.campaign_loading.begin(false)
	var deadline=Time.get_ticks_msec()+420000
	while not c.active or game.campaign_loading.busy:
		if Time.get_ticks_msec()>deadline:
			push_error("campaign load timeout"); quit(1); return
		await process_frame
		draw()
	await frames(5)
	p=game.local_player; p.set_physics_process(false); p.set_process_unhandled_input(false); p.set_process(false)
	game.set_process(false); game.set_physics_process(false); c.set_process(false)
	c.close_panel(); c.actions.finish(true); p.avatar.hide(); c.ui.hide(); game.hud.hide()
	home=c.map.get_node("Buildings/HouseA")
	apartments=c.map.get_node("Buildings/NPCResidence")

	var cam=Camera3D.new()
	view.add_child(cam)
	cam.current=true
	cam.cull_mask=1048575 & ~6
	p.camera.hide()
	fitted(c.map,["TriageBench","CashWindow","BreakfastService","WashHouse","TillFittings","BakeHouse","Dispatch","WaterPoint","WatchRoom","PumpHead","NetworkShelves","DrainCollar","CabinTrim","BusTrim"])
	check_hatch(c.map)
	check(Finish.steps(c.map,c.home_lighting.LAYER).is_empty(),"no duplicate interiors")
	var event=c.public.five_day.event
	c.public.five_day.event="D1-05"
	c.household_view.update()
	check(c.map.get_node("TillFittings/Downlight").visible,"generator keeps checkout lit")
	for name in ["BreakfastService","WashHouse","BakeHouse","Dispatch"]:
		check(not c.map.get_node(name+"/Downlight").visible,name+" follows outage")
	c.public.five_day.event=event
	c.household_view.update()
	check(c.map.get_node("WashHouse/Downlight").visible,"wash house reopens in daylight")
	for key in ["washer","dryer"]:
		var hinge=c.map.get_node("Buildings/B04/FiveDayDrum_"+key)
		var lens=hinge.find_child("PortSeal",true,false)
		var before=lens.global_position
		hinge.rotation.y=1.09 if key=="washer" else -1.31
		check(lens.global_position.distance_to(before)>.24,key+" lens swings with hinge")
		var moved=lens.global_position-before
		check(moved.z<-.27 if key=="washer" else moved.z>.32,key+" opens into aisle")
		var eye=before+Vector3(.37,.64,-1.4 if key=="washer" else 1.37)
		await still(cam,c.map,key+"-open",c.map.to_local(eye),c.map.to_local(before))
		hinge.rotation.y=0
		check(lens.global_position.distance_to(before)<.002,key+" seals again")
	for data in c.compound_gates.gates.values():
		var initial=data.last_opening
		var head=data.leaves[0].head
		var drive=head.get_node("GateDrive")
		c.compound_gates.pose(data,0.)
		var before=drive.global_position
		c.compound_gates.pose(data,1.)
		check(drive.global_position.distance_to(before)>1. and drive.position.is_zero_approx(),str(data.node.name)+" drive follows gate")
		c.compound_gates.pose(data,initial)
	var rig=c.map.get_node("Cabinets/cabinet_housea_side")
	for row in c.home_lighting.fixtures.values(): c.home_lighting.present(row,true)
	for i in 50: rig.advance(1.,.02)
	check(rig.reached_opening(1.),"network cabinet opens")
	await still(cam,rig,"router",Vector3(.05,.965,.382),Vector3(0,.649,-.5),49)
	for i in 50: rig.advance(0.,.02)
	check(rig.reached_opening(0.),"network cabinet closes")
	var gates=c.map.get_node("FiveDayStory/FiveDayUnderground")
	for key in ["MetroSupplyGate","MunicipalIsolationGate"]:
		var gate=gates.get_node(key)
		follows(gate,gate.get_node("EnamelCrossbars"))
	var convoy=c.map.get_node("FiveDayStory/DawnEvacuation")
	convoy.show(); convoy.get_node("MovingNativeTrain/subway_car").show()
	var car=convoy.get_node("MovingNativeTrain")
	follows(car,car.get_node("StrapsAndRails"))
	for row in [
		["hospital",Vector3(-75.4,1.64,-43.72),Vector3(-73.7,1.19,-41.4)],
		["east",Vector3(32.72,1.61,5.14),Vector3(35.2,1,5.64)],
		["bus",Vector3(20,1.75,58.66),Vector3(21,1.35,63.4)],
		["lift",Vector3(-42.63,1.73,-23.77),Vector3(-42.58,1.59,-26.2)],
		["clinic",Vector3(-84.65,1.61,-41.45),Vector3(-86.41,1.13,-40.46)],
		["gas",Vector3(-111.6,1.79,17.6),Vector3(-110.87,1.52,15.98)],
		["parcel",Vector3(-39.32,1.61,66.64),Vector3(-38.8,1.05,68.52)],
		["till",Vector3(2.39,2.25,-76.95),Vector3(4,1.99,-78.23)],
		["pizza",Vector3(60.02,1.59,-66.9),Vector3(58.99,1.19,-68.84)],
		["wash",Vector3(-45.85,1.7,-75.19),Vector3(-45.32,1,-73.65)],
		["dry",Vector3(-45.76,1.65,-74.18),Vector3(-46.1,1.27,-75.84)],
		["lobby",Vector3(-36.97,1.77,-8.58),Vector3(-34.79,1.12,-8.58)],
		["gate",Vector3(-1.44,-7.68,-27.84),Vector3(-1.11,-8.16,-31.2)],
		["well",Vector3(-19.1,-7.68,-27.02),Vector3(-18.76,-8.33,-25.66)],
		["track",Vector3(50.24,-8.4,-75.27),Vector3(50.05,-8.79,-79.4)],
		["ride",Vector3(50.3,-8.4,-81.2),Vector3(55,-8.18,-81.12)],
		["stop",Vector3(19.23,-8.41,-76.74),Vector3(20.4,-8.95,-73.84)],
		["hall",Vector3(-2,-7.67,-44),Vector3(-2,-8.12,-48)],
		["pump",Vector3(-44,1.66,41.7),Vector3(-44,1,40)],
		["counter",Vector3(2.91,2.56,-77.73),Vector3(4,1.86,-78)],
		["slice",Vector3(59.95,1.64,-63.16),Vector3(58.38,0.94,-63.1)],
		["guard",Vector3(-14.7,1.6,47.65),Vector3(-16.67,1.65,46.35)],
		["diner",Vector3(-96.31,2.16,-80.33),Vector3(-96.31,1.38,-78.32)],
		["drain",Vector3(-20.4,1.72,-26.87),Vector3(-20.4,0.18,-27.95)],
	]: await still(cam,c.map,row[0],row[1],row[2])
	c.model.data.stage="intake"; c.public=c.model.public_view(); c.update_stage(true)
	await frames(4); c.ui.hide(); game.hud.hide();p.avatar.hide()
	fitted(c.map,["EastDorm","WestDorm","IntakeJoinery"])
	check_ward()
	for row in [
		["beds",Vector3(-26,1.6,-12.4),Vector3(-27.98,1,-14.69)],
		["ward",Vector3(-10.17,1.6,-12.42),Vector3(-8.017,1.21,-19.28)],
		["safe",Vector3(0,1.62,9.41),Vector3(-.42,1,0)],
		["safe2",Vector3(-1.87,1.65,-7.56),Vector3(2.93,1,-8.79)],
		["intake",Vector3(-12.37,1.63,4.36),Vector3(-12,1.19,1.5)],
		["medic",Vector3(11.45,1.64,.67),Vector3(12.295,1.08,-1.876)],
		["meal",Vector3(18.39,1.62,-16.77),Vector3(21.09,1.15,-16.65)],
	]: await still(cam,c.map,row[0],row[1],row[2])
	c.model.data.stage="facility"; c.public=c.model.public_view(); c.enter_facility()
	await frames(4); game.hud.hide(); p.avatar.hide(); p.camera.hide()
	fitted(game.world,["ShiftReception","ShiftSecurity","ShiftStores","ShiftStacks","ShiftRelays","ShiftElevator"])
	for row in [
		["desk",Vector3(-3.26,1.63,8.5),Vector3(-3,1.41,6)],
		["security",Vector3(9,1.68,4.3),Vector3(9,1.22,2.61)],
		["relay",Vector3(12.16,-6.77,-57.99),Vector3(12,-7.03,-59.2)],
		["power",Vector3(22.42,1.58,-16),Vector3(24.32,1.26,-16)],
		["supply",Vector3(21,1.63,7.86),Vector3(22,1.16,4)],
		["stack",Vector3(-19.55,1.6,-15),Vector3(-21.96,1,-15.67)],
		["exit",Vector3(0,1.62,16.8),Vector3(0.34,1.3,19.7)],
	]: await still(cam,game.world,row[0],row[1],row[2])
	game.subway.begin()
	game.state.metro.stage="docked"
	var metro=game.subway.refs
	fitted(game.subway.scene,["PlatformTiles","StrapsAndRails"])
	follows(metro.train,metro.train.get_node("StrapsAndRails"))
	for bulb in metro.lights: bulb.light_energy=.75
	game.hud.hide()
	for row in [
		["train",Vector3(3.25,1.62,42),Vector3(3.25,1.3,52)],
		["platform",Vector3(-3.5,1.62,45.5),Vector3(0,1.2,53)],
		["tickets",Vector3(-4.98,1.63,51.94),Vector3(-6.66,1.05,52.8)],
	]: await still(cam,game.world,row[0],row[1],row[2])
	print("ROUTE_FINISH ",checks," checks, failures=",failures)
	if failures.is_empty(): game.request_quit()
	else: quit(1)

func still(cam: Camera3D,frame: Node3D,key: String,eye: Vector3,target: Vector3,fov=67.0):
	p.global_position=frame.to_global(eye)-Vector3.UP*1.64
	p.target_pos=p.position
	cam.global_position=frame.to_global(eye)
	game.hud.hide(); p.hide()
	cam.look_at(frame.to_global(target))
	cam.fov=fov
	cam.current=true
	var img=await render_image()
	if img.save_png(output.path_join(key+".png"))!=OK: failures.append("save "+key)
	print("SHOT ",key)
