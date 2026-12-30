extends RefCounted
const Space=preload("res://scripts/campaign/campaign_space.gd")
const Feedback=preload("res://scripts/campaign/five_day_story_feedback.gd")
const BINDINGS={"laundry_counter":"laundry_service","laundry_washer":"five_laundry_washer","laundry_dryer":"five_laundry_dryer","laundry_back":"five_laundry_back","laundry_exit":"five_laundry_exit"}
const BACK="service_Laundry_DoorsWood"
const FRONT="service_Laundry_Door"
const COUNTER=Vector3(-45.27,.17,-70.98)
const SILL=Vector3(-47.245,.1344,-68.911)
const Items=preload("res://scripts/campaign/physical_items.gd")
const COUNTER_YAW=-PI*.5
const Rhythm=preload("res://scripts/campaign/drum_rhythm.gd")
const CYCLE_SECONDS=Rhythm.CYCLE_MS*.001
# Two lines at the door and counter (1.76 s, 1.20 s at DialogueTempo).
const CALL_GAP=3.5
const ECHO_LENGTH=2.16/preload("res://scripts/dialogue/dialogue_pace.gd").SPEECH_RATE
const REPEAT_GAP=ECHO_LENGTH+1.45
const REACTION_TURN=Vector2(.18,.70)
const REACTION_RELEASE=Vector2(6.0,6.55)
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
	set(value): _world=weakref(value)
var c
const Fronts=preload("res://scripts/campaign/laundry_portholes.gd")
var machines: Fronts
var panels={}
var original_admin: Node3D
var fittings: Node3D
var observed={}
var listened={}
var tap_pending=-1.
var stride=preload("res://scripts/campaign/second_stride.gd").new()
const Pocket=preload("res://scripts/campaign/laundry_pocket.gd")
var pocket: Pocket

func setup(world):
	w=world; c=w.c
	w.anchor("five_laundry_washer","04 洗衣",Space.point(c,"B04",Vector3(-45.84,.8,-73.72)),Space.point(c,"B04",Vector3(-45.84,.17,-74.65)))
	w.anchor("five_laundry_dryer","04 烘干",Space.point(c,"B04",Vector3(-46.64,.8,-75.73)),Space.point(c,"B04",Vector3(-46.64,.17,-74.8)))
	w.anchor("five_laundry_back","员工间",Space.point(c,"B04",Vector3(-48.53,1.4,-73.62)),Space.point(c,"B04",Vector3(-47.65,.17,-73.62)))
	c.targets.five_laundry_back.set_meta("door_proxy",BACK)
	c.targets.five_laundry_back.get_child(0).shape.size=Vector3(.37,.48,.93)
	w.anchor("five_laundry_exit","洗衣房正门",Space.point(c,"B04",Vector3(-47.25,1.35,-67.3)),Space.point(c,"B04",Vector3(-47.25,.17,-66.5)))
	c.targets.five_laundry_exit.collision_layer=0 # Wayfinding only, not an E target.
	original_admin=c.map.get_node("Buildings/Laundry/洗衣房店员")
	for pair in [["washer","Laundry_cover_009"],["dryer","Laundry_S_conver_02_003"]]:
		var mesh=c.map.get_node("Buildings/B04/"+pair[1]); var parent=mesh.get_parent(); var original=mesh.transform
		var bounds=parent.global_transform.affine_inverse()*mesh.global_transform*mesh.mesh.get_aabb()
		var hinge=Node3D.new(); hinge.name="FiveDayDrum_"+pair[0]; parent.add_child(hinge)
		# B04 is turned a quarter turn. Its local X measures door thickness,
		# not width; local +Z is the edge opposite the pull on both banks.
		hinge.position=bounds.get_center()
		hinge.position.z=bounds.end.z
		mesh.reparent(hinge,true); panels[pair[0]]={"mesh":mesh,"parent":parent,"transform":original,"hinge":hinge}
	# Mount all 32 doors once, while the block is loading. The first
	# resident crossing the 24 m audio radius must not compile spin glass
	# or make the whole bank of controls pop into existence.
	machines=Fronts.new()
	machines.name="LaundryFronts"
	w.root.add_child(machines)
	machines.fit(panels)

