extends RefCounted
## Present the same physical records on the selector, vehicle plate and
## live camera. Every actionable decision is checked again by the host.
const Round=preload("res://scripts/campaign/watch_round.gd")
const Drive=Round.Power
const Cargo=preload("res://scripts/campaign/fleet_load.gd")
const Freight=preload("res://scripts/campaign/fleet_logistics.gd")
const Flight=preload("res://scripts/campaign/drone_power.gd")
const Items=preload("res://scripts/campaign/item_catalog.gd")
const NAMES={"drone":"无人机","spiderbot":"机器狗","motorcycle":"摩托车","board":"平衡车","car":"汽车"}
const ICONS={"drone":"quad","spiderbot":"spiderbot","motorcycle":"motorcycle","board":"board","car":"car"}
const BOT="spiderbot"

static func keys(data: Dictionary,model: String) -> Array:
	if model not in Round.KEYS and model!="car": return [model]
	var fleet=[]
	for key in data.get("watch_round",{}):
		if Cargo.kind(key)!=model: continue
		if model=="car" and Round.Cars.path_for(Round.kind(key)).is_empty(): continue
		fleet.append(key)
	return fleet

static func selected(data: Dictionary,choices: Dictionary,model: String) -> String:
	var fleet=keys(data,model)
	if fleet.is_empty(): return ""
	return choices[model] if choices.get(model) in fleet else fleet.front()

static func levels(c,mine: String,choices: Dictionary) -> Dictionary:
	var data=c.public
	var values={}
	var drone=Flight.selected(data.physical_items,mine)
	values.drone=-1 if drone.is_empty() else Flight.percent(drone.charge)
	var dog=data.get(BOT,{})
	values.spiderbot=-2 if dog.get("destroyed",false) else Drive.percent(dog.battery) if dog.get("owned",not dog.is_empty()) else -1
	for model in Round.KEYS+["car"]:
		var key=selected(data,choices,model)
		var v=c.rides.vehicles.get(key)
		var level=c.rides.service.level(c,v) if v else Drive.level(data.watch_round[key],model!="board",key) if key!="" else -1.
		values[model]=Drive.percent(level) if level>=0. else -1
	return values

static func bearing(offset: Vector3) -> String:
	if offset.length()<2.4: return "身边"
	var i=posmod(roundi(atan2(offset.x,-offset.z)/(.25*PI)),8)
	return ["北","东北","东","东南","南","西南","西","西北"][i]

static func inspect(c,model: String,choices: Dictionary,in_lens: bool) -> Dictionary:
	var data=c.public
	var key=selected(data,choices,model)
	var info={
		"key":key,"model":model,"name":NAMES[model],"units":keys(data,model),
		"status":"尚未配备","caption":"","remark":"","energy":-1.,"remaining":"","link":false,
		"distance":-1.,"direction":"","speed":0.,"owned":false,"warning":false,"rows":[],
		"actions":[],"drive":null,"locked":"","near":false,"manifest":{},"mass":0,
		"coatable":false,"paint":{},"can_store":false
	}
	if model==BOT: robot(c,info)
	else: road(c,info,in_lens)
	var p=c.game.local_player
	if info.owned:
		info.rows=Cargo.hold(data,key)
		info.manifest=Cargo.manifest(info.rows)
		info.mass=Cargo.weight(info.rows)
		info.locked=Freight.lock(c,key,data)
		if info.locked=="" and is_instance_valid(p) and not c.rides.riders.has(p.peer_id): info.near=Freight.nearby(c,key,p)
		if model==BOT and data.five_day.get("world",{}).get("preparation",{}).get("cargo",false):
			info.manifest={"battery":1}; info.mass=Cargo.GRAMS.battery
		info.warning=info.energy>=0. and info.energy<=Drive.WARNING
	elif int(data.day)<5:
		info.actions.append(["FleetStore","shop","社区用车" if model=="car" else "前往商城","store",true])
	else: info.caption="街区服务已结束"
	return info

static func range_to(c,info: Dictionary,at: Vector3):
	var offset=at-c.game.local_player.global_position
	info.distance=offset.length()
	info.direction=bearing(offset)

