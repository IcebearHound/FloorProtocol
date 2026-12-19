extends RefCounted
const Space=preload("res://scripts/campaign/campaign_space.gd")
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const BINDINGS={"restaurant":"diner_service","spider_lure":"spider_dock","bath_storage":"five_lower_stock","fixed_alarm":"five_fixed_alarm","indoor_camera":"five_camera_console"}
var ALARM:
	get: return Space.point(c,"A02",Vector3(-12.82,1.6,-25.15))
const ALARM_RADIUS=24.0
const ALARM_DRAIN=.25
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
	set(value): _world=weakref(value)
var c
var sack
var stock: Node3D
var robot=preload("res://scripts/campaign/five_day_robot_practice.gd").new()
var surveillance=preload("res://scripts/campaign/five_day_surveillance.gd").new()
var boarding=preload("res://scripts/campaign/five_day_boarding.gd").new()
var reserve=preload("res://scripts/campaign/five_day_reserve.gd").new()
var sleep=preload("res://scripts/campaign/five_day_sleep.gd").new()
var alarm_sound: AudioStreamPlayer3D
var beacon
var alarm_model: Node3D
var last_cell=-1.

# The alarm, cameras and kitchen supply all take a single cell. Public
# totals include the other residents: only the person here can spend one.
func cells() -> int:
	var view=c.public
	var total=int(view.get("supplies",{}).get("battery",0))
	if total<=0 or not view.has("physical_items"): return total
	if not is_instance_valid(c.game.local_player): return 0
	var gear=view.physical_items
	var tag=gear.members.get(str(c.game.local_player.peer_id),"")
	return mini(total,int(gear.bags.get(tag,{}).get("battery",0)))

func box_cells() -> int:
	return int(c.public.five_day.world.get("reserve",{}).get("goods",{}).get("battery",0))

static func low_alarm(s: Dictionary) -> bool:
	return float(s.get("alarm_energy",0))<=50.

static func low_backup(s: Dictionary) -> bool:
	return s.get("backup_connected",false) and float(s.get("backup_seconds",0))<=1000.

func offer(key: String) -> Dictionary:
	if key not in ["five_fixed_alarm","pantry"]: return {}
	var f=c.public.five_day
	var s=f.world.get("preparation",{})
	var alarm=key=="five_fixed_alarm"
	if alarm:
		if f.event not in ["D4-04","D5-03"] or not f.items.get("fixed_alarm",false) or not low_alarm(s): return {}
	elif not low_backup(s): return {}
	var charge=float(s.get("alarm_energy",0)) if alarm else float(s.get("backup_seconds",0))/12.
	var level=clampi(ceili(charge) if alarm else floori(charge),0,100)
	var spare=cells()
	var title=("共用警报" if f.event=="D5-03" else "固定警报") if alarm else "监控备用"
	var verb="换电池" if alarm else "补电"
	var hint=title+"  %d%%"%level
	if spare>0: hint+="  [ F ] "+verb+" · 电池 ×1"
	return {"hint":hint,"title":title,"level":level,"goal":100 if alarm else mini(100,level+50),
		"verb":verb,"cells":spare,"stored":box_cells()}

func replace_cell(key: String) -> bool:
	if int(offer(key).get("cells",0))<1: return false
	if key=="pantry": c.request("five_backup","recharge","pantry")
	else: c.request("five_lure" if c.public.five_day.event=="D4-04" else "five_well_aid","battery","")
	return true

