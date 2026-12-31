extends RefCounted
## Shared by the on-foot bearing and the paper plan. These are walking
## stops, not the positions of documents on a worktop or inside a hatch.
const Hall=preload("res://scripts/campaign/safe07_concourse.gd")
const APPROACH={
	"register":Vector3(-12,0,2.887),"medical":Vector3(12.295,0,-.63),
	"meal":Vector3(19.731,0,-16.65),"safe_meal_table":Vector3(12.332,0,-13.45),
	"morning_log":Vector3(9.07,0,-7.5),"alarm":Vector3(-1.125,0,-7.5)
}

static func stop(x: float,z: float) -> Vector3:
	return Vector3(x,0.,z)

static func build(nav):
	# The south waiting area and north delivery corridor only meet through
	# the two opposed doors. Door movements never sever the graph.
	var cross=stop(0,4.5)
	var through=stop(0,-7.5)
	var meal_entry=stop(12,-7.5)
	nav.chain([Hall.SPAWN,stop(0,6.55),cross,stop(0,1.36),stop(0,-1.42),stop(0,-4.62),through])
	nav.chain([cross,stop(-5.91,4.5),stop(-9.17,4.5),stop(-9.17,5.62),stop(-12,5.62),APPROACH.register])
	nav.chain([stop(-12,5.62),stop(-14.81,5.62),stop(-14.81,3.37)])
	nav.chain([cross,stop(6.,4.5),stop(11,4.5),stop(11,2.32),stop(11,.85),stop(12.295,.377),APPROACH.medical])
	nav.chain([stop(11,4.5),stop(16,4.5),stop(24,4.5),stop(24,2.41),stop(24,-.19),stop(19.,-.19),stop(19.,-2.25),stop(16.12,-2.25),stop(15.,-.27),APPROACH.medical])
	nav.chain([stop(-26,-7.5),stop(-18,-7.5),stop(-10,-7.5),stop(-7.29,-7.5),stop(-4.82,-7.5),
		APPROACH.alarm,through,Hall.LOBBY,APPROACH.morning_log,meal_entry,stop(19.,-7.5),stop(26.,-7.5)])
	nav.chain([Hall.LOBBY,Hall.LIFT+Hall.CAR])
	var left=stop(10.46,-10.045)
	var right=stop(14.19,-10.045)
	var landing=stop(12,-10.045)
	var table=stop(12.332,-12.253)
	nav.chain([meal_entry,landing,table,APPROACH.safe_meal_table])
	nav.chain([left,landing,right,stop(17.978,-10.045),stop(17.978,-13.515),stop(17.978,-16.65),APPROACH.meal])
	for entry in [left,right]:
		nav.chain([entry,stop(entry.x,-12.253),table])
		nav.chain([stop(entry.x,-12.253),stop(entry.x,-16.973),stop(entry.x,-19.092)])
	nav.chain([stop(left.x,-16.973),stop(right.x,-16.973),stop(17.978,-16.973),stop(17.978,-16.65)])
	for i in 2:
		var center=Hall.ROOMS[i].get_center().x
		var inner=stop(center,-12.61)
		var join=stop(center,-17.096)
		nav.chain([stop(center,-7.5),stop(center,-10.72),inner,stop(center,-14.69),join,stop(center,-19.28)])
		for side in [-1,1]:
			var reach=center+side*1.98
			nav.chain([inner,stop(reach,-12.61),stop(reach,-13.04)])
			nav.chain([join,stop(reach,-17.096),stop(reach,-17.684)])
		var turn=center+(6 if not i else -6)
		nav.chain([inner,stop((turn+center)*.5,-12.61),stop((turn+center)*.5,-12.),stop(turn,-12.),stop(turn,-16.22)])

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
		# Aim at the latch on this side until someone opens the door.
		var door=c.safe07.DOORS.find(key)
		if door>=0:
			var room=Hall.ROOMS[door]
			end=stop(room.get_center().x,-10.72 if room.has_point(Vector2(start.x,start.z)) else -7.5)
	elif key in c.safe07.BED_KEYS:
		end=stop(goal.x,goal.z+1.63)
	if nav.selected!=key or end!=nav.last_goal or now-nav.last_plan_at>365:
		nav.selected=key; nav.last_goal=end; nav.last_plan_at=now
		nav.leg_start=start
		nav.plan(c,start,end)
		# Keep long straight runs straight. Never cut a corner at the bed,
		# counter or vestibule to shave a few centimetres off the bearing.
		for i in range(nav.route.size()-1,0,-1):
			if clear(c,start,nav.route[i]):
				nav.route=nav.route.slice(i)
				break
	while not nav.route.is_empty() and start.distance_to(nav.route.front())<.425:
		nav.leg_start=nav.route.pop_front()
	if start.distance_to(end)<.94 or nav.route.is_empty(): return goal
	return nav.route.front()
