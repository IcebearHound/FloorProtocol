extends RefCounted
## Runtime health belongs to Player. Only the host changes it; identity records
## persist it, while normal player snapshots replicate it to the team.
const REVIVE_TIME=3.0
var c
var attempts={}
var request_clock=0.0
var wipe_clock=0.0
var last_contact=""
var view=preload("res://scripts/campaign/revival_view.gd").new()
func bind(p,token: String):
	var records=c.model.data.get("vitals_profiles",{})
	var row=records.get(token,{"health":clampf(float(c.model.data.get("health",100)),1,p.max_health()),"downed":false})
	p.health=clampf(float(row.health),0,p.max_health()); p.downed=bool(row.downed); p.hurt_until=0
	remember(p)
func remember(p):
	if not c.game.authority or not c.member_tokens.has(p.peer_id): return
	if not c.model.data.has("vitals_profiles"): c.model.data.vitals_profiles={}
	c.model.data.vitals_profiles[c.member_tokens[p.peer_id]]={"health":p.health,"downed":p.downed}
static func valid(data: Dictionary) -> bool:
	if not data.get("vitals_profiles",{}) is Dictionary: return false
	for row in data.get("vitals_profiles",{}).values():
		if not row is Dictionary or not row.get("downed") is bool: return false
		var hp=row.get("health")
		if not (hp is float or hp is int) or not is_finite(float(hp)) or hp<0 or hp>160: return false
		if bool(row.downed)!=(hp==0): return false
	return true
func damage(p,amount: float,visitor: String="") -> bool:
	if not c.game.authority or p.downed or p.captured or c.survival.clock()<p.hurt_until: return false
	if c.five_day.night.protected_scene() or c.five_day.tv.cinematic_viewer(p.peer_id): return false
	if not visitor.is_empty():
		c.five_day.drop_cargo(p.peer_id)
		if visitor=="aunt": c.five_day.community_call.note_attack_hit(p.peer_id)
	p.health=maxf(0,p.health-amount); p.hurt_until=c.survival.clock()+1.5
	c.survival.emit_feedback(p,"hurt")
	if p.health<=0:
		down(p)
		if team_downed(): last_contact=visitor
	remember(p); c.model.save_game(); return true
func deprivation_tick(delta: float):
	if delta<=0 or not c.enabled or not c.active or c.game.phase!="playing" or not c.game.authority or c.paused or c.failure: return
	if c.map_kind=="intake" and c.public.get("stage","") in ["intake","safe_night"]: return
	if c.life_view.sleeping or c.five_day.night.protected_scene(): return
	for p in c.game.players.values():
		if p.downed or p.captured or p.death_until>c.survival.clock(): continue
		if c.five_day.tv.cinematic_viewer(p.peer_id): continue
		var amount=c.Nutrition.depletion_damage(c.model.data,p.peer_id)*delta
		if amount<=0: continue
		# Continuous metabolic loss is independent of contact-hit immunity.
		# Do not spam impact audio, hit stun, or a disk save every physics frame.
		p.health=maxf(0,p.health-amount)
		if p.health<=0: down(p)
		remember(p)
func nutrition_protected_ids() -> Array:
	var ids=[]
	for p in c.game.players.values():
		if c.five_day.tv.cinematic_viewer(p.peer_id): ids.append(p.peer_id)
	return ids
func team_downed() -> bool:
	return not c.game.players.is_empty() and c.game.players.values().all(func(ally): return ally.downed)

func down(p):
	if not c.game.authority or p.downed: return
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
	if c.active or not c.game.guidance.campaign_facility(): c.send_message(p.peer_id,("你倒下了。" if c.game.practice else "全队已倒地。") if team_downed() else "已倒地。留在原地等待队友使用起搏器救援。")
	if c.active: c.sync_state()
func heal(p,item: String) -> String:
	var catalog=c.campaign_inventory.Catalog
	if p.downed: return "倒地后需要队友使用起搏器，无法自行用药。"
	if not catalog.DEFINITIONS.get(item,{}).has("heal"): return "这件物品不能治疗伤口。"
	if p.health>=p.max_health(): return "状态良好，保留这份补给。"
	if not c.model.spend(item): return "背包里没有这份补给。"
	p.health=minf(p.max_health(),p.health+catalog.DEFINITIONS[item].heal); remember(p)
	return "已使用"+catalog.title(item)+"，生命恢复到 %s。"%roundi(p.health)
