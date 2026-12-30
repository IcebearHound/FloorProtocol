extends RefCounted
## Metres along the impossible path, never a district position. One signed
## coordinate also drives the tread/rung contacts and the repeating scenery.
enum { STAIR, ROAD, LADDER }
const GOING=.28445
const RISE=.2094
const RUN=8.*GOING
const FLIGHT=RUN+1.36
# One straight and its blind bend. The same signed metres locate both the
# host's windbreaks and the camera used by a predicting guest.
const BLOCK=32.
const STOP=8.
const BAY=2.15
const LANE=1.84
const CANOPY=2.62
const BOARD=.35
const BUS_TIME=3.84
const RUNG=.32
const SHAFT=RUNG*7.
const PERIOD=[FLIGHT,BLOCK,SHAFT]
const SPEED=[1.78,3.16,1.6]
const WIDTH=[.51,3.46,0.]
const RETURN=1.34
const HELP=1.65
const STALE=.35
# Between campaign snapshots, never predict as far as a full step or rung.
const MAX_LEAD=.145
const FACTS=["borrowed_floor","borrowed_stop","borrowed_rung"]
const TITLES=["一楼半","下一站，槐荫里","第七根横档"]

# Both sides of the veil use the same time base. The scenery may keep
# moving briefly; a pose only ever blends towards a confirmed sample.
class CueClock:
	var stamp=-1.
	var remaining=0.
	var age=0.
	var fresh=true

	func blend(row: Dictionary,dt: float,authority: bool,was_visible: bool=true) -> float:
		var t=row.t+maxf(0.,row.out)
		var gap=t-stamp
		fresh=not was_visible or stamp<0. or gap<0. or gap>STALE
		stamp=t
		if authority or fresh:
			age=t
			remaining=0.
			return 1.
		age=clampf(age+dt,t,t+MAX_LEAD)
		if gap>0.: remaining=minf(gap,MAX_LEAD)
		var part=minf(dt/remaining,1.) if remaining>0. else 1.
		remaining=maxf(0.,remaining-dt)
		return part

static func begin(id: int,serial: int,kind: int,event: String,up: bool) -> Dictionary:
	return {"id":id,"serial":serial,"kind":kind,"event":event,"up":up,
		"t":0.,"at":0.,"side":0.,"peak":0.,"seen":false,"answer":0.,
		"helper":0,"light":0.,"out":-1.,"ending":""}

static func treads(at: float) -> float:
	return floorf(at/FLIGHT)*8.+minf(fposmod(at,FLIGHT)/GOING,8.)

static func foot_phase(kind: int,at: float) -> float:
	if kind==STAIR: return treads(at)
	return at/RUNG if kind==LADDER else at/.676

static func stop_offset(at: float) -> float:
	return wrapf(at-STOP,-BLOCK*.5,BLOCK*.5)

static func shelter(at: float) -> bool:
	return absf(stop_offset(at))<=BAY

static func step(kind: int,walk: Vector2,yaw: float) -> Vector2:
	var stride=walk.limit_length(1.)
	if kind==LADDER: return Vector2(0.,-stride.y*SPEED[LADDER])
	var heading=stride.rotated(-yaw)
	return Vector2(heading.x,-heading.y)*SPEED[kind]

static func move(row: Dictionary,stride: Vector2,dt: float):
	var width=float(WIDTH[row.kind])
	var next=row.at+stride.y*dt
	if row.kind==ROAD:
		# There is room to wait under the canopy, not to pass through
		# the windbreak panels at either end.
		if not shelter(next):
			if row.side>LANE: next=row.at
			else: width=LANE
	row.side=clampf(row.side+stride.x*dt,-minf(width,2.14),width)
	row.at=next

static func advance(row: Dictionary,axis: Vector2,aim: Vector2,active: bool,dt: float):
	if row.out>=0.:
		row.out+=dt
		return
	row.t+=dt
	# Once the bus has answered, let it pass. A tiny step or stick drift
	# can no longer make a moving bus disappear in front of the passenger.
	if row.kind==ROAD and row.answer>=BOARD:
		row.answer=minf(1.,row.answer+dt/BUS_TIME)
		if row.answer>=1.: finish(row,"alone")
		return
	if not active:
		if row.kind!=STAIR: row.answer=0.
		return
	var stride=step(row.kind,axis,aim.x)
	move(row,stride,dt)
	var still=axis.length_squared()<.01
	match row.kind:
		STAIR:
			var climbed=treads(row.at)
			row.peak=maxf(row.peak,climbed)
			if row.peak>=13.: row.seen=true
			if row.seen: row.answer=clampf((row.peak-climbed)/7.,0.,1.)
		ROAD:
			if absf(row.at)>=BLOCK-.1: row.seen=true
			var waiting=row.seen and row.side>=CANOPY and shelter(row.at) and still
			row.answer=minf(1.,row.answer+dt/BUS_TIME) if waiting else 0.
		LADDER:
			if absf(row.at)>=SHAFT*2.: row.seen=true
			var behind=aim.y<-.84 if row.up else aim.y>.84
			row.answer=minf(1.,row.answer+dt/1.13) if row.seen and still and behind else 0.
	if row.answer>=1.: finish(row,"alone")

static func guide(row: Dictionary,id: int,dt: float):
	if row.out>=0.: return
	if id!=row.helper:
		row.light=0.
		row.helper=id
	if id==0: return
	row.light=minf(1.,row.light+dt/HELP)
	if row.light>=1.: finish(row,"beam")

static func finish(row: Dictionary,reason: String):
	if row.out>=0.: return
	row.ending=reason
	row.out=0.
