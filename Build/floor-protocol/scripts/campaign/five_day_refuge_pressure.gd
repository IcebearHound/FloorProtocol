extends RefCounted
const Space=preload("res://scripts/campaign/campaign_space.gd")
## Existing residents reach and strike original doors; reusable stops buy time.
const DOORS={"front":"home_door","garage":"garage_front"}
const STOP_NAMES={"front":"前门插销","garage":"车库横杆"}
# Mounted overnight, not yet armed. This pose must never count as a use.
const PARKED={"uses":0,"charge":0.0,"fraction":0.0,"breached":false,"hit_at":-100.0}
const ACTORS={"siege_0":"front","well_watcher":"garage"}
const Breach=preload("res://scripts/campaign/refuge_breach.gd")
const Echo=preload("res://scripts/campaign/refuge_echo.gd")
const Carbon=preload("res://scripts/campaign/meter_record.gd")
const Household=preload("res://scripts/campaign/household_tasks.gd")
const FEEDS=["entry","yard"]
const LIVE_SECONDS=2.0
const PULSE_INTERVAL=.2
const PULSE_LEASE=.6
var OUTSIDE:
	get: return {"front":Space.point(c,"A02",Vector3(-12.86,.455,-18.15)),"garage":Space.point(c,"A02",Vector3(-16.5,.175,-17.7))}
var RETURN_ROUTE:
	get: return [Space.point(c,"A02",Vector3(-16.5,.175,-18.2)),Space.point(c,"A02",Vector3(-21,.175,-18.2)),Space.point(c,"A02",Vector3(-28,.175,-17))]
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
var c
var targets={}
var fittings={}
var sessions={}
var view_pulse=0.0
var view_channel=""
var receiver: Control
var breach=Breach.new()
func state() -> Dictionary: return c.model.data.five_day.world.get("refuge_pressure",{})
func active() -> bool: return c.model.data.five_day.event in ["D5-04","D5-05","D5-06","D5-07"]
func setup(world):
	_world=weakref(world); c=w.c; targets={}; fittings={}; sessions={}
	breach.setup(world)
	for key in DOORS:
		var source=c.targets[DOORS[key]]; var at=source.global_position-c.ORIGIN
		var pivot=c.door_pivot(DOORS[key])
		if key=="front" and is_instance_valid(pivot) and pivot.is_ancestor_of(source):
			var hinge=pivot.global_position-c.ORIGIN
			at=hinge+(at-hinge).rotated(Vector3.UP,float(pivot.get_meta("closed_angle",0))-pivot.rotation.y)
		at.y=1.39 if key=="front" else 1.29; at.z-=.32
		var target="five_refuge_"+key; targets[key]=target
		w.anchor(target,STOP_NAMES[key],at,Vector3(at.x,.5,at.z-.94))
		c.targets[target].collision_layer=0
		c.targets[target].get_child(0).shape.size=Vector3(1.14 if key=="garage" else .45,.61,.36)
		fittings[key]=preload("res://scripts/campaign/refuge_stops.gd").new()
		fittings[key].build(w.root,at,key=="garage")

func initialize():
	if c.model.data.five_day.event!="D5-04" or not state().is_empty(): return
	c.model.data.five_day.world.refuge_pressure={"doors":{},"repelled":[],"viewed":[],"alarm_seconds":0.0}
	for key in DOORS: state().doors[key]={"strength":100.0,"charge":0.0,"fraction":0.0,"uses":0,"hit_at":-100.0,"breached":false}
	# The normal story already deployed the morning crowd. Old development
	# checkpoints without it receive the same deployment, not a doorway spawn.
	w.siege.initialize("D5-01")
	c.model.record_activity("入口准备","压下昨晚装的前门插销和车库横杆，能多挡几下撞击。灯全灭了就再扣一次。",0)
func door_action(id: int,key: String):
	if c.model.data.five_day.event!="D5-04" or key not in DOORS or state().is_empty() or w.request_context(id,targets[key]).is_empty(): return
	var s=state().doors[key]
	if s.breached or s.charge>0: return
	if c.model.flag(DOORS[key]+"_open") or w.reinforcement.opening("front" if key=="front" else "shutter")>.025: c.send_message(id,"门还没合上。"); return
	if key=="front" and s.uses==0 and c.model.has_fact(Carbon.SEAL):
		s["washer"]=3
		c.model.record_activity("空户联 · 前门","铜片刚好卡进了插销。头三次撞击，铜片先受力。",id,"home_door")
	s.charge=30.0; s.uses+=1; s["pressed_by"]=id; w.commit()

