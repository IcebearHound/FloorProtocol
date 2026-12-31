extends RefCounted
## Visible humans remain vulnerable; lost robot control must not destroy the tool.
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
	set(value): _world=weakref(value)
var c
func setup(world): w=world; c=w.c

func viable(p) -> bool:
	return is_instance_valid(p) and not p.downed and not p.hidden and not p.captured and not p.traversing

func move(body: CharacterBody3D,state: Dictionary,delta: float) -> bool:
	var f=c.model.data.five_day; var s=f.world.lure; var now=float(c.model.data.total_time)
	if f.branches.get("safe_repair_complete",false): return false
	var target=null; var distance=7.0 if s.source=="none" else 4.0
	for p in c.game.players.values():
		if not viable(p) or absf(p.global_position.y-body.global_position.y)>1.5: continue
		var gap=p.global_position.distance_to(body.global_position)
		if gap<distance and c.game.clear_line(body.global_position+Vector3.UP*1.1,p.global_position+Vector3.UP*1.1): target=p; distance=gap
	if target!=null:
		state["human_target"]=target.peer_id; state["human_token"]=c.member_tokens.get(target.peer_id,"")
		state["human_until"]=now+2.5
		var at=target.global_position-c.ORIGIN; state["human_last"]=[at.x,at.y,at.z]
		if state.phase!="lure_chase":
			state.phase="lure_chase"; s.heard_lower=false
			c.send_message(target.peer_id,"它看见你了。退回房内关门，隔断视线；队友可重新启用固定警报协助。")
	if state.phase!="lure_chase":
		if now<float(state.get("escape_until",0)): body.moving=false; return true
		return false
	var p=c.game.players.get(int(state.get("human_target",0)))
	if not viable(p) or c.member_tokens.get(int(state.get("human_target",0)),"!")!=state.get("human_token","") or now>float(state.get("human_until",0)):
		state["human_target"]=0; w.lure.resume_actor(body,state); return false
	body.precise_steps=true; body.max_step=.38 if body.position.y>1.2 else .48; body.travel_speed=3.5
	body.avatar.locomotion="run"
	var at=state.human_last
	body.travel(c,c.ORIGIN+Vector3(at[0],at[1],at[2]),delta)
	body.pursuit.present_target(c,body,p,1.45)
	return true

# A monitor break is not time missing. Match the original resident, even
# when their new connection has a different number. This grants no inputs.
func update_pilot(s: Dictionary,roster: Dictionary,players: Dictionary,delta: float) -> bool:
	var token=s.get("pilot_token","")
	if not token.is_empty():
		for id in players:
			if roster.get(id,"")==token and viable(players[id]):
				s["pilot"]=int(id); s["uncontrolled"]=0.0
				return false
	s["uncontrolled"]=float(s.get("uncontrolled",0))+delta
	return true

func tick(delta: float):
	var f=c.model.data.five_day; var s=f.world.lure; var bot=c.spiderbot.actor; var robot=c.model.data.spiderbot
	if s.source!="bot" or not is_instance_valid(bot) or f.done.has("signal"): return
	var now=float(c.model.data.total_time)
	if not c.spiderbot.sessions.is_empty():
		s["pilot"]=int(c.spiderbot.sessions.keys()[0]); s["pilot_token"]=c.member_tokens.get(int(s.pilot),"")
	var lost=update_pilot(s,c.member_tokens,c.game.players,delta)
	# Deliberately releasing controls to watch the yard or close doors is
	# normal solo play. Only loss of the pilot identity, packing or low charge
	# invokes the fallback; elapsed idle time alone never recalls the threats.
	var emergency=robot.packed or robot.battery<10 or (lost and float(s.get("uncontrolled",0))>3)
	if emergency and not f.done.has("close") and float(f.world.preparation.alarm_energy)>0 and bot.position.distance_to(w.preparation.ALARM)<w.preparation.ALARM_RADIUS and w.lure.fixed_audible():
		w.lure.start_fixed()
		s["recovery_reason"]="controller" if lost else "battery" if robot.battery<10 else "idle"
		var notice="诱导控制中断，固定警报已接管。先确认它们回到楼下，再接手遥控。"
		if robot.battery<10 and not robot.packed:
			notice="固定警报已接管。趁机器狗还有电，开回车库充电。底座断电可换电池。"
			if robot.battery<=0: notice="固定警报已接管。确认安全后，带电池靠近机器狗按左键更换。"
		c.send_message(0,notice); w.commit(); return
	# Out of range (or after the doors close) the speaker cannot take over.
	# A departed pilot must not keep the remaining crew assigned to doors.
	if lost and float(s.get("uncontrolled",0))>3 and int(s.get("pilot",0))!=0:
		s["pilot"]=0; s.erase("pilot_token")
		if f.done.has("outside") and not f.done.has("distance") and not robot.packed and robot.battery>0:
			c.send_message(0,"遥控已断开。按 Tab 接管机器狗，让它继续鸣笛。")
		w.commit()
	# A short stagger creates a real driving opportunity before the authored
	# minimum-distance outcome. No teleport, replacement bot or free battery.
	if not f.done.has("distance") and now>=float(s.get("escape_cooldown",0)) and f.world.preparation.get("bot_alarm",false):
		var close=[]
		for key in w.intrusion.members():
			if is_instance_valid(w.actors.get(key)) and w.actors[key].global_position.distance_to(bot.global_position)<1.6: close.append(key)
		if not close.is_empty():
			for key in close: f.world.actors[key]["escape_until"]=now+3
			s["escape_cooldown"]=now+12; s["escape_count"]=int(s.get("escape_count",0))+1
			var cue="它们停了一下。趁现在，往北巷开！" if f.done.has("outside") else "先别开走。看侧院监控，等最后一个出来。"
			c.send_message(0,cue,"activity")
