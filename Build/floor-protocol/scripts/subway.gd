extends Node

const Pass=preload("res://scripts/boarding_pass.gd")
const FACTS=Pass.FIELDS
const Pulse=preload("res://scripts/campaign/pulse_platform.gd")
const Slip=preload("res://scripts/campaign/pulse_ticket.gd")
var pulse=Pulse.new()
var foil=preload("res://scripts/campaign/ticket_foil.gd").new()
var press=preload("res://scripts/campaign/platform_press.gd").new()
var game
var scene
var refs={}
var actors={}
var people={}
var bodies=[]
var enabled=false
var truth={}
var closed_doors_receipt={}
var seen_cycle=-1
var seen_stage=""
var reflection: Node3D
const GrabLoops=preload("res://scripts/campaign/grab_loop.gd")
var handles:GrabLoops
var travel=0.0
var client_travel=0.0
var doors_amount=0.0

func setup():
	scene=load("res://scenes/metro_platform.tscn").instantiate(); game.world.add_child(scene)
	refs=scene.decode(scene.registry)
	press.build(refs)
	preload("res://scripts/campaign/line_fittings.gd").platform(scene,refs.train)
	handles=refs.train.get_node("GrabLoops")
	collect_bodies(scene)
	set_enabled(false)

func collect_bodies(node):
	if node is CollisionObject3D:
		node.set_meta("metro_layer",node.collision_layer); bodies.append(node)
	for child in node.get_children(): collect_bodies(child)

func active() -> bool:
	return game.state.get("metro",{}).get("stage","floor")!="floor"

func frozen() -> bool:
	return active() and game.state.metro.stage in ["departing","ambush"]

const PLATFORM=[Rect2(-7.9,38.15,9.25,28.7),Rect2(1.32,40.6,3.85,22.8)]

func contains(point: Vector2) -> bool:
	for section in PLATFORM:
		if section.has_point(point): return true
	return false

func onboard(pos: Vector3) -> bool:
	return pos.x>1.65 and pos.x<5.16 and pos.z>40.65+travel and pos.z<63.3+travel and absf(pos.y)<.4

func set_enabled(value: bool):
	enabled=value; scene.visible=value
	for body in bodies:
		body.collision_layer=int(body.get_meta("metro_layer")) if value else 0
	for key in refs.targets:
		if value: game.world.targets[key]=refs.targets[key]
		else: game.world.targets.erase(key)

func clear_views():
	pulse.clear()
	closed_doors_receipt.clear()
	if is_instance_valid(reflection): reflection.queue_free(); reflection=null
	for actor in actors.values(): actor.queue_free()
	actors.clear()
	for key in people:
		game.world.targets.erase(key)
		if is_instance_valid(people[key]): people[key].queue_free()
	people.clear(); seen_cycle=-1; seen_stage=""; travel=0; client_travel=0; doors_amount=0
	set_enabled(active())

func reset():
	game.state["metro"]={"stage":"floor"}
	truth.clear(); clear_views()
	game.director.automatic=true; game.monsters.automatic=true

func begin(demo: bool=false):
	if not game.authority or active() or (not demo and not game.objectives_done()): return
	game.state.rules=[]; game.state.mimic_active=false; game.state.blackout=false; game.state.night_phase="calm"
	game.director.automatic=false; game.monsters.automatic=false
	game.state.remaining=clampf(game.state.remaining,180,300)
	game.state["metro"]={"stage":"arriving","cycle":0,"at":game.state.elapsed,"inspected":{},"verified":{},"actors":[],"facts":{},"rejected":0,"result_reason":""}
	set_enabled(true); game._build_navigation()
	var ids=game.players.keys(); var roster_ids=[]
	for id in ids:
		var p=game.players[id]
		if p.captured: continue
		roster_ids.append(id)
		var pos=refs.arrival.global_position+Vector3((roster_ids.size()%3)*.70,0,floorf((roster_ids.size()-1)/3.0)*.9)
		move_player(p,pos)
		if p.local: arrive(pos)
		elif game.multiplayer.has_multiplayer_peer(): arrive.rpc_id(id,pos)
	var pool=game.cast.pool("staff"); truth.clear()
	var count=2+mini(2,roster_ids.size()/3)
	for i in range(count):
		var peer=roster_ids[i%roster_ids.size()]
		var fake=i<count-1
		var skin=game.players[peer].skin if fake or i%2==0 else pool[game.rng.randi_range(0,pool.size()-1)].key
		var name_tag=game.players[peer].name_tag if fake else "转乘员工"
		truth[i]=fake
		game.state.metro.actors.append({"id":i,"skin":skin,"name":name_tag,"claim":peer,"pos":Vector3(-2.8-i*.64,0,48.5+i*2.1),"yaw":0.0,"mode":"waiting","step":0,"verified":"","wait_until":game.state.elapsed+4.0+i,"copy_action":"idle"})
	if game.state.get("campaign_mode",false): Pulse.create(self)
	next_train()
	if not demo: game.task_complete("乘电梯抵达站台")
	if not game.state.get("campaign_mode",false):
		game.broadcast("车票背面写着：别跟和你同名的人上车。",5)