# Keep the standard 30-point stop and the normal blow rhythm. This is
# a one-use part with a physical cost, not extra charge on every reset.
static func absorb(s: Dictionary):
	if s.charge<=0 or s.fraction<.98:
		s.strength=maxf(0,s.strength-2)
	elif s.get("washer",0)>0:
		s.washer-=1
	else:
		s.charge=maxf(0,s.charge-2)
func stopped(station: String) -> bool:
	if station not in DOORS.values() or c.public.five_day.event not in ["D5-04","D5-05","D5-06","D5-07"]: return false
	var door=c.public.five_day.world.get("refuge_pressure",{}).get("doors",{}).get(DOORS.find_key(station),{})
	return not door.is_empty() and (door.charge>0 or door.breached)

func door_intercept(id: int,key: String) -> bool:
	if not active() or state().is_empty(): return false
	for name in DOORS:
		if key!=DOORS[name]: continue
		if state().doors[name].breached: return true
		if state().doors[name].charge>0:
			c.send_message(id,"门闩抵住了。"); return true
	return false
func alarm(id: int):
	if not active() or w.request_context(id,"fixed_alarm").is_empty(): return
	w.underground.aid.request(id,"off" if w.underground.aid.state().alarm_on else "on")
func guard(task: String) -> String:
	if not active() or task!="delay": return ""
	var s=state()
	if s.is_empty(): return "先核对入口情况。"
	for key in DOORS:
		if not s.doors[key].breached and s.doors[key].uses==0: return "压下"+STOP_NAMES[key]+"。"
	if s.alarm_seconds<3 or s.repelled.is_empty(): return "用手机监控开外墙喇叭，让它响满 3 秒，等门外的人走远。"
	if s.viewed.is_empty(): return "打开手机监控，盯住前门或侧院，看人有没有走远。"
	if not s.viewed.any(func(key): return route_clear(str(key))): return "刚看过的入口又有人靠近。重新引开后再查看。"
	return ""
func route_clear(key: String) -> bool:
	var required="siege_0" if key=="entry" else "well_watcher"; var actor=w.actors.get(required)
	return is_instance_valid(actor) and actor.position.distance_to(OUTSIDE[ACTORS[required]])>=3 and required in state().repelled
func can_view(id: int,key: String) -> bool:
	var p=c.game.players.get(id)
	return c.model.data.five_day.event=="D5-04" and key in FEEDS and is_instance_valid(p) and not p.downed and not p.hidden and not p.traversing and not p.captured and float(c.phone_power.state(id).get("level",100))>0 and (c.phone_power.household_link(id) or c.phone_power.online(id)) and c.model.data.cameras.has(key) and Household.camera_online(c.model.data,key)

func sample_clear(session: Dictionary,now: float) -> bool:
	var clear:=route_clear(str(session.key))
	# A new occupation ends the previous clear approach. Keep watching the
	# same scene, but only fresh time can certify it after the next retreat.
	if clear!=session.was_clear: session.at=now
	session.was_clear=clear
	return clear

func viewed(id: int,action: String,key: String):
	var token:String=c.member_tokens.get(id,"")
	var session:Dictionary=sessions.get(id,{})
	var same:bool=session.get("key","")==key and session.get("token","!")==token
	if action=="stop":
		if same: sessions.erase(id)
		return
	if action not in ["start","pulse"]: return
	if token.is_empty() or not can_view(id,key):
		sessions.erase(id); return
	var now:float=c.model.data.total_time
	if action=="start" or not same or now-float(session.get("pulse",-100))>=PULSE_LEASE:
		sessions[id]={"key":key,"pulse":now,"at":now,"token":token,"was_clear":route_clear(key)}
		return
	session.pulse=now
	# Credit at a current heartbeat, never between pulses after the viewer
	# has put the monitor down. The authority still tests the actual route.
	if not sample_clear(session,now) or now-float(session.at)<LIVE_SECONDS or key in state().viewed: return
	state().viewed.append(key)
	w.commit()

func controls(toolbar: Container=null):
	if toolbar==null:
		if is_instance_valid(c.camera_feed): c.camera_feed.custom_minimum_size.y=240
		return
	receiver=preload("res://scripts/campaign/refuge_receiver.gd").new()
	c.switchboard.power.get_parent().add_child(receiver)
	receiver.install(c.camera_feed)

