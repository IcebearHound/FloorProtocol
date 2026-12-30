extends RefCounted
## The registry is part of the story checkpoint. Input, occupied seats,
## animation phase and unfinished journeys are deliberately session-only.
const Power=preload("res://scripts/campaign/ride_power.gd")
const CLEAN_BONUS=80
const MOTOR_STOP=preload("res://scripts/campaign/forecourt_shift.gd").PARK
const KEYS=["board","motorcycle"]
const INFO={
	"board":{"name":"平衡车","title":"一线余光","to":"便利店前停车场","price":899,"pay":240,"distance":32.,"goal":Vector3(5.,.37,-65.),"bay":Power.PAD},
	"motorcycle":{"name":"双座摩托车","title":"西线送电","to":"加油站外场","price":6899,"pay":480,"distance":64.,"goal":MOTOR_STOP,"bay":Vector3(-18.55,.165,-17.1)}
}
const YAW=PI*.87
const RADIUS=5.8
# Keep right of the parked bike, then turn west between the two
# planted banks (z = -15.5 and -13.9) rather than onto the kerb.
const ROUTES={
	"board":[Vector2(-16.88,-17.72),Vector2(-16.88,-14.42),Vector2(-27.1,-14.7),Vector2(-27.1,-41.),Vector2(-28.,-53.),Vector2(4.8,-54.),Vector2(5.,-65.)],
	"motorcycle":[Vector2(-20.4,-13.9),Vector2(-26.,-9.),Vector2(-28.,-3.1),Vector2(-44.,-.3),Vector2(-61.,0.),Vector2(-86.,-1.34),Vector2(-101.,-1.34),Vector2(MOTOR_STOP.x,MOTOR_STOP.z)]
}
const TURNS={
	"board":["驶出车库卷帘","驶出车位","前往北门路口","沿路向北","穿过北门","沿街向东","便利店前停车场"],
	"motorcycle":["驶出车位","前往西门路口","前往西门路口","沿路向西","穿过西门","沿井盖右侧行驶","前往加油站路口","加油站外场"]
}

# Follow the nearest street segment instead of pointing through houses.
# Projection rather than a sequence of triggers also works after a detour,
# a change of driver or a save made half way to the destination.
static func guide(key: String,at: Vector3) -> Dictionary:
	key=kind(key)
	var point=Vector2(at.x,at.z)
	var route=ROUTES[key]
	var bay=INFO[key].bay
	var start=Vector2(bay.x,bay.z)
	var next=0
	var best=INF
	for i in route.size():
		var nearest=Geometry2D.get_closest_point_to_segment(point,start,route[i])
		var distance=point.distance_squared_to(nearest)
		if distance<=best:
			best=distance; next=i
		start=route[i]
	var margin=2.8 if key=="motorcycle" else 1.46
	# The normal advance cue would send riders into the bike's front wheel.
	if key=="board" and next==1: margin=.76
	if next<route.size()-1 and point.distance_to(route[next])<margin: next+=1
	var goal=route[next]
	return {"index":next+1,"text":TURNS[key][next],"offset":Vector3(goal.x-at.x,0,goal.y-at.z)}

# Keep the paint fixed to the street, even when a rider joins halfway or
# changes seats. The bay is vertex zero; guide() selects the next vertex.
static func street_route(key: String,origin: Vector3) -> Dictionary:
	key=kind(key)
	var info=INFO[key]
	var path=PackedVector3Array([origin+info.bay])
	for point in ROUTES[key]:
		path.append(origin+Vector3(point.x,.16,point.y))
	path[-1]=origin+info.goal
	return {"path":path,"title":info.to,"goal":path[-1]}

static func at_stop(key: String,at: Vector3) -> bool:
	return at.distance_squared_to(INFO[kind(key)].goal)<=RADIUS*RADIUS

static func kind(key: String) -> String:
	return key.get_slice("_",0)

static func label(key: String) -> String:
	return INFO[kind(key)].name+" #"+(key.get_slice("_",1) if "_" in key else "1")

