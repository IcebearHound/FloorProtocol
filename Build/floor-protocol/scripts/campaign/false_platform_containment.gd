extends RefCounted
## The queue occupies the original standing slab. These visible isolation grids
## fence its rail edge and blind end; only the original inner leaf can close.
## The chase router queries the actual crowd capsule against the actual scene.
const Space=preload("res://scripts/campaign/campaign_space.gd")
const END=70.64
const RAIL=-78.55
const WALL=-70.185
const HEIGHT=3.2
const CELL=.6
const GRID_START=Vector2(28.55,-78.15)
const GRID_SIZE=Vector2i(70,13)
var _platform: WeakRef
var a:
	get: return _platform.get_ref() if _platform else null
var fences=[]
var free_cells={}
var edges={}
var routes={}
var clock=0.0
var cache_until=0.0
var enabled=false
var capsule=CapsuleShape3D.new()

func setup(platform):
	_platform=weakref(platform); fences=[]; free_cells.clear(); edges.clear(); routes.clear(); clock=0.0
	capsule.radius=.26; capsule.height=1.68
	var source=a.w.Assets.instantiate("isolation_grid"); a.w.root.add_child(source)
	# Tile the source grid rather than stretching one mesh along 42 metres.
	for z in [RAIL,WALL]:
		for i in 15:
			var left=a.LINE-.04+(END-a.LINE+.08)*i/15.0
			var right=a.LINE-.04+(END-a.LINE+.08)*(i+1)/15.0
			fence(source,"FalsePlatformSideFence",Vector3((left+right)*.5,a.FLOOR,z),Vector3(right-left,HEIGHT,.08),0)
	for i in 3:
		var near=RAIL-.04+(WALL-RAIL+.08)*i/3.0
		var far=RAIL-.04+(WALL-RAIL+.08)*(i+1)/3.0
		fence(source,"FalsePlatformEndFence",Vector3(END,a.FLOOR,(near+far)*.5),Vector3(.08,HEIGHT,far-near),PI/2)
	source.free(); visuals(false)

func fence(source: Node3D,title: String,at: Vector3,size: Vector3,angle: float):
	var body=StaticBody3D.new(); body.name=title; a.w.root.add_child(body)
	body.position=Space.point(a.c,"B10",at); body.collision_mask=2; body.set_meta("npc_no_vault",true)
	source.global_transform=Transform3D(Basis(Vector3.UP,angle),Vector3.ZERO)
	a.w.underground.well.fitted(source,body,size,Vector3(-size.x*.5,-.08,-size.z*.5))
	a.w.underground.well.body_shape(body,Vector3(0,size.y*.5-.08,0),size)
	fences.append(body)

func visuals(show: bool):
	if enabled!=show:
		free_cells.clear(); edges.clear(); routes.clear()
	enabled=show
	for body in fences:
		body.visible=show; body.collision_layer=1 if show else 0

func advance(delta: float):
	clock+=delta
	# Dropped physical cargo is allowed to change this room. Invalidate the
	# query cache periodically so a route never trusts yesterday's obstacle.
	if clock>=cache_until:
		free_cells.clear(); edges.clear(); cache_until=clock+.8

func point(cell: Vector2i) -> Vector3:
	return a.c.ORIGIN+Space.point(a.c,"B10",Vector3(GRID_START.x+cell.x*CELL,a.FLOOR+.03,GRID_START.y+cell.y*CELL))

func cell_of(at: Vector3) -> Vector2i:
	var local=Space.legacy(a.c,"B10",at-a.c.ORIGIN)
	return Vector2i(clampi(roundi((local.x-GRID_START.x)/CELL),0,GRID_SIZE.x-1),clampi(roundi((local.z-GRID_START.y)/CELL),0,GRID_SIZE.y-1))

func in_grid(cell: Vector2i) -> bool:
	return cell.x>=0 and cell.y>=0 and cell.x<GRID_SIZE.x and cell.y<GRID_SIZE.y

