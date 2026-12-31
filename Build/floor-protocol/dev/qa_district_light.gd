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
	check(home_finishes.size()==3 and home_finishes.all(func(m):return m in cladding and m.get_shader_parameter("home").is_equal_approx(home.global_position))
		and home_finishes.any(func(m):return m.shader==preload("res://shaders/river_clapboard.gdshader"))
		and home_finishes.any(func(m):return m.shader==preload("res://shaders/threshold.gdshader")),"paint, threshold and slate follow the real house datum")
	check_roofs(cladding)
	check_services(cladding)
	check_window_ranges()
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
	var flats=c.map.get_meta("walkup_facades",{}).values()
	check(flats.size()==5 and flats.all(func(m):return m in lamps.residences and m in cladding and not m.next_pass),
		"the same five opaque walk-up materials receive dusk, single-pass aerial perspective and weather")
	var ring=c.map.get_node("Backdrop/DistantCity")
	var belt=ring.transform*ring.get_aabb()
	check(ring.material_override==lamps.skyline and belt.size.x>2180. and belt.size.z>2180. and lamps.skyline.render_priority<c.neighborhood_environment.air.render_priority-1,
		"the skyline clears every physical block, behind the window glass")
	check(goods.size()==18 and goods.all(func(g):return g.get_parent() in lamps.towers and g.get_parent().material_override.shader==preload("res://shaders/tenement.gdshader")),"only the eighteen sealed blocks carry the new skins and fittings")
	var residence=c.map.get_node("Buildings/NPCResidence").get_meta("rain_finishes",[])
	var galleries=c.map.get_node("Buildings/NPCResidence/Verandas")
	check(residence.size()==5 and residence.all(func(m):return m in cladding)
		and galleries.get_node("Landings").material_override in residence and galleries.get_node("BalconyGlass").material_override in residence
		and lamps.towers.all(func(g):return g.material_override in cladding),"one weather binding for both glazing distances, the apartment and all 18 exterior walls")
	var pipes=c.map.get_node("Buildings/T18/flat_square_concrete/Discharge")
	print("SERVICE_LANE ",pipes.get_aabb())
	check(pipes.get_meta("optical_only",false) and pipes.get_aabb().position.z>=-.15 and pipes.get_aabb().end.z<=.005,"the service wall leaves the alley and line of sight open")
	var ward=c.map.get_node("Buildings/B01/WardRails")
	check(ward.panes.size()==22 and ward.get_child_count()==2 and ward.get_children().all(func(part):return part is MeshInstance3D and part.get_meta("optical_only",false) and part.mesh and part.get_child_count()==0),"all ward windows share two batches without extra solids")
	check_clinic(ward,cladding)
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
		var horizon=sky.sky_material.get_shader_parameter("horizon")
		check(weather.reflections.all(func(m):return m.get_shader_parameter("window_horizon")==horizon),
			at+" glass reflects the current sky, including rain and dusk")
		var fraction=lamps.flats.get_shader_parameter("lit_fraction")
		check((lamps.residences+lamps.brick_windows+[lamps.skyline]).all(func(m):return is_equal_approx(m.get_shader_parameter("lit_fraction"),fraction)),
			at+" the same room schedule reaches brick, tile, distant proxies and sky")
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
		if event=="D1-05":
			check((municipal+lamps.lodges).all(func(l):return not l.visible and is_zero_approx(l.light_energy))
				and not lamps.halos.visible and lamps.opal and is_zero_approx(lamps.opal.emission_energy_multiplier)
				and lamps.lenses.values().all(func(m):return is_zero_approx(m.emission_energy_multiplier)),"the outage reaches the park, both lamp types, glass and halos")
			check(is_zero_approx(fraction) and is_zero_approx(c.neighborhood_environment.air.get_shader_parameter("lamp_power"))
				and outdoors.all(func(m):return is_zero_approx(m.get_shader_parameter("street"))),"no lit flats or phantom lamps in the wet court and road")
			check(is_zero_approx(sky.sky_material.get_shader_parameter("afterglow")) and sky.sky_material.get_shader_parameter("sky_fill")<.3
				and weather.batch.material_override.get_shader_parameter("evening")==1.,"no sunset fill behind the rain; the drops retain night colour")
			check(lamps.adverts.size()==43 and lamps.adverts.all(func(m):return m.get_shader_parameter("blackout")),"both faces, seven landings and all street prints stay abnormal even on dead circuits")
			check(c.map.get_node("TillFittings/Downlight").visible,"the generator still leads to the flashlight counter")
			if "--evidence" in OS.get_cmdline_user_args():
				for path in ["StreetAds/Laundry","StreetAds/Mirror","StreetAds/Portrait","DistrictScreens/Landing1","DistrictScreens/NorthRoadBack"]:
					var pane=c.map.get_node(path+"/Enamel")
					await shot("outage-"+str(pane.get_parent().name),home.to_local(pane.global_position+pane.global_basis.z*2.4),home.to_local(pane.global_position))
		if event=="D3-06":
			check(fraction>0. and lamps.adverts.all(func(m):return not m.get_shader_parameter("blackout")),"an ordinary working night is not a district power failure")
			check(lamps.towers.all(func(f):return f.get_instance_shader_parameter("floor_plan").x==f.material_override.get_shader_parameter("block")),"each lit window uses the block that carries it")
			check(municipal.all(func(lamp):return lamp.visible and lamp.light_energy>0) and lamps.halos.visible and lamps.lenses.values().all(func(m):return m.emission_energy_multiplier>0),"night restores both kinds of lamp and their lenses")
			check(lamps.towers.all(func(f):return f.material_overlay==lamps.flats) and lamps.residences.size()==5,"only the decorative blocks gain lit windows")
			var camera_env=c.device_optical_environment()
			check(camera_env!=c.environment and camera_env.sky==sky and camera_env.ambient_light_energy>c.environment.ambient_light_energy,"remote low-light optics share the sky but not the gain")
		await shot("street-"+event,home.to_local(c.ORIGIN+STREET_EYE),home.to_local(c.ORIGIN+STREET_AIM))
		if event in ["D1-01","D3-06"] and "--evidence" in OS.get_cmdline_user_args():
			# Face the actual disc above the roof line at both ends of the day.
			var high_eye=c.ORIGIN+Vector3(-131.3,32.,-53.02)
			await shot("sky-"+event,home.to_local(high_eye),home.to_local(high_eye+direction*60.))
			# Approach the same west-facing screen across both old cutoff bands.
			var centre=c.map.get_node("Buildings/B09/Mesh_22").global_position
			for distance in [81.,69.,48.,36.,8.,1.5]:
				var eye=centre+Vector3(-1.,.08,-.18).normalized()*distance
				await shot("camp-window-%s-%s"%[event,distance],home.to_local(eye),home.to_local(centre))
			await shot("outer-court-"+event,home.to_local(c.ORIGIN+Vector3(-126.,11.8,-110.4)),home.to_local(c.ORIGIN+Vector3(-169.,13.,-135.)))
			await shot("outer-brick-"+event,home.to_local(c.ORIGIN+Vector3(-107.,5.7,120.5)),home.to_local(c.ORIGIN+Vector3(-114.,13.,159.)))
			await shot("outer-belt-"+event,home.to_local(c.ORIGIN+Vector3(20.,31.,16.)),home.to_local(c.ORIGIN+Vector3(52.,36.,-422.)))
		if event in ["D1-01","D1-05"]:
			await shot("porch-gable-"+event,Vector3(-4.62,2.07,15.74),Vector3(-.27,5.89,6.83))
			await shot("valley-"+event,Vector3(-6.64,11.23,7.85),Vector3(-3.44,6.11,2.418))
			await shot("station-shop-"+event,home.to_local(c.ORIGIN+Vector3(-3.8,1.45,-67.6)),home.to_local(c.ORIGIN+Vector3(7.2,.94,-71.1)))
			await shot("gate-kerb-"+event,home.to_local(c.ORIGIN+Vector3(-30.9,1.41,-51.7)),home.to_local(c.ORIGIN+Vector3(-30.2,.06,-48.9)))
			await shot("bay-joint-"+event,home.to_local(c.ORIGIN+Vector3(11.72,1.86,-69.52)),home.to_local(c.ORIGIN+Vector3(11.9,.63,-72.45)))
		if event in ["D1-02","D1-04","D3-06"]:
			await shot("post-"+event,home.to_local(c.ORIGIN+Vector3(-13.3,1.72,-.4)),home.to_local(c.ORIGIN+Vector3(-13.25,6,78)))
		if event=="D1-02":
			await shot("yard-east",home.to_local(c.ORIGIN+Vector3(-44.59,1.77,38.1)),home.to_local(c.ORIGIN+Vector3(-47.36,1.23,35.03)))
			await shot("yard-braces",home.to_local(c.ORIGIN+Vector3(-45.22,1.67,48.4)),home.to_local(c.ORIGIN+Vector3(-48.89,2.21,44.9)))
			await shot("yard-distant",home.to_local(c.ORIGIN+Vector3(37.,23.,48.8)),home.to_local(c.ORIGIN+Vector3(-49.,5.78,44.)))
			await shot("grocery-floor",home.to_local(c.ORIGIN+Vector3(11.8,2.23,-75.48)),home.to_local(c.ORIGIN+Vector3(11.6,.7,-78.25)))
			await shot("wash-house-floor",home.to_local(c.ORIGIN+Vector3(-40.75,1.64,-70.33)),home.to_local(c.ORIGIN+Vector3(-41.47,.14,-72.01)))
			await shot("ward-"+event,home.to_local(c.ORIGIN+Vector3(-78.4,1.46,-25.63)),home.to_local(c.ORIGIN+Vector3(-74.6,1.82,-23.17)))
			await shot("clinic-sill",home.to_local(ward.to_global(Vector3(-3.92,1.48,-11.73))),home.to_local(ward.to_global(Vector3(-5.,1.73,-10.))))
			await shot("clinic-entry",home.to_local(ward.to_global(Vector3(6.91,1.7,17.46))),home.to_local(ward.to_global(Vector3(.2,3.05,10.))))
			await shot("clinic-ferry",home.to_local(ward.to_global(Vector3(-4.27,1.58,4.23))),home.to_local(ward.to_global(Vector3(-4.537,1.755,2.05))))
			await shot("clinic-doors",home.to_local(ward.to_global(Vector3(.07,1.54,2.83))),home.to_local(ward.to_global(Vector3(2.,1.32,.98))))
			await shot("clinic-threshold",home.to_local(ward.to_global(Vector3(1.09,1.34,11.44))),home.to_local(ward.to_global(Vector3(-.16,.06,9.51))))
			await shot("clinic-hall",home.to_local(ward.to_global(Vector3(-.05,1.61,9.79))),home.to_local(ward.to_global(Vector3(-.64,1.42,1.47))))
			await shot("clinic-entry-strips",home.to_local(ward.to_global(Vector3(-.06,1.62,9.98))),home.to_local(ward.to_global(Vector3(-.08,.39,5.982))))
			await shot("clinic-rise",home.to_local(ward.to_global(Vector3(-.33,1.57,1.61))),home.to_local(ward.to_global(Vector3(-.16,1.47,-3.1))))
			await shot("clinic-stair-edge",home.to_local(ward.to_global(Vector3(-1.01,3.15,-5.92))),home.to_local(ward.to_global(Vector3(.53,3.75,-3.75))))
			await shot("clinic-inlay",home.to_local(ward.to_global(Vector3(.17,4.77,2.77))),home.to_local(ward.to_global(Vector3(-.03,4.64,-3.69))))
			await shot("clinic-second-landing",home.to_local(ward.to_global(Vector3(1.16,4.77,-.81))),home.to_local(ward.to_global(Vector3(.27,4.82,3.54))))
			await shot("clinic-test-strips",home.to_local(ward.to_global(Vector3(.643,4.77,-1.374))),home.to_local(ward.to_global(Vector3(.15,3.612,1.64))))
			await shot("clinic-diagnostics",home.to_local(ward.to_global(Vector3(-6.38,4.77,-2.32))),home.to_local(ward.to_global(Vector3(-5.81,4.44,-6.23))))
			await shot("clinic-station",home.to_local(ward.to_global(Vector3(1.1,7.97,-.92))),home.to_local(ward.to_global(Vector3(-.52,7.85,3.33))))
			await shot("clinic-bed-strips",home.to_local(ward.to_global(Vector3(.46,7.98,-1.46))),home.to_local(ward.to_global(Vector3(-.16,6.93,2.637))))
			await shot("clinic-ward-door",home.to_local(ward.to_global(Vector3(-2.66,7.95,2.93))),home.to_local(ward.to_global(Vector3(-5.37,7.61,5.03))))
			await shot("clinic-ward",home.to_local(ward.to_global(Vector3(-4.32,7.97,5.56))),home.to_local(ward.to_global(Vector3(-9.91,7.67,5.67))))
			await shot("clinic-foot-tags",home.to_local(ward.to_global(Vector3(6.56,7.95,6.12))),home.to_local(ward.to_global(Vector3(8.68,7.55,3.38))))
			await shot("clinic-training",home.to_local(ward.to_global(Vector3(-5.535,7.96,-5.35))),home.to_local(ward.to_global(Vector3(-9.97,7.615,-6.04))))
			await shot("clinic-telephone",home.to_local(ward.to_global(Vector3(-2.12,7.97,1.93))),home.to_local(ward.to_global(Vector3(-4.84,7.76,2.13))))
			await shot("clinic-roof",home.to_local(ward.to_global(Vector3(-22.,18.,11.7))),home.to_local(ward.to_global(Vector3(-.4,7.6,-2.))))
			await shot("clinic-distance",home.to_local(ward.to_global(Vector3(-69.,16.9,27.))),home.to_local(ward.to_global(Vector3(0,5.1,0))))
			await shot("turn-"+event,home.to_local(c.ORIGIN+Vector3(-8.65,1.72,44.75)),home.to_local(c.ORIGIN+Vector3(-12.5,9,67)))
	check(directions["D1-01"].x*directions["D1-04"].x<0 and levels["D1-02"]>levels["D1-01"] and levels["D1-01"]>levels["E-01"],"daylight crosses the street, peaking near midday")
	if not shots.is_empty():
		check(shots["street-D3-06"]<shots["street-D1-01"]*.7,"night reads darker at the identical street viewpoint")
	await check_power_change(lighting,home,lamps)
	await check_tv_supply(lighting,home)
	check(c.map.get_node("Atmosphere").get_child_count()==effects and c.neighborhood_environment.lamps==lamps and c.environment.sky==sky,"time changes reuse the same sky and lamp batch")

