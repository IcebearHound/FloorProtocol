extends RefCounted
const Evidence=preload("res://scripts/campaign/optical_evidence.gd")
const Space=preload("res://scripts/campaign/campaign_space.gd")
## Every bedroom threat starts outside and crosses two physically damaged doors.
const Household=preload("res://scripts/campaign/household_tasks.gd")
const Shift=preload("res://scripts/campaign/camera_watch_shift.gd")
const Sleeper=preload("res://scripts/campaign/cinder_hand.gd")
const Plan=preload("res://scripts/campaign/house_priority.gd")
const FRAME_SECONDS=1.5
const DOORS=["interior_Door_004","interior_Door_006","interior_Door_001"]
var POSTS:
	get: return [Space.point(c,"A02",Vector3(-11.4,3.85,-25.4)),Space.point(c,"A02",Vector3(-9.5,3.85,-25.55)),Space.point(c,"A02",Vector3(-9.7,3.85,-22.3))]
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
	set(value): _world=weakref(value)
var c
var generation=0
var capture_pending=false
var crossing=false
var replay_deck
var replay_feed: TextureRect
var replay_live: Button
var replay_started=false
var replay_retry_at=0.0
var replay_cut=-1.
var textures=[]
var replay_sessions={}
var lamps={}
var sound_marks={}
var chips={}
var door_meshes={}
var spindles={}
var hand
var impacts={}
var displayed=false

func setup(world):
	w=world; c=w.c; generation+=1; capture_pending=false
	for room in 3:
		var lamp=OmniLight3D.new(); w.root.add_child(lamp); lamp.position=w.preparation.surveillance.mounts["room"+str(room)]+Vector3.DOWN*.12; lamp.light_color=Color(.15,1,.4); lamp.light_energy=.5; lamp.omni_range=.5; lamp.visible=false; lamps[room]=lamp
		chips[room]=[]
		for i in 6:
			var chip=w.Assets.instantiate("door_splinter"); w.root.add_child(chip); chip.visible=false; chips[room].append(chip)
# Preparing the five-day actors comes before fitting the interior
# hardware. Activation, unlike staging, sees the finished door in both
# a fresh house and a preheated one.
var shower: ShaderMaterial
var handprint=false
func bind_leaves():
	var pane=c.map.get_node_or_null("Buildings/HouseA/Frosted/Shower_Door")
	shower=pane.material_override if pane else null
	handprint=false
	if shower: shower.set_shader_parameter("pressed",false)
	for room in lamps:
		door_meshes[room]=[]
		var pivot=c.door_pivot(DOORS[room])
		var spring=pivot.get_node_or_null("ReturnSpring")
		if spring: spindles[room]=spring
		for mesh in pivot.find_children("*","MeshInstance3D",true,false): door_meshes[room].append({"node":mesh,"position":mesh.position})

func restore():
	shower=null
	hand=null
	displayed=false
	impacts.clear()
	for handle in spindles.values():
		if is_instance_valid(handle): handle.press(0.)
	spindles.clear()
	for rows in door_meshes.values():
		for row in rows:
			if is_instance_valid(row.node): row.node.position=row.position
	generation+=1; capture_pending=false; textures=[]; replay_feed=null; replay_live=null; replay_sessions={}; lamps={}; sound_marks={}; chips={}; door_meshes={}

