extends RefCounted
## Only authored legacy points are translated. Mesh bounds, directions and sizes
## already belong to the active map and must never pass through this adapter.
const REVISION="single-villa-compact-v8-bathroom-1f"
# The original platform is a roofed box. Keep the entire station, both
# stair landings and the train's full 42 m travel inside the view, even
# when turning around. This also rejects above-ground furniture authored
# to bypass occlusion for security footage. Never shorten the outdoor,
# street-stair, floor-plan, thermal or surveillance lenses.
const B10_PLATFORM=AABB(Vector3(8.,-11.,-83.3),Vector3(63.,3.8,13.2))
# Keep the passenger lens in the enclosed bore past the last platform
# tile. Opening up to the entire district here makes the far range jump
# in the middle of a turn. Keep the service and street approaches open.
const B10_TRACK=AABB(Vector3(6.34,-11.,-83.32),Vector3(99.,3.8,4.97))
const B10_SIGHT=AABB(Vector3(-36.,-18.,-91.),Vector3(151.,26.,46.))

static func view_distance(c,eye: Camera3D) -> float:
	if not is_instance_valid(c) or not c.active: return 75.
	if not is_instance_valid(c.map) or c.map.get_meta("layout_revision","")!="huaiyin-v6": return 650.
	var at=c.map.to_local(eye.global_position)
	if not B10_PLATFORM.has_point(at) and not B10_TRACK.has_point(at): return 1500.
	if not eye.current or eye.get_cull_mask_value(3) or not c.map.has_node("Underground/MetroEnclosure"): return 1500.
	var forward=-(c.map.global_basis.inverse()*eye.global_basis.z).normalized()
	var depth=(B10_SIGHT.get_support(forward)-at).dot(forward)
	return maxf(32.,ceilf((depth+8.)/8.)*8.)

static func active(c) -> bool:
	return c!=null and is_instance_valid(c.map) and c.map.get_meta("layout_revision","")==REVISION
static func offset(c,zone: String) -> Vector3:
	if not active(c): return Vector3.ZERO
	var delta: Vector3=c.map.get_meta("v8_offsets",{}).get(zone,Vector3.ZERO)
	if zone=="well":
		delta=c.map.get_meta("v8_offsets",{}).get("A02",Vector3.ZERO); delta.y=-.694468
	if zone=="east_gate": delta=Vector3(-5.2,0,-1)
	return delta
static func point(c,zone: String,legacy: Vector3) -> Vector3:
	return legacy+offset(c,zone)
static func legacy(c,zone: String,current: Vector3) -> Vector3:
	return current-offset(c,zone)
static func underground(c,at: Vector3) -> bool:
	if not active(c): return false
	var local=c.map.to_local(at)
	if local.y> -3 or local.y< -12: return false
	return AABB(Vector3(-31,-12,-82),Vector3(72,10,67)).has_point(local)