func check_power_change(lighting,home,lamps):
	visit("D4-03")
	var eye=home.to_local(c.ORIGIN+STREET_EYE)
	var aim=home.to_local(c.ORIGIN+STREET_AIM)
	var panel=c.map.get_node("DistrictScreens/GardenSmile/Enamel")
	var art=panel.material_override
	var centre=home.to_local(panel.global_position)
	var near=home.to_local(panel.global_position+panel.global_basis.z*1.8)
	# Same clock, sky material, lens and weather. Hold the shutter beyond
	# its normal fade-out, then release it without restoring the feed.
	art.set_shader_parameter("cue",4.)
	for state in ["on","cut","restored"]:
		var cut=state=="cut"
		c.public.power=0. if cut else 120.
		lighting.tick()
		check(lamps.blackout==cut and lamps.halos.visible!=cut and lamps.adverts.all(func(m):return m.get_shader_parameter("blackout")==cut),"same-minute refresh: "+state)
		await shot("road-"+state,eye,aim)
		await shot("smile-"+state,near,centre)
		if cut:
			art.set_shader_parameter("cue",-1.)
			lighting.tick()
			check(art.get_shader_parameter("blackout"),"ending a sighting cannot cancel a district outage")
			await shot("smile-released",near,centre)
			art.set_shader_parameter("cue",4.)
	art.set_shader_parameter("cue",-1.)
	if not shots.is_empty():
		check(shots["road-cut"]>.01 and shots["road-cut"]<shots["road-on"]*.8 and absf(shots["road-restored"]-shots["road-on"])<.025,"the street darkens and recovers in the same minute")
		check(shots["smile-cut"]>.005 and shots["smile-cut"]<shots["smile-on"]*.55 and shots["smile-released"]<shots["smile-on"]*.55,"the abnormal print stays dim beyond the shutter cycle and after release")
		check(absf(shots["smile-restored"]-shots["smile-on"])<.025,"normal advertising resumes with the original backlight")

