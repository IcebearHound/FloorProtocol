extends RefCounted
const PadMotion=preload("res://scripts/pad_motion.gd")
const Rules=preload("res://scripts/campaign/spiderbot_rules.gd")
const DOCK_RATE=3.0
const CAPTURE_RADIUS=.9
const BACKUP_LOAD=.2 # Same reserve draw per second as the drone pad.
const LoadBay=preload("res://scripts/campaign/fleet_load.gd")
const Case=preload("res://scripts/campaign/freight_case.gd")
var cargo_case=Case.new()
var c
var actor
var map_id=0
var model_binding: WeakRef
var viewport: SubViewport
var camera: Camera3D
var console
var input_vector=Vector3.ZERO
var received_at=0.0
var sessions={} # Host-only identity, input heartbeat and momentary actions.
var send_clock=0.0
var sent_motion=Vector3.ZERO
var window_transfer={}
var dock_visuals={}
func reset():
	cargo_case=Case.new()
	send_clock=0; sent_motion=Vector3.ZERO
	if is_instance_valid(viewport): viewport.queue_free()
	# Checkpoint retry can reset controllers while keeping the same map alive.
	# The previous robot body belongs to this controller, not to the new run.
	if is_instance_valid(actor): actor.queue_free()
	viewport=null; camera=null; actor=null; map_id=0; model_binding=null; input_vector=Vector3.ZERO; console=null; window_transfer.clear(); sessions.clear(); dock_visuals.clear()
func state() -> Dictionary: return c.public.get("spiderbot",Rules.initial())
func home() -> String:
	return str((c.model.data.spiderbot if c.game.authority else state()).get("house","HouseA"))
func dock(house: String="") -> Vector3:
	if c.Layout.active(c): return c.map.to_local(c.Layout.home_point(c,"SpiderDock",home() if house.is_empty() else house))
	return Rules.DOCK
func relay_node(key: String,house: String="") -> Node3D:
	var path="Buildings/"+(home() if house.is_empty() else house)+"/Gameplay/SpiderbotDuct/" if c.Layout.active(c) else "SpiderbotDuct/"
	var node=c.map.get_node_or_null(path.replace("SpiderbotDuct/","SpiderbotRoute/")+key)
	return node if node else c.map.get_node_or_null(path+key)
func setup(chapter):
	c=chapter
	if c.map_kind!="home" or not is_instance_valid(c.map):
		if map_id!=0: reset()
		return
	if map_id==c.map.get_instance_id() and is_instance_valid(actor):
		# The prepared map already has a robot seeded from the scratch model.
		# Adopt the real model once without rebuilding its body or reapplying a
		# saved pose during ordinary input, updates or disconnects.
		if c.game.authority and (model_binding==null or model_binding.get_ref()!=c.model):
			bind_model_pose()
		return
	reset(); map_id=c.map.get_instance_id()
	load("res://scripts/campaign/spiderbot_dock.gd").apply(c.map)
	for house in ["HouseA","HouseB"]:
		var visual=c.map.get_node_or_null("Buildings/"+house+"/Gameplay/Dock")
		if visual and visual.has_node("StatusLamp"): dock_visuals[house]=visual
	actor=load("res://scripts/campaign/spiderbot_actor.gd").new(); actor.name="SpiderBot"; c.map.add_child(actor); actor.build()
	c.targets.spiderbot=actor.area
	bind_model_pose()

func bind_model_pose():
	if c.game.authority:
		model_binding=weakref(c.model)
		if not c.model.data.has("spiderbot"): c.model.data.spiderbot=Rules.initial()
		c.model.data.spiderbot.operator=0; c.model.data.spiderbot.token=""; c.model.data.spiderbot["inputs"]={}
		var saved=c.model.data.spiderbot
		if not saved.get("destroyed",false) and c.Layout.active(c) and saved.get("layout_revision","")!=c.Layout.REVISION:
			saved.house="HouseA"; saved.layout_revision=c.Layout.REVISION
			var at=dock(); saved.position=[at.x,at.y,at.z]
			if not saved.paid: saved.checked=[]
		if not saved.get("destroyed",false) and c.map.has_meta("device_fittings_revision"):
			var gameplay=c.map.get_node("Buildings/"+home()+"/Gameplay")
			var old_dock=c.map.to_local(gameplay.to_global(gameplay.get_meta("previous_dock")))
			var saved_position=Vector3(saved.position[0],saved.position[1],saved.position[2])
			# Move parked robots with the charger; preserve robots deployed elsewhere.
			var previous_v1=c.map.to_local(gameplay.to_global(gameplay.get_meta("previous_dock_v1",gameplay.get_meta("previous_dock"))))
			var ensuite=c.map.to_local(gameplay.to_global(gameplay.get_meta("previous_ensuite_dock",gameplay.get_meta("previous_dock"))))
			if saved_position.distance_to(old_dock)<.85 or saved_position.distance_to(previous_v1)<.85 or saved_position.distance_to(ensuite)<3.0:
				var at=dock(); saved.position=[at.x,at.y,at.z]
		c.public=c.model.public_view()
	var s=state(); actor.position=Vector3(s.position[0],s.position[1],s.position[2]); actor.rotation.y=s.yaw; actor.safe=actor.global_position
	actor.velocity=Vector3.ZERO
	actor.cancel_jump()
	actor.ready_to_restore=true
	if c.game.authority and not c.model.data.spiderbot.get("destroyed",false) and c.map.has_meta("bathroom_refinement") and not c.model.data.spiderbot.get("window_route_revision",false):
		var g=c.map.get_node("Buildings/"+home()+"/Gameplay")
		var point=g.get_node("BathroomWindowRoute/Inside").global_position
		var old_vent=AABB(Vector3(point.x-.1,point.y-1.15,point.z-.55),Vector3(2.3,.85,1.1))
		if old_vent.has_point(actor.global_position):
			actor.position=dock(); actor.safe=actor.global_position
			c.model.data.spiderbot.position=[actor.position.x,actor.position.y,actor.position.z]
		c.model.data.spiderbot.window_route_revision=true; c.public=c.model.public_view()
