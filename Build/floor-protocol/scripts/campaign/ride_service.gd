extends RefCounted
## The tank and battery live in watch_round. Only the host changes them.
## The hose, a held key and its short heartbeat never survive a reload.
const Power=preload("res://scripts/campaign/ride_power.gd")
const Caps=preload("res://scripts/pad_caps.gd")
var station
var pump
var session={}
var timeout=0.
var holding=""
var resend=0.
var generation=0
var retry_in=0.

func install(c):
	if DisplayServer.get_name()=="headless" or is_instance_valid(station): return
	station=preload("res://scripts/campaign/board_station.gd").new()
	station.install(c)
	pump=preload("res://scripts/campaign/petrol_nozzle.gd").new()
	pump.install(c)

func reset():
	if is_instance_valid(station): station.queue_free()
	if is_instance_valid(pump): pump.queue_free()
	station=null; pump=null
	session={}; holding=""; timeout=0.; resend=0.; retry_in=0.

func busy(key: String) -> bool:
	return not session.is_empty() and key==session.key

func grip(id: int) -> Marker3D:
	if session.get("actor")!=id or not is_instance_valid(pump) or pump.reach<=.01: return null
	return pump.handle

func first_person(arms,dt: float) -> bool:
	var target=grip(arms.player.peer_id)
	if not is_instance_valid(target): return false
	# The same view-lens projection as the forecourt cart, with continuous
	# pressure on the lever and a relaxed wrist before the gun goes home.
	var age=lerpf(.012,.14,pump.reach) if not session.returning else lerpf(.37,.17,pump.reach)
	arms.operate(target,age,dt)
	return true

func third_person(e) -> bool:
	var target=grip(e.player.peer_id)
	if not is_instance_valid(target) or not e.chains.has("right"): return false
	e.hand_error=0.
	var origin=e.world_pose(e.chains.right.hand).origin
	var aim=origin.lerp(target.global_position,pump.reach)
	e.reach_with_clavicle(e.chains.right,aim)
	e.solve("right",aim)
	return true

func level(c,v) -> float:
	var d=c.model.data if c.game.authority else c.public
	return Power.level(d.get("watch_round",{}).get(v.key,{}),v.motor,v.code)

func burn(c,v,load_ratio: float):
	var row=c.model.data.watch_round.get(v.key)
	if row==null or v.travel_this_tick<=0.: return
	var old=Power.level(row,v.motor,v.code)
	if old<=0.: return
	var used=Power.road_cost(v,load_ratio)
	var now=maxf(0.,old-used)
	Power.set_level(row,v.motor,now,v.code)
	v.powered=now>0.
	if not v.powered:
		v.parking=true; v.dismount[0]=true
		c.send_message(v.seats[0],"油已用尽 · 停稳后用「载具与设备」拖至加油站" if v.motor else "电量耗尽 · 停稳后用「载具与设备」召回充电")
	elif old>Power.WARNING and now<=Power.WARNING:
		c.send_message(v.seats[0],"油量不足 20% · 到加油站 02 岛东侧加油" if v.motor else "电量不足 20% · 回 101 车库无线充电")

# A second board opens the spare coil. Keep a lone board's actual bay
# when an older save or a blocked primary placed it on the spare.
func open_bays(rides) -> Array:
	var first=-1
	for v in rides.vehicles.values():
		if v.motor: continue
		if first>=0: return [true,true]
		first=1 if not v.occupied() and Power.bay(v.frame.origin-rides.c.ORIGIN)==1 else 0
	return [first==0,first==1]

func capture_bay(rides,v,open: Array) -> int:
	var at=v.frame.origin-rides.c.ORIGIN
	var i=Power.nearby(at)
	if i<0 or not open[i] or rides.road.reserved(Power.BEDS[i],v): return -1
	return i

func align_board(rides,v,open: Array):
	if v.motor or v.occupied() or v.rolling(): return
	if Power.coupled(v.frame.origin-rides.c.ORIGIN)>=0 and v.frame.basis.z.z<-.999: return
	var i=capture_bay(rides,v,open)
	if i<0: return
	var bed=Power.BEDS[i]
	var road=rides.road
	var target=road.candidate(false,rides.c.ORIGIN+bed,PI,road.except(v),v.frame.origin,v.frame.basis)
	if not target.origin.is_finite() or Power.coupled(target.origin-rides.c.ORIGIN)!=i: return
	# A parking adjustment is not a recall: keep mileage and impact history.
	v.frame=target
	v.motion.yaw=PI; v.wheel_yaw=PI
	v.display(false)
	rides.park_record(v)

