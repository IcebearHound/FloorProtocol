extends RefCounted
const Space=preload("res://scripts/campaign/campaign_space.gd")
## Host-owned physical sound-source handoff. Observations belong to this event.
const HOUSEHOLD=preload("res://scripts/campaign/household_tasks.gd")
const Shift=preload("res://scripts/campaign/camera_watch_shift.gd")
var LOWER:
	get: return [Space.point(c,"A02",Vector3(-12.1,.57,-25.3)),Space.point(c,"A02",Vector3(-11.4,.57,-25.4)),Space.point(c,"A02",Vector3(-10.6,.57,-25.0))]
var EXIT:
	get: return [Space.point(c,"A02",Vector3(-13.6,.57,-25.6)),Space.point(c,"A02",Vector3(-15.6,.15,-25.6)),Space.point(c,"A02",Vector3(-16.5,.15,-22.8)),Space.point(c,"A02",Vector3(-16.5,.15,-17.2))]
var AWAY:
	get: return [Space.point(c,"A02",Vector3(-28,.15,-17)),Space.point(c,"A02",Vector3(-28,.15,-9)),Space.point(c,"A02",Vector3(-28,.15,-5)),Space.point(c,"A02",Vector3(-36,.15,-5)),Space.point(c,"A02",Vector3(-44,.15,-5))]
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
	set(value): _world=weakref(value)
var c
var sessions={}
var hearing={}
var sound_marks={}
var view_pulse=0.0
var view_channel=""
var safety=preload("res://scripts/campaign/five_day_lure_safety.gd").new()
var loss=preload("res://scripts/campaign/five_day_robot_loss.gd").new()
var recovery=preload("res://scripts/campaign/five_day_recovery.gd").new()

var fixed_alarm_switch: Button
var recall_deadline=0
var monitor_hint: Label
func setup(world):
	w=world; c=w.c; sessions={}; hearing={}; sound_marks={}; view_pulse=0; view_channel=""; safety.setup(world)
	loss.setup(world)
	recovery.setup(world)
	w.anchor("five_lure_far","北巷尽头",AWAY[-1]+Vector3.UP,AWAY[-1])
	c.targets.five_lure_far.collision_layer=0 # Navigation marker, not an invisible prop.
func restore(): sessions={}; hearing={}; sound_marks={}; view_pulse=0; view_channel=""; fixed_alarm_switch=null; monitor_hint=null; loss.restore()
func initialize(event: String):
	if event!="D4-04": return
	hearing.clear()
	c.model.data.five_day.world["lure"]={"source":"none","clear_views":[],"heard_lower":false,"outside_seen":[],"route_index":0,"epoch":0}
	c.model.data.five_day.world.preparation.alarm_on=false
	c.model.data.five_day.world.preparation.bot_alarm=false
	loss.initialize()
	c.model.record_activity("警报准备","固定警报可在手机监控中开启。车库镜头已离线，确认门前安全后再下楼。",0)

func active() -> bool: return c.model.data.five_day.event=="D4-04"
func fixed_audible() -> bool:
	return w.intrusion.members().all(func(key): return is_instance_valid(w.actors.get(key)) and w.actors[key].position.distance_to(w.preparation.ALARM)<w.preparation.ALARM_RADIUS)
func downstairs() -> bool:
	var keys=w.intrusion.members()
	return not keys.is_empty() and keys.all(func(key): return is_instance_valid(w.actors.get(key)) and c.model.data.five_day.world.actors[key].phase=="lure_fixed" and w.actors[key].position.y<1.2 and w.actors[key].position.distance_to(LOWER[int(c.model.data.five_day.world.actors[key].room)])<.65)
func outside() -> bool:
	var keys=w.intrusion.members()
	return not keys.is_empty() and keys.all(func(key): return c.model.data.five_day.world.actors[key].get("crossed_exit",false) and Space.legacy(c,"A02",w.actors[key].position).z> -18.7 and w.actors[key].position.y<1.2)
func bedroom(id: int) -> bool:
	var p=c.game.players.get(id); var bed=w.preparation.sleep.target(id)
	if not is_instance_valid(p) or not is_instance_valid(bed) or p.downed or p.hidden or p.traversing: return false
	var door=c.door_pivot(w.intrusion.DOORS[int(c.Layout.assignment(c,id).room)])
	var inward=bed.global_position-door.global_position; inward.y=0; inward=inward.normalized()
	return absf(p.global_position.y-bed.global_position.y)<1.3 and p.global_position.distance_to(bed.global_position)<4.5 and (p.global_position-door.global_position).dot(inward)>.2
func clear_room(room: int) -> bool:
	for key in w.intrusion.members():
		var body=w.actors.get(key)
		if not is_instance_valid(body): return false
		if body.position.distance_to(w.intrusion.POSTS[room])<2.0: return false
	return true

