extends "./qa_home_light_motion.gd"
## Launch with --script res://dev/qa_district_light.gd -- --development --five-day-dev
## Inherit the real switch, power, motion, prewarming and flashlight tests.
const Clock=preload("res://scripts/campaign/phone_clock.gd")
const STREET_EYE=Vector3(-131.3,1.72,-53.02)
const STREET_AIM=Vector3(-105.3,3.72,-53.02)

func visit(event: String):
	c.State.FiveDay.enter(c.model,event)
	c.public=c.model.public_view()
	c.update_stage()
	c.five_day.visitors.visuals()

func rendering_checks(lighting):
	await super.rendering_checks(lighting)
	var saved=c.model.data.duplicate(true)
	var old_camera=p.camera.global_transform
	var shadows=game.neighborhood_shadows
	c.model.data.flags.home_lights={}
	await check_street(lighting)
	check_optics(lighting)
	check_alley()
	game.set_neighborhood_shadows(2)
	visit("D4-02")
	await check_windows(lighting)
	if DisplayServer.get_name()!="headless": await check_tunnel()
	game.set_neighborhood_shadows(shadows)
	c.model.data=saved; c.public=c.model.public_view(); c.update_stage()
	c.five_day.alley.visuals()
	p.camera.global_transform=old_camera

