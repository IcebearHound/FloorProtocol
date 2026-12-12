extends RefCounted
const Space=preload("res://scripts/campaign/campaign_space.gd")
## Every bedroom threat starts outside and crosses two physically damaged doors.
const Household=preload("res://scripts/campaign/household_tasks.gd")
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
var replay_feed: TextureRect
var replay_caption: Label
var replay_status: Label
var replay_live: Button
var replay_restart: Button
var replay_rows=0
var replay_index=-1
var replay_started=false
var replay_retry_at=0.0
var textures=[]
var captions=[]
var replay_clock=0.0
var replay_watched=0.0
var replay_sessions={}
var view_sessions={}
var lamps={}
var sound_marks={}
var chips={}
var door_meshes={}

func setup(world):
	w=world; c=w.c; generation+=1; capture_pending=false
	for room in 3:
		var lamp=OmniLight3D.new(); w.root.add_child(lamp); lamp.position=w.preparation.surveillance.mounts["room"+str(room)]+Vector3.DOWN*.12; lamp.light_color=Color(.15,1,.4); lamp.light_energy=.5; lamp.omni_range=.5; lamp.visible=false; lamps[room]=lamp
		chips[room]=[]; door_meshes[room]=[]
		for mesh in c.door_pivot(DOORS[room]).find_children("*","MeshInstance3D",true,false): door_meshes[room].append({"node":mesh,"position":mesh.position})
		for i in 6:
			var chip=w.Assets.instantiate("door_splinter"); w.root.add_child(chip); chip.visible=false; chips[room].append(chip)
func restore():
	for rows in door_meshes.values():
		for row in rows:
			if is_instance_valid(row.node): row.node.position=row.position
	generation+=1; capture_pending=false; textures=[]; captions=[]; replay_feed=null; replay_caption=null; replay_status=null; replay_live=null; replay_restart=null; replay_sessions={}; view_sessions={}; lamps={}; sound_marks={}; chips={}; door_meshes={}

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
	f.world.intrusion["nightmare_until"]=float(c.model.data.total_time)+7.2
	f.world.intrusion["viewed"]=[]; f.world.intrusion["activated"]=[]; f.world.intrusion["tense"]=false
	w.night.sleep_scene(int(c.game.players.keys()[0]))
	c.model.data.sleep_scene.nightmare=true; c.model.data.sleep_scene["still_nightmare"]=true
	for room in f.world.intrusion.rooms:
		var key="intruder_"+str(room)
		w.spawn_actor(key,int(room),Space.point(c,"A02",Vector3(-17.2+int(room)*.65,.15,-15.8)),"approach")
		f.world.actors[key]["room"]=int(room)
		f.world.actors[key]["leg"]=0

func owns_actor(key: String) -> bool: return key.begins_with("intruder_")
func members() -> Array: return c.model.data.five_day.world.actors.keys().filter(func(key): return owns_actor(str(key)))
func all_phase(phase: String) -> bool:
	var keys=members()
	return not keys.is_empty() and keys.all(func(key): return c.model.data.five_day.world.actors[key].phase==phase)

func move(_key: String,body: CharacterBody3D,state: Dictionary,delta: float):
	var s=c.model.data.five_day.world.intrusion
	var room=int(state.room); body.travel_speed=1.55; body.max_step=.38 if state.phase=="upstairs" else .48; body.precise_steps=true; body.moving=false
	match str(state.phase):
		"approach":
			var goal=c.ORIGIN+Space.point(c,"A02",Vector3(-17.2+room*.65,.15,-18.25))
			body.move_direct(goal,delta)
			if body.global_position.distance_to(goal)<.25: state.phase="shutter"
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
				if int(state.leg)>=route.size(): state.phase="inner"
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
			if body.global_position.distance_to(c.ORIGIN+POSTS[room])<.3: state.phase="waiting"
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
			if float(c.model.data.total_time)-float(state.look_started)>=2.4: state.phase="pounding"; s.tense=true

func break_door(key: String):
	var f=c.model.data.five_day
	if not f.has("doors"): f["doors"]={}
	if not f.doors.has(key): f.doors[key]={"reinforced":false}
	f.doors[key]["damage"]="forced_frame"
	var s=f.world.get("reinforcement",{}).get("doors",{}).get(key,{})
	if not s.is_empty(): s.locked=false
	w.set_door(w.reinforcement.DOORS[key],true)
	c.game.sound.spatial("door",c.door_pivot(w.reinforcement.DOORS[key]).global_position,-14)