func setup(world):
	w=world; c=w.c
	sleep.setup(w)
	robot.setup(w)
	surveillance.setup(w)
	boarding.setup(w)
	w.anchor("five_fixed_alarm","固定警报 · 独立电池",ALARM,Space.point(c,"A02",Vector3(-11.95,.57,-24.8)))
	alarm_model=w.Assets.instantiate("fixed_alarm"); w.root.add_child(alarm_model); alarm_model.name="FixedAlarmBeacon"; alarm_model.position=ALARM-Vector3.UP*.105
	alarm_model.fit_floor_stand(1.6-.105-.57)
	alarm_sound=AudioStreamPlayer3D.new(); w.root.add_child(alarm_sound); alarm_sound.position=ALARM; alarm_sound.stream=load("res://assets/audio/bell.wav"); alarm_sound.max_distance=ALARM_RADIUS; alarm_sound.unit_size=7; alarm_sound.volume_db=-13; alarm_sound.bus="SFX"
	beacon=preload("res://scripts/campaign/field_hardware.gd").new()
	w.root.add_child(beacon); beacon.position=ALARM; beacon.rotation.y=PI/2
	# Keep the battery and mounting post in the room before the lamp
	# is raised. Both poses use the same floor contact and stem.
	var post=Node3D.new()
	post.name="EmptyStand"
	beacon.add_child(post)
	post.position.y=-.105
	for part in ["StandStem","StandFoot"]: post.add_child(alarm_model.get_node(part).duplicate())
	beacon.plate(beacon,Vector3(0,-.2,0),Vector3(.28,.19,.19),beacon.CAST)
	beacon.plate(beacon,Vector3(0,-.102,0),Vector3(.29,.018,.2),beacon.TRIM)
	beacon.plate(beacon,Vector3(0,-.292,0),Vector3(.29,.018,.2),beacon.INK)
	beacon.plate(beacon,Vector3(0,-.17,.096),Vector3(.132,.051,.003),beacon.TEAL)
	for side in [-1,1]:
		for n in 4: beacon.plate(beacon,Vector3(.098*side,-.156-n*.012,.098),Vector3(.045,.006,.006),beacon.INK)
		beacon.plate(beacon,Vector3(.132*side,-.124,.097),Vector3(.01,.01,.005),beacon.GOLD)
	beacon.print_on(beacon,Vector3(0,-.17,.098),"外  放",.035)
	beacon.plate(beacon,Vector3(0,-.235,.097),Vector3(.22,.036,.01),beacon.INK)
	for i in 5:
		var bar=beacon.plate(beacon,Vector3(-.08+i*.04,-.235,.107),Vector3(.031,.024,.012),beacon.GREEN)
		beacon.lit(bar,beacon.GREEN); bar.name="Cell"+str(i)
	beacon.light(beacon,Vector3(.08,.27,.35),Color("ffd698"),.48,1.2)
	var box=preload("res://scripts/campaign/reserve_case.gd").new()
	w.root.add_child(box); box.position=Space.point(c,"A02",Vector3(-11.74,.477,-28.73)); box.build()
	w.anchor("five_lower_stock","一楼卫生间 · 应急储备",box.position+Vector3(.08,.53,0),Space.point(c,"A02",Vector3(-11.95,.57,-28.5)))
	c.targets.five_lower_stock.get_child(0).shape.size=Vector3(.57,.27,.36)
	reserve.setup(w,box)
	stock=preload("res://scripts/campaign/parcel_loan_case.gd").new()
	w.root.add_child(stock)
	stock.global_transform=w.station_target("parcel_desk").global_transform.translated_local(Vector3(-.047,-.136,-.02))
	stock.build()

func restore(): robot.restore(); surveillance.restore(); boarding.restore(); sack=null; stock=null; alarm_sound=null; beacon=null; alarm_model=null; last_cell=-1.

func initialize(event: String):
	if event!="D4-02": return
	c.model.data.five_day.world["preparation"]={"stock_received":false,"ordered_cameras":0,"installed":[],"alarm_tested":false,"alarm_energy":100.0,"alarm_seconds":0.0,"alarm_on":false,"fetch_returned":false,"lure_tested":false}
	c.model.record_activity("社区现货通知","饭店卖面包，便利店有水。只买缺的，钱不够可以赊账。手机预约后到驿站借设备，随包免费补齐四节电池和六组维修件。",0)

func rooms() -> Array:
	var result=[]
	for id in c.game.players:
		var room=int(c.Layout.assignment(c,int(id)).room)
		if room not in result: result.append(room)
	result.sort(); return result

