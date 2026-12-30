extends RefCounted
## The half-metre schedule is authored with the walls in atrium/egress.py.
## AStar uses real 3D cost, including each individual pitch of a stair.
const Grade=preload("res://scripts/campaign/section_grade.gd")
const DELTA=[256,1,257,-255]
const REGION=Rect2i(-84,-56,681,204)
var graph=AStar3D.new()
var cursor=0
var phase=0
var sheet=0
var stock: Array[PackedInt32Array]=[]
var toes: Array[PackedInt32Array]=[]
var station: Array[int]=[]

static func serial(cell: Vector2i) -> int:
	return ((cell.x+128)<<8)+cell.y+96

static func address(id: int) -> Vector2i:
	return Vector2i((id>>8)-128,(id&255)-96)

func begin(sheets: Array):
	graph.clear()
	stock.clear()
	toes.clear()
	station.clear()
	cursor=0
	phase=0
	sheet=0
	var count=0
	for floor_node in sheets:
		if not floor_node.has_meta("steps"): continue
		stock.append(floor_node.get_meta("steps"))
		toes.append(floor_node.get_meta("crossings"))
		count+=stock[-1].size()
	if graph.get_point_capacity()<count+2048: graph.reserve_space(count+2048)

func advance(until: int=0) -> bool:
	# Both loops can yield halfway through a storey. All points exist before
	# the first edge is connected, even if Start resumes a cancelled preload.
	while phase<2:
		while sheet<stock.size():
			var batch=stock[sheet]
			while cursor<batch.size():
				var word=batch[cursor]
				var id=word>>4
				if phase==0:
					graph.add_point(id,Grade.point(address(id)))
				else:
					for n in 4:
						if word&(1<<n): graph.connect_points(id,id+DELTA[n])
				cursor+=1
				if until>0 and cursor%128==0 and Time.get_ticks_usec()>=until: return false
			cursor=0
			sheet+=1
		sheet=0
		phase+=1
	if phase==2:
		for batch in toes:
			for i in range(0,batch.size(),2): graph.connect_points(batch[i],batch[i+1])
		phase=3
		stock.clear()
		toes.clear()
	return true

func restrict(door: Dictionary,direction: int):
	# Positive means along the door's surveyed normal. Sever only reverse
	# edges across its plane, not an entire row of an adjacent corridor.
	var loc: Vector3=door.pos
	var center=Grade.cell(loc)
	var radius=ceili(door.width)+1
	var axis: Vector2=door.normal
	var tangent=Vector2(axis.y,-axis.x)
	for dx in range(-radius,radius+1):
		var cell=center+Vector2i(tangent*dx)
		var id=serial(cell)
		if not graph.has_point(id): continue
		var original=graph.get_point_position(id)
		var across=Vector2(original.x-loc.x,original.z-loc.z)
		if absf(across.dot(tangent))>door.width*.5+.05: continue
		for neighbor in graph.get_point_connections(id):
			var point=graph.get_point_position(neighbor)
			var toward=Vector2(point.x-original.x,point.z-original.z).dot(axis)
			if direction*toward<-.1: graph.disconnect_points(id,neighbor,false)

func station_survey(subway,space: PhysicsDirectSpaceState3D):
	# The subway still changes its collision footprint when the car arrives.
	for id in station: graph.remove_point(id)
	station.clear()
	if not subway.enabled: return
	var shape=BoxShape3D.new()
	shape.size=Vector3(.44,1.0,.44)
	var query=PhysicsShapeQueryParameters3D.new()
	query.shape=shape
	query.collision_mask=1
	for section in subway.PLATFORM:
		for x in range(ceili(section.position.x*2),ceili(section.end.x*2)):
			for z in range(ceili(section.position.y*2),ceili(section.end.y*2)):
				var cell=Vector2i(x,z)
				var id=serial(cell)
				if graph.has_point(id): continue
				var point=Grade.point(cell)
				query.transform=Transform3D(Basis.IDENTITY,point+Vector3.UP*.85)
				if not space.intersect_shape(query,1).is_empty(): continue
				graph.add_point(id,point)
				station.append(id)
	for id in station:
		for step in DELTA:
			if not graph.has_point(id+step): continue
			if step==257 and (not graph.has_point(id+1) or not graph.has_point(id+256)): continue
			if step==-255 and (not graph.has_point(id+1) or not graph.has_point(id-256)): continue
			graph.connect_points(id,id+step)

func is_in_boundsv(cell: Vector2i) -> bool:
	return REGION.has_point(cell) and absi(((cell.x+128)&255)-128)<=84

func is_point_solid(cell: Vector2i) -> bool:
	var id=serial(cell)
	return not is_in_boundsv(cell) or not graph.has_point(id) or graph.is_point_disabled(id)

func get_id_path(start: Vector2i,end: Vector2i,partial: bool=false) -> Array[Vector2i]:
	var path: Array[Vector2i]=[]
	if is_point_solid(start) or is_point_solid(end): return path
	for id in graph.get_id_path(serial(start),serial(end),partial):
		path.append(address(id))
	return path

func get_point_path(start: Vector2i,end: Vector2i,partial: bool=false) -> PackedVector3Array:
	if is_point_solid(start) or is_point_solid(end): return PackedVector3Array()
	return graph.get_point_path(serial(start),serial(end),partial)

func closest(pos: Vector3) -> Vector2i:
	var center=Grade.cell(pos)
	if not is_point_solid(center) and absf(Grade.point(center).y-pos.y)<.34: return center
	var chosen=center
	var closest_sq=INF
	for dx in range(-4,5):
		for dz in range(-4,5):
			var cell=center+Vector2i(dx,dz)
			if is_point_solid(cell): continue
			var delta=graph.get_point_position(serial(cell))-pos
			if absf(delta.y)>2.04: continue
			if delta.length_squared()<closest_sq:
				chosen=cell
				closest_sq=delta.length_squared()
	return chosen