func door_intercept(id: int,key: String) -> bool:
	if c.model.data.five_day.event!="D4-03": return false
	var s=c.model.data.five_day.world.intrusion
	if (key=="garage_front" and s.shutter_broken) or (key=="hall_door" and s.inner_broken):
		c.send_message(id,"门框已被撬坏，门体无法合实。先从卧室远程诱导入侵者离屋，再修复。"); return true
	return false

func tick(delta: float):
	var f=c.model.data.five_day
	if f.event!="D4-03": return
	var s=f.world.intrusion
	s.wake_ready=float(c.model.data.total_time)>=float(s.nightmare_until)
	var phase=str(s.phase)
	if phase=="shutter" and float(s.damage_seconds)<2: phase=""
	if phase=="garage":
		var opening=w.reinforcement.opening("shutter")
		if opening>.6 and opening<.95 and "release" not in s.captured: phase="release"
		elif not members().any(func(key): return Space.legacy(c,"A02",w.actors[key].position).z< -19.5 and Space.legacy(c,"A02",w.actors[key].position).z> -21.5): phase=""
	if phase in ["approach","shutter","release","garage","inner"] and phase not in s.captured and not capture_pending and DisplayServer.get_name()!="headless":
		var camera="yard" if phase in ["approach","shutter"] else "garage"
		if preload("res://scripts/campaign/household_tasks.gd").camera_online(c.model.data,camera):
			c.update_cameras()
			if c.optical_views.has(camera): capture_frame(generation,camera,phase)
	if all_phase("shutter") and not s.shutter_broken:
		s.damage_seconds+=delta; s.phase="shutter"
		var delay=16.0 if f.get("doors",{}).get("shutter",{}).get("reinforced",false) else 8.0
		if float(s.damage_seconds)>=delay:
			s.shutter_broken=true; s.phase="garage"; break_door("shutter"); w.commit()
	if all_phase("inner") and not s.inner_broken:
		s.inner_seconds+=delta; s.phase="inner"
		var delay=14.0 if f.get("doors",{}).get("inner",{}).get("reinforced",false) else 7.0
		if float(s.inner_seconds)>=delay:
			s.inner_broken=true; s.phase="stairs"; break_door("inner")
			if c.model.data.cameras.has("garage"): c.model.data.cameras.garage.online=false
			c.model.record_activity("入口离线","车库监控线路中断。侧院与卧室机位仍在线；离线前画面已保存在手机。",0)
			w.commit()
	if all_phase("waiting") and s.phase!="bedrooms": s.phase="bedrooms"; w.commit()

func guard(event: String,task: String) -> String:
	if event!="D4-03": return ""
	if task=="wake" and not c.model.data.five_day.world.intrusion.wake_ready: return "远处有持续撬动和撞击声。"
	if task=="record" and not c.model.data.five_day.world.intrusion.inner_broken: return "车库画面仍在记录，入口破坏过程尚未结束。可继续查看实时机位。"
	if task=="record" and c.model.data.five_day.world.intrusion.frames.size()<3: return "入口录像尚未完整留存，请查看现场摄像头供电与记录。"
	if task=="live":
		for room in c.model.data.five_day.world.intrusion.rooms:
			if "room"+str(room) not in c.model.data.five_day.world.intrusion.viewed: return "请先逐一查看已入住卧室的真实门外画面。"
	return ""

