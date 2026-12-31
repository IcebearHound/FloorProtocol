extends RefCounted
## Coordinates are in the same street frame as watch_round.gd. A02's slab
## continues out to the sidewalk: only the part between the shutters is a bay.
const Sheet=preload("res://scripts/campaign/forecourt_shift.gd")
const LEVEL=preload("res://scripts/campaign/garden_plan.gd").LEVEL
const PAD=Vector3(-17.54,LEVEL+.004,-21.48)
const SPARE=Vector3(-17.54,LEVEL+.004,-24.72)
const BEDS=[PAD,SPARE]
const CAPTURE_RADIUS=1.05
const GARAGE=Rect2(-18.18,-30.55,3.02,11.97)
const OLD_BOARD=Vector3(-16.1,.165,-17.1)
const BOARD_RANGE=840.
const BIKE_RANGE=1600.
const TANK=8. # motorcycle, litres
const Models=preload("res://scripts/campaign/road_models.gd")
const WARNING=20.
const CHARGE_SECONDS=90.
const BACKUP_LOAD=.2
# The community dispenser is on the clear face of the north pump at
# island 02. The blue patrol P space and the story's intercom are not pumps.
const PUMP=Vector3(Sheet.ISLAND_02+.54,1.26,31.085)
const LANE=Vector3(Sheet.ISLAND_02+2.54,.004,30.82)
# The occupied southern pump has a real parked car. Leave room for the
# longest bonnet, a person on the pump side and the 3.2 m hose.
const CAR_LANE=LANE+Vector3(.55,0.,-.21)
const CAP=Vector3(0,1.007,-.176)
const HOSE=3.2
const CONNECT=.88
const STOW=.78
const FLOW=1.2 # litres per second

# The record stores real litres. Capacity comes from the model key, never
# from editable save fields or a client-side refill request. Two-wheel
# callers keep their original units, flow and range.
static func tank(key: String="") -> float:
	var spec=Models.MODELS.get(key.get_slice("_",0))
	return spec.cell.x if spec else TANK

static func flow(key: String) -> float:
	var capacity=tank(key)
	return capacity/13. if capacity>TANK else FLOW

static func valid(record: Dictionary,motor: bool,key: String="") -> bool:
	var cap=tank(key) if motor else 100.
	var value=record.get("fuel" if motor else "charge",cap)
	return (value is int or value is float) and is_finite(value) and value>=0. and value<=cap and not record.has("charge" if motor else "fuel")

static func level(record: Dictionary,motor: bool,key: String="") -> float:
	if motor:
		var capacity=tank(key)
		return float(record.get("fuel",capacity))*100./capacity
	return float(record.get("charge",100.))

static func set_level(record: Dictionary,motor: bool,percent: float,key: String=""):
	var bounded=clampf(percent,0.,100.)
	if motor: record["fuel"]=bounded*tank(key)/100.
	else: record["charge"]=bounded

static func percent(value: float) -> int:
	return 100 if value>=100. else clampi(ceili(value),0,99)

static func reading(value: float,motor: bool,key: String="") -> String:
	if not motor: return "%d%%"%percent(value)
	return "%.2f L"%[tank(key)*value/100.]

static func remaining(value: float,motor: bool,key: String="") -> int:
	var spec=Models.MODELS.get(key.get_slice("_",0))
	return floori(value*.01*(spec.cell.y if spec else BIKE_RANGE if motor else BOARD_RANGE))

static func road_cost(v,load_ratio: float) -> float:
	var passengers=maxi(0,v.seats.size()-v.seats.count(0)-1)
	if not v.car: return cost(v.motor,v.travel_this_tick,v.boost and not v.holding,v.motor and passengers>0,load_ratio)
	var demand=.77+.23*v.motion.pedal
	if v.boost: demand+=.31*v.motion.pedal
	demand+=v.motion.skid*.18+passengers*.038+load_ratio*.065
	return v.travel_this_tick*100.*demand/v.spec.cell.y

static func cost(motor: bool,meters: float,sprint: bool,tandem: bool,load_ratio: float) -> float:
	# Actual tyre travel only; a blocked throttle, suspension or a recall
	# earns no mileage and consumes no traction energy.
	var effort=1.+(.32 if sprint else 0.)+(.18 if tandem else 0.)+.14*load_ratio
	return absf(meters)*100.*effort/(BIKE_RANGE if motor else BOARD_RANGE)

static func bay(at: Vector3) -> int:
	for i in BEDS.size():
		var delta=at-BEDS[i]
		if absf(delta.x)<=.48 and absf(delta.z)<=.5 and absf(delta.y)<.12: return i
	return -1

# The painted footprint reserves a bay. Only the centred receiver draws power.
static func coupled(at: Vector3) -> int:
	var i=bay(at)
	if i<0: return -1
	var gap=at-BEDS[i]
	return i if Vector2(gap.x,gap.z).length_squared()<.035*.035 else -1

static func nearby(at: Vector3) -> int:
	if not GARAGE.has_point(Vector2(at.x,at.z)): return -1
	for i in BEDS.size():
		var gap=at-BEDS[i]
		if absf(gap.y)<.12 and Vector2(gap.x,gap.z).length_squared()<=CAPTURE_RADIUS*CAPTURE_RADIUS: return i
	return -1

static func rate(power,data: Dictionary) -> float:
	if power.mains(data): return 100./CHARGE_SECONDS
	return 50./CHARGE_SECONDS if power.chargers_powered(data) else 0.

static func near_pump(cap: Vector3,car:=false) -> bool:
	var d=cap-PUMP
	# A bike behind the island, on top of it or at the occupied southern
	# dispenser cannot borrow this hose through the pump casing.
	return d.x>=1.04 and absf(d.y)<(.68 if car else .52) and absf(d.z)<=1.68 and d.length()<=HOSE

static func fill(record: Dictionary,before: float,after: float,key: String="") -> float:
	var amount=maxf(0.,after-maxf(before,CONNECT))*flow(key)
	var capacity=tank(key)
	var fuel=float(record.get("fuel",capacity))
	record["fuel"]=minf(capacity,fuel+amount)
	return record.fuel-fuel
