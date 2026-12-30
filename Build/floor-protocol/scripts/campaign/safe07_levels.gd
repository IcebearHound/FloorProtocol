extends RefCounted
## HY-07 section, in metres. +Z is the admission side. The municipal
## benchmark is 6.30 m above the lift lobby (the world origin). The hillside
## plan is staggered: except in the two lift cars a given XZ has ONE floor.
## The half-metre navigation survey and physical stair pitches agree.
const RISE=4.2
const HALF=2.1
const RUN=3.48
const APRON=1.78
const DEPTH=RUN+APRON
const LETTERS=["A","W","C","D","E","—"]
const SECOND=["medical","office","ward"]
const THIRD=["dense","pump"]
const TITLES=["核验登记","监管隔离","机电运维","留置底联"]
# Cut point on the existing side wall, handedness, half width, upper floor,
# door-side wall, back wall, floor/ceiling sheet, index on the enamel press.
const RETURNS=[
	{"x":1.7,"z":-17.53,"sign":1.,"span":2.52,"upper":1,"jamb":163,"back":164,"sheet":82,"tag":0},
	{"x":-5.5,"z":-44.10,"sign":1.,"span":2.29,"upper":2,"jamb":202,"back":203,"sheet":112,"tag":2},
	{"x":6.5,"z":-43.75,"sign":-1.,"span":2.11,"upper":2,"jamb":230,"back":229,"sheet":134,"tag":3},
	{"x":28.6,"z":-48.72,"sign":1.,"span":2.49,"upper":2,"jamb":212,"back":213,"sheet":120,"tag":4}
]
# The incline in the loading passage and its unlisted counterpart: top
# threshold, travel sign, centreline, clear width and the two level aprons.
const STRAIGHTS=[
	{"x":-15.6,"sign":1.,"z":-22.,"span":1.40,"first":1.1,"mid":1.74,"last":1.10,"upper":1,"tag":1},
	{"x":-21.4,"sign":-1.,"z":-60.,"span":1.55,"first":1.80,"mid":1.74,"last":3.70,"upper":3,"tag":5}
]
const CARS=[
	{"x":-17.,"z":-23.39,"upper":1,"tag":6},
	{"x":18.70,"z":-48.50,"upper":2,"tag":7}
]
# Physical public switchroom and its two overlapping four-sided sections.
# The aperture to the old service hall remains outside either return seam.
const EXCHANGE=Vector3(22.50,-8.4,-63.30)
const CORD=Vector3(16.,0.,0.)
const EXTERIOR=6.36
const CORE=3.6
const LOBBY=Rect2(21.1,-56.94,2.8,2.341)
const QUEUE=Rect2(25.7,-24.53,112.,3.04)
const LOWER=Rect2(-35.6,-58.45,9.88,32.45)
const SERVICE=Rect2(-35.6,-61.55,14.2,3.10)
const TREADS=12
const SHAFT_SPAN=RUN+1.74
const SHAFT_RUNS=16
const LIP=Vector3(-35.6,-12.6,-60.)
const INTERVAL=Vector3(-SHAFT_SPAN,-HALF,0.)
const SHAFT=Rect2(LIP.x-SHAFT_RUNS*SHAFT_SPAN,-61.55,SHAFT_RUNS*SHAFT_SPAN,3.10)

static func on_site(s: Dictionary) -> bool:
	return s.get("terraced",false) and s.get("metro",{}).get("stage","floor")=="floor"

static func datum(floor_number: int) -> float:
	return -float(floor_number-1)*RISE

static func name_of(number: int) -> String:
	return "B%d · %s"%[number,TITLES[number-1]]

static func department(key: String) -> int:
	if key in SECOND: return 2
	if key in THIRD: return 3
	return 1

static func region(run: Dictionary) -> Rect2:
	var width=DEPTH if run.has("jamb") else run.first+RUN*2.+run.mid+run.last
	return Rect2(run.x,run.z-run.span,width*run.sign,run.span*2.).abs()

static func corner(run: Dictionary,local_x: float,y: float,z: float) -> Vector3:
	return Vector3(run.x+run.sign*local_x,datum(run.upper)+y,run.z+z)

static func flight(point: Vector2) -> Dictionary:
	for run in RETURNS:
		if absf(point.y-run.z)>run.span: continue
		var along=(point.x-run.x)*run.sign
		if along>=0. and along<=DEPTH: return run
	for run in STRAIGHTS:
		if absf(point.y-run.z)>run.span: continue
		var along=(point.x-run.x)*run.sign
		if along>=0. and along<=run.first+RUN*2.+run.mid+run.last: return run
	return {}

static func in_car(point: Vector2,margin:=.0) -> int:
	for i in CARS.size():
		var car=CARS[i]
		if absf(point.x-car.x)<1.27+margin and absf(point.y-car.z)<1.29+margin: return i
	return -1