func initialize(event: String):
	if event!="D4-03": return
	var f=c.model.data.five_day
	f.world["intrusion"]={"phase":"approach","damage_seconds":0.0,"inner_seconds":0.0,"rooms":w.preparation.rooms(),"frames":[],"captured":[],"shutter_broken":false,"inner_broken":false,"wake_ready":false}
	# A reconnect keeps the actual bedroom/bed occupied when this night began.
	# Never rebalance into an unguarded room after another participant leaves.
	var night_housing={}
	for id in c.game.players:
		var token=str(c.member_tokens.get(id,""))
		if not token.is_empty(): night_housing[token]=c.Layout.assignment(c,int(id)).duplicate(true)
	f.world.intrusion["night_housing"]=night_housing
	Plan.settle(f)
	var priority=f.world.get("preparation",{}).get("priority","")
	f.world.intrusion["viewed"]=[]; f.world.intrusion["activated"]=[]; f.world.intrusion["tense"]=false
	w.night.sleep_scene(int(c.game.players.keys()[0]))
	c.model.data.sleep_scene.nightmare=true; c.model.data.sleep_scene["still_nightmare"]=true
	var shot=c.model.data.sleep_scene
	f.world.intrusion["nightmare_until"]=float(shot.started)+float(shot.duration)
	for room in f.world.intrusion.rooms:
		var key="intruder_"+str(room)
		# With the rear keeper double-bolted they come around the side
		# lane, along the same curb used by the robot. Rejoin before the
		# camera crossing; never invent a second, unverifiable entrance.
		var at=Vector3(-17.2+int(room)*.65,.15,-15.8)
		if priority=="rear": at=Vector3(-25.7-int(room)*.67,.15,-17.)
		w.spawn_actor(key,int(room),Space.point(c,"A02",at),"approach")
		if priority=="rear": f.world.actors[key]["side_lane"]=true
		# Count on the actual approach, not the loading or nightmare clock.
		if priority=="lens": f.world.actors[key]["early_warning"]=Plan.EXTRA_SECONDS
		f.world.actors[key]["room"]=int(room)
		f.world.actors[key]["leg"]=0

func owns_actor(key: String) -> bool: return key.begins_with("intruder_")
func members() -> Array: return c.model.data.five_day.world.actors.keys().filter(func(key): return owns_actor(str(key)))
func all_phase(phase: String) -> bool:
	var keys=members()
	return not keys.is_empty() and keys.all(func(key): return c.model.data.five_day.world.actors[key].phase==phase)

# Opening a moment before the guard reaches the post must not bypass it.
# Only a player-opened passage can alert the guard, not a scripted breach.
func arrive(key: String,state: Dictionary,phase: String,door: String):
	state.phase=phase
	var s=c.model.data.five_day.world.intrusion
	if (phase=="shutter" and s.shutter_broken) or (phase=="inner" and s.inner_broken): return
	if phase=="waiting" and int(state.room)==0 and not c.model.flag(door+"_open"): door="bedroom_door"
	if c.model.flag(door+"_open"): w.Hunt.begin(w,door,[key],w.Hunt.Start.ALERT)
	elif phase=="waiting" and "room"+str(int(state.room)) in s.activated: look_at_lens(state)

func look_at_lens(actor: Dictionary):
	actor.phase="looking"
	actor["look_started"]=float(c.model.data.total_time)

