extends RefCounted
## People outside the restaurant remain the same physical residents after
## the cut. The authority moves them; peers only fit and pose their doubles.
const Space=preload("res://scripts/campaign/campaign_space.gd")
const Look=preload("res://scripts/campaign/retreat_look.gd")
const HURRY=preload("res://assets/after_hours/escape_hurry.tres")
const DRIVE=preload("res://assets/after_hours/escape_drive.tres")
const PACE=preload("res://assets/after_hours/escape_pace.tres")
const VEER=preload("res://assets/after_hours/escape_veer.tres")
const PREFIX="camp_flee_"
const CAST="cast/psx/Character_"
const FIRST=3.55
# Distinct beats at the glass, not a timer multiplied by an actor index.
# start = (shop x, z), lane = metres from centre at the open half of the gate.
const STREET=[
	{"skin":"03","take":HURRY,"height":1.01,"phase":.71,"start":Vector2(64.35,-59.62),"wait":0.,"speed":4.07,"lane":.28},
	{"skin":"Female_04","take":DRIVE,"height":.94,"phase":.19,"start":Vector2(65.72,-56.55),"wait":.13,"speed":3.56,"lane":1.12},
	{"skin":"Male_34","take":VEER,"height":1.04,"phase":.47,"start":Vector2(63.32,-57.62),"wait":.48,"speed":2.49,"lane":.67},
	{"skin":"08","take":DRIVE,"height":.98,"phase":.91,"start":Vector2(66.84,-60.08),"wait":.32,"speed":3.84,"lane":1.4},
	{"skin":"34_Female","take":HURRY,"height":.92,"phase":.33,"start":Vector2(68.95,-55.46),"wait":.2,"speed":3.78,"lane":.11},
	{"skin":"10","take":PACE,"height":.97,"phase":.62,"start":Vector2(64.86,-59.09),"wait":.84,"speed":2.46,"lane":1.18},
	{"skin":"Female_12","take":DRIVE,"height":.96,"phase":.06,"start":Vector2(69.37,-57.21),"wait":1.21,"speed":3.65,"lane":.38},
	{"skin":"Male_39","take":HURRY,"height":1.06,"phase":.54,"start":Vector2(70.65,-59.96),"wait":1.37,"speed":4.22,"lane":.92},
	{"skin":"42_Female","take":VEER,"height":.93,"phase":.85,"start":Vector2(67.52,-56.32),"wait":1.12,"speed":2.38,"lane":.18},
	{"skin":"02","take":DRIVE,"height":1.03,"phase":.36,"start":Vector2(69.2,-54.82),"wait":1.94,"speed":3.6,"lane":1.38},
	{"skin":"Female_15","take":PACE,"height":.91,"phase":.23,"start":Vector2(66.29,-57.68),"wait":2.38,"speed":2.32,"lane":.82},
	{"skin":"Male_43","take":HURRY,"height":1.,"phase":.79,"start":Vector2(70.92,-59.21),"wait":2.55,"speed":3.76,"lane":.05},
]

# Ease a remote runner over the actual interval between two host marks.
# A fixed fraction of the difference per frame makes a foreground runner
# lurch and coast at the packet rate instead of keeping a steady cadence.
var stamp=-1.
var anchor=Vector3.ZERO
var yaw=0.
var sample_age=0.
var span=.1

func follow(body,sample: Dictionary,clock: float,delta: float):
	var goal=Vector3(sample.position[0],sample.position[1],sample.position[2])
	if stamp!=clock:
		span=clampf(clock-stamp,.04,.14)
		if stamp<0. or clock<stamp or clock-stamp>.32:
			body.position=goal
			body.rotation.y=float(sample.yaw)
		anchor=body.position
		yaw=body.rotation.y
		stamp=clock
		sample_age=0.
	sample_age+=delta
	var k=minf(sample_age/span,1.)
	body.position=anchor.lerp(goal,k)
	body.rotation.y=lerp_angle(yaw,float(sample.yaw),k)
	body.moving=sample.moving and sample_age<span+.18

