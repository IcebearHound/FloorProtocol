extends RefCounted
const Space=preload("res://scripts/campaign/campaign_space.gd")
## Reuses the native authoritative SpiderBot body and control heartbeat.
var DOCK:
	get: return Space.point(c,"A02",Vector3(-15.7,.15,-23))
var FETCH:
	get: return Space.point(c,"A02",Vector3(-16.1,.17,-27.8))
var ROUTE:
	get: return [Space.point(c,"A02",Vector3(-16.5,.15,-21)),Space.point(c,"A02",Vector3(-16.5,.05,-17)),Space.point(c,"A02",Vector3(-20.8,.05,-17))]
const ALARM_RADIUS=16.0
const ALARM_DRAIN=.35
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
	set(value): _world=weakref(value)
var c
var moved=[]
var item: Node3D
var notices=[]
var sound: AudioStreamPlayer3D

func return_route() -> Array:
	var route=w.lure.AWAY.duplicate(); route.reverse(); route.append_array([ROUTE[2],ROUTE[1],ROUTE[0],DOCK]); return route

# Assistance exists only in a live operator session. It never sets a
# checkpoint: tick() observes the same physical crossings as a manual drive.
static func returning(state: Dictionary) -> bool:
	for input in state.get("inputs",{}).values():
		if input.get("returning",false): return true
	return false

func toggle_return(id: int,s: Dictionary):
	var spider=c.spiderbot
	for operator in spider.sessions:
		if spider.sessions[operator].erase("pilot"):
			spider.mix_inputs(); c.send_message(0,"已切回手动操控。"); return
	if s.get("return_index",0)>=return_route().size() and spider.actor.position.distance_to(DOCK)<.7:
		c.send_message(id,"机器狗已停靠。"); return
	if s.get("bot_alarm",false):
		c.send_message(id,"先按 R 关闭警报，再自动回充。"); return
	spider.sessions[id].pilot={"next":mini(int(s.get("return_index",0)),return_route().size()-1),"best":INF,"stall":0.0}
	spider.mix_inputs()

func assist(delta: float,entry: Dictionary,id: int,bot: Node3D) -> Vector3:
	var f=c.model.data.five_day; var s=f.world.get("preparation",{})
	if f.event!="D4-02" or not s.get("escape_practiced",false) or s.get("bot_alarm",false):
		entry.erase("pilot"); return Vector3.ZERO
	var pilot=entry.pilot; var route=return_route()
	var offset: Vector3=route[pilot.next]-bot.position; offset.y=0
	var distance=offset.length()
	if distance<.16:
		if pilot.next==route.size()-1:
			entry.erase("pilot")
			c.send_message(id,"已停靠，正在回充。")
		else:
			pilot.next+=1; pilot.best=INF; pilot.stall=0.0
		return Vector3.ZERO
	var angle=wrapf(atan2(-offset.x,-offset.z)-bot.rotation.y,-PI,PI)
	if distance<pilot.best-.035:
		pilot.best=distance; pilot.stall=0.0
	elif absf(angle)<.35:
		pilot.stall+=delta
	if pilot.stall>1.25:
		entry.erase("pilot")
		c.send_message(0,"回充路线受阻，已停车。接管后可再按 E。")
		return Vector3.ZERO
	return Vector3(0,-1.0 if absf(angle)<.12 else 0.0,clampf(angle*5.0,-1,1))

