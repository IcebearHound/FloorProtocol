extends RefCounted
## The same punched ticket drives the signs, the stops, and the authority.
## Only the server changes rows. A row belongs to a resident, never a seat
## or a transient peer id. Empty rows mean "still on the physical platform".
const Capsize=preload("res://scripts/campaign/night_capsize.gd")
const Tells=preload("res://scripts/campaign/night_tells.gd")
const Signals=preload("res://scripts/campaign/night_signals.gd")
const CARS=["hooks","veil","flood"]
const STATIONS=["ward","kiln","claim","switch","print"]
# The last three stops have a stranded car in the bay. A full manifest
# visits eight distinct sidings; the public loop only visits the first five.
const SIDINGS=STATIONS+CARS
const GRAB=3.52
const REVERSE=5.68
const LIFT=1.16
const BELL=11.
const SHIELD=3.75
const PASSAGE=8.13
const LEVER=Vector2(1.13,3.76)
const TITLES={"hooks":"悬吊车厢","veil":"喜轿专列","flood":"沉车","ward":"倒行病区","kiln":"铸声厂","claim":"失物招领处","switch":"错轨隧道","print":"负片暗房"}
const BERTHS={"hooks":"吊环列检库","veil":"迎亲台","flood":"沉水闸"}
const ORDER=[[0,1,2],[0,2,1],[1,0,2],[1,2,0],[2,0,1],[2,1,0]]
const NAMES=[["青石渡","青石渡东"],["槐安桥","槐安街"],["东堤口","西堤口"],["南栀巷","南枝巷"]]
const CHANGE=3.8
const OPEN=.88
const DWELL=11.
const CLOSE=.94
const STOP_TIME=13.
const WARNING=1.75
const LEAVE=1.16
const MOVIE=11.8
const SAFE="safe"
const LIMIT=8

static func make(seed_value: int) -> Dictionary:
	return {"seed":absi(seed_value)%1000003,"wave":0,"delay":0.,"notice":"","crew":{},
		"serial":0,"people":{},"rooms":{},"film":{},"turnback":{},"dwell":-1.,"timetable":true}

static func register(j: Dictionary,members: Array):
	for token in members:
		if not str(token).is_empty() and j.crew.size()<LIMIT: j.crew[token]=true

static func next(j: Dictionary) -> int:
	j.serial=int(j.serial)+1
	return int(j.serial)

# One ordinary train among two or three lookalikes. Never reinterpret the
# train at the platform in a save made before the automatic timetable.
static func train(j: Dictionary) -> String:
	if j.is_empty(): return SAFE
	var code=int(j.seed)
	var count=3 if code%4!=0 else 2
	var index=int(j.wave)%(count+1)
	var turn=floori(float(j.wave)/(count+1))
	var slot=posmod(count-floori(code/41.)-turn,count+1) if j.has("timetable") else count
	if index==slot: return SAFE
	return CARS[ORDER[(floori(code/4.)+turn)%6][index if index<slot else index-1]]

static func roll(j: Dictionary,notice: String=""):
	j.wave=int(j.wave)+1; j.delay=CHANGE; j.notice=notice; j.dwell=0.

static func aperture(j: Dictionary) -> float:
	if j.is_empty() or j.delay>0.: return 0.
	var t=float(j.get("dwell",0.))
	return smoothstep(0.,OPEN,t)*(1.-smoothstep(DWELL,DWELL+CLOSE,t))

static func displacement(j: Dictionary) -> float:
	if j.get("dwell",0.)<0.: return -43.
	var t=1.-float(j.get("delay",0.))/CHANGE
	# The cut to the following train takes place outside the glazed bays.
	if t<.5: return 43.*smoothstep(0.,.5,t)
	return -43.*(1.-smoothstep(.5,1.,t))

static func siding(kind: String) -> String:
	return BERTHS.get(kind,TITLES[kind])

static func correct_at(j: Dictionary) -> int:
	return (3 if j.has("turnback") else 1)+floori(int(j.seed)/13.)%3

