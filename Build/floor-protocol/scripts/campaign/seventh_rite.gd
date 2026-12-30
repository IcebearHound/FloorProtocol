extends RefCounted
## Each visitor owes a reply. The roll is keyed by the existing household
## identity, never by a reusable network peer number. The room is shared;
## what answers a particular resident's gesture is private to that resident.
const NIGHTS={"D2-04":2,"D3-06":3,"D4-04":4}
const DOOR="five_seventh_door"
const EXIT="five_seventh_exit"
const KNOT="five_seventh_knot"
const BOWLS=["five_seventh_left","five_seventh_right"]
const REST="five_seventh_rest"
const STRING="five_seventh_string"
const ACTION="five_seventh"
enum { OUTSIDE, ARRIVED, ANSWER, CLAIM, RELEASED, HOME }

# Seven bays between the return door and the wider ritual platform.
# All peers walk real boards. Only the scenery outside the rails folds.
const ORIGIN=Vector3(78.,-10.8,68.)
const GATE=14.25
const MOUTH=-3.67
const BAYS=7
const BAY=(GATE-MOUTH)/BAYS
const SLATS=9
const BOARD=BAY/SLATS
const PIER_BAYS=2 # the dry landing under the seventh seat
const TIERS=6
const STOREY=4.82
const EBB=27.8
const START=Vector3(0.,.034,GATE-.94)
const RETURN_STEP=Vector3(0.,0.,GATE-1.16)
const INSIDE=AABB(Vector3(-3.5,-.24,-11.7),Vector3(7.,3.94,11.92+GATE))
const LANDING=Vector3(-1.63,2.18,.14)
const CUSHION=Vector3(0.,.032,-7.35)
const THREAD=Vector3(.0,1.04,-8.13)
const RICE=Vector3(.66,1.18,-9.35)
const TRAY=Vector3(1.16,.93,GATE-2.28)
const PLACE_STEP=Vector3(.095,0.,GATE-3.17)
const LIGHT=Vector3(0.,.017,-6.72)
const CORD=Vector3(0.,1.31,-9.83)
const MARK=1.03
const MARGIN=.285
const NAMES={2:"喜门",3:"白门",4:"戏门"}

static func visitor(data: Dictionary,id: int) -> Dictionary:
	var token=data.get("physical_items",{}).get("members",{}).get(str(id),"")
	return data.five_day.get("world",{}).get("seventh",{}).get(token,{})

static func all_home(data: Dictionary,online: Array) -> bool:
	if online.is_empty(): return false
	for id in online:
		if visitor(data,int(id)).get("beat",OUTSIDE)!=HOME: return false
	return true

static func valid(f: Dictionary) -> bool:
	var rows=f.get("world",{}).get("seventh")
	if rows==null: return not f.get("world",{}).has("seventh")
	if not rows is Dictionary or not NIGHTS.has(f.get("event","")): return false
	for token in rows:
		var row=rows[token]
		if not token is String or token.length()!=64 or not row is Dictionary: return false
		var beat=row.get("beat")
		if not (beat is int or beat is float) or beat not in [ARRIVED,ANSWER,CLAIM,RELEASED,HOME]: return false
		var at=row.get("at")
		if not (at is int or at is float) or not is_finite(at) or at<0 or at>f.elapsed: return false
		if not row.get("cold",false) is bool: return false
		if row.get("cold",false) and f.event!="D3-06": return false
		if f.event=="D3-06" and beat==CLAIM: return false
	return true

static func hot_side(f: Dictionary) -> int:
	return int(f.codes.order)%2

static func mark(f: Dictionary) -> float:
	return MARK if int(f.codes.repair)%2 else -MARK

static func on_mat(at: Vector3) -> bool:
	return absf(at.x)<.85 and absf(at.z-CUSHION.z)<.77 and absf(at.y)<.42

static func on_strip(at: Vector3) -> bool:
	return absf(at.x)<2.38 and absf(at.z-LIGHT.z)<.92 and absf(at.y)<.42
