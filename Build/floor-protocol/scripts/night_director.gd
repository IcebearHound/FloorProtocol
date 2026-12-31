extends Node
const Returns=preload("res://scripts/campaign/safe07_lost_property.gd")
const Levels=preload("res://scripts/campaign/safe07_levels.gd")

# All threat, custody and visitor decisions run on the host. Clients draw state.
var game: Node
var automatic=true
var path: PackedVector3Array=PackedVector3Array()
var path_clock=0.0
var contact={}
var dossier: Node3D
var case_label: Label3D
const Car=preload("res://scripts/campaign/dispatch_car.gd")
const APPOINTMENTS=["041 / 配电检修", "072 / 档案移交", "116 / 医务复核", "209 / 客房回访"]

func build():
	game.world.target("dossier",Vector3(0,-100,0),"遗落档案 · 按住 E 接手",Vector3(.8,.7,.8))
	game.world.targets.dossier.area.collision_layer=0
	dossier=preload("res://scripts/held_prop_factory.gd").create("case",game.world.library)
	game.world.add_child(dossier)
	case_label=game.world.text3("出 楼 档 案",Vector3.ZERO,24,Color("e6cea0"),0,.006)
	preload("res://scripts/campaign/safe07_floor_print.gd").dropped(case_label)

func reset():
	game.state.merge({"night_phase":"calm","phase_until":65.0 if game.selected_difficulty==0 else 45.0,"encounters":0,"blackout":false,
		"pressure":0.0,"mimic_target":0,"mimic_watched":false,"mimic_repel_until":0.0,
		"mimic_started":0.0,"mimic_repels":0,"case_carrier":0,"case_ground":false,
		"case_pos":Vector3.ZERO,"case_delivered":false,"case_handoffs":0,"case_last_owner":0,
		"elevator_called":false,"elevator_ready_at":0.0,"elevator_announced":false,
		"visitor_crosschecked":false,"visitor_expected":0,"visitor_claim":0,
		"visitor_errors":0,"shift_grade":"","rescues":0})
	path.clear()
	contact.clear()
	var threats=game.cast.pool("threat")
	game.state["warden_skin"]=""
	game.state["mimic_skin"]=""
	roll_visitor()

func roll_visitor():
	var s=game.state
	s["visitor_serial"]=int(s.get("visitor_serial",0))+1
	s.visitor_number=game.rng.randi_range(170,990)
	s.visitor_expected=game.rng.randi_range(0,3)
	# A plausible forged stamp is insufficient: the appointment must also match.
	s.visitor_claim=s.visitor_expected if game.rng.randf()<.65 else (s.visitor_expected+game.rng.randi_range(1,3))%4
	s.visitor_checked=false
	s.visitor_crosschecked=false
	var staff=game.cast.pool("staff")
	s["visitor_skin"]=staff[game.rng.randi_range(0,staff.size()-1)].key

func visitor_valid() -> bool:
	var s=game.state
	return int(s.visitor_number)%2==int(s.parity) and s.visitor_claim==s.visitor_expected

func add_pressure(amount: float):
	var s=game.state
	s.pressure=clampf(s.pressure+amount,0,100)
	if s.night_phase=="calm": s.phase_until=maxf(s.elapsed+8,s.phase_until-amount*.35)

func cue(reason: String):
	var s=game.state
	if s.night_phase in ["omen","hunt"]: return
	s.night_phase="omen"
	s.phase_until=s.elapsed+7
	s.blackout=false
	if not s.get("campaign_mode",false): game.broadcast(reason+" / 听到第三次敲击后，检查身后。",7)
	game.broadcast_sound("door",game.world.targets.door_reception.position)
	game.log_event("异常前兆",reason)