# The beacon and the two stops are shortcuts into the original phone.
# Nothing is registered by the shortcut itself, or by recorded pixels.
func monitor_at(target: String) -> String:
	var f=c.public.five_day
	if f.event!="D5-04" or f.done.has("delay") or not f.world.get("well_aid",{}).get("alarm_on",false): return ""
	var s=f.world.get("refuge_pressure",{})
	if s.is_empty() or c.phone_power.docked() or c.phone_power.level()<=0 or not c.handbook.phone.device_online("monitor"): return ""
	if target!="five_fixed_alarm":
		var key=targets.find_key(target)
		if key==null or s.doors[key].fraction<.98 or s.doors[key].charge<=0: return ""
	var choices=approaches(s)
	if target==targets.garage and "yard" in choices: return "yard"
	return "" if choices.is_empty() else choices.front()

# When a single approach has cleared, both the HUD and the shortcut
# prefer that camera. Otherwise either working feed is worth watching.
func approaches(s: Dictionary) -> Array:
	var online=[]
	var clear=[]
	for lens in FEEDS:
		if not c.public.cameras.has(lens) or not Household.camera_online(c.public,lens): continue
		online.append(lens)
		if ("siege_0" if lens=="entry" else "well_watcher") in s.repelled: clear.append(lens)
	return online if clear.is_empty() else clear

func monitor_hint(target: String) -> String:
	var lens=monitor_at(target)
	return "" if lens.is_empty() else "[ R ] "+("侧院" if lens=="yard" else "门前")+"监控"

func open_monitor(target: String) -> bool:
	var lens=monitor_at(target)
	if lens.is_empty(): return false
	c.channel=lens
	c.handbook.open("monitor")
	return true

func live_monitor_channel() -> String:
	if c.public.five_day.event!="D5-04" or c.paused or c.failure or c.modal_key!="handbook" or c.handbook.page!="monitor" or not c.panel.visible: return ""
	var feed=c.camera_feed
	if not is_instance_valid(feed) or not feed.is_visible_in_tree(): return ""
	if is_instance_valid(c.optical_archive) and c.optical_archive.selected>=0: return ""
	var key:String=c.channel
	if key not in FEEDS or not c.public.cameras.has(key) or not Household.camera_online(c.public,key): return ""
	var view=c.optical_views.get(key)
	if not is_instance_valid(view) or view.render_target_update_mode!=SubViewport.UPDATE_ALWAYS or feed.texture!=view.get_texture(): return ""
	# A scrolled-away texture can be visible in the tree but have no pixels
	# in the player's viewport or in the monitor's scrolling clip.
	var shown:Rect2=feed.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,feed.size)
	shown=shown.intersection(feed.get_viewport_rect())
	var parent:Control=feed.get_parent_control()
	while is_instance_valid(parent) and shown.has_area():
		if parent.clip_contents:
			shown=shown.intersection(parent.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,parent.size))
		parent=parent.get_parent_control()
	return key if shown.has_area() else ""

func observe_monitor():
	var current:=live_monitor_channel()
	if c.public.five_day.event=="D5-04" and c.modal_key=="handbook" and c.handbook.page=="monitor" and is_instance_valid(c.switchboard):
		var f=c.public.five_day
		var s=f.world.get("refuge_pressure",{})
		var hint=""
		var replay=is_instance_valid(c.optical_archive) and c.optical_archive.selected>=0
		if is_instance_valid(receiver) and not s.is_empty():
			receiver.read(f,current,replay,float(c.public.total_time),LIVE_SECONDS)
		if f.done.has("delay"): hint="回卫生间装箱"
		elif not s.is_empty():
			var step=next_step()
			if replay: hint="切回实时镜头再看"
			elif is_instance_valid(c.switchboard.speaker) and c.switchboard.speaker.visible: hint="按 E 开外墙喇叭，把人引离家门"
			elif not step.key.is_empty(): hint=step.title
			elif current.is_empty(): hint="切到门前或侧院"
			elif ("siege_0" if current=="entry" else "well_watcher") in s.repelled: hint="保持画面"
			elif not s.repelled.is_empty(): hint="切到侧院看" if current=="entry" else "切到门前看"
			else: hint="等脚步声走远"
		if c.switchboard.hint.text!=hint: c.switchboard.hint.text=hint
	var now:float=c.public.total_time
	if current!=view_channel:
		var previous:String=view_channel
		view_channel=current
		view_pulse=now+PULSE_INTERVAL
		if not previous.is_empty(): c.request("five_view","stop",previous)
		if not current.is_empty(): c.request("five_view","start",current)
	elif not current.is_empty() and now>=view_pulse:
		view_pulse=now+PULSE_INTERVAL
		c.request("five_view","pulse",current)

