extends RefCounted
## Host-owned lift; authored floor metadata controls the actual building stops.
const HEIGHTS=[-9.6,-6.4,-3.2,0.0,3.2]
const LABELS=["B1 地下车库","1F 入户大堂","2F 住户层","3F 我的住所","4F 住户层"]
const CENTER=Vector3(11,0,4.65)
const Car=preload("res://scripts/campaign/huaiyin_car.gd")
const Face=preload("res://scripts/campaign/lift_face.gd")
const Line=preload("res://scripts/campaign/lift_intercom.gd")
const SPEED=1.8
var carrier
var silver
var landing_door
const WALK_SPEED=1.65
const WALK_LIMIT=Vector2(.83,.68)
var c
var predicted_y=0.0
var sample_y=INF
var last_phase=""
var landing_view=[]
var landing_opening=-1.
func heights() -> Array:
	var rig=c.map.get_node_or_null("ResidentialElevator") if is_instance_valid(c.map) else null
	return rig.get_meta("floor_heights",HEIGHTS) if rig else HEIGHTS
func labels() -> Array:
	var rig=c.map.get_node_or_null("ResidentialElevator") if is_instance_valid(c.map) else null
	return rig.get_meta("floor_labels",LABELS) if rig else LABELS
func center() -> Vector3:
	var rig=c.map.get_node_or_null("ResidentialElevator") if is_instance_valid(c.map) else null
	return rig.to_global(rig.get_meta("cabin_center",CENTER))-c.ORIGIN if rig else CENTER
func cabin_basis() -> Basis:
	var rig=c.map.get_node_or_null("ResidentialElevator") if is_instance_valid(c.map) else null
	return rig.global_basis.orthonormalized() if rig else Basis.IDENTITY
func local_offset(pos: Vector3) -> Vector3:
	return cabin_basis().inverse()*(pos-c.ORIGIN-center())
func default_floor() -> int:
	var rig=c.map.get_node_or_null("ResidentialElevator") if is_instance_valid(c.map) else null
	return int(rig.get_meta("default_floor",3)) if rig else 3
func prepare():
	var old=c.model.data.get("elevator",{})
	var revision=str(c.map.get_meta("layout_revision","")) if is_instance_valid(c.map) else str(old.get("layout_revision",""))
	if is_instance_valid(c.map) and c.map.has_meta("apartment_revision"): revision+="-apartment-"+str(c.map.get_meta("apartment_revision"))
	if is_instance_valid(c.map) and old.get("layout_revision","")!=revision: old={}
	var floor_index=clampi(int(old.get("floor",default_floor())),0,heights().size()-1)
	c.model.data.elevator={"floor":floor_index,"target":floor_index,"y":heights()[floor_index],"door":1.0,"phase":"idle","queue":[],"dwell":0.0,"layout_revision":revision}
static func recover_inactive_legacy_stop(data: Dictionary):
	# The old pre-map preparation wrote the legacy B1 y into an idle
	# apartment lift at floor 0 while resuming a non-residential chapter.
	if data.get("stage","") not in ["intake","safe_night","morning","facility","complete"]: return
	var lift=data.get("elevator")
	if not lift is Dictionary or lift.get("layout_revision","")!="huaiyin-v6-apartment-4": return
	if lift.get("floor")!=0 or lift.get("target")!=0 or lift.get("door")!=1.0 or lift.get("dwell")!=0.0: return
	if lift.get("phase","")!="idle" or lift.get("queue")!=[] or lift.get("y")!=HEIGHTS[0]: return
	# Same authored lobby landing as build_v6_apartment.gd (floor zero).
	lift.y=float(preload("res://scripts/campaign/huaiyin_apartment.gd").ORIGIN.y)+.02

func reset():
	for p in c.game.players.values(): p.lift_riding=false
	sample_y=INF; last_phase=""
	landing_view.clear()
func present() -> bool: return c.active and c.map_kind=="home" and is_instance_valid(c.map) and c.map.has_node("ResidentialElevator")
func inside(p,margin: float=0) -> bool:
	if not present(): return false
	var at=local_offset(p.position)
	return absf(at.x)<1.14+margin and at.z> -1.0-margin and at.z<1.06+margin and absf(at.y-float(c.public.get("elevator",{}).get("y",0)))<.35
func save_position(p) -> Vector3:
	var state=c.model.data.get("elevator",{})
	if not p.lift_riding and not inside(p): return p.position
	var rig=c.map.get_node_or_null("ResidentialElevator")
	var at=center(); at.y=heights()[clampi(int(state.get("floor",default_floor())),0,heights().size()-1)]
	return c.ORIGIN+at+(rig.global_basis*Vector3(0,0,2.5) if rig else Vector3(0,0,2.5))
func callable_floor(floor_index: int) -> bool:
	var s=c.public.get("elevator",{})
	if s.is_empty() or c.public.stage!="home": return false
	if s.phase in ["idle","opening"] and floor_index==int(s.floor): return false
	return (Face.lights(s)&(1<<floor_index))==0