func restore():
	stride.reset()
	if is_instance_valid(pocket): pocket.retire()
	pocket=null
	for panel in panels.values():
		if is_instance_valid(panel.mesh) and is_instance_valid(panel.parent): panel.mesh.reparent(panel.parent,true); panel.mesh.transform=panel.transform
		if is_instance_valid(panel.hinge): panel.hinge.queue_free()
	panels={}
	if is_instance_valid(machines): machines.queue_free()
	machines=null
	if is_instance_valid(original_admin): original_admin.show()
	if is_instance_valid(fittings): fittings.queue_free()
	original_admin=null; fittings=null; tap_pending=-1.
	observed.clear(); listened.clear()

func initialize(event: String):
	if event!="D2-02": return
	var f=c.model.data.five_day
	f.world["laundry"]={"taken":{},"ready_at":-1.0,"loaded_at":-1.0,"collected":false,"voice":false,"latched":false,"intruded":false,"called_at":-1.0,"echo_at":-1.0}
	observed.clear(); listened.clear()
	w.spawn_actor("laundry_admin",4,Space.point(c,"B04",COUNTER),"counter")
	f.world.actors.laundry_admin.skin="cast/psx/Character_35_Female"
	w.set_door(BACK,false)

func migrate(f: Dictionary):
	var state=f.world.get("laundry",{})
	if state.is_empty(): return
	if not state.has("taken"):
		state.taken={}
		# The old dryer put a single operator underwater. Don't replay the
		# room, undo a seated bolt or demand a new pickup after their return.
		if f.event=="D2-02" and f.done.has("cloth"):
			if f.world.has("backwash") or f.done.has("admin") or state.latched: f.done.coat=true
			else: state.called_at=-1.; state.voice=false
	var row=f.world.actors.get("laundry_admin",{})
	if row.get("phase","") in ["exit","outside"]:
		var at=Space.point(c,"B04",COUNTER)
		row.phase="counter"; row.position=[at.x,at.y,at.z]; row.yaw=COUNTER_YAW; row.moving=false
		var body=w.actors.get("laundry_admin")
		if is_instance_valid(body): body.position=at; body.pursuit.stop(body)
	if state.get("latched",false) and f.world.actors.has("laundry_shadow"): f.world.actors.laundry_shadow.phase="left"

func try_glass(p):
	var state=c.public.five_day.world.laundry
	if state.get("beats",[]).size()>=Rhythm.LIMIT: return
	if not w.interaction.looking(p,c.targets[Rhythm.GLASS]): return
	tap_pending=float(c.public.total_time)
	c.request("five_knock","",Rhythm.GLASS)

func knock(id: int):
	var data=c.model.data
	if not Rhythm.running(data): return
	var p=c.game.players.get(id)
	var door=c.targets.get(Rhythm.GLASS)
	if not is_instance_valid(p) or p.captured or p.lift_riding or p.monitor or p.revive_target!=0 or p.inventory.bag_open or p.inventory.busy(p): return
	if not w.interaction.looking(p,door) or not Items.aimed(p,door,2.2): return
	if not Rhythm.record(data.five_day.world.laundry,float(data.total_time)): return
	data.revision+=1
	c.public=c.model.public_view()
	c.sync_state()

func room_inside(p: Vector3) -> bool:
	var point=Space.legacy(c,"B04",p-c.ORIGIN)
	return point.y<3 and point.x< -48.95 and point.x> -54.5 and point.z< -71.9 and point.z> -78.9

