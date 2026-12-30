extends RefCounted
## The station and the road have the same compass and metre scale. Only
## their origins differ. Physics exists on the server even without a camera.
const Shift=preload("res://scripts/campaign/forecourt_shift.gd")
const Space=preload("res://scripts/campaign/campaign_space.gd")
const Ground=preload("res://scripts/campaign/rain_ground.gd")
const Motion=preload("res://scripts/player_motion_guard.gd")
const HALF=30.
const NEAR=4.05
const HEIGHT=520.
const RETURN_AREA=Rect2(-123.35,10.,27.75,30.4)
const Plan=preload("res://scripts/campaign/forecourt_plan.gd")
# Surveyed wall footprints plus shoulder room. Neither the shop nor the
# annex is an open patch of paving, even if the floor ray can hit inside.
var walls=[Plan.SHOP.grow(.42),Plan.ANNEX.grow(.42)]
var centre=Vector3.INF
var bay=Vector3.INF
var last_cross=-1

func setup(w):
	centre=w.c.ORIGIN+Vector3.UP*HEIGHT
	bay=w.c.ORIGIN+Space.point(w.c,"B02",Shift.CAB)
	last_cross=-1
	var floor_body=StaticBody3D.new()
	floor_body.name="StillWater"
	floor_body.set_meta("forecourt_water",true)
	floor_body.collision_layer=1
	floor_body.collision_mask=2
	floor_body.position=centre-w.c.ORIGIN
	w.root.add_child(floor_body)
	block(floor_body,Vector3.DOWN*.25,Vector3(HALF*2.,.5,HALF*2.))
	for side in [-1.,1.]:
		block(floor_body,Vector3(side*(HALF+.25),2.,0.),Vector3(.5,5.,HALF*2.+1.))
		block(floor_body,Vector3(0.,2.,side*(HALF+.25)),Vector3(HALF*2.+1.,5.,.5))

func block(body,at: Vector3,size: Vector3):
	var slab=CollisionShape3D.new()
	slab.shape=BoxShape3D.new()
	slab.shape.size=size
	slab.position=at
	body.add_child(slab)

func inside(at: Vector3) -> bool:
	if not centre.is_finite(): return false
	var d=at-centre
	return absf(d.y)<5. and absf(d.x)<=HALF and absf(d.z)<=HALF

# Neither the 520 m staging height nor the stage origin is a map location.
func street(at: Vector3) -> Vector3:
	return bay+Ground.flat(at-centre) if inside(at) else at

func sees_bay(c,p) -> bool:
	if not is_instance_valid(p) or p.hidden or p.downed or p.captured or p.traversing or p.monitor or p.restrained(): return false
	if not p.local and not c.game.practice and not c.ready_peers.has(p.peer_id): return false
	if p.focus_blocked or p.inventory.bag_open or p.local and c.game.ui_block: return false
	# The cab roof, the passenger-side gap and the lane numeral are all
	# legible witnesses. Never raycast through the glass shop wall or rely
	# on proximity to a prompt, client-reported hits, or an observation timer.
	var eye=p.global_position+Vector3.UP*(1.04 if p.crouching else 1.61)
	var forward=Ground.forward(p)
	for offset in [Vector3.UP*1.46,Shift.BAY-Shift.CAB,Shift.GATE-Shift.CAB+Vector3(0,4.44,.21)]:
		var target=bay+offset
		if forward.dot(eye.direction_to(target))>.87 and c.game.clear_line(eye,target): return true
	return false

# An occupied return point slides to the nearest walkable patch, never to
# a shared spawn. Check the real floor, parked vehicles, rail and other
# residents. The strip along the shopfront remains outside the glazing.
func landing(c,p,at: Vector3) -> Vector3:
	var wanted=Shift.CAB+Ground.flat(at-centre)
	wanted.x=clampf(wanted.x,RETURN_AREA.position.x,RETURN_AREA.end.x)
	wanted.z=clampf(wanted.z,RETURN_AREA.position.y,RETURN_AREA.end.y)
	for wall in walls:
		if wall.has_point(Vector2(wanted.x,wanted.z)): wanted.z=wall.end.y+.27
	var probe=c.residential_space.standing_probe(p)
	for radius in [0.,.36,.72,1.09,1.49,1.95,2.5,3.2,4.25,5.7,7.8]:
		var samples=1 if radius==0. else mini(32,ceili(TAU*radius/.52))
		for i in samples:
			var angle=TAU*i/samples+.57*posmod(p.peer_id,11)
			var point=wanted+Vector3(cos(angle),0,sin(angle))*radius
			var xz=Vector2(point.x,point.z)
			if not RETURN_AREA.has_point(xz) or walls[0].has_point(xz) or walls[1].has_point(xz): continue
			var foot=Ground.floor_at(c,bay+point-Shift.CAB)
			if not foot.is_finite() or not c.residential_space.contains(c,foot): continue
			foot.y+=.012
			if occupied(c,p,foot): continue
			if c.residential_space.can_walk_away(c,probe,foot): return foot
	return Vector3.INF

