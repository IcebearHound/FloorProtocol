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
const STAND=.38
const RETURN=.94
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
var boarding:=true
var held:=Vector2.ZERO
var sit_request:=0.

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

func near_seat(row: Dictionary,seat: Vector3) -> bool:
	return not row.is_empty() and row.rise>=1. and not row.down and Vector2(row.x,row.z).distance_to(start(seat))<=RETURN

func local_tick(e,dt: float) -> void:
	var c=e.c
	if not is_instance_valid(c): return
	var p=c.game.local_player
	if not is_instance_valid(p) or not e.ride.active(c.public): return
	var s: Dictionary=c.public.five_day.world.evacuation
	if s.ride_seconds>=Departure.DURATION or not p.rail_phase.is_empty(): return
	var enabled: bool=c.game.pointer.gameplay() and not c.game.ui_block and not p.downed and not p.captured and not p.revive_target
	var axis:=Pad.walk() if enabled else Vector2.ZERO
	if boarding:
		# Don't interpret the last step across the threshold as standing up.
		held=axis if s.ride_seconds<.25 else Vector2.ZERO
		boarding=false
	if not held.is_zero_approx():
		if s.ride_seconds>=.4 or axis.length()<.15 or axis.dot(held)<.5*held.length_squared(): held=Vector2.ZERO
		else: axis=Vector2.ZERO
	if axis.length()<.15: axis=Vector2.ZERO
	# A return key tap must survive a lost movement packet. Stop repeating
	# once the host starts the descent, or if we walk away from the seat.
	if not enabled or not s.get("waiting",[]).is_empty():
		axis=Vector2.ZERO
		sit_request=0.
	if sit_request>0. and not e.ride.can_sit(p,s): sit_request=0.
	var return_now:=sit_request>0.
	sit_request=maxf(0.,sit_request-dt)
	if c.game.authority:
		accept(e,p.peer_id,axis,p.yaw,return_now)
		sit_request=0.
		return
	sending-=dt
	if axis!=last_axis or (sending<=0. and (return_now or not axis.is_zero_approx())):
		c._carriage_stride.rpc_id(1,c.session_clock_epoch,axis,p.yaw,return_now)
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

func accept(e,id: int,axis: Vector2,yaw: float,back: bool) -> void:
	var c=e.c
	if not axis.is_finite() or not is_finite(yaw) or not e.ride.active(c.model.data): return
	var p=c.game.players.get(id)
	var token: String=c.member_tokens.get(id,"")
	var s: Dictionary=e.state()
	if not is_instance_valid(p) or p.downed or p.captured or p.revive_target or not s.manifest.has(token) or s.ride_seconds>=Departure.DURATION: return
	var previous: Dictionary=controls.get(token,{})
	controls[token]={"peer":id,"axis":axis.limit_length(1.).rotated(-yaw),"age":0.,"back":back or previous.get("back",false)}

func tick(e,s: Dictionary,dt: float) -> void:
	for id in e.c.game.players:
		var token: String=e.c.member_tokens.get(id,"")
		var index: int=s.seats.get(token,-1)
		if index<0 or index>=e.ride.seats.size(): continue
		var seat: Vector3=e.ride.seats[index].point
		var p=e.c.game.players[id]
		var packet: Dictionary=controls.get(token,{})
		var axis:=Vector2.ZERO
		var back:=false
		if packet.get("peer",-1)==id and not p.downed and not p.captured and not p.revive_target:
			packet.age+=dt
			if packet.age<=.24:
				axis=packet.axis
				back=packet.back
			packet.back=false
		var row: Dictionary=s.get("walkers",{}).get(token,{})
		if row.is_empty():
			if axis.length()<.15: continue
			if not s.has("walkers"): s.walkers={}
			var from:=start(seat)
			row={"x":from.x,"z":from.y,"rise":0.,"down":false,"pace":0.,"yaw":p.yaw}
			s.walkers[token]=row
			if token==s.card_return.token or (token==s.card_return.from and s.ride_seconds<Handoff.RELEASE):
				s.card_return.stowed=true
		if back and near_seat(row,seat): row.down=true
		row.rise=move_toward(row.rise,0. if row.down else 1.,dt/STAND)
		if row.rise<=0.:
			s.walkers.erase(token)
			continue
		row.yaw=p.yaw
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
	# Restored saves and interpolated network snapshots can already be
	# inside a seat. Use the nearer free edge, never the back of the seat.
	for box in benches:
		if not box.has_point(at): continue
		var lip:=box.position.y-.001 if box.position.y>0. else box.end.y+.001
		var end_x:=box.position.x-.001 if at.x<box.get_center().x else box.end.x+.001
		if absf(at.x-end_x)<absf(at.y-lip): at.x=end_x
		else: at.y=lip
	at=clear_posts(at)
	if not delta.is_zero_approx(): at=stride(at,delta*MIRROR,stop_area,opened)
	return stop_origin+at*MIRROR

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
