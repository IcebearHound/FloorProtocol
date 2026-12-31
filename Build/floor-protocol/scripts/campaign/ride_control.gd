extends RefCounted
const PadMotion=preload("res://scripts/pad_motion.gd")
## Chapter-owned vehicles. Only the host can take payment, assign a seat,
## move the chassis or sign a route. A client sends axes, never coordinates.
const Vehicle=preload("res://scripts/campaign/duty_vehicle.gd")
const Shutter=preload("res://scripts/campaign/garage_shutter.gd")
const Round=preload("res://scripts/campaign/watch_round.gd")
const Accounts=preload("res://scripts/campaign/phone_accounts.gd")
const Cars=Round.Cars
const Paint=Round.Paint
const Car=preload("res://scripts/campaign/street_car.gd")
const Power=Round.Power
const Weather=preload("res://scripts/campaign/street_weather.gd")
const LoadBay=preload("res://scripts/campaign/fleet_load.gd")
const Rider=preload("res://scripts/campaign/ride_pose.gd")
const Display=preload("res://scripts/campaign/ride_display.gd")
var c
var road=preload("res://scripts/campaign/ride_space.gd").new()
var vehicles={}
var service=preload("res://scripts/campaign/ride_service.gd").new()
var trials=preload("res://scripts/campaign/arc_trials.gd").new()
var riders={}
var gauge
var timer=0.
var open_desk=false
var catalogue_choice=""
var paint_target=""
var dispatch=0

func reset():
	service.reset()
	if is_instance_valid(gauge): gauge.queue_free()
	gauge=null; timer=0.; open_desk=false; catalogue_choice=""; paint_target=""
	for id in riders.keys():
		var rec=riders[id]
		riders.erase(id)
		if c.game.players.has(id): Rider.restore(c.game.players[id],rec,rec.start)
	for v in vehicles.values():
		if is_instance_valid(v.pad): v.pad.free()
		if is_instance_valid(v.body): v.body.free()
	vehicles.clear()
	trials.leases.clear()

func ready() -> bool:
	return is_instance_valid(c) and c.active and c.map_kind=="home" and is_instance_valid(c.map) and c.Layout.active(c) and c.five_day.enabled() and int(c.public.day)<5

func create(key: String,at: Transform3D):
	var model=Round.kind(key)
	var car=Round.is_car(key)
	var scene=Cars.path_for(model) if car else Vehicle.kit_path()
	var kit=load(scene).instantiate()
	var v=Car.new() if car else Vehicle.new()
	v.build(c,key,at,kit)
	if not car: kit.free()
	vehicles[key]=v
	v.powered=service.level(c,v)>0.
	repaint(v,coat(key))
	return v

func coat(key: String) -> Dictionary:
	if trials.leases.has(key): return trials.leases[key].paint
	var data=c.model.data if c.game.authority else c.public
	return data.watch_round[key].get("paint",{})

func repaint(v,paint: Dictionary):
	var code=Paint.encode(paint)
	if v.paint_code==code: return
	if v.paint_code!="" or not paint.is_empty(): Paint.apply(v.code,v.model,paint)
	v.paint_code=code

func retire(key: String):
	var v=vehicles[key]
	var lease=trials.leases.get(key)
	if lease and not lease.started and lease.driver==c.game.multiplayer.get_unique_id():
		trials.finish_pickup(c,v)
	if is_instance_valid(v.pad): v.pad.free()
	if is_instance_valid(v.body): v.body.free()
	vehicles.erase(key)
	trials.leases.erase(key)

# Caller supplies a district-local point, never the raw world coordinates.
func delivery_at(model: String,local_position: Vector3,yaw: float) -> Transform3D:
	if not ready() or not c.game.authority or not local_position.is_finite() or not is_finite(yaw): return road.BLOCKED
	if model!="motorcycle" and not Cars.saleable(model): return road.BLOCKED
	road.setup(c)
	var at=c.ORIGIN+local_position
	if model=="motorcycle": return road.candidate(true,at,yaw,road.except(null))
	return road.automobile(model,at,yaw,road.except(null))

func reconcile():
	var fleet=c.public.get("watch_round",{})
	if fleet.is_empty() or not ready():
		if not vehicles.is_empty() or not riders.is_empty() or is_instance_valid(service.station): reset()
		return
	service.install(c)
	if not c.game.authority: return
	road.setup(c)
	Round.service_records(c.model.data)
	fleet=c.model.data.watch_round
	for key in fleet:
		if not Round.available(c.model.data,key): continue
		if vehicles.has(key):
			repaint(vehicles[key],fleet[key].get("paint",{}))
			continue
		if fleet[key].park.is_empty(): continue
		var at=road.restore(key,preload("res://scripts/campaign/arc_corner.gd").restore_park(fleet[key]))
		if not at.origin.is_finite(): continue
		var v=create(key,at)
		park_record(v)