func setup(world):
	w=world; c=w.c
	var g=c.map.get_node("Buildings/HouseA/Gameplay")
	var marker=g.get_node("SpiderDock"); var previous=c.map.to_local(marker.global_position)
	for node in [marker,g.get_node("Dock"),c.targets.spider_dock]:
		moved.append({"node":node,"transform":node.transform,"approach":node.get_meta("approach") if node.has_meta("approach") else null})
		# Move all three relative to the original marker, never the already moved one.
		var offset=c.map.to_local(node.global_position)-previous
		node.global_position=c.ORIGIN+DOCK+offset
	c.targets.spider_dock.set_meta("approach",g.to_local(c.ORIGIN+DOCK+Vector3(0,.05,1)))
	if c.game.authority:
		var s=c.model.data.spiderbot; var at=Vector3(s.position[0],s.position[1],s.position[2])
		if s.packed or at.distance_to(previous)<.85:
			s.position=[DOCK.x,DOCK.y,DOCK.z]
			if is_instance_valid(c.spiderbot.actor): c.spiderbot.actor.position=DOCK; c.spiderbot.actor.safe=c.ORIGIN+DOCK
	item=w.visitors.asset("survival/Battery",.13); w.root.add_child(item); item.position=FETCH
	for row in [[FETCH+Vector3(0,.6,0),"备用电池"],[DOCK+Vector3(0,.7,0),"检修充电座"],[ROUTE[2]+Vector3(0,.65,0),"侧院警报测试位"]]:
		var label=Label3D.new(); label.font=load("res://assets/fonts/NotoSansCJKsc-Regular.otf"); label.font_size=22; label.pixel_size=.003; label.billboard=BaseMaterial3D.BILLBOARD_ENABLED; w.root.add_child(label); label.position=row[0]; label.text=row[1]; notices.append(label)
	sound=AudioStreamPlayer3D.new(); w.root.add_child(sound); sound.max_distance=ALARM_RADIUS; sound.unit_size=5; sound.volume_db=-15
	# Existing project alert chime repeats while the alarm is powered.
	sound.stream=load("res://assets/audio/bell.wav"); sound.bus="SFX"

func restore():
	for row in moved:
		if is_instance_valid(row.node):
			row.node.transform=row.transform
			if row.approach!=null: row.node.set_meta("approach",row.approach)
	moved=[]; item=null; notices=[]; sound=null

func robot_action(id: int,action: String) -> bool:
	if w.enabled() and c.model.data.five_day.event=="D4-04": return w.lure.robot_action(id,action)
	if not w.enabled() or c.model.data.five_day.event!="D4-02": return false
	var f=c.model.data.five_day; var s=f.world.preparation; var bot=c.spiderbot.actor
	if not c.spiderbot.controls(id): return true
	if not f.done.has("power"): c.send_message(id,"先接好备用供电，再按顺序完成取物与诱导演练。"); return true
	if action=="inspect":
		if s.get("escape_practiced",false): toggle_return(id,s); return true
		if s.get("lure_tested",false): c.send_message(id,"警报测试已完成。继续沿北侧五个路点，走通远距离诱导通道，再原路返回。"); return true
		if s.get("fetch_returned",false): c.send_message(id,"取物已完成。打开车库卷帘，走通侧院标记路线，再按 R 测试机载警报。"); return true
		if s.get("cargo",false): c.send_message(id,"电池已固定在机身，请驶回车库充电座。"); return true
		if bot.position.distance_to(FETCH)>.65 or not c.game.clear_line(bot.global_position+Vector3.UP*.28,c.ORIGIN+FETCH): c.send_message(id,"驶到车库深处标记的电池旁，按 E 取件。"); return true
		s["cargo"]=true; c.spiderbot.mark_action(id,"取回电池"); w.commit(); return true
	if action=="alarm":
		if not s.get("fetch_returned",false): c.send_message(id,"先完成取物并返回充电座。"); return true
		s["bot_alarm"]=not s.get("bot_alarm",false)
		c.spiderbot.mark_action(id,"切换机载警报"); c.send_message(id,"机载警报已开启。" if s.bot_alarm else "机载警报已关闭。"); w.commit(); return true
	return false

