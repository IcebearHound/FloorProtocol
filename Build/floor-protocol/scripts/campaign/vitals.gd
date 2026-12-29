extends RefCounted
## Runtime health belongs to Player. Only the host changes it; identity records
## persist it, while normal player snapshots replicate it to the team.
const REVIVE_TIME=3.0
const ECHO_TIME=6.0
const LOAN=20.0
const REVIVE_HEALTH=40.0
var held_target=0
var held_source=0
var c
var attempts={}
var request_clock=0.0
var wipe_clock=0.0
var last_contact=""
var view=preload("res://scripts/campaign/revival_view.gd").new()
func bind(p,token: String):
	var records=c.model.data.get("vitals_profiles",{})
	var row=records.get(token,{"health":clampf(float(c.model.data.get("health",100)),1,p.max_health()),"downed":false})
	cancel(p.peer_id)
	p.health=clampf(float(row.health),0,p.max_health()); p.downed=bool(row.downed); p.hurt_until=0
	remember(p)
func remember(p):
	if not c.game.authority or not c.member_tokens.has(p.peer_id): return
	if not c.model.data.has("vitals_profiles"): c.model.data.vitals_profiles={}
	c.model.data.vitals_profiles[c.member_tokens[p.peer_id]]={"health":p.health,"downed":p.downed}

# On an explicit retry the old bodies still identify who went down. Apply
# the floor to the restored identities before boot binds the new peer IDs.
func recover_downed_on_retry():
	if not c.game.authority: return
	var data=c.model.data
	if not data.has("vitals_profiles"): data.vitals_profiles={}
	for id in c.game.players:
		if not c.game.players[id].downed or not c.member_tokens.has(id): continue
		var token=c.member_tokens[id]
		var row=data.vitals_profiles.get(token,{"health":data.get("health",100)})
		# A rolling facility snapshot takes precedence over the last hit.
		if data.stage=="facility": row=data.get("facility_players",{}).get(token,row)
		var hp=maxf(row.health,REVIVE_HEALTH)
		row.health=hp; row.downed=false
		data.vitals_profiles[token]={"health":hp,"downed":false}
		c.Nutrition.revive(data.get("nutrition_profiles",{}).get(token,{}))

static func valid(data: Dictionary) -> bool:
	if not data.get("vitals_profiles",{}) is Dictionary: return false
	for row in data.get("vitals_profiles",{}).values():
		if not row is Dictionary or not row.get("downed") is bool: return false
		var hp=row.get("health")
		if not (hp is float or hp is int) or not is_finite(float(hp)) or hp<0 or hp>160: return false
		if bool(row.downed)!=(hp==0): return false
	return true
func damage(p,amount: float,visitor: String="",hit: Dictionary={}) -> bool:
	var admission=hit.get("admission",false)
	if not c.game.authority or p.downed or p.captured or (not admission and c.survival.clock()<p.hurt_until): return false
	if c.five_day.night.protected_scene() or c.five_day.tv.cinematic_viewer(p.peer_id): return false
	if not visitor.is_empty():
		c.five_day.drop_cargo(p.peer_id)
		if visitor=="aunt": c.five_day.community_call.note_attack_hit(p.peer_id)
		var actor=c.model.data.five_day.world.actors.get(visitor,{})
		var kind="alley" if visitor=="alley_figure" else "visitor"
		if visitor=="fake_courier" and actor.get("printing",false): kind="receipt"
		# Only the admission forces a face into the lens. Subsequent melee
		# attacks retain their ordinary tell, hurt feedback and escape window.
		if actor.has("door_hunt") and not admission:
			hit={}; cancel(p.peer_id); c.five_day.inputs.erase(p.peer_id)
		else: hit={"kind":kind,"skin":actor.get("skin",""),"admission":admission}
	p.health=maxf(0,p.health-amount); p.hurt_until=c.survival.clock()+1.5
	c.survival.emit_feedback(p,"hurt",hit)
	if p.health<=0:
		down(p)
		if team_downed(): last_contact=visitor
	remember(p); c.model.save_game(); return true