func check_tv_supply(lighting,home):
	# Keep the four paddles closed and the sets off. A supply transition,
	# not an hour change or a tuner action, must invalidate the idle glass.
	var tv=c.five_day.tv
	var west=tv.screens.filter(func(screen):return screen.name=="TV_03_001")
	check(tv.bindings.size()==4 and west.size()==1,"four idle televisions and the west bedroom")
	if west.is_empty(): return
	var prior=p.camera.global_transform
	var switches=c.public.flags.home_lights
	c.public.flags.home_lights=switches.duplicate()
	for room in tv.silver.ROOMS.values(): c.public.flags.home_lights[lighting.PREFIX+room[0]]=true
	var centre=west[0].node.to_global(west[0].point)
	var eye=centre+west[0].front*1.49+Vector3.UP*.16
	var before=Vector3.ZERO
	for state in ["on","cut","restored"]:
		var cut=state=="cut"
		c.public.power=0. if cut else 120.
		lighting.tick()
		tv.visuals()
		var sky=lighting.memory.sky_in_glass
		if state=="on": before=sky
		check(sky.length()>0. and (sky.length()<before.length() if cut else sky.is_equal_approx(before)),"the dim street return follows the supply: "+state)
		check(tv.last_signal=="off" and tv.viewport.render_target_update_mode==SubViewport.UPDATE_DISABLED,"no broadcast or decoder during the circuit change: "+state)
		for b in tv.bindings:
			var ink=b.material
			check(not ink.get_shader_parameter("powered") and ink.get_shader_parameter("lamplit")!=cut and ink.get_shader_parameter("sky").is_equal_approx(sky),"ceiling and window reflections: "+str(b.node.name)+" "+state)
		await shot("idle-tv-"+state,home.to_local(eye),home.to_local(centre))
	c.public.flags.home_lights=switches
	lighting.tick()
	tv.visuals()
	p.camera.global_transform=prior