static func terrace(x: float,z: float) -> int:
	# Horizontal landings outside the stair boxes. The dashed lines on
	# the survey turn around the B1 switchroom and the B2 patient wing.
	if z>=-17.53: return 1
	if x<=-9.90 and z>=-19.13: return 1
	if x<=-15.59 and z>=(-23.52 if x<=-18.39 else -23.39): return 1
	if x>=10.85 and z>=-21.15: return 1
	if x< -25.58 and z>=-58.46 and z<=-25.97: return 4
	if z> -41.61: return 2
	if x< -8.59: return 3
	if x< -.1: return 2 if z> -44.10 else 3
	if x<9.59: return 2 if z> -43.75 else 3
	if x<17.28: return 2 if z> -45.74 else 3
	if x<20.08: return 2 if z> -48.50 else 3
	return 2 if z> -48.72 else 3

static func height(x: float,z: float) -> float:
	if z> -14.97: return 0.
	if x<LIP.x and SHAFT.has_point(Vector2(x,z)):
		var gap=LIP.x-x
		var n=floori(gap/SHAFT_SPAN)
		return LIP.y-HALF*(n+clampf((gap-n*SHAFT_SPAN)/RUN,0.,1.))
	var run=flight(Vector2(x,z))
	if run.is_empty(): return datum(terrace(x,z))
	var along=(x-run.x)*run.sign
	var top=datum(run.upper)
	if run.has("jamb"):
		var h=HALF*clampf(along/RUN,0.,1.)
		return top-h if z>=run.z else top-RISE+h
	var start=along-run.first
	return top-HALF*(clampf(start/RUN,0.,1.)+clampf((start-RUN-run.mid)/RUN,0.,1.))

static func ground(x: float,z: float) -> Vector3:
	return Vector3(x,height(x,z),z)

static func seated(at: Vector3) -> Vector3:
	return ground(at.x,at.z)

static func place(at: Vector3) -> Vector3:
	at.y+=height(at.x,at.z)
	return at

static func switchroom(point: Vector2) -> int:
	if absf(point.y-EXCHANGE.z)>=EXTERIOR: return -1
	var x=point.x-EXCHANGE.x
	var i=roundi(x/CORD.x)
	if i<0 or i>2 or absf(x-i*CORD.x)>=EXTERIOR: return -1
	return i

static func off_hook(at: Vector3) -> bool:
	return switchroom(Vector2(at.x,at.z))>0

static func public_pin(at: Vector3) -> Vector3:
	if off_hook(at): return Vector3(EXCHANGE.x,EXCHANGE.y,-53.18)
	# The last hardwired reader is on the authorised side of the panel.
	if QUEUE.has_point(Vector2(at.x,at.z)): return Vector3(24.36,-4.2,-23.01)
	return Vector3(-20.,-8.4,-60.) if private_floor(at) else at

static func number(at: Vector3) -> int:
	var p=Vector2(at.x,at.z)
	if in_car(p)!=-1: return clampi(1+roundi(-at.y/RISE),1,3)
	return clampi(1+roundi(-height(at.x,at.z)/RISE),1,4)

static func private_floor(at: Vector3) -> bool:
	return QUEUE.has_point(Vector2(at.x,at.z)) or unlisted(at) or off_hook(at)

static func unlisted(at: Vector3) -> bool:
	return at.x< -21.48 and at.z< -25.97 and (LOWER.has_point(Vector2(at.x,at.z)) or SERVICE.has_point(Vector2(at.x,at.z)) or SHAFT.has_point(Vector2(at.x,at.z)))

static func survey(point: Vector2) -> bool:
	# Passenger-only hydraulic cars are never a short A* link across an
	# open shaft. All three departments have fixed, step-only alternatives.
	if in_car(point,.07)!=-1: return false
	if switchroom(point)>=0 or LOBBY.has_point(point): return false
	if SHAFT.has_point(point) or QUEUE.has_point(point) or LOWER.has_point(point) or SERVICE.has_point(point): return false
	for run in RETURNS:
		if absf(point.y-run.z)>.27: continue
		var x=(point.x-run.x)*run.sign
		if x>=(-3.4 if run.upper==1 else -3.2 if run.tag==4 else -3.) and x<RUN+.08: return false
	return true

static func within_band(from: Vector3,to: Vector3,top: float) -> bool:
	var base=height(to.x,to.z)
	var car=in_car(Vector2(to.x,to.z),.04)
	if car!=-1:
		var ceiling=datum(CARS[car].upper)
		base=ceiling if from.y>ceiling-HALF else ceiling-RISE
	# Jumping down a run is legal. The existing motion guard still checks
	# takeoff, travel, air time, pitch and the complete swept body.
	var extra=1.8 if SHAFT.has_point(Vector2(to.x,to.z)) or not flight(Vector2(to.x,to.z)).is_empty() else 0.
	return to.y>=base-.5 and to.y<=base+top+extra
