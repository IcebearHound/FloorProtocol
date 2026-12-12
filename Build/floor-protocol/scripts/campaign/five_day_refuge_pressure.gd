extends RefCounted
const Space=preload("res://scripts/campaign/campaign_space.gd")
## Existing residents reach and strike original doors; reusable stops buy time.
const DOORS={"front":"home_door","garage":"garage_front"}
const ACTORS={"siege_0":"front","well_watcher":"garage"}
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
var labels={}
var rod: Node3D
var sessions={}
var view_pulse=0.0
var view_channel=""
func state() -> Dictionary: return c.model.data.five_day.world.get("refuge_pressure",{})
func active() -> bool: return c.model.data.five_day.event in ["D5-04","D5-05","D5-06","D5-07"]
func setup(world):
	_world=weakref(world); c=w.c; targets={}; labels={}; sessions={}
	for key in DOORS:
		var source=c.targets[DOORS[key]]; var at=source.global_position-c.ORIGIN
		at.y=1.0; at.z-=.45
		var target="five_refuge_"+key; targets[key]=target
		w.anchor(target,"前门内侧 · 可复位门挡" if key=="front" else "车库内侧 · 可复位落杆",at,at+Vector3(0,-.5,-.65),"door_wedge" if key=="front" else "")
		var label=Label3D.new(); w.root.add_child(label); label.position=at+Vector3.UP*.6; label.font=load("res://assets/fonts/NotoSansCJKsc-Regular.otf"); label.font_size=20; label.pixel_size=.002; label.billboard=BaseMaterial3D.BILLBOARD_ENABLED; labels[key]=label
		if key=="garage":
			rod=Node3D.new(); w.root.add_child(rod); rod.position=at+Vector3(-.9,-.15,.15)
			var source_pipe=preload("res://scripts/asset_library.gd").new().instantiate("urban/pipe"); w.root.add_child(source_pipe); source_pipe.global_transform=Transform3D.IDENTITY
			w.underground.well.fitted(source_pipe,rod,Vector3(.065,1.8,.065),Vector3(-.0325,0,-.0325)); source_pipe.free()
			rod.add_child(w.Assets.instantiate("refuge_stop_mount"))
func initialize():
	if c.model.data.five_day.event!="D5-04" or not state().is_empty(): return
	c.model.data.five_day.world.refuge_pressure={"doors":{},"repelled":[],"viewed":[],"alarm_seconds":0.0}
	for key in DOORS: state().doors[key]={"strength":100.0,"charge":0.0,"fraction":0.0,"uses":0,"hit_at":-100.0,"breached":false}
	# The normal story already deployed the morning crowd. Old development
	# checkpoints without it receive the same deployment, not a doorway spawn.
	w.siege.initialize("D5-01")
	c.model.record_activity("入口准备","前门与车库内侧可安放止挡。收好物资，退向一楼卫生间。",0)
func door_action(id: int,key: String):
	if c.model.data.five_day.event!="D5-04" or key not in DOORS or state().is_empty() or w.request_context(id,targets[key]).is_empty(): return
	var s=state().doors[key]
	if s.breached: c.send_message(id,"这处入口已经被冲开，先沿室内退路进卫生间。"); return
	if c.model.flag(DOORS[key]+"_open") or w.reinforcement.opening("front" if key=="front" else "shutter")>.025: c.send_message(id,"先亲手关好对应原门，等门扇合实再放下止挡。"); return
	s.charge=30.0; s.uses+=1; w.commit()
	c.send_message(id,"止挡已复位，正在抵住门扇；被顶脱后可在原位置重新放下。"); return
func door_intercept(id: int,key: String) -> bool:
	if not active() or state().is_empty(): return false
	for name in DOORS:
		if key==DOORS[name] and state().doors[name].charge>0:
			c.send_message(id,"内侧止挡正在抵住门。先退向卫生间；本次准备不从这扇入口外出。"); return true
	return false
func alarm(id: int):
	if not active() or w.request_context(id,"fixed_alarm").is_empty(): return
	w.underground.aid.request(id,"off" if w.underground.aid.state().alarm_on else "on")
func guard(task: String) -> String:
	if not active() or task!="delay": return ""
	var s=state()
	if s.is_empty(): return "先核对入口情况。"
	for key in DOORS:
		if s.doors[key].uses==0: return "到前门和车库内侧，实际放下门挡与落杆；它们可以重复复位。"
	if s.alarm_seconds<3 or s.repelled.is_empty(): return "从固定警报处启动服务侧外放，等实际靠近入口的人被引开。"
	if s.viewed.is_empty(): return "用手机监控查看前门或侧院，持续观察当前通路。"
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
	if session.was_clear and not clear: session.at=now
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
	c.send_message(id,"这处入口暂时有空当，趁现在把物资搬进卫生间。")
	w.commit()

func controls():
	if is_instance_valid(c.camera_feed): c.camera_feed.custom_minimum_size.y=240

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

