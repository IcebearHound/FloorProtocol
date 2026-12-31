extends RefCounted
## Fit to the final (cached or freshly assembled) campaign, before lighting
## warm-up. Each job is a separate loading-screen budget boundary.
const Props=preload("res://scripts/campaign/residential_objects.gd")
const Wardrobes=preload("res://scripts/campaign/fitted_wardrobes.gd")
const Flats=preload("res://scripts/campaign/apartment_finish.gd")
const Layout=preload("res://scripts/campaign/huaiyin_apartment.gd")
const Portico=preload("res://scripts/campaign/apartment_portico.gd")
const Lobby=preload("res://scripts/campaign/apartment_lobby.gd")
const Landings=preload("res://scripts/campaign/apartment_landings.gd")
const Street=preload("res://scripts/campaign/street_fittings.gd")

# Run alongside the street read, once per loader. Only CPU arrays and layout
# constants survive the job; the caller joins it before reading the result.
static func draw_patterns(result: Dictionary,source_tiles: bool=false):
	var started=Time.get_ticks_usec()
	var flats={}
	for number in Layout.OCCUPIED_UNITS:
		flats[number]=Flats.draw_flat(floori(number/100.)-1,number%100-1)
	var counters={}
	for zone in Street.FIXED: counters[zone]=Street.draw_counter(zone)
	result.flats=flats
	result.counters=counters
	result.linen=bedroom_linen()
	if source_tiles:
		var at=Time.get_ticks_usec()
		result.entry_tiles=preload("res://scripts/campaign/apartment_tiling.gd").draw_storeys()
		result.tiles_us=Time.get_ticks_usec()-at
		# Only for unbaked homes. Reuse the reader's existing join; neither
		# the prepared index nor the live scene owns these CPU buffers.
		result.source_drawings={
			"desk":Street.Mailroom.draw_desk(),
			"phones":preload("res://scripts/campaign/desk_exchange.gd").draw_parts(),
			"windows":preload("res://scripts/campaign/curtain_ties.gd").draw_set()
		}
	result.elapsed_us=Time.get_ticks_usec()-started

static func take_drawings(patterns: Dictionary) -> Dictionary:
	if not patterns.has("source_drawings"): return {}
	var drawings=patterns.source_drawings
	patterns.erase("source_drawings")
	return drawings