func guard(event: String,task: String,_who: Dictionary) -> String:
	if event=="D5-04" and task in ["cache","bar","gather"]:
		var why=reserve.guard()
		if not why.is_empty(): return why
		if task=="gather":
			for p in c.game.players.values():
				if p.downed or p.hidden or p.traversing or not c.Layout.in_bathroom(c,p.global_position): return "等所有队员进入一楼卫生间。"
			if c.model.flag("bath_door_open") or absf(c.door_pivot("bath_door").rotation.y)>.03: return "关好卫生间内门，再落锁。"
		return ""
	if event!="D4-02": return ""
	var protection=boarding.guard(task)
	if not protection.is_empty(): return protection
	if task=="pickup" and c.model.data.five_day.local_order.get("fulfillment","")!="community_stock": return "这是社区当天现货领取点，请先在手机中预约本地应急设备。"
	if task=="alarm" and float(c.model.data.five_day.world.preparation.get("alarm_seconds",0))<2.95: return "按住测试键，听完警报声。"
	if task in ["cache","rest"]:
		if not c.model.data.five_day.world.preparation.get("escape_practiced",false): return "先用机器狗走通北侧诱导通道并驶回充电座，再核对储备与休息。"
		for key in ["bread","water"]:
			if reserve.total(c.model.data,key)<c.game.players.size()*2: return "队伍人数或库存已变化，请先按每人两份补足面包和饮水。"
		var storage=reserve.guard()
		if not storage.is_empty(): return storage
	if task=="rest":
		var device=c.model.data.spiderbot
		if not device.get("owned",false) or not device.paired or device.packed or float(device.battery)<80 or not is_instance_valid(c.spiderbot.actor) or c.spiderbot.actor.position.distance_to(robot.DOCK)>.85: return "睡前请把机器狗配对部署在车库充电座，充至至少80%。不要收进背包，夜间需要直接远程接入。"
		if not sleep.ready(): return "请全队回到各自分配卧室的床边，再开始入睡。"
		for room in rooms():
			if absf(c.door_pivot(w.intrusion.DOORS[int(room)]).rotation.y)>.03: return "请先合上各自卧室的房门，再入睡。"
		if 0 in rooms() and absf(c.door_pivot("bedroom_door").rotation.y)>.03: return "西卧室还有另一扇门未合实，请一起关好。"
		for door in w.reinforcement.DOORS:
			if w.reinforcement.opening(door)>.025: return "请先关好各处住宅入口，尤其演练时打开的车库卷帘。"
	var optics=surveillance.guard(task)
	return optics if not optics.is_empty() else robot.guard(task)

func effect(event: String,task: String,_who: Dictionary):
	if event=="D5-04" and task=="gather":
		c.model.data.flags["five_bath_locked"]=true
		var brace=w.underground.brace.state()
		if brace.get("mode","")=="carried": brace.mode="ready"; brace.holder=0; brace.token=""
	if event!="D4-02": return
	var f=c.model.data.five_day; var s=f.world.preparation
	if task=="order":
		s.ordered_cameras=rooms().size()+2
		f.local_order["number"]="LOCAL-"+str(f.codes.order); f.local_order["camera_count"]=s.ordered_cameras
		f.local_order["description"]="一台SpiderBot、卧室门外/车库/侧院摄像头、独立电池警报器（含服务侧外放端）、侧院导索工具箱及前门/车库可复位止挡；备用电池补至四节，维修材料免费补至六组"
		f.local_order["equipment_credit"]={"spiderbot":bool(c.model.data.spiderbot.get("owned",false)),"cameras":mini(s.ordered_cameras,owned_cameras())}
	if task=="pickup":
		f.local_order["camera_count"]=surveillance.required().size()
		f.local_order["equipment_credit"]={"spiderbot":bool(c.model.data.spiderbot.get("owned",false)),"cameras":mini(surveillance.required().size(),owned_cameras())}
		boarding.grant()
		Rules.Run.issue_cells(c.model.data)
		if not s.get("repair_granted",false):
			c.model.data.supplies.parts=int(c.model.data.supplies.get("parts",0))+maxi(0,6-reserve.total(c.model.data,"parts")); s["repair_granted"]=true
		s.stock_received=true; c.model.data.spiderbot.owned=true
		# Count live required sites and available stock at handoff, including a
		# teammate arriving after reservation. Existing devices are never erased.
		c.model.data.supplies.camera=int(c.model.data.supplies.get("camera",0))+maxi(0,surveillance.required().size()-owned_cameras()); s.erase("supplement")
		c.model.data.five_day.items.fixed_alarm=true
	if task=="alarm": s.alarm_tested=true; s.alarm_on=false
	if task=="power": surveillance.connect_power()
	boarding.effect(task)

func owned_cameras() -> int:
	var count=int(c.model.data.supplies.get("camera",0))
	for key in surveillance.required():
		if c.model.data.cameras.has(key): count+=1
	return count

func claim_work(event: String,task: String,who: Dictionary):
	# A released or unreachable worker must not retain the only work slot.
	# Keep the same hold and physical assembly; final effects still spend once.
	if event!="D4-02" or not (task=="alarm" or task.trim_prefix("board_") in boarding.TASKS) or not w: return
	var f=c.model.data.five_day; var hold=f.holds.get(task,{}); var id=int(who.get("id",0))
	var job=w.Rules.find_task(c.model.data,task)
	if f.event!=event or f.failed or job.is_empty() or not w.Rules.available(c.model.data,job): return
	var station=str(job.station)
	if id<=0 or who.get("station","")!=station or w.request_context(id,station).is_empty(): return
	if task.begins_with("board_") and not boarding.guard(task).is_empty(): return
	var primary=int(hold.get("actor",0))
	if primary<=0 or primary==id: return
	var input=w.inputs.get(primary,{})
	var live=input.get("event","")==event and input.get("task","")==task and input.get("held",false) and float(c.model.data.total_time)-float(input.get("at",-1))<=.3
	if live and not w.request_context(primary,station).is_empty(): return
	hold.actor=id; w.inputs.erase(primary)

