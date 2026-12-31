extends RefCounted
const Space=preload("res://scripts/campaign/campaign_space.gd")
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const BINDINGS={"restaurant":"diner_service","spider_lure":"spider_dock","bath_storage":"five_lower_stock","fixed_alarm":"five_fixed_alarm","indoor_camera":"five_camera_console"}
var ALARM:
	get: return Space.point(c,"A02",Vector3(-12.82,1.6,-25.15))
const ALARM_RADIUS=24.0
const ALARM_DRAIN=.25
const Plan=preload("res://scripts/campaign/house_priority.gd")
var seals=preload("res://scripts/campaign/priority_seal.gd").new()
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

# The robot, alarm, cameras and kitchen supply all take a single cell. Public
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

func alarm_service() -> Dictionary:
	return night_service("alarm")

# Route to real supplies, not to another resident's share of the total.
func night_service(fault: String) -> Dictionary:
	var player=c.game.local_player
	var physical=preload("res://scripts/campaign/physical_items.gd")
	if fault=="unplugged":
		var gear=c.public.five_day.world.get("reserve",{}).get("gear",{})
		if gear.get("portable_power",false):
			return {"key":"five_lower_stock","title":"监控断电了。取出储备箱里的便携电源，再拿在手里按 E 放回接电。"}
		if is_instance_valid(player):
			var tip=physical.custody_hint(c.public,player.peer_id,"portable_power","便携电源")
			if not tip.is_empty(): return {"key":"five_lower_stock" if not physical.loose(c.public,player.peer_id,"portable_power").is_empty() else "","title":tip}
		return {"key":"five_lower_stock","title":"拿出便携电源，对准一楼卫生间的储备箱按 E 接回监控。"}
	var alarm=fault=="alarm"
	var target="five_fixed_alarm" if alarm else "pantry"
	var device="一楼警报器" if alarm else "厨房物资台"
	if cells()>0: return {"key":target,"title":"等门外安全后，到"+device+"旁按左键"+("换电池。" if alarm else "给监控补电。")}
	if box_cells()>0: return {"key":"five_lower_stock","title":"等门外安全后，到一楼卫生间的储备箱取一节电池。"}
	if is_instance_valid(player):
		if not physical.loose(c.public,player.peer_id,"battery").is_empty():
			return {"key":target,"title":"先按 E 捡回地上的电池，再去"+device+"。"}
		var hint=physical.custody_hint(c.public,player.peer_id,"battery","备用电池")
		if not hint.is_empty(): return {"key":"","title":hint}
	return {"key":"","title":("警报没电了。" if alarm else "监控断电了。")+"先关好卧室门，按 Esc 查看检查点。"}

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
	var hint="[ 左键 ] "+verb
	return {"hint":hint,"title":title,"level":level,"goal":100 if alarm else mini(100,level+50),
		"verb":verb,"cells":spare,"stored":box_cells()}

func can_swap_robot_cell() -> bool:
	var device=c.public.get("spiderbot",{})
	return not device.get("packed",true) and not device.get("destroyed",false) and device.battery<95 and cells()>0

func replace_cell(key: String) -> bool:
	if key=="spiderbot":
		if not can_swap_robot_cell(): return false
		c.request("spider","battery",key)
		return true
	if int(offer(key).get("cells",0))<1: return false
	if key=="pantry": c.request("five_backup","recharge","pantry")
	else: c.request("five_lure" if c.public.five_day.event=="D4-04" else "five_well_aid","battery","")
	return true

func press_cell(key: String) -> bool:
	if replace_cell(key): return true
	var cell=offer(key)
	if cell.is_empty(): return false
	c.message("备用电池在储备箱里。" if cell.stored>0 else "没有备用电池。",2.5,"activity")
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
	beacon=preload("res://scripts/campaign/pa_box.gd").new()
	w.root.add_child(beacon); beacon.position=ALARM; beacon.rotation.y=PI/2
	beacon.build(alarm_model)
	var box=preload("res://scripts/campaign/reserve_case.gd").new()
	w.root.add_child(box); box.position=Space.point(c,"A02",reserve.CASE_FLOOR); box.build()
	var aisle=Space.point(c,"A02",reserve.AISLE)
	# Aim at the clear plate on the right. Keep the full box available for packing.
	w.anchor("five_lower_stock","一楼卫生间 · 洗衣机旁的储备箱",box.position+Vector3(.168,box.LID,0),aisle)
	var sensor=c.targets.five_lower_stock.get_child(0)
	sensor.shape.size=Vector3(2*box.HALF_WIDTH,box.LID+.03,.406)
	sensor.position=Vector3(-.168,(.03-box.LID)*.5,0)
	# The former radio stance would put the player's feet inside the case.
	# The receiver and treatment surface stay on the real washer.
	var receiver=c.targets.pipe
	receiver.set_meta("approach",receiver.get_parent().to_local(w.root.to_global(aisle)))
	reserve.setup(w,box)
	stock=preload("res://scripts/campaign/parcel_loan_case.gd").new()
	w.root.add_child(stock)
	stock.global_transform=w.station_target("parcel_desk").global_transform.translated_local(Vector3(-.047,-.136,-.02))
	stock.build()