func move(key: String,body: CharacterBody3D,state: Dictionary,delta: float):
	var s=c.model.data.five_day.world.intrusion
	var room=int(state.room); body.travel_speed=1.55; body.max_step=.38 if state.phase=="upstairs" else .48; body.precise_steps=true; body.moving=false
	match str(state.phase):
		"approach":
			if float(state.get("early_warning",0))>0:
				state.early_warning=maxf(0.,float(state.early_warning)-delta)
				return
			if state.get("side_lane",false):
				var bend=c.ORIGIN+Space.point(c,"A02",Vector3(-17.2+room*.65,.15,-17.))
				body.move_direct(bend,delta)
				if body.global_position.distance_to(bend)<.3: state.erase("side_lane")
				return
			var goal=c.ORIGIN+Space.point(c,"A02",Vector3(-17.2+room*.65,.15,-18.25))
			body.move_direct(goal,delta)
			if body.global_position.distance_to(goal)<.25: arrive(key,state,"shutter","garage_front")
		"shutter":
			body.rotation.y=PI
			if s.shutter_broken and w.reinforcement.opening("shutter")>.95:
				if not s.has("entry_epoch"): s["entry_epoch"]=float(c.model.data.total_time)
				if float(c.model.data.total_time)>=float(s.entry_epoch)+room*.8: state.phase="garage"
		"garage":
			var route=[Space.point(c,"A02",Vector3(-16.5,.15,-22.8)),Space.point(c,"A02",Vector3(-15.6,.15,-25.6)),Space.point(c,"A02",Vector3(-13.6-room*.7,.57 if room==0 else .15,-25.6))]
			var goal=c.ORIGIN+route[int(state.leg)]
			body.move_direct(goal,delta)
			var difference=body.global_position-goal
			if Vector2(difference.x,difference.z).length()<.22 and absf(difference.y)<.5:
				state.leg+=1
				if int(state.leg)>=route.size(): arrive(key,state,"inner","hall_door")
		"inner":
			body.rotation.y=PI/2
			if s.inner_broken and w.reinforcement.opening("inner")>.95:
				if not s.has("stairs_epoch"): s["stairs_epoch"]=float(c.model.data.total_time)
				if float(c.model.data.total_time)>=float(s.stairs_epoch)+room*.8: state.phase="upstairs"
		"upstairs":
			if Space.active(c):
				var route=[Vector3(4.35,.57,-21.65),Vector3(7.1,.57,-21.65),Vector3(7.1,.57,-20),Vector3(4,2.15,-20),Vector3(4,2.15,-18.65),Vector3(7.55,3.8,-18.65),Vector3(7.55,3.8,-21.46) if room<2 else POSTS[room],POSTS[room]]
				var leg=mini(int(state.get("stair_leg",0)),route.size()-1)
				body.move_direct(c.ORIGIN+route[leg],delta)
				if body.near(c.ORIGIN+route[leg],.18): state["stair_leg"]=leg+1
			else: body.travel(c,c.ORIGIN+POSTS[room],delta)
			if body.global_position.distance_to(c.ORIGIN+POSTS[room])<.3: arrive(key,state,"waiting",DOORS[room])
		"waiting","pounding":
			var door=c.door_pivot(DOORS[room])
			if is_instance_valid(door):
				var toward=door.global_position-body.global_position; body.rotation.y=atan2(toward.x,toward.z)
			if state.phase=="pounding":
				if float(c.model.data.total_time)>=float(state.get("next_hit",0)):
					state["next_hit"]=float(c.model.data.total_time)+1.4; state["hits"]=int(state.get("hits",0))+1
					if body.pursuit.swing.is_empty(): body.play_action("attack",.6)
				# LOS preserves closed-door protection; a player who opens the
				# door and steps into the visitor is physically vulnerable.
				for player in c.game.players.values():
					body.pursuit.present_target(c,body,player,1.5)
		"looking":
			var toward=c.ORIGIN+w.preparation.surveillance.mounts["room"+str(room)]-body.global_position
			body.rotation.y=lerp_angle(body.rotation.y,atan2(toward.x,toward.z),minf(1,delta*1.8))
			if float(c.model.data.total_time)>=maxf(float(state.look_started)+2.4,float(s.get("watch_until",0))):
				state.phase="pounding"; s.tense=true

func break_door(key: String):
	var f=c.model.data.five_day
	if not f.has("doors"): f["doors"]={}
	if not f.doors.has(key): f.doors[key]={"reinforced":false}
	f.doors[key]["damage"]="forced_frame"
	var s=f.world.get("reinforcement",{}).get("doors",{}).get(key,{})
	if not s.is_empty(): s.locked=false
	w.set_door(w.reinforcement.DOORS[key],true)
	c.game.sound.spatial("door_pound",c.door_pivot(w.reinforcement.DOORS[key]).global_position,-14)