func usable(id: int) -> bool:
	if not c.active or c.map_kind!="home" or c.paused or c.failure or not c.game.players.has(id) or not is_instance_valid(actor): return false
	var p=c.game.players[id]
	return not p.downed and not p.hidden and not p.captured and not p.lift_riding and not p.dev_flying and not p.dev_noclip and p.death_until<=c.game.state.elapsed
func controls(id: int) -> bool:
	if not usable(id) or not local_link(id): return false
	var s=c.model.data.spiderbot
	return not s.get("destroyed",false) and s.paired and not s.packed and sessions.has(id) and sessions[id].token==c.member_tokens.get(id,"!") and s.battery>0 and c.game.players[id].position.distance_to(actor.global_position)<=Rules.RANGE
func local_link(id: int=0) -> bool:
	return is_instance_valid(actor) and c.phone_power.device_link(actor.global_position,Rules.RANGE,id)
func connected(id: int) -> bool: return state().get("inputs",{}).has(str(id))
func release(id: int):
	if not c.game.authority or not c.model.data.has("spiderbot"): return
	if id==0: sessions.clear()
	else: sessions.erase(id)
	mix_inputs()
	if sessions.is_empty() and is_instance_valid(actor): actor.cancel_jump()
func mix_inputs():
	input_vector=Vector3.ZERO
	var display={}; var now=float(c.model.data.total_time)
	var had_pilot=not sessions.is_empty()
	for id in sessions.keys():
		if not controls(id) or now-float(sessions[id].at)>.75:
			sessions.erase(id); continue
		var entry=sessions[id]; var motion: Vector3=entry.motion
		input_vector+=motion
		display[str(id)]={"motion":[motion.x,motion.y,motion.z],"action":entry.action if now<float(entry.action_until) else ""}
		if entry.has("pilot"):
			if entry.pilot.get("north",false): display[str(id)].following=true
			else: display[str(id)].returning=true
	# A lost signal/heartbeat must cancel the pending jump just as an
	# explicit release does, before drive() can run it after a pause.
	if had_pilot and sessions.is_empty() and is_instance_valid(actor): actor.cancel_jump()
	input_vector=Vector3(clampf(input_vector.x,-1,1),clampf(input_vector.y,-1,1),clampf(input_vector.z,-1,1))
	var s=c.model.data.spiderbot; s["inputs"]=display
	# Retain the legacy field only as a presence indicator for old saved data.
	s.operator=0 if sessions.is_empty() else sessions.keys()[0]; s.token=""
func submit(id: int,motion: Vector3):
	if not controls(id) or not motion.is_finite() or absf(motion.x)>1 or absf(motion.y)>1 or absf(motion.z)>1: return
	if not motion.is_zero_approx():
		for entry in sessions.values(): entry.erase("pilot")
	sessions[id].motion=motion; sessions[id].at=float(c.model.data.total_time)
	received_at=sessions[id].at; mix_inputs()
func mark_action(id: int,text: String):
	if not controls(id): return
	sessions[id].action=text; sessions[id].action_until=float(c.model.data.total_time)+1.0
	mix_inputs()
static func motion_text(motion: Array) -> String:
	var labels=[]
	if motion[0]!=0: labels.append("右移" if motion[0]>0 else "左移")
	if motion[1]!=0: labels.append("后退" if motion[1]>0 else "前进")
	if motion[2]!=0: labels.append("左转" if motion[2]>0 else "右转")
	return "、".join(labels) if not labels.is_empty() else "待命"
func team_text(s: Dictionary) -> String:
	var lines=[]
	for id in c.game.players:
		var entry=s.get("inputs",{}).get(str(id),{})
		var who=str(c.game.roster.get(id,{}).get("name","队员"))
		var intent="未接入"
		if not entry.is_empty():
			intent="沿线行驶" if entry.get("following",false) else "自动回充" if entry.get("returning",false) else motion_text(entry.motion)
			if not entry.action.is_empty(): intent+=" · "+entry.action
		lines.append(who+"："+intent)
	return "\n".join(lines)
func commit(id: int,response: String,save: bool=true):
	c.model.data.revision=int(c.model.data.get("revision",0))+1; c.public=c.model.public_view(); c.sync_state()
	if save: c.model.save_game()
	if not response.is_empty(): c.send_message(id,response)
# Until the yellow battery is lifted an earlier outing can still be
# recovered. From that first pickup the drill owns the trip to the dock.
static func recall_mode(data: Dictionary) -> String:
	if int(data.day)>=5: return "closed"
	var f=data.five_day
	if f.event=="D4-04": return "night"
	if f.event=="D4-02" and not f.done.has("lure"):
		var prep=f.world.get("preparation",{})
		if prep.get("cargo",false) or int(prep.get("route_index",0))>0 or prep.get("lure_tested",false): return "course"
	return "direct"