func restore(): seals.reset(); robot.restore(); surveillance.restore(); boarding.restore(); sack=null; stock=null; alarm_sound=null; beacon=null; alarm_model=null; last_cell=-1.

func initialize(event: String):
	if event!="D4-02": return
	c.model.data.five_day.world["preparation"]={"stock_received":false,"ordered_cameras":0,"installed":[],"alarm_tested":false,"alarm_energy":100.0,"alarm_seconds":0.0,"alarm_on":false,"fetch_returned":false,"lure_tested":false}
	c.model.record_activity("社区现货通知","去驿站免费领设备，备用电池补到四节，维修材料补到六组。还可以买面包和水，钱不够能赊账。",0)

func rooms() -> Array:
	var result=[]
	for id in c.game.players:
		var room=int(c.Layout.assignment(c,int(id)).room)
		if room not in result: result.append(room)
	result.sort(); return result

func robot_home(device: Dictionary) -> bool:
	return device.get("owned",false) and device.paired and not device.packed and is_instance_valid(c.spiderbot.actor) and c.spiderbot.actor.position.distance_to(robot.DOCK)<=.85

# The sleep rule still accepts a returned, sufficiently charged robot.
# Only promise an increase in charge when it actually touches the contacts.
func robot_step(view: Dictionary,peer: int=0) -> Dictionary:
	var device=view.spiderbot
	if not device.get("owned",false):
		return {"key":"parcel_desk","title":"先去驿站领取机器狗。","short":"到驿站领取"}
	if device.packed or not device.paired:
		if device.get("inventory_holder","")=="ground":
			return {"key":"spider_dock","title":"先按 E 捡回地上的机器狗，再放上车库充电座。","short":"先捡回机器狗"}
		var holder=device.get("inventory_holder","")
		var members=view.get("physical_items",{}).get("members",{})
		if peer>0 and members.has(str(peer)) and not holder.is_empty() and holder!=members[str(peer)]:
			return {"key":"spider_dock","title":"机器狗在队友的背包里，请队友拿出来放上车库充电座。","short":"请队友放上充电座"}
		return {"key":"spider_dock","title":"从背包拿出机器狗，对准车库充电座按 E 放下。","short":"放上车库充电座"}
	if view.five_day.world.get("preparation",{}).get("bot_alarm",false):
		return {"key":"","phone":"spiderbot","title":"按 Tab 打开机器狗遥控，按 R 关闭鸣笛。","short":"遥控时按 R 停止鸣笛"}
	if not robot_home(device):
		if float(device.battery)<=0:
			return {"key":"spiderbot","title":"机器狗没电了。到机身旁按 E 收起，放回车库充电座。","short":"收回机器狗充电"}
		return {"key":"spider_dock","phone":"spiderbot","title":"按 Tab 遥控机器狗，开回车库充电座。","short":"把机器狗开回车库"}
	if float(device.battery)>=Plan.MIN_ROBOT: return {}
	var charge=floori(device.battery)
	var goal=int(Plan.MIN_ROBOT)
	if not c.phone_power.chargers_powered(view):
		return {"key":"pantry","title":c.phone_power.outage_hint(view)+"。也可以靠近机器狗按左键换电池。","short":"充电座断电 · 去厨房"}
	if not c.spiderbot.dock_contact(device):
		return {"key":"spider_dock","title":"机器狗 %d%%，没接上电。按 E 收起再放回底座，充到 %d%%。"%[charge,goal],"short":"对准充电座 · %d%%"%charge}
	return {"key":"spider_dock","title":"机器狗正在充电，当前 %d%%，至少要充到 %d%%。"%[charge,goal],"short":"充电中 · %d%% / %d%%"%[charge,goal]}