func deprivation_tick(delta: float):
	if delta<=0 or not c.enabled or not c.active or c.game.phase!="playing" or not c.game.authority or c.paused or c.failure: return
	if c.map_kind=="intake" and c.public.get("stage","") in ["intake","safe_night"]: return
	if c.life_view.sleeping or c.five_day.night.protected_scene(): return
	var now=c.survival.clock()
	for p in c.game.players.values():
		if p.downed or p.captured or p.death_until>now: continue
		if c.five_day.tv.cinematic_viewer(p.peer_id): continue
		var change=c.Nutrition.health_rate(c.model.data,p.peer_id)*delta
		if change==0.0: continue
		# Hit protection delays recovery, never starvation. The regular
		# snapshot and autosave carry both changes without a save per frame.
		if change>0.0:
			if p.health<=0.0 or p.hurt_until>now: continue
			var limit=p.max_health()
			if p.health>=limit: continue
			p.health=minf(limit,p.health+change)
		else:
			p.health=maxf(0.0,p.health+change)
		if p.health<=0: down(p)
		remember(p)
func nutrition_protected_ids() -> Array:
	var ids=[]
	for p in c.game.players.values():
		if c.five_day.tv.cinematic_viewer(p.peer_id): ids.append(p.peer_id)
	return ids
func team_downed() -> bool:
	return not c.game.players.is_empty() and c.game.players.values().all(func(ally): return ally.downed)

func down(p,hit: Dictionary={}):
	if not c.game.authority or p.downed: return
	if not hit.is_empty(): c.survival.emit_feedback(p,"hurt",hit)
	if c.active: c.furniture.release(p.peer_id)
	if p.hidden:
		if c.active: p.position=p.hide_return
		else: c.game.expedition.exit_hiding(p)
	p.health=0; p.downed=true; p.velocity=Vector3.ZERO; p.target_pos=p.position; p.last_safe=p.position
	p.monitor=false; p.badge=false; p.task_hold=false; p.hold_progress=0; p.inventory.bag_open=false; p.inventory.action_until=0
	p.death_until=0; p.hidden=false; p.hide_key=""; p.collision_mask=9
	if c.active:
		c.wardrobe.occupied_house.erase(p.peer_id)
		if c.Household.carrying(c.model.data,p.peer_id):
			var at=p.position-c.ORIGIN; c.model.act("home_drop","",{"id":p.peer_id,"position":[at.x,at.y,at.z]})
		c.public=c.model.public_view()
	else: c.game.director.drop_case(p)
	cancel(p.peer_id); remember(p); c.remember_member(p.peer_id)
	if c.active: c.sync_state()
func heal(p,item: String) -> String:
	var catalog=c.campaign_inventory.Catalog
	if p.downed: return "倒地后无法用药，等同伴唤回你。"
	if not catalog.DEFINITIONS.get(item,{}).has("heal"): return "这件物品不能治疗伤口。"
	if p.health>=p.max_health(): return "状态良好，保留这份补给。"
	if not c.model.spend(item): return "背包里没有这份补给。"
	p.health=minf(p.max_health(),p.health+catalog.DEFINITIONS[item].heal); remember(p)
	return "已使用"+catalog.title(item)+"，生命恢复到 %s。"%roundi(p.health)
func can_reach(p,patient) -> bool:
	if not is_instance_valid(patient) or patient==p or not patient.downed or p.downed or p.captured or p.hidden or p.lift_riding: return false
	if c.five_day.enabled():
		if c.five_day.false_platform.caught(patient.peer_id): return false
		var f=c.public.five_day
		if f.event=="D5-06" and f.world.get("hatch_struggle",{}).get("grabbed",false) and int(f.injury.get("actor",0))==p.peer_id: return false
	if p.traversing or p.monitor or p.death_until>c.survival.clock() or p.carrying_cargo() or c.nutrition_view.effects.has(p.peer_id) or p.inventory.bag_open: return false
	if p.position.distance_to(patient.position)>2.3: return false
	var direction=patient.position-p.position; direction.y=0
	if direction.length()>.15 and Vector3.FORWARD.rotated(Vector3.UP,p.yaw if p.local else p.target_yaw).dot(direction.normalized())<.6: return false
	return c.game.clear_line(p.position+Vector3.UP*.75,patient.position+Vector3.UP*.35)