func snapshot() -> Dictionary:
	var out={}
	for key in vehicles:
		var v=vehicles[key]
		var row=v.snapshot()
		row.append(service.level(c,v))
		row.append(v.locate_until)
		var trial=trials.leases.get(key)
		var extended=v.shutter_brake or trial!=null
		if service.busy(key) or v.car or extended: row.append(service.session.duplicate() if service.busy(key) else {})
		# [17] car cabin, [18] shutter brake, [19] optional showroom lease.
		# Two-wheelers keep a null cabin only if later fields are present.
		if v.car or extended: row.append(v.packet() if v.car else null)
		if extended: row.append(v.shutter_brake)
		if trial!=null: row.append(trial.duplicate(true))
		out[key]=row
	return out

func motion_samples() -> Array:
	var out=[]
	for id in riders:
		var rec=riders[id]
		if rec.seat!=0: continue
		var v=rec.v; var m=v.motion
		# A quaternion preserves the contact slope without shipping the
		# full basis in every packet, even with eight pilots in the room.
		out.append([id,v.generation,v.frame.origin,v.frame.basis.get_rotation_quaternion(),Vector4(m.steer,m.bank,m.pitch,m.tilt),m.speed])
	return out

func receive_motion(at: float,rows: Array):
	# Only the ordinary chapter snapshot can create a vehicle or assign a
	# seat. A delayed fast packet must not revive an old trip or driver.
	for row in rows:
		if not row is Array or row.size()!=6: continue
		var rec=riders.get(row[0])
		if rec==null or rec.seat!=0 or rec.v.generation!=row[1]: continue
		rec.v.playback.push(at,Transform3D(Basis(row[3]),row[2]),row[4],row[5])

# Apply the lease before the first create(), including for a peer joining
# mid-drive: a demonstration car has no corresponding watch_round row.
func receive_vehicle(key: String,row: Array,at: float):
	if row.size()>19: trials.leases[key]=row[19]
	var v=vehicles.get(key)
	if v==null: v=create(key,row[0])
	v.receive(row,at)
	if row.size()>14 and c.public.watch_round.has(key):
		Power.set_level(c.public.watch_round[key],v.motor,row[14],v.code)
		v.powered=row[14]>0.
	if row.size()>15: v.locate_until=row[15]
	if row.size()>16 and not row[16].is_empty(): service.session=row[16]
	v.shutter_brake=row.size()>18 and row[18]
	repaint(v,coat(key))
	return v

func receive(positions: Dictionary):
	if c.game.authority: return
	var rows=c.public.get("ride_frames",{})
	if rows.is_empty() or not ready():
		if not vehicles.is_empty() or not riders.is_empty() or is_instance_valid(service.station): reset()
		return
	road.setup(c)
	service.install(c)
	service.session={}
	var occupied={}
	var at=float(c.public.session_clock.elapsed)
	for key in rows:
		var v=receive_vehicle(key,rows[key],at)
		for i in v.seats.size():
			var id=int(v.seats[i])
			if id>0 and c.game.players.has(id): occupied[id]=[v,i]
	for id in riders.keys():
		var rec=riders[id]
		if occupied.has(id) and rec.v==occupied[id][0] and rec.seat==occupied[id][1]: continue
		if c.game.players.has(id):
			var end=positions[id][0] if positions.has(id) else rec.start
			Rider.restore(c.game.players[id],rec,end)
		riders.erase(id)
	for key in vehicles.keys():
		if not rows.has(key): retire(key)
	for id in occupied:
		if not riders.has(id): attach(c.game.players[id],occupied[id][0],occupied[id][1])
	for v in vehicles.values(): v.display(c.paused)

func park_record(v):
	if not c.game.authority: return
	var info=c.model.data.get("watch_round",{}).get(v.key,{})
	if not info.is_empty(): info.park=Round.parking(v.frame.origin-c.ORIGIN,v.motion.yaw)

func saved_position(id: int) -> Vector3:
	var rec=riders[id]
	park_record(rec.v)
	var exit=road.exit_for(c.game.players[id],rec.v,rec.seat)
	return exit if exit.is_finite() else rec.start