func check_roofs(cladding: Array):
	var roofs=preload("res://scripts/campaign/river_roofs.gd")
	var shared=c.map.get_node("Buildings/A02/SlateWork").mesh
	for key in ["A02","A03"]:
		var house=c.map.get_node("Buildings/"+key)
		var metal=house.get_node("SlateWork")
		var slate=metal.material_override
		var count=0
		for path in roofs.SHEETS:
			var part=house.get_node_or_null(path)
			if not part: continue
			for i in part.mesh.get_surface_count():
				if part.get_active_material(i)==slate and part.visibility_range_end==0.: count+=1
		check(count==5 and slate in cladding and slate.shader==roofs.SLATE and slate.get_shader_parameter("lodgings")==(key=="A03")
			and metal.mesh==shared and shared.get_surface_count()==1 and metal.get_child_count()==0
			and metal.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,key+" five weathered roof planes, one shared set of receding caps")

func check_services(cladding: Array):
	var utility=preload("res://scripts/campaign/service_corner.gd")
	var booth=c.map.get_node("Buildings/A07")
	var tower=c.map.get_node("Buildings/A08")
	var west=booth.get_node("SideWall_002")
	var east=booth.get_node("EastFlutes")
	var panel=west.get_active_material(0)
	check(east.mesh==west.mesh and east.get_active_material(0)==panel and panel in cladding
		and east.transform.is_equal_approx(Transform3D(Basis.from_scale(Vector3(-1,1,1)),Vector3.ZERO)*west.transform)
		and not east.has_node("AssetCollision"),"A07 folded sides share the pressing, with no second collision in the service opening")
	var platform=booth.get_node("FrontPlatform").get_active_material(0)
	check(platform==booth.get_node("SidePlatform").get_active_material(0) and platform in cladding
		and platform.get_shader_parameter("finish")==utility.DECK and platform.get_shader_parameter("relief")!=null
		and booth.get_node("Base_002").visibility_range_end==0.,"A07 fronts, three flights and side landing share the measured wet tread; the solid backing never drops")
	var stand=tower.get_node("Standpipe")
	var stock=tower.get_children().filter(func(piece):return piece is MeshInstance3D and piece.has_meta("source_node"))
	check(stock.size()==38 and stock.all(func(piece):return not piece.visible and piece.has_node("AssetCollision"))
		and stand.is_visible_in_tree() and stand.visibility_range_end==0. and stand.mesh.get_surface_count()==1
		and stand.mesh.surface_get_array_index_len(0)==5034 and stand.get_aabb().end.y>11.52
		and stand.material_override in cladding and utility.NAMES.all(func(key):return stand.material_override.get_shader_parameter(key)!=null),
		"A08 keeps the original six sheets and all 1,678 triangles together from the feet to the roof")
	for piece in [booth.get_node("RoofReturns"),tower.get_node("TiePlates")]:
		check(piece.get_meta("optical_only",false) and piece.mesh.get_surface_count()==1 and piece.visibility_range_end<50.
			and piece.get_child_count()==0,"one receding service trim without extra bodies: "+str(piece.name))