func recall(id: int,s: Dictionary):
	if not c.aircraft.available(id) or c.life_view.sleeping: return
	if not s.paired or s.packed: c.send_message(id,"先到充电座部署机器狗。"); return
	if not c.phone_power.voice_online(id): c.send_message(id,"请先关闭飞行模式。"); return
	if s.get("window_drop_pending",false): c.send_message(id,"等机器狗落稳再召回。"); return
	for other in sessions:
		if other!=id: c.send_message(id,"队友正在控制机器狗，暂时不能召回。"); return
	if dock_contact(s): c.send_message(id,"机器狗已在充电座上。"); return
	var f=c.model.data.five_day
	var mode=recall_mode(c.model.data)
	if mode in ["night","closed"]:
		c.send_message(id,"夜间任务中，无法调回机器狗。" if mode=="night" else "街区服务已结束。"); return
	if mode=="course":
		if s.battery<=0.:
			c.send_message(id,"演练中电量耗尽 · 到机身旁按左键换电池，或按 E 收起后重新部署。"); return
		# A delivery or the practice run must traverse the real course.
		# Never warp into a checkpoint or credit a fetch from a distance.
		var route=c.five_day.preparation.robot
		var prep=f.world.get("preparation",{})
		if not f.done.has("power") or not route.can_return(prep,actor):
			c.send_message(id,"请打开机器狗的遥控画面，跟着路标走。"); return
		if not controls(id): transact(id,"connect","")
		if controls(id) and not route.returning(s):
			route.toggle_return(id,prep)
			commit(id,"正在返回充电座，请保持遥控画面开启",false)
		return
	var at=dock()
	if not dock_clear(at,at):
		c.send_message(id,"充电座被占用，腾出位置后再试。"); return
	release(0)
	actor.position=at; actor.rotation.y=-PI*.5; actor.velocity=Vector3.ZERO
	actor.safe=actor.global_position; actor.ready_to_restore=true
	s.position=[at.x,at.y,at.z]; s.speed=0.; s.yaw=actor.rotation.y
	commit(id,"机器狗已召回充电座"+(" · 货物仍在托架上" if not LoadBay.hold(c.model.data,"spiderbot").is_empty() else ""))

func dock_clear(start: Vector3,at: Vector3) -> bool:
	var gap=at-start
	if absf(gap.y)>.09 or Vector2(gap.x,gap.z).length_squared()>CAPTURE_RADIUS*CAPTURE_RADIUS: return false
	var space=c.game.get_world_3d().direct_space_state
	var test=PhysicsShapeQueryParameters3D.new()
	test.shape=actor.get_node("Chassis").shape
	test.collision_mask=11; test.exclude=[actor.get_rid()]
	# Clear the raised contact deck, but not its controller, a wall or a player.
	test.transform=Transform3D(Basis.IDENTITY,c.map.to_global(at)+Vector3.UP*.23)
	if not space.intersect_shape(test,1).is_empty(): return false
	if gap.is_zero_approx(): return true
	test.transform.origin=c.map.to_global(start)+Vector3.UP*.23
	test.motion=c.map.global_basis*gap
	return space.cast_motion(test)[0]>=1.

func release_carrier(id: int):
	var p=c.game.players[id]
	if p.inventory.equipped=="spiderbot":
		p.inventory.equipped="none"
		c.remember_member(id,false)

func deploy(s: Dictionary,station: String):
	if c.Layout.active(c):
		var house=c.Layout.house_for_key(station)
		if house!=home() and not s.paid: s.checked=[]
		s.house=house
	s.paired=true; c.model.data.flags.terminal_unlocked=true
	if not s.packed: return
	var at=dock()
	s.packed=false; actor.position=at; actor.velocity=Vector3.ZERO; actor.rotation.y=-PI/2
	actor.safe=actor.global_position; actor.ready_to_restore=true
	if c.five_day.enabled() and c.model.data.five_day.event=="D4-02":
		var practice=c.five_day.preparation.robot
		var goal=practice.ROUTE[0]
		actor.rotation.y=atan2(at.x-goal.x,at.z-goal.z)
	s.position=[at.x,at.y,at.z]; s.yaw=actor.rotation.y; s.speed=0.

func catch_drop(p,world_at: Vector3) -> bool:
	if not is_instance_valid(actor) or not usable(p.peer_id) or not window_transfer.is_empty(): return false
	var s=c.model.data.spiderbot
	if not s.get("owned",false) or not s.packed or s.get("destroyed",false) or s.inventory_holder!="ground": return false
	if not dock_clear(c.map.to_local(world_at),dock("HouseA")): return false
	if not c.targets.has("spider_dock") or not c.Reach.accessible(p,c.targets.spider_dock): return false
	s.inventory_holder=c.member_tokens[p.peer_id]
	deploy(s,"spider_dock")
	return true