func move_player(p,pos: Vector3):
	p.position=pos; p.last_safe=pos; p.target_pos=pos; p.velocity=Vector3.ZERO
	p.hidden=false; p.monitor=false; p.stationary_monitor=false; p.safe_until=0
	# Face the centre doors, not the blank wall beyond the lift.
	p.yaw=atan2(pos.x-2.,pos.z-52.); p.rotation.y=p.yaw; p.pitch=0
	p.hold_progress=0; p.hold_key=""; p.task_hold=false
	game.storage.close(p)

@rpc("authority","call_remote","reliable")
func arrive(pos: Vector3):
	if not is_instance_valid(game.local_player): return
	move_player(game.local_player,pos)
	game.speech.close(); game.hud.close_modal()
	if game.state.get("campaign_mode",false): game.campaign_loading.crossing("metro","设施区")
	game.pointer.resume_from_ui()

func _notification(what: int):
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT,NOTIFICATION_APPLICATION_FOCUS_OUT] and foil:
		foil.release(0.)

func ticket_input(event: InputEvent) -> bool:
	if not active() or frozen() or game.phase!="playing" or game.ui_block or game.hud.modal!="" or game.hud.backpack.visible: return false
	var p=game.local_player
	if not is_instance_valid(p) or p.captured or p.monitor or p.death_until>game.state.elapsed: return false
	if game.state.metro.has("escort") and not game.hud.rules_visible and Pulse.input(self,p,event): return true
	if event.is_action_pressed("rules") or game.hud.rules_visible and event.is_action_pressed("pause"):
		game.hud.toggle_rules()
		if game.state.metro.has("escort"): foil.unfold(game.state.metro,p)
		return true
	if game.hud.rules_visible and game.state.metro.has("escort") and not event.is_action_pressed("fullscreen"):
		foil.input(game,event)
		return true
	return game.hud.rules_visible and not event.is_action_pressed("fullscreen")

func next_train():
	var m=game.state.metro
	m.cycle+=1; m.stage="arriving"; m.at=game.state.elapsed; m.inspected={}
	pulse.gaze.clear()
	# There is always a safe service by the third train, so bad RNG cannot end a run.
	var bad=m.cycle==1 or (m.cycle==2 and game.rng.randf()<.55)
	var anomaly=game.rng.randi_range(0,2) if bad else -1
	m.facts={"destination":"回收站" if anomaly==0 else "南出口","red_lights":anomaly==1,"window_shadow":anomaly==2}
	travel=0; client_travel=0

func unsafe_train() -> bool:
	var f=game.state.metro.facts
	return f.destination!="南出口" or f.red_lights or f.window_shadow