static func robot(c,info: Dictionary):
	var state=c.public.spiderbot
	info.owned=state.get("owned",true)
	if not info.owned:
		info.caption="检修、运货与图传  ·  在车库充电座部署"; return
	info.energy=state.battery
	var actions=info.actions
	var bot=c.spiderbot
	if state.get("destroyed",false):
		info.status="图传故障"; info.caption="设备已损毁  ·  保留最后坐标与任务记录"
		info.energy=state.last_record.battery
		actions.append(["RobotRecord","camera","失联记录","monitor",true])
		return
	if state.packed or not state.paired or not is_instance_valid(bot.actor):
		info.status="已收起" if state.packed else "未配对"
		info.caption="从背包拿出机器狗，面向车库充电座按 E 部署"
		if state.get("inventory_holder","")=="ground": info.caption="机器狗已放在地上，靠近按 E 拾取后再部署"
		actions.append(["RobotBag","pack","打开背包","bag",true])
		return
	range_to(c,info,bot.actor.global_position)
	var docked=bot.dock_contact(state)
	var recovery=bot.recall_mode(c.public)
	info.link=bot.local_link() and state.battery>0.
	info.speed=state.speed
	info.status="已充满" if docked and state.battery>=100. else "充电中" if docked else "电量耗尽" if state.battery<=0. else "协同操控" if state.get("inputs",{}).size()>1 else "操控中" if state.operator!=0 else "待命"
	info.caption="车库充电座  ·  "+("电量已满" if state.battery>=100. else Flight.clock(ceili((100.-state.battery)/bot.DOCK_RATE))+" 后充满") if docked else "直连图传  ·  60 m 内可接入"
	if docked and not c.phone_power.chargers_powered(c.public):
		info.status="已停靠"; info.caption=c.phone_power.outage_hint(c.public)
	elif state.battery<=0. and not docked:
		info.caption="召回至充电座，或靠近机身更换电池" if recovery=="direct" else "确认安全后，靠近机身按 Q 换电池"
	elif not info.link and state.battery>0.: info.caption="检查 Wi-Fi，并靠近到机器狗 60 m 内"
	if not state.get("inputs",{}).is_empty():
		var crew=[]
		for id in state.inputs: crew.append(c.social.player_name(int(id)))
		info.remark="操控  ·  "+"、".join(crew).left(22)
	else: info.remark="照明"+("已开启" if state.lamp and state.battery>0. else "已关闭")
	actions.append(["RobotView","camera","查看画面","monitor",false])
	if state.battery>0.: actions.append(["RobotConnect","manual","接入操控","connect",true])
	if not docked and recovery=="direct":
		actions.append(["RobotRecall","rth","召回","robot_recall",state.battery<=0.])
	elif not docked and recovery=="course" and info.link:
		var f=c.public.five_day
		var route=c.five_day.preparation.robot
		if f.done.has("power") and route.can_return(f.world.preparation,bot.actor):
			actions.append(["RobotRecall","rth","沿线回充","robot_recall",false])
		else: info.caption="演练中  ·  接入图传，按路线完成当前操作"
	if state.battery<95. and info.distance<2.4: actions.append(["RobotCell","cell","换电","cell",false])

