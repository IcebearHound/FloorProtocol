extends RefCounted
## Small authored route graph: stairs, entrances and doorways, not a straight line through walls.
var points=[]
var links=[]
var route=[]
var selected=""
var last_goal=Vector3.INF
var map_id=0
const Layout=preload("res://scripts/campaign/neighborhood_layout.gd")
var query_parameters=NavigationPathQueryParameters3D.new()
var query_result=NavigationPathQueryResult3D.new()
var last_plan_at=-1000
var last_nav_iteration=0
var last_navigation_map=RID()
var native_reachable=false
func node(at: Vector3) -> int:
	for i in points.size():
		if points[i].distance_to(at)<.05: return i
	points.append(at); links.append([]); return points.size()-1
func edge(a: Vector3,b: Vector3):
	var ai=node(a); var bi=node(b)
	if bi not in links[ai]: links[ai].append(bi); links[bi].append(ai)
func chain(path: Array):
	for i in range(1,path.size()): edge(path[i-1],path[i])
func build(c):
	points=[]; links=[]; route=[]; selected=""; map_id=c.map.get_instance_id()
	last_plan_at=-1000; last_nav_iteration=0; last_navigation_map=RID(); native_reachable=false
	if c.map_kind=="intake":
		# SAFE-07 has three front doorways and partitions, not the old apartment
		# stair graph. Desk visitors reach the central hall around the desks.
		chain([Vector3(-7,0,5.25),Vector3(-4.5,0,5.25),Vector3(-4.5,0,1),Vector3(0,0,1),Vector3(4.5,0,1),Vector3(4.5,0,5.25),Vector3(7,0,5.25)])
		# The centre aisle reaches the counter. The place setting is to its right.
		chain([Vector3(0,0,1),Vector3(0,0,-1),Vector3(0,0,-3.15),Vector3(0,0,-3.76)])
		chain([Vector3(0,0,-1),Vector3(-8,0,-1),Vector3(-8,0,-3.15),Vector3(-7,0,-3.15)])
		chain([Vector3(0,0,-1),Vector3(8,0,-1),Vector3(8,0,-3.15)])
		return
	if Layout.active(c): return
	for offset in [Vector3.ZERO,Vector3(-24,0,-20)]:
		for floor_index in range(4):
			var y=-6.4+floor_index*3.2
			chain([offset+Vector3(-6,y,8),offset+Vector3(0,y,8),offset+Vector3(6,y,8),offset+Vector3(11,y,8.7)])
			if floor_index<3:
				var stairs=c.residential_life.stair_route(y,y+3.2,offset)
				chain([offset+Vector3(11,y,8.7)]+stairs+[offset+Vector3(11,y+3.2,8.7)])
	chain([Vector3(11,-9.6,8.7)]+c.residential_life.stair_route(-9.6,-6.4)+[Vector3(11,-6.4,8.7)])
	for key in c.door_keys():
		if not key.begins_with("npc_") and key!="home_door": continue
		var pos=c.targets[key].global_position-c.ORIGIN; pos.y=3.2*roundf((pos.y-1.2)/3.2)
		var shift=Vector3(-24,0,-20) if key.begins_with("npc_b_") else Vector3.ZERO
		var south=pos.z-shift.z>8; var sign_z=-1 if south else 1
		var out=pos+Vector3(0,0,sign_z*1.0); var inside=pos-Vector3(0,0,sign_z*1.0)
		var x=shift.x+(-6 if pos.x-shift.x< -2 else 6 if pos.x-shift.x>2 else 0)
		chain([Vector3(x,pos.y,shift.z+8),out,inside])
	chain([Vector3(11,-6.4,8.7),Vector3(15.6,-6.4,8.15),Vector3(17,-6.4,8.55),Vector3(17,-6.4,21),Vector3(12.5,-6.4,23.5),Vector3(-7,-6.4,23.5),Vector3(-18,-6.4,23.5),Vector3(-28,-6.4,23.5),Vector3(-28,-6.4,16.7),Vector3(-33,-6.4,16.7),Vector3(-33,-6.4,12.9),Vector3(-34.3,-6.4,12.9)])
	chain([Vector3(-7,-6.4,23.5),Vector3(-12,-6.4,23.5),Vector3(-12,-6.4,0),Vector3(-9,-6.4,0),Vector3(-9,-6.4,-11.4),Vector3(-11,-6.4,-11.4),Vector3(-13,-6.4,-11.3)])
	chain([Vector3(-18,-6.4,23.5),Vector3(-18,-6.55,28),Vector3(-18,-6.4,32),Vector3(10,-6.4,32),Vector3(10,-6.4,40),Vector3(13,-6.4,41)])
	chain([Vector3(-28,-6.4,23.5),Vector3(-52,-6.4,23.5),Vector3(-52,-6.4,20.5),Vector3(-52,-6.4,16),Vector3(-46,-6.4,16)])
	chain([Vector3(-18,-6.4,32),Vector3(-43,-6.4,32),Vector3(-43,-6.4,41),Vector3(-43,-6.4,44.3),Vector3(-45.75,-6.4,44.3),Vector3(-45.75,-6.4,47)])
	chain([Vector3(17,-6.4,21),Vector3(26,-6.4,21),Vector3(26,-6.55,16),Vector3(34,-6.55,16),Vector3(34,-6.4,21),Vector3(57,-6.4,21),Vector3(57,-6.4,10),Vector3(55.2,-6.4,-12),Vector3(55.2,-6.27,-17)])
	chain([Vector3(-9,-6.4,-11.4),Vector3(-9,-6.4,-32),Vector3(-4.9,-6.4,-32),Vector3(-4.9,-6.4,-38.5),Vector3(-4.9,-6.4,-41.92),Vector3(-3,-6.4,-41.92)])
	chain([Vector3(-4.9,-6.4,-32),Vector3(-2,-6.4,-31.5),Vector3(1,-6.4,-31.5)])
	chain([Vector3(0,0,5),Vector3(3,0,3),Vector3(3,0,-1),Vector3(5,0,-1),Vector3(5,0,-3),Vector3(5.2,0,-5.6)])