static func steps(map: Node3D,layer: int,patterns: Dictionary={},drawings: Dictionary={}) -> Array:
	var jobs=[]
	var home=map.get_node("Buildings/HouseA")
	var visual=map.get_node("Buildings/A02")
	var front=home.get_node("Door_home_door")
	var doors=preload("res://scripts/campaign/indoor_leaf.gd")
	for key in doors.SERIES:
		var pivot=home.get_node_or_null("Door_"+key)
		if pivot and not pivot.has_node("ReturnSpring"):
			jobs.append(doors.fit.bind(home,layer))
			break
	if not front.has_node("HallBrass"):
		jobs.append(preload("res://scripts/campaign/foyer_leaf.gd").install.bind(front,layer))
	if not home.has_node("PrintedCotton"):
		jobs.append(preload("res://scripts/campaign/printed_cotton.gd").install.bind(home,visual,layer))
	if not home.has_node("Gameplay/SpiderbotRoute/landing_relay/Junction"):
		jobs.append(preload("res://scripts/campaign/paving_relay.gd").install.bind(home))
	if not home.has_node("RainGallery"):
		jobs.append(preload("res://scripts/campaign/river_eaves.gd").install.bind(home,visual))
	var opposite=map.get_node_or_null("Buildings/A03")
	if opposite and opposite.get_meta("decorative_only",false) and not opposite.has_node("Shuttered"):
		jobs.append(preload("res://scripts/campaign/old_quarters.gd").install.bind(opposite))
	if not visual.has_node("SlateWork"):
		jobs.append(preload("res://scripts/campaign/river_roofs.gd").install.bind(home,visual,opposite))
	if not home.has_node("FerryLane"):
		jobs.append(preload("res://scripts/campaign/return_lane.gd").install.bind(home,layer))
	if not home.has_node("Washrooms"):
		jobs.append(preload("res://scripts/campaign/sanitary_ware.gd").fit.bind(home,visual,layer))
	if not home.has_node("SlipperBath"):
		jobs.append(preload("res://scripts/campaign/enamel_bath.gd").install.bind(home,visual,layer))
	if not home.has_node("PictureRail"):
		jobs.append(preload("res://scripts/campaign/bedroom_paper.gd").dress.bind(home,visual,layer))
	if not home.has_node("HomeComputer"):
		# Move the hardback before RiverEditions copies its position.
		jobs.append(preload("res://scripts/campaign/home_tabletop.gd").computer.bind(home,visual,layer))
	if not home.has_node("ReadingRoom"):
		jobs.append(preload("res://scripts/campaign/oak_flight.gd").fit.bind(home,visual,layer))
		jobs.append(bedrooms.bind(home,visual,layer,patterns.get("linen",{})))
		jobs.append(preload("res://scripts/campaign/bedside_radio.gd").shelves.bind(home,visual,layer))
		jobs.append(living.bind(home,visual,layer))
		jobs.append(preload("res://scripts/campaign/ink_bay.gd").fit.bind(home,visual,layer))
		jobs.append(preload("res://scripts/campaign/drawing_room.gd").fit.bind(home,visual))
		jobs.append(preload("res://scripts/campaign/television_fascia.gd").controls.bind(home,visual,layer))
		jobs.append(preload("res://scripts/campaign/tea_room.gd").fit.bind(home,visual,layer))
		jobs.append(preload("res://scripts/campaign/kitchen_island.gd").fit.bind(home,visual,layer))
		jobs.append(preload("res://scripts/campaign/cold_shelves.gd").fit.bind(home,visual,layer))
		jobs.append(preload("res://scripts/campaign/bench_wall.gd").fit.bind(home,visual,layer))
		jobs.append(preload("res://scripts/campaign/garden_rack.gd").fit.bind(home,visual,layer))
		jobs.append(utility.bind(home,visual,layer))
		jobs.append(preload("res://scripts/campaign/willow_linen.gd").install.bind(home,visual,layer))
		jobs.append(preload("res://scripts/campaign/home_range.gd").install.bind(home,visual,layer))
		jobs.append(preload("res://scripts/campaign/home_tabletop.gd").telephone.bind(home,visual,layer,drawings.get("phones",[])))
		jobs.append(porch.bind(home))
		jobs.append(preload("res://scripts/campaign/patrol_lens.gd").mounted.bind(home,layer))
		jobs.append(network_shelf.bind(map,layer))
	jobs.append_array(preload("res://scripts/campaign/walnut_cases.gd").steps(map,visual,layer))
	var chest=map.get_node_or_null("Cabinets/cabinet_housea_tools")
	if chest and not chest.has_node("SidePressings"):
		jobs.append(preload("res://scripts/campaign/tool_chest.gd").fit.bind(chest,visual,layer))
	for linen in [false,true]:
		var rig=map.get_node_or_null("Cabinets/"+("cabinet_housea_wardrobe_1" if linen else "wardrobe"))
		if rig and not rig.has_node("Joinery"): jobs.append(Wardrobes.install.bind(map,layer,linen))
	for key in ["foyer","upper","side"]:
		var rig=map.get_node_or_null("Cabinets/cabinet_housea_"+key)
		if rig and not rig.leaves[0].node.has_node("Louvres"):
			jobs.append(Wardrobes.louvres.bind(rig,layer))
	var block=map.get_node_or_null("Buildings/NPCResidence")
	if block and block.has_node("Floor1/Unit101"):
		if patterns.has("door_dies"):
			preload("res://scripts/campaign/apartment_joinery.gd").dies.merge(patterns.door_dies)
		jobs.append_array(apartment_steps(block,map.get_node("ResidentialElevator"),patterns.get("flats",{}),patterns.get("entry_tiles",{})))
	# Also refit cached neighbourhoods whose surface predates the close-up maps.
	var path=map.get_node_or_null("Ground/GardenLandscape/LevelPaving")
	if path and path.material_override is ShaderMaterial and path.material_override.shader==preload("res://shaders/courtyard_slab.gdshader") and not path.material_override.get_shader_parameter("aggregate"):
		jobs.append(preload("res://scripts/campaign/courtyard_joinery.gd").finish_paving.bind(path))
	if not visual.has_node("KitchenJoinery"):
		jobs.append(preload("res://scripts/campaign/kitchen_joinery.gd").fit.bind(map,visual,layer))
	jobs.append_array(Street.steps(map,patterns.get("counters",{}),drawings.get("desk",{})))
	if not home.has_node("CalendarPocket"):
		jobs.append(preload("res://scripts/campaign/neighborhood_life.gd").install.bind(map,layer))
	if map.has_node("Buildings/B01/Clinic2013"):
		var desks=preload("res://scripts/campaign/clinic_windows.gd")
		for key in desks.INQUIRIES:
			var row=desks.DESKS[key]
			if not map.get_node(row.room).has_node(row.person):
				jobs.append(desks.staff.bind(map,key))
	for holder in map.get_node("Buildings").get_children():
		if holder.has_node("WaterDispenser") and not holder.has_node("SpringWorks"):
			jobs.append(preload("res://scripts/campaign/spring_works.gd").fit.bind(map))
			break
	if map.has_node("Buildings/B07/mailTruck") and not map.has_node("Buildings/B07/PostalVan"):
		jobs.append(preload("res://scripts/campaign/delivery_bodies.gd").fit_mail.bind(map))
	if map.has_node("Decoration/FEATURE-1/NormalCar1") and not map.has_node("Decoration/FEATURE-1/Saloon"):
		jobs.append(preload("res://scripts/campaign/parked_saloons.gd").install.bind(map))
	if map.get_meta("layout_revision","")=="huaiyin-v6" and not map.has_node("Decoration/Roadside"):
		jobs.append(preload("res://scripts/campaign/avenue_fittings.gd").install.bind(map))
	return jobs

