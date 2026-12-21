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
const MeshKit=preload("res://scripts/campaign/casting_surface.gd")
const Walker=preload("res://scripts/campaign/service_walker.gd")
var sound: AudioStreamPlayer3D

func can_unpack() -> bool:
	var device=c.public.get("spiderbot",{})
	if not device.get("owned",false) or not device.get("packed",true) or device.get("destroyed",false): return false
	var p=c.game.local_player
	return p.inventory.equipped!="spiderbot" and int(preload("res://scripts/campaign/physical_items.gd").owned(c.public,p.peer_id).get("spiderbot",0))>0

func link_ready() -> bool:
	var device=c.public.get("spiderbot",{})
	return device.get("paired",false) and not device.get("packed",true) and not device.get("destroyed",false) and device.battery>0 and c.spiderbot.local_link()

func dock_hint() -> String:
	if can_unpack(): return "[ E ] 拿出机器狗"
	var device=c.public.get("spiderbot",{})
	if device.get("destroyed",false) or not device.get("owned",false): return ""
	if device.get("packed",true): return "[ E ] 放上充电座" if c.game.local_player.inventory.equipped=="spiderbot" else ""
	if link_ready(): return "[ R ] 接入机器狗"
	return "回充中" if device.battery<=0 and c.spiderbot.actor.position.distance_to(DOCK)<.7 else "机器狗离线"

func at_shutter(key: String) -> bool:
	if key!="garage_front" or c.public.five_day.event!="D4-02": return false
	if c.public.five_day.done.has("lure"): return c.public.flags.get("garage_front_open",false)
	var s=c.public.five_day.world.get("preparation",{})
	return s.get("fetch_returned",false) and int(s.get("route_index",0))<2 and not c.public.spiderbot.packed

func can_lift(s: Dictionary,bot: Node3D) -> bool:
	return not s.get("fetch_returned",false) and not s.get("cargo",false) and bot.position.distance_to(FETCH)<=.65 and c.game.clear_line(bot.global_position+Vector3.UP*.28,c.ORIGIN+FETCH)

# Keep the service pack in front of the pickup forks, not under the
# chassis. Only remove inward motion: backing off and steering still work.
func approach_cell(motion: Vector3,bot: Node3D,delta: float) -> Vector3:
	var f=c.model.data.five_day
	if f.event!="D4-02" or not f.world.get("preparation",{}).get("stock_received",false): return motion
	var s=f.world.get("preparation",{})
	if s.get("cargo",false) or s.get("fetch_returned",false): return motion
	var offset: Vector3=FETCH-bot.position; offset.y=0
	if offset.length_squared()>.59*.59 or not can_lift(s,bot): return motion
	var axis=offset.normalized().rotated(Vector3.UP,-bot.rotation.y-motion.z*delta*1.8)
	var inward=Vector2(axis.x,axis.z); var planar=Vector2(motion.x,motion.y)
	planar-=inward*maxf(0,planar.dot(inward))
	return Vector3(planar.x,planar.y,motion.z)

func can_return(s: Dictionary,bot: Node3D) -> bool:
	if s.get("bot_alarm",false): return false
	if s.get("cargo",false): return true
	return s.get("escape_practiced",false) and (bot.position.distance_to(DOCK)>.7 or int(s.get("return_index",0))<return_route().size())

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
			spider.mix_inputs(); return
	if not can_return(s,spider.actor): return
	var next=0 if s.get("cargo",false) else mini(int(s.get("return_index",0)),return_route().size()-1)
	spider.sessions[id].pilot={"next":next,"best":INF,"stall":0.0}
	spider.mix_inputs()

