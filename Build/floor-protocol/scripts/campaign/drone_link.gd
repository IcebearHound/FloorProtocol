extends RefCounted
## One live radio channel per resident. Stowed airframes and freight use the
## ordinary bag/ground ledger; airborne stacks are not also spendable.
const Rig=preload("res://scripts/campaign/airlift_rig.gd")
const Cargo=["water","food","bread","sandwich","muffin","pizza","dumplings","curry","noodle_soup","battery","parts","bandage","aid","medicine","defibrillator","camera"]
const Catalog=preload("res://scripts/campaign/item_catalog.gd")
const SPEED=11.
const FAST=23.
const CEILING=58.
const PAN_RATE=Vector2(2.45,1.8)
const BRAKE=96.
const ACCEL=58.
var c
var rigs={}
var commands={}
var velocities={}
var sphere=SphereShape3D.new()
var sweep=PhysicsShapeQueryParameters3D.new()
var screen=preload("res://scripts/campaign/drone_screen.gd").new()

func reset():
	for craft in rigs.values():
		if is_instance_valid(craft): craft.queue_free()
	rigs.clear(); commands.clear(); velocities.clear()
	screen.reset()
	sphere.radius=.29
	sweep.shape=sphere; sweep.collision_mask=9

static func fleet(d: Dictionary) -> Dictionary:
	return d.get("physical_items",{}).get("airlift",{})

static func point(row: Dictionary) -> Vector3:
	return Vector3(row.at[0],row.at[1],row.at[2])

static func valid(ledger: Dictionary) -> bool:
	var rows=ledger.get("airlift",{})
	if not rows is Dictionary or rows.size()>64: return false
	for token in rows:
		var row=rows[token]
		if not token is String or token.length()!=64 or not ledger.get("bags",{}).has(token): return false
		if not row is Dictionary or not row.get("at") is Array or row.at.size()!=3: return false
		if row.get("load")!="" and row.get("load") not in Cargo: return false
		for n in row.at+[row.get("yaw"),row.get("pitch")]:
			if not (n is int or n is float) or not is_finite(n) or absf(n)>300: return false
		if row.at[1]<.32 or row.at[1]>CEILING: return false
	return true

func viewing() -> bool:
	return c.active and c.modal_key=="handbook" and c.handbook.page=="drone" and c.panel.visible

func available(id: int) -> bool:
	if not c.game.authority or not c.active or c.map_kind!="home" or c.paused or c.failure or not c.five_day.enabled(): return false
	if not c.game.players.has(id) or not c.member_tokens.has(id) or c.rides.riders.has(id): return false
	var p=c.game.players[id]
	return not (p.downed or p.captured or p.hidden or p.restrained() or p.perch.active() or p.traversing) and c.phone_power.carried(id) and c.phone_power.level_for(id)>0

func query(at: Vector3) -> PhysicsShapeQueryParameters3D:
	var test=PhysicsShapeQueryParameters3D.new()
	test.shape=sphere; test.transform=Transform3D(Basis.IDENTITY,at)
	test.collision_mask=9
	return test

func transact(id: int,action: String,item: String):
	if not available(id): return
	var p=c.game.players[id]; var d=c.model.data
	var token=c.member_tokens[id]; var ledger=d.physical_items
	var row=fleet(d).get(token,{})
	var ground=c.game.ground
	var space=p.get_world_3d().direct_space_state
	var message=""
	match action:
		"launch":
			if not row.is_empty(): return
			var origin=p.global_position+1.45*Vector3.UP
			var aim=origin+Vector3.FORWARD.rotated(Vector3.UP,p.yaw)*.88
			if not space.intersect_ray(PhysicsRayQueryParameters3D.create(origin,aim,9,[p.get_rid()])).is_empty() or not space.intersect_shape(query(aim),1).is_empty():
				c.send_message(id,"机臂展开需要空间，请面向空旷处起飞。"); return
			if not ground.remove(p,{"item":"drone"}): c.send_message(id,"先从背包取出无人机。"); return
			if not ledger.has("airlift"): ledger.airlift={}
			var at=aim-c.ORIGIN
			ledger.airlift[token]={"at":[at.x,at.y,at.z],"yaw":wrapf(p.yaw,-PI,PI),"pitch":-.18,"load":""}
			message="无人机起飞 · 收起手机后自动悬停"
		"load":
			if row.is_empty() or item not in Cargo or row.load!="": return
			var start=p.global_position+Vector3.UP*1.35
			var end=c.ORIGIN+point(row)
			if start.distance_to(end)>2.8 or not space.intersect_ray(PhysicsRayQueryParameters3D.create(start,end,9,[p.get_rid()])).is_empty():
				c.send_message(id,"请飞回身边 2.8 米内装货。"); return
			if not ground.remove(p,{"item":item}): c.send_message(id,"背包里已没有这件物品。"); return
			row.load=item
			message="已装载 · "+Catalog.title(item)
		"unload":
			if row.is_empty() or row.load=="": return
			if not deposit(p,row,ledger): c.send_message(id,"请降到空地上方 6 米内，再放下货物。"); return
			message=Catalog.title(row.load)+" 已落地 · 靠近按 E 拾取"
			row.load=""
		"pack":
			if row.is_empty(): return
			if row.load!="": ground.restore(p,{"item":row.load})
			ground.restore(p,{"item":"drone"})
			ledger.airlift.erase(token)
			velocities.erase(token); commands.erase(token)
			message="无人机与剩余货物已回收至背包"
		_: return
	c.send_message(id,message)
	c.five_day.commit()