# Use the same installers for the snapshot and an older street. Only
# the live pass can install anything with switches or emission links.
static func fixed_landings(block: Node3D,lift: Node3D,live: bool=false) -> Array:
	var jobs=[]
	if not block.has_node("WestGrille"): jobs.append(Portico.grille.bind(block,-1))
	if not block.has_node("EastGrille"): jobs.append(Portico.grille.bind(block,1))
	if not block.has_node("PostBoxes"): jobs.append(Lobby.post.bind(block))
	if not block.has_node("CoirRunner"): jobs.append(Lobby.vestibule.bind(block))
	# Preserve the source order but never bake the board's live bulb.
	if live and not block.has_node("NoticeBoard"): jobs.append(Lobby.notices.bind(block))
	for level in Layout.FLOORS:
		var floor_node=block.get_node("Floor"+str(level+1))
		if not floor_node.has_node("LandingInlay"):
			jobs.append(Landings.floor_finish.bind(floor_node,lift.get_node("Landing"+str(level)),level))
	return jobs

static func bake_apartment(map: Node3D):
	var block=map.get_node_or_null("Buildings/NPCResidence")
	if not block or not block.has_node("Floor1/Unit101"): return
	var lift=map.get_node("ResidentialElevator")
	for job in preload("res://scripts/campaign/apartment_tiling.gd").steps(block,lift): job.call()
	for job in fixed_landings(block,lift): job.call()

