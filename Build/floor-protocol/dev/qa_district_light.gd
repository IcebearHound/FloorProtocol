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
		if event=="D3-06":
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
			await shot("clinic-ferry",home.to_local(ward.to_global(Vector3(-4.9,1.61,6.45))),home.to_local(ward.to_global(Vector3(-4.9,1.72,2.02))))
			await shot("clinic-doors",home.to_local(ward.to_global(Vector3(.07,1.54,2.83))),home.to_local(ward.to_global(Vector3(2.,1.32,.98))))
			await shot("clinic-threshold",home.to_local(ward.to_global(Vector3(1.09,1.34,11.44))),home.to_local(ward.to_global(Vector3(-.16,.06,9.51))))
			await shot("clinic-inlay",home.to_local(ward.to_global(Vector3(.53,4.76,-9.21))),home.to_local(ward.to_global(Vector3(-.11,2.78,-7.16))))
			await shot("clinic-stair-edge",home.to_local(ward.to_global(Vector3(-.62,2.97,-3.7))),home.to_local(ward.to_global(Vector3(-1.83,3.33,-9.5))))
			await shot("clinic-second-landing",home.to_local(ward.to_global(Vector3(.13,4.77,4.63))),home.to_local(ward.to_global(Vector3(0,4.94,9.9))))
			await shot("clinic-diagnostics",home.to_local(ward.to_global(Vector3(1.21,4.83,3.31))),home.to_local(ward.to_global(Vector3(4.17,4.55,5.16))))
			await shot("clinic-ward",home.to_local(ward.to_global(Vector3(-5.4,7.96,-3.22))),home.to_local(ward.to_global(Vector3(-10.8,7.61,-.29))))
			await shot("clinic-roof",home.to_local(ward.to_global(Vector3(-22.,18.,11.7))),home.to_local(ward.to_global(Vector3(-.4,7.6,-2.))))
			await shot("clinic-distance",home.to_local(ward.to_global(Vector3(-69.,16.9,27.))),home.to_local(ward.to_global(Vector3(0,5.1,0))))
			await shot("turn-"+event,home.to_local(c.ORIGIN+Vector3(-8.65,1.72,44.75)),home.to_local(c.ORIGIN+Vector3(-12.5,9,67)))
	check(directions["D1-01"].x*directions["D1-04"].x<0 and levels["D1-02"]>levels["D1-01"] and levels["D1-01"]>levels["E-01"],"daylight crosses the street, peaking near midday")
	if not shots.is_empty():
		check(shots["street-D3-06"]<shots["street-D1-01"]*.7,"night reads darker at the identical street viewpoint")
	check(c.map.get_node("Atmosphere").get_child_count()==effects and c.neighborhood_environment.lamps==lamps and c.environment.sky==sky,"time changes reuse the same sky and lamp batch")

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
	check_clinic_lamps(ward.get_parent(),upper)
	check_clinic_routes(ward.get_parent())
	check_clinic_deck(ward.get_parent(),upper)

func check_clinic_lamps(house: Node3D,upper: Node3D):
	var fit=preload("res://scripts/campaign/clinic_fit.gd")
	var decks=[house,upper.get_node("Floor2"),upper.get_node("Floor3")]
	for deck in decks.size():
		var floor_name=fit.FLOORS[deck]
		var rows: Array=fit.SURVEY.get_meta(floor_name+"_lights")
		var fitted=decks[deck].get_node_or_null("Clinic2013")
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
	check(doors.size()==27 and c.map.get_meta("clinic_navigation",0)==survey.get_meta("triangles").size()/3,"installed all surveyed portal runs and the connected three-storey navmesh")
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
	check(counts==[9,10,8],"thresholds distributed between outpatient, diagnostics, ward; pass-through windows are not doors")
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
		"lobby and open flights share their datum with the four original upper tile batches")
	var ground=TriangleMesh.new()
	ground.create_from_faces(hall.mesh.get_faces())
	check(on_deck(ground,Vector3(1.64,0,9.991)) and on_deck(ground,Vector3(-8.7,0,1.97))
		and ground.intersect_segment(Vector3(0,2.3,-3.8),Vector3(0,2.7,-3.8)).is_empty()
		and not ground.intersect_segment(Vector3(2.06,2.3,-3.8),Vector3(2.06,2.7,-3.8)).is_empty(),
		"flush lobby and side passage; ceiling stops at the original well")
	var faces=TriangleMesh.new()
	faces.create_from_faces(stairs.mesh.get_faces())
	var treads=0
	var joints=0
	for level in 2:
		for i in 20:
			var y=level*3.2+(i+1)*.16
			var front=-1.2-i*.34
			if on_deck(faces,Vector3(-1.08,y,front-.031)) and on_deck(faces,Vector3(0,y,front-.172)) and on_deck(faces,Vector3(1.08,y,front-.334)): treads+=1
		var landing=(level+1)*3.2
		for x in [-1.59,1.59]:
			for z in [-8.39,-8.002,-7.998,-1.206,-1.194,-.007]:
				if on_deck(faces,Vector3(x,landing,z)): joints+=1
		check(not on_deck(faces,Vector3(.02,landing,-4.56)),"no false floor in stairwell "+str(level+1))
	check(treads==40 and joints==24,"all 40 rises, inset nosings and both edges of all four returns share their physical heights")

func on_deck(faces: TriangleMesh,at: Vector3) -> bool:
	var hit=faces.intersect_segment(at+Vector3.UP*.025,at-Vector3.UP*.025)
	return not hit.is_empty() and hit.position.distance_to(at)<.001

func check_ward_walls(house: Node3D,sills: MultiMesh,glass: Material):
	var decks=[house,house.get_node("HospitalUpper/Floor2"),house.get_node("HospitalUpper/Floor3")]
	var panels=[]
	var replaced=0
	var frames=0
	var signs=0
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
				if absf(board.position.z)>9.:
					if absf(board.position.x)-bounds.size.x*.5>1.78 and absf(board.position.x)+bounds.size.x*.5<3.95: signs+=1
				elif bounds.position.y>=2.14 and bounds.end.y<=2.5: signs+=1
		var tiles=decks[i].get_children()
		if i==0: tiles.append_array(house.get_node("HospitalArchitecture").get_children())
		for tile in tiles:
			var source=tile.get_meta("source_node",tile.get_meta("hospital_source_part",""))
			if source in ["Tile_Wall","Tile_Wall_Doorway_1","Pillar"] and not tile.visible: replaced+=1
			if source=="Tile_Wall_Window" and tile.visible and tile.mesh.get_surface_count()==2 and tile.get_active_material(1)==glass:
				if tile.mesh.surface_get_array_index_len(0)==240 and not tile.find_children("*","CollisionShape3D",true,false).is_empty(): frames+=1
	check(replaced==132 and frames==70,"42 lobby tiles, two piers and 88 upper tiles retired; all 70 glazed openings retain physical support")
	check(signs==12,"eight room plaques above clear height and four landing signs beside, not covering, the panes")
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
	for side in [-1.,1.]:
		for z in [-5.,1.]:
			open=open and aperture(panels[0],Vector3(2.*side,0,z),Vector3.RIGHT,.48)
		open=open and aperture(panels[0],Vector3(8.7*side,0,1.97),Vector3.BACK,.99)
		for level in [1,2]:
			for z in [-5.,5.]:
				open=open and aperture(panels[level],Vector3(side*4.,0,z),Vector3.RIGHT,.85)
	check(open and aperture(panels[0],Vector3(0,0,10.),Vector3.BACK,1.86),"skirting, ward rails and new jambs leave all 15 portal widths clear")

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
