extends RefCounted
## The same punched ticket drives the signs, the stops, and the authority.
## Only the server changes rows. A row belongs to a resident, never a seat
## or a transient peer id. Empty rows mean "still on the physical platform".
const CARS=["hooks","veil","flood"]
const STATIONS=["ward","kiln","claim"]
const TITLES={"hooks":"悬吊车厢","veil":"喜轿专列","flood":"沉车","ward":"倒行病区","kiln":"铸声厂","claim":"失物招领处"}
const ORDER=[[0,1,2],[0,2,1],[1,0,2],[1,2,0],[2,0,1],[2,1,0]]
const NAMES=[["青石渡","青石渡东"],["槐安桥","槐安街"],["东堤口","西堤口"],["南栀巷","南枝巷"]]
const CHANGE=3.8
const OPEN=.88
const LEAVE=1.16
const MOVIE=11.8
const SAFE="safe"
const LIMIT=8

static func make(seed_value: int) -> Dictionary:
	return {"seed":absi(seed_value)%1000003,"wave":0,"delay":0.,"notice":"","crew":{},
		"serial":0,"people":{},"rooms":{},"film":{}}

static func register(j: Dictionary,members: Array):
	for token in members:
		if not str(token).is_empty() and j.crew.size()<LIMIT: j.crew[token]=true

static func next(j: Dictionary) -> int:
	j.serial=int(j.serial)+1
	return int(j.serial)

# Two or three different impostors on each circuit. Missing the true car
# changes the order on the next circuit, not the punched destination.
static func train(j: Dictionary) -> String:
	if j.is_empty(): return SAFE
	var code=int(j.seed)
	var count=3 if code%4!=0 else 2
	var index=int(j.wave)%(count+1)
	if index==count: return SAFE
	var turn=floori(float(j.wave)/(count+1))
	return CARS[ORDER[(floori(code/4.)+turn)%6][index]]

static func roll(j: Dictionary,wait: String):
	j.wave=int(j.wave)+1; j.delay=CHANGE; j.notice=wait

static func displacement(j: Dictionary) -> float:
	var t=1.-float(j.get("delay",0.))/CHANGE
	# The cut to the following train takes place outside the glazed bays.
	if t<.5: return 43.*smoothstep(0.,.5,t)
	return -43.*(1.-smoothstep(.5,1.,t))

static func stop(j: Dictionary,cursor: int) -> String:
	var slot=1+floori(int(j.seed)/13.)%3
	var i=cursor%4
	if i==slot: return SAFE
	var order=ORDER[(floori(int(j.seed)/23.)+floori(cursor/4.))%6]
	return STATIONS[order[i if i<slot else i-1]]

static func sign_at(j: Dictionary,kind: String=SAFE) -> Dictionary:
	var names=NAMES[floori(int(j.seed)/47.)%NAMES.size()]
	var rings=2+floori(int(j.seed)/7.)%2
	return {"name":names[1] if kind=="ward" else names[0],"count":5-rings if kind=="kiln" else rings,"round":kind!="claim"}

static func ticket(j: Dictionary) -> String:
	var tag=sign_at(j)
	return "%s   ·   %s盏圆灯"%[tag.name,"两" if tag.count==2 else "三"]

static func rejection(kind: String) -> String:
	match kind:
		"hooks": return "车走了。倒吊的人还在车顶爬。"
		"veil": return "红灯笼灭了。那顶盖头没有落下来。"
		"flood": return "一车水退进了隧道。"
	return "那是接应车。等它绕回来。"

static func start(j: Dictionary,token: String,cursor: int,phase: String,room: String="") -> Dictionary:
	var row={"serial":next(j),"phase":phase,"room":room,"cursor":cursor,"age":0.,
		"x":0.,"d":0.,"yaw":0.,"pitch":-.055,"step":0.,"hurt":0.,"guard":0.,"noise":0.}
	j.people[token]=row
	return row

static func first_stops(j: Dictionary,manifest: Dictionary):
	for token in manifest:
		if not j.people.has(token): start(j,token,0,"stop")

static func leave(j: Dictionary,token: String):
	if not j.people.has(token): return
	var room=j.people[token].room
	j.people.erase(token)
	if room!="" and not j.people.values().any(func(p): return p.room==room): j.rooms.erase(room)

static func open_room(j: Dictionary,token: String,kind: String,cursor: int):
	var number=str(next(j))
	var x=2.18 if (int(j.seed)+int(number))%2==1 else -2.18
	j.rooms[number]={"kind":kind,"t":0.,"marks":0,"x":x if kind=="claim" else 0.,
		"d":-4.4 if kind=="ward" else 16.,"side":signf(x),"variant":(int(j.seed)+int(number))%6}
	var row=start(j,token,cursor,"escape",number)
	row.guard=2.

