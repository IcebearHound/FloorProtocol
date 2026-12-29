extends RefCounted
## Shared by the on-foot bearing and the paper plan. These are walking
## stops, not the positions of documents on a worktop or inside a hatch.
const Hall=preload("res://scripts/campaign/safe07_concourse.gd")
const APPROACH={
	"register":Vector3(-7,0,5.25),"medical":Vector3(7,0,5.25),
	"meal":Vector3(0,0,-3.76),"safe_meal_table":Vector3(0,0,-3.15),
	"morning_log":Vector3(6.1,0,-.72),"alarm":Vector3(0,0,5.5)
}

static func build(nav):
	var middle=Vector3(0,0,5.25)
	var cross=Vector3(0,0,-1)
	var queue=Vector3(-7,0,9.32)
	nav.chain([Hall.SPAWN,queue,Vector3(-7,0,7.28),APPROACH.register])
	nav.chain([Vector3(-9.32,0,9.32),queue,Vector3(-3.62,0,9.32)])
	nav.chain([APPROACH.register,Vector3(-3.56,0,5.25),middle,Hall.LOBBY,APPROACH.medical])
	nav.chain([Hall.LOBBY,Hall.LIFT+Vector3.FORWARD*.86,Hall.LIFT+Vector3.BACK*1.77])
	nav.chain([APPROACH.alarm,middle,Vector3(0,0,3.35),Vector3(0,0,.365),cross,APPROACH.safe_meal_table,APPROACH.meal])
	nav.chain([Vector3(6.1,0,-1),APPROACH.morning_log])
	nav.chain([Vector3(12.19,0,5.25),Vector3(14.15,0,5.25)])
	nav.chain([cross,Vector3(3.15,0,-1),Vector3(3.15,0,-3.52)])
	for side in [-1,1]:
		var wrap=Vector3(side*12.19,0,5.25)
		var door=Vector3(side*8,0,-1)
		nav.chain([Vector3(side*7,0,5.25),wrap,Vector3(side*12.19,0,1.905),Vector3(side*12.19,0,-1),door,Vector3(side*6.1,0,-1),Vector3(side*3.15,0,-1),cross])
		var entry=Vector3(side*8,0,-3.15)
		nav.chain([door,entry])
		# Pass the fully swung leaf before turning down the bed aisle.
		var inner=7.56 if side>0 else -6.8
		var outer=9.8 if side>0 else -4.2
		var join=Vector3(inner,0,-6.68)
		for lane in [inner,outer]:
			nav.chain([entry,Vector3(lane,0,-3.15),Vector3(lane,0,-4.7),Vector3(lane,0,-6.68),Vector3(lane,0,-8.65)])
		var dressing=Vector3(12.18*side,0,-6.68)
		var junction=Vector3(12.18*side,0,-5.87)
		nav.chain([Vector3(outer,0,-6.68),join])
		nav.chain([Vector3((outer if side>0 else inner),0,-6.68),dressing,junction,Vector3(12.18*side,0,-3.85)])
		nav.chain([junction,Vector3(14.04*side,0,-5.87),Vector3(14.04*side,0,-3.85)])
		nav.chain([dressing,Vector3(12.18*side,0,-8.573)])
		for z in [-7.774,-8.832]:
			nav.chain([dressing,Vector3(12.574*side,0,z),Vector3(14.21*side,0,z)])

# Eye-height rays clear bench seats and tabletops which stop a body.
# A horizontal cast also handles moving door leaves and the lift sill.
static func clear(c,start: Vector3,finish: Vector3) -> bool:
	var query=c.residential_space.query(c.ORIGIN+start)
	query.motion=finish-start
	var sweep=c.game.get_world_3d().direct_space_state.cast_motion(query)
	return sweep.size()==2 and sweep[0]>.997

static func waypoint(nav,c,key: String,start: Vector3,goal: Vector3) -> Vector3:
	# Someone already at the hatch should be pointed at the pass, not
	# turned round to stand on the queue mark behind their heels.
	var eye=start+Vector3.UP*1.45
	if eye.distance_to(goal)<1.85 and c.game.clear_line(c.ORIGIN+eye,c.ORIGIN+goal):
		nav.route.clear()
		nav.last_plan_at=-1000
		return goal
	var now=Time.get_ticks_msec()
	var end=APPROACH.get(key,Vector3(goal.x,0.,goal.z))
	if key.begins_with("safe_room_"):
		end.z=-3.15 if start.z< -2. else -1.
	if nav.selected!=key or end!=nav.last_goal or now-nav.last_plan_at>365:
		nav.selected=key; nav.last_goal=end; nav.last_plan_at=now
		nav.plan(c,start,end)
		# Keep long straight runs straight. Never cut a corner at the bed,
		# counter or vestibule to shave a few centimetres off the bearing.
		for i in range(nav.route.size()-1,0,-1):
			if clear(c,start,nav.route[i]):
				nav.route=nav.route.slice(i)
				break
	while not nav.route.is_empty() and start.distance_to(nav.route.front())<.425:
		nav.route.pop_front()
	if start.distance_to(end)<.94 or nav.route.is_empty(): return goal
	return nav.route.front()