func cell_free(cell: Vector2i) -> bool:
	if not in_grid(cell): return false
	if free_cells.has(cell): return free_cells[cell]
	var query=PhysicsShapeQueryParameters3D.new()
	query.shape=capsule; query.transform=Transform3D(Basis.IDENTITY,point(cell)+Vector3.UP*.87)
	query.collision_mask=9; query.collide_with_areas=false; query.margin=.015
	var clear=a.c.game.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()
	free_cells[cell]=clear; return clear

func sweep(actor: CharacterBody3D,from: Vector3,to: Vector3) -> bool:
	var pose=actor.global_transform; pose.origin=from
	return not actor.test_move(pose,Vector3(to.x-from.x,0,to.z-from.z))

func nearby_cell(actor: CharacterBody3D,at: Vector3) -> Vector2i:
	var center=cell_of(at); var candidates=[]
	for x in range(-2,3):
		for z in range(-2,3):
			var cell=center+Vector2i(x,z)
			if cell_free(cell): candidates.append(cell)
	candidates.sort_custom(func(l,r): return point(l).distance_squared_to(at)<point(r).distance_squared_to(at))
	for cell in candidates:
		var ground=at; ground.y=point(cell).y
		if sweep(actor,ground,point(cell)): return cell
	return Vector2i(-1,-1)

func edge_free(actor: CharacterBody3D,from: Vector2i,to: Vector2i) -> bool:
	if not cell_free(to): return false
	var key=Vector4i(from.x,from.y,to.x,to.y)
	if not edges.has(key): edges[key]=sweep(actor,point(from),point(to))
	return edges[key]

func path(actor: CharacterBody3D,goal: Vector3) -> Array:
	var start=nearby_cell(actor,actor.global_position); var finish=nearby_cell(actor,goal)
	if start.x<0 or finish.x<0: return []
	var open=[start]; var previous={}; var cost={start:0}; var visited={}
	while not open.is_empty():
		open.sort_custom(func(l,r): return cost[l]+absi(l.x-finish.x)+absi(l.y-finish.y)<cost[r]+absi(r.x-finish.x)+absi(r.y-finish.y))
		var current=open.pop_front()
		if current==finish:
			var result=[point(current)]
			while current!=start: current=previous[current]; result.push_front(point(current))
			result.append(goal); return result
		visited[current]=true
		for step in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var next=current+step
			if visited.has(next) or not edge_free(actor,current,next): continue
			var distance=int(cost[current])+1
			if distance>=int(cost.get(next,2147483647)): continue
			cost[next]=distance; previous[next]=current
			if next not in open: open.append(next)
	return []

func chase_goal(index: int,actor: CharacterBody3D,target: CharacterBody3D) -> Vector3:
	var goal=target.global_position
	# Before full-party sealing the crowd stays on the inner side, leaving the
	# same real doorway available to the lone returner.
	goal.x=maxf(a.c.ORIGIN.x+a.LINE+.5+Space.offset(a.c,"B10").x,goal.x)
	goal.y=a.c.ORIGIN.y+Space.point(a.c,"B10",Vector3(0,a.FLOOR+.03,0)).y
	if sweep(actor,actor.global_position,goal): routes.erase(index); return goal
	var cell=cell_of(goal); var route=routes.get(index,{})
	if route.is_empty() or route.target!=target.get_instance_id() or route.cell!=cell or clock>=float(route.until):
		route={"target":target.get_instance_id(),"cell":cell,"until":clock+.4,"points":path(actor,goal)}; routes[index]=route
	while not route.points.is_empty():
		var offset=route.points[0]-actor.global_position; offset.y=0
		if offset.length()>.14: break
		route.points.pop_front()
	# Skip lattice anchors that are already reachable by one capsule sweep.
	# A running target crossing cells cannot repeatedly send its pursuer back
	# to the nearest start-cell centre instead of around the actual obstacle.
	for waypoint_index in range(route.points.size()-1,0,-1):
		if sweep(actor,actor.global_position,route.points[waypoint_index]):
			for _remove in waypoint_index: route.points.pop_front()
			break
	return actor.global_position if route.points.is_empty() else route.points[0]

func restore():
	for body in fences:
		if is_instance_valid(body): body.collision_layer=0; body.queue_free()
	fences=[]; free_cells.clear(); edges.clear(); routes.clear(); enabled=false