func assist(delta: float,entry: Dictionary,id: int,bot: Node3D) -> Vector3:
	var f=c.model.data.five_day; var s=f.world.get("preparation",{})
	if f.event!="D4-02" or not (s.get("escape_practiced",false) or s.get("cargo",false)) or s.get("bot_alarm",false):
		entry.erase("pilot"); return Vector3.ZERO
	var pilot=entry.pilot; var route=[DOCK] if s.get("cargo",false) else return_route()
	var offset: Vector3=route[pilot.next]-bot.position; offset.y=0
	var distance=offset.length()
	# Only the last leg needs contact precision. At the other waypoints
	# keep the original allowance for turning through the shutter.
	if distance<(.055 if pilot.next==route.size()-1 else .16):
		if pilot.next==route.size()-1:
			entry.erase("pilot")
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
	# The relay lives beside the dock in the tree but is screwed onto
	# its RelayMount in space. Record it too so teardown restores both.
	var relay=g.get_node("SpiderbotRoute/duct_relay")
	for node in [marker,g.get_node("Dock"),c.targets.spider_dock,relay]:
		moved.append({"node":node,"transform":node.transform,"approach":node.get_meta("approach") if node.has_meta("approach") else null})
		# Move each piece relative to the original marker, never the already moved one.
		var offset=c.map.to_local(node.global_position)-previous
		node.global_position=c.ORIGIN+DOCK+offset
	c.targets.spider_dock.set_meta("approach",g.to_local(c.ORIGIN+DOCK+Vector3(0,.05,1)))
	if c.game.authority:
		var s=c.model.data.spiderbot; var at=Vector3(s.position[0],s.position[1],s.position[2])
		if s.packed or at.distance_to(previous)<.85:
			s.position=[DOCK.x,DOCK.y,DOCK.z]
			if is_instance_valid(c.spiderbot.actor): c.spiderbot.actor.position=DOCK; c.spiderbot.actor.safe=c.ORIGIN+DOCK
	item=Node3D.new(); item.name="ReserveCell"; w.root.add_child(item); item.position=FETCH
	build_cell()
	sound=AudioStreamPlayer3D.new(); w.root.add_child(sound); sound.max_distance=ALARM_RADIUS; sound.unit_size=5; sound.volume_db=-15
	# Existing project alert chime repeats while the alarm is powered.
	sound.stream=load("res://assets/audio/bell.wav"); sound.bus="SFX"