static func stop(j: Dictionary,cursor: int) -> String:
	var slot=correct_at(j)
	if not j.has("turnback"):
		# An old in-flight save has a four-stop ticket. Never reinterpret
		# the sign currently in front of that passenger.
		var old=cursor%4
		if old==slot: return SAFE
		var order=ORDER[(floori(int(j.seed)/23.)+floori(cursor/4.))%6]
		return STATIONS[order[old if old<slot else old-1]]
	var i=cursor%6
	if i==slot: return SAFE
	var position=i if i<slot else i-1
	var stride=1+floori(j.seed/117.)%4
	# Five is prime: any stride 1..4 visits all five different traps.
	return STATIONS[posmod((position-1)*stride+floori(j.seed/23.)+floori(cursor/6.),5)]

static func car_tell(j: Dictionary) -> Dictionary:
	var span=3 if int(j.seed)%4==0 else 4
	return Tells.draw(int(j.seed),train(j),floori(float(j.wave)/span))

static func stop_tell(j: Dictionary,kind: String,cursor: int) -> Dictionary:
	return Tells.draw(int(j.seed),kind,floori(float(cursor)/(6 if j.has("turnback") else 4)))

static func sign_at(j: Dictionary,kind: String=SAFE,cursor: int=0,first:=false) -> Dictionary:
	var names=NAMES[floori(int(j.seed)/47.)%NAMES.size()]
	var rings=2+floori(int(j.seed)/7.)%2
	var pick=stop_tell(j,kind,cursor)
	var fault=pick.get("defect",-1)
	if fault==3: fault=1 if first else 0
	if fault==4: fault=-1 if first else 2
	var odd=-1
	if fault==2: odd=0 if pick.side<0 else rings-1
	return {"name":names[1] if fault==0 else names[0],"count":5-rings if fault==1 else rings,"round":odd<0,"odd":odd}

static func ticket(j: Dictionary) -> String:
	var tag=sign_at(j)
	return "%s   ·   %s盏圆灯"%[tag.name,"两" if tag.count==2 else "三"]

static func start(j: Dictionary,token: String,cursor: int,phase: String,room: String="") -> Dictionary:
	var row={"serial":next(j),"phase":phase,"room":room,"cursor":cursor,"age":0.,
		"x":0.,"d":0.,"yaw":0.,"pitch":-.055,"step":0.,"hurt":0.,"guard":0.,"noise":0.}
	j.people[token]=row
	return row

static func first_stops(j: Dictionary,manifest: Dictionary):
	register(j,manifest.keys())
	if j.people.is_empty() and not manifest.is_empty():
		# Only choose once, before the first decision. Persist the token,
		# never a peer id or a freshly shuffled seat on rejoin.
		var victim=manifest.keys()[int(j.seed)%manifest.size()]
		var cue=1+floori(j.seed/41.)%(correct_at(j)-2) if j.has("turnback") else 1
		j.turnback={"victim":victim,"cue":cue,"state":"armed","spurs":{},"passed":{},"lift":0.,"bell":0.}
		j.turnback.spurs[victim]=stop(j,cue)
	var turn=j.get("turnback",{})
	for token in manifest:
		if j.people.has(token): continue
		if not turn.is_empty() and not turn.spurs.has(token):
			var base=SIDINGS.find(turn.spurs[turn.victim])
			var stride=1+2*(floori(j.seed/71.)%4)
			turn.spurs[token]=SIDINGS[(base+stride*turn.spurs.size())%SIDINGS.size()]
		resume_trip(j,token,0)

static func due(j: Dictionary,token: String) -> bool:
	var turn=j.get("turnback",{})
	return not turn.is_empty() and turn.state!="armed" and turn.spurs.has(token) and not turn.passed.has(token)

static func needs_ride(j: Dictionary,token: String) -> bool:
	return due(j,token) and token!=j.turnback.victim and j.people.get(token,{}).get("phase","") in ["call","stop","gate",SAFE]

static func resume_trip(j: Dictionary,token: String,cursor: int):
	var turn=j.get("turnback",{})
	if not turn.is_empty() and turn.state=="armed" and token==turn.victim and cursor>=turn.cue:
		# Interrupt only the passengers still on the train. Neither delete
		# an existing encounter nor drag a casualty away from their helper.
		turn.state="locked"
		for other in j.people.keys():
			if other!=token and j.people[other].phase in ["stop","leaving"]:
				start(j,other,turn.cue,"witness")
		start(j,token,turn.cue,"snatch")
	elif due(j,token):
		start(j,token,turn.cue,"call")
	else:
		start(j,token,cursor,"stop")

