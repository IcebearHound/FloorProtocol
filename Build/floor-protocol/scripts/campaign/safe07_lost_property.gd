extends RefCounted
## A receipt always names a *permanent* place. The one exit dossier goes
## back to its last reader even on disconnect. Loose objects, on the other
## hand, stay where they were dropped until their floor actually disappears.
const L=preload("res://scripts/campaign/safe07_levels.gd")
const Passage=preload("res://scripts/campaign/safe07_walk.gd")
const Lift=preload("res://scripts/campaign/safe07_freight.gd")
const PITCH=.628

static func case_stop(at: Vector3,lane: int=-1) -> Vector3:
	if lane==Passage.RETURN: return Vector3(24.36,-4.2,-23.01)
	if lane in [Passage.PRINT,Passage.STAFF]: return Vector3(-20.,-8.4,-60.)
	if lane==Passage.MAIN: return L.ground(5.83,-17.53)
	if lane==Passage.WEST: return L.ground(-10.15,-22.)
	if L.private_floor(at): return L.public_pin(at)
	return Lift.safe_landing(at)

static func address(at: Vector3,lane: int=-1) -> String:
	if lane==Passage.RETURN: return "B2 转运廊，退号入口"
	if lane in [Passage.PRINT,Passage.STAFF]: return "B3 西干管，07-乙检修板前"
	if lane in [Passage.MAIN,Passage.WEST]: return L.LETTERS[lane]+" 梯，手轮平台"
	var point=Vector2(at.x,at.z)
	if L.off_hook(at): return "B3 货梯 2，电话交换室外"
	if L.QUEUE.has_point(point): return "B2 转运廊，退号入口"
	if L.unlisted(at): return "B3 西干管，07-乙检修板前"
	var id=L.in_car(point,.244)
	if id<0: return ""
	return "B%d，%d 号货梯门外"%[L.number(case_stop(at)),id+1]

static func point(row: Dictionary) -> Vector3:
	return Vector3(row.at[0],row.at[1],row.at[2])

# The old survey may have left loose objects on a cabin floor in midair.
# New drops are placed only on a fixed sill, never on a moving car.
static func settle_cars(s: Dictionary):
	var moved=false
	for row in s.get("ground",{}).values():
		if row.region!="facility": continue
		var at=point(row)
		if row.has("walk") or L.in_car(Vector2(at.x,at.z))<0: continue
		var sill=Lift.safe_landing(at)+Vector3.UP*.018
		row.at=[sill.x,sill.y,sill.z]
		moved=true
	if moved: s.ground_serial=int(s.get("ground_serial",0))+1

# Use the first free positions along the surviving strip. The guard makes
# this idempotent across checkpoint loads. No new ledger IDs, equipment
# defaults or substituted items: owners, tape IDs, yaw and charge survive.
static func collect(s: Dictionary,record: Dictionary,region: Rect2,first: Vector3,columns: int,lane: int=-1) -> int:
	if record.has("returned"): return 0
	var loose=[]
	var taken=[]
	for row in s.get("ground",{}).values():
		if row.region!="facility": continue
		var at=point(row)
		if row.has("walk"):
			if int(row.walk)==lane: loose.append(row)
		elif region.has_point(Vector2(at.x,at.z)): loose.append(row)
		elif absf(at.z-first.z)<2. and absf(at.y-first.y)<.72: taken.append(at)
	record["returned"]=loose.size()
	if loose.is_empty(): return 0
	var slots=[]
	for j in columns:
		for k in [-1.,1.,0.]:
			var at=first+Vector3(j*PITCH,0,k*PITCH)
			if not taken.any(func(other):return other.distance_squared_to(at)<.36):
				slots.append(at)
	# Even an overfilled platform remains recoverable: loose props don't
	# collide, and pickup always addresses a single owned ledger key.
	if slots.is_empty(): slots.append(first)
	for i in loose.size():
		var pos=slots[i%slots.size()]
		loose[i].at=[pos.x,pos.y,pos.z]
		loose[i].erase("walk")
	s.ground_serial=int(s.get("ground_serial",0))+1
	return loose.size()
