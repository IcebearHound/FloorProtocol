extends RefCounted
## Dr Lin walks in from the connecting end of the car. The pause belongs
## to the platform dwell, before acceleration, the PA and the card scene.
const Aisle=preload("res://scripts/campaign/train_aisle.gd")
const Departure=preload("res://scripts/campaign/five_day_train_departure.gd")
const Seat=preload("res://scripts/campaign/train_seat_pose.gd")
const SPEED=1.46
const ASK=2.65
const FACE=ASK+.52
const READY=FACE+1.45
const GUIDE=READY+1.25

static func begin(ride,s: Dictionary,patient: String) -> void:
	s.card_return={"token":patient,"from":"medic","returned":false,
		"place":choose(ride,s,patient),"visit":{"x":ride.aisle.floor_area.position.x,"time":0.,"direction":1}}

static func choose(ride,s: Dictionary,patient: String) -> int:
	# Approach the long bench by the boarding door from the far side.
	# If someone sits there first, guide the patient to another real
	# opening in this row instead of reserving a seat or moving its owner.
	var best:=INF
	var selected:=-1
	for i in ride.seats.size():
		var seat: Dictionary=ride.seats[i]
		if seat.point.z>=ride.aisle.center.z or not Aisle.vacant(s,i,patient): continue
		var x: float=seat.point.x-ride.aisle.center.x
		var score:=absf(x+2.35)
		# A companion in the next place needs room for their knees too.
		for token in s.seats:
			var index: int=s.seats[token]
			if token==patient or Aisle.vacant(s,index,patient): continue
			var neighbour: Vector3=ride.seats[index].point
			if neighbour.z<ride.aisle.center.z and absf(neighbour.x-seat.point.x+Seat.MEDIC.x)<.48:
				score+=10.
		if score<best: best=score; selected=i
	return selected

static func tick(ride,s: Dictionary,dt: float) -> void:
	var ret: Dictionary=s.card_return
	if not ret.has("visit"): return
	var visit: Dictionary=ret.visit
	if not Aisle.vacant(s,ret.place,ret.token):
		ret.place=choose(ride,s,ret.token)
		visit.time=0.
	var target: float=ride.seats[ret.place].point.x-ride.aisle.center.x-Seat.MEDIC.x
	if not is_equal_approx(visit.x,target):
		visit.direction=signf(target-visit.x)
		visit.x=move_toward(visit.x,target,SPEED*dt)
		return
	visit.time=minf(GUIDE,visit.time+dt)
	# Merely walking up to the cushion or starting to lower isn't enough.
	if visit.time>=READY and s.seats.get(ret.token,-1)==ret.place and not s.walkers.has(ret.token):
		ret.erase("visit")

static func present(ride,donor,hurt,seat: Transform3D,s: Dictionary) -> void:
	var visit: Dictionary=s.card_return.visit
	var at:=seat*Seat.MEDIC
	var delta: float=ride.aisle.center.x+visit.x+ride.e.c.ORIGIN.x-at.x
	at.x+=delta
	# Walk on the aisle side of seated legs, then take the last half
	# step towards the cushion. Keep the centre poles on the other side.
	at.z+=.26*smoothstep(0.,1.1,absf(delta))
	donor.global_position=at
	var walking: bool=absf(delta)>.001 and s.get("waiting",[]).is_empty()
	donor.locomotion="walk" if walking else "idle"
	var toward: Vector3=hurt.global_position-at
	var ask:=atan2(toward.x,toward.z)
	var facing:=lerp_angle(visit.direction*PI*.5,ask,smoothstep(0.,.36,visit.time))
	toward=seat.origin-at
	donor.global_rotation.y=lerp_angle(facing,atan2(toward.x,toward.z),smoothstep(ASK,FACE,visit.time))
	if visit.time>=FACE and not ride.offered:
		donor.play_action("offer",READY-FACE)
		ride.offered=true
	elif visit.time<FACE:
		ride.offered=false

static func prompt(ride,s: Dictionary,p,choice: int,key: String) -> String:
	var ret: Dictionary=s.card_return
	var time: float=ret.visit.time
	var patient: bool=ret.token==ride.e.identity(ride.e.c.public,p.peer_id)
	var seated: bool=patient and choice==Aisle.STAND_UP and s.seats.get(ret.token,-1)==ret.place
	var suffix:="" if key.is_empty() else "　"+key
	if time<=0.: return key if not key.is_empty() else "林医生正从车厢那头走来"
	if time<ASK: return "林医生：前臂受伤的是哪位？手指还能动吗？"+suffix
	if seated: return "林医生：先坐稳，我看看绷带。"+suffix
	if choice==ret.place and patient: return "[ E ] 坐到林医生面前"
	if patient and choice>=0: suffix="　[ E ] 坐其他空位"
	if time<GUIDE: return "林医生：伤员请坐我面前这个位子。"+suffix
	if not patient: return key if not key.is_empty() else "请让伤员先到林医生面前坐下"
	if choice==Aisle.STAND_UP: return "[ E ] 起身，换到林医生面前的座位"
	var offset: Vector3=ride.point(ret.place,s.ride_seconds)-p.global_position
	offset=offset.rotated(Vector3.UP,-p.yaw)
	var direction:="身后" if offset.z>0. else "前方"
	if absf(offset.x)>absf(offset.z)*.65: direction="左边" if offset.x<0. else "右边"
	return "林医生面前的座位 · %s %.1f 米"%[direction,Vector2(offset.x,offset.z).length()]+suffix

static func valid(s: Dictionary,capacity: int) -> bool:
	var ret: Dictionary=s.card_return
	if not ret.has("place"): return not ret.has("visit")
	var index=ret.place
	if not (index is int or index is float) or index!=floor(index) or index<0 or index>=capacity: return false
	if ret.from!="medic" or not s.get("boarded",false) or not s.get("seats",{}).has(ret.token): return false
	if not ret.has("visit"): return true
	if ret.returned or ret.get("stowed",false) or float(s.get("ride_seconds",0))>Departure.CLOSE_SECONDS: return false
	if not ret.visit is Dictionary or not s.has("walkers"): return false
	if ret.visit.get("direction")!=1 and ret.visit.get("direction")!=-1: return false
	for key in ["x","time"]:
		var value=ret.visit.get(key)
		if not (value is int or value is float) or not is_finite(value): return false
	return absf(ret.visit.x)<=11.7 and ret.visit.time>=0. and ret.visit.time<=GUIDE