func hold(p,key: String,delta: float) -> bool:
	if not key.begins_with("metro_") and not key.begins_with("person_"): return false
	if not active() or game.state.metro.stage!="docked": p.hold_progress=0; return true
	# Revalidate server-side even if called outside the normal input loop.
	if not game._near(p,key,4.6): p.hold_progress=0; return true
	var m=game.state.metro
	if m.has("escort"):
		if not Pulse.station_block(self,m,p,key).is_empty():
			p.hold_progress=0.; return true
		if key in FACTS:
			p.hold_progress=0.; return true # gaze owns these even if E is down
		if key.begins_with("person_n"):
			var visitor=Pulse.passenger(m,key)
			if not visitor.is_empty(): Pulse.take(self,p,visitor,delta)
			return true
	if Pass.stamp_for(m,key,p)!="":
		p.hold_progress=0; return true
	p.hold_progress+=delta
	var duration=2.0 if key in ["metro_skip","metro_depart"] else 1.3
	if p.hold_progress<duration: return true
	p.hold_progress=0; p.inventory.begin(p,"interact")
	if key in FACTS:
		m.inspected[key]=true
		game.task_complete("核对列车"+Pass.PARTS[FACTS.find(key)],p.peer_id)
		game.broadcast_sound("scanner",game.world.targets[key].position)
	elif key=="metro_register":
		m.verified["p"+str(p.peer_id)]=true
		game.task_complete("登记活体签章",p.peer_id)
		if not m.has("escort"): game.speech.emit_line("p"+str(p.peer_id),p.name_tag,"我的签章办好了。上车前你再对一下。")
		game.broadcast_sound("scanner",game.world.targets[key].position)
	elif key.begins_with("person_"):
		verify(p,key.substr(7))
	elif key=="metro_skip":
		for ally in game.players.values():
			if not ally.captured and onboard(ally.position):
				game.notify_player(p.peer_id,"还有队友在车上。请所有人先回到站台，才能放弃本班。",5); return true
		m.rejected+=1
		game.task_complete("换乘下一班列车",p.peer_id)
		game.state.remaining=maxf(0,game.state.remaining-(8 if unsafe_train() else 25))
		for actor in m.actors:
			if m.has("escort") or actor.mode=="gone": continue
			actor.pos=Vector3(-3.0-actor.id*.65,0,48.5+actor.id*2.1)
			actor.mode="waiting" if actor.verified!="invalid" else "flee"; actor.step=0
		next_train()
		if not m.has("escort"): game.broadcast("下一班进站。签章仍有效。",4)
	elif key=="metro_depart": request_depart(p)
	return true

func verify(p,speaker: String):
	var m=game.state.metro
	if speaker.begins_with("p"):
		var peer=int(speaker.substr(1)); var other=game.players.get(peer)
		if not other or other.captured or other.hidden: return
		m.verified[speaker]=true
		game.task_complete("核验队友签章",p.peer_id)
		game.speech.emit_line(speaker,other.name_tag,"对，是我。名单和签章都在这儿，看清了再走。")
		game.notify_player(p.peer_id,other.name_tag+"：活体签章与联机员工登记一致。",5)
	elif speaker.begins_with("n"):
		if m.has("escort"): return
		var id=int(speaker.substr(1))
		for actor in m.actors:
			if actor.id!=id or actor.mode in ["gone","flee"]: continue
			var fake=truth.get(id,true)
			actor.verified="invalid" if fake else "valid"
			m.verified[speaker]=not fake
			game.task_complete("核验同行者签章",p.peer_id)
			game.speech.emit_line(speaker,actor.name,"别查了……我们刚才不是一直在一起吗？" if fake else "查好了？那我跟着你们走，别把我落下。")
			if fake:
				actor.mode="flee"; actor.step=0
				game.notify_player(p.peer_id,"签章异常：同名登记已占用，却没有活体回执。该同行者已被拒绝登车。",6)
				game.broadcast_sound("threat",actor.pos)
			else: game.notify_player(p.peer_id,"转乘员工：活体许可有效，可一同登车。",5)

