extends RefCounted
## People outside the restaurant remain the same physical residents after
## the cut. The authority moves them; peers only fit and pose their doubles.
const Edit=preload("res://scripts/campaign/east_signal.gd")
const Space=preload("res://scripts/campaign/campaign_space.gd")
const Look=preload("res://scripts/campaign/retreat_look.gd")
const HURRY=preload("res://assets/after_hours/escape_hurry.tres")
const DRIVE=preload("res://assets/after_hours/escape_drive.tres")
const PACE=preload("res://assets/after_hours/escape_pace.tres")
const VEER=preload("res://assets/after_hours/escape_veer.tres")
const PREFIX="camp_flee_"
const CAST="cast/psx/Character_"
const FIRST=3.45
const FRONT=12
# cross is the beat at x=60, not a pause in front of the camera. Start
# the fast ones farther back so the pavement is still busy on the cut.
# The first twelve identities also belong to existing saves.
const STREET=[
	{"skin":"03","take":HURRY,"height":1.01,"phase":0.71,"start":Vector2(70.12,-59.62),"cross":5.04,"speed":6.65,"lane":0.28},
	{"skin":"Female_04","take":DRIVE,"height":0.94,"phase":0.19,"start":Vector2(69.1,-56.55),"cross":5.27,"speed":5.59,"lane":1.12},
	{"skin":"Male_34","take":VEER,"height":1.04,"phase":0.47,"start":Vector2(68.41,-57.62),"cross":5.55,"speed":4.98,"lane":0.67},
	{"skin":"08","take":DRIVE,"height":0.98,"phase":0.91,"start":Vector2(71.43,-60.08),"cross":5.91,"speed":5.98,"lane":1.4},
	{"skin":"34_Female","take":HURRY,"height":0.92,"phase":0.33,"start":Vector2(73.02,-55.46),"cross":6.08,"speed":5.98,"lane":0.11},
	{"skin":"10","take":PACE,"height":0.97,"phase":0.62,"start":Vector2(70.27,-59.09),"cross":6.41,"speed":4.78,"lane":1.18},
	{"skin":"Female_12","take":DRIVE,"height":0.96,"phase":0.06,"start":Vector2(72.44,-57.21),"cross":6.98,"speed":5.84,"lane":0.38},
	{"skin":"Male_39","take":HURRY,"height":1.06,"phase":0.54,"start":Vector2(74.68,-59.96),"cross":7.64,"speed":6.82,"lane":0.92},
	{"skin":"42_Female","take":VEER,"height":0.93,"phase":0.85,"start":Vector2(71.73,-56.32),"cross":7.44,"speed":4.66,"lane":0.18},
	{"skin":"02","take":DRIVE,"height":1.03,"phase":0.36,"start":Vector2(76.15,-54.82),"cross":8.32,"speed":6.19,"lane":1.38},
	{"skin":"Female_15","take":PACE,"height":0.91,"phase":0.23,"start":Vector2(73.94,-57.68),"cross":8.92,"speed":4.55,"lane":0.82},
	{"skin":"Male_38","take":HURRY,"height":1.0,"phase":0.79,"start":Vector2(76.1,-59.21),"cross":9.44,"speed":6.13,"lane":0.05},
	# A second wave is still passing the shop when control comes back.
	{"skin":"36_Female","take":DRIVE,"height":0.97,"phase":0.87,"start":Vector2(72.12,-55.72),"cross":15.12,"speed":5.67,"lane":1.3},
	{"skin":"14","take":HURRY,"height":1.02,"phase":0.64,"start":Vector2(74.4,-57.05),"cross":17.56,"speed":6.7,"lane":0.62},
	{"skin":"Female_03","take":PACE,"height":0.95,"phase":0.07,"start":Vector2(71.63,-59.64),"cross":18.04,"speed":4.62,"lane":0.12},
	{"skin":"30","take":VEER,"height":1.02,"phase":0.41,"start":Vector2(72.76,-56.58),"cross":19.7,"speed":4.92,"lane":0.89},
	{"skin":"38_Female","take":DRIVE,"height":0.93,"phase":0.93,"start":Vector2(75.53,-57.69),"cross":20.63,"speed":5.27,"lane":1.42},
	{"skin":"11","take":HURRY,"height":0.99,"phase":0.25,"start":Vector2(74.64,-59.9),"cross":21.78,"speed":6.59,"lane":0.46},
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
	var data=w.c.model.data
	var actors=data.five_day.world.actors
	# The entrance takes six seconds to unfold. A previously closed gate
	# must open before the insert, not under the first arrivals' feet.
	var entrance=data.get("compound_gates",{}).get("compound_G-E",{})
	if not entrance.is_empty(): entrance.target=1.
	# Amortise rig setup over the phone call. Restored actors keep their
	# identity, position and gate leg, including the three in older saves.
	for i in STREET.size():
		var ready_at=.18+i*.21 if i<FRONT else Edit.GATE+(i-FRONT)*.31
		if age<ready_at: break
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
	var leg=int(state.get("leg",0))
	var elapsed=1.
	if story.event=="D3-03" and leg==0:
		var run_in=(row.start.x-60.)/row.speed
		var launch=maxf(FIRST,row.cross-run_in-.035)
		elapsed=float(story.event_seconds)-float(meal.get("reel_at",story.event_seconds))-launch
		if elapsed<=0. and not state.get("moving",false):
			body.velocity=Vector3.ZERO
			body.moving=false
			return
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
	var speed=float(row.speed)
	# Already running on entry, then brake only for the bends and the
	# narrow path around the trolley. Never tie anyone to camera velocity.
	if leg>=3 and leg<=5: speed=minf(speed,4.84+row.phase*.62)
	if leg in [1,2,3,4] and body.near(goal,1.52): speed*=.74
	var heading=body.rotation.y
	if leg==0:
		body.travel_speed=speed*lerpf(.64,1.,smoothstep(0.,.19,elapsed))
	else:
		body.travel_speed=move_toward(body.travel_speed,speed,delta*12.2)
	# The first stretch is straight and clear. Keep each runner's lane
	# across the glass rather than steering everyone to one navmesh edge.
	# Old saves outside the strip still get a route to the crossing.
	var run_in_lane=leg==0 and absf(body.global_position.z-goal.z)<.55 and body.global_position.x>=goal.x-.54
	if run_in_lane or leg>=3: body.move_direct(goal,delta)
	else: body.travel(c,goal,delta)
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