func viewed(id: int,action: String,key: String):
	var f=c.model.data.five_day; var s=f.world.intrusion; var player=c.game.players.get(id)
	if key not in s.rooms.map(func(room): return "room"+str(room)) or not is_instance_valid(player) or player.downed or player.hidden or player.traversing or float(c.phone_power.state(id).get("level",100))<=0: return
	if not f.world.get("preparation",{}).get("backup_connected",false): return
	if not c.phone_power.household_link(id) and not c.phone_power.online(id): view_sessions.erase(id); return
	if not preload("res://scripts/campaign/household_tasks.gd").camera_online(c.model.data,key): return
	var actor=f.world.actors.get("intruder_"+key.trim_prefix("room"),{})
	if actor.get("phase","") not in ["waiting","looking","pounding"]: c.send_message(id,"此机位门前尚未出现来客，继续观察入口与楼梯的声音。"); return
	if action not in ["start","watch"]: return
	var now=float(c.model.data.total_time); var token=c.member_tokens.get(id,"")
	var session=view_sessions.get(id,{})
	if session.get("key","")!=key or session.get("token","")!=token or now-float(session.get("last",-1))>.65:
		view_sessions[id]={"key":key,"at":now,"last":now,"token":token}
		session=view_sessions[id]
	if action in ["start","watch"]:
		session.last=now
		if key not in s.activated:
			s.activated.append(key); actor.phase="looking"; actor["look_started"]=float(c.model.data.total_time); w.commit()
	if action!="watch" or now-float(session.at)<2.5 or key in s.viewed: return
	s.viewed.append(key)
	w.commit()

func capture_frame(version: int,key: String,phase: String):
	capture_pending=true
	var view=c.optical_views[key]; view.render_target_update_mode=SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	if version!=generation or not is_instance_valid(view) or not w: return
	capture_pending=false
	if c.model.data.five_day.event!="D4-03": return
	var frame=view.get_texture().get_image()
	if frame==null or frame.is_empty(): return
	frame.resize(384,216)
	var s=c.model.data.five_day.world.intrusion
	s.frames.append({"at":float(c.model.data.total_time),"camera":key,"phase":phase,"jpeg":Marshalls.raw_to_base64(frame.save_jpg_to_buffer(.75))}); s.captured.append(phase)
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
	# Signal status alone does not prove the channel has an installed lens.
	if not c.public.cameras.has(key) or not Household.camera_online(c.public,key) or not is_instance_valid(c.optical_views.get(key)) or not is_instance_valid(c.cameras.get(key)): return ""
	return key

func connect_own_live():
	var key=own_live_channel(c.public.five_day.world.get("intrusion",{}))
	if key.is_empty(): return
	c.channel=key
	c.handbook.open("monitor")

func replay_from_start():
	replay_clock=0.0
	show_replay_frame(0)

func panel(key: String) -> bool:
	if key!="five_intrusion_replay": return false
	c.heading("入口回看")
	textures=[]; captions=[]; replay_rows=0; replay_index=-1; replay_started=false; replay_retry_at=0.0; replay_clock=0.0; replay_watched=0.0
	replay_feed=TextureRect.new(); replay_feed.custom_minimum_size=Vector2(0,332); replay_feed.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; replay_feed.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED; c.panel_body.add_child(replay_feed)
	replay_caption=c.label("",18); c.panel_body.add_child(replay_caption)
	replay_status=c.label("",17); c.panel_body.add_child(replay_status)
	var row=HBoxContainer.new(); row.add_theme_constant_override("separation",8); c.panel_body.add_child(row)
	var phone=c.handbook.phone
	replay_live=phone.apps.action(row,"查看卧室门外实况",connect_own_live)
	replay_live.hide()
	replay_restart=phone.apps.action(row,"重看",replay_from_start)
	replay_restart.hide()
	phone.apps.action(row,"返回核验记录",c.handbook.open.bind("records"))
	tick_replay(c.public.five_day.world.get("intrusion",{}),0.0)
	return true

func refresh_replay_frames(rows: Array):
	if replay_rows>=rows.size(): return
	var first_at=float(rows[0].get("at",0.0))
	for i in range(replay_rows,rows.size()):
		var row: Dictionary=rows[i]
		var frame=Image.new()
		if frame.load_jpg_from_buffer(Marshalls.base64_to_raw(row.jpeg))!=OK: continue
		var elapsed=maxi(0,roundi(float(row.get("at",first_at))-first_at))
		var source="侧院机位" if row.camera=="yard" else "车库机位"
		var detail={
			"approach":"有人从院外靠近。",
			"shutter":"人影移到画面左下。卷帘不在取景内。",
			"release":"卷帘升起，门外有人。",
			"garage":"人影越过卷帘，进了车库。",
			"inner":"这张只拍到车库。通往屋内的小门不在视野里。",
		}.get(row.phase,"留存画面。")
		textures.append(ImageTexture.create_from_image(frame))
		captions.append("%s  +%02d:%02d  ·  %s"%[source,elapsed/60,elapsed%60,detail])
	replay_rows=rows.size()