func request_depart(p):
	var m=game.state.metro
	if not onboard(p.position): return
	if m.inspected.size()<3:
		game.notify_player(p.peer_id,"还未完成三处车况检查。先回站台查看目的地、灯组和车窗。",5); return
	var missing=0; var unverified=0
	for ally in game.players.values():
		if ally.captured: continue
		if not onboard(ally.position): missing+=1
		if not m.verified.get("p"+str(ally.peer_id),false): unverified+=1
	if missing>0 or unverified>0:
		game.notify_player(p.peer_id,"暂不能发车：%s 名队友未上车，%s 名员工未做活体登记。" % [missing,unverified],5); return
	if m.has("escort"):
		if m.escort<0:
			game.notify_player(p.peer_id,"副票还在你手里。回站台接林护士。",3); return
		if m.actors[m.escort].mode!="boarded" or m.actors.any(func(a): return a.mode=="returning"):
			game.notify_player(p.peer_id,"等林护士上车。",2); return
	# Resolve NPC boarding before committing departure; an unchecked follower can
	# still be walking through the doorway when the first player reaches the button.
	if m.actors.any(func(a): return a.mode=="boarding"):
		game.notify_player(p.peer_id,"有人正在门口上车。先核对同行者，待门口清空。",5); return
	var intruder=null
	for actor in m.actors:
		if actor.mode=="boarded" and truth.get(actor.id,true): intruder=actor; break
	m.at=game.state.elapsed; travel=0; client_travel=0
	if unsafe_train() or intruder!=null:
		m.stage="ambush"
		m.result_reason="同行的那张脸没有活体签章。你把它带出了第 07 层。" if intruder!=null else "你看见了异常，却仍然让列车发车。终点站没有出口。"
		if m.has("escort"):
			# This loss belongs to the closed train, not a downed player.
			# Never replace the playable platform checkpoint with a wiped party.
			if intruder!=null: m.result_reason="她跟你一起数到了三。你的心跳停了一拍，她的也停了。林护士还在站台上。"
			game.broadcast_sound("metro_depart",Vector3(3.4,1.4,52))
		else:
			for ally in game.players.values():
				if ally.captured: continue
				var source=ally.position+Vector3(-sin(ally.yaw),0,-cos(ally.yaw))*.92
				var skin=intruder.skin if intruder!=null else game.cast.pool("threat")[0].key
				game.monsters.begin_execution(ally,source,{"key":skin,"kind":"borrower","serial":9000+ally.peer_id})
	else:
		m.stage="departing"
		game.task_complete("全员登车，列车发车",p.peer_id)
		if game.state.get("campaign_mode",false): closed_doors_receipt=verified_departure()
		if m.has("escort"):
			game.speech.emit_line("n"+str(m.escort),"林护士","手给我。绷带松了。")
		else: game.broadcast("签章核对完成。请抓紧扶手，不要回应车窗里的声音。",5)
		game.broadcast_sound("metro_depart",Vector3(3.4,1.4,52))
	# The boarding roster is committed once the doors close.
	if game.multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		game.multiplayer.multiplayer_peer.refuse_new_connections=true

# The original departure gates have already accepted this train and roster.
# Keep only completed checks and the people actually aboard, not hidden truth.
func verified_departure() -> Dictionary:
	var m=game.state.metro
	var inspected=0
	for key in FACTS:
		if m.inspected.get(key,false)==true: inspected+=1
	var registered=0
	for ally in game.players.values():
		if not ally.captured and onboard(ally.position) and m.verified.get("p"+str(ally.peer_id),false)==true:
			registered+=1
	var transfer=0
	var refused=0
	for actor in m.actors:
		if m.has("escort"):
			if m.escort==actor.id and actor.mode=="boarded": transfer+=1
			elif actor.sample==m.reference: refused+=1
		elif actor.verified=="valid" and actor.mode=="boarded": transfer+=1
		elif actor.verified=="invalid" and actor.mode!="boarded": refused+=1
	return {"train_checks":inspected,"registered_aboard":registered,"transfer_aboard":transfer,"signature_refused":refused,"trains_declined":m.rejected}