static func apartment_steps(block: Node3D,lift: Node3D,flats: Dictionary={},tiles: Dictionary={}) -> Array:
	var jobs=preload("res://scripts/campaign/apartment_tiling.gd").steps(block,lift,tiles)
	var front_101=block.get_node("Floor1/Unit101/DoorFrame")
	if not front_101.has_node("ReturnLanding"):
		jobs.append_array(preload("res://scripts/campaign/swallow_landing.gd").steps(front_101))
	if not block.has_node("Casements") and block.has_node("../A01/flat_Lshape_large_alt"):
		jobs.append(Portico.elevations.bind(block))
		jobs.append(Portico.Elevation.glazing.bind(block))
		jobs.append_array(preload("res://scripts/campaign/apartment_verandas.gd").steps(block))
		jobs.append(Portico.Elevation.skyline.bind(block))
	if not block.has_node("Canopy"): jobs.append(Portico.street.bind(block))
	jobs.append_array(fixed_landings(block,lift,true))
	for level in 2:
		for i in 4:
			var number=(level+1)*100+i+1
			var unit=block.get_node("Floor%d/Unit%d"%[level+1,number])
			if not unit.has_node("DoorFrame/Door/Fittings"):
				jobs.append(preload("res://scripts/campaign/apartment_joinery.gd").install.bind(unit))
			if Layout.occupied(level,i) and not unit.has_node("Living"):
				jobs.append(Flats.furnish.bind(unit,level,i,flats.get(number,{})))
	return jobs

static func network_shelf(map: Node3D,layer: int):
	var rig=map.get_node_or_null("Cabinets/cabinet_housea_side")
	if not rig: return
	var b=Props.new()
	b.pose.origin=Vector3(0,.65,-rig.size.z*.6)
	# The top and pliers tray meet the existing case and loose tool exactly.
	for level in [0.,-.129]:
		var z=.014 if level==0. else .139
		b.soft(Vector3(0,level-.012,z),Vector3(.491,.024,.315),.012,b.JADE if level==0. else b.IVORY)
		b.box(Vector3(0,level-.011,z+.153),Vector3(.472,.016,.012),b.BRASS,b.METAL)
	b.box(Vector3(0,-.208,-.153),Vector3(.492,.641,.053),b.NAVY)
	b.soft(Vector3(.16,.067,-.113),Vector3(.116,.076,.047),.009,b.IVORY)
	for x in [-.216,.216]:
		for y in [-.436,.029]:
			b.rod(Vector3(x,y,-.164),Vector3(x,y,-rig.size.z*.398),.017,b.BRASS)
		b.box(Vector3(x,-.214,-.115),Vector3(.028,.58,.03),b.NAVY)
		b.rod(Vector3(x,-.299,-.111),Vector3(x,-.153,.192),.013,b.BRASS)
		b.rod(Vector3(x,-.254,-.111),Vector3(x,-.019,.103),.011,b.BRASS)
	for i in 3:
		var x=-.052+.035*i
		b.tube([Vector3(x,.024,.079),Vector3(x,.024,.115),Vector3(.123,.022,.134+.008*i),Vector3(.161,.038,.105),Vector3(.165,.056,-.107)],.004,[b.CLAY,b.IVORY,b.NAVY][i],b.PAINT)
	b.mount(rig,"NetworkShelves",layer)

static func north_pillow(b,side: int) -> Vector3:
	var at=Vector3(-.012,4.529,5.355+side*.38)
	b.pillowcase(at,Vector3(.505,.235,.755),b.NAVY,-.114)
	return at+Vector3(.012,.116,0.)

static func fit_cots(visual: Node3D):
	# Preserve the original nodes, including their lighting, interaction
	# and thermal receiver contracts. Each new mesh carries the surveyed AABB.
	var cots={
		"bed_02":preload("res://assets/after_hours/dawn_bed.res"),
		"bed_03":preload("res://assets/after_hours/stars_bed.res"),
		"Home_018":preload("res://assets/after_hours/baize.res")
	}
	for key in cots:
		var bed=visual.get_node(key)
		if bed.mesh==cots[key]: continue
		for slot in bed.mesh.get_surface_count(): bed.set_surface_override_material(slot,null)
		bed.material_override=null
		bed.mesh=cots[key]
		bed.set_meta("home_receiver_mesh",bed.mesh)

