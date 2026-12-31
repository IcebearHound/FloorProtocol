extends "./qa_forecourt_yard.gd"
## Independent D2-03 street / island lens. Reuse the live loading and
## standing checks, but never run the annex, story route or road sequence.
const Road=preload("res://scripts/campaign/ride_space.gd")
const Power=preload("res://scripts/campaign/ride_power.gd")

func inspect_apron():
	var yard=c.five_day.fuel.stage.get_node("PublicApron")
	var shoes=yard.get_node_or_null("IslandShoes") as MeshInstance3D
	if not shoes:
		check(false,"missing island kit")
		return
	var faces=shoes.mesh.get_faces()
	check(shoes.is_visible_in_tree() and shoes.get_child_count()==0 and shoes.get_meta(&"optical_only",false)
		and shoes.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"only a visual fit, no shadow, light or obstacle")
	check(shoes.mesh.get_surface_count()==2 and not faces.is_empty() and faces.size()<=1500*3 and shoes.visibility_range_end<=38.,"both islands in two ranged surfaces")
	var apron=yard.get_node("ApronRunoff")
	var bounds=apron.transform*apron.get_aabb()
	check(absf(bounds.position.z-20.55)<.002 and bounds.end.z>48.81 and bounds.end.z<48.934,"one ground pass fits between old seam and street bevel")
	print("ISLAND_SURVEY triangles=",roundi(faces.size()/3.)," surfaces=",shoes.mesh.get_surface_count()," pad=",bounds)
	var desk=c.five_day.fuel.stage.dispatch
	var shift=c.public.five_day
	check(desk.extension.is_visible_in_tree() and desk.extension.text.ends_with(Sheet.crew(shift)),"live work order shows the shift extension")
	for i in 2:
		check(desk.keys[i].number.is_visible_in_tree() and desk.keys[i].number.text==Sheet.dial(shift,i),"crew / decoy button "+str(i))
	# End at the outside of the button, before the existing kiosk body.
	var space=game.local_player.get_world_3d().direct_space_state
	for clock in [true,false]:
		var at=Sheet.WALK_UP if clock else Sheet.APPROACH
		for i in 2:
			var hit=space.intersect_ray(PhysicsRayQueryParameters3D.create(c.ORIGIN+at+Vector3.UP*1.62,c.ORIGIN+Sheet.button(i,clock),1))
			check(hit.is_empty(),"unobstructed 01/02 key sightline "+str(clock)+"/"+str(i))
	for z in [25.7,27.,28.24,29.48,30.35]:
		footing(Vector3(Sheet.CART.x,0.,z),"trolley aisle")
	# Query the production sweeps, cap reach and solid bodies without
	# spawning, moving or ordering a vehicle. Test each vacant berth alone.
	var road=Road.new()
	road.setup(c)
	for model in ["motorcycle","bwcdiligence"]:
		var car=model!="motorcycle"
		var stop=road.tow(null,model)
		var cap=Road.Round.Cars.cap(model) if car else Power.CAP
		var lane=Power.CAR_LANE if car else Power.LANE
		var found=stop.origin.is_finite()
		var port=stop*cap-c.ORIGIN if found else Vector3.INF
		print("ISLAND_TOW ",model," stop=",stop.origin-c.ORIGIN," port=",port)
		check(found and stop.origin.distance_to(c.ORIGIN+lane)<.002 and Power.near_pump(port,car),"original 02 stop and nozzle reach "+model)

func views() -> Array:
	return [
		["islands-entry",Vector3(-113.81,0,48.03),Vector3(-113.01,1.41,35.18)],
		["islands-return",Vector3(-107.83,0,43.36),Vector3(-105.92,.33,40.52)],
		["islands-family",Vector3(-114.31,0,33.32),Vector3(-119.78,.77,35.18)],
		["islands-milk",Vector3(-124.86,0,28.19),Vector3(-120.82,.71,30.88)],
		["islands-east",Vector3(-102.46,0,31.97),Vector3(-105.91,.73,31.24)],
		["islands-push",Vector3(-110.,0,30.42),Vector3(-108.87,.93,26.18)],
		["islands-toe",Vector3(-104.26,0,25.21),Vector3(-105.94,.31,26.72)],
		["islands-call",Vector3(Sheet.CALL.x,0,Sheet.APPROACH.z),Sheet.CALL+Vector3.UP*1.53]
	]