func guard(event: String,task: String,who: Dictionary) -> String:
	if event!="D4-04": return ""
	if w.intrusion.members().any(func(key): return c.model.data.five_day.world.actors[key].has("door_hunt")): return "先躲过门口的追击。"
	var f=c.model.data.five_day; var s=f.world.lure; var prep=f.world.preparation
	# Keep this isolated development entry honest until the next physical
	# segment owns these outcomes; rules-only clicks must not destroy a bot.
	var repair_reason=recovery.work_guard(task,int(who.get("id",0)))
	if not repair_reason.is_empty(): return repair_reason
	if task=="signal" and not loss.ended(): return "机器狗仍在线，继续观察它的画面。"
	if task=="distance":
		if s.source!="bot" or not prep.get("bot_alarm",false) or c.model.data.spiderbot.packed or c.model.data.spiderbot.battery<=0: return "让机器狗保持鸣笛，等它们跟到北巷。"
		if not is_instance_valid(c.spiderbot.actor) or not w.preparation.robot.at_lane_end(c.spiderbot.actor.position): return "遥控机器狗开到北巷尽头。"
		if not outside() or w.intrusion.members().any(func(key): return w.actors[key].position.distance_to(w.preparation.ALARM)<=w.preparation.ALARM_RADIUS): return "保持机器狗发声，等它们全部跟上、远离住宅。"
	if task=="close":
		if not outside(): return "还有威胁在住宅内，先通过车库出口全部引出。"
		if not w.interaction.ready_outcome("D4-04/close"): return "请关严入户前门、花园后门、车库卷帘和车库内门。"
	if task=="cache": return w.preparation.reserve.guard()
	if task=="fixed":
		if not bedroom(int(who.id)): return "请留在自己分配的卧室内，从手机远程启动警报。"
		if not fixed_audible(): return "有人走远了，听不见楼下的警报。继续遥控机器狗，别关掉它的警报。"
		if not f.items.get("fixed_alarm",false) or float(prep.get("alarm_energy",0))<=0: return "固定警报没有可用电量，需要到警报器旁更换一节电池；也可从本夜检查点重试。"
	if task=="clear":
		var relay=Shift.guard(c)
		if not relay.is_empty(): return relay
		for room in f.world.intrusion.rooms:
			if "room"+str(room) not in s.clear_views or not clear_room(int(room)): return "逐个查看门前的实时画面，确认没人留下。"
		if not downstairs() or not s.heard_lower: return "留在卧室，听清楼下警报旁的脚步与拍击。"
	if task in ["bot","handoff"]:
		if task=="handoff" and (not c.spiderbot.usable(int(who.id)) or not prep.get("alarm_on",false) or float(prep.get("alarm_energy",0))<=0 or not f.items.get("fixed_alarm",false)): return "先让楼下的警报响着，等机器狗在侧院响起来再关。"
		if not is_instance_valid(c.spiderbot.actor) or c.model.data.spiderbot.packed or c.model.data.spiderbot.battery<=0 or not prep.get("bot_alarm",false): return "沿路标把机器狗开到侧院，按 R 开启警报。"
		if not w.preparation.robot.in_yard(c.spiderbot.actor.position): return "把机器狗开回侧院，保持警报开启。"
		if not downstairs(): return "还有人没到楼下警报器旁，先别关警报。"
		if task=="bot" and float(s.get("bot_sound_seconds",0))<1.5: return "让机器狗停在侧院，警报要响满 1.5 秒。"
	if task=="outside":
		if not outside(): return "还有入侵者尚未穿过车库出口。机器狗保持在出口附近发声。"
		for key in w.intrusion.members():
			if key not in s.outside_seen: return "看侧院实况，或在回放中单击走出车库的人影。"
	return ""

func effect(event: String,task: String,_who: Dictionary):
	if event!="D4-04": return
	recovery.effect(task)
	if task=="fixed": start_fixed()
	if task=="signal": tick_doors(0.,true)
	if task=="distance": c.model.data.five_day.world.lure["minimum_lure_complete"]=true
	if task=="handoff":
		var f=c.model.data.five_day; var s=f.world.lure
		s.source="bot"; s.outside_seen=[]; f.world.preparation.alarm_on=false
		s["uncontrolled"]=0.0; s["pilot"]=int(_who.id); s["pilot_token"]=c.member_tokens.get(int(_who.id),"")
		s["away_index"]=0; s["minimum_lure_complete"]=false
		var at=c.spiderbot.actor.position; s["bot_trail"]=[[at.x,at.y,at.z]]; s["trail_first"]=0
		for key in w.intrusion.members():
			var actor=f.world.actors[key]; actor.phase="lure_exit"; actor.lure_leg=0; actor["crossed_exit"]=false; actor["trail_cursor"]=0

