extends RefCounted
## Metres on the moving B10 floor. Only the host integrates intent; neither
## the 42 m train translation nor changes of peer ID are walking distance.
const Pad=preload("res://scripts/pad_motion.gd")
const Departure=preload("res://scripts/campaign/five_day_train_departure.gd")
const Handoff=preload("res://scripts/campaign/train_card_handoff.gd")
const RADIUS=.24
const SILL=1.78
const EXIT_HALF=.68-RADIUS # B10 boarding cut, less shoulder clearance
const POST_CLEARANCE=.30
const WALK=2.65
const STAND=.46
const NONE=-2
const STAND_UP=-1
const REACH=.52
var center:=Vector3.ZERO
var floor_area:=Rect2()
var stop_area:=Rect2()
var stop_origin:=Vector2.ZERO
var benches: Array[Rect2]=[]
var poles: Array[Vector2]=[]
var controls:={}
var display:={}
var last_axis:=Vector2.ZERO
var sending:=0.
var request:=NONE
var repeat_for:=0.
var release_walk:=false

func fit(e) -> void:
	center=e.interior.get_center()
	center.y=e.entry.y
	var extent:=Vector2(e.interior.size.x,e.interior.size.z)*.5-Vector2(.08,.08)
	floor_area=Rect2(-extent,extent*2.)
	# The private stop faces the opposite way. Track the actual cut, not
	# the shell midpoint: the compact station boards slightly off-centre.
	stop_origin=Vector2(e.entry.x-center.x,SILL+center.z-e.entry.z)
	stop_area=floor_area
	for part in e.train_frame.find_children("*","MeshInstance3D",true,false):
		var tag:=str(part.get_meta("source_node",part.name))
		var door:=tag.begins_with("Door")
		if not door and not tag.begins_with("Railing_V") and not tag.begins_with("seats"): continue
		var pose: Transform3D=part.global_transform
		pose.origin-=e.c.ORIGIN+center
		var box: AABB=pose*part.mesh.get_aabb()
		if door:
			# In transit all_aboard() needs its inset. At a stop one can
			# walk right up to the two closed gangway doors.
			if box.size.x<box.size.z:
				var face:=move_toward(box.get_center().x,0.,box.size.x*.5+RADIUS+.05)
				stop_area=stop_area.expand(Vector2(face,0.))
			continue
		if absf(box.get_center().z)>.6:
			benches.append(Rect2(box.position.x,box.position.z,box.size.x,box.size.z).grow(RADIUS))
		else:
			# A single mesh includes several floor posts AND the overhead
			# bar. Its bounding box would close the entire middle aisle.
			var faces: PackedVector3Array=part.mesh.get_faces()
			for i in range(0,faces.size(),3):
				for j in 3:
					var a:=pose*faces[i+j]
					var b:=pose*faces[i+(j+1)%3]
					if (a.y<1.)==(b.y<1.): continue
					var cut:=a.lerp(b,inverse_lerp(a.y,b.y,1.))
					var point:=Vector2(cut.x,cut.z)
					if not poles.any(func(other): return other.distance_squared_to(point)<.0081):
						poles.append(point)

func start(seat: Vector3) -> Vector2:
	return Vector2(seat.x-center.x,signf(seat.z-center.z)*.65)

func reset() -> void:
	controls.clear()
	display.clear()
	last_axis=Vector2.ZERO
	sending=0.
	request=NONE
	repeat_for=0.
	release_walk=false

func standing(feet_at: Vector3,yaw: float) -> Dictionary:
	var at:=bound(Vector2(feet_at.x-center.x,feet_at.z-center.z))
	at=clear_posts(clear_benches(at))
	return {"x":at.x,"z":at.y,"rise":1.,"down":false,"pace":0.,"yaw":yaw}

# An upright walker's last berth is only an anchor for old saves and
# reconnects. Both ends of a sit/stand transition still occupy the seat.
static func owner_of(s: Dictionary,index: int) -> String:
	# JSON saves can carry integral seat indices as floats.
	for token in s.seats:
		if int(s.seats[token])==index: return token
	return ""

static func vacant(s: Dictionary,index: int,except: String) -> bool:
	var owner:=owner_of(s,index)
	if owner.is_empty() or owner==except: return true
	var row: Dictionary=s.get("walkers",{}).get(owner,{})
	return row.get("rise",0.)>=1. and not row.down

func reachable(row: Dictionary,seat: Dictionary) -> bool:
	if row.is_empty() or row.rise<1. or row.down: return false
	var at:=Vector2(row.x,row.z)
	var lip:=start(seat.point)
	# A single step in front of this cushion, never across the aisle or
	# through a divider from the next section of the bench.
	if at.distance_to(lip)>REACH: return false
	if seat.has("section") and absf(at.x+center.x-seat.section)>seat.half: return false
	return true