func move(key: String,body,actor: Dictionary,delta: float) -> bool:
	if not active() or key not in ACTORS or state().is_empty(): return false
	var side=ACTORS[key]; var s=state().doors[side]; var alarm_on=w.underground.aid.state().get("alarm_on",false)
	body.precise_steps=true; body.max_step=.48; body.travel_speed=1.2 if alarm_on else .65
	var goal=OUTSIDE[side]
	if alarm_on:
		var leg=clampi(int(actor.get("refuge_leg",0)),0,RETURN_ROUTE.size()-1)
		goal=RETURN_ROUTE[leg]
		if body.position.distance_to(goal)<.3: actor.refuge_leg=mini(leg+1,RETURN_ROUTE.size()-1)
		if actor.get("refuge_arrived",false) and body.position.distance_to(OUTSIDE[side])>3 and key not in state().repelled: state().repelled.append(key)
	else:
		var leg=clampi(int(actor.get("refuge_leg",0)),0,RETURN_ROUTE.size()-1)
		if leg>0:
			goal=RETURN_ROUTE[leg-1]
			if body.position.distance_to(goal)<.3: actor.refuge_leg=leg-1
		elif s.breached:
			goal=(c.Layout.home_point(c,"EntryInside")-c.ORIGIN) if side=="front" else Space.point(c,"A02",Vector3(-16.5,.175,-22))
			if body.position.distance_to(goal)<.5: actor.refuge_inside=true
			if actor.get("refuge_inside",false):
				var target=null
				for p in c.game.players.values():
					if not p.downed and not p.hidden and not protected(p): target=p; break
				if target!=null: body.travel_speed=1.55; body.travel(c,target.global_position,delta); strike_person(body,actor); return true
				# Continue physically into the hall after everyone shelters. The
				# closed original bathroom door remains the barrier; no damage through it.
				var hall=c.targets.bath_door.global_position+Vector3(0,0,.75)
				hall.y=c.ORIGIN.y+.57; body.travel(c,hall,delta); return true
	body.move_direct(c.ORIGIN+goal,delta)
	if not alarm_on and body.position.distance_to(OUTSIDE[side])<.4 and not s.breached:
		actor.refuge_arrived=true
		if c.model.flag(DOORS[side]+"_open"):
			s.breached=true
		elif float(c.model.data.total_time)-float(s.hit_at)>=2:
			s.hit_at=c.model.data.total_time; body.play_action("attack",.7); c.game.sound.spatial("door",body.global_position,-21)
			if s.charge>0 and s.fraction>=.98: s.charge=maxf(0,s.charge-2)
			else: s.strength=maxf(0,s.strength-2)
			if s.strength<=0:
				s.breached=true; w.set_door(DOORS[side],true)
				if side=="front": c.model.data.flags.home_door_angle=preload("res://scripts/campaign/door_swing.gd").opening_angle(c.door_pivot("home_door"),c.targets.home_door,body.global_position)
	strike_person(body,actor); return true
func protected(p) -> bool:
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
		if s.breached: c.model.data.flags[DOORS[key]+"_open"]=true
func visuals():
	var f=c.public.five_day; var s=f.world.get("refuge_pressure",{})
	observe_monitor()
	for key in targets:
		c.targets[targets[key]].collision_layer=4 if f.event=="D5-04" else 0
		labels[key].visible=f.event=="D5-04" and not s.is_empty()
		if not s.is_empty(): labels[key].text=("前门门挡" if key=="front" else "车库落杆")+" · E 复位\n"+("入口已破，退向卫生间" if s.doors[key].breached else "止挡抵住门扇" if s.doors[key].charge>0 else "门框正在松动，退向卫生间" if s.doors[key].strength<=12 else "止挡被顶脱，可在这里复位")
	if is_instance_valid(rod):
		rod.visible=f.items.get("fixed_alarm",false); rod.rotation.z=-PI/2*float(s.get("doors",{}).get("garage",{}).get("fraction",0))
func restore(): targets={}; labels={}; rod=null; sessions={}; view_pulse=0.0; view_channel=""
static func valid(s: Variant) -> bool:
	if not s is Dictionary or not s.get("doors") is Dictionary or s.doors.size()!=2 or not s.get("repelled") is Array or not s.get("viewed") is Array: return false
	if not (s.get("alarm_seconds") is int or s.get("alarm_seconds") is float) or not is_finite(float(s.alarm_seconds)) or s.alarm_seconds<0 or s.alarm_seconds>3: return false
	for key in DOORS:
		var d=s.doors.get(key)
		if not d is Dictionary or not d.get("breached") is bool: return false
		for field in ["strength","charge","fraction","uses","hit_at"]:
			if not (d.get(field) is int or d.get(field) is float) or not is_finite(float(d[field])): return false
		if d.strength<0 or d.strength>100 or d.charge<0 or d.charge>30 or d.fraction<0 or d.fraction>1 or d.uses<0 or d.uses!=floor(d.uses): return false
		if d.charge>0 and d.uses==0 or d.strength==0 and not d.breached: return false
	for key in s.repelled:
		if key not in ACTORS: return false
	for key in s.viewed:
		if key not in ["entry","yard"]: return false
	return s.repelled.size()<=2 and s.viewed.size()<=2 and (s.repelled.size()<2 or s.repelled[0]!=s.repelled[1]) and (s.viewed.size()<2 or s.viewed[0]!=s.viewed[1])