func deposit(p,row: Dictionary,ledger: Dictionary) -> bool:
	var ground=c.game.ground
	var rows=ledger.get("ground",{})
	if rows.size()>=ground.LIMIT: return false
	var origin=c.ORIGIN+point(row)
	var hit=ground.line(p,origin,origin-Vector3.UP*6.)
	if hit.is_empty() or hit.normal.y<.75: return false
	var at=hit.position+Vector3.UP*.014
	for other in rows.values():
		if other.region=="home" and ground.position(other).distance_to(at)<.47: return false
	if not p.get_world_3d().direct_space_state.intersect_shape(query(at+Vector3.UP*.32),1).is_empty(): return false
	ledger["ground_serial"]=int(ledger.get("ground_serial",0))+1
	rows[str(ledger.ground_serial)]={"region":"home","at":[at.x,at.y,at.z],"item":row.load,"yaw":row.yaw}
	ledger["ground"]=rows
	return true

func steer(id: int,epoch: int,motion: Vector3,pan: Vector2,boost: bool):
	if epoch!=c.session_clock_epoch or not available(id) or not motion.is_finite() or not pan.is_finite(): return
	var token=c.member_tokens[id]
	if not fleet(c.model.data).has(token): return
	if motion==Vector3.ZERO and pan==Vector2.ZERO:
		commands.erase(token)
		return
	commands[token]=[motion.limit_length(),pan.limit_length(),boost,float(c.model.data.total_time)+.21,id]

func move(token: String,row: Dictionary,dt: float):
	var cmd=commands.get(token,[])
	var velocity=velocities.get(token,Vector3.ZERO)
	var wanted=Vector3.ZERO
	if not cmd.is_empty():
		if cmd[3]<c.model.data.total_time or not available(cmd[4]) or c.member_tokens.get(cmd[4])!=token:
			commands.erase(token)
		else:
			row.yaw=wrapf(row.yaw+cmd[1].x*dt*PAN_RATE.x,-PI,PI)
			row.pitch=clampf(row.pitch+cmd[1].y*dt*PAN_RATE.y,-PI*.5,1.)
			wanted=cmd[0].rotated(Vector3.UP,row.yaw)*(FAST if cmd[2] else SPEED)
	if wanted==Vector3.ZERO and velocity==Vector3.ZERO: return
	# Brake across the old heading faster than we accelerate into a new one.
	# Releasing a stick at cruise speed settles in 0.12 s instead of coasting.
	var braking=velocity.dot(wanted-velocity)<0.
	velocity=velocity.move_toward(wanted,dt*(BRAKE if braking else ACCEL))
	var pos=point(row)
	var step=velocity*dt
	var end=(pos+step).clamp(Vector3(-190.,.32,-190.),Vector3(190.,CEILING,190.))
	for axis in 3:
		if is_equal_approx(end[axis],pos[axis]): velocity[axis]=0.
	var space=c.game.get_world_3d().direct_space_state
	# Sweep the full displacement, including sprint and diagonal wall approaches.
	sweep.transform.origin=c.ORIGIN+pos
	sweep.motion=end-pos
	var hit=space.cast_motion(sweep)
	if hit[0]<1.:
		end=pos+sweep.motion.normalized()*maxf(0.,sweep.motion.length()*hit[0]-.01)
		sweep.transform.origin=c.ORIGIN+pos+sweep.motion*hit[1]
		sweep.motion=Vector3.ZERO
		var contact=space.get_rest_info(sweep)
		velocity=velocity.slide(contact.normal) if not contact.is_empty() else Vector3.ZERO
	sweep.transform.origin=c.ORIGIN+end
	sweep.motion=Vector3.ZERO
	if not space.intersect_shape(sweep,1).is_empty():
		end=pos; velocity=Vector3.ZERO
	velocities[token]=velocity
	row.at=[end.x,end.y,end.z]

func tick(dt: float):
	if c.map_kind!="home" or not c.five_day.enabled():
		if not rigs.is_empty() or is_instance_valid(screen.hud): reset()
		return
	if c.paused or c.failure:
		if c.failure or not viewing(): screen.leave()
		else: screen.stop()
		commands.clear(); velocities.clear()
		for craft in rigs.values(): craft.motor.stream_paused=true
		return
	c.five_day.delivery.flight_tick(dt)
	var rows=fleet(c.model.data if c.game.authority else c.public)
	if rows.is_empty() and rigs.is_empty() and not is_instance_valid(screen.hud): return
	screen.control(rows,dt)
	for token in rigs.keys():
		if rows.has(token): continue
		rigs[token].queue_free(); rigs.erase(token); velocities.erase(token); commands.erase(token)
	for token in rows:
		var row=rows[token]
		if c.game.authority: move(token,row,dt)
		var end=c.ORIGIN+point(row)
		if not rigs.has(token):
			var drone=Rig.new(); drone.mount(c.game,false)
			drone.global_position=end; drone.rotation.y=row.yaw; rigs[token]=drone
		var craft=rigs[token]
		var pos=craft.global_position
		craft.global_position=end if c.game.authority else pos.lerp(end,1.-exp(-dt*17.))
		craft.rotation.y=lerp_angle(craft.rotation.y,row.yaw,1.-exp(-dt*21.))
		if not c.game.authority:
			var instant=(craft.global_position-pos)/maxf(dt,.001)
			velocities[token]=velocities.get(token,Vector3.ZERO).lerp(instant,1.-exp(-dt*12.))
		var velocity=velocities.get(token,Vector3.ZERO)
		if craft.visible:
			var body=velocity.rotated(Vector3.UP,-craft.rotation.y)
			var tilt=Vector3(body.z,0,-body.x)*.011
			craft.frame.rotation=craft.frame.rotation.lerp(tilt,1.-exp(-dt*10.))
		craft.motor.stream_paused=false
		craft.animate(dt,velocity.length(),row.load!="")
	screen.tick(self,rows,dt)