func nearest(c,at: Vector3) -> int:
	var best=-1; var score=INF
	for i in points.size():
		if absf(points[i].y-at.y)>1.8: continue
		var distance=points[i].distance_to(at)
		if distance>=score: continue
		if not c.game.clear_line(c.ORIGIN+at+Vector3.UP*1.45,c.ORIGIN+points[i]+Vector3.UP*1.45): continue
		best=i; score=distance
	if best>=0: return best
	for i in points.size():
		var distance=points[i].distance_to(at)
		if distance<score: best=i; score=distance
	return best
func plan(c,start: Vector3,goal: Vector3):
	var a=nearest(c,start); var b=nearest(c,goal); var distances={a:0.0}; var previous={}; var todo=[a]
	while not todo.is_empty():
		todo.sort_custom(func(x,y): return distances[x]<distances[y]); var current=todo.pop_front()
		if current==b: break
		for next in links[current]:
			var cost=distances[current]+points[current].distance_to(points[next])
			if cost>=distances.get(next,INF): continue
			distances[next]=cost; previous[next]=current
			if next not in todo: todo.append(next)
	route=[]
	if not distances.has(b): return
	var cursor=b; route.push_front(points[cursor])
	while cursor!=a: cursor=previous[cursor]; route.push_front(points[cursor])
func waypoint(c,key: String,start: Vector3,goal: Vector3) -> Vector3:
	if map_id!=c.map.get_instance_id(): build(c)
	if Layout.active(c): return neighborhood_waypoint(c,key,start,goal)
	var floor_goal=Vector3(goal.x,3.2*roundf((goal.y-1.0)/3.2),goal.z)
	if selected!=key or last_goal.distance_to(floor_goal)>2.0:
		selected=key; last_goal=floor_goal; plan(c,start,floor_goal)
	# Nearby targets on the same floor should not send the player back to an anchor.
	if start.distance_to(floor_goal)<4.0 and c.game.clear_line(c.ORIGIN+start+Vector3.UP*1.45,c.ORIGIN+goal): return goal
	while not route.is_empty() and start.distance_to(route[0])<.85: route.pop_front()
	return goal if route.is_empty() else route[0]