func request(id: int,value: String,station: String):
	if not present() or not c.game.players.has(id): return
	if station=="duty_partition" and value=="knock":
		if is_instance_valid(landing_door): landing_door.accept(c,id)
		return
	var call=value=="bell"
	if call:
		if station!="lift_control" or heights().size()!=7: return
	elif not value.is_valid_int(): return
	var destination=0 if call else int(value)
	if destination<0 or destination>=heights().size(): return
	var p=c.game.players[id]; var target=c.targets.get(station)
	if p.hidden or not is_instance_valid(target): return
	var state=c.model.data.elevator
	if station=="lift_control":
		if not inside(p,.05) and not p.lift_riding: c.send_message(id,"请进入轿厢后选择楼层。"); return
	elif station!="lift_call_"+str(destination) or not c.Reach.accessible(p,target,2.0): return
	if c.public.stage not in ["home"]: c.send_message(id,"电梯已切入应急停运，请使用楼梯。"); return
	if call:
		Line.connect_line(c,id,state)
		return
	if destination==int(state.floor) and state.phase in ["idle","opening"]: return
	if destination!=int(state.target) and destination not in state.queue: state.queue.append(destination)
	c.model.data.revision=int(c.model.data.get("revision",0))+1
	c.public=c.model.public_view(); c.sync_state()
func transfer(p,riding: bool):
	# A cabin stride and a landing stride have different frames of reference.
	# Neither may inherit a buffered jump, fall or travel time from the other.
	p.lift_riding=riding
	p.campaign_pose_history.clear(); p.remote_walk.reset()
	p.trail_accepted_at=Time.get_ticks_msec()/1000. if riding else -1.
	p.trail_rejected_at=-1.
	p.motion_guard.air_since=-1.; p.motion_guard.travel_credit=0.
	p.velocity=Vector3.ZERO; p.jump_buffer=0.; p.grounded=true; p.step_supported=false
	if not riding: p.last_safe=p.position

func capture(margin: float=.18):
	for p in c.game.players.values():
		if p.lift_riding or p.hidden or p.traversing or not inside(p,margin): continue
		transfer(p,true)
		var at=local_offset(p.position)
		p.lift_offset=Vector3(clampf(at.x,-WALK_LIMIT.x,WALK_LIMIT.x),0,clampf(at.z,-WALK_LIMIT.y,WALK_LIMIT.y))
func move_passenger(p,input: Vector2,delta: float):
	if not p.lift_riding or c.paused or c.failure: return
	var step=cabin_basis().inverse()*Vector3(input.x,0,input.y).rotated(Vector3.UP,p.yaw)*WALK_SPEED*delta
	var before=p.lift_offset
	p.lift_offset.x=clampf(before.x+step.x,-WALK_LIMIT.x,WALK_LIMIT.x)
	p.lift_offset.z=clampf(before.z+step.z,-WALK_LIMIT.y,WALK_LIMIT.y)
	p.velocity=cabin_basis()*(p.lift_offset-before)/maxf(delta,.001)
	p.position+=cabin_basis()*(p.lift_offset-before); p.target_pos=p.position
func accept_motion(p,pos: Vector3,delta: float) -> bool:
	var offset=local_offset(pos)
	offset.y=0
	if not offset.is_finite() or absf(offset.x)>WALK_LIMIT.x+.02 or absf(offset.z)>WALK_LIMIT.y+.02: return false
	var travel=offset-p.lift_offset; travel.y=0
	if travel.length()>WALK_SPEED*delta+.12: return false
	p.lift_offset=offset; p.velocity=cabin_basis()*travel/maxf(delta,.001)
	return true
func advance(delta: float):
	var s=c.model.data.elevator
	if s.has("intercom"):
		s.intercom-=delta
		if s.intercom<=0.: s.erase("intercom")
	if s.phase=="idle": s.dwell=maxf(0,float(s.get("dwell",0))-delta)
	if s.phase=="idle" and float(s.get("dwell",0))<=0 and not s.queue.is_empty():
		s.target=int(s.queue.pop_front()); s.phase="closing"
	if s.phase=="closing":
		# A jump can clear the deck test when the call arrives. Pick up the
		# landing inside the cabin before it moves, never across a shut gate.
		capture(.18 if s.door>=1. else 0.)
		s.door=maxf(0,float(s.door)-delta*1.1)
		if s.door<=0: s.phase="moving"
	elif s.phase=="moving":
		s.y=move_toward(float(s.y),heights()[int(s.target)],SPEED*delta)
		if is_equal_approx(float(s.y),heights()[int(s.target)]): s.floor=int(s.target); s.phase="opening"
	elif s.phase=="opening":
		s.door=minf(1,float(s.door)+delta*1.1)
		if s.door>=1:
			s.phase="idle"; s.dwell=2.5
			for p in c.game.players.values():
				if p.lift_riding: transfer(p,false)
	c.public.elevator=s.duplicate(true)