func check_window_ranges():
	var buildings=c.map.get_node("Buildings")
	var camp=buildings.get_node("B09")
	var sky_panes=c.neighborhood_environment.weather.reflections
	var screen=camp.get_node("Mesh").get_active_material(0)
	var nets=camp.find_children("Mesh*","MeshInstance3D",false,false)
	var doors=camp.find_children("Door_Mesh*","MeshInstance3D",false,false)
	var surrounds=camp.find_children("Frame_Windows*","MeshInstance3D",false,false)
	var jambs=camp.find_children("Frame_Door*","MeshInstance3D",false,false)
	var cloth=camp.find_children("Curtain*","MeshInstance3D",false,false)
	var air=c.neighborhood_environment.air
	check(screen in sky_panes and screen.get_shader_parameter("flyscreen")
		and screen.get_shader_parameter("screen_mask")==preload("res://huaiyin_v6/assets/trailer/Mesh.png")
		and nets.size()==41 and nets.all(func(n):return n.get_active_material(0)==screen)
		and doors.size()==6 and doors.all(func(n):return n.get_active_material(2)==screen and n.get_active_material(0)!=screen and n.get_active_material(1)!=screen),
		"all six trailers share a filtered screen, without painting over the door hardware")
	check(surrounds.size()==42 and jambs.size()==12 and cloth.size()==24
		and (surrounds+jambs+nets+doors+cloth).all(func(n):return n.visibility_range_end==0.)
		and cloth.all(func(n):return n.get_active_material(0).render_priority<air.render_priority),
		"screen, frame and curtains stay together; fabric receives street haze before the pane")
	for pair in [["BoardingHouse","Terracotta"],["PottingHouse","SeedHouse"]]:
		var lodge=buildings.get_node("ParkLodges/"+pair[0])
		var pane=lodge.get_node("Glazing")
		check(pane.material_override in sky_panes and pane.visibility_range_end==0. and lodge.get_node(pair[1]).visibility_range_end==0.,
			pair[0]+" glazing stays with its opening beyond 80 m")
	var rows=c.map.get_meta("transparent_building_windows",[]).filter(func(row):
		return str(row.path).begins_with("Buildings/") and not str(row.path).begins_with("Buildings/B01/"))
	check(rows.size()==57 and rows.all(func(row):
		var pane=c.map.get_node_or_null(row.path)
		return pane and pane.visibility_range_end==0. and pane.get_active_material(row.surface) in sky_panes),
		"all above-ground panes without a distant replacement remain fitted, including hinged doors")
	for key in ["A02/Glass_006","A03/Glass_007","HouseA/Door_garden_door_left/garden_gate"]:
		var sheet=buildings.get_node(key)
		check(sheet.visibility_range_end==0. and sheet.get_active_material(1 if key.ends_with("garden_gate") else 0) in sky_panes,
			key+" keeps its near and distant weather")

func check_clinic(ward,cladding: Array):
	var upper=ward.get_parent().get_node("HospitalUpper")
	var shell=upper.get_node("ClinicShell")
	var sills=ward.get_parent().get_node("WardSills")
	var far=upper.get_node("DistantWard")
	var front=TriangleMesh.new()
	front.create_from_faces(shell.mesh.get_faces())
	var cover=TriangleMesh.new()
	cover.create_from_faces(far.mesh.get_faces())
	var hits=0
	for i in sills.multimesh.instance_count:
		var pose=sills.multimesh.get_instance_transform(i)
		var a=pose.origin+pose.basis.z*.42
		var b=pose.origin-pose.basis.z*.11
		if front.intersect_segment(a,b).is_empty() and not cover.intersect_segment(a,b).is_empty(): hits+=1
	check(hits==70 and sills.multimesh.instance_count==70,"22 ground-floor and 48 upper panes: real apertures near, complete street-facing panes at distance")
	var open_entry=true
	for x in [-1.86,0.,1.86]:
		for h in [.16,1.72,2.31]:
			if not front.intersect_segment(Vector3(x,h,12.),Vector3(x,h,9.5)).is_empty(): open_entry=false
	check(open_entry,"3.76 m hospital opening clear under the original enamel sign")
	check(shell.material_override in cladding and shell.visibility_range_end==0. and far.visibility_range_begin>=40.
		and far.visibility_range_begin+far.visibility_range_begin_margin<55. and sills.visibility_range_end==64.
		and [shell,sills,far].all(func(part):return part.get_meta("optical_only",false) and part.get_child_count()==0 and part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF),"clinic roof and wall stay, original modules retire behind the far screen, no extra shadow pass")
	var shared=ward.get_parent().get_node("Tile_Wall_Window").get_active_material(1)
	check(ward.get_children().all(func(n):return n.visibility_range_end>far.visibility_range_begin+far.visibility_range_begin_margin)
		and shared.get_shader_parameter("pane_end")<=71.,"ward curtains stay until the distant backing covers all openings; glass blends out before its tiles")
	var matched=0
	for level in ["Floor2","Floor3"]:
		for tile in upper.get_node(level).get_children():
			if tile.get_meta("hospital_source_part","")=="Tile_Wall_Window" and tile.get_active_material(1)==shared: matched+=1
	check(matched==48 and shared in cladding,"all three clinic floors use the same weathered glass")
	check_ward_walls(ward.get_parent(),sills.multimesh,shared)
	check_clinic_fit(ward.get_parent(),upper)
	check_clinic_routes(ward.get_parent())
	check_clinic_deck(ward.get_parent(),upper)