func guard(event: String,task: String,who: Dictionary) -> String:
	if event!="D2-02": return ""
	var f=c.model.data.five_day; var state=f.world.laundry
	if task=="cloth" and (float(state.ready_at)<0 or float(c.model.data.total_time)<float(state.ready_at)): return "4号机器仍在运行，请在公共区等停机提示。"
	if task=="admin" and (not state.voice or not seeing_admin(int(who.id))): return "看看柜台旁的管理员。"
	if task=="voice" and (float(state.get("echo_at",-1))<0 or not listening(int(who.id)) or float(listened.get(str(c.member_tokens.get(int(who.id),"")),0))<ECHO_LENGTH): return "再听一会儿。"
	if task=="latch" and c.game.players.values().any(func(p): return room_inside(p.global_position)): return "还有队员在员工间内，先退回公共区再扣闩。"
	if task=="coat" and not all_returned(state): return "每个人都得自己取衣。"
	if task=="leave" and (not state.latched or not clear_exit()): return "还有人在洗衣房里。"
	return ""

func take_coat(who: Dictionary):
	var p=c.game.players.get(int(who.id))
	if not is_instance_valid(p) or p.monitor or p.lift_riding or p.inventory.busy(p) or p.inventory.bag_open or p.revive_target!=0: return
	var washer=c.targets.five_laundry_washer
	if who.station!="laundry_washer" or not w.interaction.looking(p,washer) or not Items.aimed(p,washer): return
	w.air.start(w,p.peer_id)

func all_returned(state: Dictionary) -> bool:
	if not w.air.drums.is_empty() or c.game.players.is_empty(): return false
	for id in c.game.players:
		if not state.taken.has(c.member_tokens.get(id,"")): return false
	return true

func clear_exit() -> bool:
	# Outside players need not stand on a marker. Leave room for the glass
	# leaf to swing shut behind the last capsule, even if someone stops.
	for p in c.game.players.values():
		var at=Space.legacy(c,"B04",p.global_position-c.ORIGIN)
		if at.y>3.6 or at.y< -1.: continue
		if at.x> -53.6 and at.x< -39. and at.z> -79.1 and at.z<SILL.z+.36: return false
		if absf(at.x-SILL.x)<1.3 and absf(at.z-SILL.z)<1.25: return false
	return not c.game.players.is_empty()

func complete(task: String,station: String):
	var nearest=0
	var distance=INF
	var target=w.station_target(station)
	for id in c.game.players:
		var d=c.game.players[id].global_position.distance_squared_to(target.global_position)
		if d>=distance: continue
		nearest=id; distance=d
	if nearest>0:
		w.finish_task("D2-02",task,{"id":nearest,"online":c.game.players.keys(),"station":station,"token":c.member_tokens.get(nearest,""),"all_here":true})

func can_slide(who: Dictionary) -> bool:
	# One continuous pull closes the real leaf first. A blocked leaf or a
	# teammate crossing the threshold pauses the bolt instead of sealing it.
	return not c.model.flag(BACK+"_open") and absf(c.door_pivot(BACK).rotation.y)<.06 and guard("D2-02","latch",who).is_empty()

func effect(event: String,task: String,_who: Dictionary):
	if event!="D2-02": return
	var f=c.model.data.five_day; var state=f.world.laundry
	match task:
		"ticket": w.set_door(FRONT,true)
		"load": state.loaded_at=float(c.model.data.total_time); state.ready_at=float(c.model.data.total_time)+CYCLE_SECONDS
		"cloth": state.collected=true
		"coat":
			state.returned_at=float(c.model.data.total_time)
			var dry=not state.taken.values().has("wet")
			f.world.backwash="dry" if dry else "wet"
			var note="三扇门都钉着 04。只有挂白布的那扇没敲。我出来以后，白布还在门里。" if dry else "有扇门一直在敲。推开的时候，里面的人正用我的脸擦干手。"
			w.Rules.evidence(c.model,"fourth_drum","洗衣房 · 未登记的负一层",note)
			var tally="送洗 1 件。已领 %d 件。仍有 1 件待领。"%state.taken.size()
			w.Rules.publish_story_sms(c.model,"D2-02/stub","04 号 · 取件回执",tally+("您有一件影子留在本机。" if dry else "您带走的不是自己的影子。"))
		"voice": state.voice=true
		"latch":
			state.latched=true; w.set_door(BACK,false); w.set_door(FRONT,true)
			if f.world.actors.has("laundry_shadow"): f.world.actors.laundry_shadow.phase="left"
		"leave": w.set_door(FRONT,false)