func action(s: Dictionary,token: String,seats: Array,yaw: float) -> int:
	if not s.get("seats",{}).has(token) or not s.get("waiting",[]).is_empty() or s.ride_seconds>=Departure.DURATION: return NONE
	var row: Dictionary=s.get("walkers",{}).get(token,{})
	if row.is_empty(): return STAND_UP
	if row.down or row.rise<1.: return NONE
	var best:=INF
	var choice:=NONE
	var facing:=Vector2.UP.rotated(-yaw)
	for i in seats.size():
		var point: Vector3=seats[i].point
		if not reachable(row,seats[i]): continue
		var to_seat:=Vector2(point.x-center.x-row.x,point.z-center.z-row.z)
		var score:=to_seat.length_squared()-.36*facing.dot(to_seat.normalized())
		if score<best: best=score; choice=i
	# Don't silently redirect a tap on an occupied cushion to its neighbour.
	return choice if choice>=0 and vacant(s,choice,token) else NONE

func interact(choice: int) -> void:
	request=choice
	repeat_for=.24
	sending=0.
	if choice>=0: release_walk=true

func local_tick(e,dt: float) -> void:
	var c=e.c
	if not is_instance_valid(c): return
	var p=c.game.local_player
	if not is_instance_valid(p) or not e.ride.active(c.public): return
	var s: Dictionary=c.public.five_day.world.evacuation
	if s.ride_seconds>=Departure.DURATION or not p.rail_phase.is_empty(): return
	var enabled: bool=c.game.pointer.gameplay() and not c.game.ui_block and not p.downed and not p.captured and not p.revive_target
	var axis:=Pad.walk() if enabled else Vector2.ZERO
	if axis.length()<.15: axis=Vector2.ZERO
	if release_walk:
		var row: Dictionary=s.get("walkers",{}).get(e.identity(c.public,p.peer_id),{})
		if axis.is_zero_approx() or (repeat_for<=0. and row.get("rise",0.)>=1. and not row.down): release_walk=false
		else: axis=Vector2.ZERO
	# Repeat the exact intent (not a toggle) over the unreliable stride
	# channel. A late sit packet cannot make a seated passenger stand up.
	if not enabled or not s.get("waiting",[]).is_empty():
		axis=Vector2.ZERO
		request=NONE
	if repeat_for<=0. or (request!=NONE and request!=e.ride.action(p,s)): request=NONE
	repeat_for=maxf(0.,repeat_for-dt)
	if c.game.authority:
		accept(e,p.peer_id,axis,p.yaw,request)
		request=NONE
		return
	sending-=dt
	if axis!=last_axis or (sending<=0. and (request!=NONE or not axis.is_zero_approx())):
		c._carriage_stride.rpc_id(1,c.session_clock_epoch,axis,p.yaw,request)
		last_axis=axis
		sending=.05
	# Smooth the 10 Hz campaign snapshots in carriage space. Predict only
	# the local stride; never move another player from this client's keys.
	var local_token: String=e.identity(c.public,p.peer_id)
	for token in s.get("walkers",{}):
		var row: Dictionary=s.walkers[token]
		var target:=Vector2(row.x,row.z)
		var at: Vector2=display.get(token,target)
		if token==local_token and row.rise>=1. and not row.down:
			at=move(at,axis.rotated(-p.yaw)*WALK*minf(dt,.075))
		display[token]=target if at.distance_to(target)>.75 else at.lerp(target,1.-exp(-dt*12.))
	for token in display.keys():
		if not s.get("walkers",{}).has(token): display.erase(token)

func accept(e,id: int,axis: Vector2,yaw: float,choice: int=NONE) -> void:
	var c=e.c
	if not axis.is_finite() or not is_finite(yaw) or not e.ride.active(c.model.data): return
	var p=c.game.players.get(id)
	var token: String=c.member_tokens.get(id,"")
	var s: Dictionary=e.state()
	if not is_instance_valid(p) or p.downed or p.captured or p.revive_target or not s.manifest.has(token) or s.ride_seconds>=Departure.DURATION: return
	if not s.get("waiting",[]).is_empty() or choice<NONE or choice>=e.ride.seats.size(): return
	var previous: Dictionary=controls.get(token,{})
	if choice==NONE and previous.get("peer",-1)==id: choice=previous.request
	controls[token]={"peer":id,"axis":axis.limit_length(1.).rotated(-yaw),"age":0.,"request":choice}