# Only the bedroom side is held. A resident returning from the landing in
# an older save can still get in, and an open leaf can always be closed.
func bedroom_hold(view: Dictionary,id: int,key: String) -> String:
	var f=view.five_day
	if f.event!="D4-03" or view.flags.get(key+"_open",false): return ""
	var room=0 if key=="bedroom_door" else DOORS.find(key)
	if room<0 or room not in f.world.get("intrusion",{}).get("rooms",[]): return ""
	var p=c.game.players.get(id)
	var bed=c.targets.get(w.preparation.sleep.BEDS[room])
	var hinge=c.door_pivot(key)
	if not is_instance_valid(p) or not is_instance_valid(bed) or not is_instance_valid(hinge): return ""
	var swing=preload("res://scripts/campaign/door_swing.gd")
	var leaf=c.targets[key]
	var inside=swing.opening_angle(hinge,leaf,bed.global_position)
	if swing.opening_angle(hinge,leaf,p.global_position)!=inside: return ""
	# Don't strand the player away from a flat backup or a missing phone.
	if not Household.cameras_online(view) or Shift.night_fault(view) in ["unplugged","clip"]: return ""
	if c.phone_power.docked(id):
		if c.phone_power.state(id).get("source","")!="charger_"+str(room): return ""
		return "先拿起床头的手机，再按 Tab 看监控。"
	if c.phone_power.dropped(id):
		for item in view.get("physical_items",{}).get("ground",{}).values():
			if item.item!="phone" or item.region!="home" or not c.game.ground.owns(p,item): continue
			var at=c.game.ground.position(item)
			if at.distance_to(bed.global_position)<4.5 and swing.opening_angle(hinge,leaf,at)==inside:
				return "先捡起手机，再按 Tab 看监控。"
		return ""
	if c.phone_power.level_for(id)<=0: return "手机没电了，先放到床头充电。"
	if Shift.needs_record(f):
		return "别开门 · [ Tab ] 回看车库录像" if f.world.intrusion.inner_broken else "别开门 · [ Tab ] 看车库入口"
	return "别开门 · [ Tab ] 查看监控"

func door_intercept(id: int,key: String) -> bool:
	if c.model.data.five_day.event!="D4-03": return false
	var hold=bedroom_hold(c.model.data,id,key)
	if not hold.is_empty():
		c.send_message(id,hold)
		return true
	var s=c.model.data.five_day.world.intrusion
	if (key=="garage_front" and s.shutter_broken) or (key=="hall_door" and s.inner_broken):
		c.send_message(id,"门框坏了，门关不严。先回卧室，用手机开警报把人引出去，再回来修门。"); return true
	return false

func tick(delta: float):
	crossing=false
	var f=c.model.data.five_day
	if f.event!="D4-03": return
	var s=f.world.intrusion
	# The nightmare releases the camera and the story at the same cut.
	# A pre-fix save can already be awake but still lack the task receipt.
	if not s.get("wake_ready",false) and float(c.model.data.total_time)>=float(s.nightmare_until):
		s.wake_ready=true
		Plan.wake_notice(w)
	if s.wake_ready and not f.done.has("wake") and not c.game.players.is_empty():
		var online=c.game.players.keys()
		var id=int(online[0])
		w.finish_task("D4-03","wake",{"id":id,"online":online,"station":"bed","token":c.member_tokens.get(id,"")})
	# A closed leaf may prevent a withdrawing guard from returning to its
	# mark. Resume the door sequence as soon as the actual pursuit is over.
	if members().any(func(key): return f.world.actors[key].has("door_hunt")): return
	if s.wake_ready: Sleeper.tick(w,s,delta)
	var phase=str(s.phase)
	if phase=="shutter" and float(s.damage_seconds)<2: phase=""
	if phase=="garage":
		var opening=w.reinforcement.opening("shutter")
		if opening>.6 and opening<.95 and "release" not in s.captured: phase="release"
		else:
			for key in members():
				var z=Space.legacy(c,"A02",w.actors[key].position).z
				if z>=-19.5 or z<=-21.5: continue
				crossing=true
				var actor=f.world.actors[key]
				if not actor.has("entered_at"): actor["entered_at"]=float(c.model.data.total_time)
			# The public clock advances at the end of this physics step.
			if crossing: s["crossing_until"]=float(c.model.data.total_time)+delta
			else: phase=""
	if phase in ["approach","shutter","release","garage","inner"] and phase not in s.captured and not capture_pending and DisplayServer.get_name()!="headless":
		var camera="yard" if phase in ["approach","shutter"] else "garage"
		if preload("res://scripts/campaign/household_tasks.gd").camera_online(c.model.data,camera):
			c.update_cameras()
			if c.optical_views.has(camera): capture_frame(generation,camera,phase)
	if all_phase("shutter") and not s.shutter_broken:
		s.damage_seconds+=delta; s.phase="shutter"
		var delay=16.0 if f.get("doors",{}).get("shutter",{}).get("reinforced",false) else 8.0
		if float(s.damage_seconds)>=Plan.shutter_delay(f,delay):
			s.shutter_broken=true; s.phase="garage"; break_door("shutter"); w.commit()
	if all_phase("inner") and not s.inner_broken:
		s.inner_seconds+=delta; s.phase="inner"
		var delay=14.0 if f.get("doors",{}).get("inner",{}).get("reinforced",false) else 7.0
		if float(s.inner_seconds)>=delay:
			s.inner_broken=true; s.phase="stairs"; break_door("inner")
			if c.model.data.cameras.has("garage"): c.model.data.cameras.garage.online=false
			var tip="手机可以回看断线前的录像。" if Evidence.recordable(s) else "留意手机里自己拍到的入口画面。"
			c.model.record_activity("入口离线","车库监控线路中断。"+tip,0)
			w.commit()
	if s.phase=="stairs" and members().all(func(key): return f.world.actors[key].phase in ["waiting","looking","pounding"]):
		s.phase="bedrooms"; w.commit()