func check_clinic_fit(house: Node3D,upper: Node3D):
	var fit=preload("res://scripts/campaign/clinic_fit.gd")
	var decks=[house,upper.get_node("Floor2"),upper.get_node("Floor3")]
	var sheets=[{"hall":4,"outpatient":2,"wait":2},{"lab":4,"wait":2},{"inpatient":4}]
	for deck in decks.size():
		var floor_name=fit.FLOORS[deck]
		var rows: Array=fit.SURVEY.get_meta(floor_name+"_lights")
		var fitted=decks[deck].get_node_or_null("Clinic2013")
		for sheet in sheets[deck]:
			var finish="vinyl_"+sheet
			var tape=fitted.get_node_or_null(floor_name+"_Art_"+finish) as MeshInstance3D if fitted else null
			var coat=tape.material_override as ShaderMaterial if tape else null
			# Each print occupies a single quad; count all 14 arrows
			# and the four queue lines, not just the six texture batches.
			check(coat and coat.get_shader_parameter("plate")==load(fit.ROOT+finish+".png")
				and tape.mesh.get_surface_count()==1 and tape.mesh.surface_get_array_index_len(0)==6*sheets[deck][sheet]
				and absf(tape.get_aabb().get_center().y-.005)<.002, floor_name+" directional floor print: "+sheet)
		var matched=0
		for i in rows.size():
			var row=rows[i]
			if not fitted: break
			var light=fitted.get_node_or_null("Ballast"+str(i)) as SpotLight3D
			if (light and row.size()==4 and light.position.is_equal_approx(row[0])
				and is_equal_approx(light.spot_range,row[1]) and is_equal_approx(light.light_energy,row[2])
				and light.light_color.is_equal_approx(Color(row[3]))): matched+=1
		check(matched==rows.size() and matched>0,"all surveyed positions, ranges, energies and tints for "+floor_name)

func check_clinic_routes(house: Node3D):
	var survey=preload("res://assets/clinic_2013/survey.tres")
	var doors: PackedVector3Array=survey.get_meta("thresholds").duplicate()
	check(doors.size()==36 and c.map.get_meta("clinic_navigation",0)==survey.get_meta("triangles").size()/3,"installed all surveyed portal runs and the connected three-storey navmesh")
	var space=house.get_world_3d().direct_space_state
	var route=NavigationPathQueryParameters3D.new()
	route.map=c.map.get_node("Navigation").neighborhood_map
	route.path_search_max_polygons=32768
	route.start_position=house.to_global(Vector3(0,.08,10.32))
	var result=NavigationPathQueryResult3D.new()
	var capsule=c.residential_space.query(route.start_position)
	capsule.shape.radius=.30
	var counts=[0,0,0]
	for at in doors:
		counts[int(at.y/3.2)]+=1
		capsule.transform.origin=house.to_global(at+Vector3.UP*.89)
		check(space.intersect_shape(capsule,1).is_empty(),"a standing visitor fits the real opening "+str(at))
	check(counts==[12,12,12],"thresholds distributed between outpatient, diagnostics, ward; pass-through windows are not doors")
	# Query the real foot of each cot, not just the point in the doorway.
	# The two rear corners serve different purposes: beds only on the east.
	var numbers=[]
	var floor_three=house.get_node("HospitalUpper/Floor3")
	for bed in floor_three.get_children():
		if bed.get_meta("hospital_prop","")!="bed_hospital": continue
		var no=int(bed.get_meta("inpatient_number",0))
		numbers.append(no)
		var model=bed.find_children("*","MeshInstance3D",true,false)[0]
		var pose: Transform3D=bed.transform*model.transform
		var centre: Vector3=(pose*model.get_aabb()).get_center()
		check((centre.x<0.)==(no<=12) and (centre.z<0.)==(no>=16),"number on the correct side of the desk: "+str(no))
		var foot=centre-pose.basis.x.normalized()*1.72
		doors.append(Vector3(foot.x,6.48,foot.z))
	numbers.sort()
	check(numbers==range(11,19),"eight distinct beds in the nursing unit")
	for x in [-6.,-8.96,-11.22]: doors.append(Vector3(x,6.48,-5.829))
	# A reachable upper floor is not enough: no diagonal link across the
	# well, no furniture or retained box overhead in either walking lane.
	for level in 2:
		var bottom=level*3.2
		var mid=bottom+1.6
		doors.append(Vector3(0,mid+.08,-5.72))
		var clear=true
		for x in [-1.38,-1.,-.62,.62,1.,1.38]:
			for step in 21:
				var fraction=step*.05
				var at=Vector3(x,mid+signf(x)*(1.-fraction)*1.6,-1.5-3.2*fraction)
				capsule.transform.origin=house.to_global(at+Vector3.UP*.97)
				if not space.intersect_shape(capsule,1).is_empty(): clear=false
		for step in 21:
			var at=Vector3(-1.38+.138*step,mid,-5.72)
			capsule.transform.origin=house.to_global(at+Vector3.UP*.97)
			if not space.intersect_shape(capsule,1).is_empty(): clear=false
		check(clear,"two clear lanes and a full standing turn above floor "+str(level+1))
	var stands: Dictionary=survey.get_meta("stations")
	for key in stands: doors.append(stands[key][1])
	for at in doors:
		route.target_position=house.to_global(at)
		NavigationServer3D.query_path(route,result)
		var path=result.path
		check(path.size()>=2 and path[0].distance_to(route.start_position)<.25 and path[-1].distance_to(route.target_position)<.26,
			"continuous path from the public approach to "+str(at))