static func turn_back(j: Dictionary,token: String) -> bool:
	if not needs_ride(j,token): return false
	start(j,token,j.turnback.cue,"reverse")
	return true

static func advance_car(j: Dictionary,token: String) -> bool:
	var row=j.people[token]
	match row.phase:
		"leaving":
			if row.age<LEAVE: return false
			resume_trip(j,token,int(row.cursor)+1)
			var passenger=j.people[token]
			if passenger.phase=="stop":
				for key in ["x","d","yaw","pitch"]: passenger[key]=row[key]
		"witness":
			if row.age<GRAB: return false
			start(j,token,row.cursor,"call")
		"snatch","reverse":
			if row.age<(GRAB if row.phase=="snatch" else REVERSE): return false
			open_room(j,token,j.turnback.spurs[token],int(j.turnback.cue))
			j.people[token].duty=true
		_: return false
	return true

static func at_lock(j: Dictionary,token: String):
	var turn=j.turnback
	var i=SIDINGS.find(turn.spurs[token])
	var row=start(j,token,turn.cue,"lock")
	if token==turn.victim: row.x=-1.13
	else:
		row.x=.759+float(i%3)*.753
		row.d=floori(i/3.)*1.033

static func lever_near(row: Dictionary) -> bool:
	return row.get("phase","")=="lock" and Vector2(absf(row.x),row.d).distance_to(LEVER)<1.52

static func can_lift(j: Dictionary,token: String) -> bool:
	var turn=j.turnback
	return turn.state=="locked" and (turn.spurs.size()==1 or (turn.victim!=token and j.people[turn.victim].phase=="lock"))

static func pull(j: Dictionary,token: String) -> bool:
	var row=j.people.get(token,{})
	if not lever_near(row) or j.turnback.state!="locked": return false
	if can_lift(j,token):
		j.turnback.state="released"
		j.turnback.opened_by=token
	elif j.turnback.bell<=0.:
		# The waiting side can hold back the station hazards for crew who
		# are still running. A signal is not a remote revive or an unlock.
		j.turnback.bell=BELL
		j.turnback.rang=token
	else: return false
	return true

static func shielded(j: Dictionary) -> bool:
	return j.get("turnback",{}).get("bell",0.)>BELL-SHIELD

static func tick_lock(j: Dictionary,dt: float):
	var turn=j.get("turnback",{})
	if turn.is_empty(): return
	turn.bell=maxf(0.,turn.bell-dt)
	if turn.state=="released": turn.lift=minf(LIFT,turn.lift+dt)

static func through_lock(j: Dictionary,token: String) -> bool:
	if j.people[token].phase!="lock" or j.turnback.lift<LIFT or j.people[token].d<PASSAGE: return false
	start(j,token,int(j.turnback.cue)+1,"stop")
	return true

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
	Capsize.prepare(j.rooms[number],row)
	Signals.prepare(j.rooms[number],0.)
	row.guard=.78 if kind=="hooks" else 2.
	if kind=="print": row.pitch=-.33

static func disembark(j: Dictionary,token: String):
	if j.people[token].phase!="stop" or due(j,token): return
	var cursor=int(j.people[token].cursor)
	var kind=stop(j,cursor)
	if kind==SAFE: start(j,token,cursor,"gate")
	else: open_room(j,token,kind,cursor)

static func rendezvous(j: Dictionary,token: String,patient: String) -> bool:
	var target=j.people.get(patient,{})
	if target.get("phase","")!="escape": return false
	var own=j.people.get(token,{})
	if own.get("phase","") not in ["","stop","lock","gate",SAFE] or not j.film.is_empty() or due(j,token): return false
	var row=start(j,token,int(own.get("cursor",target.cursor)),"escape",target.room)
	if own.get("phase","")=="lock": row.to_lock=true
	row.guard=6.
	if j.rooms[target.room].kind=="print": row.pitch=-.33
	return true