func guard(event: String,task: String,who: Dictionary={}) -> String:
	if event!="D4-03": return ""
	if task=="wake" and not c.model.data.five_day.world.intrusion.wake_ready: return "远处有持续撬动和撞击声。"
	if task=="record" and not who.get("saw_entry",false) and not Evidence.recordable(c.model.data.five_day.world.intrusion): return "看车库入口，留意卷帘下的人影。"
	if task=="live":
		var relay=Shift.guard(c)
		if not relay.is_empty(): return relay
		for room in c.model.data.five_day.world.intrusion.rooms:
			if "room"+str(int(room)) not in c.model.data.five_day.world.intrusion.viewed: return "切到实时监控，逐一查看有人住的卧室门外。"
	return ""

# The same optical test drives the handset box and the host's decision.
# Recognition may precede the last step to the door, but never interrupts it.
func room_box(f: Dictionary,key: String) -> Rect2:
	if not key.begins_with("room") or not f.world.has("intrusion"): return Rect2()
	var s=f.world.intrusion
	if f.event!="D4-03" and (f.event!="D4-04" or f.done.has("fixed") or key not in s.viewed): return Rect2()
	var visitor="intruder_"+key.trim_prefix("room")
	var actor=f.world.actors.get(visitor,{})
	if actor.get("phase","") not in ["upstairs","waiting","looking","pounding"] or actor.has("door_hunt"): return Rect2()
	var room=int(actor.room)
	if room<0 or room>=DOORS.size() or room not in s.rooms or key!="room"+str(room): return Rect2()
	var body=w.actors.get(visitor)
	if not is_instance_valid(body) or body.position.y<POSTS[room].y-.38: return Rect2()
	return Evidence.visitor_box(c.optical_views.get(key),body)

func confirm_entry(id: int,saw_entry: bool=false):
	if not Shift.needs_record(c.model.data.five_day): return
	w.finish_task("D4-03","record",{"id":id,"online":c.game.players.keys(),"station":"phone","all_here":false,"token":c.member_tokens.get(id,""),"saw_entry":saw_entry})

func viewed(id: int,action: String,key: String):
	var f=c.model.data.five_day; var s=f.world.intrusion; var player=c.game.players.get(id)
	if key=="garage":
		if not Shift.needs_record(f): return
		if action=="watch":
			if not crossing or not Shift.live(c,id,key) or Evidence.entry_index(s.frames)<0: return
		elif action.begins_with("archive:"):
			if not c.phone_power.can_operate(id) or player.captured or c.phone_power.level_for(id)<=0: return
			if c.phone_power.modes.get(id,"")!="monitor" or not c.phone_power.carried(id): return
			var stamp=action.trim_prefix("archive:")
			if not stamp.is_valid_float() or not Evidence.entry_sample(s,float(stamp)): return
		else: return
		confirm_entry(id)
		return
	if action!="watch" or f.event!="D4-03" or not f.done.has("record") or key in s.viewed or not Shift.live(c,id,key): return
	if not f.world.get("preparation",{}).get("backup_connected",false): return
	if id==c.game.multiplayer.get_unique_id() and w.preparation.surveillance.live_channel(c)!=key: return
	if not room_box(f,key).has_area(): return
	register_room(key)