func tick(delta: float):
	if not active(): return
	var m=game.state.metro
	if m.stage=="arriving" and game.state.elapsed-m.at>=7.0:
		m.stage="docked"; m.at=game.state.elapsed
		if not m.has("escort"): game.broadcast("车门已开。请核对车票。",3)
	if m.stage=="ambush" and game.state.elapsed-m.at>=(Pulse.LOST if m.has("escort") else 2.02):
		game.finish(false,m.result_reason); return
	if m.stage=="departing":
		var next=pow(maxf(0,game.state.elapsed-m.at),2)*1.65
		var shift=next-travel; travel=next
		for p in game.players.values():
			if p.captured: continue
			p.position.z+=shift; p.target_pos=p.position; p.last_safe=p.position; p.velocity=Vector3.ZERO
		for actor in m.actors:
			if actor.mode=="boarded": actor.pos.z+=shift
		if game.state.elapsed-m.at>=4.5: game.finish(true,"列车驶向南出口。核验过的同伴都在车上，站台上那几个身影渐渐看不见了。")
		return
	if m.stage!="docked": return
	var boarded=Pulse.boarded(self)
	if m.has("escort"):
		pulse.observe(self,delta)
		for actor in m.actors: Pulse.follow(self,actor,boarded,delta)
		return
	for actor in m.actors:
		if actor.mode=="gone": continue
		var copied=game.players.get(actor.claim)
		actor.copy_action="bag_hold" if copied and copied.inventory.bag_open else "idle"
		if actor.mode=="waiting" and boarded and game.state.elapsed>=actor.wait_until:
			if truth.get(actor.id,true) or actor.verified=="valid":
				actor.mode="boarding"; actor.step=0
				game.speech.emit_line("n"+str(actor.id),actor.name,"等等我，我和你一起上车。")
		if actor.mode not in ["boarding","flee"]: continue
		var route=[Vector3(-1.0,0,52),Vector3(3.2,0,52),Vector3(3.4,0,54.6+actor.id*.70)] if actor.mode=="boarding" else [Vector3(-3.0,0,43),Vector3(-7.3,0,39.4)]
		var dest=route[mini(actor.step,route.size()-1)]; var delta_pos=dest-actor.pos
		if delta_pos.length()<.10:
			actor.step+=1
			if actor.step>=route.size(): actor.mode="boarded" if actor.mode=="boarding" else "gone"
		else:
			actor.pos=actor.pos.move_toward(dest,delta*(1.5 if actor.mode=="boarding" else 2.5))
			actor.yaw=atan2(delta_pos.x,delta_pos.z)

func add_person(speaker: String, parent, position: Vector3, own: bool=false):
	var key="person_"+speaker
	if not people.has(key):
		var area=Area3D.new(); area.name=key; area.collision_layer=0 if own else 4; area.collision_mask=0; area.set_meta("interaction",key)
		var col=CollisionShape3D.new(); col.shape=CapsuleShape3D.new(); col.shape.radius=.33; col.shape.height=1.1; area.add_child(col)
		parent.add_child(area); area.position=Vector3(0,1.35,0); people[key]=area
	game.world.targets[key]={"position":position+Vector3(0,1.35,0),"area":people[key],"title":"核对同行者 · 长按 E 活体签章"}

# The shape in the glass has the silhouette of a member of the party.
# Keep it out of the guest registry, collisions, prompts and dialogue.
func window_shadow(m,delta: float):
	refs.silhouette.visible=m.facts.get("window_shadow",false) or m.stage=="ambush"
	if not refs.silhouette.visible or m.actors.is_empty(): return
	if not is_instance_valid(reflection):
		var double=preload("res://scripts/staff_avatar.gd").new()
		refs.silhouette.add_child(double)
		double.remove_from_group("dialogue_actors")
		var original=game.players.get(m.actors[0].claim)
		double.build(false,3,original.skin if m.has("escort") and original else m.actors[0].skin)
		var dark=StandardMaterial3D.new()
		dark.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		dark.albedo_color=Color("060b0d")
		for mesh in double.find_children("*","MeshInstance3D",true,false):
			mesh.material_override=dark
			mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		double.scale=Vector3(1.06,1.09,1.06)
		double.rotation.y=-.3
		reflection=double
	# A late turn after the inspector has finished, not a jump cut.
	var turn=-PI*.5 if m.inspected.has("metro_window") else -.3
	reflection.rotation.y=lerp_angle(reflection.rotation.y,turn,1.-exp(-2.2*delta))