func door_intercept(id: int,key: String) -> bool:
	if key!=BACK or not c.model.data.five_day.world.get("laundry",{}).get("latched",false): return false
	c.send_message(id,"员工间门闩已经扣紧。请从前门退出。"); return true

func owns_actor(key: String) -> bool: return key in ["laundry_admin","laundry_shadow"]

func counter_yaw(body: Node3D) -> float:
	# Use the same saved story clock as the first call, independent of each
	# listener's subtitle queue. World movement already replicates state.yaw.
	var f: Dictionary=c.model.data.five_day
	if f.event!="D2-02": return COUNTER_YAW
	var called_at=float(f.world.get("laundry",{}).get("called_at",-1.0))
	if called_at<0.0: return COUNTER_YAW
	var elapsed=float(c.model.data.total_time)-called_at
	if elapsed<=REACTION_TURN.x: return COUNTER_YAW
	var door=w.station_target("laundry_back")
	if not is_instance_valid(door): return COUNTER_YAW
	var toward: Vector3=door.global_position-body.global_position
	var turn=smoothstep(REACTION_TURN.x,REACTION_TURN.y,elapsed)
	if f.done.has("admin"): turn*=1.0-smoothstep(REACTION_RELEASE.x,REACTION_RELEASE.y,elapsed)
	return lerp_angle(COUNTER_YAW,atan2(toward.x,toward.z),turn)

func move(key: String,body: CharacterBody3D,_state: Dictionary,delta: float):
	if key=="laundry_admin":
		body.pursuit.stop(body)
		body.rotation.y=counter_yaw(body)
		return
	var target: Node3D=null
	for p in c.game.players.values():
		if room_inside(p.global_position) and body.pursuit.exposed(p): target=p; break
	if not is_instance_valid(target): body.pursuit.stop(body); return
	var destination=target.global_position; destination.x=minf(destination.x,c.ORIGIN.x+Space.point(c,"B04",Vector3(-49,0,0)).x)
	body.travel_speed=4.15
	if body.near(destination,.55): body.pursuit.stop(body)
	else: body.travel(c,destination,delta)
	body.pursuit.present_target(c,body,target,1.4)

func listening(id: int) -> bool:
	var p=c.game.players.get(id); var door=w.station_target("laundry_back")
	return is_instance_valid(p) and is_instance_valid(door) and not p.restrained() and not p.downed and not p.hidden and not p.traversing and p.global_position.distance_to(door.global_position)<=18

func seeing_admin(id: int) -> bool:
	var p=c.game.players.get(id); var actor=w.actors.get("laundry_admin")
	if not listening(id) or not is_instance_valid(actor) or p.get("focus_blocked")==true or (p.local and c.game.ui_block): return false
	var eye=p.global_position+Vector3.UP*1.5; var face=actor.global_position+Vector3.UP*1.5
	var direction=face-eye
	if direction.length_squared()<.01: return true
	var forward=Vector3(0,0,-1).rotated(Vector3.RIGHT,p.pitch).rotated(Vector3.UP,p.yaw)
	return forward.dot(direction.normalized())>preload("res://scripts/campaign/five_day_interaction.gd").SCENE_DOT and c.game.clear_line(eye,face)

func ambient(task: String):
	Feedback.record(c.model,"D2-02",task,"",{"id":0},"five_laundry_back")
	w.commit()

func near_door(id: int) -> bool:
	if not listening(id): return false
	var p=c.game.players[id]
	var to_door=w.station_target("laundry_back").global_position-p.global_position
	to_door.y=0
	return to_door.length()<4. or (to_door.length()<9. and Vector3.FORWARD.rotated(Vector3.UP,p.yaw).dot(to_door.normalized())>.65)

