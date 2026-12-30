extends RefCounted
## Coordinates are in the same street frame as watch_round.gd. A02's slab
## continues out to the sidewalk: only the part between the shutters is a bay.
const Sheet=preload("res://scripts/campaign/forecourt_shift.gd")
const LEVEL=preload("res://scripts/campaign/garden_plan.gd").LEVEL
const PAD=Vector3(-17.54,LEVEL+.004,-21.48)
const SPARE=Vector3(-17.54,LEVEL+.004,-24.72)
const BEDS=[PAD,SPARE]
const GARAGE=Rect2(-18.18,-30.55,3.02,11.97)
const OLD_BOARD=Vector3(-16.1,.165,-17.1)
const BOARD_RANGE=840.
const BIKE_RANGE=1600.
const TANK=8. # litres
const WARNING=20.
const CHARGE_SECONDS=90.
const BACKUP_LOAD=.2
# The community dispenser is on the clear face of the north pump at
# island 02. The blue patrol P space and the story's intercom are not pumps.
const PUMP=Vector3(Sheet.ISLAND_02+.54,1.26,31.085)
const LANE=Vector3(Sheet.ISLAND_02+2.54,.004,30.82)
const CAP=Vector3(0,1.007,-.176)
const HOSE=3.2
const CONNECT=.88
const STOW=.78
const FLOW=1.2 # litres per second

static func valid(record: Dictionary,motor: bool) -> bool:
	var cap=TANK if motor else 100.
	var value=record.get("fuel" if motor else "charge",cap)
	return (value is int or value is float) and is_finite(value) and value>=0. and value<=cap and not record.has("charge" if motor else "fuel")

static func level(record: Dictionary,motor: bool) -> float:
	if motor: return float(record.get("fuel",TANK))*100./TANK
	return float(record.get("charge",100.))

static func set_level(record: Dictionary,motor: bool,percent: float):
	var bounded=clampf(percent,0.,100.)
	if motor: record["fuel"]=bounded*TANK/100.
	else: record["charge"]=bounded

static func percent(value: float) -> int:
	return 100 if value>=100. else clampi(ceili(value),0,99)

static func reading(value: float,motor: bool) -> String:
	if not motor: return "%d%%"%percent(value)
	return "%.2f L"%[TANK*value/100.]

static func remaining(value: float,motor: bool) -> int:
	return floori(value*.01*(BIKE_RANGE if motor else BOARD_RANGE))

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

static func rate(power,data: Dictionary) -> float:
	if power.mains(data): return 100./CHARGE_SECONDS
	return 50./CHARGE_SECONDS if power.chargers_powered(data) else 0.

static func near_pump(cap: Vector3,car:=false) -> bool:
	var d=cap-PUMP
	# A bike behind the island, on top of it or at the occupied southern
	# dispenser cannot borrow this hose through the pump casing.
	return d.x>=1.04 and absf(d.y)<(.68 if car else .52) and absf(d.z)<=1.68 and d.length()<=HOSE

static func fill(record: Dictionary,before: float,after: float) -> float:
	var amount=maxf(0.,after-maxf(before,CONNECT))*FLOW
	var fuel=float(record.get("fuel",TANK))
	record["fuel"]=minf(TANK,fuel+amount)
	return record.fuel-fuel