func tick(delta: float):
	var s=game.state
	if automatic and s.elapsed>=s.phase_until:
		match s.night_phase:
			"calm": cue("走廊里多出了一组脚步声")
			"omen":
				s.night_phase="hunt"
				s.phase_until=s.elapsed+game.rng.randf_range(21,27)
				s.encounters+=1
				s.blackout=s.encounters%2==1
				spawn_mimic()
				_announce_mimic_hunt()
			"hunt":
				s.erase("exposure_wave")
				s.night_phase="recovery"
				s.phase_until=s.elapsed+(25 if s.get("difficulty",1)==0 else 12 if s.get("difficulty",1)==2 else 18)
				s.mimic_active=false
				s.blackout=false
				s.pressure=maxf(0,s.pressure-35)
				if not s.get("campaign_mode",false): game.broadcast("脚步停止，照明恢复。趁现在补给、救援或搬运档案。",6)
			"recovery":
				s.night_phase="calm"
				s.phase_until=s.elapsed+game.rng.randf_range(19,32)-s.pressure*.12
	if s.night_phase=="omen":
		var previous=int(ceil(s.phase_until-s.elapsed+delta))
		var current=int(ceil(s.phase_until-s.elapsed))
		if current!=previous and current in [4,1]: game.broadcast_sound("door",game.world.targets.door_reception.position)
	# A forced hunt already has its own pursuer(s). Don't also summon a
	# watcher against a random teammate. A scheduled hunt still runs normally.
	if s.night_phase=="hunt" and not s.get("exposure_wave",false) and not s.mimic_active and s.elapsed>=s.mimic_repel_until and automatic:
		spawn_mimic()
	if s.case_carrier!=0 and game.players.has(s.case_carrier): s.case_pos=game.players[s.case_carrier].position
	if s.elevator_called and not s.elevator_announced and s.elapsed>=s.elevator_ready_at-(Car.OPEN if Car.called(s) else 0.):
		s.elevator_announced=true
		if not s.get("campaign_mode",false): game.broadcast("电梯已到。行动中的员工全部进入电梯，长按 E 核验撤离。",7)
		game.broadcast_sound("bell",Vector3(0,1,16))
	if Car.called(s): Car.board(game)

func _announce_mimic_hunt():
	# In the campaign the eye and bearing are driven by the actual hunt.
	if game.guidance.campaign_facility(): return
	game.broadcast("应急供电。短暂直视可使凝视客停步；持续盯视会暴露身份。Z 感应仪可驱散。",8)

func choose_target():
	var chosen=null
	var best=-INF
	for p in game.players.values():
		if not game.monsters.eligible(p): continue
		var separation=12.0
		for ally in game.players.values():
			if ally==p or ally.captured or ally.hidden or not game.monsters.on_patrol_floor(ally): continue
			separation=minf(separation,p.position.distance_to(ally.position))
		var score=separation+p.exposure*.07+(5 if game.state.case_carrier==p.peer_id else 0)
		if score>best:
			best=score
			chosen=p
	return chosen

func spawn_mimic() -> bool:
	if preload("res://scripts/campaign/safe07_underprint.gd").quiet(game.state): return false
	var s=game.state
	var target=choose_target()
	if target==null or not game.nav_ready: return false
	var candidates: Array=[]
	for pos in game.world.layout.routes: candidates.append(pos)
	# Choose a navigable position at least 6.5 m from every employee.
	var chosen=Vector3.ZERO
	var best=-INF
	for candidate in candidates:
		var distance=candidate.distance_to(target.position)
		if distance<7 or distance>17 or Levels.number(candidate)!=Levels.number(target.position): continue
		var safe=true
		for ally in game.players.values():
			if not ally.captured and ally.position.distance_to(candidate)<6.5: safe=false
		if not safe: continue
		var start=game.reachable_cell(candidate)
		var goal=game.reachable_cell(target.position)
		if game.nav.get_point_path(start,goal).is_empty(): continue
		var score=18-distance+(6 if not observing(target,candidate) else 0)
		if score>best:
			best=score
			chosen=Levels.point(start)
	if best==-INF:
		s.mimic_repel_until=s.elapsed+2
		return false
	s.mimic=chosen
	s.mimic_active=true
	s.mimic_target=target.peer_id
	s.mimic_skin=game.cast.pool("threat").filter(func(e): return "watcher" in e.key)[0].key
	s.mimic_started=s.elapsed
	if s.get("campaign_mode",false):
		s["recoil_until"]=0.
		s["stare"]=0.
		s["grip"]={}
	s.mimic_watched=false
	path.clear()
	path_clock=1
	contact.clear()
	game.broadcast_sound("enemy_gaze_find",chosen+Vector3.UP*1.47)
	game.log_event("凝视客出现",target.name_tag)
	return true