static func escaped(j: Dictionary,token: String):
	var row=j.people[token]
	var cursor=int(row.cursor)
	leave(j,token)
	if row.get("duty",false):
		j.turnback.passed[token]=true
		at_lock(j,token)
	elif row.get("to_lock",false): at_lock(j,token)
	elif cursor>=0: resume_trip(j,token,cursor+1)

static func cleared(j: Dictionary,token: String) -> bool:
	return j.get("people",{}).get(token,{}).get("phase","")==SAFE

static func gathered(j: Dictionary,manifest: Dictionary,alive: Array) -> bool:
	if manifest.is_empty() or manifest.size()!=alive.size(): return false
	if j.has("turnback") and j.turnback.get("lift",0.)<LIFT: return false
	for token in manifest:
		if not token in alive or not cleared(j,token): return false
		if j.has("turnback") and not j.turnback.passed.has(token): return false
	return true

static func projected(j: Dictionary,manifest: Dictionary) -> bool:
	var film=j.get("film",{})
	if float(film.get("t",0.))<MOVIE or not gathered(j,manifest,film.get("seen",{}).keys()): return false
	return not manifest.is_empty()

static func number(value: Variant,lo: float,hi: float) -> bool:
	return (value is float or value is int) and is_finite(value) and value>=lo and value<=hi

static func integer(value: Variant,lo: int,hi: int=2147483647) -> bool:
	return number(value,lo,hi) and value==floor(value)

static func valid_turn(j: Dictionary,reached: bool) -> bool:
	if not j.has("turnback"): return true
	var turn=j.turnback
	if not turn is Dictionary: return false
	if not reached: return turn.is_empty()
	if turn.get("state") not in ["armed","locked","released"]: return false
	if not integer(turn.get("cue"),1,correct_at(j)-2) or not j.crew.has(turn.get("victim")): return false
	if not number(turn.get("lift"),0.,LIFT) or not number(turn.get("bell"),0.,BELL): return false
	if not turn.get("spurs") is Dictionary or not turn.get("passed") is Dictionary or turn.spurs.size()!=j.crew.size(): return false
	var used=[]
	for token in j.crew:
		var route=turn.spurs.get(token)
		if route not in SIDINGS or route in used: return false
		used.append(route)
	if turn.spurs[turn.victim]!=stop(j,int(turn.cue)): return false
	for token in turn.passed:
		if not j.crew.has(token) or turn.passed[token]!=true: return false
	if turn.bell>0. and not turn.passed.has(turn.get("rang")): return false
	if turn.state=="armed" and (not turn.passed.is_empty() or turn.bell>0.): return false
	if turn.state!="released": return turn.lift==0.
	return turn.passed.has(turn.victim) and turn.passed.has(turn.get("opened_by"))

static func valid_duty(j: Dictionary,token: String,row: Dictionary) -> bool:
	var turn=j.get("turnback",{})
	var phase=row.phase
	var duty=row.get("duty",false)
	var back=row.get("to_lock",false)
	if not duty is bool or not back is bool: return false
	var ordinary=phase in ["stop","leaving","escape","gate",SAFE]
	if turn.is_empty() or turn.state=="armed":
		if not ordinary or duty or back: return false
		return turn.is_empty() or token!=turn.victim or row.cursor<turn.cue
	if phase=="lock" or back:
		if not turn.passed.has(token) or duty or row.cursor!=turn.cue: return false
		if back: return phase=="escape"
		if turn.lift<LIFT:
			if not number(row.get("d"),-.45,3.32): return false
			return number(row.get("x"),-2.45,-.38) if token==turn.victim else number(row.get("x"),.38,2.45)
		return true
	if duty:
		return phase=="escape" and not turn.passed.has(token) and row.cursor==turn.cue and j.rooms[row.room].kind==turn.spurs[token]
	if not ordinary:
		if row.cursor!=turn.cue or turn.passed.has(token): return false
		if phase=="snatch": return token==turn.victim
		return token!=turn.victim and phase in ["witness","call","reverse"]
	if turn.passed.has(token): return turn.lift>=LIFT
	# A faster traveller might already be in a different trap or beyond
	# the first gate when the train loses someone. They still owe a trip.
	return token!=turn.victim and phase in ["gate",SAFE,"escape"]

