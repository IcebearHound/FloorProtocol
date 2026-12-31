extends RefCounted
## Metres along the line (d = -Z) and seconds on the host's room clock.
## The light, sound, mesh and hit test all sample the same moving fronts.
const ROUNDS=[5.15,12.05]
const ROUND_GATE=2.31
const LOOK=.34
const SIREN=1.49
const RUSH=1.58
const BEDS=3
const SPACING=2.67
const BELL_PERIOD=4.35
const POUR=2.17
const IGNITION=POUR-.91
const SOUND_SPEED=22.
const PULSE=.33
const ECHO=.67
const PRESS=Vector2(2.44,14.74)
const PRESS_RADIUS=1.21
const WEIGH=.68
const DROP=1.92
const CRUSH=.41
const LIFT=.67
const CROSSING=3.93
const TRAIN_START=1.32
const TRACK=1.614
const SPLIT=2.42
const SIGNAL_GATE=17.44
const TRAIN=6.43
const LIGHT=1.32
const EXPOSURES=[3.91,10.29]
const SHUTTER=1.73
const DEVELOP=2.06
const TRAVERSE=1.49
const OFFSET=1.352
const ADVANCE=2.54
const SEDAN=5.4
const STILL=3.21
const BELL=2.42
const GUEST_BOW=2.611
const UPPER_TIER=.126
const LAUNCH=3.39
const PASS=5.23
const BOW=-.54

# Only the two triggered set pieces need an extra clock. The bells count
# struck housings, not time spent hiding. Old rooms retain cleared ground.
static func prepare(r: Dictionary,d: float):
	match r.kind:
		"ward":
			if r.has("round_time"): return
			r.round_time=0.
			for trigger in ROUNDS:
				if d>trigger+ROUND_GATE-.32: r.marks+=1
		"claim":
			if r.has("drop_time"): return
			r.drop_time=0.
			if r.marks==1: r.marks=2 # Already holding the old exit tag.
		"kiln":
			if r.has("chimes"): return
			r.chimes=0
			for passed in [5.43,11.43,17.43,22.03]:
				if d>passed: r.chimes+=1

static func round_side(r: Dictionary) -> float:
	return r.side if r.marks==0 else -r.side

static func round_gate(r: Dictionary) -> float:
	return ROUNDS[int(r.marks)]+ROUND_GATE

static func bed_depth(r: Dictionary,index: int) -> float:
	var travel=clampf((r.round_time-LOOK-SIREN)/RUSH,0.,1.)
	return ROUNDS[int(r.marks)]-5.33+travel*16.92-index*SPACING

static func rounds(r: Dictionary,d: float,watched: bool,dt: float):
	if r.marks>=2: return
	if r.round_time<LOOK and (d<ROUNDS[int(r.marks)] or not watched):
		r.round_time=maxf(0.,r.round_time-dt*2.)
		return
	r.round_time+=dt
	if r.round_time>=LOOK+SIREN+RUSH:
		r.marks+=1
		r.round_time=0.

static func rolling(p: Dictionary,r: Dictionary) -> bool:
	if r.marks>=2 or r.round_time<LOOK+SIREN or p.x*round_side(r)<-.09: return false
	for i in BEDS:
		if absf(p.d-bed_depth(r,i))<1.38: return true
	return false

static func double_bell(r: Dictionary) -> bool:
	return (floori(r.t/BELL_PERIOD)+int(r.variant)/2)%2==1

static func furnace(r: Dictionary) -> float:
	return fmod(r.t,BELL_PERIOD)

static func wave(r: Dictionary,d: float) -> float:
	return furnace(r)-POUR-(23.-d)/SOUND_SPEED

static func blast(r: Dictionary,d: float) -> bool:
	var age=wave(r,d)
	return (age>=0. and age<=PULSE) or (double_bell(r) and age>=ECHO and age<=ECHO+PULSE)

static func resonance(r: Dictionary,d: float) -> float:
	return wave(r,d)-(ECHO if double_bell(r) else 0.)

static func weighing(r: Dictionary) -> bool:
	return r.marks==1 and r.drop_time>0.

static func pressing(r: Dictionary) -> bool:
	return weighing(r) and r.drop_time>=WEIGH

static func over_scale(p: Dictionary) -> bool:
	return Vector2(p.x,p.d).distance_squared_to(PRESS)<.84*.84