# Use the same receiver for the sign, prompt, phone and power transfer.
func charging_bay(rides,v) -> int:
	if v.motor or v.seats[0]!=0: return -1
	var index=Power.coupled(v.frame.origin-rides.c.ORIGIN)
	if index<0: return -1
	for other in rides.vehicles.values():
		if other==v: break
		if not other.motor and other.seats[0]==0 and Power.coupled(other.frame.origin-rides.c.ORIGIN)==index: return -1
	return index

func charge(rides,dt: float):
	var c=rides.c
	var data=c.model.data if c.game.authority else c.public
	var rate=Power.rate(c.phone_power,data)
	var open=open_bays(rides)
	retry_in-=dt
	var align=c.game.authority and retry_in<=0.
	if align: retry_in=.2
	var slots=[-1.,-1.]
	for v in rides.vehicles.values():
		if v.motor or v.seats[0]!=0: continue
		if align: align_board(rides,v,open)
		var i=Power.coupled(v.frame.origin-c.ORIGIN)
		if i<0 or slots[i]>=0.: continue
		var row=data.watch_round.get(v.key)
		if row==null: continue
		var value=Power.level(row,false)
		if c.game.authority and rate>0. and value<100.:
			var delivered=minf(100.-value,dt*rate)
			if not c.phone_power.mains(data):
				var backup=data.five_day.world.preparation
				var draw=minf(backup.backup_seconds,delivered*Power.BACKUP_LOAD/rate)
				backup.backup_seconds-=draw
				delivered=draw*rate/Power.BACKUP_LOAD
			value=minf(100.,value+delivered)
			Power.set_level(row,false,value)
			v.powered=value>0.
		slots[i]=value
	if is_instance_valid(station):
		for i in slots.size(): station.present(i,open[i],rate>0.,slots[i],float(data.total_time))

func in_lane(c,v) -> bool:
	return v.motor and not preload("res://scripts/campaign/watch_round.gd").demonstrator(v.key) and Power.near_pump(v.frame*v.cap()-c.ORIGIN,v.car)

func can_fill(rides,p,v) -> bool:
	var c=rides.c
	if not is_instance_valid(p) or v==null or not in_lane(c,v) or v.occupied() or v.rolling(): return false
	if p.restrained() or p.traversing or p.perch.active() or p.hidden or p.lift_riding or p.dev_flying or p.dev_noclip or p.downed or p.captured: return false
	if p.inventory.busy(p) or p.inventory.bag_open or p.monitor or p.revive_target or not p.hold_key.is_empty() or p.carrying_cargo() or c.Household.carrying(c.public,p.peer_id): return false
	if c.life_view.sleeping or not c.furniture.session(p.peer_id).is_empty() or c.fence_vault.sessions.has(p.peer_id) or is_instance_valid(c.five_day.clinic.pushed_by(p.peer_id)): return false
	for hold in c.public.five_day.get("holds",{}).values():
		if int(hold.get("actor",0))==p.peer_id: return false
	var cap=v.frame*v.cap()
	var offset=cap-p.global_position
	if absf(offset.y-1.)>.37 or Vector2(offset.x,offset.z).length()>1.48: return false
	var eye=p.global_position+Vector3.UP*(1.04 if p.crouching else 1.64)
	var facing=Vector3.FORWARD.rotated(Vector3.RIGHT,p.pitch).rotated(Vector3.UP,p.yaw if p.local else p.target_yaw)
	if eye.direction_to(cap).dot(facing)<.63: return false
	var space=c.game.get_world_3d().direct_space_state
	var excluded: Array[RID]=[p.get_rid(),v.body.get_rid()]
	for start in [eye,c.ORIGIN+Power.PUMP+Vector3.RIGHT*.17]:
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(start,cap+Vector3.UP*.05,9,excluded)).is_empty(): return false
	return c.residential_space.supported(c,p.global_position)

# Fill the familiar hold ring from the tank, not from a local timer.
# Lifting the nozzle or aborting a connection must never show free fuel.
func meter(c,p) -> Dictionary:
	if session.get("actor")!=p.peer_id or session.returning: return {}
	var v=c.rides.vehicles.get(session.key)
	if not v: return {}
	var value=level(c,v)*.01
	var capacity=Power.tank(v.code)
	var litres=capacity*value
	var progress=float(session.progress)
	var step="提枪" if progress<.16 else "打开油盖" if progress<.57 else "插入油枪"
	var status=step+"  ·  继续按住" if progress<1. else "松开即停  ·  约 %.1f 秒加满"%((capacity-litres)/Power.flow(v.code))
	return {"source":"ride_fuel","id":session.key,"key":"R","kind":"hold","status":"active",
		"title":"92 号  %.2f/%d L"%[litres,capacity],"status_text":status,"progress":value}