func observing(p,position: Vector3) -> bool:
	if p.captured or p.downed or p.hidden or p.monitor or p.focus_blocked or (p.local and game.ui_block): return false
	var eye=p.position+Vector3(0,1.04 if p.crouching else 1.64,0)
	var offset=position+Vector3(0,1.55,0)-eye
	if offset.length()>14 or offset.length()<.01: return false
	var yaw=p.yaw if p.local else p.target_yaw
	var forward=Vector3(-sin(yaw)*cos(p.pitch),sin(p.pitch),-cos(yaw)*cos(p.pitch))
	return forward.dot(offset.normalized())>.80 and game.clear_line(eye,position+Vector3(0,1.55,0))

func can_pursue(p) -> bool:
	return game.monsters.eligible(p) and p.position.distance_to(game.state.mimic)<18 and game.clear_line(game.state.mimic+Vector3(0,1.5,0),p.position+Vector3(0,1.04 if p.crouching else 1.6,0))

## Shared public second bell window. The view decides where the rule applies
## using the same floor zoning as the current player movement guard.
static func second_bell_active(s: Dictionary) -> bool:
	var phase=fmod(float(s.elapsed),48.0)
	return s.rules.has("bell") and phase>=40.0 and phase<44.0

const GRIP_TIME=1.35
const GRIP_REACH=1.92
const STARE_TIME=.85
const STARE_DISTANCE=5.
const RECOIL=2.6