func transact(id: int,value: String,station: String):
	if not c.game.authority or not is_instance_valid(actor): return
	if value=="release": release(id); commit(id,"",false); return
	if value in ["connect","jump","lamp","inspect","alarm","report","door_open","door_close"] and not local_link(id): c.send_message(id,"无法连接机器狗，请检查手机电量、Wi-Fi 开关和设备距离。"); return
	if not usable(id): return
	var s=c.model.data.spiderbot; var p=c.game.players[id]
	if value=="dock" and s.get("packed",false):
		var physical=load("res://scripts/campaign/physical_items.gd")
		if not physical.held(c,id,"spiderbot") or not physical.aimed(p,c.targets.get(station)): c.send_message(id,"先从背包拿出机器狗，对准充电座按 E 部署。"); return
	if value=="pack" and not load("res://scripts/campaign/physical_items.gd").aimed(p,c.targets.get(station)): return
	if s.get("destroyed",false): c.send_message(id,"机器狗已损毁。最后坐标与任务记录仍可查看，今夜无需取回。"); return
	if not s.get("owned",true): c.send_message(id,"尚未拥有机器狗。请在手机社区商店购买后再部署。"); return
	if value in ["window_out","window_in"]:
		transfer_at_window(id,value,station); return
	if not window_transfer.is_empty(): c.send_message(id,"机器狗正在通过窗户，请稍候。"); return
	if value in ["dock","report","pack","battery"] or value=="connect" and not station.is_empty():
		var expected="spider_dock" if value in ["dock","report"] else "spiderbot"
		if c.Layout.base_key(station)!=expected or not c.targets.has(station) or not c.Reach.accessible(p,c.targets[station]): c.send_message(id,"请到设备旁操作。"); return
		if expected=="spiderbot" and s.packed: return
		if c.Layout.active(c) and expected=="spider_dock" and not s.packed and c.Layout.house_for_key(station)!=home(): c.send_message(id,"请先收起机器狗，再换到另一栋的充电座部署。"); return
	match value:
		"recall": recall(id,s); return
		"dock":
			if s.packed: release_carrier(id)
			deploy(s,station)
			if not c.phone_power.chargers_powered(c.model.data):
				commit(id,"机器狗已部署。底座停电，无法充电。")
				return
			if c.five_day.enabled(): commit(id,""); return
			commit(id,"手机「家庭」已接入机器狗。检修窗边和室外的继电器，再带回充电座上传报告，可得 ¥160 和维修材料。"); return
		"connect":
			if not s.paired or s.packed: c.send_message(id,"先到家中的充电座配对并部署机器狗。"); return
			if s.battery<=0 or p.position.distance_to(actor.global_position)>Rules.RANGE: c.send_message(id,"设备无电或超出 60 米连接范围。"); return
			sessions[id]={"token":c.member_tokens.get(id,""),"motion":Vector3.ZERO,"at":float(c.model.data.total_time),"action":"","action_until":0.0}; mix_inputs()
			commit(id,"",false)
			if id==c.game.multiplayer.get_unique_id(): c.handbook.open("spiderbot")
			else: c._spider_open.rpc_id(id)
			return
		"pack":
			release(0); s.packed=true; s.inventory_holder=str(c.member_tokens.get(id,""))
			if c.five_day.enabled(): c.five_day.preparation.robot.packed()
			var shipped=not LoadBay.hold(c.model.data,"spiderbot").is_empty()
			commit(id,"机器狗已收起，货物已退回寄件人的背包。" if shipped else "机器狗已放入背包。回家中的充电座按 E 部署。"); return
		"battery":
			if s.battery>=95: c.send_message(id,"电量充足，保留电池。"); return
			if not c.model.spend_from("battery",1,str(c.member_tokens.get(id,""))): c.send_message(id,"背包里没有备用电池。"); return
			s.battery=minf(100,s.battery+60); commit(id,"已更换备用电池。"); return
		"report":
			if s.paid: c.send_message(id,"检修报告已结算，不会重复领奖。"); return
			if s.checked.size()!=2 or s.packed or actor.position.distance_to(dock())>.85: c.send_message(id,"先检修两处继电器，再把机器狗驶回充电座。"); return
			s.paid=true; c.model.data.funds+=160; c.model.data.supplies.parts+=1
			c.model.task_completed.emit("窗外检修报告已交付",id)
			if not c.model.data.has("wallet_log"): c.model.data.wallet_log=[]
			c.model.data.wallet_log.append({"day":c.public.day,"delta":8,"balance":c.model.data.funds,"title":"窗外检修报告"})
			if c.model.data.wallet_log.size()>100: c.model.data.wallet_log.pop_front()
			c.model.fact("spiderbot_report","物业检修回执","本栋窗边与室外继电器正常。已支付 ¥160 和维修材料。")
			commit(id,"报告已上传，到账 ¥160 与维修材料一份。"); return
		"jump":
			if controls(id):
				for entry in sessions.values(): entry.erase("pilot")
				actor.request_jump(); mark_action(id,"小跳")
		"lamp":
			if controls(id): s.lamp=not s.lamp; mark_action(id,"切换灯光"); commit(id,"",false)
		"door_open","door_close":
			# Explicit desired state: a delayed click or a second operator
			# must never reverse a door the first operator just opened.
			if not controls(id) or not c.door_nodes.has(station): return
			if c.model.flag(station+"_open")==(value=="door_open"): return
			c.door_action(id,station,false,"",true)
		"inspect":
			if not controls(id): return
			if c.five_day.enabled() and c.five_day.preparation.robot.robot_action(id,"inspect"): return
			mark_action(id,"检修")
			for key in Rules.RELAYS:
				var target=relay_node(key)
				if not target: continue
				var at=target.global_position
				if actor.global_position.distance_to(at)>.85 or not c.game.clear_line(actor.to_global(Vector3(0,.28,-.22)),at): continue
				if key in s.checked: c.send_message(id,"此处继电器已经核验。"); return
				s.checked.append(key); c.model.fact("spiderbot_"+key,"机器狗检修镜头","已现场核验"+("窗边继电器。" if key=="duct_relay" else "室外继电器。")); commit(id,"继电器已复位，检查进度 %s / 2。"%s.checked.size()); return
			c.send_message(id,"请把机器狗驶到继电器旁，E 进行检修。")
		"alarm":
			if c.five_day.enabled(): c.five_day.preparation.robot.robot_action(id,"alarm")
func viewing() -> bool: return c.active and c.modal_key=="handbook" and c.handbook.page=="spiderbot" and c.panel.visible

# E is the only action until both the latch and the moving sash are open.
# Q and C are two directions of the same transfer, never simultaneous.
func window_action(station: String) -> String:
	if c.five_day.preparation.boarding.sealed_window(c.public,station): return ""
	if not window_transfer.is_empty() or c.public.get("window_transfer_active",false): return ""
	if not c.public.flags.get(station+"_open",false): return "open"
	var s=c.public.get("spiderbot",{})
	var id=c.game.multiplayer.get_unique_id()
	if not c.Layout.active(c) or not s.get("owned",true) or s.get("destroyed",false) or not usable(id): return "close"
	if not window_open(c.public,station): return "close"
	var house=c.Layout.house_for_key(station)
	var g=c.map.get_node("Buildings/"+house+"/Gameplay")
	if not at_window(c.game.players[id],g,station): return "close"
	var route=g.get_node("BathroomWindowRoute")
	return window_direction(c.public,id,house,route.get_node("Inside").global_position,route.get_node("Outside").global_position)

func at_window(player,g,station: String) -> bool:
	var building=g.get_parent()
	return building.get_meta("upper_bathroom_bounds").has_point(building.to_local(player.global_position)) and c.Reach.accessible(player,c.targets[station])