func hint(rides,p,v) -> String:
	var amount=level(rides.c,v)
	if busy(v.key):
		var verb="同伴正在加油"
		if session.returning:
			verb="油箱已满 · 自动归枪" if amount>=100. else "已停油 · 正在归枪"
		elif session.actor==p.peer_id: verb="正在接枪" if session.progress<1. else "加油中 · 松开即停"
		var capacity=Power.tank(v.code)
		return "%s    %.2f / %d L"%[verb,amount*capacity*.01,capacity]
	if not v.motor or v.occupied() or not in_lane(rides.c,v): return ""
	if amount>=100.: return "" if v.car else "[ E ] 驾驶摩托车   ·   油箱已满"
	if not session.is_empty(): return "油枪使用中，等同伴归枪"
	var prompt="按住 %s 加油"%Caps.label("R") if can_fill(rides,p,v) else "对准右后侧加油口" if v.car else "靠近并看向油箱加油"
	return prompt+"   ·   "+Power.reading(amount,true,v.code)+("   [ E ] 驾驶" if amount>0. else "")

func input(rides,p,event: InputEvent) -> bool:
	if event.is_action_released("rules") and holding!="":
		release(rides.c); return true
	if not event.is_action_pressed("rules"): return false
	var v=rides.nearest(p,true)
	if v==null or not in_lane(rides.c,v): return false
	if not session.is_empty() or level(rides.c,v)>=100.: return true
	if not can_fill(rides,p,v):
		rides.c.message("先下车，空出双手，走到油箱旁。",2.); return true
	holding=v.key; generation=v.generation; resend=.11
	rides.c.request("ride_fuel",holding,"hold:"+str(generation))
	return true

func release(c):
	if holding=="": return
	var key=holding
	holding=""
	c.request("ride_fuel",key,"stop:"+str(generation))

func request(rides,id: int,key: String,detail: String):
	var c=rides.c
	var v=rides.vehicles.get(key)
	if v==null or not v.motor or not c.model.data.watch_round.has(key): return
	if not session.is_empty():
		if not busy(key) or session.actor!=id or session.returning: return
		if detail=="stop:"+str(v.generation):
			session.returning=true
		elif detail=="hold:"+str(v.generation): timeout=.34
		return
	var p=c.game.players.get(id)
	if detail!="hold:"+str(v.generation) or level(c,v)>=100. or not can_fill(rides,p,v): return
	session={"key":key,"actor":id,"progress":0.,"returning":false,"grip":p.global_position,"start":level(c,v)}
	timeout=.34
	c.sync_state()

func update(rides,dt: float):
	var c=rides.c
	charge(rides,dt)
	if holding!="":
		var p=c.game.local_player
		if not Input.is_action_pressed("rules") or c.game.ui_block or not c.game.pointer.gameplay() or not c.actions.talking.is_empty() or not can_fill(rides,p,rides.vehicles.get(holding)) or session.get("returning",false):
			release(c)
		else:
			resend-=dt
			if resend<=0.:
				resend=.11
				c.request("ride_fuel",holding,"hold:"+str(generation))
	var v=rides.vehicles.get(session.get("key",""))
	if c.game.authority and not session.is_empty(): advance(rides,v,dt)
	if is_instance_valid(pump):
		pump.present(v,session,level(c,v)*.01*Power.tank(v.code) if v!=null else 0.,dt,not c.game.authority)

func advance(rides,v,dt: float):
	var c=rides.c
	var id=int(session.actor)
	var p=c.game.players.get(id)
	timeout-=dt
	if timeout<=0. or not can_fill(rides,p,v) or p.global_position.distance_to(session.grip)>.42: session.returning=true
	if session.returning:
		session.progress=maxf(0.,session.progress-dt/Power.STOW)
		if session.progress>0.: return
		var added=(level(c,v)-session.start)*Power.tank(v.code)*.01 if v!=null else 0.
		session={}
		if added>0.:
			c.model.data.revision+=1
			if not c.model.save_game(): c.send_message(id,c.model.error)
			elif is_instance_valid(p): c.send_message(id,("油箱已满" if v.powered and level(c,v)>=100. else "已归枪")+"  ·  加入 %.2f L"%added)
		c.sync_state()
		return
	var before=float(session.progress)*Power.CONNECT
	session.progress=minf(1.,(before+dt)/Power.CONNECT)
	var row=c.model.data.watch_round[v.key]
	Power.fill(row,before,before+dt,v.code)
	v.powered=row.fuel>0.
	if row.fuel>=Power.tank(v.code): session.returning=true

func suspend():
	holding=""
	if not session.is_empty(): session.returning=true
	if is_instance_valid(pump): pump.motor.stop()
