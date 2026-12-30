extends "res://dev/qa_five_day_continuous.gd"
## Visual and budget probe from an earned wet-weather checkpoint. A
## separate lens moves along actual road centre lines, never the player.
func route():
	var city=c.neighborhood_environment
	var weather=city.weather
	var actual=weather.forecast()
	if not check(weather.rain>0. and is_instance_valid(weather.batch) and weather.patter.playing,"this story clock started both rain and eaves"): return
	var roads=c.map.get_meta("road_bounds",[])
	if not check(not roads.is_empty() and city.lamps.road.size()>1 and weather.lamp_height>2.,"district geometry and aligned municipal bulbs drive the reflections"): return
	print("SHOWER_WORLD lamps=",city.lamps.road.size()," height=",weather.lamp_height," origin=",c.map.global_position," roads=",roads," grade=",weather.grade," drops=",weather.drop_count," grid_ms=",weather.grid_ms)
	for sample in [Vector3(-12,1.6,-23),Vector3(-8.,1.6,-20.),Vector3(-17.,5.32,-23.7),Vector3(-10.,-6.,-76.)]:
		if not check(not weather.outside(c.map.to_global(sample)),"shelter blocks rain at "+str(sample)): return
	var control=p.camera
	var eye=Camera3D.new()
	root.add_child(eye)
	eye.environment=c.environment
	eye.cull_mask=control.cull_mask
	eye.fov=64.
	eye.current=true
	var prior=c.ui.visible
	c.ui.hide()
	var focus=Vector2(-20.,-24.)
	var ordered=roads.duplicate()
	ordered.sort_custom(func(a,b):return a.get_center().distance_squared_to(focus)<b.get_center().distance_squared_to(focus))
	var sample_count=0
	for lane in ordered:
		var axis=Vector2.RIGHT if lane.size.x>lane.size.y else Vector2.DOWN
		var origin=lane.get_center()-axis*minf(16.,maxf(lane.size.x,lane.size.y)*.31)
		var at=c.map.to_global(Vector3(origin.x,1.65,origin.y))
		if not weather.outside(at): continue
		eye.global_position=at
		eye.look_at(at+Vector3(axis.x,-.15,axis.y))
		await step(7)
		if not check(eye.current and weather.batch.is_visible_in_tree() and weather.drop_count>0,"road camera samples an exposed patch"): break
		await capture_endpoint("rain-"+str(sample_count))
		if sample_count==0:
			await probe_budget(weather,city,actual)
			eye.look_at(at+Vector3(axis.x,-.87,axis.y))
			await step(4)
			await capture_endpoint("puddle")
		sample_count+=1
		if sample_count==3: break
	check(sample_count==3,"three unobstructed street samples")
	eye.global_position=c.map.to_global(Vector3(-10.45,2.09,-23.6))
	eye.look_at(c.map.to_global(Vector3(-5.8,1.96,-23.57)))
	await step(5)
	await capture_endpoint("from-inside")
	eye.queue_free()
	control.current=true; c.ui.visible=prior
	await step(3)
	check(control.current and is_equal_approx(actual.x,weather.rain),"the original player view and local weather survive the probe")
	await capture_endpoint("return")

func probe_budget(weather,city,actual: Vector2):
	var grade=game.graphics_quality
	game.graphics_quality=0; await step(4)
	var sparse=weather.drop_count
	game.graphics_quality=2; await step(4)
	game.graphics_quality=grade
	if not check(weather.drop_count>sparse and sparse>0,"low quality retains perspective rain with fewer instances"): return
	var street=city.lamps.previous
	for sample in [actual,Vector2.ZERO,actual]:
		weather.set_front(city.air,city.lamps,sample,street)
		await step(20)
		if not check(weather.batch.visible==(sample.x>0.) and weather.patter.playing==(sample.x>0.),"one batch and loop follow the same shower state"): return
		var cloud_start=weather.cloud_seconds
		var sky=c.environment.sky.sky_material
		var gaps=PackedInt64Array(); gaps.resize(72)
		await process_frame # Measure complete frame intervals after the physics steps.
		var start=Time.get_ticks_usec()
		var last=start
		for i in gaps.size():
			await process_frame
			var now=Time.get_ticks_usec()
			gaps[i]=now-last; last=now
		gaps.sort()
		var mid=gaps.size()>>1
		var p95=ceili(gaps.size()*.95)-1
		print("SHOWER_SAMPLE ",sample," frame_ms=",(last-start)*.001/gaps.size()," calls=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			" p50_ms=",(gaps[mid-1]+gaps[mid])*.0005," p95_ms=",gaps[p95]*.001," max_ms=",gaps[-1]*.001)
		check(weather.cloud_seconds>cloud_start and c.environment.sky.sky_material==sky,"the same sky keeps moving across wet and dry intervals")
		check(weather.is_physics_processing()==(sample.x>0.),"dry clouds need no rain or shelter probes")
		if sample.x==0.: await capture_endpoint("dry-surface")