func transact(id: int,action: String,key: String,detail: String):
	if not ready() or not c.game.authority or not c.game.players.has(id) or not c.member_tokens.has(id) or c.failure or c.life_view.sleeping: return
	var p=c.game.players[id]
	if p.downed or p.captured or c.paused: return
	if action in ["ride_order","ride_paint"]:
		garage(id,action,key,detail)
		return
	if action=="ride_find":
		if trials.leases.has(key): return
		var target=vehicles.get(key)
		if target==null or target.occupied() or detail!=str(target.generation) or service.busy(key): return
		if not c.phone_power.carried(id) or not c.phone_power.voice_online(id): return
		if not target.motor and not target.powered: c.send_message(id,"车辆电量耗尽，请先召回充电。"); return
		var now=float(c.model.data.total_time)
		target.locate_until=0. if target.locate_until>now else now+12.
		c.sync_state()
		return
	if action=="ride_fuel":
		service.request(self,id,key,detail); return
	if action=="ride_take":
		var rec=riders.get(id)
		if rec==null or not rec.v.car or rec.seat==0: return
		var v=rec.v
		if key!=v.key or detail!=str(v.generation) or v.seats[0]!=0 or not v.ready_to_move() or v.rolling() or not v.powered: return
		if not may_drive(p,v): c.send_message(id,"请由车主接手驾驶。"); return
		var previous=Cars.hip(v.code,rec.seat)
		v.seats[rec.seat]=0; v.remove_rider(rec.seat)
		v.seats[0]=id; dispatch+=1; v.generation=dispatch
		v.phases[0]=0.; v.passages[0]={"swap":true,"side":-1.,"at":previous}
		rec.seat=0; rec.hip=Cars.hip(v.code,0); rec.time=0.; rec.boarded=false
		rec.previous_parts=v.parts; rec.parts=v.parts
		c.sync_state(); return
	if action=="ride_park":
		if not riders.has(id): return
		var rec=riders[id]
		var v=rec.v
		if key!=v.key or detail!=str(v.generation): return
		if v.car:
			if v.dismount[rec.seat]: return
			v.dismount[rec.seat]=true; v.parking=true
			if v.rolling() and rec.seat!=0: c.send_message(v.seats[0],"同伴要下车，正在减速。")
			c.sync_state()
		elif v.rolling():
			v.parking=true; v.dismount[rec.seat]=true
			c.send_message(v.seats[0],"同伴要下车，正在减速。" if rec.seat==1 else "正在靠停，停稳后下车。")
		else:
			drop(id,false); c.sync_state()
		return
	if action!="ride_mount" or riders.has(id) or not vehicles.has(key): return
	var v=vehicles[key]
	if detail!=str(v.generation) or nearest(p)!=v: return
	var why=blocked(p,v)
	if not why.is_empty(): c.send_message(id,why); return
	var seat=seat_for(p,v)
	if seat<0: return
	if seat==0:
		dispatch+=1; v.generation=dispatch
		if trials.leases.has(key): trials.start(c,key)
	v.locate_until=0.
	v.seats[seat]=id
	if v.car: v.begin(seat,p.global_position)
	attach(p,v,seat)
	v.display(false)
	c.sync_state()

func garage(id: int,action: String,key: String,detail: String):
	var data=c.model.data
	var fleet=data.watch_round
	if not Round.available(data,key) or riders.has(id): return
	c.phone_power.ensure(id)
	if not c.phone_power.carried(id) or not c.phone_power.voice_online(id):
		c.send_message(id,"拿起手机并关闭飞行模式，值守台也接受短信调车。"); return
	if action=="ride_order" and not Round.is_car(key):
		order(id,key,detail); return
	var token=c.member_tokens[id]
	var model=Round.kind(key)
	var trial=action=="ride_order" and detail=="loan"
	if trial:
		if key!=model or not Round.is_car(model): return
		for entry in fleet:
			if Round.kind(entry)==model and not fleet[entry].get("private",false):
				c.send_message(id,"同款公车已经登记，请在车库里调出。"); return
		key=Round.next_key(fleet,model)
	elif not Round.can_manage(data,token,key):
		c.send_message(id,"只有车主能更改这辆车。"); return
	var v=vehicles.get(key)
	if service.busy(key) or (v!=null and (v.occupied() or v.rolling())):
		c.send_message(id,"等乘员下车、油枪归位后再操作。"); return
	var text=Round.label(key)
	if action=="ride_paint":
		if model in Cars.DUTY or detail.length()>91: return
		var pair=detail.split(":")
		if pair.size()!=2 or pair[0]!=Paint.encode(fleet[key].get("paint",{})):
			c.send_message(id,"漆面已更新，请重新预览。"); return
		var paint=Paint.decode(pair[1])
		if paint==null or pair[0]==pair[1]: return
		if paint.is_empty(): fleet[key].erase("paint")
		else: fleet[key].paint=paint
		if v: repaint(v,paint)
		text+=" 已恢复原厂涂装。" if paint.is_empty() else " 已换上新涂装。"
	elif detail=="store":
		if v==null and fleet[key].park.is_empty(): return
		if not LoadBay.hold(data,key).is_empty(): c.send_message(id,"请先清空车内物资。"); return
		fleet[key].park=[]
		if v: retire(key)
		text+=" 已入库，车漆和油量已保留。"
	elif trial or detail in ["recall","tow"]:
		var tow=detail=="tow"
		if tow and Power.level(fleet[key],true,key)>0.: return
		road.setup(c)
		var at=road.tow(v,model) if tow else road.bay(model,v)
		if not at.origin.is_finite():
			c.send_message(id,"02 岛东侧被占，请稍后再试。" if tow else "车位都被占了，请先把闲置的车收回车库。"); return
		if trial: fleet[key]=Round.registered(key,[])
		if v==null: v=create(key,at)
		else: v.relocate(at)
		dispatch+=1; v.generation=dispatch
		park_record(v)
		var location=at.origin-c.ORIGIN
		if tow: text+=" 已拖至 02 岛，靠近右后加油口按住 R。"
		else: text+=" 已停在"+("西门内侧" if location.x< -30. else "101 西侧的南北路")+"，靠近按 E 上车。"
	else: return
	data.revision+=1
	c.sync_state()
	c.remember_members(false)
	if not c.model.save_game(): c.send_message(id,c.model.error)
	else: c.send_message(id,text)