# The yellow service pack is the same object on the garage floor and
# on the carrier. Orange corners and pole marks read in the low optics.
func build_cell():
	var m=MeshKit.new()
	var rubber=Color("202728"); var ivory=Color("fff1c9")
	m.soft(Vector3(0,.086,0),Vector3(.237,.153,.145),.014,Color.WHITE,m.ORANGE)
	for y in [.013,.149]:
		m.soft(Vector3(0,y,0),Vector3(.248,.025,.157),.013,Color.WHITE,m.RUBBER)
		m.soft(Vector3(0,y+.002,0),Vector3(.249,.005,.158),.014,Color.WHITE,m.IRON)
	for x in [-.093,.093]:
		var top=Vector3(x,.161,0)
		var cap=Color("b43924") if x>0 else Color("bac1ba")
		m.soft(Vector3(x,.083,0),Vector3(.019,.15,.154),.005,Color.WHITE,m.IRON)
		m.turn(top,[Vector2(.021,0),Vector2(.021,.009),Vector2(.018,.015),Vector2(.014,.015),Vector2(.014,.024),Vector2(.012,.026),Vector2(0,.026)],cap,m.PAINT)
		m.rod(top+Vector3.UP*.026,top+Vector3.UP*.03,.009,Color.WHITE,m.ZINC,6)
		m.box(top+Vector3.UP*.0302,Vector3(.013,.001,.003),rubber)
		if x>0: m.box(top+Vector3.UP*.0302,Vector3(.003,.001,.013),rubber)
		for z in [-.055,.055]:
			m.stud(Vector3(x,.162,z),.51,Basis.IDENTITY)
	# Fluted end caps and two keepers straddling the mounting lugs.
	for side in [-1.,1.]:
		for k in range(-3,4):
			m.soft(Vector3(side*.117,.083,.014*k),Vector3(.008,.097,.007),.003,Color("c6a57a"),m.ORANGE)
		for x in [-.093,.093]:
			m.casting(Vector3(x,.043,side*.078),Vector3(.029,.035,.007),.004,m.ZINC)
			m.box(Vector3(x,.042,side*.082),Vector3(.02,.008,.003),rubber)
			m.rod(Vector3(x-.012,.032,.083*side),Vector3(x+.012,.032,.083*side),.004,Color.WHITE,m.COPPER)
		# Duplicated legend, read from either end. Keep + at its post.
		var z=side*.074
		m.casting(Vector3(0,.084,z),Vector3(.131,.085,.004),.006,m.PAINT,ivory)
		for i in 12: m.box(Vector3(-.053+i*.005,.063,z+side*.0025),Vector3(.001+i%3*.001,.021,.002),rubber)
		m.box(Vector3(.036,.088,z+side*.0025),Vector3(.029,.006,.002),rubber)
		m.box(Vector3(.036,.088,z+side*.0025),Vector3(.006,.029,.002),rubber)
		m.box(Vector3(-.022,.103,z+side*.0025),Vector3(.065,.009,.002),rubber)
		var hinge=Vector3(side*.057,.165,0)
		m.rod(hinge,hinge+Vector3.UP*.041,.006,Color.WHITE,m.COPPER,14)
		m.rod(hinge-Vector3.BACK*.012,hinge+Vector3.BACK*.012,.011,Color.WHITE,m.ZINC,14)
		m.rod(hinge-Vector3.BACK*.013,hinge+Vector3.BACK*.013,.006,Color.WHITE,m.RUBBER)
		var rim=Vector3(.056*side,.206,0)
		m.rod(rim-Vector3.RIGHT*.006,rim+Vector3.RIGHT*.006,.014,Color.WHITE,m.ZINC,16)
	m.rod(Vector3(-.052,.206,0),Vector3(.052,.206,0),.012,Color.WHITE,m.RUBBER,18)
	for i in range(-4,5):
		m.rod(Vector3(i*.011-.002,.206,0),Vector3(i*.011+.002,.206,0),.0127,rubber,m.PAINT,18)
	m.mount(item,"CarryPack")

func restore():
	for row in moved:
		if is_instance_valid(row.node):
			row.node.transform=row.transform
			if row.approach!=null: row.node.set_meta("approach",row.approach)
	# During transport the chassis owns the same scene instance, outside
	# the short-lived story root. Retire it before resetting the episode.
	if is_instance_valid(item) and item.get_parent()==c.spiderbot.actor: item.queue_free()
	moved=[]; item=null; sound=null

