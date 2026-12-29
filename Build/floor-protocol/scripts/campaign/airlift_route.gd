extends RefCounted
## The parcel desk and the mat are in the same neighbourhood coordinate space.
## Time is the host's simulation clock; reconnects resume the same approach.
const Rig=preload("res://scripts/campaign/airlift_rig.gd")
const OVERHEAD=7.8
const TOUCHDOWN=12.0
const DEPARTED=20.0
var fleet={}
var flight_time=0.

static func dispatch(row: Dictionary,now: float):
	row.status="airborne"; row["flight_at"]=now

static func progress(row: Dictionary,now: float) -> float:
	return maxf(0.,now-float(row.flight_at))

static func advance(orders: Array,now: float) -> bool:
	var delivered=false
	for row in orders:
		if row.status=="airborne" and progress(row,now)>=TOUCHDOWN:
			row.status="express"
			delivered=true
	return delivered

static func mix_leg(start: Vector3,end: Vector3,t: float) -> Vector3:
	return start.lerp(end,smoothstep(0.,1.,t))

static func route(start: Vector3,mat: Vector3,t: float) -> Vector3:
	var dock=mat+Vector3.UP*.26
	# Approach in front of the porch eaves, then slide under the canopy.
	var approach=dock+Vector3(0,.6,2.4)
	var high=approach+Vector3.UP*13.
	var cruise=Vector3(start.x,high.y,start.z)
	if t<1.4: return mix_leg(start,cruise,t/1.4)
	if t<OVERHEAD:
		var u=(t-1.4)/(OVERHEAD-1.4)
		return mix_leg(cruise,high,u)+Vector3.UP*2.2*sin(PI*u)
	if t<10.5: return mix_leg(high,approach,(t-OVERHEAD)/2.7)
	if t<TOUCHDOWN: return mix_leg(approach,dock,(t-10.5)/1.5)
	if t<12.7: return dock
	if t<13.9: return mix_leg(dock,approach,(t-12.7)/1.2)
	if t<15.8: return mix_leg(approach,high,(t-13.9)/1.9)
	return mix_leg(high,cruise,(t-15.8)/(DEPARTED-15.8))

func clear():
	for craft in fleet.values():
		if is_instance_valid(craft): craft.queue_free()
	fleet.clear()

func draw(delivery,dt: float):
	var c=delivery.c
	var state=c.public
	if not delivery.operating(state) or not is_instance_valid(delivery.rush_box):
		if not fleet.is_empty(): clear()
		return
	# The route is deterministic. Between host clocks advance its visual
	# time, not a fresh chase towards the last reported position. Only
	# the host's order status can release the parcel at touchdown.
	var now=float(state.total_time)
	if c.game.authority or fleet.is_empty() or absf(now-flight_time)>.4:
		flight_time=now
	else:
		flight_time=minf(now+.2,flight_time+dt)
	var live={}
	for row in state.five_day.get("delivery",{}).get("orders",[]):
		if not row.has("flight_at") or row.status=="refunded": continue
		if progress(row,now)>=DEPARTED: continue
		var t=progress(row,flight_time)
		var key=int(row.id)
		live[key]=true
		var start=delivery.station_parcel.position+Vector3.UP*2.
		var mat=delivery.rush_box.position
		if not fleet.has(key):
			var drone=Rig.new()
			drone.name="ExpressDrone"+str(key)
			drone.mount(delivery.w.root,true)
			fleet[key]=drone
		var craft=fleet[key]
		var pos=route(start,mat,t)
		var motion=(route(start,mat,t+.025)-pos)*40.
		var dir=mat-start
		var heading=atan2(-dir.x,-dir.z)
		var angle=lerp_angle(heading,0.,smoothstep(7.7,9.8,t))+PI*smoothstep(13.9,15.7,t)
		if t>15.7: angle=lerp_angle(PI,heading+PI,smoothstep(15.7,16.5,t))
		craft.rotation=Vector3(-.18*clampf(Vector2(motion.x,motion.z).length()/10.,0.,1.),angle,0.)
		craft.position=pos
		craft.animate(dt,motion.length(),row.status=="airborne",t>=OVERHEAD and t<14.)
		craft.motor.volume_db=-8.-36.*smoothstep(18.8,DEPARTED,t)
	for key in fleet.keys():
		if not live.has(key):
			fleet[key].queue_free()
			fleet.erase(key)