func window_open(data: Dictionary,station: String) -> bool:
	return data.flags.get(station+"_open",false) and float(c.door_pivot(station).get_meta("opening",0))>=.95

func window_direction(data: Dictionary,id: int,house: String,inside: Vector3,outside: Vector3) -> String:
	var s=data.spiderbot
	if s.packed:
		# The inventory has one holder even though the camera is shared.
		var owner=str(s.get("inventory_holder",""))
		var token=str(data.get("physical_items",{}).get("members",{}).get(str(id),""))
		return "window_out" if owner.is_empty() or owner==token else "close"
	if house!=s.get("house","HouseA"): return "close"
	var inner=actor.global_position.distance_to(inside)
	var outer=actor.global_position.distance_to(outside)
	# After a drop the robot can still be within 1.8 m of the indoor
	# marker. Do not teleport it back up for another launch.
	if outer<inner or s.get("window_drop_pending",false):
		return "window_in" if outer<=.85 else "close"
	return "window_out" if inner<=1.8 else "close"

func transfer_at_window(id: int,value: String,station: String):
	if c.model.data.spiderbot.get("destroyed",false): return
	if not c.Layout.active(c) or c.Layout.base_key(station)!="bath_window" or not c.targets.has(station) or not window_transfer.is_empty(): return
	var p=c.game.players[id]; var house=c.Layout.house_for_key(station); var g=c.map.get_node("Buildings/"+house+"/Gameplay")
	if not at_window(p,g,station):
		c.send_message(id,"请在二楼卫生间窗前操作。"); return
	if c.five_day.preparation.boarding.sealed_window(c.model.data,station) or not window_open(c.model.data,station):
		c.send_message(id,"请先把窗户完全打开。"); return
	var s=c.model.data.spiderbot
	var route=g.get_node("BathroomWindowRoute"); var inside=route.get_node("Inside").global_position; var outside=route.get_node("Outside").global_position
	if value!=window_direction(c.model.data,id,house,inside,outside):
		c.send_message(id,"机器狗不在窗边。落到室外后，可下楼到设备旁收回。" if value=="window_in" else "请先把机器狗带到窗边，或收进背包。")
		return
	var from=inside if value=="window_out" else outside; var to=outside if value=="window_out" else inside
	var query=PhysicsShapeQueryParameters3D.new(); query.shape=actor.get_node("Chassis").shape; query.collision_mask=9; query.exclude=[actor.get_rid()]
	query.transform=Transform3D(Basis.IDENTITY,from+Vector3.UP*.205); query.motion=to-from; query.margin=.004
	var space=actor.get_world_3d().direct_space_state
	if not space.intersect_shape(query,1).is_empty() or space.cast_motion(query)[0]<.995:
		c.send_message(id,"窗前有遮挡，请让开窗扇和窗台。"); return
	if s.packed: release_carrier(id)
	release(0); s.house=house; s.paired=true; s.packed=false; s.yaw=-PI/2; s.speed=0; c.model.data.flags.terminal_unlocked=true
	actor.global_position=from; actor.rotation.y=s.yaw; actor.velocity=Vector3.ZERO; actor.ready_to_restore=false
	s.position=[actor.position.x,actor.position.y,actor.position.z]
	window_transfer={"from":from,"to":to,"time":0.0,"id":id,"pack":value=="window_in"}
	commit(id,"正在从窗户放出机器狗。" if value=="window_out" else "正在从窗边收回机器狗。",false)

func advance_window_transfer(delta: float):
	if window_transfer.is_empty(): return
	window_transfer.time=minf(.8,window_transfer.time+delta)
	actor.global_position=window_transfer.from.lerp(window_transfer.to,smoothstep(0,1,window_transfer.time/.8))
	actor.velocity=Vector3.ZERO
	var s=c.model.data.spiderbot; s.position=[actor.position.x,actor.position.y,actor.position.z]
	if window_transfer.time>=.8:
		var id=int(window_transfer.id); s.packed=window_transfer.pack; s.window_drop_pending=not s.packed
		if s.packed: s.inventory_holder=str(c.member_tokens.get(id,""))
		window_transfer.clear(); actor.safe=actor.global_position
		commit(id,"机器狗已收进背包。" if s.packed else "机器狗已从窗户放出，手机摄像头可接入操控。")
func leave():
	send_clock=0; sent_motion=Vector3.ZERO
	if is_instance_valid(console): console.feed.set_look_enabled(false)
	if is_instance_valid(viewport): viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
	if not is_instance_valid(c) or not c.active: return
	# server_disconnected tears down the GUI after ENet is already inactive.
	# Even querying its local ID then raises an error; local cleanup still runs.
	var peer=c.game.multiplayer.multiplayer_peer
	if not peer or peer.get_connection_status()!=MultiplayerPeer.CONNECTION_CONNECTED: return
	# Departure can close ENet channels before its next multiplayer poll.
	if not c.game.authority and peer is ENetMultiplayerPeer:
		if 1 not in c.game.multiplayer.get_peers(): return
		var server_peer=(peer as ENetMultiplayerPeer).get_peer(1)
		if server_peer==null or server_peer.get_state()!=ENetPacketPeer.STATE_CONNECTED: return
	if connected(c.game.multiplayer.get_unique_id()): c.request("spider","release","")