func recorded_room(key: String,at: float):
	var f=c.model.data.five_day; var s=f.world.intrusion
	if not f.done.has("record") or key in s.viewed or not f.world.preparation.get("backup_connected",false): return
	var actor=f.world.actors["intruder_"+key.trim_prefix("room")]
	if actor.has("door_hunt") or actor.phase not in ["upstairs","waiting","looking","pounding"]: return
	if key!="room"+str(int(actor.room)) or int(actor.room) not in s.rooms: return
	if at<float(s.get("stairs_epoch",INF))+int(actor.room)*.8-.000001: return
	register_room(key)

func register_room(key: String):
	var f=c.model.data.five_day; var s=f.world.intrusion
	var actor=f.world.actors["intruder_"+key.trim_prefix("room")]
	if key not in s.activated:
		s.activated.append(key)
		if actor.phase!="upstairs": look_at_lens(actor)
	s.viewed.append(key)
	w.commit()

func capture_frame(version: int,key: String,phase: String):
	capture_pending=true
	var view=c.optical_views[key]; view.render_target_update_mode=SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	if version!=generation: return
	capture_pending=false
	if not is_instance_valid(view) or not w or c.model.data.five_day.event!="D4-03": return
	var frame=view.get_texture().get_image()
	if frame==null or frame.is_empty(): return
	frame.resize(384,216)
	var s=c.model.data.five_day.world.intrusion
	var boxes=[]
	var points=Evidence.project(view,w.actors,members(),boxes) if phase!="inner" else []
	s.frames.append({"at":float(c.model.data.total_time),"camera":key,"phase":phase,"subjects":points,"boxes":boxes,"jpeg":Marshalls.raw_to_base64(frame.save_jpg_to_buffer(.75))}); s.captured.append(phase)
	w.commit()

func open_replay(): c.open_panel("five_intrusion_replay")

func garage_disconnected() -> bool:
	return not bool(c.public.get("cameras",{}).get("garage",{}).get("online",true))

func own_live_channel(state: Dictionary) -> String:
	var f=c.public.five_day
	if f.event!="D4-03" or not f.done.has("record"): return ""
	if not c.public.flags.get("terminal_unlocked",false) or c.phone_power.level()<=0 or not c.handbook.phone.device_online("monitor"): return ""
	var player=c.game.local_player
	if not is_instance_valid(player) or player.downed or player.hidden or player.traversing: return ""
	var home=c.public.get("housing",{}).get(str(player.peer_id),{})
	if not c.Layout.valid_night_home(home,state.get("rooms",[])): return ""
	var key="room"+str(int(home.room))
	var post=Shift.assigned(c)
	if not post.is_empty(): key=post
	# Signal status alone does not prove the channel has an installed lens.
	if not c.public.cameras.has(key) or not Household.camera_online(c.public,key) or not is_instance_valid(c.optical_views.get(key)) or not is_instance_valid(c.cameras.get(key)): return ""
	return key

func connect_own_live():
	var key=own_live_channel(c.public.five_day.world.get("intrusion",{}))
	if key.is_empty(): return
	if is_instance_valid(c.switchboard) and c.switchboard.tape==replay_deck:
		c.switchboard.follow(key)
		return
	c.channel=key
	c.handbook.open("monitor")

func mark_pair(pair: String):
	c.request("five_intrusion_confirm","D4-03/record/"+pair,"phone")

func identify_person(frame: int,_subject: int):
	if not replay_started or not Shift.needs_record(c.public.five_day): return
	if frame==Evidence.entry_index(replay_deck.rows):
		c.request("five_intrusion_confirm","D4-03/record/entry:"+str(frame),"phone")

func panel(key: String) -> bool:
	if key!="five_intrusion_replay": return false
	prepare_replay(false)
	return true

func play_on_monitor():
	prepare_replay(true)