# The alarm and the signal cut are shared. Start one host clock only
# after the last transmission, never while the team has no controls.
func tick_doors(delta: float,signal_cut: bool=false):
	var f=c.model.data.five_day
	if f.event!="D4-04" or not f.done.has("outside") or f.failed: return
	var s=f.world.lure
	if f.done.has("close") and f.done.has("signal") and not signal_cut: return
	var pending=[]
	for key in w.Rules.Work.DOOR_KEYS:
		if not w.interaction.closed(w.Rules.Work.DOORS[key]): pending.append(key)
	if pending!=s.get("open_doors"): s["open_doors"]=pending
	if not pending.is_empty(): f.done.erase("close")
	if not f.done.has("signal") or pending.is_empty(): return # A seated latch wins on the last tick.
	if not s.has("close_limit"):
		var crew=0
		for id in c.game.players:
			if int(id)==1 or c.ready_peers.has(int(id)): crew+=1
		s["close_limit"]=w.Rules.Work.seal_seconds(crew)
		s["close_remaining"]=s.close_limit
	s.close_remaining=maxf(0.,float(s.close_remaining)-delta)
	if s.close_remaining<=0.:
		w.Rules.fail(c.model,"它们回来了。没关严："+w.Rules.Work.door_list(f)+"。从检查点重试。","four_doors")
		w.commit()

# Neither a spent battery nor a second activation may inherit a partial
# siren test, camera heartbeat, controller or all-clear from the last lure.
# The earned co-op watch award, like the battery charge, is persistent.
func reset_attempt(source: String):
	var f=c.model.data.five_day; var s=f.world.lure
	for task in ["clear","bot","handoff","outside","distance"]: f.done.erase(task)
	s.source=source; s.epoch=int(s.epoch)+1; s.clear_views=[]; s.heard_lower=false
	s.outside_seen=[]; s["bot_sound_seconds"]=0.; s["away_index"]=0; s["minimum_lure_complete"]=false
	s.erase("pilot"); s.erase("pilot_token"); s.erase("uncontrolled")
	sessions.clear(); hearing.clear()
	f.world.preparation.alarm_on=source=="fixed"; f.world.preparation.bot_alarm=false

func start_fixed():
	var f=c.model.data.five_day
	reset_attempt("fixed")
	for key in w.intrusion.members():
		var actor=f.world.actors[key]; actor.chasing=false; actor["human_target"]=0
		actor.erase("hunt_post") # A new alarm supersedes the old guard post.
		if is_instance_valid(w.actors.get(key)): resume_actor(w.actors[key],actor)

func resume_actor(body: CharacterBody3D,state: Dictionary):
	state.erase("stair_leg")
	if state.has("flank"): loss.resume_actor(body,state); return
	var source=str(c.model.data.five_day.world.lure.source)
	body.avatar.locomotion="walk"
	state["lure_depart"]=float(c.model.data.total_time)+int(state.room)*.25
	if source=="fixed":
		if body.position.y<1.2 and Space.legacy(c,"A02",body.position).x< -13:
			state.phase="lure_back"
			state["lure_leg"]=3 if Space.legacy(c,"A02",body.position).z> -19 else 2 if Space.legacy(c,"A02",body.position).z> -23 else 1 if Space.legacy(c,"A02",body.position).x< -15 else 0
		else:
			state.phase="lure_down"; state["lure_leg"]=0 if int(state.room)==0 else 1
	elif source=="bot":
		if body.position.y>1.2: state.phase="lure_down"; state["lure_leg"]=0 if int(state.room)==0 else 1
		else: resume_exit(state,EXIT,body.position)
	elif source=="wreck": state.phase="lure_wreck"
	else: state.phase="lure_return"

func request(id: int,value: String):
	if not active(): return
	var f=c.model.data.five_day
	if value in ["alarm","alarm_on","handoff_view","restart"]:
		if value=="restart" and (not f.done.has("fixed") or f.world.preparation.get("alarm_on",false)): return
		# The family card only starts the speaker. A delayed tap must never
		# silence a teammate's alarm, hand off to the robot or recall visitors.
		if value=="alarm_on" and (not Shift.alarm_shortcut(f) or c.model.data.spiderbot.get("destroyed",false)): return
		# A late or duplicate handoff request must never restart the fixed alarm.
		if value=="handoff_view" and (not f.done.has("bot") or f.done.has("handoff") or not f.world.preparation.get("alarm_on",false)): return
		# The fixed speaker uses the handset, not the robot's controller.
		# Only the actual handoff needs a usable robot (checked in guard).
		var p=c.game.players.get(id)
		if not c.active or c.map_kind!="home" or c.paused or c.failure or c.member_tokens.get(id,"").is_empty() or (id!=1 and not c.ready_peers.has(id)): return
		if not c.phone_power.can_operate(id) or p.traversing or p.captured or p.lift_riding or p.dev_flying or p.dev_noclip or p.death_until>c.game.state.elapsed: return
		if not c.phone_power.carried(id) or c.phone_power.level_for(id)<=0 or (not c.phone_power.household_link(id) and not c.phone_power.online(id)):
			c.send_message(id,"固定警报遥控连接已中断。"); return
		if not f.world.preparation.get("alarm_on",false):
			if not f.done.has("fixed"):
				w.finish_task("D4-04","fixed",{"id":id,"online":c.game.players.keys(),"station":"bedroom_monitor","all_here":false,"token":c.member_tokens[id]})
				return
			if c.model.data.spiderbot.get("destroyed",false) or f.done.has("signal") or f.done.has("close"): c.send_message(id,"不用再开警报了。检查门窗，修好破损的地方。"); return
			var why=guard("D4-04","fixed",{"id":id})
			if not why.is_empty(): c.send_message(id,why); return
			start_fixed()
			w.commit()
			return
		var who={"id":id,"online":c.game.players.keys(),"station":"fixed_alarm","all_here":false,"token":c.member_tokens[id]}
		var checked=w.Rules.guard(c.model,"D4-04","handoff",who)
		if not checked.ok: c.send_message(id,checked.text); return
		w.finish_task("D4-04","handoff",who)
		return
	if value in ["bot","outside","distance","signal"]:
		var p=c.game.players.get(id)
		if not is_instance_valid(p) or p.downed or p.hidden or p.traversing or float(c.phone_power.state(id).get("level",100))<=0: return
		var station={"bot":"spider_lure","outside":"outdoor_monitor","distance":"spider_lure","signal":"spider_lure"}[value]
		w.finish_task("D4-04",value,{"id":id,"online":c.game.players.keys(),"station":station,"all_here":false,"token":c.member_tokens.get(id,"")})
	elif value=="battery":
		if w.request_context(id,"fixed_alarm").is_empty():
			c.send_message(id,"靠近一楼警报器，再按左键换电池。"); return
		if not w.preparation.low_alarm(f.world.preparation): c.send_message(id,"警报器尚有足够电量，保留电池。"); return
		if not c.model.spend("battery"): c.send_message(id,"背包里没有备用电池。"); return
		var restart=w.Rules.Work.alarm_empty(f)
		f.world.preparation.alarm_energy=100.0; w.commit()
		if restart: c.send_message(0,"警报器已换电池。回自己的卧室，按 Tab 打开监控，按 E 重启。")