static func bedrooms(home,visual,layer,linen: Dictionary={}):
	fit_cots(visual)
	preload("res://scripts/campaign/walnut_bed.gd").fit(visual)
	# Clear the front corners for the charging pads before HomeLighting
	# binds the lamps. Move the original anchors and their colliders together.
	visual.get_node("Desk_lamp_001").global_position+=home.global_basis*Vector3(0,0,-.135)
	visual.get_node("Desk_lamp_003").global_position+=home.global_basis*Vector3(.102,0,-.024)
	Props.new().mount_pattern(home,"ReadingRoom",bedroom_linen() if linen.is_empty() else linen,layer)

static func bedroom_linen() -> Dictionary:
	var b=Props.new()
	# Leave the remote on the west bed and the camera/seat anchors clear.
	b.throw_over(Vector3(-5.183,4.48,.915),1.934,.263,Color("527b72"),PI/2)
	# Keep each pillow local to the crease traced during the room check.
	for side in [-1,1]:
		b.pillowcase(Vector3(3.58,4.54,-5.008+side*.335),Vector3(.524,.244,.665),b.CLAY,.071)
		north_pillow(b,side)
	b.throw_over(Vector3(1.971,4.53,-5.015),1.615,.593,Color("ad6141"),-PI/2)
	b.throw_over(Vector3(1.675,4.47,5.367),1.643,.63,Color("476077"),PI/2)
	# Table_18: notebooks on the lower shelf, cup beyond the mouse mat.
	b.book(Vector3(.13,3.858,2.667),b.CLAY,.08)
	b.book(Vector3(.116,3.894,2.661),b.JADE,-.073,.87)
	b.mug(Vector3(.365,4.6485,2.557),b.IVORY,.55)
	b.pot(Vector3(-.36,4.81,-4.15),b.JADE,.762)
	b.book(Vector3(-.397,4.811,-5.412),b.CLAY,.16)
	b.mug(Vector3(-.261,4.811,-5.137),b.IVORY)
	b.print_frame(Vector3(3.98,5.579,-5.036),1.245,b.NAVY,4,-PI/2)
	b.print_frame(Vector3(-.374,5.619,5.38),1.265,b.JADE,1,PI/2)
	return b.cut_pattern()

static func living(home,visual,layer):
	var b=Props.new()
	b.runner(Vector3(3.688,.478,4.54),Vector2(2.97,2.74),Color("965441"))
	b.mount(home,"SittingRoom",layer)
	b=Props.new()
	# The charger, bowl and vase share the west end of the table. The three
	# enamel settings stay at the original places, inside the tabletop.
	for i in 3:
		var dish=visual.get_node("Dish_00"+str(i+1))
		var bounds=home.global_transform.affine_inverse()*dish.global_transform*dish.get_aabb()
		var at=bounds.get_center()
		at.y=1.36; dish.hide()
		b.turn(at,[Vector2(.093,0),Vector2(.129,.007),Vector2(.158,.032),Vector2(.167,.037),Vector2(.166,.044),Vector2(.14,.036),Vector2(.114,.014),Vector2(0,.012)],b.IVORY,b.GLAZE,48)
		b.turn(at,[Vector2(.165,.0442),Vector2(.156,.0415)],b.JADE,b.GLAZE,48)
		b.turn(at,[Vector2(.119,.019),Vector2(.115,.015)],b.CLAY,b.GLAZE,48)
		var pos=Vector3(4.553,1.362,.195) if i==0 else at+Vector3(.219,.002,0)
		var rot=Basis(Vector3.UP,PI/2 if i==0 else -.06)
		b.soft(pos,Vector3(.089,.006,.271),.012,b.JADE,b.CLOTH,rot)
		for side in [-1,1]:
			var end=pos+rot*Vector3(.011*side,.008,.119)
			b.rod(end,end+rot*Vector3(.004*side,0,-.242),.005,Color("ba8552"),b.WOOD)
		visual.get_node("Vaso_00"+str(i+1)).hide()
		b.mug(Vector3(4.59,1.36,.323) if i==0 else at+Vector3(.341,0,0),b.JADE if i!=1 else b.IVORY,i*.37)
	visual.get_node("Flower_Table").hide()
	visual.get_node("Cereal_bowl_001").hide()
	b.bouquet(Vector3(3.694,1.36,.05))
	var bowl=Vector3(2.98,1.36,.045)
	b.turn(bowl,[Vector2(.075,0),Vector2(.107,.026),Vector2(.145,.108),Vector2(.137,.112),Vector2(.099,.036),Vector2(0,.024)],b.JADE,b.GLAZE,32)
	b.turn(bowl,[Vector2(.144,.102),Vector2(.146,.111),Vector2(.136,.114)],b.IVORY,b.GLAZE,32)
	b.turn(bowl,[Vector2(.132,.099),Vector2(0,.095)],Color("f9deb0"),b.GLAZE)
	for i in 38:
		var t=i*2.4
		var p=bowl+Vector3(sin(t)*.018*sqrt(i),.097+.004*cos(i),cos(t)*.018*sqrt(i))
		b.turn(p,[Vector2(.015,0),Vector2(.011,.007),Vector2(.006,.007),Vector2(.004,-.003)],Color(["cd8444","ad5e47","d4ad58"][i%3]),b.PAINT,10)
	b.mount(home,"PlaceSettings",layer)