func robot_action(id: int,action: String) -> bool:
	if w.enabled() and c.model.data.five_day.event=="D4-04": return w.lure.robot_action(id,action)
	if not w.enabled() or c.model.data.five_day.event!="D4-02": return false
	var f=c.model.data.five_day; var s=f.world.preparation; var bot=c.spiderbot.actor
	if not c.spiderbot.controls(id): return true
	if not f.done.has("power"): c.send_message(id,"先接好备用供电，再按顺序完成取物与诱导演练。"); return true
	if action=="inspect":
		if s.get("cargo",false) or s.get("escape_practiced",false): toggle_return(id,s); return true
		if s.get("lure_tested",false): c.send_message(id,"警报测试已完成。继续沿北侧五个路点，走通远距离诱导通道，再原路返回。"); return true
		if s.get("fetch_returned",false): c.send_message(id,"取物已完成。打开车库卷帘，走通侧院标记路线，再按 R 测试机载警报。"); return true
		if not can_lift(s,bot): return true
		s["cargo"]=true; c.spiderbot.mark_action(id,"取回电池"); w.commit(); return true
	if action=="alarm":
		if not alarm_available(s,bot): return true
		s["bot_alarm"]=not s.get("bot_alarm",false)
		c.spiderbot.mark_action(id,"切换机载警报"); w.commit(); return true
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
	# A human can still unload anywhere within the old reach. Don't
	# interrupt the pilot as soon as the pack crosses that outer radius.
	if s.get("cargo",false) and bot.position.distance_to(DOCK)<.65 and bot.grounded() and not returning(robot):
		s.cargo=false; s.fetch_returned=true; c.model.data.supplies.battery+=1
		for entry in c.spiderbot.sessions.values(): entry.erase("pilot")
		c.spiderbot.mix_inputs(); w.commit()
	if s.get("fetch_returned",false):
		var index=int(s.get("route_index",0))
		if index<ROUTE.size() and bot.position.distance_to(ROUTE[index])<.9:
			s["route_index"]=index+1; w.commit()
	if s.get("lure_tested",false):
		var index=int(s.get("escape_index",0))
		if index<w.lure.AWAY.size() and bot.position.distance_to(w.lure.AWAY[index])<.9:
			s["escape_index"]=index+1
			if index+1==w.lure.AWAY.size(): s["escape_practiced"]=true
			w.commit()
	if s.get("escape_practiced",false):
		var route=return_route(); var index=int(s.get("return_index",0))
		if index<route.size() and bot.position.distance_to(route[index])<.9: s["return_index"]=index+1
	if s.get("bot_alarm",false):
		robot.battery=maxf(0,robot.battery-delta*ALARM_DRAIN)
		if in_alarm_test_area(s,bot):
			s["bot_alarm_seconds"]=float(s.get("bot_alarm_seconds",0))+delta
			if s.bot_alarm_seconds>=3 and not s.lure_tested:
				s.lure_tested=true; s.bot_alarm=false; w.commit()

func packed():
	if not w.enabled() or c.model.data.five_day.event!="D4-02": return
	var f=c.model.data.five_day; var s=f.world.preparation
	# Packing is recovery, not a substitute for either physical drive. Reset
	# immediately, including pack/deploy requests arriving in the same frame.
	s["cargo"]=false; s["bot_alarm"]=false
	for entry in c.spiderbot.sessions.values(): entry.erase("pilot")
	if not f.done.has("lure"):
		s["route_index"]=0; s["bot_alarm_seconds"]=0.0; s.lure_tested=false
		s["escape_index"]=0; s["escape_practiced"]=false
		s["return_index"]=0

func guard(task: String) -> String:
	var s=c.model.data.five_day.world.preparation
	if task=="fetch" and not s.get("fetch_returned",false): return "把机器狗放上充电座，接入镜头取回电池。"
	if task=="lure":
		if not s.get("lure_tested",false): return "打开车库卷帘，把机器狗驶到侧院标记点，按 R 测试警报。"
		if not s.get("escape_practiced",false): return "沿北侧五个标记走通远距离诱导通道，再原路驶回充电座。"
		if int(s.get("return_index",0))<return_route().size(): return "沿已经走通的北侧通道原路返回车库，保持观察转角。"
		if c.model.data.spiderbot.packed or c.spiderbot.actor.position.distance_to(DOCK)>.85: return "把机器狗驶回充电座。"
	return ""

# The clock and the contextual test switch require the same position.
# An active alarm can always be silenced even after driving out.
func alarm_available(s: Dictionary,bot: Node3D) -> bool:
	return s.get("bot_alarm",false) or (s.get("fetch_returned",false) and not s.get("lure_tested",false) and in_alarm_test_area(s,bot))

func in_alarm_test_area(s: Dictionary,bot: Node3D) -> bool:
	return int(s.get("route_index",0))==ROUTE.size() and bot.position.distance_to(ROUTE[2])<1