func tick_mimic(delta: float):
	var s=game.state
	var story=s.get("campaign_mode",false)
	if story and not s.has("grip"): s["grip"]={}
	if not s.mimic_active or not game.nav_ready:
		if story: s.grip.clear()
		game.lockers.cancel("mimic")
		for p in game.players.values(): p.gaze=maxf(0,p.gaze-delta*2)
		return
	var forced_still=second_bell_active(s)
	var watched=false
	var close_look=false
	for p in game.players.values():
		if not game.monitoring.mimic_cloaked() and observing(p,s.mimic) and (not story or game.monsters.eligible(p)):
			watched=true
			if p.position.distance_to(s.mimic)<=STARE_DISTANCE: close_look=true
			if not forced_still:
				p.gaze=minf(6,p.gaze+delta)
				if p.gaze>3: p.exposure=minf(100,p.exposure+delta*9)
		else: p.gaze=maxf(0,p.gaze-delta*2)
	s.mimic_watched=watched
	# A continuous close stare buys enough time to slip past with the case.
	# Shared sight is a single clock, never summed across players.
	var recoiling=story and s.elapsed<s.get("recoil_until",0.)
	if story:
		s.stare=float(s.get("stare",0.))+delta if close_look and not forced_still and not recoiling else 0.
		if s.stare>=STARE_TIME:
			s["recoil_until"]=s.elapsed+RECOIL
			s.stare=0.
			recoiling=true
			game.broadcast_sound("record",s.mimic)
			game.log_event("凝视客退缩","迎面凝视")
	# Direct sight is required on every server tick; no remembered or noise target.
	game.lockers.cancel("mimic")
	var target=game.players.get(s.mimic_target)
	if target==null or not can_pursue(target):
		target=null
		var nearest=INF
		for candidate in game.players.values():
			if can_pursue(candidate) and candidate.position.distance_to(s.mimic)<nearest:
				target=candidate; nearest=candidate.position.distance_to(s.mimic)
	if target==null:
		if story: s.grip.clear()
		s.mimic_target=0; path.clear(); contact.clear()
		return
	s.mimic_target=target.peer_id
	var destination=target.position
	path_clock+=delta
	# Don't slide into the victim's camera while they are turning around.
	var reached=story and target.position.distance_to(s.mimic)<1.58
	if not reached and not watched and not recoiling and not forced_still and s.elapsed-s.mimic_started>1.5:
		if path_clock>=.35:
			path_clock=0
			path=game.nav.get_point_path(game.reachable_cell(s.mimic),game.reachable_cell(destination),true)
		if path.size()>1:
			var goal=path[1]
			if not game.try_ai_door(s.mimic,goal): goal=s.mimic
			var next=s.mimic.move_toward(goal,delta*(3.5 if game.monitoring.mimic_cloaked() else 4.4))
			if game.clear_line(s.mimic+Vector3(0,.9,0),next+Vector3(0,.9,0)):
				var direction=goal-s.mimic
				s.mimic=next
				if direction.length()>.02: s.mimic_yaw=atan2(direction.x,direction.z)
			if s.mimic.distance_to(goal)<.08: path.remove_at(0)
	if watched or reached:
		var offset=target.position-s.mimic
		s.mimic_yaw=atan2(offset.x,offset.z)
	for p in game.players.values():
		if not p.hidden and not p.captured and p.position.distance_to(s.mimic)<3.8 and game.monitoring.mimic_cloaked() and game.monsters.on_patrol_floor(p):
			s["mimic_reveal_until"]=s.elapsed+6
			s["mimic_attack_after"]=s.elapsed+game.monsters.Timeline.MIMIC_REVEAL_GRACE
			game.broadcast_sound("record",s.mimic)
		var caught=false
		if story:
			# Eye contact by any player breaks every grip. A wall, bell or
			# leaving reach also interrupts it, not merely the on-screen cue.
			if watched or recoiling or forced_still or not can_pursue(p) or p.position.distance_to(s.mimic)>=GRIP_REACH or s.elapsed<s.get("mimic_attack_after",0.0):
				s.grip.erase(p.peer_id)
			else:
				if not s.grip.has(p.peer_id): game.broadcast_sound("attack_breath",s.mimic)
				s.grip[p.peer_id]=float(s.grip.get(p.peer_id,0.))+delta
				caught=s.grip[p.peer_id]>=GRIP_TIME
		else:
			var touching=not p.captured and not p.hidden and p.safe_until<=s.elapsed and p.position.distance_to(s.mimic)<1.05 and game.clear_line(p.position+Vector3(0,1,0),s.mimic+Vector3(0,1,0))
			contact[p.peer_id]=float(contact.get(p.peer_id,0))+delta if touching and not watched and not forced_still and s.elapsed>=s.get("mimic_attack_after",0.0) else 0.0
			caught=contact[p.peer_id]>=game.monsters.Timeline.MIMIC_CONTACT
		if caught and game.monsters.eligible(p):
			if story and preload("res://scripts/campaign/ninth_shift.gd").substitute(game,p):
				contact.clear()
				break
			game.monsters.begin_execution(p,s.mimic)
			game.world.mimic.play_action("kill_grab",game.monsters.Timeline.DURATION)
			s.mimic_active=false
			s.mimic_repel_until=s.elapsed+10
			break

func repel(p) -> bool:
	var s=game.state
	if not s.mimic_active or not game.monsters.on_patrol_floor(p): return false
	if p.position.distance_to(s.mimic)>7 or not game.clear_line(p.position+Vector3(0,1.4,0),s.mimic+Vector3(0,1.4,0)): return false
	s.mimic_active=false
	s.mimic_repel_until=s.elapsed+12
	s.mimic_repels+=1
	contact.clear()
	game.broadcast_sound("record",s.mimic)
	s["pulse_owner"]=p.peer_id
	s["pulse_end"]=s.mimic_repel_until
	game.log_event("驱散凝视客",p.name_tag)
	return true

func drop_case(p):
	var s=game.state
	if s.case_carrier!=p.peer_id: return
	s.case_carrier=0
	s.case_ground=true
	if p.inventory.equipped=="case": p.inventory.equipped="none"
	# Capture and disconnect release custody before closing the locker.
	# The occupied pocket is behind its leaf; leave the binder in the aisle.
	var at=p.hide_return if p.hidden else p.position
	var lane=Returns.Passage.lane(s,p)
	var water=Returns.Passage.water(s.get("imprints",{}),p.peer_id)
	var address=Returns.address(at,lane,water) if Levels.on_site(s) else ""
	s.case_pos=at if address.is_empty() else Returns.case_stop(at,lane,water)
	if address.is_empty():
		game.broadcast("档案遗落在"+room_name(s.case_pos)+"。按住 E 可重新接手。",5)
	else:
		game.log_event("失物收转","交接袋先一步送到"+address+"。领取人一栏还是空的。")
		game.broadcast("出楼档案已退到"+address+"。按住 E 重新接手。",5)
		game.broadcast_sound("case_clasp",s.case_pos+Vector3.UP*.48)
	update_case_target()

