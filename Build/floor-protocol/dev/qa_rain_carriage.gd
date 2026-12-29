extends "res://dev/qa_last_passenger.gd"
## From the actual public stair checkpoint. Never set the clock, seats,
## watch state or carriage motion. Inspect the moisture with ordinary look.
const Bore=preload("res://scripts/campaign/station_masonry.gd")
var fixed_bore: MeshInstance3D
var bore_pose: Transform3D

func route():
	var e=c.five_day.evacuation
	var rain=e.windows
	if not check(is_instance_valid(rain) and rain.pane_count==28 and rain.benches==8,"the duplicated passenger car has 12 side panes, 16 door inserts and eight original benches"): return
	if not check(not rain.is_processing() and not rain.running.playing,"standing on the platform starts neither wheels nor the knock"): return
	var offset=rain.glass.get_shader_parameter("origin")
	if not e.Space.active(c):
		fixed_bore=e.w.false_platform.architecture.get_node("DepartureBore")
		bore_pose=fixed_bore.global_transform
		var sheet=rain.glass
		check(sheet.get_shader_parameter("open_track") and sheet.render_priority<0 and e.journey_lights.is_empty(),"platform screens cover the train, no second lamp row")
		check(absf(offset.x+sheet.get_shader_parameter("portal")-c.ORIGIN.x-Bore.MOUTH_X)<.002,"glass transition sits on the platform return")
		check(fixed_bore.get_node("ShutteredGallery").is_visible_in_tree(),"gallery behind the final mullions")
		for i in Bore.LAMP_COUNT:
			var bulb=fixed_bore.get_node("InspectionLamp%d"%i)
			var start=sheet.get_shader_parameter("outer_lamp" if i%2==0 else "ledge_lamp")
			var lens=offset+start+Vector3.RIGHT*(i-i%2)*sheet.get_shader_parameter("lamp_pitch")
			check(bulb.global_position.distance_to(lens)<.22 and not bulb.shadow_enabled,"lamp shares its window scatter position: "+str(i))
	for chair in e.ride.seats:
		var dx=absf((c.ORIGIN+chair.point-offset).x)
		check(absf(dx-3.5)>.34,"sitting clear of the centre rail: "+chair.source)
	for item in e.train_parts:
		var source=item.source
		if source is MeshInstance3D:
			for i in source.mesh.get_surface_count():
				if source.get_active_material(i) in [rain.glass,rain.cloth]:
					check(false,"source train surfaces must remain untouched")
					return
	await super.route()

func look_at_glass(point: Vector3):
	var direction=(point-p.camera.global_position).normalized()
	var yaw=atan2(-direction.x,-direction.z)
	p.apply_mouse_look(Vector2(wrapf(p.yaw-yaw,-PI,PI),p.pitch-asin(direction.y))/game.sensitivity)

func side_window(e,tag: String):
	# Look out over the seated shoulder, never across the stranger's face.
	var save=Vector2(p.yaw,p.pitch)
	var side=signf(p.camera.global_position.z-e.windows.glass.get_shader_parameter("origin").z)
	look_at_glass(p.camera.global_position+Vector3(0,.19,side))
	await step(4)
	await frame_at(tag)
	p.apply_mouse_look(Vector2(wrapf(p.yaw-save.x,-PI,PI),p.pitch-save.y)/game.sensitivity)
	await step(3)

func capture_endpoint(tag: String="endpoint"):
	await super.capture_endpoint(tag)
	if tag not in ["train-boarded","card","aisle","closer","empty"]: return
	var e=c.five_day.evacuation
	var rain=e.windows
	if fixed_bore:
		check(fixed_bore.global_transform==bore_pose and rain.glass.render_priority>0,"station stays fixed behind the seated glass: "+tag)
		var bounds=e.train_copy.global_transform*e.train_copy.get_aabb()
		var mouth=c.ORIGIN.x+Bore.MOUTH_X
		if tag=="card":
			check(bounds.end.x<mouth,"station still visible before the leading end reaches the portal")
			await side_window(e,"leaving-platform")
		if tag=="aisle":
			# The first real cushion passes the jamb between the two gaze checks.
			var mark=mouth-p.camera.global_position.x+e.train_frame.position.x
			if mark>e.train_frame.position.x and mark<e.Departure.displacement(17.6):
				var crossing=e.Departure.CLOSE_SECONDS+e.Departure.ACCEL_SECONDS*.5+mark/e.Departure.SPEED
				if not check(await ride_until(e,crossing),"seated eye reaches the tunnel mouth"): return
				await side_window(e,"portal")
		if tag=="closer":
			check(bounds.position.x<mouth and bounds.end.x>mouth,"front windows in the bore while the rear still passes the station")
			await side_window(e,"inspection-lights")
	if tag in ["aisle","closer"]: return
	if tag=="train-boarded":
		check(rain.trace==0.,"the glass is clean before the two impacts")
		return
	if tag=="empty":
		check((rain.trace==0.)==(e.state().watch.gone>=0.),"only recognition releases the print")
		if await ride_until(e,32.8):
			await super.capture_endpoint("braking")
			if fixed_bore:
				var rear=(e.train_copy.global_transform*e.train_copy.get_aabb()).position.x
				check(rear>c.ORIGIN.x+Bore.MOUTH_X,"last coach window clears the platform before stopping")
				await side_window(e,"shuttered-gallery")
		return
	if not await ride_until(e,8.56): return
	var phi=p.yaw; var theta=p.pitch
	var sheet=rain.glass
	check(rain.trace>.99 and rain.running.playing,"the two sounds leave a single complete palm")
	check(absf(sheet.get_shader_parameter("metres")-e.train_frame.position.x)<.05,"the printed window shares the physical car displacement")
	var here=Vector3(sheet.get_shader_parameter("hand_x"),sheet.get_shader_parameter("hand_y"),-1.78)
	for i in 6:
		look_at_glass(sheet.get_shader_parameter("origin")+Vector3.RIGHT*e.train_frame.position.x+here)
		await process_frame
	await super.capture_endpoint("palm")
	p.apply_mouse_look(Vector2(wrapf(p.yaw-phi,-PI,PI),p.pitch-theta)/game.sensitivity)
	await step(3)