func prepare_replay(inline_clip: bool):
	replay_deck=preload("res://scripts/campaign/optical_clip.gd").new()
	if inline_clip:
		replay_deck.returns_to_live=true
		c.switchboard.tape=replay_deck
		c.switchboard.stage.hide()
		c.switchboard.hint.text="看卷帘下面。谁进了车库？"
		replay_deck.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		replay_deck.mount(c,c.switchboard,false)
	else: replay_deck.build(c,false)
	replay_deck.matched.connect(mark_pair)
	replay_deck.identified.connect(identify_person)
	textures=[]; replay_started=false; replay_retry_at=0.; replay_cut=-1.
	replay_feed=replay_deck.feed
	replay_live=replay_deck.action(KEY_E,"E","看门外",connect_own_live)
	replay_live.hide()
	if not inline_clip:
		replay_deck.action(KEY_Q,"Q","核验记录",c.handbook.open.bind("records"))
		replay_deck.action(KEY_ESCAPE,"Esc","收起",c.close_panel)
	tick_replay(c.public.five_day.world.get("intrusion",{}),0.0)

func tick_replay(state: Dictionary,delta: float):
	if not c.panel.visible or not is_instance_valid(replay_feed) or not replay_feed.is_visible_in_tree(): return
	var inline_clip=is_instance_valid(c.switchboard) and c.switchboard.tape==replay_deck
	if not inline_clip and c.modal_key!="five_intrusion_replay": return
	# Multiplayer time keeps advancing behind an unfocused window. Preserve
	# the actual playhead; neither an unseen crossing nor a cut earns credit.
	if not c.game.pointer.owns_focus() or not c.phone_power.carried() or c.phone_power.level()<=0:
		replay_cut=-1.; replay_deck.dragging=false
		return
	var rows: Array=state.get("frames",[])
	replay_deck.append_frames(rows,textures)
	var f=c.public.five_day
	var pending=Shift.needs_record(f)
	var entry=Evidence.entry_index(rows)
	var can_record=pending and Evidence.recordable(state) and not textures.is_empty()
	if can_record and not replay_started:
		# Do not rewind an open archive when the crossing arrives.
		replay_started=true
		if entry<0: replay_deck.restart()
		c.request("five_intrusion_view","start","phone")
	# A neighbour matching two silhouettes can verify the shared record,
	# but must not turn everybody's running clip into a paused comparison.
	var pair=state.get("pair",[]) if not inline_clip or replay_deck.comparing else []
	replay_deck.sync(replay_started,f.event!="D4-03" or f.done.has("record"),pair)
	replay_deck.advance(delta)
	if pending and not can_record:
		replay_deck.caption.text="车库信号已断　·　画面不完整" if garage_disconnected() else "机位仍在记录…"
	var showing=entry>=0 and replay_deck.source_index()==entry and not replay_deck.comparing
	var legacy=entry<0 and textures.size()>=3 and replay_deck.watched>=maxf(6.0,FRAME_SECONDS*rows.size())
	if can_record and (showing or legacy):
		replay_retry_at=maxf(0.,replay_retry_at-delta)
		if replay_retry_at<=0:
			replay_retry_at=.5
			c.request("five_intrusion_confirm","D4-03/record/entry:"+str(entry) if showing else "D4-03/record","phone")
	var channel=own_live_channel(state)
	replay_live.visible=not channel.is_empty()
	if replay_live.visible:
		var label="看"+c.Layout.camera_label(channel)
		var on_duty=not Shift.assigned(c).is_empty()
		if on_duty: label="看"+Shift.Posts.NAMES[channel]
		# The task is already credited. Keep the crossing on screen for a
		# brief beat before handing the monitor back to the live lens.
		if inline_clip or on_duty:
			if replay_started and (showing or legacy) and not replay_deck.comparing:
				if replay_cut<0: replay_cut=float(c.public.total_time)+.7
				replay_deck.caption.text="有人进来了　·　转到"+c.Layout.camera_label(channel)+"实况"
				if float(c.public.total_time)>=replay_cut:
					connect_own_live()
					return
			else: replay_cut=-1.
		if label!=replay_live.caption: replay_live.rename_verb(label)