func order(id: int,key: String,detail: String):
	var data=c.model.data
	var fleet=data.watch_round
	var buying=detail.begins_with("buy:")
	var tow=detail=="tow"
	if buying:
		if key not in Round.KEYS or detail!="buy:%d:%d"%[Round.INFO[key].price,fleet.size()]:
			c.send_message(id,"车库或报价已更新，请核对后购买。"); return
		key=Round.next_key(fleet,key)
	elif detail not in ["recall","tow"] or not fleet.has(key): return
	if not buying and not Round.can_manage(data,c.member_tokens[id],key):
		c.send_message(id,"只有车主能调回这辆车。"); return
	var v=vehicles.get(key)
	if v!=null and v.occupied(): c.send_message(id,"有人在车上，暂时不能调回。"); return
	if service.busy(key): c.send_message(id,"请先归还油枪。"); return
	if tow and (Round.kind(key)!="motorcycle" or Power.level(fleet[key],true)>0.): return
	road.setup(c)
	var at=road.tow(v) if tow else road.bay(key,v)
	var stored=not at.origin.is_finite()
	var title=Round.label(key)
	if buying:
		var token=c.member_tokens[id]
		var due=Round.INFO[Round.kind(key)].price
		if not Accounts.credit(data,token,-100*due,"社区购车 · "+title):
			c.send_message(id,"余额不足，车辆尚未发出。"); return
		var a=Accounts.ensure(data,token)
		if not a.has("garage"): a.garage=[]
		a.garage.append(key)
		fleet[key]=Round.registered(key,[],true)
	elif stored:
		c.send_message(id,"02 岛加油位被占，请稍后再试。" if tow else "无线充电位被占，腾出一处再召回。" if Round.kind(key)=="board" else "车库前有障碍，腾出车位再试。"); return
	if not stored:
		if v!=null: v.relocate(at)
		else: v=create(key,at)
		dispatch+=1; v.generation=dispatch
		park_record(v)
	data.revision+=1
	c.sync_state()
	c.remember_members(false)
	if not c.model.save_game(): c.send_message(id,c.model.error)
	elif stored: c.send_message(id,title+" 已入库，车位腾空后可免费调出。")
	elif tow: c.send_message(id,title+" 已拖至加油站 02 岛。到油箱旁按住 R 加油。")
	else: c.send_message(id,title+(" 已停在 101 车库前。" if v.motor else " 已停在 101 车库内无线充电位。")+"靠近按 E 上车。")

# Host state stays behind the authority boundary. A client reads only its
# own wallet, which can arrive one snapshot after a new registration.
func local_manager(key: String) -> bool:
	if not c.public.get("watch_round",{}).has(key): return false
	if c.game.authority:
		var id=c.game.multiplayer.get_unique_id()
		return Round.can_manage(c.model.data,c.member_tokens.get(id,""),key)
	return not c.public.watch_round[key].get("private",false) or key in c.social.own.get("garage",[])

# An owner may drive their private car and invite the team aboard.
# A public car can change drivers without evicting the other seats.
func may_drive(p,v) -> bool:
	if trials.leases.has(v.key): return trials.can_start(c,v.key,p.peer_id)
	if not v.car: return true
	if c.game.authority:
		return Round.can_manage(c.model.data,c.member_tokens.get(p.peer_id,""),v.key)
	return local_manager(v.key)

func seat_for(p,v) -> int:
	if trials.leases.has(v.key): return 0 if v.seats[0]==0 and may_drive(p,v) else -1
	if not v.car: return v.seats.find(0)
	if v.seats[0]==0 and may_drive(p,v): return 0
	if v.seats[0]==0: return -1
	var closest=INF
	var choice=-1
	var local=v.frame.affine_inverse()*p.global_position
	for i in range(1,v.seats.size()):
		if v.seats[i]!=0: continue
		var hip=Cars.hip(v.code,i)
		var cost=Vector2(local.x-hip.x,local.z-hip.z).length_squared()
		# Fill adjacent outboard positions before the centre bench.
		if hip.x==0.: cost+=1.55
		if cost<closest: closest=cost; choice=i
	return choice

