extends RefCounted
## Follow only traversable waypoints, with normalized sticks. Used both
## in the fixed-step probe and by the desktop preview at the actual door.
const Trial=preload("res://scripts/campaign/night_trial.gd")
const Capsize=Trial.Capsize
const Signals=Trial.Signals
var stops=[]
var index=0

func route(r: Dictionary):
	stops.clear()
	index=0
	match r.kind:
		"kiln":
			for i in Trial.COVERS.size():
				var x=Trial.shade(r,i)
				var d=Trial.COVERS[i]
				stops.append(Vector2(x,d-1.75))
				stops.append(Vector2(x,d))
				stops.append(Vector2(x,d+1.54))
		"claim":
			stops=[Vector2(2.37,2.82),Vector2(2.62,6.03),Vector2(-2.52,6.03),
				Vector2(-2.62,9.86),Vector2(2.68,9.94),Signals.PRESS,
				Vector2(2.62,16.914),Vector2(0.,17.411)]
	if r.kind=="kiln": stops.append(Vector2(0.,22.36))
	stops.append(Vector2(0.,Trial.LENGTH[r.kind]+.26))

static func towards(row: Dictionary,to: Vector2) -> Vector2:
	var stick=Trial.point(row).direction_to(to).rotated(-row.yaw)
	return Vector2(stick.x,-stick.y)

static func car_look(row: Dictionary,r: Dictionary) -> Vector2:
	if r.kind=="veil" and Trial.lantern(r)>2.55: return Vector2(0.,-.87)
	match r.get("act",""):
		"behind": return Vector2(PI,0.)
		"perch":
			var v=Capsize.perch_point(Trial.gap(r,2))-Vector3(row.x,1.579,-row.d)
			return Vector2(atan2(-v.x,-v.z),atan2(v.y,Vector2(v.x,v.z).length()))
		"shriek": return Vector2(0.,-.91)
		"lure":
			if r.marks==1 and Capsize.bait(row,r): return Vector2(PI,.31)
	return Vector2.ZERO

static func car_axis(row: Dictionary,r: Dictionary) -> Vector2:
	var target=Vector2(0.,Trial.LENGTH[r.kind]+.2)
	match r.get("act",""):
		"swing":
			target=Vector2(Trial.gap(r,0),1.33 if Capsize.sealed(r) else 4.26)
		"behind","shriek": return Vector2.ZERO
		"roll": target=Vector2(Trial.gap(r,1),8.26)
		"perch": target=Vector2(Trial.gap(r,2),9.74)
		"fall": target=Vector2(Trial.gap(r,2),12.26)
		"flight":
			if row.d<=Capsize.LAST_RACK: target=Vector2(Capsize.escape_lane(r,Trial.gap(r,2)),Capsize.LAST_RACK+.34)
		"lure","reverse": target=Trial.VALVES[int(r.marks)]*Vector2(.74,1.)
		"ram": target=Vector2(0.,row.d)
		"bite": target=Vector2(-1.31 if r.x>=0. else 1.31,row.d)
	if Trial.point(row).distance_to(target)<.14: return Vector2.ZERO
	return towards(row,target)

# The campaign drivers move the real camera, never the live row.
func drive(c,journey,row: Dictionary,r: Dictionary) -> Vector2:
	if r.kind not in Trial.Line.CARS: return axis(row,r)
	var look=car_look(row,r)
	var delta=journey.gaze-look
	delta.x=wrapf(delta.x,-PI,PI)
	if c.game.invert_y: delta.y=-delta.y
	c.game.local_player.screen_look(delta/c.game.sensitivity)
	var steering=row.duplicate()
	steering.yaw=look.x
	return axis(steering,r)

func axis(row: Dictionary,r: Dictionary) -> Vector2:
	if r.kind in ["hooks","flood"]: return car_axis(row,r)
	if r.kind=="ward" and r.marks<2:
		var x=-Signals.round_side(r)*1.069 if r.round_time>=Signals.LOOK else 0.
		return towards(row,Vector2(x,Signals.round_gate(r)+.08))
	if r.kind=="print":
		if Trial.open(r): return towards(row,Vector2(0,Trial.LENGTH["print"]+.26))
		var target=Signals.second_pool(r) if Signals.exposure(r)>=0. else Trial.pool(r)
		return Vector2.ZERO if Trial.point(row).distance_to(target)<.174 else towards(row,target)
	if r.kind=="switch":
		if Trial.board_clear(r): return towards(row,Vector2(0,Trial.LENGTH["switch"]+.26))
		return towards(row,Vector2(-Trial.rail_side(r)*1.51,row.d+1.8))
	if stops.is_empty(): route(r)
	if r.kind=="veil" and Trial.lantern(r)>2.55: return Vector2.ZERO
	if index>=stops.size(): return Vector2.ZERO
	var at=Trial.point(row)
	if at.distance_to(stops[index])<.105:
		if r.kind=="kiln" and index<12 and index%3==1 and r.chimes<=floori(index/3.):
			return Vector2.ZERO
		if r.kind=="claim" and stops[index]==Signals.PRESS and r.marks==1 and not Signals.pressing(r):
			return Vector2.ZERO
		index+=1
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
		if r.kind in Trial.Line.CARS:
			var look=car_look(row,r)
			row.yaw=look.x; row.pitch=look.y
		var start=row.step
		var blocked=Trial.move(row,r,axis(row,r),true,dt)
		Trial.collect(row,r)
		if Trial.threat(row,r,row.step>start,blocked,dt) and row.guard<=0.: return "hit at %.2f s (%s / %s)"%[row.age,Trial.point(row),Trial.point(r)]
		if row.d>=Trial.LENGTH[r.kind] and Trial.open(r): return ""
	return "stuck at %s marker %d"%[Trial.point(row),index]