static func ram_height(r: Dictionary) -> float:
	if r.marks==2: return 0.
	return smoothstep(DROP-.42,DROP,r.drop_time)*(1.-smoothstep(DROP+CRUSH,DROP+CRUSH+LIFT,r.drop_time))

static func ram_hit(p: Dictionary,r: Dictionary) -> bool:
	if not pressing(r) or r.drop_time<DROP or r.drop_time>DROP+CRUSH: return false
	return Vector2(p.x,p.d).distance_to(PRESS)<PRESS_RADIUS

# Two directions of travel, then a simultaneous pair which opens out
# around the centre strip. No invisible train remains after the last tail.
static func run(r: Dictionary) -> int:
	return mini(3,floori(r.t/CROSSING))

static func run_time(r: Dictionary) -> float:
	return r.t-run(r)*CROSSING

static func rail_side(r: Dictionary) -> float:
	return r.side if run(r)==0 else -r.side if run(r)==1 else 0.

static func front(r: Dictionary) -> float:
	var travel=smoothstep(TRAIN_START,3.83,run_time(r))
	return lerpf(-5.6,33.86,travel) if run(r)==1 else lerpf(27.34,-10.2,travel)

static func car_offset(r: Dictionary,d: float) -> float:
	return (d-front(r))*(-1. if run(r)==1 else 1.)

static func rail_danger(r: Dictionary,x: float) -> bool:
	return absf(x)>.69 if run(r)==2 else rail_side(r)*x>-.21

static func train_hits(p: Dictionary,r: Dictionary) -> bool:
	var diff=car_offset(r,p.d)
	return run(r)<3 and diff>=-.38 and diff<TRAIN and rail_danger(r,p.x)

# The enlarger stops twice. The second lamp is safe immediately; the
# original one develops a silhouette and becomes lethal at shutter close.
static func transfer_index(r: Dictionary) -> int:
	for i in EXPOSURES.size():
		var age=r.t-EXPOSURES[i]
		if age>=0. and age<DEVELOP: return i
	return -1

static func exposure(r: Dictionary) -> float:
	var i=transfer_index(r)
	return -1. if i<0 else r.t-EXPOSURES[i]

static func pool(r: Dictionary) -> Vector2:
	# Project the spare lamp diagonally forward. A light directly abreast
	# of the passenger is invisible while following the first one.
	var travel=r.t-.71
	var jumps=0
	for start in EXPOSURES:
		travel-=clampf(r.t-start,0.,DEVELOP)
		if r.t-start>=DEVELOP: jumps+=1
	var d=clampf(travel*TRAVERSE+jumps*ADVANCE,.19,20.65)
	var x: float
	if jumps==0:
		x=OFFSET*smoothstep(.35,4.21,d)
	elif jumps==1:
		var u=(r.t-EXPOSURES[0]-DEVELOP)/(EXPOSURES[1]-EXPOSURES[0]-DEVELOP)
		x=OFFSET*(pow(sin(PI*clampf(u,0.,1.)),2.)-1.)
	else:
		x=OFFSET*(1.-smoothstep(16.41,19.36,d))
	return Vector2(r.side*x,d)

static func second_pool(r: Dictionary) -> Vector2:
	return pool(r)*Vector2(-1.,1.)+Vector2(0.,ADVANCE)

static func lit(at: Vector2,r: Dictionary) -> bool:
	var age=exposure(r)
	if age>=0. and at.distance_squared_to(second_pool(r))<=LIGHT*LIGHT: return true
	return age<SHUTTER and at.distance_squared_to(pool(r))<=LIGHT*LIGHT

static func flash(at: Vector2,r: Dictionary) -> bool:
	return exposure(r)>=SHUTTER and at.distance_squared_to(second_pool(r))>LIGHT*LIGHT

# The poles of the litter, not the bell, are what clip an upright head.
static func lantern(r: Dictionary) -> float:
	return fmod(r.t,SEDAN)

static func procession(r: Dictionary) -> float:
	return lerpf(r.d,-4.1,smoothstep(LAUNCH,PASS,lantern(r)))

static func under_poles(p: Dictionary,r: Dictionary) -> bool:
	return lantern(r)>=LAUNCH and lantern(r)<PASS and absf(p.d-procession(r))<1.71