# Fleet management is a deliberate selection. In the world, a parked
# low board must actually be under the crosshair, not just near our feet.
func facing_board(p,v) -> bool:
	var eye=p.camera.global_position
	var ray=PhysicsRayQueryParameters3D.create(eye,eye-p.camera.global_basis.z*3.,9,[p.get_rid()])
	return p.get_world_3d().direct_space_state.intersect_ray(ray).get("collider")==v.body

func nearest(p,field: bool=false):
	if vehicles.is_empty() or p.traversing or p.hidden or p.lift_riding or p.dev_flying or p.downed or p.captured: return null
	var best=null
	var distance=2.05
	var forward=Vector3.FORWARD.rotated(Vector3.UP,p.yaw if p.local else p.target_yaw)
	for v in vehicles.values():
		var gap=v.frame.origin-p.global_position
		if v.car:
			var at=v.frame.affine_inverse()*p.global_position
			var point=Vector3(clampf(at.x,-.78,.78),0.,clampf(at.z,-1.45,1.75))
			gap=v.frame*point-p.global_position
		if absf(gap.y)>.51: continue
		gap.y=0.
		if gap.length()>distance or gap.normalized().dot(forward)<.38: continue
		if field and not v.motor and not v.car and not facing_board(p,v): continue
		if road.visible(p,v):
			best=v; distance=gap.length()
	return best

func blocked(p,v) -> String:
	if trials.leases.has(v.key) and seat_for(p,v)<0: return "试驾专车 · 仅限预约人单独驾驶"
	if service.busy(v.key) or service.session.get("actor")==p.peer_id: return "等油枪归位后再上车"
	if service.level(c,v)<=0.:
		if not v.motor:
			if service.charging_bay(self,v)<0: return "电量耗尽，请用「载具与设备」召回充电。"
			return "电量耗尽，正在充电。" if c.phone_power.chargers_powered(c.public) else "充电位停电了。"
		return "油已用尽 · 用「载具与设备」拖至加油站"
	if not v.seats.has(0): return "座位已满"
	if v.car and seat_for(p,v)<0: return "车主上车后，队友可以同乘"
	if v.rolling() or v.parking: return "请等车辆停稳"
	if p.carrying_cargo() or c.Household.carrying(c.public,p.peer_id): return "先放下货物再上车"
	if p.inventory.busy(p) or p.revive_target!=0 or not c.furniture.session(p.peer_id).is_empty() or not p.hold_key.is_empty() or is_instance_valid(c.five_day.clinic.pushed_by(p.peer_id)): return "先结束手上的操作"
	for hold in c.public.five_day.get("holds",{}).values():
		if int(hold.get("actor",0))==p.peer_id: return "先松手再上车"
	if not c.residential_space.supported(c,p.global_position): return "先站稳再上车"
	return ""

func automatic_shutter(data: Dictionary,key: String) -> bool:
	if c.ExitGate.locked(data,key) or c.five_day.reinforcement.stowed(data.five_day,key): return false
	# The broken release, forced entry and subsequent repairs own the front
	# leaf. Never turn a vehicle approach into a scripted manual action.
	return key!="garage_front" or data.five_day.event not in ["D3-06","D4-03","D4-04"]

func shutter_hint() -> String:
	if c.ExitGate.locked(c.public,"garage_front"): return "车库门已锁"
	return "驶近自动升帘" if automatic_shutter(c.public,"garage_front") else "卷帘需手动操作"

# Only driven chassis reach here, after seat and command validation. Stop
# on the existing brakes; never consume the driver's input or skip a sweep.
func wait_for_shutter(v,dt: float) -> bool:
	if not c.game.authority or v.seats[0]==0: return false
	if v.parking or not v.powered or v.rebound_left>0. or (v.car and v.locked): return false
	for house in c.Layout.HOUSES:
		for leaf in ["garage_front","garage_rear"]:
			var key=c.Layout.scoped(house,leaf)
			var pivot=c.door_pivot(key)
			if not pivot or pivot.get_meta("door_motion","")!="shutter" or not c.targets.has(key): continue
			var opened=c.model.flag(key+"_open")
			var clear=float(pivot.get_meta("opening",0.))>=Shutter.CLEAR
			if opened and clear: continue
			var gap=Shutter.approach_gap(c.targets[key],v)
			if not is_finite(gap) or not automatic_shutter(c.model.data,key): continue
			if not opened:
				c.five_day.set_door(key,true)
				c.publish_door(key)
			# Allow one tick, 65 cm of clearance and a 10 m/s² stop.
			# Stay on the brake until clear unless the driver backs away.
			var speed=absf(v.motion.speed)
			return not clear and (v.shutter_brake or gap<=.65+speed*dt+speed*speed/20.)
	return false

func hint(p) -> String:
	return offer(p).get("hint","")