func _process(delta):
	if not is_instance_valid(scene): return
	if enabled!=active(): set_enabled(active())
	if not active(): return
	for key in people.keys():
		if not is_instance_valid(people[key]):
			people.erase(key); game.world.targets.erase(key)
	var m=game.state.metro
	press.sync(m,game.local_player)
	var since=maxf(0,game.state.elapsed-m.at)
	var offset=pow(1.0-clampf(since/7.0,0,1),2)*55 if m.stage=="arriving" else pow(since,2)*1.65 if m.stage=="departing" else 0.0
	refs.train.position=refs.train.get_meta("docked_position")+Vector3(0,0,offset)
	handles.platform(m.stage,since,offset)
	if not game.authority and m.stage=="departing" and is_instance_valid(game.local_player):
		game.local_player.position.z+=offset-client_travel; client_travel=offset
	elif m.stage!="departing": client_travel=0
	var open=m.stage=="docked"
	doors_amount=move_toward(doors_amount,1.0 if open else 0.0,delta*1.6)
	var eased=smoothstep(0,1,doors_amount)
	for leaf in refs.leaves: leaf.position=leaf.get_meta("closed_position")+Vector3(0,0,float(leaf.get_meta("slide_sign"))*.94*eased)
	refs.barrier.collision_layer=0 if open else 1
	for key in refs.targets: refs.targets[key].position=refs.targets[key].area.global_position
	refs.destination.text=m.facts.get("destination","南出口")
	window_shadow(m,delta)
	for i in range(refs.lights.size()):
		var red=m.stage=="ambush" or (i==1 and m.facts.get("red_lights",false))
		refs.lights[i].light_color=Color("d92519") if red else Color("d9ded1")
		refs.lights[i].light_energy=.75 if not red else 1.6*(.7+sin(game.state.elapsed*13)*.3)
		refs.indicators[i].material_override=game.world.mats.red_emit if red else game.world.mats.emit
	if seen_cycle!=m.cycle:
		seen_cycle=m.cycle; game.sound.spatial("metro_arrival",Vector3(3.4,1.4,52),-14)
	if seen_stage!=m.stage:
		seen_stage=m.stage
		if m.stage=="docked": game.sound.spatial("metro_chime",Vector3(1.4,2,52),-14)
	if frozen():
		game.ui_block=true
		if is_instance_valid(game.local_player): game.local_player.velocity=Vector3.ZERO
	for actor in m.actors:
		var key=str(actor.id)
		if not actors.has(key):
			var view=load("res://scripts/staff_avatar.gd").new(); scene.add_child(view); view.build(false,3,actor.skin); actors[key]=view
		var view=actors[key]
		view.visible=actor.mode!="gone" and (m.stage!="ambush" or m.get("escort",-1)==actor.id)
		view.position=actor.pos; view.rotation.y=actor.yaw
		if m.has("escort"): pulse.present(self,actor,view,delta)
		view.moving=actor.mode in ["boarding","flee","returning"]
		view.locomotion="run" if actor.mode=="flee" else "walk" if view.moving else actor.copy_action
		if actor.mode!="gone": add_person("n"+key,view,actor.pos)
		elif people.has("person_n"+key): people["person_n"+key].collision_layer=0; game.world.targets.erase("person_n"+key)
	if m.has("escort"):
		pulse.feedback(self,delta)
		if is_instance_valid(game.local_player) and not game.local_player.captured:
			pulse.closeup(self,m,since)
	for p in game.players.values():
		if not p.captured: add_person("p"+str(p.peer_id),p,p.position,p.local)

func objective() -> String:
	var m=game.state.metro
	match m.stage:
		"arriving": return "末班列车进站 · 留在黄线内"
		"departing": return "核验完成 · 列车驶向南出口"
		"ambush": return "不要回头。"
	return "上车前排查异常 · 核对同行者"

func draw(h):
	if not active(): return
	var m=game.state.metro
	if game.local_player.death_until>game.state.elapsed: return
	if m.has("escort") and m.stage=="ambush":
		Slip.lost(h,m,game.state.elapsed-m.at)
		return
	if m.stage=="departing":
		var fade=clampf((game.state.elapsed-m.at-2.6)/1.7,0,1)
		if m.has("escort"): fade=smoothstep(1.38,2.65,game.state.elapsed-m.at)
		h.rect(Rect2(0,0,1440,900),Color(0,0,0,fade))
		if m.has("escort"): Slip.leaving(h,m,game.state.elapsed-m.at)
		elif fade>.3: h.text(Vector2(548,454),"下一站：南出口",32,Color("d0c3a4"),true)
		return
	if m.has("escort"): Slip.draw(h,self,m)
	else: Pass.draw(h,m)