# Keep the camera, dial and route strip on the same authoritative leg.
# No additional checkpoint, inventory grant or state lives in the display.
func navigation() -> Dictionary:
	var f=c.public.five_day; var s=f.world.get("preparation",{})
	var bot=c.spiderbot.actor
	var night=f.event=="D4-04"
	var sounding=s.get("bot_alarm",false)
	var auto=returning(c.public.spiderbot)
	var guide={"mode":"road","alarm":sounding,"auto":auto,"night":night}
	if not night and not s.get("fetch_returned",false):
		if s.get("cargo",false):
			guide.cargo=true
			return waypoint(guide,"运送电池" if auto else "送回充电座",[DOCK],0)
		if can_lift(s,bot): return {"mode":"lift","title":"电池就位"}
		return waypoint(guide,"备用电池",[FETCH],0)
	if not night and s.get("escape_practiced",false):
		var progress=int(s.get("return_index",0)); var home=return_route()
		if progress>=home.size() and bot.position.distance_to(DOCK)<.7 and c.public.spiderbot.speed<.1:
			return {"mode":"home","title":"已停靠","alarm":sounding}
		return waypoint(guide,"自动回充" if auto else "返回车库",home,progress)
	var state=f.world.get("lure",{}) if night else s
	if (night and f.done.has("outside")) or (not night and s.get("lure_tested",false)):
		var i=int(state.get("away_index" if night else "escape_index",0))
		if night and i>=w.lure.AWAY.size(): return {"mode":"stay","title":"留在巷尾","alarm":sounding}
		return waypoint(guide,"北巷",w.lure.AWAY,i)
	var index=int(state.get("route_index",0))
	if not night and index<2:
		var key=w.reinforcement.DOORS.shutter
		if not c.public.flags.get(key+"_open",false): return {"mode":"shutter","title":"收起手机，升起卷帘","alarm":sounding}
		if w.reinforcement.opening("shutter")<.98: return {"mode":"wait","title":"卷帘上升中","alarm":sounding}
	if night and f.done.has("handoff"): return {"mode":"stay","title":"观察侧院监控","alarm":sounding}
	var near=bot.position.distance_to(ROUTE[-1])<=1.5 if night else in_alarm_test_area(s,bot)
	if index>=ROUTE.size() and near:
		if night and f.done.has("bot") and sounding:
			return {"mode":"stay","title":"切换声源","alarm":true}
		var seconds=float(state.get("bot_sound_seconds" if night else "bot_alarm_seconds",0))
		return {"mode":"test","title":("保持位置" if sounding else "侧院交接" if night else "测试警报"),"alarm":sounding,"elapsed":seconds,"duration":1.5 if night else 3.0}
	return waypoint(guide,"驶出车库" if index<2 else ("侧院交接" if night else "侧院试音"),ROUTE,index)

func waypoint(guide: Dictionary,title: String,points: Array,progress: int) -> Dictionary:
	guide.title=title
	guide.index=mini(progress,points.size()-1)
	guide.points=points
	guide.target=points[guide.index]
	return guide

func visuals():
	if not is_instance_valid(item): return
	var f=c.public.five_day; var s=f.world.get("preparation",{}); var active=f.event=="D4-02" and s.get("stock_received",false)
	item.visible=active and not s.get("fetch_returned",false)
	# The remote can advance a physics frame between visual updates. Clip
	# the cell into the vehicle's transform instead of chasing its last pose.
	var latched=s.get("cargo",false) and is_instance_valid(c.spiderbot.actor)
	var parent=c.spiderbot.actor if latched else w.root
	if item.get_parent()!=parent:
		item.reparent(parent,false)
		item.position=Walker.CELL_SEAT if latched else FETCH
	if is_instance_valid(c.spiderbot.actor):
		c.spiderbot.actor.gait.sounding(s.get("bot_alarm",false),float(c.public.total_time))
	if s.get("bot_alarm",false) and is_instance_valid(c.spiderbot.actor):
		sound.global_position=c.spiderbot.actor.global_position
		if sound.stream and not sound.playing: sound.play()
	elif sound.playing: sound.stop()