func robot_action(id: int,action: String) -> bool:
	if not active(): return false
	if not c.spiderbot.controls(id): return true
	var f=c.model.data.five_day
	if action=="inspect":
		w.preparation.robot.toggle_follow(id,f)
		return true
	if action=="alarm":
		if not f.done.has("clear"): c.send_message(id,"先看卧室门外的监控，确认没人留下，再听脚步声有没有下楼。"); return true
		f.world.preparation.bot_alarm=not f.world.preparation.get("bot_alarm",false)
		c.spiderbot.mark_action(id,"切换机器狗警报"); w.commit()
	return true

static func descent(room: int,lower: Vector3) -> Array:
	return ([Vector3(7.55,3.8,-21.46)] if room<2 else [])+[Vector3(7.55,3.8,-18.65),Vector3(4,2.15,-18.65),Vector3(4,2.15,-20),Vector3(7.1,.57,-20),Vector3(7.1,.57,-21.65),lower]

# A recall through the garage or an interrupted chase can rejoin the route
# below the first landing. move_direct walks in XZ: an upstairs point on a
# different floor can never be reached from directly underneath it.
static func descent_entry(route: Array,at: Vector3) -> int:
	if at.y>=3.45: return 0
	return next_leg(route,at)

static func next_leg(route: Array,at: Vector3) -> int:
	var next=1; var best=INF
	for i in range(1,route.size()):
		var foot=Geometry3D.get_closest_point_to_segment(at,route[i-1],route[i])
		var gap=foot.distance_squared_to(at)
		if gap<=best:
			best=gap; next=i
	return next

# Losing sight of a person near the shutter must not skip the last leg:
# only a real crossing records crossed_at for the live camera and replay.
static func resume_exit(state: Dictionary,route: Array,at: Vector3):
	if at.z>route[-1].z-1.5 and state.get("crossed_exit",false):
		state.phase="lure_follow"
		return
	state.phase="lure_exit"
	if at.z>route[-1].z-1.5: state["lure_leg"]=route.size()-1
	else: state["lure_leg"]=0 if at.x>=route[0].x else next_leg(route,at)