func target(p):
	if not is_instance_valid(c) or not is_instance_valid(p): return null
	var nearest=null; var distance=INF
	for ally in c.game.players.values():
		if can_reach(p,ally) and p.position.distance_to(ally.position)<distance: nearest=ally; distance=p.position.distance_to(ally.position)
	return nearest
func reset_actions():
	for id in attempts.keys(): cancel(id)
	attempts.clear()
	held_target=0
	held_source=0
	request_clock=0
	wipe_clock=0
	last_contact=""
	view.reset()

func cancel(id: int):
	attempts.erase(id)
	var p=c.game.players.get(id)
	if p:
		p.revive_target=0; p.revive_progress=0; p.revive_echo=-1

func can_offer(p) -> bool:
	return p.health>LOAN

func caller(patient):
	if not is_instance_valid(patient): return null
	for ally in c.game.players.values():
		if ally.revive_target==patient.peer_id and ally!=patient: return ally
	return null

static func beat(p) -> int:
	return mini(3,1+floori(p.revive_progress*3.))

func input(event: InputEvent) -> bool:
	var p=c.game.local_player
	if not is_instance_valid(p): return false
	if p.downed:
		if not event.is_action("interact"): return false
		var ally=caller(p)
		if event.is_action_pressed("interact") and ally and ally.revive_echo>=0 and ally.revive_echo<beat(ally):
			c.request("answer_echo",str(ally.peer_id),str(beat(ally)))
		return true
	# Start on a fresh press, never an E carried over from another interaction.
	# Keep both the patient and the consenting inventory fixed until release.
	var loan=event.is_action("aid_item")
	if not loan and not event.is_action("interact"): return false
	if held_target:
		if loan==(held_source==0) and not event.is_pressed(): end_hold()
		return true
	if p.revive_target: return true
	var patient=target(p)
	if not patient or (loan and not c.active and not can_offer(p)): return false
	if event.is_action_pressed("aid_item" if loan else "interact") and not caller(patient):
		var source=0 if loan else device_source(c.public,p,patient)
		if (loan and can_offer(p)) or source!=0:
			held_target=patient.peer_id; held_source=source; request_clock=0
	return true

func end_hold():
	held_target=0; held_source=0; request_clock=0
	c.request("revive_hold","0")

# Positive: a physical bag at this contact. -1: legacy / facility stock.
# No device may be borrowed from a third, possibly disconnected resident.
func device_source(data: Dictionary,helper,patient) -> int:
	if int(data.get("supplies",{}).get("defibrillator",0))<1: return 0
	if not c.active or not data.has("physical_items"): return -1
	var ledger=data.physical_items
	for actor in [helper,patient]:
		var token=ledger.members.get(str(actor.peer_id),"")
		if int(ledger.bags.get(token,{}).get("defibrillator",0))>0: return actor.peer_id
	return 0

func request(id: int,patient_id: int,loan: bool=false,expected_source: int=0):
	var p=c.game.players.get(id); var patient=c.game.players.get(patient_id)
	if not p or not c.game.authority or c.game.phase!="playing": return
	if patient_id==0:
		cancel(id); return
	if c.paused or c.failure or not can_reach(p,patient):
		cancel(id); return
	var source=0 if loan else device_source(c.model.data,p,patient)
	if (loan and not can_offer(p)) or (not loan and (source==0 or (expected_source and source!=expected_source))):
		cancel(id); return
	var other=caller(patient)
	if other and other!=p: return
	if not attempts.has(id):
		attempts[id]={"target":patient_id,"progress":0.,"loan":loan,"source":source,"age":0.}
		p.revive_target=patient_id; p.revive_echo=0 if loan else -1
	var attempt=attempts[id]
	if attempt.target!=patient_id or attempt.loan!=loan: return
	attempt.age=0.