func tick(e,s: Dictionary,dt: float) -> void:
	for id in e.c.game.players:
		var token: String=e.c.member_tokens.get(id,"")
		var index: int=s.seats.get(token,-1)
		if index<0 or index>=e.ride.seats.size(): continue
		var seat: Vector3=e.ride.seats[index].point
		var p=e.c.game.players[id]
		var packet: Dictionary=controls.get(token,{})
		var axis:=Vector2.ZERO
		var choice:=NONE
		if packet.get("peer",-1)==id and not p.downed and not p.captured and not p.revive_target:
			packet.age+=dt
			if packet.age<=.24:
				axis=packet.axis
				choice=packet.request
			packet.request=NONE
		var row: Dictionary=s.get("walkers",{}).get(token,{})
		if row.is_empty():
			if axis.length()<.15 and choice!=STAND_UP: continue
			if not s.has("walkers"): s.walkers={}
			var from:=start(seat)
			row={"x":from.x,"z":from.y,"rise":0.,"down":false,"pace":0.,"yaw":p.yaw}
			s.walkers[token]=row
			if not s.card_return.has("visit") and (token==s.card_return.token or (token==s.card_return.from and s.ride_seconds<Handoff.RELEASE)):
				s.card_return.stowed=true
		elif choice>=0 and reachable(row,e.ride.seats[choice]) and vacant(s,choice,token):
			# Recheck and claim atomically on the host. Only a fully upright
			# passenger can exchange an unused anchor without moving anyone.
			var previous:=owner_of(s,choice)
			if not previous.is_empty(): s.seats[previous]=index
			s.seats[token]=choice
			row.down=true
		row.rise=move_toward(row.rise,0. if row.down else 1.,dt/STAND)
		if row.rise<=0.:
			s.walkers.erase(token)
			continue
		if not row.down: row.yaw=p.yaw
		row.pace=0.
		if row.rise<1.: continue
		var before:=Vector2(row.x,row.z)
		var at:=move(before,axis*WALK*dt)
		row.x=at.x; row.z=at.y
		row.pace=minf(WALK,before.distance_to(at)/maxf(dt,.001))

func bound(at: Vector2) -> Vector2:
	return at.clamp(floor_area.position,floor_area.end)

func move(at: Vector2,delta: Vector2) -> Vector2:
	return stride(at,delta,floor_area,false)

# Convert the lens's (along car, towards platform) back to the moving
# floor's (x,z). Only the open boarding cut leads beyond the side wall.
func at_stop(point: Vector2,opened: bool,delta:=Vector2.ZERO) -> Vector2:
	const MIRROR=Vector2(-1.,1.)
	var at: Vector2=(point-stop_origin)*MIRROR
	at=constrain(at,stop_area,opened)
	at=clear_posts(clear_benches(at))
	if not delta.is_zero_approx(): at=stride(at,delta*MIRROR,stop_area,opened)
	return stop_origin+at*MIRROR

func clear_benches(at: Vector2) -> Vector2:
	# Restored saves and interpolated network snapshots can already be
	# inside a seat. Use the nearer free edge, never the back of the seat.
	for box in benches:
		if not box.has_point(at): continue
		var lip:=box.position.y-.001 if box.position.y>0. else box.end.y+.001
		var end_x:=box.position.x-.001 if at.x<box.get_center().x else box.end.x+.001
		if absf(at.x-end_x)<absf(at.y-lip): at.x=end_x
		else: at.y=lip
	return at

func constrain(at: Vector2,area: Rect2,opened: bool) -> Vector2:
	var limit:=area.end
	if opened and absf(at.x-stop_origin.x)<=EXIT_HALF+.00001:
		limit.y=2.36-stop_origin.y
	return at.clamp(area.position,limit)

func clear_posts(at: Vector2) -> Vector2:
	for post in poles:
		var offset:=at-post
		if offset.length_squared()<POST_CLEARANCE*POST_CLEARANCE:
			at=post+(Vector2.DOWN if offset.is_zero_approx() else offset.normalized())*POST_CLEARANCE
	return at

func stride(at: Vector2,delta: Vector2,area: Rect2,opened: bool) -> Vector2:
	var steps:=maxi(1,ceili(delta.length()/.065))
	for i in steps:
		var next:=at+delta/steps
		if opened and at.y>area.end.y+.00001:
			next.x=clampf(next.x,stop_origin.x-EXIT_HALF,stop_origin.x+EXIT_HALF)
		next=constrain(next,area,opened)
		for box in benches:
			if box.has_point(Vector2(next.x,at.y)): next.x=at.x
			if box.has_point(next): next.y=at.y
		at=clear_posts(next)
	return at

func feet(row: Dictionary,seat: Vector3,token: String) -> Vector3:
	if row.is_empty(): return seat
	var at: Vector2=display.get(token,Vector2(row.x,row.z))
	at=bound(at)
	return seat.lerp(center+Vector3(at.x,-.03,at.y),smoothstep(0.,1.,row.rise))

static func valid(s: Dictionary) -> bool:
	if s.has("card_return") and not s.card_return.get("stowed",false) is bool: return false
	if not s.has("walkers"): return true
	if not s.walkers is Dictionary or s.walkers.size()>8 or not s.get("boarded",false) or not s.get("manifest") is Dictionary: return false
	for token in s.walkers:
		var row=s.walkers[token]
		if not s.get("seats",{}).has(token) or not s.get("manifest",{}).has(token) or not row is Dictionary or not row.get("down") is bool: return false
		for key in ["x","z","rise","pace","yaw"]:
			var value=row.get(key)
			if not (value is int or value is float) or not is_finite(value): return false
		if absf(row.x)>11.7 or absf(row.z)>1.9 or row.rise<0. or row.rise>1. or row.pace<0. or row.pace>WALK+.01: return false
	return true