func move(key: String,body: CharacterBody3D,state: Dictionary,delta: float) -> bool:
	if not active(): return false
	if safety.move(body,state,delta): return true
	if not str(state.phase).begins_with("lure_"): return false
	body.travel_speed=1.55; body.max_step=.48 if state.phase in ["lure_exit","lure_follow","lure_back"] else .38; body.precise_steps=true; body.moving=false
	if state.phase=="lure_down":
		if float(c.model.data.total_time)<float(state.lure_depart): return true
		if c.model.data.five_day.world.preparation.get("priority","")=="siren": body.travel_speed=2.05
		# Walk around the upstairs parapet before selecting the descending
		# navigation path. Its nearest polygon can otherwise cut this corner.
		var approach=[Space.point(c,"A02",Vector3(-9.35,3.85,-25.4)),Space.point(c,"A02",Vector3(-9.35,3.85,-22.6))]
		if Space.active(c):
			var route=descent(int(state.room),LOWER[int(state.room)])
			if not state.has("stair_leg") or (int(state.stair_leg)==0 and body.position.y<3.45):
				state["stair_leg"]=descent_entry(route,body.position)
			var leg=mini(int(state.stair_leg),route.size()-1)
			body.move_direct(c.ORIGIN+route[leg],delta)
			if body.near(c.ORIGIN+route[leg],.18): state["stair_leg"]=leg+1
		elif int(state.lure_leg)<approach.size() and body.position.y>3.2:
			var at=approach[int(state.lure_leg)]; body.move_direct(c.ORIGIN+at,delta)
			if Vector2(body.position.x-at.x,body.position.z-at.z).length()<.15: state.lure_leg+=1
		else: body.travel(c,c.ORIGIN+LOWER[int(state.room)],delta)
		if body.position.distance_to(LOWER[int(state.room)])<.35:
			state.phase="lure_exit" if c.model.data.five_day.world.lure.source=="bot" else "lure_fixed"; state.lure_leg=0
	elif state.phase=="lure_back":
		var goal=EXIT[int(state.lure_leg)]
		body.move_direct(c.ORIGIN+goal,delta)
		if Vector2(body.position.x-goal.x,body.position.z-goal.z).length()<.25 and absf(body.position.y-goal.y)<.5:
			state.lure_leg-=1
			if int(state.lure_leg)<0: state.phase="lure_down"; state.lure_leg=2; state.lure_depart=float(c.model.data.total_time)
	elif state.phase=="lure_return":
		body.travel(c,c.ORIGIN+w.intrusion.POSTS[int(state.room)],delta)
		if body.position.distance_to(w.intrusion.POSTS[int(state.room)])<.35: state.phase="pounding"
	elif state.phase=="lure_exit":
		var goal=EXIT[int(state.lure_leg)]
		body.move_direct(c.ORIGIN+goal,delta)
		if Vector2(body.position.x-goal.x,body.position.z-goal.z).length()<.25 and absf(body.position.y-goal.y)<.5:
			state.lure_leg+=1
			if int(state.lure_leg)>=EXIT.size():
				state.phase="lure_follow"; state.crossed_exit=true
				state["crossed_at"]=float(c.model.data.total_time)
	elif state.phase=="lure_follow":
		if not state.get("crossed_exit",false):
			# Repair an interrupted pre-marker chase in an existing save.
			resume_exit(state,EXIT,body.position)
			return true
		var bot=c.spiderbot.actor
		if is_instance_valid(bot) and c.model.data.five_day.world.preparation.get("bot_alarm",false) and body.global_position.distance_to(bot.global_position)<w.preparation.robot.ALARM_RADIUS:
			body.travel_speed=1.3
			var s=c.model.data.five_day.world.lure; var trail=s.get("bot_trail",[]); var first=int(s.get("trail_first",0))
			state["trail_cursor"]=maxi(first,int(state.get("trail_cursor",first)))
			var index=int(state.trail_cursor)-first
			if index<trail.size()-1:
				var at=trail[index]; var point=Vector3(at[0],at[1],at[2])
				body.move_direct(c.ORIGIN+point,delta)
				if Vector2(body.position.x-point.x,body.position.z-point.z).length()<.4: state.trail_cursor+=1
				return true
			var angle=int(state.room)*TAU/3
			var goal=bot.global_position+Vector3(cos(angle),0,sin(angle))*1.2
			if body.global_position.distance_to(goal)>.3: body.move_direct(goal,delta)
	elif state.phase=="lure_wreck":
		loss.wreck_move(body,state,delta)
	elif state.phase=="lure_fixed":
		var toward=c.ORIGIN+w.preparation.ALARM-body.global_position; body.rotation.y=atan2(toward.x,toward.z)
		if float(c.model.data.total_time)>=float(state.get("lower_next_hit",0)):
			state["lower_next_hit"]=float(c.model.data.total_time)+1.4
			state["lower_hits"]=int(state.get("lower_hits",0))+1; body.play_action("attack",.6)
	return true