func update_case_target():
	var s=game.state
	var dropped=s.get("case_ground",false)
	var pos=s.get("case_pos",Vector3.ZERO)+Vector3(0,.48,0) if dropped else Vector3(0,-100,0)
	var layer=4 if dropped else 0
	if game.world.targets.dossier.area.collision_layer!=layer: game.world.targets.dossier.area.collision_layer=layer
	game.world.targets.dossier.position=pos
	game.world.targets.dossier.area.position=pos

# Campaign reader: a keycap is a promise. The local indicator and the
# authoritative hold must agree even before arrival or after a handoff.
func outside_lift() -> int:
	if Car.called(game.state):
		var n=Car.passengers(game)
		return n.y-n.x
	var missing=0
	for ally in game.players.values():
		if ally.captured: continue
		# A new shift starts in this very lobby. An unconfirmed spawn or
		# an execution awaiting its downed tick is not a standing arrival.
		if ally.downed or ally.death_until>0. or ally.hidden or game.network_session.waiting_for_play(ally.peer_id) or game.world.layout.at(ally.position).id!="elevator":
			missing+=1
	return missing

func assembly_hint() -> String:
	for ally in game.players.values():
		if ally.captured: continue
		if ally.downed or ally.death_until>0.: return "先救回同伴，再核验撤离"
		if game.network_session.waiting_for_play(ally.peer_id): return "等待同伴进入夜班"
	return "还有 %d 人未到电梯"%outside_lift()

func lift_step(p) -> String:
	var s=game.state
	if not s.power_done: return "off"
	if not game.objectives_done(): return "orders"
	if not s.case_delivered:
		if s.case_ground: return "lost"
		if s.case_carrier!=p.peer_id: return "escort"
		if p.inventory.equipped!="case": return "equip"
		return "file"
	if not s.elevator_called: return "call"
	if s.elapsed<s.elevator_ready_at: return "wait"
	if Car.called(s):
		if not Car.aboard(s,p): return "enter"
		return "gather" if outside_lift()>0 else "riding"
	return "gather" if outside_lift()>0 else "depart"

func filing_time() -> float:
	return Car.FILE_TIME if game.state.get("campaign_mode",false) else 2.