func input(event: InputEvent) -> bool:
	if not viewing() or not c.game.pointer.focused: return false
	if not event is InputEventKey or not is_instance_valid(console) or c.paused or c.failure: return false
	var key=event.physical_keycode if event.physical_keycode else event.keycode
	if key in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_LEFT,KEY_RIGHT]: return true
	if key==KEY_V and not console.dead and console.live:
		if event.pressed and not event.echo: console.toggle_detail()
		return true
	if key not in [KEY_E,KEY_F,KEY_SPACE,KEY_Q,KEY_R]: return false
	if not event.pressed or event.echo: return true
	if console.dead:
		if key==KEY_E and is_instance_valid(console.echo): console.echo.keep()
		if key==KEY_R and console.buttons.has("trace") and console.buttons.trace.is_visible_in_tree(): console.buttons.trace.pressed.emit()
		return true
	# Don't let Space also activate the last focused button.
	var available=update_controls()
	var action={KEY_Q:"release",KEY_F:"lamp",KEY_R:"alarm",KEY_E:"handoff" if available.has("handoff") else "inspect",KEY_SPACE:"jump" if available.has("jump") else "connect"}[key]
	if available.has(action): console.buttons[action].pressed.emit()
	return true

func ensure_optics():
	if not is_instance_valid(viewport):
		viewport=SubViewport.new(); viewport.name="SpiderOptics"; viewport.size=Vector2i(960,448); viewport.world_3d=c.game.get_world_3d(); viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED; c.add_child(viewport)
		viewport.use_occlusion_culling=c.game.get_viewport().use_occlusion_culling
		load("res://scripts/campaign/horror_presentation.gd").camera_fx(viewport,c.game.horror_fx)
		camera=Camera3D.new(); camera.fov=85; camera.near=.025; camera.far=140; camera.cull_mask=5; camera.environment=c.device_optical_environment(); viewport.add_child(camera)

func page(phone):
	if not is_instance_valid(actor) or not state().paired: phone.line("到家中的充电座按 E 配对机器狗。"); return
	ensure_optics()
	console=preload("res://scripts/campaign/spider_console.gd").new()
	c.panel_body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	c.panel_body.add_child(console)
	console.build(self)
	update_controls()

# Relay maintenance and the story course use the same camera-space target.
# Relay nodes are in building space; the chassis and route use map space.
func inspection_route(s: Dictionary,docked: bool) -> Dictionary:
	if s.paid: return {}
	for key in Rules.RELAYS:
		if key in s.checked: continue
		var relay=relay_node(key)
		if not is_instance_valid(relay): return {}
		var target=c.map.to_local(relay.global_position)
		return {"mode":"road","title":"窗边继电器" if key=="duct_relay" else "室外继电器",
			"target":target,"points":[target],"index":0,"checked":s.checked.size()}
	if docked: return {"mode":"home","title":"检修完成","report":true}
	var base=dock()
	return {"mode":"road","title":"返回充电座","target":base,"points":[base],"index":0,"checked":s.checked.size()}

# The control strip and the host use the same low, forward-facing reach.
# Fixed frames remain operable when their leaves have swung or rolled away.
const DOOR_RANGE=1.6
func door_target() -> String:
	var eye: Vector3=actor.global_position+Vector3.UP*.28
	var forward: Vector3=-actor.global_basis.z
	var best=INF
	var choice=""
	for key in c.door_nodes:
		var base=c.Layout.base_key(key)
		if not base.begins_with("interior_Door_") and base not in ["hall_door","home_door","bedroom_door","bath_door","garden_door_left","garden_door_right","garage_front","garage_rear"]: continue
		var target=c.targets.get(key)
		if not is_instance_valid(target) or not c.Reach.may_be_near(target,eye,DOOR_RANGE): continue
		var at: Vector3=c.Reach.nearest(target,eye)
		var offset=at-eye
		var distance=offset.length()
		if distance>DOOR_RANGE: continue
		offset.y=0.
		var facing=forward.dot(offset.normalized())
		if offset.length()>.12 and facing<.48: continue
		var score=distance+.5*(1.-facing)
		if score>=best: continue
		var ray=PhysicsRayQueryParameters3D.create(eye,at,9,[actor.get_rid()])
		var hit=actor.get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty() and hit.collider.get_meta("campaign_target","")!=key and not c.door_nodes[key].is_ancestor_of(hit.collider): continue
		choice=key; best=score
	return choice

func context_action():
	if not viewing() or not is_instance_valid(console): return
	if console.leaf.is_empty():
		c.request("spider","inspect","")
	else:
		c.request("spider","door_close" if console.closing else "door_open",console.leaf)