func tick(delta: float):
	var f=c.model.data.five_day
	if f.event!="D2-02" or not f.world.has("laundry"): return
	var state=f.world.laundry; var now=float(c.model.data.total_time)
	if state.latched:
		if clear_exit(): complete("leave","laundry_exit")
		return
	if float(state.ready_at)<0 or now<float(state.ready_at): return
	if not state.intruded and c.game.players.values().any(func(p): return room_inside(p.global_position)):
		state.intruded=true
		w.spawn_actor("laundry_shadow",1,Space.point(c,"B04",Vector3(-51,.17,-74.6)),"threat")
		f.world.actors.laundry_shadow.skin=f.world.actors.laundry_admin.skin
		c.model.fact("five_laundry_escape","员工间门后","我看见了两个穿绿毛衣的人。柜台那个没动。")
	# Wait for every resident to surface before speaking into the room.
	if not f.done.has("coat"):
		if f.done.has("cloth") and all_returned(state): complete("coat","laundry_washer")
		return
	var peers=c.game.players
	if float(state.get("called_at",-1))<0:
		if now-float(state.get("returned_at",-1.))<.86 or not peers.keys().any(listening): return
		state["called_at"]=now; state.voice=true; ambient("machine_stop")
	# Let the player catch the contradiction first. Only play a reply to
	# someone in earshot. A late arrival needs a real repeat, not silent time.
	var echo=float(state.get("echo_at",-1.))
	if f.done.has("admin") and not f.done.has("voice") and now-float(state.called_at)>=CALL_GAP:
		if (echo<0 or now-echo>=REPEAT_GAP) and peers.keys().any(near_door):
			echo=now; state["echo_at"]=now; listened.clear()
			# Only peers present at this actual cue can hear the entire line.
			# A restored timestamp alone never awards an observation.
			for peer in peers:
				if listening(int(peer)): listened[str(c.member_tokens.get(peer,""))]=0.
			ambient("echo")
	for id in peers:
		var token=str(c.member_tokens.get(id,""))
		if token.is_empty(): continue
		if not f.done.has("admin"):
			if seeing_admin(int(id)): observed[token]=float(observed.get(token,0))+minf(delta,.25)
			else: observed.erase(token)
			if float(observed.get(token,0))>=.8 and w.Rules.available(c.model.data,w.Rules.find_task(c.model.data,"admin")):
				w.finish_task("D2-02","admin",{"id":int(id),"online":peers.keys(),"station":"laundry_counter","token":token,"all_here":false})
				break
		elif not f.done.has("voice"):
			if listened.has(token) and now-echo<=ECHO_LENGTH+.25 and listening(int(id)):
				listened[token]=float(listened.get(token,0))+minf(delta,.25)
			else: listened.erase(token)
			if float(listened.get(token,0))>=ECHO_LENGTH and w.Rules.available(c.model.data,w.Rules.find_task(c.model.data,"voice")):
				w.finish_task("D2-02","voice",{"id":int(id),"online":peers.keys(),"station":"laundry_back","token":token,"all_here":false})
				break

func hint(key: String) -> String:
	var f=c.public.five_day
	var state=f.world.get("laundry",{})
	if state.is_empty(): return ""
	if f.event!="D2-02": return ""
	if key=="five_laundry_back":
		var opened=c.public.flags.get(BACK+"_open",false)
		if f.done.has("voice"): return "[ 按住 E ] 拉上门，扣紧门闩" if opened else "[ 按住 E ] 推上门闩"
		return "[ E ] 关门" if opened else "[ E ] 开门"
	if key=="five_laundry_washer" and f.done.has("ticket") and not f.done.has("load"):
		var p=c.game.local_player
		if p.inventory.equipped=="dirty_sheet": return "[ E ] 放入外套"
		return "[ E ] 拿出外套" if p.inventory.amount("dirty_sheet",p)>0 else "让拿着外套的人来"
	if key=="five_laundry_washer" and f.done.has("cloth") and not f.done.has("coat"):
		var peer=c.game.local_player.peer_id
		if Rhythm.claimed(c.public,peer): return Rhythm.instruction(c.public,peer)
		if w.air.drawing()>=0.: return "滚筒还在转……"
		return "[ E ] 取回我的外套"
	if key=="five_laundry_dryer" and f.done.has("load") and not state.collected:
		if Rhythm.running(c.public):
			if tap_pending>=0. and float(c.public.total_time)-tap_pending<.2: return ""
			if is_instance_valid(fittings) and float(c.public.total_time)-fittings.strike<.2: return ""
			return "[ E ] 敲敲机门" if state.get("beats",[]).size()<Rhythm.LIMIT else ""
		return "[ E ] 取出帆布"
	return ""