static func disembark(j: Dictionary,token: String):
	var cursor=int(j.people[token].cursor)
	var kind=stop(j,cursor)
	if kind==SAFE: start(j,token,cursor,"gate")
	else: open_room(j,token,kind,cursor)

static func rendezvous(j: Dictionary,token: String,patient: String) -> bool:
	var target=j.people.get(patient,{})
	if target.get("phase","")!="escape": return false
	var own=j.people.get(token,{})
	if own.get("phase","")=="escape" or not j.film.is_empty(): return false
	var row=start(j,token,int(own.get("cursor",target.cursor)),"escape",target.room)
	row.guard=5.
	return true

static func escaped(j: Dictionary,token: String):
	var cursor=int(j.people[token].cursor)
	leave(j,token)
	if cursor>=0: start(j,token,cursor+1,"stop")

static func cleared(j: Dictionary,token: String) -> bool:
	return j.get("people",{}).get(token,{}).get("phase","")==SAFE

static func gathered(j: Dictionary,manifest: Dictionary,alive: Array) -> bool:
	if manifest.is_empty() or manifest.size()!=alive.size(): return false
	for token in manifest:
		if not token in alive or not cleared(j,token): return false
	return true

static func projected(j: Dictionary,manifest: Dictionary) -> bool:
	var film=j.get("film",{})
	if float(film.get("t",0.))<MOVIE or not gathered(j,manifest,film.get("seen",{}).keys()): return false
	return not manifest.is_empty()

static func number(value: Variant,lo: float,hi: float) -> bool:
	return (value is float or value is int) and is_finite(value) and value>=lo and value<=hi

static func integer(value: Variant,lo: int,hi: int=2147483647) -> bool:
	return number(value,lo,hi) and value==floor(value)

static func valid(s: Dictionary) -> bool:
	if not s.has("junction"): return true # Upgrade at the next live E-02 tick.
	var j=s.junction
	if not j is Dictionary or not integer(j.get("seed"),0,1000002) or not integer(j.get("serial"),0) or not integer(j.get("wave"),0): return false
	if not number(j.get("delay"),0.,CHANGE) or not j.get("notice") is String or j.notice.length()>72: return false
	for field in ["crew","people","rooms","film"]:
		if not j.get(field) is Dictionary or j[field].size()>LIMIT: return false
	for token in j.crew:
		if not token is String or token.is_empty() or token.length()>64 or j.crew[token]!=true: return false
	if s.boarded and (s.manifest.size()!=j.crew.size() or not j.crew.keys().all(func(token): return s.manifest.has(token))): return false
	if s.boarded and float(s.ride_seconds)>=35. and j.people.size()!=s.manifest.size(): return false
	for id in j.rooms:
		var r=j.rooms[id]
		if not id is String or not id.is_valid_int() or not r is Dictionary: return false
		if r.get("kind") not in CARS and r.get("kind") not in STATIONS: return false
		if s.boarded!=(r.kind in STATIONS): return false
		if not number(r.get("t"),0.,1e9) or not integer(r.get("marks"),0,2) or not integer(r.get("variant"),0,5) or r.get("side") not in [-1,1,-1.,1.]: return false
		if not number(r.get("x"),-6.,6.) or not number(r.get("d"),-10.,35.): return false
	for token in j.people:
		var row=j.people[token]
		if not j.crew.has(token) or not row is Dictionary or not integer(row.get("serial"),1,int(j.serial)): return false
		if row.get("phase") not in ["stop","leaving","escape","gate",SAFE] or not integer(row.get("cursor"),-1): return false
		if not row.get("room") is String or (not row.room.is_empty())!=(row.phase=="escape"): return false
		if row.phase=="escape" and not j.rooms.has(row.room): return false
		if not s.boarded and (row.cursor!=-1 or row.phase!="escape"): return false
		if s.boarded and (not s.manifest.has(token) or row.cursor<0 or float(s.ride_seconds)<35.): return false
		if row.phase in ["gate",SAFE] and stop(j,int(row.cursor))!=SAFE: return false
		if not number(row.get("x"),-6.,6.) or not number(row.get("d"),-5.,32.) or not number(row.get("yaw"),-3.15,3.15) or not number(row.get("pitch"),-1.5,1.5): return false
		for key in ["age","step","hurt","guard","noise"]:
			if not number(row.get(key),0.,1e9): return false
	for id in j.rooms:
		if not j.people.values().any(func(row): return row.room==id): return false
	if not j.film.is_empty():
		if not s.boarded or not gathered(j,s.manifest,s.manifest.keys()): return false
		if not number(j.film.get("t"),0.,MOVIE) or not integer(j.film.get("serial"),1,int(j.serial)) or not j.film.get("seen") is Dictionary: return false
		if j.film.t<MOVIE and not j.film.seen.is_empty(): return false
		for token in j.film.seen:
			if not s.manifest.has(token) or j.film.seen[token]!=true: return false
	return not s.arrived or projected(j,s.manifest)