func check_street(lighting):
	var home=c.map.get_node("Buildings/HouseA")
	var sun=c.map.get_node("Sun")
	var sky=c.environment.sky
	var lamps=c.neighborhood_environment.lamps
	var paving=c.neighborhood_environment.weather.paving
	var outdoors=c.neighborhood_environment.weather.outdoors
	var cladding=c.neighborhood_environment.weather.cladding
	var gallery=home.get_node("RainGallery")
	check(gallery.get_meta("optical_only",false) and gallery.find_children("*","CollisionObject3D",true,false).is_empty() and gallery.mesh.get_surface_count()<=5,"batched porch fittings leave the active approach clear")
	var home_finishes=home.get_meta("rain_finishes",[])
	check(home_finishes.size()==2 and home_finishes.all(func(m):return m in cladding and m.get_shader_parameter("home").is_equal_approx(home.global_position)),"paint and threshold follow the real house datum")
	var entrance=c.map.get_node("Ground/SiteLandscape/AccessRoutes/A02_DoorWalk")
	var plaza=c.map.get_node("Ground/GardenLandscape/LevelPaving")
	if not plaza.is_visible_in_tree(): plaza=c.five_day.root.get_node("ServiceMaintenanceWell/LevelPaving")
	check(plaza.is_visible_in_tree() and plaza.get_active_material(0) in paving,"weather reaches the actual court after the maintenance cut")
	check(entrance.material_override in paving and paving.all(func(m): return m.get_shader_parameter("dressed") and m.get_shader_parameter("relief")!=null and m.get_shader_parameter("mineral")!=null),"the entrance and cell meshes use the concrete atlas and both of its surface maps")
	var aggregate=plaza.get_active_material(0).get_shader_parameter("aggregate")
	check(aggregate!=null and paving.all(func(m):return m.get_shader_parameter("aggregate")==aggregate and m.get_shader_parameter("map_origin")==c.map.global_position),"court, ramps and pavement use one aggregate in the same survey frame")
	for pair in [["B02/AsphaltDamaged","FuelApron"],["B03/Asphalt","DinerVerge"]]:
		var pad=c.map.get_node("Buildings/"+pair[0]).get_active_material(0)
		var verge=c.map.get_node("Ground/StreetGrades/"+pair[1]).get_active_material(0)
		check(pad in outdoors and verge in outdoors and pad.get_shader_parameter("source_texture")==verge.get_shader_parameter("source_texture") and pad.get_shader_parameter("meters_per_repeat")==verge.get_shader_parameter("meters_per_repeat"),pair[1]+" has no change of grain at the original pad edge")
	var parking=c.map.get_node("Buildings/B05/Parking_lot").get_active_material(0)
	check(parking in outdoors and parking.get_shader_parameter("finish")==5 and parking.get_shader_parameter("source_texture")==preload("res://huaiyin_v6/assets/store/Parking_lot.png"),"B05 retains its original bay and oil markings under the rain")
	check(c.map.get_node("Ground/ShopForecourt/SideLane").get_active_material(0) in outdoors and not c.map.get_node("Ground/ShopForecourt/PlantingShoulder").get_active_material(0) in outdoors,"rain stops at the planted edge, not at the end of the paving")
	var goods=c.map.get_node("Buildings").find_children("RainGoods","MultiMeshInstance3D",true,false)
	check(goods.size()==18 and goods.all(func(g):return g.get_parent() in lamps.towers and g.get_parent().material_override.shader==preload("res://shaders/tenement.gdshader")),"only the eighteen sealed blocks carry the new skins and fittings")
	var residence=c.map.get_node("Buildings/NPCResidence").get_meta("rain_finishes",[])
	check(residence.size()==3 and residence.all(func(m):return m in cladding)
		and lamps.towers.all(func(g):return g.material_override in cladding),"one weather binding for both glazing distances, the apartment and all 18 exterior walls")
	var pipes=c.map.get_node("Buildings/T18/flat_square_concrete/Discharge")
	print("SERVICE_LANE ",pipes.get_aabb())
	check(pipes.get_meta("optical_only",false) and pipes.get_aabb().position.z>=-.15 and pipes.get_aabb().end.z<=.005,"the service wall leaves the alley and line of sight open")
	var ward=c.map.get_node("Buildings/B01/WardRails")
	check(ward.panes.size()==22 and ward.get_child_count()==2 and ward.get_children().all(func(part):return part is MeshInstance3D and part.get_meta("optical_only",false) and part.mesh and part.get_child_count()==0),"all ward windows share two batches without extra solids")
	var municipal=lamps.road+lamps.garden
	var effects=c.map.get_node("Atmosphere").get_child_count()
	check(lamps.road.size()==76 and lamps.garden.size()==24 and lamps.halos.multimesh.instance_count==municipal.size(),"one optical glow per authored road and garden lamp")
	check(municipal.all(func(light):return not light.shadow_enabled and not (light.light_cull_mask & lighting.LAYER)),"street lamps neither cast extra shadows nor illuminate closed rooms")
	var directions={}
	var levels={}
	for event in ["E-01","D1-01","D1-02","D1-04","D1-05","D3-06"]:
		visit(event)
		var at=Clock.text(c.public)
		var weather=c.neighborhood_environment.weather
		var front=weather.forecast()
		check(cladding.all(func(m):return is_equal_approx(m.get_shader_parameter("wetness"),front.y)),at+" sills and step are on the same rain front")
		check(outdoors.all(func(m):return is_equal_approx(m.get_shader_parameter("wetness"),front.y) and is_equal_approx(m.get_shader_parameter("shower"),front.x)),at+" paving and forecourts follow the weather, including a dry save after a wet one")
		if front.y>0.:
			check(weather.lanterns!=null and weather.lanterns!=weather.pools and outdoors.all(func(m):return m.get_shader_parameter("posts")==weather.lanterns and m.get_shader_parameter("exposed")==weather.surface),"low courtyard lamps share the rain mask but not the road height")
		var direction=sun.global_basis.z
		directions[event]=direction
		levels[event]=sun.light_energy
		check(direction.y>0 and direction.is_equal_approx(sky.sky_material.get_shader_parameter("key_direction")),at+" sky disc follows the light above the horizon")
		if event=="D1-01":
			check(lamps.towers.size()==18 and lamps.towers.all(func(f):return f.material_overlay==null),"no window emission on daytime housing")
			check(municipal.all(func(lamp):return not lamp.visible and is_zero_approx(lamp.light_energy)) and not lamps.halos.visible and lamps.lenses.values().all(func(m):return is_zero_approx(m.emission_energy_multiplier)),"morning turns off the source, lens and halo, not just the bulb")
		if event=="D1-04":
			check(sun.light_color.b<.65 and lamps.previous>0. and lamps.previous<1.,"same-day afternoon has warmer side light and dimming controls")
		if event=="D3-06":
			check(lamps.towers.all(func(f):return f.get_instance_shader_parameter("floor_plan").x==f.material_override.get_shader_parameter("block")),"each lit window uses the block that carries it")
			check(municipal.all(func(lamp):return lamp.visible and lamp.light_energy>0) and lamps.halos.visible and lamps.lenses.values().all(func(m):return m.emission_energy_multiplier>0),"night restores both kinds of lamp and their lenses")
			check(lamps.towers.all(func(f):return f.material_overlay==lamps.flats) and lamps.residences.size()==5,"only the decorative blocks gain lit windows")
			var camera_env=c.device_optical_environment()
			check(camera_env!=c.environment and camera_env.sky==sky and camera_env.ambient_light_energy>c.environment.ambient_light_energy,"remote low-light optics share the sky but not the gain")
		await shot("street-"+event,home.to_local(c.ORIGIN+STREET_EYE),home.to_local(c.ORIGIN+STREET_AIM))
		if event in ["D1-01","D1-05"]:
			await shot("station-shop-"+event,home.to_local(c.ORIGIN+Vector3(-3.8,1.45,-67.6)),home.to_local(c.ORIGIN+Vector3(7.2,.94,-71.1)))
			await shot("gate-kerb-"+event,home.to_local(c.ORIGIN+Vector3(-30.9,1.41,-51.7)),home.to_local(c.ORIGIN+Vector3(-30.2,.06,-48.9)))
			await shot("bay-joint-"+event,home.to_local(c.ORIGIN+Vector3(11.72,1.86,-69.52)),home.to_local(c.ORIGIN+Vector3(11.9,.63,-72.45)))
		if event in ["D1-02","D1-04","D3-06"]:
			await shot("post-"+event,home.to_local(c.ORIGIN+Vector3(-13.3,1.72,-.4)),home.to_local(c.ORIGIN+Vector3(-13.25,6,78)))
		if event=="D1-02":
			await shot("grocery-floor",home.to_local(c.ORIGIN+Vector3(11.8,2.23,-75.48)),home.to_local(c.ORIGIN+Vector3(11.6,.7,-78.25)))
			await shot("wash-house-floor",home.to_local(c.ORIGIN+Vector3(-40.75,1.64,-70.33)),home.to_local(c.ORIGIN+Vector3(-41.47,.14,-72.01)))
			await shot("ward-"+event,home.to_local(c.ORIGIN+Vector3(-78.4,1.46,-25.63)),home.to_local(c.ORIGIN+Vector3(-74.6,1.82,-23.17)))
			await shot("turn-"+event,home.to_local(c.ORIGIN+Vector3(-8.65,1.72,44.75)),home.to_local(c.ORIGIN+Vector3(-12.5,9,67)))
	check(directions["D1-01"].x*directions["D1-04"].x<0 and levels["D1-02"]>levels["D1-01"] and levels["D1-01"]>levels["E-01"],"daylight crosses the street, peaking near midday")
	if not shots.is_empty():
		check(shots["street-D3-06"]<shots["street-D1-01"]*.7,"night reads darker at the identical street viewpoint")
	check(c.map.get_node("Atmosphere").get_child_count()==effects and c.neighborhood_environment.lamps==lamps and c.environment.sky==sky,"time changes reuse the same sky and lamp batch")