func update_controls() -> Dictionary:
	var available={}
	if not is_instance_valid(console) or console.dead: return available
	if viewing():
		var local=c.game.multiplayer.get_unique_id(); var s=state(); var joined=connected(local)
		if joined: available["release"]=true
		var live=usable(local) and local_link(local) and s.get("owned",true) and not s.get("destroyed",false) and s.paired and not s.packed and s.battery>0 and c.game.players[local].position.distance_to(actor.global_position)<=Rules.RANGE and window_transfer.is_empty()
		if live:
			if not joined: available["connect"]=true
			else:
				for action in ["jump","lamp","move","turn"]: available[action]=true
				var f=c.public.get("five_day",{}); var practice=f.get("world",{}).get("preparation",{})
				if c.five_day.enabled() and f.event=="D4-02":
					if f.done.has("power"):
						var route=c.five_day.preparation.robot
						if route.can_lift(practice,actor): available["inspect"]=true
						if route.alarm_available(practice,actor): available["alarm"]=true
						if route.can_return(practice,actor) or route.returning(s):
							available["inspect"]=true; available["return"]=true
				elif c.five_day.enabled() and f.event=="D4-04":
					var course=c.five_day.preparation.robot
					if course.can_follow(f) or course.following(s):
						available["inspect"]=true; available["follow"]=true
					var at_yard=course.in_yard(actor.position)
					if f.done.has("clear") and (at_yard or practice.get("bot_alarm",false) or f.done.has("handoff")): available["alarm"]=true
					if f.done.has("bot") and not f.done.has("handoff") and practice.get("alarm_on",false) and practice.get("bot_alarm",false) and at_yard: available["handoff"]=true
				else:
					for key in Rules.RELAYS:
						var target=relay_node(key)
						if target and key not in s.checked and actor.global_position.distance_to(target.global_position)<=.85 and c.game.clear_line(actor.to_global(Vector3(0,.28,-.22)),target.global_position): available["inspect"]=true
	console.leaf=""
	if available.has("move") and not available.has("handoff"):
		var leaf=door_target()
		if not leaf.is_empty():
			var opened=c.public.flags.get(leaf+"_open",false)
			# Keep E for takeover during an assisted drive. At a closed
			# door manual pilots can reopen a blocked return route.
			var pilot=c.public.spiderbot.get("inputs",{}).values().any(func(row): return row.get("returning",false) or row.get("following",false))
			if not available.has("inspect") or (not opened and not pilot):
				console.leaf=leaf; console.closing=opened
				available["inspect"]=true
	console.legends.visible=available.has("move")
	console.feed.set_look_enabled(available.has("turn") and c.game.pointer.focused and not PadMotion.active)
	for action in console.buttons:
		var button=console.buttons[action]
		button.visible=available.has(action)
		if not button.visible: continue
		var title=""
		if action=="lamp": title="关灯" if state().lamp else "开灯"
		elif action=="alarm": title="停止鸣笛" if c.public.five_day.world.get("preparation",{}).get("bot_alarm",false) else "试鸣" if c.public.five_day.event=="D4-02" else "鸣笛"
		elif action=="inspect":
			title="装载电池" if c.five_day.enabled() and c.public.five_day.event=="D4-02" else "检修"
			if not console.leaf.is_empty():
				var shutter=c.Layout.base_key(console.leaf) in ["garage_front","garage_rear"]
				title=("降下卷帘" if console.closing else "升起卷帘") if shutter else ("关门" if console.closing else "开门")
			elif available.has("follow"):
				title="手动接管" if c.five_day.preparation.robot.following(state()) else "沿线行驶"
			elif available.has("return"):
				var trip=c.public.five_day.world.preparation
				title="直接回充" if trip.get("lure_tested",false) and not c.five_day.preparation.robot.going_home(trip) else "自动回充"
				if c.five_day.preparation.robot.returning(state()): title="手动接管"
		if not title.is_empty() and title!=button.caption: button.rename_verb(title)
	return available

# Draw the robot in using its normal swept steps, preserving camera heading.
# A live stick, a jump or a scripted leg always takes priority over the pull.
func docking_motion(delta: float) -> Vector3:
	if delta<=0. or not actor.grounded() or actor.jump_buffer>0.: return Vector3.ZERO
	var at=dock()
	var gap=at-actor.position
	gap.y=0.
	if gap.length_squared()<.005*.005 or not dock_clear(actor.position,at): return Vector3.ZERO
	var local=gap.rotated(Vector3.UP,-actor.rotation.y)
	var stick=local.limit_length(actor.DRIVE_SPEED*delta)/(actor.DRIVE_SPEED*delta)
	return Vector3(stick.x,stick.z,0)

# The phone and the physical dock share one contact reading.
func dock_contact(s: Dictionary) -> bool:
	if not s.get("owned",true) or s.get("destroyed",false) or s.packed or s.speed>=.1: return false
	if c.game.authority and not actor.grounded(): return false
	var gap=actor.position-dock()
	return absf(gap.y)<.08 and Vector2(gap.x,gap.z).length_squared()<.035*.035

func charge_at_dock(s: Dictionary,delta: float):
	var delivered=minf(100.-float(s.battery),delta*DOCK_RATE)
	if delivered<=0.: return
	var data=c.model.data
	if not c.phone_power.mains(data):
		# Debit only the energy delivered, including the last partial tick.
		var prep=data.five_day.world.preparation
		var draw=minf(prep.backup_seconds,delivered*BACKUP_LOAD/DOCK_RATE)
		prep.backup_seconds-=draw
		delivered=draw*DOCK_RATE/BACKUP_LOAD
	s.battery=minf(100.,s.battery+delivered)

func update_dock_lights(s: Dictionary,docked: bool,supplied: bool):
	for house in dock_visuals:
		var visual=dock_visuals[house]
		if not is_instance_valid(visual): continue
		var charging=home()==house and docked
		var display="offline" if not supplied else "charged" if charging and s.battery>=99.99 else "charging" if charging else "standby"
		load("res://scripts/campaign/spiderbot_dock.gd").set_status(visual,display)