static func valid(s: Dictionary) -> bool:
	if not s.has("junction"): return true # Upgrade at the next live E-02 tick.
	var j=s.junction
	if not j is Dictionary or not integer(j.get("seed"),0,1000002) or not integer(j.get("serial"),0) or not integer(j.get("wave"),0): return false
	if not number(j.get("delay"),0.,CHANGE) or not j.get("notice") is String or j.notice.length()>72: return false
	if j.has("timetable") and (not j.timetable is bool or not j.timetable or not j.has("dwell")): return false
	if not number(j.get("dwell",0.),-1.,DWELL+CLOSE): return false
	for field in ["crew","people","rooms","film"]:
		if not j.get(field) is Dictionary or j[field].size()>LIMIT: return false
	for token in j.crew:
		if not token is String or token.is_empty() or token.length()>64 or j.crew[token]!=true: return false
	if s.boarded and (s.manifest.size()!=j.crew.size() or not j.crew.keys().all(func(token): return s.manifest.has(token))): return false
	var reached=s.boarded and float(s.ride_seconds)>=35.
	if reached and j.people.size()!=s.manifest.size(): return false
	if not valid_turn(j,reached): return false
	for id in j.rooms:
		var r=j.rooms[id]
		if not id is String or not id.is_valid_int() or not r is Dictionary: return false
		if r.get("kind") not in CARS and r.get("kind") not in STATIONS: return false
		if not s.boarded and r.kind not in CARS: return false
		if s.boarded and r.kind in CARS and not r.kind in j.get("turnback",{}).get("spurs",{}).values(): return false
		if not number(r.get("t"),0.,1e9) or not integer(r.get("marks"),0,2) or not integer(r.get("variant"),0,5) or r.get("side") not in [-1,1,-1.,1.]: return false
		if not number(r.get("x"),-6.,6.) or not number(r.get("d"),-10.,35.): return false
		if not Capsize.valid(r): return false
		if r.has("act") and (not number(r.get("beat"),0.,1e9) or not number(r.get("focus"),0.,Capsize.STARE)): return false
		if r.has("round_time"):
			if r.kind!="ward" or not number(r.round_time,0.,Signals.LOOK+Signals.SIREN+Signals.RUSH): return false
			if r.marks==2 and r.round_time!=0.: return false
		elif r.kind=="ward" and r.marks!=0: return false
		if r.has("drop_time"):
			if r.kind!="claim" or not number(r.drop_time,0.,Signals.DROP+Signals.CRUSH+Signals.LIFT): return false
			if r.marks!=1 and r.drop_time!=0.: return false
		elif r.kind=="claim" and r.marks>1: return false
		if r.has("chimes") and (r.kind!="kiln" or not integer(r.chimes,0,4)): return false
		if r.kind not in ["ward","flood","claim"] and r.marks!=0: return false
	for token in j.people:
		var row=j.people[token]
		if not j.crew.has(token) or not row is Dictionary or not integer(row.get("serial"),1,int(j.serial)): return false
		if not row.get("phase") is String or not integer(row.get("cursor"),-1): return false
		if not row.get("room") is String or (not row.room.is_empty())!=(row.phase=="escape"): return false
		if row.phase=="escape" and not j.rooms.has(row.room): return false
		if not valid_duty(j,token,row): return false
		if not s.boarded and (row.cursor!=-1 or row.phase!="escape"): return false
		if s.boarded and (not s.manifest.has(token) or row.cursor<0 or float(s.ride_seconds)<35.): return false
		if row.phase in ["gate",SAFE] and stop(j,int(row.cursor))!=SAFE: return false
		# A stop spans the whole 23.39 m B10 shell, including the offset
		# boarding datum on compact maps. Other rooms keep their own limit.
		var span=12. if row.phase in ["stop","leaving"] else 6.
		if not number(row.get("x"),-span,span) or not number(row.get("d"),-5.,32.) or not number(row.get("yaw"),-3.15,3.15) or not number(row.get("pitch"),-1.5,1.5): return false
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