func check_clinic_deck(house: Node3D,upper: Node3D):
	var hall=house.get_node("ClinicFloor")
	var stairs=upper.get_node("ClinicSteps")
	var finish=hall.material_override
	var tiled=0
	for part in upper.find_children("*Batch","MultiMeshInstance3D",true,false):
		if part.material_override==finish: tiled+=part.multimesh.instance_count
	check(hall.mesh.get_surface_count()==1 and stairs.mesh.get_surface_count()==1
		and stairs.material_override==finish and tiled==450 and finish.get_shader_parameter("origin_m").is_equal_approx(house.global_position),
		"lobby and new landing seams share a datum with all four original upper tile batches")
	var ground=TriangleMesh.new()
	ground.create_from_faces(hall.mesh.get_faces())
	check(on_deck(ground,Vector3(1.64,0,9.991)) and on_deck(ground,Vector3(-9.45,0,1.97))
		and ground.intersect_segment(Vector3(0,2.3,-3.8),Vector3(0,2.7,-3.8)).is_empty()
		and not ground.intersect_segment(Vector3(2.06,2.3,-3.8),Vector3(2.06,2.7,-3.8)).is_empty(),
		"flush lobby and side passage; ceiling stops at the original well")
	var faces=TriangleMesh.new()
	faces.create_from_faces(stairs.mesh.get_faces())
	var treads=0
	var joints=0
	for level in 2:
		var floor_node=house if level==0 else upper.get_node("Floor2")
		var run=upper.get_node("Stair"+str(level+1)+"/Turnback")
		check(run.has_node("Rise") and run.has_node("Return") and run.has_node("Turn")
			and upper.has_node("Floor"+str(level+2)+"/LandingSlabs"),"paired ramps and landing bodies on "+str(level+1))
		var stone=TriangleMesh.new()
		var rails=TriangleMesh.new()
		var parts=PackedVector3Array()
		for key in ["CastStone","Body","Wood","Chrome"]:
			var part=floor_node.get_node("Clinic2013/switchback_"+key)
			var batch: MultiMesh=part.multimesh
			var vertices=batch.get_instance_transform(0)*batch.mesh.get_faces()
			if key=="CastStone": stone.create_from_faces(vertices)
			else: parts.append_array(vertices)
		rails.create_from_faces(parts)
		var clear=true
		for side in [-1.,1.]:
			for i in 10:
				var y=(1.6 if side>0 else 0.)+(i+1)*.16
				var z=(-4.7 if side>0 else -1.5)+side*(i+.75)*.32
				var step=Vector3(side*1.005,y,z)
				if on_deck(stone,step+Vector3.LEFT*.77) and on_deck(stone,step) and on_deck(stone,step+Vector3.RIGHT*.77): treads+=1
				for height in [.29,.77,.93,1.02,1.69]:
					var at=step+Vector3.UP*height
					if not rails.intersect_segment(at-Vector3.RIGHT*.65,at+Vector3.RIGHT*.65).is_empty(): clear=false
			for z in [-4.705,-5.69,-6.47]:
				if on_deck(stone,Vector3(side,1.6,z)): joints+=1
			for z in [-9.4,-6.812,-1.488,-.007]:
				if on_deck(faces,Vector3(side*1.59,(level+1)*3.2,z)): joints+=1
		check(clear and on_deck(stone,Vector3(0,1.6,-5.68)),"level turn, timber grips and brackets outside clear width "+str(level+1))
		check(not on_deck(faces,Vector3(.02,(level+1)*3.2,-4.56)),"no false floor in stairwell "+str(level+1))
	check(treads==40 and joints==28,"four ten-riser flights, two turning platforms and four floor returns")

func on_deck(faces: TriangleMesh,at: Vector3) -> bool:
	var hit=faces.intersect_segment(at+Vector3.UP*.025,at-Vector3.UP*.025)
	return not hit.is_empty() and hit.position.distance_to(at)<.001