func tick(delta: float):
	if not active(): hearing.clear(); return
	safety.tick(delta)
	loss.tick()
	var f=c.model.data.five_day; var s=f.world.lure; var prep=f.world.preparation
	var bot=c.spiderbot.actor; var robot=c.model.data.spiderbot
	if s.source=="bot" and is_instance_valid(bot) and not robot.packed:
		if f.done.has("outside"):
			var index=int(s.get("away_index",0))
			s["away_index"]=w.preparation.robot.lane_progress(bot.position,index)
		if not s.has("bot_trail"): s["bot_trail"]=[]; s["trail_first"]=0
		var at=bot.position; var trail=s.bot_trail
		var last=trail[-1] if not trail.is_empty() else [INF,INF,INF]
		if at.distance_to(Vector3(last[0],last[1],last[2]))>.8:
			trail.append([at.x,at.y,at.z])
			if trail.size()>128: trail.pop_front(); s.trail_first+=1
	if f.done.has("clear") and is_instance_valid(bot) and not robot.packed:
		s.route_index=w.preparation.robot.yard_progress(bot.position)
	if robot.packed: s.route_index=0; prep.bot_alarm=false
	if prep.get("bot_alarm",false):
		robot.battery=maxf(0,float(robot.battery)-delta*w.preparation.robot.ALARM_DRAIN)
		if robot.battery<=0: prep.bot_alarm=false
	if prep.get("bot_alarm",false) and is_instance_valid(bot) and w.preparation.robot.in_yard(bot.position) and downstairs(): s["bot_sound_seconds"]=float(s.get("bot_sound_seconds",0))+delta
	elif not f.done.has("bot"): s["bot_sound_seconds"]=0.0
	if prep.get("alarm_on",false):
		var load=.5 if prep.get("watch",{}).has("D4-04") else 1.
		if prep.get("priority","")=="siren": load*=w.preparation.Plan.ALARM_LOAD
		prep.alarm_energy=maxf(0,float(prep.alarm_energy)-delta*w.preparation.ALARM_DRAIN*load)
		if prep.alarm_energy<=0:
			reset_attempt("none")
			w.preparation.surveillance.shift.reset(c)
			for key in w.intrusion.members(): f.world.actors[key].phase="lure_return"
			c.send_message(0,"楼下警报没电了。它们要回来了，先关好卧室门。"); w.commit()
	# A confirmation is invalid if a threat returns, or a camera loses power.
	for key in s.clear_views.duplicate():
		if not clear_room(int(key.trim_prefix("room"))) or not HOUSEHOLD.camera_online(c.model.data,key): s.clear_views.erase(key)
	if not downstairs(): s.heard_lower=false
	for id in sessions.keys():
		var session=sessions[id]
		var p=c.game.players.get(int(id))
		var valid=is_instance_valid(p) and not p.downed and not p.hidden and not p.traversing and float(c.phone_power.state(int(id)).get("level",100))>0 and (c.phone_power.household_link(int(id)) or c.phone_power.online(int(id)))
		if (not valid if session.key=="yard" else not valid_listener(int(id))) or session.token!=c.member_tokens.get(int(id),"!") or session.get("epoch",-1)!=s.epoch or float(c.model.data.total_time)-float(session.get("pulse",session.at))>.65: sessions.erase(id); continue
		if session.key=="yard":
			if not HOUSEHOLD.camera_online(c.model.data,"yard"): sessions.erase(id); continue
			# Record only bodies genuinely visible in the active optical frustum,
			# with a clear ray. An offscreen crossed-exit flag is not evidence.
			if float(c.model.data.total_time)-float(session.at)>=1.5 and c.optical_views.has("yard"):
				var camera=c.optical_views.yard.get_camera_3d()
				if is_instance_valid(camera):
					for key in w.intrusion.members():
						var body=w.actors[key]; var point=body.global_position+Vector3.UP
						if f.world.actors[key].get("crossed_exit",false) and camera.is_position_in_frustum(point) and c.game.clear_line(camera.global_position,point) and key not in s.outside_seen: s.outside_seen.append(key)
		elif not clear_room(int(session.key.trim_prefix("room"))) or not HOUSEHOLD.camera_online(c.model.data,session.key): sessions.erase(id)
		elif float(c.model.data.total_time)-float(session.at)>=2 and session.key not in s.clear_views:
			s.clear_views.append(session.key); w.commit()
	natural_listening(delta)

func can_hear(id: int) -> bool:
	var p=c.game.players.get(id)
	return bedroom(id) and not p.captured and p.health>0 and p.global_position.distance_to(c.ORIGIN+w.preparation.ALARM)<w.preparation.ALARM_RADIUS

func natural_listening(delta: float):
	var f=c.model.data.five_day; var s=f.world.lure; var prep=f.world.preparation
	if not active() or c.paused or c.failure or not f.done.has("fixed") or s.source!="fixed" or not prep.get("alarm_on",false) or float(prep.get("alarm_energy",0))<=0 or not downstairs():
		hearing.clear(); s.heard_lower=false; return
	var now=Time.get_ticks_msec()
	var physics_frame_now=Engine.get_physics_frames()
	for id in hearing.keys():
		if not c.game.players.has(id): hearing.erase(id)
	for id in c.game.players.keys():
		if not can_hear(int(id)): hearing.erase(id); continue
		var p=c.game.players[id]; var token=str(c.member_tokens.get(id,""))
		var room=int(c.Layout.assignment(c,int(id)).room)
		var heard=hearing.get(id,{})
		# Hearing never borrows the active camera's pulse, phone power or link.
		# A skipped physics tick, room, body, identity or alarm epoch starts anew.
		if heard.get("token","!")!=token or heard.get("epoch",-1)!=s.epoch or heard.get("body",0)!=p.get_instance_id() or heard.get("room",-1)!=room or physics_frame_now-int(heard.get("physics_frame",physics_frame_now))>1:
			heard={"token":token,"epoch":s.epoch,"body":p.get_instance_id(),"room":room,"seconds":0.0,"began":now}
		heard["pulse"]=now
		heard["physics_frame"]=physics_frame_now
		heard["seconds"]=float(heard.get("seconds",0))+minf(maxf(delta,0),.1)
		hearing[id]=heard
		if float(heard.seconds)>=2 and now-int(heard.began)>=2000 and not s.heard_lower:
			s.heard_lower=true; c.send_message(int(id),"脚步已沿楼梯落到一楼，拍击声来自固定警报旁。"); w.commit()
		if s.heard_lower and not f.done.has("clear") and guard("D4-04","clear",{"id":int(id)}).is_empty():
			w.finish_task("D4-04","clear",{"id":int(id),"online":c.game.players.keys(),"station":"bedroom_monitor","all_here":false,"token":token})
			break