func can_reach(p,patient) -> bool:
	if not is_instance_valid(patient) or patient==p or not patient.downed or p.downed or p.captured or p.hidden or p.lift_riding: return false
	if c.five_day.enabled() and c.five_day.false_platform.caught(patient.peer_id): return false
	if p.carrying_cargo() or c.nutrition_view.effects.has(p.peer_id) or p.inventory.bag_open: return false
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
func cancel(id: int):
	attempts.erase(id)
	var p=c.game.players.get(id)
	if p: p.revive_target=0; p.revive_progress=0
func request(id: int,patient_id: int):
	var p=c.game.players.get(id); var patient=c.game.players.get(patient_id)
	if not p or c.paused or c.failure: return
	if patient_id==0 or not can_reach(p,patient) or c.model.data.supplies.get("defibrillator",0)<1: cancel(id); return
	var now=c.survival.clock()
	if not attempts.has(id) or attempts[id].target!=patient_id: attempts[id]={"target":patient_id,"progress":0.0,"last":now}
	attempts[id].last=now; p.revive_target=patient_id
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
		request_clock-=delta
		if request_clock<=0:
			request_clock=.1
			var patient=target(p) if c.game.pointer.gameplay() and not c.game.ui_block and Input.is_action_pressed("interact") else null
			if patient: c.request("revive_hold",str(patient.peer_id))
			elif p.revive_target!=0: c.request("revive_hold","0")
	if not c.game.authority or c.paused or c.failure: return
	for id in attempts.keys():
		var attempt=attempts[id]; var rescuer=c.game.players.get(id); var patient=c.game.players.get(int(attempt.target))
		if not rescuer or not can_reach(rescuer,patient) or c.survival.clock()-float(attempt.last)>.35 or c.model.data.supplies.get("defibrillator",0)<1: cancel(id); continue
		if not rescuer.held_item.shows("revival"): continue
		attempt.progress+=delta; rescuer.revive_progress=attempt.progress/REVIVE_TIME
		if attempt.progress>=REVIVE_TIME:
			if c.model.spend("defibrillator"):
				patient.health=ceilf(patient.max_health()*.5); patient.downed=false; patient.hurt_until=c.survival.clock()+3; patient.safe_until=c.game.state.elapsed+3
				remember(patient); c.public=c.model.public_view(); save_completed_revival(); c.send_message(id,"救援完成，消耗一台起搏器。")
				if c.active: c.sync_state()
				elif not c.game.practice: c._progression_view.rpc(c.public)
			cancel(id)
	var all_down=team_downed()
	wipe_clock=wipe_clock+delta if all_down else 0.0
	if not all_down: last_contact=""
	if c.active and wipe_clock>=(1.65 if c.game.practice and not last_contact.is_empty() else 5.0):
		c.model.data.outcome="你倒下了。" if c.game.practice else "全队倒地，无人能再实施救援。"
		c.public=c.model.public_view(); c.failure=true; c.sync_state(); c.open_panel("failure")
	elif wipe_clock>=5 and not c.active: c.game.finish(false,"全队倒地，已无人能够实施救援。")
func hint(p) -> String:
	if p.downed and c.five_day.enabled() and c.five_day.false_platform.caught(p.peer_id): return "假集合区遇难 · 按 J 与队友选择统一重试"
	if p.downed: return ("你倒下了" if c.game.practice else "全队已倒地") if team_downed() else "已倒地 · 等待队友携起搏器救援"
	var patient=target(p)
	if not patient: return ""
	if c.public.get("supplies",{}).get("defibrillator",0)<1: return patient.name_tag+" 已倒地 · 需要起搏器（医院药房 / 医院委托）"
	return "按住 E 救援 "+patient.name_tag+" · 起搏器 ×1　%s%%"%roundi(p.revive_progress*100)