func check_optics(lighting):
	var thermal=c.handbook.phone.camera_app.thermal_scene
	var lamps=c.neighborhood_environment.lamps
	var optics=[c.map.get_node("Atmosphere/StreetAir"),lamps.halos]+lighting.memory.dust.values()
	optics.append_array(c.map.get_node("Buildings/B01/WardRails").get_children())
	for item in lighting.memory.pools: optics.append(item.mesh)
	for mesh in optics: thermal.register(mesh)
	check(not thermal.entries.is_empty() and optics.all(func(mesh):return mesh.get_meta("optical_only",false) and not thermal.entries.has(mesh.get_instance_id())),"atmospheric effects never become thermal occluders")

func check_alley():
	var lamps=c.neighborhood_environment.lamps
	visit("D2-04")
	var alley=c.five_day.alley
	alley.initialize("D2-04")
	c.public=c.model.public_view()
	for count in [0,1,3]:
		c.public.five_day.world.alley.lamps=count
		alley.visuals()
		check(alley.lenses.size()==3 and alley.lamps.filter(func(light):return light.visible).size()==count and alley.lenses.filter(func(m):return m.emission_energy_multiplier>0.).size()==count and lamps.lenses.Lights_01.emission_energy_multiplier>0.,"alley reveal remains independent at "+str(count)+" lamps")
func check_windows(lighting):
	var sun=c.map.get_node("Sun")
	var east=lighting.windows.filter(func(light):return light.get_meta("screen")=="east")
	var north=lighting.windows.filter(func(light):return light.get_meta("screen")=="north")
	var room=lighting.memory
	var direct=east[0].light_energy
	check(not sun.shadow_enabled and not (sun.light_cull_mask & lighting.LAYER) and direct>0,"shadowless preset still lights the house only through its apertures")
	var eye=Vector3(1.675,2.12,4.25)
	var aim=Vector3(3.35,1.73,.1)
	await shot("bay-open",eye,aim)
	c.public.five_day.world["preparation"]={"boarding":{"east":true}}
	c.five_day.preparation.boarding.visuals()
	lighting.tick()
	check(east.size()==3 and east.all(func(light):return light.light_energy<direct*.15) and north.all(func(light):return is_equal_approx(light.light_energy,direct)),"one fitted screen shades only its three frames")
	check(not room.dust.east.visible and room.dust.west.visible and room.pools.all(func(item):return item.mesh.visible==(item.screen!="east")),"blocked sunlight removes local floor light and dust")
	await shot("bay-boarded",eye,aim)
	if not shots.is_empty(): check(shots["bay-boarded"]<shots["bay-open"],"the screened room actually darkens")
	c.public.five_day.world.preparation.boarding.clear()
	c.five_day.preparation.boarding.visuals()
	lighting.tick()
	check(room.dust.east.visible and is_equal_approx(east[0].light_energy,direct),"restoring an earlier snapshot restores light without advancing time")
	var spill=room.patio.light_energy
	c.public.five_day.world["night"]={"glass_fixed":true}
	lighting.tick()
	check(room.patio.light_energy>0 and room.patio.light_energy<spill,"patching one sliding leaf retains indirect light from the other")

func check_tunnel():
	var home=c.map.get_node("Buildings/HouseA")
	var track=c.map.get_node("Underground/DistantTrackTunnels")
	var cap=track.get_node("West/BlackTermination")
	var end=cap.to_global(cap.get_aabb().get_center())
	var eye=end+end.direction_to(track.get_node("East/BlackTermination").global_position)*42.
	var air=c.map.get_node("Atmosphere/StreetAir")
	await shot("track",home.to_local(eye),home.to_local(end))
	air.hide()
	await shot("track-reference",home.to_local(eye),home.to_local(end))
	air.show()
	check(end.y< -2. and absf(shots.track-shots["track-reference"])<.003,"street haze leaves the underground tunnel as dark as the unfiltered view")