func valid_listener(id: int) -> bool:
	return bedroom(id) and float(c.phone_power.state(id).get("level",100))>0 and (c.phone_power.household_link(id) or c.phone_power.online(id)) and c.game.players[id].global_position.distance_to(c.ORIGIN+w.preparation.ALARM)<w.preparation.ALARM_RADIUS

func viewed(id: int,action: String,key: String):
	if not active() or key=="listen": return
	var token=c.member_tokens.get(id,"")
	var session=sessions.get(id,{})
	if action=="stop":
		if session.get("key","")==key and session.get("token","!")==token: sessions.erase(id)
		return
	if action not in ["start","pulse","confirm"]: return
	if not c.phone_power.household_link(id) and not c.phone_power.online(id): sessions.erase(id); return
	var f=c.model.data.five_day; var s=f.world.lure
	var player=c.game.players.get(id)
	if not is_instance_valid(player) or player.downed or player.hidden or player.traversing or float(c.phone_power.state(id).get("level",100))<=0 or token.is_empty(): sessions.erase(id); return
	if not c.model.data.cameras.has(key) or not HOUSEHOLD.camera_online(c.model.data,key): sessions.erase(id); return
	if key=="yard":
		if not f.done.has("handoff") or f.done.has("outside"): return
	else:
		if not Shift.ready(f) or not valid_listener(id) or key not in f.world.intrusion.rooms.map(func(room): return "room"+str(room)): sessions.erase(id); return
		if not clear_room(int(key.trim_prefix("room"))):
			sessions.erase(id)
			if action=="start": c.send_message(id,"门外还有人，继续看监控。")
			return
		if key in s.clear_views: return

	var now=float(c.model.data.total_time)
	var same=session.get("key","")==key and session.get("token","!")==token and int(session.get("epoch",-1))==int(s.epoch)
	if action=="confirm":
		# Keep the old confirmation contract for existing callers; current UI
		# earns evidence only through the live feed's continuous heartbeats.
		if key=="yard": return
		if not same or now-float(session.get("at",now))<2:
			c.send_message(id,"继续观察门前画面或辨听楼下动静。"); return
		s.clear_views.append(key); w.commit(); return
	if action=="start" or not same or now-float(session.get("pulse",session.get("at",now)))>.65:
		# The feed may already be open when a visitor leaves the doorway.
		# Count only from the first qualifying live heartbeat, not from opening.
		sessions[id]={"key":key,"at":now,"pulse":now,"token":token,"epoch":s.epoch}
	else:
		session["pulse"]=now

func alarm_start_blocker(f: Dictionary) -> String:
	if not f.world.get("door_hunts",{}).is_empty(): return "先躲过门口的追击，再开警报。"
	if w and not bedroom(c.game.multiplayer.get_unique_id()): return "回到自己卧室的床边，再开警报。"
	return ""

func monitor_status(f: Dictionary,has_receiver: bool=false) -> String:
	var prep=f.world.get("preparation",{})
	if f.done.has("signal"): return "四道门已关严。" if f.done.has("close") else "还没关严："+w.Rules.Work.door_list(f)
	var fault=Shift.night_fault(c.public)
	if fault in ["backup","unplugged"]: return w.preparation.night_service(fault).title
	if f.done.has("handoff") and Time.get_ticks_msec()<recall_deadline: return "再按一次，屋里的声音会把它们引回来。"
	var restart=w.Rules.Work.relay_recovery(f)
	if not restart.is_empty():
		if c.public.spiderbot.packed: return "到车库充电座放下机器狗。"
		if c.public.spiderbot.battery<=0: return "机器狗没电了。带电池靠近机身，按左键更换。"
		return restart
	if f.done.has("handoff"):
		if f.done.has("outside"):
			if c.public.spiderbot.get("destroyed",false): return "机器狗的画面断了，准备关门。"
			if w.preparation.robot.lost_tail(f): return "队尾听不见了。接管机器狗，沿原路开回一点。"
			if f.done.has("distance"): return "机器狗留在巷尾，保持鸣笛。"
			return "都出来了。把机器狗开进北巷。"
		if c.channel!="yard": return "切回侧院，盯着车库出口。"
		if is_instance_valid(c.optical_archive) and c.optical_archive.selected>=0: return "单击走出车库的人影，别漏掉最后一个。"
		return "盯着出口，也可以逐个单击走出来的人影。"
	if prep.get("alarm_on",false):
		var level=ceili(float(prep.alarm_energy))
		if f.world.has("watch_link"): return "别关楼下警报。各自看监控，等白环缩进金圈再按 E。"
		var action="看卧室门外，听楼梯上的脚步。"
		if f.done.has("clear"): action="门外没人了。遥控机器狗去侧院开警报。"
		elif f.world.lure.get("heard_lower",false): action="脚步声在楼下。再看一眼卧室门外。"
		if f.done.has("bot"): action="机器狗的警报响了。关掉楼下的警报。"
		return action if has_receiver else "固定警报 %d%%    /    "%level+action
	if float(prep.get("alarm_energy",100))<=0: return w.preparation.alarm_service().title
	var blocked=alarm_start_blocker(f)
	if not blocked.is_empty(): return blocked
	if c.phone_power.level()<25:
		if not c.phone_power.chargers_powered(c.public): return "床头已断电。用充电宝给手机充电。"
		return "手机快没电了。先开警报，再到床边充电。"
	if not f.done.has("fixed") and f.world.get("intrusion",{}).has("watch_until"):
		var seconds=ceili(float(f.world.intrusion.watch_until)-float(c.public.total_time))
		if seconds>0: return "它们还会盯着镜头 %d 秒。趁现在，让楼下响起来。"%seconds
		return "又开始砸门了。快把它们引到楼下。"
	return "留在自己的卧室，从这里开启楼下的警报。"