func tick(delta: float):
	var f=c.model.data.five_day
	if f.event!="D4-02": return
	var s=f.world.preparation; var robot=c.model.data.spiderbot; var bot=c.spiderbot.actor
	if not is_instance_valid(bot) or robot.packed or robot.battery<=0:
		s["bot_alarm"]=false
		if robot.packed:
			packed()
		return
	if s.get("cargo",false) and bot.position.distance_to(DOCK)<.65 and bot.grounded():
		s.cargo=false; s.fetch_returned=true; c.model.data.supplies.battery+=1
		c.send_message(0,"电池已随机器狗返回充电座并收入库存。可以驶向侧院测试警报。"); w.commit()
	if s.get("fetch_returned",false):
		var index=int(s.get("route_index",0))
		if index<ROUTE.size() and bot.position.distance_to(ROUTE[index])<.9:
			s["route_index"]=index+1; w.commit()
	if s.get("lure_tested",false):
		var index=int(s.get("escape_index",0))
		if index<w.lure.AWAY.size() and bot.position.distance_to(w.lure.AWAY[index])<.9:
			s["escape_index"]=index+1
			if index+1==w.lure.AWAY.size(): s["escape_practiced"]=true; c.send_message(0,"北侧通道已走通。松开方向键，按 E 自动回充，或手动开回车库。")
			w.commit()
	if s.get("escape_practiced",false):
		var route=return_route(); var index=int(s.get("return_index",0))
		if index<route.size() and bot.position.distance_to(route[index])<.9: s["return_index"]=index+1
	if s.get("bot_alarm",false):
		robot.battery=maxf(0,robot.battery-delta*ALARM_DRAIN)
		if in_alarm_test_area(s,bot):
			s["bot_alarm_seconds"]=float(s.get("bot_alarm_seconds",0))+delta
			if s.bot_alarm_seconds>=3 and not s.lure_tested:
					s.lure_tested=true; s.bot_alarm=false; c.send_message(0,"侧院的警报声能听见。沿北侧标记把机器狗驶到远处，再回充电座。"); w.commit()

func packed():
	if not w.enabled() or c.model.data.five_day.event!="D4-02": return
	var f=c.model.data.five_day; var s=f.world.preparation
	# Packing is recovery, not a substitute for either physical drive. Reset
	# immediately, including pack/deploy requests arriving in the same frame.
	s["cargo"]=false; s["bot_alarm"]=false
	if not f.done.has("lure"):
		s["route_index"]=0; s["bot_alarm_seconds"]=0.0; s.lure_tested=false
		s["escape_index"]=0; s["escape_practiced"]=false
		s["return_index"]=0

func guard(task: String) -> String:
	var s=c.model.data.five_day.world.preparation
	if task=="fetch" and not s.get("fetch_returned",false): return "在充电座配对部署，手机 Space 接入操控。驶到车库深处，E 取回电池，再驶回充电座。"
	if task=="lure":
		if not s.get("lure_tested",false): return "打开车库卷帘，把机器狗驶到侧院标记点，按 R 测试警报。"
		if not s.get("escape_practiced",false): return "沿北侧五个标记走通远距离诱导通道，再原路驶回充电座。"
		if int(s.get("return_index",0))<return_route().size(): return "沿已经走通的北侧通道原路返回车库，保持观察转角。"
		if c.model.data.spiderbot.packed or c.spiderbot.actor.position.distance_to(DOCK)>.85: return "把机器狗驶回充电座。"
	return ""

## Read the same side-yard gate as tick(); this is a display, not certifying
# an alarm or inhibiting a voluntary toggle outside the test position.
func in_alarm_test_area(s: Dictionary,bot: Node3D) -> bool:
	return int(s.get("route_index",0))==ROUTE.size() and bot.position.distance_to(ROUTE[2])<1

func drill_alarm_feedback() -> String:
	var s=c.public.five_day.world.get("preparation",{})
	var bot=c.spiderbot.actor
	if not is_instance_valid(bot) or not s.get("fetch_returned",false): return ""
	var sounding=bool(s.get("bot_alarm",false))
	if s.get("lure_tested",false):
		if sounding: return "R 停止警报 · 演练已记录"
		return "侧院警报测试已记录" if int(s.get("escape_index",0))==0 else ""
	if not in_alarm_test_area(s,bot):
		return "警报在响，此处不计时 · R 停止" if sounding else ""
	var elapsed=clampf(float(s.get("bot_alarm_seconds",0)),0,3)
	if sounding: return "正在计时 %.1f / 3 秒 · 留在标记内"%elapsed
	if elapsed>0: return "已计 %.1f / 3 秒 · R 继续测试"%elapsed
	return "R 开始测试 · 在标记内计时 3 秒"

