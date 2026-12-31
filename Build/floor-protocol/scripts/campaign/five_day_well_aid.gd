extends RefCounted
const Space=preload("res://scripts/campaign/campaign_space.gd")
## One shared alarm battery; actual exterior sound and physical resident motion.
const ACTOR="well_watcher"
var ROUTE:
	get: return [Space.point(c,"A02",Vector3(-28,.175,-17)),Space.point(c,"A02",Vector3(-20.95,.175,-18.2)),Space.point(c,"A02",Vector3(-20.95,.175,-26.60))]
var SPEAKER:
	get: return Space.point(c,"A02",Vector3(-28,1.1,-17))
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
var c
var sound: AudioStreamPlayer3D
var alarm_model: Node3D
func setup(world):
	_world=weakref(world); c=w.c
	w.anchor("five_service_alarm","外墙喇叭 · 与楼下警报器共用电池",SPEAKER,ROUTE[0])
	alarm_model=w.Assets.instantiate("fixed_alarm"); w.root.add_child(alarm_model); alarm_model.name="ServiceAlarmBeacon"; alarm_model.position=SPEAKER-Vector3.UP*.105
	alarm_model.fit_floor_stand(SPEAKER.y-.105-ROUTE[0].y)
	c.targets.five_service_alarm.collision_layer=0
	sound=AudioStreamPlayer3D.new(); w.root.add_child(sound); sound.position=SPEAKER; sound.stream=load("res://assets/audio/bell.wav"); sound.bus="SFX"; sound.max_distance=24; sound.unit_size=7; sound.volume_db=-13
func state() -> Dictionary: return c.model.data.five_day.world.get("well_aid",{})
func initialize():
	var f=c.model.data.five_day
	if f.event not in ["D4-02","D5-01","D5-02","D5-03","D5-04"]: return
	if state().is_empty(): f.world.well_aid={"alarm_on":false,"toward":false,"waypoint":0}
	if f.event.begins_with("D5-") and not f.world.actors.has(ACTOR): w.spawn_actor(ACTOR,2,ROUTE[0],"well_wait")

# The PA has one battery and one output, regardless of which control sent
# the instruction. A remote press is START, never a toggle or a task receipt.
static func can_start(f: Dictionary) -> bool:
	if f.get("event","") not in ["D5-03","D5-04"] or f.get("failed",false): return false
	if f.event=="D5-04" and f.done.has("delay"): return false
	var yard=f.get("world",{}).get("well_aid",{})
	return not yard.is_empty() and not yard.alarm_on and f.get("items",{}).get("fixed_alarm",false) and float(f.world.get("preparation",{}).get("alarm_energy",0))>0

func connected(id: int) -> bool:
	var phone=c.phone_power
	return phone.carried(id) and phone.level_for(id)>0 and (phone.household_link(id) or phone.online(id))

func phone_step(f: Dictionary) -> Dictionary:
	if not can_start(f) or not connected(c.game.multiplayer.get_unique_id()): return {}
	var lens="yard" if f.event=="D5-03" else "entry"
	var other="entry" if lens=="yard" else "yard"
	if not c.public.cameras.has(lens) or (not c.Household.camera_online(c.public,lens) and c.public.cameras.has(other) and c.Household.camera_online(c.public,other)):
		lens=other
	if not c.public.flags.get("terminal_unlocked",false) or not c.public.cameras.has(lens):
		return {"key":"","phone":"terminal","title":"Tab 打开家庭，开外墙喇叭"}
	return {"key":"","phone":"monitor","channel":lens,"title":"Tab 打开监控，E 开外墙喇叭"}

func start_from_phone(id: int,event: String):
	var f=c.model.data.five_day
	if f.event!=event or not can_start(f) or not c.active or c.map_kind!="home": return
	if c.member_tokens.get(id,"").is_empty() or (id!=1 and not c.ready_peers.has(id)): return
	var p=c.game.players.get(id)
	if not c.phone_power.can_operate(id) or p.traversing or p.captured or p.lift_riding or p.dev_flying or p.dev_noclip or p.death_until>c.game.state.elapsed: return
	if not connected(id):
		c.send_message(id,"手机没连上。可以直接用屋里的开关。")
		return
	set_output(id,true)