static func road(c,info: Dictionary,in_lens: bool):
	var key=info.key
	var car=info.model=="car"
	var motor=car or info.model=="motorcycle"
	var data=c.public
	var id=c.game.multiplayer.get_unique_id()
	var actions=info.actions
	info.caption="双座出行  ·  加油站 02 岛补油" if motor else "单人骑行  ·  101 车库无线充电"
	if car: info.caption="在社区用车免费借车，登记后可在这里切换、调车和查看实时画面"
	if key=="": return
	info.owned=true
	if car: info.name=Round.label(key)
	else: info.name+=" #"+(key.get_slice("_",1) if "_" in key else "1")
	var manage=c.rides.local_manager(key)
	var code=Round.kind(key)
	info.paint=data.watch_round[key].get("paint",{})
	var v=c.rides.vehicles.get(key)
	info.drive=v
	info.energy=c.rides.service.level(c,v) if v else Drive.level(data.watch_round[key],motor,key)
	info.remaining="约 %d m"%Drive.remaining(info.energy,motor,key)
	if not Round.available(data,key):
		info.status="已入库"; info.caption="街区用车服务已结束"; return
	info.coatable=manage and code not in Round.Cars.DUTY and not in_lens and not c.rides.riders.has(id)
	if not v:
		info.status="已入库"; info.caption="调出至 101 西侧，满位时停在西门内" if car else "召回至 101 车库"+("前" if motor else "内的无线充电位")
		if manage:
			if motor and info.energy<=0.: actions.append(["RideTow","fuel","拖至油站","tow",true])
			actions.append(["RideRecall","rth","调出","recall",info.energy>0.])
		else: info.caption="请车主调出车辆"
		return
	range_to(c,info,v.frame.origin)
	info.link=c.phone_power.voice_online() and (v.motor or info.energy>0.)
	info.speed=absf(v.motion.speed)
	var service=c.rides.service
	var bed=service.charging_bay(c.rides,v)
	var docked=bed>=0
	var driver=v.seats[0]
	var mine=id in v.seats
	var busy=service.busy(key)
	var empty=not busy and not v.occupied() and not v.rolling()
	info.coatable=info.coatable and empty
	info.can_store=car and manage and empty and not in_lens and not c.rides.riders.has(id)
	info.status="停放中"
	info.caption="到加油站 02 岛东侧停车，下车后对准油箱按住 R" if motor else "在 101 车库充电位旁下车，平衡车会自动靠正充电"
	if busy:
		info.status="归枪中" if service.session.returning else "接枪中" if service.session.progress<1. else "加油中"
		info.caption="02 岛  ·  "+c.social.player_name(service.session.actor)+" 正在操作油枪"
	elif v.occupied():
		info.status="正在靠停" if v.parking else "行驶中" if v.rolling() else "已上车"
		info.caption="驾驶  "+c.social.player_name(driver).left(12) if driver else "驾驶席空闲"
		if car: info.caption+="   ·   %d / %d 座"%[v.seats.size()-v.seats.count(0),v.seats.size()]
		elif motor and v.seats[1]!=0: info.caption+="     后座  "+c.social.player_name(v.seats[1]).left(12)
	elif docked:
		var rate=Drive.rate(c.phone_power,data)
		info.status="电量已满" if info.energy>=100. else "充电位停电" if rate<=0. else "无线充电中"
		info.caption="101 车库  ·  %02d 号无线充电位"%(bed+1)
		if rate>0. and info.energy<100.: info.caption+="  ·  "+Flight.clock(ceili((100.-info.energy)/rate))+" 后充满"
		if not data.flags.get("garage_front_open",false): info.caption+="  ·  "+c.rides.shutter_hint()
	elif motor and service.in_lane(c,v):
		info.status="加油站 02 岛"
		info.caption="油箱已满" if info.energy>=100. else "站到油箱旁，对准油箱按住 R 加油，松开即停"
	elif info.energy<=0.:
		info.status="油量耗尽" if motor else "电量耗尽"
		info.caption="拖至加油站 02 岛，需亲自前往加油" if motor else "召回至 101 车库无线充电位"
	if car and empty and info.energy>0. and not service.in_lane(c,v):
		var label="我的车" if data.watch_round[key].get("private",false) and manage else "队友的车" if not manage else "执勤公车" if code in Round.Cars.DUTY else "小队用车"
		info.caption="%s    ·    %s    ·    %d 座    ·    02 岛右后侧补油"%[label,Round.Cars.MODELS[code].line,v.seats.size()]
	if mine: actions.append(["RidePark","down","下车","park",true])
	elif not c.rides.riders.has(id) and c.rides.nearest(c.game.local_player)==v and c.rides.blocked(c.game.local_player,v)=="":
		actions.append(["RideMount","road","同乘" if car and driver else "坐后座" if driver else "上车","mount",true])
	var needs_tow=motor and info.energy<=0. and not service.in_lane(c,v)
	if not in_lens: actions.append(["RideView","camera","查看画面","view",actions.is_empty() and info.link and not needs_tow])
	if empty:
		if manage:
			if needs_tow: actions.append(["RideTow","fuel","拖至油站","tow",true])
			actions.append(["RideRecall","rth","召回","recall",not in_lens and not info.link and not needs_tow])
		if motor or info.energy>0.:
			actions.append(["RideFind","lamp","停止闪灯" if v.locate_until>data.total_time else "闪灯寻车","locate",false])