func visuals(delta: float):
	var f=c.public.five_day; var state=f.world.get("laundry",{})
	if is_instance_valid(original_admin): original_admin.visible=not f.world.actors.has("laundry_admin")
	var player=c.game.local_player
	stride.tick(w,player,delta)
	var nearby=not state.is_empty() and is_instance_valid(player) and player.global_position.distance_squared_to(c.targets.five_laundry_back.global_position)<=24.*24.
	pocket=Pocket.follow(pocket,w.actors.get("laundry_admin"),c.public,nearby,c.dialogue_audio)
	if not nearby:
		if is_instance_valid(fittings):
			fittings.queue_free(); fittings=null
			for panel in panels.values(): panel.hinge.rotation.y=0.
			machines.tick(0.,-1.,-1.,-1.,true)
		return
	if not is_instance_valid(fittings):
		var door=c.door_pivot(BACK)
		if not is_instance_valid(door): return
		fittings=preload("res://scripts/campaign/laundry_fittings.gd").new()
		w.root.add_child(fittings); fittings.setup(c,door)
	var admin=w.actors.get("laundry_admin")
	if is_instance_valid(admin) and not c.game.authority: admin.pursuit.stop(admin)
	var shadow=w.actors.get("laundry_shadow")
	if is_instance_valid(shadow):
		# The same sweater and face, but just too tall for this doorway.
		shadow.avatar.scale=Vector3(.97,1.13,.97)
		shadow.avatar.rotation.z=.125
	var now=float(c.public.total_time)
	fittings.update(c,f,state,now)
	if tap_pending>=0. and fittings.strike>=tap_pending:
		if now-tap_pending<.36 and player.inventory.equipped=="none":
			player.arm_motion.knock_at=fittings.strike
		tap_pending=-1.
	var draw=w.air.drawing()
	var elapsed=now-float(state.loaded_at)
	for key in panels:
		var hinge=panels[key].hinge
		var angle=0.
		if f.event=="D2-02":
			if key=="washer" and state.loaded_at>=0 and elapsed<.87: angle=1.09
			if key=="washer" and fittings.offering and draw<1.09: angle=1.42
			if key=="dryer" and state.loaded_at>=0 and now>=float(state.ready_at): angle=-1.46 if state.collected else -1.32
			elif key=="dryer" and fittings.strike>=0.:
				var age=now-fittings.strike-.10
				if age>0. and age<.28: angle=.041*sin(age*62.)*exp(-age*14.)
		var rate=11. if key=="washer" and draw>=1.09 else 3.8
		hinge.rotation.y=move_toward(hinge.rotation.y,angle,delta*rate)
	machines.tick(now,state.loaded_at,state.ready_at,fittings.strike,state.collected,draw)

func dialogue(task: String) -> String:
	match task:
		"ticket": return "管理员：票给你，4号。外套放自助机，帆布就在旁边干衣机里。\n取衣票写明：4号自助机，无员工间领取流程。"
		"load": return "玩家：帆布我等机器停了再取。\n4号机器开始最后一段运转。"
		"cloth": return "帆布拿出来了。背后，04 号洗衣机的锁自己弹开了。"
		"coat": return "衣领上缝着我的名字。刚伸手拿，整个人就被拽进去了。"
		"admin": return "管理员一直在你看得见的柜台旁整理零钱。门后突然传来同样的声音：洗好了，进来拿吧。\n管理员抬头：谁在里面？"
		"voice": return "员工间内：帆布我等机器停了再取。"
		"latch": return "员工间门闩扣紧。敲击声从肩高的位置移到了贴近地面的位置。"
		"leave": return "隔着玻璃门，柜台上的红零钱包还在她手里。"
	return ""