func offer(p) -> Dictionary:
	var v=nearest(p,true)
	if v==null: return {}
	var fuel_hint=service.hint(self,p,v)
	if not fuel_hint.is_empty(): return {"hint":fuel_hint}
	if not blocked(p,v).is_empty(): return {"hint":"[ E ] 上车","unavailable":"E"}
	if trials.leases.has(v.key):
		return {"hint":"[ E ] 试驾 "+trials.Catalog.title(trials.leases[v.key].sku)}
	if v.car:
		var seat=seat_for(p,v)
		return {"hint":"[ E ] "+("驾驶"+Round.label(v.key) if seat==0 else "坐进"+Cars.place(v.code,seat))}
	if v.seats[0]!=0: return {"hint":"[ E ] 坐上摩托车后座"}
	if not v.motor: return {"hint":"[ E ] 上车"}
	return {"hint":"[ E ] 驾驶"+Round.INFO[Round.kind(v.key)].name}

func attach(p,v,seat: int):
	var rec=Rider.start(p,v,seat)
	riders[p.peer_id]=rec
	if p.local:
		if seat==0 and v.motor: trials.finish_pickup(c,v)
		if not v.car: rec.patrol=Round.street_route(v.key,c.ORIGIN)
		p.update_avatar_shadows()
		timer=0.
		if not v.car: c.game.sound.effect("step_metal",-18.,.93 if v.motor else 1.3)
		if not is_instance_valid(gauge):
			gauge=Display.new(); gauge.prepare(c)
	Rider.place(p,rec,0.)

func leave(id: int):
	var key=trials.for_driver(id)
	if not riders.has(id) and key.is_empty(): return
	if riders.has(id): drop(id,true)
	if not key.is_empty(): retire(key)
	if c.active and c.game.authority: c.sync_state()

func expired(v) -> bool:
	return trials.leases.has(v.key) and trials.remaining(c,v.key)==0

func wait_for_exit(id: int):
	# A dry vehicle cannot move to clear the door. Keep the request live,
	# but don't repeat a full search or the notification every physics tick.
	var rec=riders[id]
	if not rec.has("retry_exit"):
		c.send_message(id,"车旁暂无安全落脚点，腾出位置后会自动下车。")
	rec.retry_exit=rec.time+.25
	var v=rec.v
	v.parking=true
	v.dismount[rec.seat]=true
	# If only one landing is clear, the pillion may use it first, walk
	# away and free it for the stranded driver without losing either stop.
	if rec.seat==0 and v.motor and not v.car and v.seats[1]!=0: v.dismount[1]=true

func next_exit(v) -> int:
	var seat=-1
	for i in v.seats.size():
		if not v.dismount[i]: continue
		var rec=riders.get(v.seats[i])
		if rec==null or rec.time<rec.get("retry_exit",0.): continue
		if v.car and v.passages[i].get("out",false): return i
		if seat<0: seat=i
	return seat

func exits(v):
	# Resolve one safe doorway at a time. The second person tests against
	# the newly grounded first person, even when both pressed E together.
	var seat=next_exit(v)
	if seat<0: return
	var id=int(v.seats[seat])
	if not riders.has(id) or not c.game.players.has(id): return
	var p=c.game.players[id]
	var passage=v.passages[seat]
	if not passage.get("out",false):
		if v.phases[seat]<1.: return
		var at=road.exit_for(p,v,seat)
		if not at.is_finite():
			if expired(v): drop(id,true)
			elif not v.powered:
				wait_for_exit(id)
				return
			else:
				v.dismount[seat]=false; v.parking=v.dismount.has(true)
				c.send_message(id,"车门被挡住了，挪到空地再下车。")
		else:
			passage.at=v.frame.affine_inverse()*at
			passage.side=-1. if passage.at.x<0. else 1.
			passage.out=true; passage.erase("swap")
			v.cue("Unlock",-11.)
		c.sync_state()
	elif v.phases[seat]<=0.:
		drop(id,expired(v)); c.sync_state()