# The two callers use the pavement on different sides of the same bend.
# Otherwise they occupy practically the same millimetre at the alarm.
func return_point(side: String,leg: int) -> Vector3:
	return RETURN_ROUTE[leg]+(Vector3(0,0,.81) if side=="front" else Vector3.ZERO)

func wait_at_shutter(body,actor: Dictionary,delta: float) -> bool:
	# On a loaded breach the open flag precedes the actual slats. If a
	# shoulder is inside the safety margin, the shutter correctly refuses
	# to move. Back out on the SAME side, never push through the leaf.
	var gate=c.door_pivot("garage_front")
	if not is_instance_valid(gate) or float(gate.get_meta("opening",0.))>=.98: return false
	var away=body.global_position-gate.global_position
	if absf(away.x)>1.8 or absf(away.z)>.68: return false
	var at=body.global_position
	at.z=gate.global_position.z+(.65 if away.z>=0 else -.65)
	body.move_direct(at,delta,.025)
	body.rotation.y=PI if away.z>=0 else 0.
	strike_person(body,actor)
	return true

func move(key: String,body,actor: Dictionary,delta: float) -> bool:
	if not active() or key not in ACTORS or state().is_empty(): return false
	# Do not stage a second intruder through the opening or replay a blow
	# on top of the scripted one. The lead is advanced by breach.tick.
	if not breach.live.is_empty():
		body.velocity=Vector3.ZERO; body.moving=false; body.avatar.locomotion="idle"
		return true
	var side=ACTORS[key]; var s=state().doors[side]; var alarm_on=w.underground.aid.state().get("alarm_on",false)
	body.precise_steps=true; body.max_step=.48; body.travel_speed=1.2 if alarm_on else .65
	var goal=OUTSIDE[side]
	if s.get("reply_at",-1.)>=0 and (alarm_on or body.position.distance_to(goal)>.5):
		s.reply_at=-1. # The source has left. Don't finish the phrase from an empty doorway.
	if alarm_on:
		var leg=clampi(int(actor.get("refuge_leg",0)),0,RETURN_ROUTE.size()-1)
		goal=return_point(side,leg)
		if body.position.distance_to(goal)<.3: actor.refuge_leg=mini(leg+1,RETURN_ROUTE.size()-1)
		# An early alarm can turn someone at the corner before a first hit.
		# Count the diversion only after they physically pass the return bend.
		var turned=actor.get("refuge_arrived",false) or leg>=2
		if turned and body.position.distance_to(OUTSIDE[side])>3 and key not in state().repelled: state().repelled.append(key)
	else:
		var leg=clampi(int(actor.get("refuge_leg",0)),0,RETURN_ROUTE.size()-1)
		if leg>0:
			goal=return_point(side,leg-1)
			if body.position.distance_to(goal)<.3: actor.refuge_leg=leg-1
		elif s.breached:
			if side=="garage" and not actor.get("refuge_inside",false) and wait_at_shutter(body,actor,delta): return true
			goal=(c.Layout.home_point(c,"EntryInside")-c.ORIGIN) if side=="front" else Space.point(c,"A02",Vector3(-16.5,.175,-22))
			if body.position.distance_to(goal)<.5: actor.refuge_inside=true
			if actor.get("refuge_inside",false):
				var target=null
				for p in c.game.players.values():
					if not p.downed and not p.hidden and not protected(p): target=p; break
				if target!=null: body.travel_speed=1.55; body.travel(c,target.global_position,delta); strike_person(body,actor); return true
				# Continue physically into the hall after everyone shelters. The
				# closed original bathroom door remains the barrier; no damage through it.
				var hall=c.targets.bath_door.global_position+Vector3(0,0,.75 if side=="front" else 1.62)
				hall.y=c.ORIGIN.y+.57; body.travel(c,hall,delta); return true
	body.move_direct(c.ORIGIN+goal,delta)
	if not alarm_on and key in state().repelled and body.position.distance_to(OUTSIDE[side])<3:
		state().repelled.erase(key)
	if not alarm_on and body.position.distance_to(OUTSIDE[side])<.4 and not s.breached:
		actor.refuge_arrived=true
		if c.model.flag(DOORS[side]+"_open"):
			s.breached=true
		elif side=="front" and Echo.calling(s,c.model.data.five_day,c.model.data.total_time):
			var age=float(c.model.data.total_time)-float(s.reply_at)
			for beat in Echo.replies(c.model.data.five_day):
				if age-delta<beat and age>=beat: body.play_action("attack",.33)
		elif float(c.model.data.total_time)-float(s.hit_at)>=Echo.interval(s,side=="garage"):
			s.hit_at=c.model.data.total_time; body.play_action("attack",.7)
			absorb(s)
			if s.strength<=0:
				s.breached=true; w.set_door(DOORS[side],true)
				if side=="front": c.model.data.flags.home_door_angle=preload("res://scripts/campaign/door_swing.gd").opening_angle(c.door_pivot("home_door"),c.targets.home_door,body.global_position)
	strike_person(body,actor); return true