func occupied(c,p,at: Vector3) -> bool:
	# Broadphase may not have caught up to a partner moved this same tick.
	for other in c.game.players.values():
		if is_instance_valid(other) and other!=p and other.global_position.distance_squared_to(at)<.72*.72: return true
	return false

func saved_position(c,p,at: Vector3) -> Vector3:
	if not inside(at): return at
	var safe=landing(c,p,at)
	return safe if safe.is_finite() else bay+Shift.VERGE-Shift.CAB

func release(c,p):
	var id=p.peer_id
	if c.rides.riders.has(id): c.rides.drop(id,true)
	if p.perch.active(): c.shoulders.leave(c,id)
	if not c.furniture.session(id).is_empty(): c.furniture.release(id,false)
	if c.fence_vault.sessions.has(id): c.fence_vault.finish(p,c.fence_vault.sessions[id].start)
	if c.access.riders.has(id): c.access.finish(id,true)
	if c.wardrobe.hidden(p):
		c.wardrobe.occupied_house.erase(id)
		c.wardrobe.cabinets.sessions.erase(id)
		p.hidden=false; p.hide_key=""; p.hide_look=Vector2.ZERO; p.hide_cabinet={}
	p.lift_riding=false
	p.monitor=false; p.stationary_monitor=false; p.inventory.bag_open=false

func place(c,p,revision: int,at: Vector3):
	var stride=p.velocity
	var bob=p.bob
	p.trail_revision=revision
	Motion.place(p,at,p.yaw)
	p.collision_mask=9
	p.velocity=Ground.flat(stride).limit_length(5.6)
	p.bob=bob
	if not p.local: return
	last_cross=Time.get_ticks_msec()
	p.monitor=false; p.stationary_monitor=false; p.inventory.bag_open=false
	if c.panel.visible and not c.paused and not c.failure: c.close_panel()
	if is_instance_valid(p.camera): p.camera.reset_physics_interpolation()

func transfer(c,p,entering: bool) -> bool:
	var at: Vector3
	if entering:
		release(c,p)
		var offset=Ground.flat(p.global_position-bay).limit_length(19.)
		# Distant teammates on the same bearing must not arrive interlocked.
		at=centre+offset+Vector3.UP*.012
		for i in 32:
			if not occupied(c,p,at): break
			var a=i*2.4
			at=centre+offset+Vector3(cos(a)*(.81+.11*i),.012,sin(a)*(.81+.11*i))
	else:
		at=landing(c,p,p.global_position)
		if not at.is_finite(): return false
	place(c,p,p.trail_revision+1,at)
	if not p.local and not c.game.practice:
		c._forecourt_step.rpc_id(p.peer_id,c.session_clock_epoch,p.trail_revision,at)
	return true

func tick(w):
	var c=w.c
	var f=c.model.data.five_day
	var fuel=f.world.fuel
	var now=float(f.event_seconds)
	if not fuel.has("road"):
		var witnesses=[]
		for p in c.game.players.values():
			if sees_bay(c,p): witnesses.append(p.peer_id)
		if not witnesses.is_empty():
			fuel["road"]={"opened":now,"wave":-1.,"called":false,"witnesses":witnesses}
			c.remember_members(false)
			w.commit()
		return
	var road=fuel.road
	if now-road.opened<Shift.CROSS: return
	var returning=road.wave>=0 and now-road.wave>=Shift.BACK
	var changed=false
	var pending=false
	var close=false
	for p in c.game.players.values():
		if not is_instance_valid(p): continue
		if not p.local and not c.game.practice and not c.ready_peers.has(p.peer_id): continue
		var here=inside(p.global_position)
		if here==returning:
			if not here and (p.captured or p.restrained()): continue
			if transfer(c,p,not returning): changed=true
			else: pending=true
		if not returning and not p.downed and inside(p.global_position) and Ground.flat(p.global_position-centre).length_squared()<=NEAR*NEAR:
			close=true
	if changed: c.sync_state()
	if road.wave<0:
		if close and now-road.opened>=Shift.ARRIVED:
			road.wave=now
			c.remember_members(false)
			w.commit()
		return
	if not road.called and now-road.wave>=Shift.CALL_OUT:
		road.called=true
		c.remember_members(false)
		c.model.record_dialogue("加油站店长",Shift.WAKE_LINE,0,"five_fuel_wake","actor","fuel_staff")
		w.commit()
	if not returning or pending or now-road.wave<Shift.AWAKE: return
	var response=w.Rules.settle_road(c.model)
	if not response.is_empty():
		c.remember_members(false)
		w.publish_finished_task("D2-03","empty",{"id":0,"station":"fuel_bay"},response)