func neighborhood_waypoint(c,key: String,start: Vector3,goal: Vector3) -> Vector3:
	var region=c.map.get_node_or_null("Navigation")
	if not region: native_reachable=false; return start
	var nav=region.neighborhood_map
	if nav!=last_navigation_map:
		last_navigation_map=nav; last_plan_at=-1000; selected=""; route.clear(); native_reachable=false
	# The first map iteration can be empty while its region is still being
	# synchronized. Do not cache a failed path or walk straight through walls.
	if not nav.is_valid() or NavigationServer3D.map_get_iteration_id(nav)==0: native_reachable=false; return start
	var floor_goal=Vector3(goal.x,3.2*roundf((goal.y-1)/3.2)+.04,goal.z)
	if key.begins_with("companion_") or key=="pursuer": floor_goal=goal-Vector3.UP
	elif c.targets.has(key):
		var target=c.targets[key]
		if target.has_meta("approach"): floor_goal=c.map.to_local(target.get_parent().to_global(target.get_meta("approach")))
		elif target.get_parent().has_meta("resident_index"): floor_goal=c.map.to_local(target.get_parent().global_position)
	if c.five_day.enabled():
		floor_goal=c.map.to_local(c.five_day.navigation_goal(key,c.ORIGIN+start,c.ORIGIN+floor_goal))
		var stops=c.five_day.route_waypoints(key,c.ORIGIN+start)
		if not stops.is_empty(): floor_goal=c.map.to_local(stops[0])
	var now=Time.get_ticks_msec()
	var iteration=NavigationServer3D.map_get_iteration_id(nav)
	if selected!=key or last_goal.distance_to(floor_goal)>.8 or now-last_plan_at>750 or iteration!=last_nav_iteration:
		# query_path projects the start and destination and returns an empty
		# path when no region can serve them. A separate nearest-owner query
		# repeats that district-wide scan, including while following a route.
		selected=key; last_goal=floor_goal; last_plan_at=now
		last_nav_iteration=iteration
		query_parameters.map=nav; query_parameters.start_position=c.ORIGIN+start; query_parameters.target_position=c.ORIGIN+floor_goal
		# The landscaped map exceeds the engine's 4096-polygon search default.
		query_parameters.path_search_max_polygons=32768 if c.map.get_meta("courtyard_revision",0)>=2 or preload("res://scripts/campaign/campaign_space.gd").active(c) else 4096
		var path=PackedVector3Array()
		if c.five_day.enabled(): path=c.five_day.underground.well.navigation_path(query_parameters)
		else:
			NavigationServer3D.query_path(query_parameters,query_result); path=query_result.get_path()
		route=[]
		native_reachable=not path.is_empty() and path[-1].distance_to(c.ORIGIN+floor_goal)<.65
		# A closed doorway can split the path. Pursuers approach the reachable
		# side first, where their physical door interaction can open it.
		if native_reachable or (key=="pursuer" and path.size()>1):
			for point in path: route.append(point-c.ORIGIN)
	if not native_reachable and (key!="pursuer" or route.is_empty()): return start
	var arrival=.14 if key.begins_with("companion_") or key=="pursuer" else .7
	if c.five_day.enabled() and is_instance_valid(c.five_day.underground.well.cabin) and start.distance_to(c.five_day.underground.well.CENTER)<4: arrival=.18
	while not route.is_empty():
		var delta=route[0]-start
		if Vector2(delta.x,delta.z).length()>arrival or absf(delta.y)>.45: break
		route.pop_front()
	return (floor_goal if native_reachable else start) if route.is_empty() else route[0]