func protected(p) -> bool:
	if not breach.live.is_empty(): return true
	return c.Layout.in_bathroom(c,p.global_position) and not c.model.flag("bath_door_open") and absf(c.door_pivot("bath_door").rotation.y)<.05
func strike_person(body,actor: Dictionary):
	for p in c.game.players.values():
		if p.downed or p.hidden or p.traversing or protected(p): continue
		body.pursuit.present_target(c,body,p,1.25,20)
func tick(delta: float):
	if not active() or state().is_empty(): return
	var dt=clampf(delta,0,.25)
	for key in state().viewed.duplicate():
		if not route_clear(str(key)): state().viewed.erase(key)
	var now:float=c.model.data.total_time
	for id in sessions.keys():
		var session:Dictionary=sessions[id]
		if session.token!=c.member_tokens.get(id,"!") or now-float(session.pulse)>=PULSE_LEASE or not can_view(int(id),str(session.key)):
			sessions.erase(id); continue
		sample_clear(session,now)
	if w.underground.aid.state().get("alarm_on",false): state().alarm_seconds=minf(3,state().alarm_seconds+dt)
	for key in DOORS:
		var s=state().doors[key]; s.fraction=move_toward(float(s.fraction),1.0 if s.charge>0 else 0.0,dt*1.5)
		if s.fraction>=1. or s.charge<=0: s.erase("pressed_by")
		if s.breached: c.model.data.flags[DOORS[key]+"_open"]=true
# The interaction point stays on the closed frame. The hardware follows
# the moving leaf; the rigid rail parks under the roller instead of winding up.
func follow_leaf(key: String,pivot: Node3D,base: Vector3):
	var part=fittings[key]
	if key=="front":
		var swing=pivot.rotation.y-float(pivot.get_meta("closed_angle",0))
		var hinge=pivot.global_position-c.ORIGIN
		part.position=hinge+(base-hinge).rotated(Vector3.UP,swing)
		part.rotation.y=PI+swing
	else:
		var travel=float(pivot.get_meta("opening",0))*(float(pivot.get_meta("shutter_height",0))+.42)
		var limit=maxf(0.,pivot.global_position.y-c.ORIGIN.y-base.y-.48)
		part.position=base+Vector3.UP*minf(travel,limit)

func visuals():
	var f=c.public.five_day; var s=f.world.get("refuge_pressure",{})
	observe_monitor()
	var idle=PARKED if f.event in ["D5-01","D5-02","D5-03","D5-04"] else {}
	for key in targets:
		var door=s.get("doors",{}).get(key,idle)
		var pivot=c.door_pivot(DOORS[key])
		var anchor=c.targets[targets[key]]
		var part=fittings[key]
		part.present(door,c.public.total_time,is_instance_valid(pivot),Echo.replies(f) if key=="front" and door.get("reply_at",-1.)>=0 else [])
		if part.visible: follow_leaf(key,pivot,anchor.position)
		var closed=part.visible and not c.public.flags.get(DOORS[key]+"_open",false) and w.reinforcement.opening("shutter" if key=="garage" else "front")<=.025
		anchor.collision_layer=4 if f.event=="D5-04" and not s.is_empty() and closed else 0