func garage_practice_hint() -> String:
	var key=w.reinforcement.DOORS.shutter
	if not c.public.get("flags",{}).get(key+"_open",false):
		return "打开车库卷帘，再驶向侧院"
	var shutter=c.door_pivot(key)
	if is_instance_valid(shutter) and float(shutter.get_meta("opening",0))>=.98:
		return "驶向侧院标记"
	return "等卷帘升到顶，再驶向侧院"

func guidance() -> String:
	var s=c.public.five_day.world.get("preparation",{}); var bot=c.spiderbot.actor
	if not is_instance_valid(bot): return ""
	var target=FETCH; var title="车库电池 · 靠近 E 取件"
	if s.get("cargo",false) or s.get("lure_tested",false): target=DOCK; title="返回充电座"
	elif s.get("fetch_returned",false):
		var index=mini(int(s.get("route_index",0)),ROUTE.size()-1); target=ROUTE[index]; title="打开车库卷帘，驶向侧院标记" if index<2 else "侧院警报测试位"
		if c.public.five_day.event=="D4-02" and index<2: title=garage_practice_hint()
	if c.public.five_day.event=="D4-02" and s.get("lure_tested",false) and not s.get("escape_practiced",false):
		var index=mini(int(s.get("escape_index",0)),w.lure.AWAY.size()-1); target=w.lure.AWAY[index]; title="北侧逃生通道演练 · 标记 %s/%s"%[index+1,w.lure.AWAY.size()]
	elif c.public.five_day.event=="D4-02" and s.get("escape_practiced",false):
		var route=return_route(); var index=mini(int(s.get("return_index",0)),route.size()-1); target=route[index]; title="自动回充 · 移动接管" if returning(c.public.spiderbot) else "返回充电座"
	if c.public.five_day.event=="D4-04":
		var index=mini(int(c.public.five_day.world.get("lure",{}).get("route_index",0)),ROUTE.size()-1)
		target=ROUTE[index]; title="驶出车库" if index<2 else "侧院交接点"
		if index>=2 and not s.get("bot_alarm",false): title+=" · R 开启警报"
		if c.public.five_day.done.has("bot") and not c.public.five_day.done.has("handoff") and s.get("bot_alarm",false) and bot.position.distance_to(ROUTE[-1])<=1.5:
			return "留在这里，让它们跟着声音走。"
		if c.public.five_day.done.has("outside"):
			index=mini(int(c.public.five_day.world.lure.get("away_index",0)),w.lure.AWAY.size()-1); target=w.lure.AWAY[index]; title="北巷   %s / %s"%[index+1,w.lure.AWAY.size()]
	var vector=target-bot.position; vector.y=0
	var bearing=Vector3.FORWARD.rotated(Vector3.UP,bot.rotation.y).signed_angle_to(vector.normalized(),Vector3.UP)
	var arrow="↑" if absf(bearing)<.5 else "↓" if absf(bearing)>2.5 else "←" if bearing>0 else "→"
	return "\n%s %s · %.1f米"%[arrow,title,vector.length()]

func visuals():
	if not is_instance_valid(item): return
	var f=c.public.five_day; var s=f.world.get("preparation",{}); var active=f.event=="D4-02" and s.get("stock_received",false)
	item.visible=active and not s.get("fetch_returned",false)
	if s.get("cargo",false) and is_instance_valid(c.spiderbot.actor): item.global_position=c.spiderbot.actor.to_global(Vector3(0,.34,0))
	else: item.position=FETCH
	for i in notices.size(): notices[i].visible=active or (f.event=="D4-04" and i>0 and not c.public.spiderbot.get("destroyed",false))
	if s.get("bot_alarm",false) and is_instance_valid(c.spiderbot.actor):
		sound.global_position=c.spiderbot.actor.global_position
		if sound.stream and not sound.playing: sound.play()
	elif sound.playing: sound.stop()