func stock_full(view: Dictionary) -> bool:
	return view.five_day.world.get("preparation",{}).get("priority","")=="store" and reserve.amount(view)>reserve.CAPACITY-2*Plan.RATIONS

func open_entrances(view: Dictionary) -> Array:
	var pending=[]
	var flags=view.get("flags",{})
	for door in w.reinforcement.Workflow.DOOR_KEYS:
		# The target changes a frame before a leaf or shutter starts moving.
		if flags.get(w.reinforcement.DOORS[door]+"_open",false) or w.reinforcement.opening(door)>.025:
			pending.append(door)
	return pending

# Resolve a bed pin on demand. Never turn a prerequisite into a new pin:
# the next door or the player's own bed takes over as soon as it is clear.
func bedtime_step(view: Dictionary,peer: int=0) -> Dictionary:
	# After the chase the robot is gone. Only the house must be secured again.
	if view.five_day.event=="D4-04": return quiet_house_step(view)
	var step=robot_step(view,peer)
	if not step.is_empty(): return step
	if stock_full(view):
		return {"key":"five_lower_stock","title":"给储备箱腾出四格放面包和水，或对准箱子按 R 取消加强。"}
	# A new room after a late join can invalidate the cameras without
	# invalidating a well-stocked box. Follow the same real sockets as before.
	if not view.five_day.done.has("cameras"):
		for site in surveillance.required():
			if view.cameras.has(site): continue
			if not view.five_day.done.has("pickup"): return {"key":"parcel_desk","title":"先去驿站补领摄像头。"}
			return {"key":"five_camera_console","title":"打开手机「家庭」，补装"+str(surveillance.SITES[site][3])+"摄像头。"}
	var warning=surveillance.power_warning(view.five_day.world.get("preparation",{}),view.cameras.size())
	if not warning.is_empty(): return {"key":"pantry","title":warning}
	return quiet_house_step(view)

func quiet_house_step(view: Dictionary) -> Dictionary:
	var entrances=open_entrances(view)
	if not entrances.is_empty():
		var door=entrances[0]
		return {"key":"five_frame_"+door,"title":"先"+w.reinforcement.Workflow.CLOSE[door]+"。"}
	var bedroom=sleep.bedroom_blocker(view)
	if not bedroom.is_empty(): return {"key":"bed","title":bedroom}
	return {}

func bedtime_blocker(view: Dictionary,peer: int=0) -> String:
	return bedtime_step(view,peer).get("title","")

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
	if task=="alarm" and float(c.model.data.five_day.world.preparation.get("alarm_seconds",0))<2.95: return "按住 E，让警报响满 3 秒。"
	if task in ["cache","rest"]:
		var preparation=c.model.data.five_day.world.preparation
		if task=="cache" and preparation.get("bot_alarm",false): return "打开机器狗遥控，按 R 关闭鸣笛。"
		for key in ["bread","water"]:
			var gap=c.game.players.size()*2-reserve.total(c.model.data,key)
			if gap>0: return "每人要留两份%s，全队还差 %d 份。"%[reserve.GOODS[key],gap]
		var storage=reserve.guard()
		if not storage.is_empty(): return storage
	if task=="rest":
		var reason=bedtime_blocker(c.model.data)
		if not reason.is_empty(): return reason
		if not sleep.ready(): return "等所有人都上了自己的床，再一起入睡。"
	var optics=surveillance.guard(task)
	return optics if not optics.is_empty() else robot.guard(task)