static func prepare(map: Node3D):
	if map.get_meta("layout_revision","")!=REVISION or map.has_meta("v8_campaign_anchors"): return
	for target in map.find_children("*","Area3D",true,false):
		if not target.has_meta("shaft"): continue
		var entry=map.get_node_or_null("Entrances/"+str(target.get_meta("shaft")))
		if not entry: target.collision_layer=0; continue
		var at: Vector3=entry.get_meta("surface_position" if target.get_meta("descending",false) else "tunnel_position")
		target.global_position=map.to_global(at+Vector3.UP*.65)
		target.set_meta("approach",target.get_parent().to_local(map.to_global(at)))
	var pets=Node3D.new(); pets.name="PetBoarding"; map.add_child(pets)
	var visitor=map.get_node("Buildings/HouseA/Gameplay/Visitor")
	# Keep callers beyond the outward leaf's full swept arc.
	visitor.position.z+=.8
	for row in [["chicken",Vector3(-3,0,3)],["dog",Vector3(-2,0,3)],["shepherd",Vector3(-1,0,3)]]:
		var n=Marker3D.new(); pets.add_child(n); n.name=row[0]; n.global_position=visitor.global_position+row[1]; n.position.y=.04
	var routes=Node3D.new(); routes.name="ResidentRoutes"; map.add_child(routes)
	for i in 6:
		var route=Node3D.new(); routes.add_child(route); route.name="Resident"+str(i)
		var home=map.get_node("Buildings/SixTwelve/Shopkeeper" if i==3 else "Buildings/NPCResidence/Resident"+str(i))
		for at in [visitor.global_position,Vector3(map.position.x-9,.04,visitor.global_position.z+3),Vector3(map.position.x-9,.04,home.global_position.z),home.global_position]:
			var marker=Marker3D.new(); route.add_child(marker); marker.global_position=at
	# Reuse indexed original lamps rather than fabricate missing models.
	var lamps=Node3D.new(); lamps.name="StreetLights"; map.add_child(lamps)
	if ResourceLoader.exists("res://assets/five-day/native-streetlamp.scn"):
		var source=load("res://assets/five-day/native-streetlamp.scn")
		for row in [[-30,-50,0],[-10,-50,0],[12,-50,0],[28,-50,0],[-30,52,PI],[-10,52,PI],[12,52,PI],[28,52,PI],[-52,-32,PI/2],[-52,-10,PI/2],[-52,15,PI/2],[-52,36,PI/2],[40,-32,-PI/2],[40,-10,-PI/2],[40,15,-PI/2],[40,36,-PI/2]]:
			var pole=source.instantiate(); lamps.add_child(pole); pole.position+=Vector3(row[0],.04,row[1]); pole.rotation.y+=row[2]
			var bulb=OmniLight3D.new(); lamps.add_child(bulb); bulb.position=Vector3(row[0],4.8,row[1]); bulb.light_energy=.65; bulb.light_color=Color("ffe3b5"); bulb.omni_range=8; bulb.shadow_enabled=false; bulb.distance_fade_enabled=true; bulb.distance_fade_begin=35; bulb.distance_fade_length=12
	# The imported stair and platform overlap in thin, opposing triangles.
	# A box matching the existing platform slab provides a continuous support
	# surface without covering the track, stair treads or any doorway.
	var floor=StaticBody3D.new(); floor.name="NativePlatformSupport"; map.add_child(floor)
	floor.position=Vector3(11.28,-10.18639,-70.5); floor.collision_layer=1
	var shape=CollisionShape3D.new(); floor.add_child(shape); shape.shape=BoxShape3D.new(); shape.shape.size=Vector3(13.84,.22,8.2)
	map.set_meta("v8_campaign_anchors",true)

static func move_array(row: Dictionary,key: String,delta: Vector3):
	var at=row.get(key,[])
	if not at is Array or at.size()!=3: return
	row[key]=[float(at[0])+delta.x,float(at[1])+delta.y,float(at[2])+delta.z]
static func migrate(c,data: Dictionary):
	if not active(c) or data.get("layout_revision","")==REVISION: return
	for snapshot in [data,data.get("checkpoint",{})]:
		if snapshot.is_empty() or snapshot.get("layout_revision","")==REVISION: continue
		var world=snapshot.get("five_day",{}).get("world",{})
		for name in world.get("actors",{}):
			var zone="A02"
			for prefix in {"aunt":"A01","shop_":"B05","laundry_":"B04","fuel_":"B02","camp_":"east_gate"}:
				if str(name).begins_with(prefix): zone={"aunt":"A01","shop_":"B05","laundry_":"B04","fuel_":"B02","camp_":"east_gate"}[prefix]
			move_array(world.actors[name],"position",offset(c,zone))
			world.actors[name].erase("entry_trail"); world.actors[name].erase("door_leg"); world.actors[name].erase("exit_leg")
		for row in [["fuel",["cart"],"B02"],["clinic",["cart","chair","bed"],"B01"],["camp",["cart"],"east_gate"],["night",["chicken","parcel"],"A02"],["cargo",["position"],"A02"]]:
			for key in row[1]: move_array(world.get(row[0],{}),key,offset(c,row[2]))
		for actor in world.get("false_platform",{}).get("crowd",[]): move_array(actor,"position",offset(c,"B10"))
		var lift=world.get("well_lift",{})
		if lift.has("height"):
			var fraction=clampf((float(lift.height)+9.280532)/9.455532,0,1)
			lift.height=lerpf(-9.975,.175,fraction)
		# Old member poses are deliberately reset at the actual house landing;
		# old obstacle layouts cannot certify a supported or unobstructed position.
		# Inventory, story choices, injury identities and resource custody survive.
		for token in snapshot.get("members",{}):
			var member=snapshot.members[token]
			if member.get("layout_revision","")==REVISION: continue
			member.erase("position"); member.layout_revision=REVISION
		snapshot.layout_revision=REVISION