func on_hold(p,key: String,delta: float) -> bool:
	var s=game.state
	if key not in ["archive","dossier","exit"]: return false
	if (key=="archive" and s.archive_done) or (key=="dossier" and not s.case_ground):
		p.hold_progress=0
		return true
	# The motor needs continuous contact, not just an aim check at the
	# last tick. A pivot or occlusion returns the binder to the carrier.
	var step=lift_step(p) if key=="exit" else ""
	if key=="exit":
		# Don't bank a departure while the car is moving or a teammate
		# is still outside. Only the standalone shift has a final press.
		if step not in ["file","call","depart"] or p.monitor or p.inventory.bag_open or p.inventory.busy(p) or (p.local and p.turn_phase<1.):
			p.hold_progress=0.
			return true
		if step!="depart" and not preload("res://scripts/campaign/physical_items.gd").aimed(p,game.world.targets.exit.area):
			p.hold_progress=0.
			return true
		if s.get("campaign_mode",false) and preload("res://scripts/campaign/safe07_underprint.gd").hold_departure(game,p):
			p.hold_progress=0.
			return true
	p.hold_progress+=delta
	if key=="archive" and s.has("double_entry") and not preload("res://scripts/campaign/double_entry.gd").sealed(s):
		p.hold_progress=0
		return true
	if key=="archive" and not s.archive_done and p.hold_progress>=(preload("res://scripts/campaign/double_entry.gd").DRAW_TIME if s.has("double_entry") else 3.):
		s.archive_done=true
		game.task_complete("取出封存档案",p.peer_id)
		s.case_carrier=p.peer_id
		s.case_last_owner=p.peer_id
		s.case_pos=p.position
		s.polluted_channel=3
		s["surge_until"]=s.elapsed+8
		game.campaign.introduce_items(p.peer_id,[{"key":"case","flow":"seal"}])
		if not s.get("campaign_mode",false) and game.players.size()>1: game.broadcast(p.name_tag+"取出了档案。一起送到电梯。",4)
		cue("档案柜关上的声音，比你晚了一拍")
		game.log_event("档案封存",p.name_tag)
	elif key=="dossier" and s.case_ground and p.hold_progress>=.8:
		s.case_ground=false
		s.case_carrier=p.peer_id
		game.task_complete("找回遗落的档案",p.peer_id)
		if s.case_last_owner!=p.peer_id: s.case_handoffs+=1
		s.case_last_owner=p.peer_id
		update_case_target()
		game.campaign.introduce_items(p.peer_id,[{"key":"case","flow":"take"}])
	elif key=="exit" and p.hold_progress>=filing_time():
		p.hold_progress=0
		if not s.case_delivered:
			if game.players.get(s.case_carrier)!=p: return true
			s.case_delivered=true
			if p.inventory.equipped=="case": p.inventory.equipped="none"
			s.case_carrier=0
			s.case_ground=false
		if not s.elevator_called:
			s.elevator_called=true
			game.task_complete("档案入柜，电梯已呼叫",p.peer_id)
			s.elevator_ready_at=s.elapsed+(Car.TRAVEL if Car.called(s) else 18.)
			if Car.called(s): game.broadcast_sound("switch",game.world.targets.exit.position)
			if not s.get("campaign_mode",false): game.broadcast("电梯将在 18 秒后抵达。档案已安全入柜；接回队友，准备最终核验。",7)
			cue("电梯回应了呼叫。走廊里的员工也回应了")
			return true
		if step=="depart": game.finish(true,"档案已入柜，电梯核验通过。夜班交接完成。")
	return true

func case_status() -> String:
	var s=game.state
	if s.get("case_delivered",false): return "档案已入电梯保管柜"
	if s.get("case_carrier",0)!=0:
		var p=game.players.get(s.case_carrier)
		if p!=null: return p.name_tag+"携带 / "+room_name(p.position)
	if s.get("case_ground",false): return "遗落 / "+room_name(s.case_pos)
	return "档案室待封存"

func room_name(pos: Vector3) -> String:
	return game.world.layout.at(pos).title

func grade() -> String:
	var s=game.state
	if s.result!="success": return "未完成"
	var score=100-s.captures*15-s.visitor_errors*8-s.violations*3+mini(9,s.tapes.size()*3)+mini(6,s.rescues*3)
	return "S / 无痕交接" if score>=98 else "A / 可靠员工" if score>=80 else "B / 带险交接" if score>=60 else "C / 幸存记录"

func _process(_delta):
	if game.state.is_empty():
		dossier.visible=false
		case_label.visible=false
		return
	update_case_target()
	var s=game.state
	if s.get("case_carrier",0)!=0 and game.players.has(s.case_carrier):
		case_label.hide()
		var p=game.players[s.case_carrier]
		var feeding=s.get("campaign_mode",false) and p.hold_key=="exit" and p.hold_progress>0.
		dossier.visible=not feeding and p.held_item.shows("cargo") and (not p.local or p.dev_third_person)
		if not dossier.visible: return
		dossier.global_position=p.avatar.to_global(Vector3(0,.89 if p.crouching else 1.25,.45))
		dossier.rotation=Vector3(-.29,p.rotation.y,0)
		dossier.position.y-=.4*p.held_item.lowered
	elif s.get("case_ground",false):
		dossier.show()
		dossier.position=s.get("case_pos",Vector3.ZERO)+Vector3(0,.036,0)
		dossier.rotation=Vector3(-PI*.5,.18,0)
		# At arm's length the pickup prompt replaces the distant beacon.
		case_label.visible=not is_instance_valid(game.local_player) or game.local_player.global_position.distance_to(dossier.global_position)>2.65
		case_label.position=dossier.position+Vector3(0,.7,0)
	else:
		dossier.hide(); case_label.hide(); return
	dossier.mark(game)
