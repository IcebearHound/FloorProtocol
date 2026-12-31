extends RefCounted
## Per-host sight memory. The ordinary house-door hunt owns anyone who
## heard a handle; these are the neighbours who actually SEE someone outside.
const Pursuit=preload("res://scripts/campaign/five_day_pursuit.gd")
const EVENTS=["D5-01","D5-02","D5-03","D5-04"]
const SAMPLE=.125
const LOST=2.4
const LIMIT=5
var next_scan=-1.
var tracks={}

func clear():
	next_scan=-1.; tracks.clear()

# HouseA's coarse indoor box also covers the porch. Use the shut leaf's
# plane, not the swinging handle, to tell a resident on the steps apart.
static func outside(c,p) -> bool:
	if not Pursuit.exposed(p): return false
	if not c.residential_space.inside_home(c,p.global_position): return true
	var door=c.door_pivot("home_door")
	if not is_instance_valid(door): return false
	var gap=p.global_position-door.global_position
	return absf(gap.x)<1.8 and absf(gap.y)<1.4 and gap.z>.05

static func sees(c,body,p,ringing: bool,tracked: bool) -> bool:
	var gap=p.global_position-body.global_position
	if absf(gap.y)>1.45: return false
	var running=Vector2(p.velocity.x,p.velocity.z).length()>3.3
	var reach=16. if running else 7. if p.crouching else 13.
	# A diversion buys a path along the wall. It cannot hide someone
	# brushing shoulders with a listener or running through the crowd.
	if ringing: reach=4.4 if running else 2.35 if p.crouching else 3.2
	elif tracked: reach+=3.
	if gap.length_squared()>reach*reach: return false
	return Pursuit.sees(c,body,p,tracked or running or gap.length_squared()<36.)

func release(w,key: String):
	tracks.erase(key)
	var row=w.c.model.data.five_day.world.actors.get(key,{})
	if row.is_empty() or row.has("door_hunt"): return
	row.chasing=false; row.target=0; row.erase("tell"); row.erase("listening")
	var body=w.actors.get(key)
	if is_instance_valid(body):
		body.pursuit.reset()
		body.can_jump=false
		Pursuit.stop(body)

func scan(w):
	var c=w.c; var f=c.model.data.five_day
	if f.event not in EVENTS:
		for key in tracks.keys(): release(w,key)
		return
	var now=float(c.model.data.total_time)
	if now<next_scan and next_scan-now<=SAMPLE: return
	next_scan=now+SAMPLE
	var ringing=f.world.get("well_aid",{}).get("alarm_on",false)
	var people={}
	for id in c.game.players:
		# Descending beneath the bathroom floor leaves the house AABB,
		# not the shelter. Never re-acquire a scripted rider as a pedestrian.
		if f.event=="D5-04" and w.refuge.breach.fixed(id): continue
		var p=c.game.players[id]
		if outside(c,p): people[id]=p
	var counts={}
	for key in tracks.keys():
		var track=tracks[key]
		var p=people.get(track.id)
		var body=w.actors.get(key)
		var row=f.world.actors.get(key,{})
		if p==null or p.get_instance_id()!=track.instance or not is_instance_valid(body) or row.get("phase","left")=="left" or row.has("door_hunt") or (w.refuge.active() and key in w.refuge.ACTORS):
			release(w,key); continue
		if sees(c,body,p,ringing,true):
			track.at=p.global_position; track.seen=now
		elif now-track.seen>(.4 if ringing else LOST):
			release(w,key); continue
		counts[track.id]=counts.get(track.id,0)+1
	if people.is_empty() or tracks.size()>=LIMIT: return
	# Budget a pair of closest sighted bodies per exposed resident. Do the
	# cheap distance pass first: nobody scans the whole street every frame.
	for id in people:
		if tracks.size()>=LIMIT: break
		var p=people[id]
		var remaining=2-int(counts.get(id,0))-int(not w.Hunt.for_player(c.model.data,id).is_empty())
		if remaining<=0: continue
		var distances={}
		for key in f.world.actors:
			if not w.siege.owns(key) and key!=w.underground.aid.ACTOR: continue
			if tracks.has(key) or (w.refuge.active() and (key in w.refuge.ACTORS or w.refuge.breach.owns(key))): continue
			var row=f.world.actors[key]
			var body=w.actors.get(key)
			if not is_instance_valid(body) or row.phase=="left" or row.has("door_hunt") or row.has("hunt_post"): continue
			var distance=body.global_position.distance_squared_to(p.global_position)
			if distance<=256.: distances[key]=distance
		var nearest=distances.keys()
		nearest.sort_custom(func(a,b): return distances[a]<distances[b])
		for key in nearest:
			var body=w.actors[key]
			if not sees(c,body,p,ringing,false): continue
			var row=f.world.actors[key]
			var wait=.24 if distances[key]<9. else .5
			tracks[key]={"id":id,"instance":p.get_instance_id(),"at":p.global_position,"seen":now}
			row.chasing=true; row.target=id; row.until=now+wait
			remaining-=1
			if remaining<=0 or tracks.size()>=LIMIT: break

func pursue(w,key: String,body,row: Dictionary,delta: float) -> bool:
	# A loaded snapshot may contain a public running pose. Do not resume
	# an old target or a committed swing against a reused peer number.
	if not tracks.has(key):
		if row.chasing: release(w,key)
		return false
	var track=tracks[key]; var c=w.c
	var p=c.game.players.get(track.id)
	if not Pursuit.exposed(p) or p.get_instance_id()!=track.instance:
		release(w,key); return false
	var now=float(c.model.data.total_time)
	var gap=track.at-body.global_position
	body.can_jump=false
	if gap.length_squared()>.02 and body.pursuit.swing.is_empty():
		body.rotation.y=rotate_toward(body.rotation.y,atan2(gap.x,gap.z),delta*7.2)
	if now<row.until:
		Pursuit.stop(body); return true
	if gap.length_squared()<4. and outside(c,p) and body.pursuit.present_target(c,body,p,1.45):
		Pursuit.stop(body); return true
	if body.near(track.at,.35):
		Pursuit.stop(body); return true
	body.travel_speed=3.95 if now-track.seen<.4 else 2.35
	w.chase_travel(body,track.at,delta)
	return true
