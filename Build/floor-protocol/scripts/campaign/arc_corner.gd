extends RefCounted
## District coordinates. The showroom fronts the north walk and turns the
## corner onto the west walk. The four collection spaces exit to the west.
const PLAZA=Vector3(59.65,0,72.24)
const TOWER_OFFSET=Vector3(26.44,0,0)
const DELIVERY=Vector3(52.25,0,86.66)
const BAYS=[-4.98,-1.66,1.66,4.98]
const YAW=PI*.5
const OLD_BAYS=[90.75,83.64,80.25,76.85]
const OLD_HALL=Vector3(86.5,0,83.6)
const COURT=Rect2(48.56,79.76,7.64,13.5)
const REAR_TREES={"FEATURE-41":Vector3(60.2,0,90.1),"FEATURE-43":Vector3(68.6,0,90.1)}

static func bay_at(index: int) -> Vector3:
	return DELIVERY+Vector3.BACK*BAYS[index]

# Only migrate a delivery that hasn't left its original pad. Parked cars
# elsewhere (including those on the adjoining street) keep their pose.
static func restore_park(record: Dictionary) -> Array:
	var park=record.park
	if record.get("private",false) and park.size()==4 and absf(park[2]-69.6)<.01 and absf(park[3])<.001:
		for i in OLD_BAYS.size():
			if absf(park[0]-OLD_BAYS[i])<.01:
				var at=bay_at(i)
				return [at.x,at.y,at.z,YAW]
	return park

# The residential shell uses a hollow concave collider. A standing
# capsule test alone would accept an old visitor inside a sealed tower.
static func restore_visitor(pos: Vector3) -> Vector3:
	if pos.y<-.3 or pos.y>13.5 or pos.x<=75. or pos.x>=96. or pos.z<=64.76 or pos.z>=91.76: return pos
	if pos.x<84. and pos.z<73.76: return pos
	var inside=pos-OLD_HALL
	if absf(inside.x)<10.7 and absf(inside.z)<7.05: return PLAZA+inside
	return PLAZA+Vector3(0,.127,-9.32)

static func clear_frontage(map: Node3D):
	# Move the complete decoration roots including their colliders, before
	# batching the street. Both windows and both approaches stay clear.
	for key in REAR_TREES: map.get_node("Decoration/"+key).position=REAR_TREES[key]
	map.get_node("Decoration/FEATURE-4").position=Vector3(64.2,0,85.3)
	# Poles have separate bulbs; their imported node names aren't stable.
	for part in map.get_node("StreetLights").get_children():
		if not (part is MeshInstance3D or part is OmniLight3D): continue
		var point=Vector2(part.position.x,part.position.z)
		if point.distance_squared_to(Vector2(61.05,62.32))<.5:
			part.position.x+=6.
		elif point.distance_squared_to(Vector2(45.78,92.59))<.5:
			part.position.z+=1.73

static func street_plan() -> Dictionary:
	var plan: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/huaiyin-v6-cartography.json"))
	# The shipped survey predates the exchange of T04 and the retail lot.
	for building in plan.buildings:
		if building.id=="T04" and is_equal_approx(building.position[0],59.06):
			building.position[0]+=TOWER_OFFSET.x
			building.bounds_min[0]+=TOWER_OFFSET.x
	plan.surfaces.append({"kind":"paving","points":[[48.56,62.26],[69.56,62.26],[69.56,93.26],[48.56,93.26]]})
	return plan