func drop(id: int,forced: bool) -> bool:
	if not riders.has(id): return false
	var rec=riders[id]
	var v=rec.v
	var leaving=[id]
	if rec.seat==0 and v.motor and not v.car and v.seats[1]!=0: leaving.append(v.seats[1])
	var exits={}
	for who in leaving:
		if not c.game.players.has(who): continue
		var p=c.game.players[who]
		# A tandem pair is still seated during this search. Reserve the
		# driver's spot while choosing a separate landing for the passenger.
		var dest=road.exit_for(p,v,riders[who].seat,exits.get(id,Vector3.INF))
		if not dest.is_finite():
			if not forced:
				if v.car: v.passages[rec.seat].erase("out")
				if not v.powered:
					wait_for_exit(id)
					return false
				if v.car:
					v.dismount[rec.seat]=false; v.parking=v.dismount.has(true)
				else:
					v.parking=false; v.dismount.fill(false)
				c.send_message(id,"旁边太窄，挪到空地再下车。")
				return false
			dest=c.residential_space.restore_position(c,riders[who].start,p.last_safe)
		exits[who]=dest
	v.dismount[rec.seat]=false
	if rec.seat==0:
		var pending=v.dismount.duplicate()
		v.motion.stop()
		v.park_inputs()
		if v.car: v.dismount=pending
		park_record(v)
	for who in leaving:
		var current=riders[who]
		v.seats[current.seat]=0; riders.erase(who)
		if v.car: v.remove_rider(current.seat)
		if c.game.players.has(who):
			var p=c.game.players[who]
			Rider.restore(p,current,exits[who])
			if not p.local:
				p.trail_revision+=1; p.trail_accepted_at=-1.
			if p.local and is_instance_valid(gauge): gauge.hide()
	if not v.car and (v.powered or rec.seat==0): v.dismount.fill(false)
	v.parking=v.dismount.has(true)
	if not v.motor and c.game.authority: service.align_board(self,v,service.open_bays(self))
	v.display(false)
	return true

## A seat counts as traversal for world interactions, not for the player's
## own handset. Never let a delivery pickup or a physical task through here.
func phone_request(id: int,action: String,value: String,station: String) -> bool:
	if not c.phone_power.carried(id) or c.phone_power.level_for(id)<=0: return false
	match action:
		"five_phone": return station in ["phone","phone_shop","phone_map"]
		"five_call_skip","five_sms_read","five_network_view","five_phone_intro","five_line": return station=="phone"
		"five_delivery":
			var verb=value.get_slice(":",0)
			return (station=="phone_shop" and verb in ["add","remove","checkout","express"]) or (station=="phone" and verb in ["dispatch","cancel","callback"])
		"phone_buy","cart_remove","cart_checkout","delivery_send": return true
	return false

func input(event: InputEvent) -> bool:
	if not is_instance_valid(c.game.local_player) or c.game.ui_block or not c.game.pointer.gameplay() or c.paused or c.failure: return false
	var p=c.game.local_player
	if riders.has(p.peer_id):
		# Both input passes must leave Tab to the usual notification/lock
		# gates. The live phone camera also owns its shutter and mouse look.
		if c.modal_key=="handbook" or event.is_action("terminal"): return false
		if c.services.notifications.skip_key(event): return false
		var rec=riders[p.peer_id]
		if rec.get("cabin")!=null and rec.cabin.input(p,rec,event): return true
		if rec.v.car and event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode==KEY_G or event.keycode==KEY_G):
			rec.delay=0.; rec.returning=true; return true
		if rec.v.car and event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode==KEY_F or event.keycode==KEY_F) and rec.seat>0 and rec.v.seats[0]==0:
			c.request("ride_take",rec.v.key,str(rec.v.generation))
			return true
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
			c.game.pointer.input(event)
			return true
		if event.is_action_pressed("interact") or event.is_action_pressed("pause"):
			c.request("ride_park",rec.v.key,str(rec.v.generation))
			return true
		if event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
			Rider.look(p,rec,event.screen_relative); return true
		if event.is_action("pause") or event.is_action("fullscreen"): return false
		return event is InputEventKey or event is InputEventMouseButton
	if not c.actions.talking.is_empty() or c.vitals.target(p)!=null: return false
	if service.input(self,p,event): return true
	if not event.is_action_pressed("interact"): return false
	var v=nearest(p,true)
	if v==null: return false
	var why=blocked(p,v)
	if why.is_empty(): c.request("ride_mount",v.key,str(v.generation))
	else: c.message(why,2.)
	return true

func accept(id: int,epoch: int,generation: int,move: Vector2,sprint: bool,brake: bool):
	if not c.game.authority or epoch!=c.session_clock_epoch or not riders.has(id) or not move.is_finite(): return
	var rec=riders[id]
	if rec.seat!=0 or generation!=rec.v.generation: return
	rec.v.command(move,sprint,brake)

func drive(p,rec,dt: float):
	var interrupted=c.game.ui_block or c.modal_key=="handbook" or not c.game.pointer.gameplay() or not c.actions.talking.is_empty()
	var move=Vector2.ZERO
	if interrupted: rec.neutral=0.
	elif rec.v.car: move=PadMotion.car_axis(rec,rec.v.motion.speed,dt)
	else: move=PadMotion.wheel()
	var braking=interrupted or Input.is_action_pressed("jump")
	var sprint=not interrupted and Input.is_action_pressed("sprint")
	if c.game.authority: rec.v.command(move,sprint,braking); return
	timer-=dt
	# Send key edges immediately; steady input and small stick changes
	# still share the normal command cadence and host timeout.
	if timer<=0. or braking!=rec.brake or sprint!=rec.sprint or move.distance_squared_to(rec.input)>.25:
		timer=.043; rec.brake=braking; rec.input=move; rec.sprint=sprint
		c._ride_command.rpc_id(1,c.session_clock_epoch,rec.v.generation,move,sprint,braking)