static func index(key: String) -> int:
	return int(key.trim_prefix(PREFIX))

static func dress(avatar,row: Dictionary):
	avatar.scale=Vector3.ONE*row.height
	var names=row.take.fit(avatar,row.phase)
	if row.take==VEER:
		var look=Look.new()
		look.name="ShoulderCheck"
		avatar.skeleton.add_child(look)
		look.bind(names)

static func stage(w,age: float):
	var actors=w.c.model.data.five_day.world.actors
	# Amortise rig setup over the phone call. Restored actors keep their
	# identity, position and gate leg, including the three in older saves.
	for i in STREET.size():
		if age<.18+i*.21: break
		var key=PREFIX+str(i)
		if actors.has(key): continue
		var row=STREET[i]
		var point=Vector3(row.start.x,.14 if row.start.y< -58.46 else .05,row.start.y)
		w.spawn_actor(key,0,Space.point(w.c,"B06",point),"fleeing")
		actors[key].skin=CAST+row.skin
		actors[key].yaw=-PI*.5

static func move(c,key: String,body,state: Dictionary,delta: float):
	var story=c.model.data.five_day
	var meal=story.world.get("pizza",{})
	var row=STREET[index(key)]
	var elapsed=10.
	if story.event=="D3-03":
		elapsed=float(story.event_seconds)-float(meal.get("reel_at",story.event_seconds))-FIRST-row.wait
		if elapsed<=0.:
			body.velocity=Vector3.ZERO
			body.moving=false
			return
	var leg=int(state.get("leg",0))
	if leg>=7 or story.world.get("camp",{}).get("locked",false):
		state.phase="left"; body.moving=false; return
	if leg==3 and Space.legacy(c,"east_gate",body.position).z> -3.:
		# Older snapshots can already be beside the cart.
		leg=4; state.leg=4
	var lane=float(row.lane)
	var side=(lane-.75)*1.47
	var road=row.start.y> -58.46
	# Keep two streams either side of the relocated lamp, then fan out
	# along the avenue. The last turn is outside the trolley's east end.
	var route=[Space.point(c,"B06",Vector3(60,.05,row.start.y+(.5-row.phase)*.48)),
		Space.point(c,"east_gate",Vector3(43+side,.05,(-56.65 if road else -59.1)+side*.32)),
		Space.point(c,"east_gate",Vector3(43+side,.05,-9.-row.phase*1.65))]
	# The compact district's pedestrian leaf takes more of the opening.
	# Narrow the lanes only for the crossing, well past the east cart wheel.
	var gap=-.65+lane*.52 if Space.active(c) else .05+lane*.77
	for at in [Vector3(37.32+lane,.13,-5.86),Vector3(37.32+lane,.13,gap),
			Vector3(32,.13,gap),Vector3(25,.13,-2.+lane*1.84)]:
		route.append(Space.point(c,"east_gate",at))
	var goal=c.ORIGIN+route[leg]
	var start=lerpf(.32,1.,smoothstep(0.,.42+row.phase*.35,elapsed))
	var pivot=leg in [3,4] and body.near(goal,1.34)
	var speed=row.speed*start*(.76 if pivot else 1.)
	var heading=body.rotation.y
	body.travel_speed=move_toward(body.travel_speed,speed,delta*7.8)
	if leg<3: body.travel(c,goal,delta)
	else: body.move_direct(goal,delta)
	body.avatar.locomotion="run" if body.moving else "idle"
	if body.moving: body.rotation.y=lerp_angle(heading,body.rotation.y,1.-exp(-delta*12.))
	if body.near(goal,.54 if leg<3 else .19): state.leg=leg+1

static func present(c,key: String,body):
	body.avatar.locomotion="run" if body.moving else "idle"
	var row=STREET[index(key)]
	if row.take==VEER:
		var at=Space.legacy(c,"B06",body.position)
		var look=body.avatar.skeleton.get_node("ShoulderCheck")
		look.sample((61.74-at.x)/row.speed)
