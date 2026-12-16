extends "res://dev/qa_last_passenger.gd"
## From the actual public stair checkpoint. Never set the clock, seats,
## watch state or carriage motion. Inspect the moisture with ordinary look.
func route():
	var e=c.five_day.evacuation
	var rain=e.windows
	if not check(is_instance_valid(rain) and rain.pane_count==28 and rain.benches==8,"the duplicated passenger car has 12 side panes, 16 door inserts and eight original benches"): return
	if not check(not rain.is_processing() and not rain.running.playing,"standing on the platform starts neither wheels nor the knock"): return
	var offset=rain.glass.get_shader_parameter("origin")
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

func capture_endpoint(tag: String="endpoint"):
	await super.capture_endpoint(tag)
	if tag not in ["train-boarded","card","empty"]: return
	var e=c.five_day.evacuation
	var rain=e.windows
	if tag=="train-boarded":
		check(rain.trace==0.,"the glass is clean before the two impacts")
		return
	if tag=="empty":
		check((rain.trace==0.)==(e.state().watch.gone>=0.),"only recognition releases the print")
		if await ride_until(e,32.8): await super.capture_endpoint("braking")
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