# The patient answers only the call currently reaching them. A reply can
# shave at most one second from THIS pulse, never skip the following one.
func answer(id: int,from_peer: int,index: int):
	if not c.game.authority or c.paused or c.failure or not attempts.has(from_peer): return
	var p=c.game.players.get(from_peer)
	var a=attempts[from_peer]
	if not a.loan or a.target!=id or not p or index!=beat(p) or p.revive_echo>=index: return
	if not can_reach(p,c.game.players.get(id)) or not can_offer(p) or not p.held_item.shows("revival"): return
	a.progress=minf(a.progress+1.,index*ECHO_TIME/3.)
	p.revive_echo=index; p.revive_progress=a.progress/ECHO_TIME

func drive_local(p,delta: float):
	if not held_target: return
	var patient=c.game.players.get(held_target)
	var loan=held_source==0
	var live=c.game.pointer.gameplay() and not c.game.ui_block and c.actions.talking.is_empty() and not c.game.speech.is_open()
	if not live or not Input.is_action_pressed("aid_item" if loan else "interact") or not can_reach(p,patient):
		end_hold(); return
	var other=caller(patient)
	if (other and other!=p) or (loan and not can_offer(p)) or (not loan and device_source(c.public,p,patient)!=held_source):
		end_hold(); return
	request_clock-=delta
	if request_clock<=0:
		request_clock=.1
		c.request("offer_echo" if loan else "revive_hold",str(held_target),str(held_source))

func advance(id: int,delta: float):
	var a=attempts[id]; var helper=c.game.players.get(id); var patient=c.game.players.get(int(a.target))
	a.age+=delta
	if not helper or not can_reach(helper,patient) or a.age>.35:
		cancel(id); return
	if (a.loan and not can_offer(helper)) or (not a.loan and device_source(c.model.data,helper,patient)!=a.source):
		cancel(id); return
	if not helper.held_item.shows("revival" if a.loan else "defibrillator"): return
	var duration=ECHO_TIME if a.loan else REVIVE_TIME
	a.progress+=delta
	helper.revive_progress=minf(1.,a.progress/duration)
	if a.progress<duration: return
	if a.loan:
		helper.health-=LOAN; patient.health=REVIVE_HEALTH
		remember(helper)
	else:
		var owner=str(c.member_tokens.get(a.source,""))
		if (a.source>0 and owner.is_empty()) or not c.model.spend_from("defibrillator",1,owner):
			cancel(id); return
		patient.health=ceilf(patient.max_health()*.5)
	c.Nutrition.revive(c.Nutrition.state(c.model.data,patient.peer_id))
	patient.downed=false; patient.hurt_until=c.survival.clock()+3; patient.safe_until=c.game.state.elapsed+3
	cancel(id)
	remember(patient); c.public=c.model.public_view(); save_completed_revival()
	if c.active: c.sync_state()
	else:
		for peer in c.game.room_peers(): c._progression_view.rpc_id(peer,c.public)

func save_completed_revival():
	var facility=c.facility_story
	if not c.active and c.model.data.get("stage","")=="facility" and is_instance_valid(facility) and facility.can_write_rolling_checkpoint():
		# The shared device debit and the newly playable patient belong to
		# the same save. The rolling authority writes them once, together.
		facility.checkpoint()
	else:
		c.model.save_game()

func tick(delta: float):
	if not c.enabled or c.game.phase!="playing": return
	view.tick(c,delta)
	var p=c.game.local_player
	if not c.paused and not c.failure and is_instance_valid(p):
		drive_local(p,delta)
	elif held_target: end_hold()
	if not c.game.authority or c.paused or c.failure: return
	for id in attempts.keys(): advance(id,delta)
	var all_down=team_downed()
	wipe_clock=wipe_clock+delta if all_down else 0.0
	if not all_down: last_contact=""
	if c.active and wipe_clock>=(1.65 if c.game.practice and not last_contact.is_empty() else 5.0):
		c.model.data.outcome="你倒下了。" if c.game.practice else "无人应答"
		c.public=c.model.public_view(); c.failure=true; c.sync_state(); c.open_panel("failure")
	elif wipe_clock>=5 and not c.active: c.game.finish(false,"全队倒地，无人应答。")
func hint(p) -> String:
	if p.downed and c.five_day.enabled() and c.five_day.false_platform.caught(p.peer_id): return "假集合区遇难 · 按 J 与队友选择统一重试"
	return ""
