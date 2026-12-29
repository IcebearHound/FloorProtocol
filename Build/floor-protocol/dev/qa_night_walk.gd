extends RefCounted
## Follow only traversable waypoints, with normalized sticks. Used both
## in the fixed-step probe and by the desktop preview at the actual door.
const Trial=preload("res://scripts/campaign/night_trial.gd")
var stops=[]
var index=0
var halt_until=0.

func route(r: Dictionary):
	stops.clear()
	index=0; halt_until=0.
	match r.kind:
		"hooks":
			for i in Trial.ARCH.size(): stops.append(Vector2(Trial.gap(r,i),Trial.ARCH[i]+.26))
		"kiln":
			for i in Trial.COVERS.size():
				var x=Trial.shade(r,i)
				var d=Trial.COVERS[i]
				stops.append(Vector2(x,d-1.75))
				stops.append(Vector2(x,d))
				stops.append(Vector2(x,d+1.54))
		"claim":
			stops=[Vector2(2.37,2.82),Vector2(2.62,6.03),Vector2(-2.52,6.03),
				Vector2(-2.62,9.86),Vector2(2.68,9.94),Vector2(2.71,16.66)]
		"flood":
			stops.assign(Trial.VALVES)
	if r.kind=="kiln": stops.append(Vector2(0.,22.36))
	stops.append(Vector2(0.,Trial.LENGTH[r.kind]+.26))

static func towards(row: Dictionary,to: Vector2) -> Vector2:
	var stick=Trial.point(row).direction_to(to).rotated(-row.yaw)
	return Vector2(stick.x,-stick.y)

func axis(row: Dictionary,r: Dictionary) -> Vector2:
	if r.kind=="print":
		if Trial.open(r): return towards(row,Vector2(0,Trial.LENGTH["print"]+.26))
		var target=Trial.pool(r)
		return Vector2.ZERO if Trial.point(row).distance_to(target)<.174 else towards(row,target)
	if r.kind=="switch":
		if row.d>21.7 or Trial.train_front(r)+6.43<row.d: return towards(row,Vector2(0,Trial.LENGTH["switch"]+.26))
		return towards(row,Vector2(-Trial.rail_side(r)*1.51,row.d+1.8))
	if stops.is_empty(): route(r)
	if halt_until>r.t: return Vector2.ZERO
	if r.kind=="veil" and Trial.lantern(r)>2.55: return Vector2.ZERO
	if index>=stops.size(): return Vector2.ZERO
	var at=Trial.point(row)
	if at.distance_to(stops[index])<.105:
		var n=index
		index+=1
		if r.kind=="kiln" and n%3==1 and n<12:
			halt_until=r.t+4.15-Trial.furnace(r)+.1
			return Vector2.ZERO
	if index>=stops.size(): return Vector2.ZERO
	return towards(row,stops[index])

static func keys(stick: Vector2):
	for a in ["left","right","forward","back","sprint"]: Input.action_release(a)
	if stick.is_zero_approx(): return
	Input.action_press("sprint")
	if absf(stick.x)>.001: Input.action_press("left" if stick.x<0. else "right",absf(stick.x))
	if absf(stick.y)>.001: Input.action_press("forward" if stick.y<0. else "back",absf(stick.y))

func complete(j: Dictionary,dt: float) -> String:
	var row=j.people.A
	var r=j.rooms[row.room]
	if r.kind=="ward": row.yaw=PI
	route(r)
	while row.age<32.:
		r.t+=dt
		Trial.chase([row],r,dt)
		row.guard=maxf(row.guard-dt,0.)
		row.age+=dt
		var start=row.step
		var blocked=Trial.move(row,r,axis(row,r),true,dt)
		Trial.collect(row,r)
		if Trial.valve(row,r):
			r.marks+=1
		if Trial.threat(row,r,row.step>start,blocked,dt) and row.guard<=0.: return "hit at %.2f s (%s / %s)"%[row.age,Trial.point(row),Trial.point(r)]
		if row.d>=Trial.LENGTH[r.kind] and Trial.open(r): return ""
	return "stuck at %s marker %d"%[Trial.point(row),index]