func tick(delta: float):
	if not is_instance_valid(c) or not c.active: return
	setup(c)
	if not is_instance_valid(actor): return
	var available=update_controls()
	var s=c.model.data.spiderbot if c.game.authority else state()
	var local=c.game.multiplayer.get_unique_id()
	if connected(local):
		if not viewing() or not c.game.pointer.focused or c.paused or c.failure: leave()
		else:
			send_clock-=delta
			# Sample before physics. A short tap or release cannot wait for
			# the next network keepalive, even on the local host.
			var vector=PadMotion.pilot()
			if available.has("turn"): vector=console.feed.advance(vector,delta)
			if vector!=sent_motion or send_clock<=0:
				sent_motion=vector; send_clock=.08
				if c.game.authority: submit(local,vector)
				else: c._spider_drive.rpc_id(1,vector)
	var supplied=c.phone_power.chargers_powered(c.model.data if c.game.authority else c.public)
	cargo_case.display(actor,"spiderbot",LoadBay.hold(c.model.data if c.game.authority else c.public,"spiderbot"))
	if s.get("destroyed",false) and c.five_day.enabled():
		update_dock_lights(s,false,supplied)
		c.five_day.lure.loss.wreck_tick(delta,s); return
	if not s.get("owned",true):
		update_dock_lights(s,false,supplied)
		actor.hide(); actor.area.collision_layer=0; actor.collision_layer=0; actor.light.hide(); return
	actor.visible=not s.packed; actor.area.collision_layer=0 if s.packed else 4; actor.collision_layer=0 if s.packed else 2; actor.light.visible=not s.packed and s.battery>0 and s.lamp
	actor.gait.lit(actor.light.visible)
	if c.game.authority:
		mix_inputs()
		if not c.paused and not c.failure and not s.packed:
			if not window_transfer.is_empty():
				advance_window_transfer(delta); return
			if actor.ready_to_restore:
				# A pre-deck parking height is not a wall collision. Keep the
				# recorded footprint and heading, then run the normal clearance test.
				var pad=dock_visuals.get(home())
				if is_instance_valid(pad) and pad.has_node("InductionBed"):
					var local_at=pad.to_local(actor.global_position)
					var level=preload("res://scripts/campaign/induction_bed.gd").DECK-.01+.0002
					if absf(local_at.x)<.352 and absf(local_at.z)<.34 and local_at.y>=-.016 and local_at.y<level:
						local_at.y=level
						actor.global_position=pad.to_global(local_at)
				# Check the robot's own capsule: a human capsule cannot fit its duct.
				var query=PhysicsShapeQueryParameters3D.new(); query.shape=actor.get_node("Chassis").shape; query.transform=Transform3D(Basis.IDENTITY,actor.global_position+Vector3.UP*.205); query.collision_mask=9
				var ground=PhysicsRayQueryParameters3D.create(actor.global_position+Vector3.UP*.2,actor.global_position-Vector3.UP*.4,9)
				var dropping=false
				if s.get("window_drop_pending",false) and c.Layout.active(c):
					var outside=c.map.get_node("Buildings/"+home()+"/Gameplay/BathroomWindowRoute/Outside").global_position
					dropping=Vector2(actor.global_position.x-outside.x,actor.global_position.z-outside.z).length()<.8 and actor.global_position.y<=outside.y+.1 and actor.global_position.y>0
				if not c.residential_space.contains(c,actor.global_position) or not c.game.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty() or (not dropping and c.game.get_world_3d().direct_space_state.intersect_ray(ground).is_empty()): actor.position=dock()
				actor.safe=actor.global_position; actor.ready_to_restore=false
			var motion=input_vector
			var piloting=false
			for id in sessions:
				var entry=sessions[id]
				if not entry.has("pilot"): continue
				piloting=true
				if motion.is_zero_approx() and c.five_day.enabled():
					motion=c.five_day.preparation.robot.assist(delta,entry,id,actor)
				else: entry.erase("pilot")
				break
			if c.five_day.enabled() and not motion.is_zero_approx():
				motion=c.five_day.preparation.robot.approach_cell(motion,actor,delta)
			if not piloting and input_vector.is_zero_approx() and not s.get("window_drop_pending",false):
				motion=docking_motion(delta)
			var before=actor.position; actor.drive(Vector2(motion.x,motion.y),motion.z,delta)
			s.speed=minf(2,Vector2(actor.position.x-before.x,actor.position.z-before.z).length()/maxf(delta,.001))
			if not c.residential_space.contains(c,actor.global_position): actor.global_position=actor.safe; actor.velocity=Vector3.ZERO; release(0)
			elif actor.grounded(): actor.safe=actor.global_position
			if supplied and dock_contact(s): charge_at_dock(s,delta)
			elif s.operator!=0 or s.speed>.01:
				var last=float(s.battery)
				var load_ratio=LoadBay.ratio(c.model.data,"spiderbot")
				var drain=.12+(.04 if s.lamp else 0.)+s.speed*(.045+.056*load_ratio)
				s.battery=maxf(0.,last-delta*drain)
				if c.five_day.enabled() and (last>20. and s.battery<=20. or last>0. and s.battery<=0.):
					var mode=recall_mode(c.model.data)
					# The night controller has its own low-power and alarm handoff.
					if mode not in ["night","closed"]:
						var help="召回充电或到机身旁换电" if mode=="direct" else "到机身旁按左键换电池"
						var note="机器狗电量耗尽 · "+help if s.battery<=0. else "机器狗电量低至 20% · 请回充或更换电池"
						for id in sessions: c.send_message(id,note)
				if s.battery<=0.: release(0)
			s.position=[actor.position.x,actor.position.y,actor.position.z]; s.yaw=actor.rotation.y
			if s.get("window_drop_pending",false) and actor.is_on_floor():
				s.window_drop_pending=false; commit(0,"",true)
	elif not s.packed:
		var dest=Vector3(s.position[0],s.position[1],s.position[2])
		var blend=1. if dest.distance_squared_to(actor.position)>4. else minf(1.,delta*15.)
		actor.position=actor.position.lerp(dest,blend); actor.rotation.y=lerp_angle(actor.rotation.y,s.yaw,blend)
		if not c.paused and not c.failure: actor.animate(delta,s.speed)
	var docked=dock_contact(s)
	update_dock_lights(s,docked,supplied)
	if is_instance_valid(viewport):
		update_controls()
		var online=local_link(local) and viewing() and s.paired and not s.packed and s.battery>0
		viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS if online else SubViewport.UPDATE_DISABLED
		if online:
			camera.environment=c.device_optical_environment()
			var pitch=-.12 if c.five_day.enabled() and c.public.five_day.event=="D4-02" else 0.
			if is_instance_valid(console): pitch+=console.feed.pitch
			camera.global_transform=actor.global_transform*Transform3D(Basis(Vector3.RIGHT,pitch),Vector3(0,.28,-.245))
		if viewing() and is_instance_valid(console) and not console.dead:
			console.steer(self,s,online,connected(local),docked,supplied)
	for house in c.Layout.HOUSES if c.Layout.active(c) else ["HouseA"]:
		for key in Rules.RELAYS:
			var relay=relay_node(key,house)
			if not relay: continue
			var indicator=relay.get_node("Indicator")
			indicator.material_override.albedo_color=Color("71b9a0") if house==home() and key in s.checked else Color("ae6941")