static func next_key(fleet: Dictionary,model: String) -> String:
	if not fleet.has(model): return model
	var index=2
	while fleet.has(model+"_"+str(index)): index+=1
	return model+"_"+str(index)

static func yaw(key: String) -> float:
	return PI if kind(key)=="board" else YAW

static func registered(key: String,park: Array,personal:=false) -> Dictionary:
	var record={"park":park,"paid":false,"advance":0}
	if personal: record["private"]=true
	Power.set_level(record,kind(key)=="motorcycle",100.)
	return record

static func service_records(data: Dictionary):
	# Only an old, untouched factory spot moves indoors. Never reset a
	# player's trip, a parked bike or a flat battery on load or retry.
	for key in data.get("watch_round",{}):
		var record=data.watch_round[key]
		var motor=kind(key)=="motorcycle"
		if record.has("fuel" if motor else "charge"): continue
		if not motor and not record.park.is_empty() and decode(record.park).distance_to(Power.OLD_BOARD)<.045 and absf(angle_difference(record.park[3],YAW))<.001:
			record.park=parking(Power.PAD,yaw(key))
		Power.set_level(record,motor,100.)

static func starter(data: Dictionary,players: int):
	if data.has("watch_round"): return
	data.watch_round={}
	var models=["board"] if players<=2 else ["board","motorcycle"] if players<=4 else ["motorcycle","motorcycle"]
	for model in models:
		var key=next_key(data.watch_round,model)
		var at=Power.OLD_BOARD if key=="motorcycle_2" else INFO[model].bay
		data.watch_round[key]=registered(key,parking(at,yaw(key)))

static func available(data: Dictionary,key: String) -> bool:
	return INFO.has(kind(key)) and data.has("five_day") and int(data.get("day",0)) in [1,2,3,4]

static func assignment(data: Dictionary,key: String) -> bool:
	if not available(data,key): return false
	var f=data.five_day
	var model=kind(key)
	if not f.has("order"): return false
	if model=="motorcycle" and f.event!="D2-03" and "D2-03" not in f.history and int(data.day)<=2: return false
	for id in data.get("watch_round",{}):
		if kind(id)==model and data.watch_round[id].paid: return false
	return true

static func due(_data: Dictionary,key: String,_balance: float) -> int:
	return INFO[kind(key)].price

static func payout(data: Dictionary,key: String) -> int:
	return INFO[kind(key)].pay-int(data.watch_round[key].advance)

static func decode(value: Array) -> Vector3:
	return Vector3(value[0],value[1],value[2])

static func parking(at: Vector3,yaw: float) -> Array:
	return [snappedf(at.x,.001),snappedf(at.y,.001),snappedf(at.z,.001),wrapf(yaw,-PI,PI)]

static func valid(data: Dictionary) -> bool:
	var fleet=data.get("watch_round",{})
	if not fleet is Dictionary: return false
	for key in fleet:
		if not key is String or not INFO.has(kind(key)): return false
		if key!=kind(key):
			var n=key.get_slice("_",1)
			if not n.is_valid_int() or int(n)<2 or key!=kind(key)+"_"+str(int(n)): return false
		var rec=fleet[key]
		if not rec is Dictionary or not rec.get("private",false) is bool or not rec.get("paid") is bool: return false
		if not preload("res://scripts/campaign/phone_accounts.gd").integer(rec.get("advance")) or rec.advance<0 or rec.advance>(6 if kind(key)=="motorcycle" else 2): return false
		if not Power.valid(rec,kind(key)=="motorcycle"): return false
		if not rec.get("park") is Array: return false
		if rec.park.is_empty() and rec.get("private",false): continue
		if rec.park.size()!=4: return false
		for n in rec.park:
			if not (n is float or n is int) or not is_finite(n): return false
		var at=decode(rec.park)
		# PlantedTerrain_01 crests at 1.1444 m plus the 4 mm wheel offset.
		if absf(at.x)>260 or absf(at.z)>260 or at.y<-.6 or at.y>1.15 or absf(rec.park[3])>PI+.001: return false
	return true