func check_ward_walls(house: Node3D,sills: MultiMesh,glass: Material):
	var decks=[house,house.get_node("HospitalUpper/Floor2"),house.get_node("HospitalUpper/Floor3")]
	var panels=[]
	var replaced=0
	var frames=0
	var landings=0
	var headers=0
	var cards={}
	var expected=["康复训练室","16—18床","11—12床","13—15床"]
	for i in decks.size():
		var run=decks[i].get_node("WardWalls")
		var skin=run.material_override
		var faces=TriangleMesh.new()
		faces.create_from_faces(run.mesh.get_faces())
		panels.append(faces)
		check(run.visible and run.mesh.get_surface_count()==1 and run.get_child_count()==0
			and skin.shader==preload("res://shaders/clinic_lining.gdshader") and skin.get_shader_parameter("floor_number")==i
			and run.visibility_range_end==74. and run.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED,
			"one shadow-tight, dry lining for hospital floor "+str(i+1))
		if i==0:
			var river=skin.get_shader_parameter("river")
			check(river==preload("res://assets/clinic_2013/river.png") and river.get_width()>=1536
				and river.get_width()==3*river.get_height(),"3:1 waiting-hall landscape, cropped to the 4:1 ceramic without stretching")
		else:
			for board in decks[i].get_children():
				var plate=board.get_node_or_null("Backing") as MeshInstance3D
				if not plate or not plate.mesh is BoxMesh: continue
				var bounds=board.transform*plate.transform*plate.get_aabb()
				if is_equal_approx(absf(board.position.x),2.088) and is_equal_approx(board.position.z,-3.568):
					if bounds.position.z> -6.8 and bounds.end.z< -1.5 and bounds.size.z>1.9 and bounds.size.x<.07: landings+=1
				elif i==1:
					if bounds.position.y>=2.14 and bounds.end.y<=2.5: headers+=1
				else:
					# Read down the corridor from the projecting blade. Across
					# it, the small blue strip must clear the roster and jamb.
					var centre: Vector3=bounds.get_center()
					var slot=(2 if centre.z>0. else 0)+(1 if centre.x>0. else 0)
					for label in board.get_children():
						if not label is Label3D or label.text!=expected[slot]: continue
						if (absf(absf(centre.x)-4.991)<.01 and absf(absf(centre.z)-3.917)<.01
							and bounds.position.y>1.79 and bounds.end.y<1.96 and absf(bounds.size.z-.65)<.01
							and board.basis.z.x*centre.x<0.): cards[slot]=true
		var tiles=decks[i].get_children()
		if i==0: tiles.append_array(house.get_node("HospitalArchitecture").get_children())
		for tile in tiles:
			var source=tile.get_meta("source_node",tile.get_meta("hospital_source_part",""))
			if source in ["Tile_Wall","Tile_Wall_Doorway_1","Pillar"] and not tile.visible: replaced+=1
			if source=="Tile_Wall_Window" and tile.visible and tile.mesh.get_surface_count()==2 and tile.get_active_material(1)==glass:
				if tile.mesh.surface_get_array_index_len(0)==240 and not tile.find_children("*","CollisionShape3D",true,false).is_empty(): frames+=1
	check(replaced==132 and frames==70,"42 lobby tiles, two piers and 88 upper tiles retired; all 70 glazed openings retain physical support")
	check(landings==4 and headers==4,"four landing signs clear the panes and four clinic plaques clear the doorways")
	check(cards.size()==4,"bed ranges and therapy name on the four matching ward cards, facing into the aisle")
	var clear=0
	for i in sills.instance_count:
		var pose=sills.get_instance_transform(i)
		var level=floori(pose.origin.y/3.2)
		var at=pose.origin-Vector3.UP*(level*3.2)
		var out=pose.basis.z*.28
		var below=at-Vector3.UP*.9
		if panels[level].intersect_segment(at-out,at+out).is_empty() and not panels[level].intersect_segment(below-out,below+out).is_empty(): clear+=1
	check(clear==70,"lining stops at each pane and closes under every sill")
	var open=true
	var shut=true
	for side in [-1.,1.]:
		open=open and aperture(panels[0],Vector3(2.*side,0,1.),Vector3.RIGHT,.48)
		open=open and aperture(panels[0],Vector3(8.7 if side>0. else -9.45,0,1.97),Vector3.BACK,.99)
		shut=shut and not panels[0].intersect_segment(Vector3(1.8*side,1.,-5.),Vector3(2.2*side,1.,-5.)).is_empty()
	var survey=preload("res://assets/clinic_2013/survey.tres")
	for level in [1,2]:
		var gates: Dictionary=survey.get_meta("diagnostics_gates" if level==1 else "inpatient_gates")
		open=open and gates.size()==4
		for row in gates.values():
			var gate: Vector3=row[0]
			var axis=Vector3.BACK if gate.z==2. else Vector3.RIGHT
			open=open and aperture(panels[level],Vector3(gate.x,0,gate.y),axis,.85)
	check(open and aperture(panels[0],Vector3(0,0,10.),Vector3.BACK,1.86),"skirting, ward rails and new jambs clear all 13 main entries")
	check(shut,"both obsolete ground-floor apertures into the stairwell are sealed")

func aperture(faces: TriangleMesh,centre: Vector3,axis: Vector3,reach: float) -> bool:
	for x in [-reach,0.,reach]:
		for h in [.063,.996,1.979]:
			var at=centre+Vector3.UP*h+Vector3.UP.cross(axis)*x
			if not faces.intersect_segment(at-axis*.29,at+axis*.29).is_empty(): return false
	return true

func check_optics(lighting):
	var thermal=c.handbook.phone.camera_app.thermal_scene
	if thermal.prepared:
		var surfaces=c.map.get_meta("thermal_refits",[])
		var house=c.map.get_node("Buildings/B01")
		var current=0
		for node in surfaces:
			if not house.is_ancestor_of(node): continue
			var row=thermal.entries.get(node.get_instance_id())
			if row and is_instance_valid(row.proxy) and row.proxy.mesh==node.mesh: current+=1
		check(current==75,"prepared thermal camera sees three walls, floors, stairs and all 70 replacement casings")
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