static func utility(home,visual,layer):
	var b=Props.new()
	b.runner(Vector3(4.84,3.805,.069),Vector2(1.41,.84),Color("537975"))
	b.towel(Vector3(4.796,5.553,-1.067),b.JADE)
	b.towel(Vector3(-2.358,2.498,-4.04),b.IVORY,PI/2)
	b.towel(Vector3(-3.908,5.706,-3.925),b.CLAY,PI/2)
	b.mount(home,"BathLinen",layer)
	b=Props.new()
	# Dispatch labels, tape seams and strap loops on actual shelf cartons.
	for box in visual.get_children():
		var key=str(box.name)
		if not (key=="Box" or key.begins_with("Box_0")) or not box is MeshInstance3D: continue
		var bounds=home.global_transform.affine_inverse()*box.global_transform*box.get_aabb()
		if bounds.end.x> -2.6 or bounds.position.y>1.6: continue
		var center=bounds.get_center()
		center.x=bounds.position.x
		b.box(center,Vector3(.004,bounds.size.y,.065),Color("a78258"))
		b.box(center+Vector3(0,.032,-.151),Vector3(.006,.093,.142),b.IVORY)
		for i in 4:
			b.box(center+Vector3(-.004,.058-.017*i,-.15),Vector3(.002,.006,.105 if i<3 else .046),b.INK)
	b.mount(home,"GarageParcels",layer,12)

static func porch(home: Node3D):
	var b=Props.new()
	var paint=Color("375350")
	for x in [-2.393,-.668]:
		b.box(Vector3(x,.704,8.17),Vector3(.195,.496,.196),paint)
		for y in [.52,.938,3.344,3.511]:
			b.soft(Vector3(x,y,8.17),Vector3(.234,.052,.234),.014,paint)
		for y in [.902,3.307]:
			b.box(Vector3(x,y,8.17),Vector3(.203,.019,.203),b.BRASS,b.METAL)
	for x in [-2.185,-1.128]:
		b.box(Vector3(x,1.797,5.238),Vector3(.075,2.663,.093),paint)
		b.box(Vector3(x,1.797,5.288),Vector3(.012,2.663,.013),b.BRASS,b.METAL)
	b.box(Vector3(-1.655,3.138,5.241),Vector3(1.247,.104,.117),paint)
	b.runner(Vector3(-1.659,.478,5.731),Vector2(1.184,.72),paint)
	preload("res://scripts/campaign/foyer_leaf.gd").letter_box(home)
	b.mount(home,"PorchJoinery",1,31)