# Only the operator whose press was accepted works the door stop.
# The same fraction drives both the moving part and the sleeve.
func grip(p) -> Dictionary:
	var f=c.public.five_day
	var doors=f.world.get("refuge_pressure",{}).get("doors",{})
	for key in doors:
		var bolt=doors[key]
		if int(bolt.get("pressed_by",0))!=p.peer_id or not fittings.has(key) or not fittings[key].visible: continue
		var t=float(bolt.fraction)
		if t>0. and t<1.:
			return {"part":fittings[key].grip,"stop":true,"age":clampf(t*.69,.0,.14) if t<.76 else lerpf(.2,.37,(t-.76)/.24)}
	var bar=f.world.get("hatch_brace",{})
	if bar.get("mode","")=="carried" and int(bar.holder)==p.peer_id and w.local_hold=="bar":
		var t=float(f.holds.get("bar",{}).get("progress",0))
		if t>0. and is_instance_valid(w.underground.brace.body):
			return {"part":w.underground.brace.body,"age":minf(t,.14) if t<2.8 else minf(.37,t-2.6)}
	return {}

func hint(key: String) -> String:
	var door=c.public.five_day.world.get("refuge_pressure",{}).get("doors",{}).get(key,{})
	if door.is_empty(): return ""
	if door.charge>0:
		var monitor=monitor_hint(targets[key])
		if monitor.is_empty() and key=="front" and door.fraction>=.98 and c.near_peephole(): return "[ 左键 ] 看猫眼"
		return monitor
	return "[ E ] "+("重新扣紧" if door.uses>0 else "压下")+STOP_NAMES[key]

func next_step() -> Dictionary:
	var f=c.public.five_day
	var s=f.world.get("refuge_pressure",{})
	if s.is_empty(): return {}
	var assault=breach.view()
	if not assault.is_empty():
		if assault.has("grace"):
			var spare=f.world.get("hatch_brace",{})
			var timer=" · %d 秒后自动关门"%ceili(assault.grace)
			if spare.get("mode","")=="carried" and spare.holder==c.game.local_player.peer_id and int(f.world.reserve.goods.get("parts",0))>=2:
				return {"key":w.physical_key("hatch"),"title":"按住 E 装黄环杆"+timer}
			var message="取黄环杆或关门" if w.underground.brace.available(f) else "等同伴装杆或关门" if spare.get("mode","")=="carried" else "关上内门"
			return {"key":"bath_door","title":message+timer}
		return {"key":"","title":"抵住内门或撤到活地板"}
	if not f.done.has("delay"):
		for key in DOORS:
			var door=s.doors[key]
			if door.breached or door.uses>0: continue
			var opened=c.public.flags.get(DOORS[key]+"_open",false)
			var title="关上前门" if key=="front" else "合上车库卷帘"
			if not opened: title="压下"+STOP_NAMES[key]
			return {"key":DOORS[key] if opened else targets[key],"title":title}
		var prep=f.world.get("preparation",{})
		var need_alarm=not f.world.get("well_aid",{}).get("alarm_on",false) and (s.repelled.is_empty() or s.alarm_seconds<3)
		var empty=need_alarm and float(prep.get("alarm_energy",0))<=0
		var dark=not Household.cameras_online(c.public) and prep.get("backup_connected",false)
		if (empty or dark) and w.preparation.cells()<=0 and w.preparation.box_cells()>0:
			return {"key":"five_lower_stock","title":"从储备箱取一节电池"}
		if dark: return {"key":"pantry","title":"到厨房给监控换电池"}
		if need_alarm:
			var remote=w.underground.aid.phone_step(f)
			if not remote.is_empty(): return remote
			return {"key":"five_fixed_alarm","title":"给一楼警报器换电池" if empty else "在一楼警报器上开外墙喇叭"}
		if c.phone_power.docked(): return {"key":c.phone_power.state().source,"title":"取回手机，看看门外"}
		if c.phone_power.dropped(): return {"key":"","title":"捡起手机，看看门外"}
		if c.phone_power.level()<=0: return {"key":"","title":"手机没电了，先充电"}
		if not c.phone_power.household_link() and not c.phone_power.online():
			return {"key":"","title":"检查手机的家庭网络连接","phone":"settings"}
		var choices=approaches(s)
		if choices.is_empty(): return {"key":"pantry","title":"检查监控供电"}
		var instruction="Tab 看门前或侧院，等人走远" if choices.size()>1 else "Tab 看%s监控，等人走远"%("侧院" if choices.front()=="yard" else "门前")
		return {"key":"","title":instruction,"phone":"monitor","channel":choices.front()}
	var player=c.game.local_player
	if not f.done.has("cache"):
		if c.Domestic.radio_location(c.public)=="living": return w.refuge_radio.recovery(c.public,player.peer_id)
		var gap=w.preparation.reserve.first_gap(c.public,player.peer_id)
		return {"key":"five_lower_stock","title":"到洗衣机旁封好储备箱" if gap.is_empty() else "一楼储备箱 · "+gap}
	var opened=c.public.flags.get("bath_door_open",false)
	if not c.Layout.in_bathroom(c,player.global_position):
		return {"key":"bath_door","title":"进一楼卫生间" if opened else "打开内门，进一楼卫生间"}
	var bar=f.world.get("hatch_brace",{})
	if opened and bar.get("mode","")=="carried" and bar.holder==player.peer_id and int(f.world.reserve.goods.get("parts",0))>=2:
		return {"key":w.physical_key("hatch"),"title":"对准活地板按住 E 装黄环杆"}
	for ally in c.game.players.values():
		if ally.downed: return {"key":"bath_door","title":"先扶起倒地的同伴"}
		if ally.hidden: return {"key":"bath","title":"等同伴离开藏身处，到卫生间集合"}
		if ally.traversing or not c.Layout.in_bathroom(c,ally.global_position):
			return {"key":"bath_door","title":"等同伴进屋再关门" if opened else "打开内门，让同伴进来"}
	if not opened:
		# The breach owns the closed leaf. Never lead a solo player back
		# to the handle to let an imaginary teammate in.
		return {"key":"bath","title":"留在屋里，听门外的动静"}
	return {"key":"bath_door","title":"关上内门，或先取箱旁的黄环杆" if w.underground.brace.available(f) else "关上卫生间内门"}