func visuals(delta: float):
	var s=c.public.five_day.world.get("intrusion",{})
	# Leave ordinary indoor latches alone until a visitor actually arrives.
	if s.is_empty() and not displayed: return
	displayed=not s.is_empty()
	var event=c.public.five_day.event
	if s.has("palm") and event in ["D4-03","D4-04"] and DisplayServer.get_name()!="headless":
		if not is_instance_valid(hand):
			hand=load("res://scripts/campaign/cinder_residue.gd").new()
			hand.mount(w,s.palm)
		hand.present(c,s.palm,event=="D4-03")
	elif is_instance_valid(hand):
		hand.queue_free()
		hand=null
	# Only the visitor at the west room leaves a mark inside that room.
	# Activated is a replicated, saved list, not a timer in the shader.
	var touched="room0" in s.get("activated",[])
	if shower and touched!=handprint:
		handprint=touched
		shower.set_shader_parameter("pressed",touched)
	for key in ["shutter","inner"]:
		var seconds=float(s.get("damage_seconds" if key=="shutter" else "inner_seconds",0))
		var beat=int(seconds/1.5)
		if beat>int(sound_marks.get(key,0)):
			sound_marks[key]=beat; c.game.sound.spatial("door_pound",c.door_pivot(w.reinforcement.DOORS[key]).global_position,-18)
			for actor_key in w.actors:
				if owns_actor(str(actor_key)) and c.public.five_day.world.actors[actor_key].phase==key: w.actors[actor_key].play_action("attack",.7)
	for room in lamps:
		lamps[room].visible="room"+str(room) in s.get("activated",[])
		var actor=c.public.five_day.world.actors.get("intruder_"+str(room),{})
		var age=float(c.public.total_time)-float(actor.get("next_hit",-10))+1.4
		var pounding=actor.get("phase","")=="pounding" and int(actor.get("hits",0))>0 and age>=0 and age<.75
		var door=c.door_pivot(DOORS[room])
		# Touch the lever only while the visitor is looking directly
		# into the camera. Its turn ends before the first shoulder blow.
		var handle=spindles.get(room)
		if is_instance_valid(handle):
			var t=float(c.public.total_time)-float(actor.get("look_started",0.))
			var press=0.
			if absf(door.rotation.y)<.02 and actor.get("phase","")=="looking":
				press=.34*smoothstep(.43,1.42,t)*(1.-smoothstep(1.95,2.26,t))
				const Fitting=preload("res://scripts/campaign/indoor_leaf.gd")
				var click="latch"+str(room)
				var phase=int(sound_marks.get(click,0))
				if phase==0 and press>=.294:
					sound_marks[click]=1
					Fitting.latch(c.game.sound,handle.global_position,false)
				elif phase==1 and press<.095:
					sound_marks[click]=2
					Fitting.latch(c.game.sound,handle.global_position,true)
			elif pounding:
				press=.13*absf(sin(44.*age))*exp(-age*7.)
			handle.press(press)
		var center=Vector3.ZERO; var inward=Vector3.ZERO; var sideways=Vector3.ZERO
		if pounding:
			# The centre travels with the hinge. Measuring the moving splinters
			# and shaking fittings on every frame also made the impact drift.
			if not impacts.has(room):
				var box=preload("res://scripts/asset_library.gd").new().bounds(door)
				impacts[room]=door.transform.affine_inverse()*box.get_center()
			center=door.to_global(impacts[room])
			inward=center-(c.ORIGIN+POSTS[room]); inward.y=0; inward=inward.normalized()
			sideways=inward.cross(Vector3.UP)
		for row in door_meshes[room]:
			var axis=handle.shut.z if is_instance_valid(handle) else Vector3.BACK
			var at=row.position+axis*(.007*sin(age*65)*exp(-age*8)) if pounding else row.position
			if row.node.position!=at: row.node.position=at
		for i in chips[room].size():
			var chip=chips[room][i]; chip.visible=pounding
			if pounding:
				chip.global_position=center+Vector3.UP*.15+inward*(.08+age*.32)+sideways*(i-2.5)*.04+Vector3.UP*(age*(.25+i*.04)-4.5*age*age)
				chip.rotation=Vector3(i,age*(2+i),i*.7)
		if actor.is_empty(): continue
		if actor.get("phase","")=="looking" and not sound_marks.get("light"+str(room),false):
			sound_marks["light"+str(room)]=true; c.game.sound.spatial("switch",lamps[room].global_position,-20)
		if int(actor.get("hits",0))>int(sound_marks.get(str(room),0)):
			sound_marks[str(room)]=int(actor.hits); c.game.sound.spatial("door_pound",c.door_pivot(DOORS[room]).global_position,-15)
	tick_replay(s,delta)