func sign_receipt(v):
	if absf(v.motion.speed)>.14: return
	var data=c.model.data
	if not Round.assignment(data,v.key): return
	var info=Round.INFO[Round.kind(v.key)]
	if v.meters<info.distance or not Round.at_stop(v.key,v.frame.origin-c.ORIGIN): return
	var id=v.seats[0]
	if not c.member_tokens.has(id): return
	var pay=Round.payout(data,v.key)+(Round.CLEAN_BONUS if v.clean else 0)
	if not Accounts.credit(data,c.member_tokens[id],pay*100,info.title+" · 巡线回执"): return
	data.watch_round[v.key].paid=true
	c.model.task_completed.emit(info.title,id)
	park_record(v)
	var words="便利店的灯还亮着。\n这条路已经标在停电图上了。\n进店记得核对手电和小票。" if not v.motor else "西线能走。进站先登记。\n电源用推车运，别绑在后座上。"
	if (not v.motor and data.five_day.event!="D1-05") or (v.motor and data.five_day.event!="D2-03"):
		words="值守台收到了你的复查回执，已把通路标在值班图上。"
	preload("res://scripts/campaign/five_day_rules.gd").publish_story_sms(c.model,"watch_round/"+v.key,"社区值守",words)
	data.revision+=1
	c.sync_state()
	c.remember_members(false)
	if not c.model.save_game(): c.send_message(id,c.model.error)
	else: c.send_message(id,"%s · 回执已收，到账 ¥%d%s"%[info.title,pay,"（含平稳奖 ¥%d）"%Round.CLEAN_BONUS if v.clean else ""])

func tick(dt: float):
	if not ready():
		if not vehicles.is_empty() or is_instance_valid(service.station): reset()
		return
	if vehicles.is_empty() and not is_instance_valid(service.station): return
	if c.game.authority and not trials.leases.is_empty(): trials.update(self)
	service.update(self,dt)
	var data=c.model.data if c.game.authority else c.public
	for key in vehicles:
		var v=vehicles[key]
		if not v.car: v.freight.display(v.model,key,LoadBay.hold(data,key))
		v.locator(data.total_time)
	if c.game.authority and riders.is_empty():
		if is_instance_valid(gauge) and gauge.visible: gauge.hide()
		return
	var local_id=c.game.multiplayer.get_unique_id()
	for id in riders.keys():
		if not riders.has(id): continue
		var rec=riders[id]
		var p=c.game.players.get(id)
		if not is_instance_valid(p) or p.captured or p.downed:
			if c.game.authority: leave(id)
			continue
		if p.local and rec.seat==0: drive(p,rec,dt)
	# The host uses the same road wetness as the street shading. Reading
	# the story front also works on a dedicated host without a sky.
	var front=Weather.FRONT.get(data.five_day.event,Vector2.ZERO)
	var night=c.Household.evening(data)
	for key in vehicles:
		var v=vehicles[key]
		if v.car and v.occupied():
			v.conditions(front,night,dt)
			v.door_tick(dt)
			if v.seats[0]==0 and c.game.authority and v.parking: exits(v)
		if v.seats[0]==0: continue
		if c.game.authority:
			if not v.car:
				for id in v.seats:
					if riders.has(id) and riders[id].time<.39: v.command(Vector2.ZERO,false,true)
			v.shutter_brake=wait_for_shutter(v,dt)
			var impact=v.advance(road,dt)
			service.burn(c,v,LoadBay.ratio(c.model.data,key))
			v.display(false)
			if impact>=2.:
				c.vitals.ride_impact(v.seats,clampi(roundi(impact*.28),1,4))
			if v.rebound_left>0.: continue
			if v.car:
				if v.parking and not v.rolling(): exits(v)
				continue
			sign_receipt(v)
			if v.parking and absf(v.motion.speed)<.1:
				var seat=next_exit(v)
				if seat>=0:
					var id=v.seats[seat]
					var first=not riders[id].has("retry_exit")
					if drop(id,expired(v)) or first: c.sync_state()
		else:
			v.interpolate(dt); v.display(false)
	for id in riders:
		if not c.game.players.has(id): continue
		var p=c.game.players[id]
		Rider.place(p,riders[id],dt)
		if p.local and is_instance_valid(gauge): gauge.present(riders[id])
	if is_instance_valid(gauge) and not riders.has(local_id): gauge.hide()

func suspend():
	service.suspend()
	for v in vehicles.values():
		if v.seats[0]!=0 and v.warm!=-1:
			v.display(true); v.input_age=1.; v.warm=-1
	if is_instance_valid(gauge): gauge.hide()

func pose(e) -> bool:
	if not riders.has(e.player.peer_id): return false
	Rider.bind_body(e,riders[e.player.peer_id])
	return true