func controls(toolbar: Container=null):
	var f=c.public.five_day
	fixed_alarm_switch=null; recall_deadline=0
	if toolbar==null:
		c.paragraph(monitor_status(f))
		if not c.actions.gathering: monitor_hint=c.panel_body.get_child(-1) as Label
		if float(f.world.preparation.get("alarm_energy",100))>0:
			c.option("关闭固定警报" if f.world.preparation.get("alarm_on",false) else "开启固定警报","five_lure","alarm","")
		return
	monitor_hint=c.switchboard.hint; monitor_hint.text=monitor_status(f,true)
	fixed_alarm_switch=Button.new()
	fixed_alarm_switch.custom_minimum_size=Vector2(162,42)
	fixed_alarm_switch.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	fixed_alarm_switch.pressed.connect(press_fixed)
	toolbar.add_child(fixed_alarm_switch); toolbar.move_child(fixed_alarm_switch,1)
	c.switchboard.build_relay(toolbar)
	update_switch(f)

func press_fixed():
	var f=c.public.five_day
	if f.event!="D4-04" or c.public.spiderbot.get("destroyed",false): return
	if f.done.has("handoff") and not f.world.preparation.get("alarm_on",false):
		var now=Time.get_ticks_msec()
		if now>=recall_deadline:
			recall_deadline=now+3000
			update_switch(f)
			return
		if now<recall_deadline-2650: return
	recall_deadline=0
	# Two residents can press Close in the same beat. A late close must
	# not turn into an activation once the other handset wins the handoff.
	c.request("five_lure","handoff_view" if f.world.preparation.get("alarm_on",false) else "alarm","handbook")

func update_switch(f: Dictionary):
	var on=f.world.get("preparation",{}).get("alarm_on",false)
	var recall=f.done.has("handoff") and not on
	fixed_alarm_switch.visible=f.event=="D4-04" and Shift.remote_alarm(f) and not c.public.spiderbot.get("destroyed",false) and (not on or f.done.has("bot"))
	fixed_alarm_switch.theme_type_variation="" if recall else "PhonePrimary"
	var title="关闭固定警报" if on else "E   开启固定警报" if Shift.alarm_shortcut(f) else "开启固定警报"
	if recall: title="确认引回" if Time.get_ticks_msec()<recall_deadline else "重新引回屋内"
	if fixed_alarm_switch.text!=title: fixed_alarm_switch.text=title

func live_monitor_channel() -> String:
	var key=w.preparation.surveillance.live_channel(c)
	if key.is_empty(): return ""
	if key!="yard" and not key.begins_with("room") and key!=Shift.assigned(c): return ""
	return key

func observe_monitor():
	var current=live_monitor_channel()
	var now=float(c.public.total_time)
	if current!=view_channel:
		var previous=view_channel
		view_channel=current; view_pulse=now+.2
		if not previous.is_empty(): c.request("five_view","stop",previous)
		if not current.is_empty(): c.request("five_view","start",current)
	elif not current.is_empty() and now>=view_pulse:
		view_pulse=now+.2; c.request("five_view","pulse",current)

func handoff_and_watch():
	if not c.spiderbot.viewing() or not c.handbook.phone.device_online("monitor"):
		c.message("家庭监控连接已中断。请检查备用电源和无线网络。")
		return
	c.request("five_lure","handoff_view","")
	c.channel="yard"
	c.handbook.phone.open("monitor")

func visuals():
	var f=c.public.five_day
	if is_instance_valid(fixed_alarm_switch): update_switch(f)
	recovery.visuals()
	if c.public.five_day.event!="D4-04": return
	if is_instance_valid(monitor_hint) and monitor_hint.is_visible_in_tree():
		var relay=is_instance_valid(c.switchboard) and monitor_hint==c.switchboard.hint
		var hint=monitor_status(f,relay)
		if monitor_hint.text!=hint: monitor_hint.text=hint
	observe_monitor()
	for key in c.public.five_day.world.actors:
		var state=c.public.five_day.world.actors[key]
		if int(state.get("lower_hits",0))>int(sound_marks.get(key,0)):
			sound_marks[key]=int(state.lower_hits)
			if is_instance_valid(w.actors.get(key)): c.game.sound.spatial("door",w.actors[key].global_position,-13)