func request(id: int,action: String):
	var p=c.game.players.get(id); var f=c.model.data.five_day
	if f.event not in ["D4-02","D5-03","D5-04"] or state().is_empty() or not is_instance_valid(p) or p.downed or p.hidden or p.traversing: return
	var prep=f.world.get("preparation",{})
	if f.event=="D4-02":
		if action!="preview" or not f.done.has("alarm") or not c.Reach.accessible(p,c.targets.five_fixed_alarm): return
		action="off" if state().alarm_on else "on"; state()["preview_seconds"]=0.0
	if action=="battery":
		if not c.Reach.accessible(p,c.targets.five_fixed_alarm) or prep.is_empty(): return
		if not w.preparation.low_alarm(prep): c.send_message(id,"固定警报电量充足，保留电池。"); return
		if not c.model.spend("battery"): c.send_message(id,"先从一楼储备取回一节电池，再到固定警报旁更换。"); return
		prep.alarm_energy=100.0; w.commit()
		if c.panel.visible and c.modal_key=="five_fixed_alarm": c.open_panel("five_fixed_alarm")
		return
	if action not in ["on","off"] or (f.event=="D5-03" and not w.underground.watch.permitted(c.model.data,p)): return
	if f.event=="D5-04" and not c.Reach.accessible(p,c.targets.five_fixed_alarm): return
	if action=="on":
		if not f.items.get("fixed_alarm",false) or float(prep.get("alarm_energy",0))<=0: c.send_message(id,"固定警报无可用电量。到屋内警报器旁用一节备用电池更换。"); return
	set_output(id,action=="on")

func set_output(id: int,enabled: bool):
	var f=c.model.data.five_day
	if enabled: f.world.preparation.alarm_on=false
	state().alarm_on=enabled
	w.commit()
	if f.event=="D5-04": c.send_message(id,"外墙喇叭响了，留意门前和侧院。" if enabled else "外墙喇叭关了。")

func panel(key: String) -> bool:
	if key!="five_fixed_alarm": return false
	if not c.actions.gathering: preload("res://scripts/campaign/alarm_face.gd").new().open(c)
	return true

func reset_attempt():
	if not state().is_empty(): state().alarm_on=false
func tick(delta: float):
	var s=state()
	if s.is_empty(): return
	var f=c.model.data.five_day; var prep=f.world.get("preparation",{})
	if f.event not in ["D4-02","D5-03","D5-04"]: s.alarm_on=false; return
	if f.event=="D4-02" and s.alarm_on:
		if prep.get("alarm_on",false): s.alarm_on=false; return
		s["preview_seconds"]=minf(3,float(s.get("preview_seconds",0))+clampf(delta,0,.25))
		if s.preview_seconds>=3: s.alarm_on=false
	if s.alarm_on:
		prep.alarm_energy=maxf(0,float(prep.get("alarm_energy",0))-clampf(delta,0,.25)*w.preparation.ALARM_DRAIN)
		if prep.alarm_energy<=0: s.alarm_on=false
func move(body,actor: Dictionary,delta: float):
	var s=state()
	if s.is_empty(): return
	var f=c.model.data.five_day
	var inward=f.event=="D5-03" and w.underground.repair.state().get("inserted",false) and not s.alarm_on
	if inward!=s.toward:
		s.waypoint=clampi(int(s.waypoint)+(1 if inward else -1),0,ROUTE.size()-1); s.toward=inward
	var goal=c.ORIGIN+ROUTE[int(s.waypoint)]
	# Refuge pressure can leave this body indoors. Follow doors around room walls.
	body.travel_speed=1.45 if s.alarm_on else .8; body.travel(c,goal,delta)
	if body.global_position.distance_to(goal)<.25: s.waypoint=clampi(int(s.waypoint)+(1 if inward else -1),0,ROUTE.size()-1)
	actor.phase="well_approach" if inward else "well_alarm" if s.alarm_on else "well_wait"
	# street_hunt owns sight, pursuit and melee even before the module
	# is inserted; this patrol resumes when the runner breaks contact.
func visuals():
	if not is_instance_valid(sound): return
	var f=c.public.five_day; var s=f.world.get("well_aid",{})
	var prep=f.world.get("preparation",{})
	var installed=bool(prep.get("stock_received",false)) or bool(f.get("items",{}).get("fixed_alarm",false))
	var active=installed and f.event in ["D4-02","D5-03","D5-04"] and s.get("alarm_on",false) and float(prep.get("alarm_energy",0))>0
	if is_instance_valid(alarm_model): alarm_model.present(installed,active,float(c.public.total_time))
	if active and not sound.playing: sound.play()
	elif not active and sound.playing: sound.stop()
func restore(): sound=null; alarm_model=null
static func valid(s: Variant) -> bool:
	if not s is Dictionary or not s.get("alarm_on") is bool or not s.get("toward") is bool: return false
	if s.has("preview_seconds"):
		var elapsed=s.preview_seconds
		if not (elapsed is int or elapsed is float) or not is_finite(float(elapsed)) or elapsed<0 or elapsed>3: return false
	var index=s.get("waypoint")
	return (index is int or index is float) and is_finite(float(index)) and index==floor(index) and index>=0 and index<3