func restore():
	breach.restore()
	targets={}; fittings={}; sessions={}; view_pulse=0.0; view_channel=""; receiver=null
static func valid(s: Variant) -> bool:
	if not s is Dictionary or not s.get("doors") is Dictionary or s.doors.size()!=2 or not s.get("repelled") is Array or not s.get("viewed") is Array: return false
	if not (s.get("alarm_seconds") is int or s.get("alarm_seconds") is float) or not is_finite(float(s.alarm_seconds)) or s.alarm_seconds<0 or s.alarm_seconds>3: return false
	for key in DOORS:
		var d=s.doors.get(key)
		if not d is Dictionary or not d.get("breached") is bool: return false
		for field in ["strength","charge","fraction","uses","hit_at"]:
			if not (d.get(field) is int or d.get(field) is float) or not is_finite(float(d[field])): return false
		for field in ["pressed_by","reply_at"]:
			if d.has(field) and (not (d[field] is int or d[field] is float) or not is_finite(float(d[field]))): return false
		if d.has("pressed_by") and (d.pressed_by<=0 or d.pressed_by!=floor(d.pressed_by)): return false
		if d.has("reply_at") and (key!="front" or (d.reply_at<0 and d.reply_at!=-1)): return false
		if d.has("washer"):
			var n=d.washer
			if key!="front" or not (n is int or n is float) or not is_finite(n) or n!=floor(n) or n<0 or n>3: return false
			if d.uses<1 or (n>0 and (d.uses!=1 or d.charge!=30)): return false
		if d.strength<0 or d.strength>100 or d.charge<0 or d.charge>30 or d.fraction<0 or d.fraction>1 or d.uses<0 or d.uses!=floor(d.uses): return false
		if d.charge>0 and d.uses==0 or d.strength==0 and not d.breached: return false
	if s.has("breach") and s.breach!="threshold" and s.breach not in Breach.RESULTS: return false
	if s.has("intruder") and (not s.intruder is String or not s.intruder.begins_with("siege_")): return false
	for key in s.repelled:
		if key not in ACTORS: return false
	for key in s.viewed:
		if key not in ["entry","yard"]: return false
	return s.repelled.size()<=2 and s.viewed.size()<=2 and (s.repelled.size()<2 or s.repelled[0]!=s.repelled[1]) and (s.viewed.size()<2 or s.viewed[0]!=s.viewed[1])