func show_replay_frame(index: int):
	if textures.is_empty() or replay_index==index: return
	replay_index=index
	replay_feed.texture=textures[index]
	replay_caption.text=captions[index]

func tick_replay(state: Dictionary,delta: float):
	if c.modal_key!="five_intrusion_replay" or not c.panel.visible or not is_instance_valid(replay_feed) or not replay_feed.is_inside_tree(): return
	var rows: Array=state.get("frames",[])
	refresh_replay_frames(rows)
	replay_feed.visible=not textures.is_empty()
	var f=c.public.five_day
	var pending=f.event=="D4-03" and f.done.has("wake") and not f.done.has("record")
	var offline=garage_disconnected()
	var can_record=pending and state.get("inner_broken",false) and textures.size()>=3
	if can_record and not replay_started:
		# An archive opened early may receive more frames while it is open.
		# Only the full replay starts the existing host timer.
		replay_started=true; replay_watched=0.0; replay_retry_at=0.0
		replay_from_start()
		c.request("five_intrusion_view","start","phone")
	replay_clock+=delta
	if not textures.is_empty(): show_replay_frame(mini(int(replay_clock/FRAME_SECONDS),textures.size()-1))
	var duration=maxf(6.0,FRAME_SECONDS*rows.size())
	if can_record:
		replay_watched+=delta
		if replay_watched>=duration and replay_watched>=replay_retry_at:
			replay_retry_at=replay_watched+.5
			c.request("five_intrusion_confirm","D4-03/record","phone")
	var channel=own_live_channel(state)
	replay_live.visible=not channel.is_empty()
	if replay_live.visible: replay_live.text="查看%s实况"%c.Layout.camera_label(channel)
	replay_restart.visible=(f.event!="D4-03" or f.done.has("record")) and not textures.is_empty()
	if not state.get("inner_broken",false) or textures.size()<3:
		replay_status.text="车库信号已中断；留存影像不完整。" if offline else "机位仍在记录。" if f.event=="D4-03" else "没有可用的入口影像。"
	elif replay_clock<duration:
		replay_status.text="正在回看留存影像"
	else:
		replay_status.text="车库信号中断 · 留存结束" if offline else "留存结束"

func visuals(delta: float):
	var s=c.public.five_day.world.get("intrusion",{})
	for key in ["shutter","inner"]:
		var seconds=float(s.get("damage_seconds" if key=="shutter" else "inner_seconds",0))
		var beat=int(seconds/1.5)
		if beat>int(sound_marks.get(key,0)):
			sound_marks[key]=beat; c.game.sound.spatial("door",c.door_pivot(w.reinforcement.DOORS[key]).global_position,-18)
			for actor_key in w.actors:
				if owns_actor(str(actor_key)) and c.public.five_day.world.actors[actor_key].phase==key: w.actors[actor_key].play_action("attack",.7)
	for room in lamps:
		lamps[room].visible="room"+str(room) in s.get("activated",[])
		var actor=c.public.five_day.world.actors.get("intruder_"+str(room),{})
		var age=float(c.public.total_time)-float(actor.get("next_hit",-10))+1.4
		var pounding=actor.get("phase","")=="pounding" and int(actor.get("hits",0))>0 and age>=0 and age<.75
		var door=c.door_pivot(DOORS[room])
		var center=Vector3.ZERO; var inward=Vector3.ZERO; var sideways=Vector3.ZERO
		if pounding:
			var box=preload("res://scripts/asset_library.gd").new().bounds(door)
			center=door.get_parent().to_global(box.get_center())
			inward=center-(c.ORIGIN+POSTS[room]); inward.y=0; inward=inward.normalized()
			sideways=inward.cross(Vector3.UP)
		for row in door_meshes[room]:
			var at=row.position+Vector3(0,0,.007*sin(age*65)*exp(-age*8)) if pounding else row.position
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
			sound_marks[str(room)]=int(actor.hits); c.game.sound.spatial("door",c.door_pivot(DOORS[room]).global_position,-15)
	tick_replay(s,delta)