# Install the visible fixtures without advancing the authoritative lift,
# running the intercom or moving any passengers during a load.
func prepare_fittings():
	if not present(): return
	var rig=c.map.get_node("ResidentialElevator")
	bind_fittings(rig,rig.get_node("Car"),heights())

func bind_fittings(rig: Node3D,car: Node3D,levels: Array) -> bool:
	if levels.size()!=7 or not car.has_node("ElevatorNewCabin"): return false
	if not is_instance_valid(carrier) or carrier.get_parent()!=car:
		carrier=car.get_node_or_null("HuaiyinOne")
		if not carrier:
			carrier=Car.new()
			carrier.install(car,labels())
	if not is_instance_valid(silver) or silver.get_parent()!=carrier:
		silver=carrier.get_node_or_null("BlindSpot")
		if not silver:
			silver=preload("res://scripts/campaign/lift_silver.gd").new()
			silver.mount(carrier)
	if not is_instance_valid(landing_door):
		var landing=rig.get_node("Landing6")
		landing_door=landing.get_node_or_null("NightShift")
		if not landing_door:
			landing_door=preload("res://scripts/campaign/seventh_landing.gd").new()
			landing_door.install(c,landing)
	return true

func tick(delta: float):
	if not present(): return
	if not c.public.has("elevator"):
		if not c.game.authority: return
		prepare(); c.public=c.model.public_view()
	var s=c.public.elevator
	if c.game.authority and not c.paused and not c.failure:
		advance(delta); s=c.public.elevator
	var y=float(s.y)
	if not c.game.authority:
		if sample_y!=y or last_phase!=s.phase: predicted_y=y; sample_y=y
		if s.phase=="moving" and not c.paused and not c.failure: predicted_y=move_toward(predicted_y,heights()[int(s.target)],SPEED*delta)
		y=predicted_y
	if s.phase=="opening" and last_phase!="opening": c.game.sound.spatial("lift_chime",c.ORIGIN+center()+Vector3(0,y+2,0),-26)
	last_phase=s.phase
	var rig=c.map.get_node("ResidentialElevator"); var car=rig.get_node("Car")
	var cabin_pos: Vector3=car.position
	cabin_pos.y=y
	if car.position!=cabin_pos: car.position=cabin_pos
	var levels=heights()
	var current=int(s.floor)
	var passing=Face.nearest(levels,y) if s.phase=="moving" else current
	if bind_fittings(rig,car,levels):
		carrier.update_state(s,passing,Face.lights(s))
		silver.update(c,delta,passing)
		landing_door.tick(c,delta)
	var caption=str(labels()[passing]).get_slice(" ",0)
	if s.phase=="moving": caption+=" ↑" if levels[int(s.target)]>float(s.y) else " ↓"
	sync_landings(rig,car,levels.size(),current,float(s.door),caption)
	for p in c.game.players.values():
		if not p.lift_riding: continue
		p.position=c.ORIGIN+center()+cabin_basis()*(Vector3(0,y,0)+p.lift_offset); p.target_pos=p.position; p.grounded=true

func sync_landings(rig: Node3D,car: Node3D,count: int,current: int,opening: float,caption: String):
	# Between floor changes only the cabin and the aligned landing can
	# move. A fresh rig, reset or replicated floor jump needs every gate.
	var view=[rig,car,count,current,caption]
	var same=view==landing_view
	if same and opening==landing_opening: return
	landing_view=view; landing_opening=opening
	# The same index names the landing, its button and its authored height.
	# Do not walk trim, light fittings and labels to rediscover the doors.
	for floor_id in ([-1,current] if same else range(-1,count)):
		var node=car if floor_id<0 else rig.get_node_or_null("Landing"+str(floor_id))
		if not node: continue
		var door=opening if floor_id<0 or floor_id==current else 0.
		for side in [-1,1]:
			# Compare positions at the transform's precision. A double scalar
			# compared to a float component dirtied idle doors every fixed tick.
			var leaf=node.get_node("LeftLeaf" if side<0 else "RightLeaf")
			var at: Vector3=leaf.position
			at.x=side*(.505+door*1.04)
			if leaf.position!=at: leaf.position=at
		var gate=node.get_node("ClosedGate"); var layer=0 if door>.96 else 1
		if gate.collision_layer!=layer: gate.collision_layer=layer
		var display=node.get_node_or_null("Display")
		if display and display.text!=caption: display.text=caption
var controls
func options():
	if c.actions.gathering: return
	controls=preload("res://scripts/campaign/lift_controls.gd").new()
	controls.build(self)

func key_input(event: InputEvent) -> bool:
	return is_instance_valid(controls) and controls.is_visible_in_tree() and controls.key_input(event)