func effect(event: String,task: String,who: Dictionary):
	if event=="D5-04" and task=="gather":
		c.model.data.flags["five_bath_locked"]=true
		var brace=w.underground.brace.state()
		if brace.get("mode","")=="carried": brace.mode="ready"; brace.holder=0; brace.token=""
	if event!="D4-02": return
	var f=c.model.data.five_day; var s=f.world.preparation
	if task in ["order","pickup"]:
		s.ordered_cameras=surveillance.required().size()
		f.local_order["camera_count"]=s.ordered_cameras
		f.local_order["equipment_credit"]={"spiderbot":bool(c.model.data.spiderbot.get("owned",false)),"cameras":mini(s.ordered_cameras,owned_cameras())}
	if task=="order":
		f.local_order["number"]="LOCAL-"+str(f.codes.order)
		f.local_order["description"]="巡查　机器狗一台、摄像头\n警报　自带电池的警报器、外墙喇叭\n检修　一楼储备处的检修工具箱\n门挡　前门插销、卷帘门横杆各一件\n免费补足　电池 4 节、维修材料 6 组"
	if task=="pickup":
		boarding.grant()
		Rules.Run.issue_cells(c.model.data)
		if not s.get("repair_granted",false):
			var issued=maxi(0,6-reserve.total(c.model.data,"parts"))
			c.model.data.supplies.parts=int(c.model.data.supplies.get("parts",0))+issued
			reserve.Physical.record_parts(c.model.data,c.member_tokens.get(int(who.get("id",0)),""),issued)
			s["repair_granted"]=true
		s.stock_received=true; c.model.data.spiderbot.owned=true
		w.underground.tools_line.initialize()
		# Count live required sites and available stock at handoff, including a
		# teammate arriving after reservation. Existing devices are never erased.
		c.model.data.supplies.camera=int(c.model.data.supplies.get("camera",0))+maxi(0,s.ordered_cameras-owned_cameras()); s.erase("supplement")
		c.model.data.five_day.items.fixed_alarm=true
	if task=="alarm": s.alarm_tested=true; s.alarm_on=false
	if task=="power": surveillance.connect_power()
	boarding.effect(task)

func owned_cameras() -> int:
	var count=int(c.model.data.supplies.get("camera",0))
	# Loading a camera debits the bag and supplies. A loose camera, a
	# delivery in flight or a parked pannier is not a missing loan.
	count+=preload("res://scripts/campaign/fleet_load.gd").stock(c.model.data,"camera")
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
	if f.event=="D4-04": reserve.refresh()
	if f.event in sleep.NIGHTS and f.event!="D4-02": sleep.tick()
	if f.event!="D4-02": return
	if f.done.has("windows") and not boarding.guard("windows").is_empty(): f.done.erase("windows")
	if f.done.has("lure") and not robot.completed(f.world.preparation): f.done.erase("lure")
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
	seals.sync(self)
	if f.event=="D4-02" and f.done.has("route") and not f.failed:
		if not is_instance_valid(sack):
			sack=preload("res://scripts/campaign/bakery_sack.gd").new()
			w.root.add_child(sack)
			sack.setup(c)
		sack.sync(c)
	elif is_instance_valid(sack):
		sack.queue_free()
		sack=null
	# The three-second test runs on the mounted unit. Waiting for its
	# receipt here made the live test both dark and silent.
	var testing=f.event=="D4-02" and s.get("alarm_on",false)
	var installed=testing or bool(s.get("alarm_tested",false))
	var powered=installed and bool(s.get("alarm_on",false)) and float(s.get("alarm_energy",0))>0
	alarm_sound.volume_db=-9. if f.event=="D4-04" and s.get("priority","")=="siren" else -13.
	if is_instance_valid(alarm_model): alarm_model.present(installed,powered,float(c.public.total_time))
	var energy=float(s.get("alarm_energy",-1))
	if last_cell>=0. and energy>last_cell+1. and installed:
		c.game.sound.spatial("switch",beacon.global_position,-14.)
	last_cell=energy
	beacon.visible=s.get("stock_received",false)
	if beacon.visible:
		var remote=f.world.get("well_aid",{}).get("alarm_on",false)
		beacon.display(installed,remote,float(s.get("alarm_energy",100)),float(c.public.total_time))
	if powered:
		if not alarm_sound.playing: alarm_sound.play()
	elif alarm_sound.playing: alarm_sound.stop()
	stock.show_order(f.get("local_order",{}),int(s.get("supplement",0)))

func dialogue(task: String) -> String:
	match task:
		"route": return "社区值班员：早上的三名来人已经离开。正门还关着，走南边的人行门。只去饭店、便利店和驿站，天黑关门前回来。驿站现货今天能拿，外地的货明早才到。"
		"food","water": return str(c.model.data.five_day.counter_sale.text)
		"order": return "驿站取件码　"+str(c.model.data.five_day.local_order.number)
		"pickup":
			if c.game.players.size()>1: return "驿站员：先在门口雨棚下装好摄像头。打开手机「家庭」，点空位就能找到其他安装点。工具箱在车库西侧。"
			return "驿站员：回家把木帘拉好。今晚只能加强一处，睡前按 R 就能改选。工具箱在车库西侧。"
		"alarm": return "楼下的警报器测试通过。它自带电池，停电也能用。"
	return ""