func inputs(delta: float,validated: Dictionary):
	var f=c.model.data.five_day
	if f.event!="D4-02": return
	var s=f.world.preparation; var held=false
	for who in validated.values():
		if who.task=="alarm" and not f.done.has("alarm"): held=true
	s["alarm_on"]=held and float(s.get("alarm_energy",100))>0
	if s.alarm_on:
		s["alarm_energy"]=maxf(0,float(s.get("alarm_energy",100))-delta*ALARM_DRAIN)
		s["alarm_seconds"]=float(s.get("alarm_seconds",0))+delta

func tick(delta: float):
	var f=c.model.data.five_day
	if f.event=="D4-02" and f.done.has("pickup"): boarding.grant()
	surveillance.tick(delta)
	if f.event=="D5-04": reserve.refresh()
	if f.event=="D4-04": reserve.refresh(); sleep.tick()
	if f.event!="D4-02": return
	if f.done.has("windows") and not boarding.guard("windows").is_empty(): f.done.erase("windows")
	if f.done.has("lure") and not f.world.preparation.get("escape_practiced",false): f.done.erase("lure"); f.done.erase("cache")
	robot.tick(delta)
	Rules.Run.refresh(c.model.data,c.game.players.size())
	reserve.refresh()
	sleep.tick()

func visuals():
	surveillance.observe_visuals()
	reserve.visuals()
	robot.visuals()
	boarding.visuals()
	if c.handbook.tracked_place.begins_with("camera_") and c.handbook.tracked_place.trim_prefix("camera_") in surveillance.SITES and c.public.cameras.has(c.handbook.tracked_place.trim_prefix("camera_")): c.handbook.tracked_place=""
	if not is_instance_valid(stock): return
	var f=c.public.five_day; var s=f.world.get("preparation",{})
	surveillance.display_source(s)
	if f.event=="D4-02" and f.done.has("route") and not f.failed:
		if not is_instance_valid(sack):
			sack=preload("res://scripts/campaign/bakery_sack.gd").new()
			w.root.add_child(sack)
			sack.setup(c)
		sack.available=not f.done.has("food")
	elif is_instance_valid(sack):
		sack.queue_free()
		sack=null
	# The three-second test runs on the mounted unit. Waiting for its
	# receipt here made the live test both dark and silent.
	var testing=f.event=="D4-02" and s.get("alarm_on",false)
	var installed=testing or bool(s.get("alarm_tested",false))
	var powered=installed and bool(s.get("alarm_on",false)) and float(s.get("alarm_energy",0))>0
	if is_instance_valid(alarm_model): alarm_model.present(installed,powered,float(c.public.total_time))
	var energy=float(s.get("alarm_energy",-1))
	if last_cell>=0. and energy>last_cell+1. and installed:
		c.game.sound.spatial("switch",beacon.global_position,-14.)
	last_cell=energy
	beacon.visible=s.get("stock_received",false)
	if beacon.visible:
		beacon.get_node("EmptyStand").visible=not installed
		var remote=f.world.get("well_aid",{}).get("alarm_on",false)
		var lamp=beacon.get_child(-1)
		lamp.light_color=Color("ff572b") if remote else Color("ffd698")
		lamp.light_energy=.57+.23*sin(c.public.total_time*7.) if remote else .48
		for i in 5: beacon.get_node("Cell"+str(i)).visible=float(s.get("alarm_energy",100))>20*i
	if powered:
		if not alarm_sound.playing: alarm_sound.play()
	elif alarm_sound.playing: alarm_sound.stop()
	stock.show_order(f.get("local_order",{}),int(s.get("supplement",0)))

func dialogue(task: String) -> String:
	match task:
		"route": return "社区值班员：早上的三名来人已经离开。饭店、便利店和驿站这条有限路线可通行，办好就回家。主折叠门保持关闭，巡查已开放南侧人行门，夜间收回。现货当天自取，外地订单明早才到。"
		"food","water": return str(c.model.data.five_day.counter_sale.text)
		"order": return "驿站取件码　"+str(c.model.data.five_day.local_order.number)
		"pickup": return "驿站员：设备都在这儿，单子对一下。折叠木帘也装好了。检修工具箱在车库西侧，沿导索能送到井口。"
		"alarm": return "固定警报独立电池测试完成。停电后仍能发声，松开测试键后恢复待机。"
	return ""
