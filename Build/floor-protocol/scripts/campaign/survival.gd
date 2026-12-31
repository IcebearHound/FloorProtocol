extends RefCounted
const Stats=preload("res://scripts/campaign/progression.gd")
var c
var health_bar: TextureProgressBar
var condition
var needs_bars={}
var impact: ColorRect
var deprivation_overlay: ColorRect
var deprivation_strength=0.0
var deprivation_phase=0.0
var impact_time=0.0
var heartbeat=0.0
var close_call
var hunt_warning
var ration
var supply_gain
var cooldowns={}
var sensed=[]
var blood: Control
func setup(chapter,screen: Control):
	c=chapter
	c.vitals.c=c
	hunt_warning=preload("res://scripts/campaign/hunt_warning.gd").new(); hunt_warning.setup(c,screen)
	close_call=preload("res://scripts/campaign/close_call.gd").new(); close_call.setup(c,screen)
	deprivation_overlay=ColorRect.new(); deprivation_overlay.name="DeprivationOverlay"
	deprivation_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	deprivation_overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var deprivation_material=ShaderMaterial.new()
	deprivation_material.shader=preload("res://assets/ui/deprivation.gdshader")
	deprivation_overlay.material=deprivation_material
	screen.add_child(deprivation_overlay); screen.move_child(deprivation_overlay,0)
	deprivation_overlay.hide()
	health_bar=preload("res://scripts/campaign/pixel_status_bar.gd").create("health")
	screen.add_child(health_bar)
	# One gradient under all four dials; draw it before the stamina line.
	screen.move_child(health_bar,c.handbook.stamina.get_index())
	condition=preload("res://scripts/field_condition.gd").new()
	condition.attach(c.game,health_bar)
	for kind in ["hunger","hydration"]:
		var bar=preload("res://scripts/campaign/pixel_status_bar.gd").create(kind)
		screen.add_child(bar); needs_bars[kind]=bar
	ration=preload("res://scripts/campaign/field_ration.gd").new(); screen.add_child(ration)
	supply_gain=preload("res://scripts/campaign/supply_gain.gd").new(); screen.add_child(supply_gain)
	impact=ColorRect.new(); impact.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); impact.mouse_filter=Control.MOUSE_FILTER_IGNORE; impact.color=Color(0,0,0,0); screen.add_child(impact)
	blood=preload("res://scripts/blood_overlay.gd").new(); screen.add_child(blood)
func input(event: InputEvent) -> bool:
	if not c.enabled or not c.game.pointer.gameplay() or c.game.ui_block or c.failure or c.paused: return false
	if not c.actions.talking.is_empty() or c.game.speech.is_open(): return false
	if c.vitals.input(event): return true
	if c.active and is_instance_valid(ration) and ration.input(c,event): return true
	if not c.active and event.is_action_pressed("aid_item") and c.game.guidance.first_aid(): return true
	# R3 retains the dedicated counter. Physical right clicks belong to
	# the held item or the current panel, never a second attack.
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT and event.has_meta(&"field_pad"):
		c.request("melee"); return true
	return false

func wants_attack(p) -> bool:
	if c.active or c.paused or c.failure or p.hidden or p.downed or p.revive_target or c.vitals.target(p)!=null: return false
	if not c.game.monsters.on_patrol_floor(p): return false
	# A close threat can mask a lever or a door. The host still checks
	# range, sight line, cooldown and damage on receipt of the request.
	for m in c.game.state.get("monsters",[]):
		if m.mode!="kill" and reachable(p,m.pos): return true
	if not p.aim_target().is_empty() or not c.game.ground.target(p).is_empty(): return false
	return preload("res://scripts/campaign/physical_items.gd").facility_give_target(p,p.inventory.equipped)==0

func clock() -> float: return float(c.model.data.get("total_time",0)) if c.active and c.game.authority else float(c.public.get("total_time",0)) if c.active else float(c.game.state.get("elapsed",0))
func usable(p) -> bool:
	return not p.restrained() and not p.downed and p.revive_target==0 and not p.captured and not p.hidden and not p.lift_riding and p.death_until<=clock() and not p.monitor and not p.inventory.bag_open and not p.inventory.busy(p)
func reachable(p,at: Vector3,reach: float=2.1) -> bool:
	if not c.active and not c.game.monsters.on_patrol_floor(p): return false
	var delta=at-p.position
	if delta.length()>reach: return false
	var forward=Vector3.FORWARD.rotated(Vector3.UP,p.yaw if p.local else p.target_yaw)
	if delta.length()>.1 and forward.dot(delta.normalized())<.5: return false
	return c.game.clear_line(p.position+Vector3.UP*1.3,at+Vector3.UP*1.3)
func clear_impact():
	if is_instance_valid(c):
		for member in c.game.players.values(): member.impact.release()
	impact_time=0.
	if is_instance_valid(impact): impact.hide()
	if is_instance_valid(blood): blood.clear()
	if is_instance_valid(c) and is_instance_valid(c.game.local_player):
		var actor=c.game.local_player
		if actor.has_meta("community_impact"): actor.remove_meta("community_impact")

func feedback(id: int,kind: String,hit: Dictionary={}):
	var p=c.game.players.get(id)
	if not is_instance_valid(p): return
	# A bump must not trigger a monster close-up or lock the controls.
	if hit.get("kind","")=="ride":
		if p.local:
			c.game.sound.effect("step_metal",-10.,.68)
			impact_time=.12
			impact.color=Color(.62,.12,.05,.10)
		return
	var windfall=hit.get("kind","")=="windfall"
	if windfall:
		# Let the actual pavement stay visible instead of cutting to a
		# grab portrait. Distant teammates hear a spatial thump, not our hit.
		if p.local:
			if not hit.step.is_empty(): c.game.sound.effect(hit.step,-13.,.78)
			c.game.sound.effect("step_heavy",-10.,.72)
		else: c.game.sound.spatial("step_heavy",hit.at,-17.)
	elif not hit.is_empty() and (p.local or c.game.authority):
		if p.local and hit.get("admission",false):
			if c.actions.talking!="": c.actions.finish(true)
			if c.panel.visible: c.close_panel()
		p.impact.begin(p,hit)
	# At the hatch, the mark appears on the actual arm as the fingers
	# close. A centre-screen hit decal would cover the opening instead.
	if hit.get("kind","")=="hatch": return
	# The Unit 101 forearm solver still owns the two actors' real wrists.
	# Do not replace their pose, report a counterstrike or draw blood.
	if kind=="grip": return
	if is_instance_valid(p.avatar): p.avatar.play_action("hurt" if kind=="hurt" else "attack",.38)
	if p.local:
		if kind=="hurt":
			blood.impact(blood.get_viewport_rect().size*Vector2(.54,.46),randi()%3)
			p.set_meta("community_impact",Time.get_ticks_msec())
			if not windfall: c.game.sound.effect("attack_hit",-16)
		if kind!="hurt":
			p.set_meta("counterstrike_until",Time.get_ticks_msec()+380)
			if not c.game.authority: cooldowns[id]=clock()+.85
			if kind=="deflect":
				p.set_meta("deflected_until",clock()+1.)
				c.game.sound.effect("attack_hit",-20)
		impact_time=.20 if kind=="hurt" else .10
		impact.color=Color(.55,.03,.02,.16) if kind=="hurt" else Color(.65,.56,.40,.045)
		if hit.is_empty(): c.game.sound.effect("threat" if kind=="hurt" else "cloth",-22 if kind=="hurt" else -26)
func emit_feedback(p,kind: String,hit: Dictionary={}):
	if not hit.is_empty():
		hit.epoch=c.session_clock_epoch
		hit.residential=c.active
		c.vitals.cancel(p.peer_id)
		if c.active and c._five_day!=null: c.five_day.inputs.erase(p.peer_id)
	feedback(p.peer_id,kind,hit)
	for peer in c.game.room_peers(): c._survival_feedback.rpc_id(peer,p.peer_id,kind,hit)
func counter_target(p,m: Dictionary) -> bool:
	return m.kind!="brute" and m.mode in ["windup","attack"] and m.target==p.peer_id and not c.game.director.second_bell_active(c.game.state) and reachable(p,m.pos)

func can_counter(p,m: Dictionary) -> bool:
	return usable(p) and clock()>=float(cooldowns.get(p.peer_id,-1)) and counter_target(p,m)

func melee(p) -> bool:
	if not c.game.authority or c.active or not usable(p) or c.failure or c.paused or c.game.subway.frozen(): return false
	if not c.game.monsters.on_patrol_floor(p): return false
	var now=clock()
	if now<float(cooldowns.get(p.peer_id,-1)): return false
	cooldowns[p.peer_id]=now+.85
	var best=null; var distance=INF
	# A close, committed attacker takes precedence over a passing bystander.
	for m in c.game.state.get("monsters",[]):
		if m.mode=="kill" or not reachable(p,m.pos): continue
		var score=p.position.distance_to(m.pos)-(3. if counter_target(p,m) else 0.)
		if score<distance: distance=score; best=m
	if best==null:
		emit_feedback(p,"attack")
		return false
	var timed=counter_target(p,best)
	var poise=int(best.get("poise",60))-Stats.damage(c.model.data)
	best.poise=60 if poise<=0 else poise
	var recovery=4. if poise<=0 else 2.65 if timed else .35
	# Mashing again must not cut a successful stagger short.
	best.until=maxf(best.until if best.mode=="stun" else now,now+recovery)
	best.mode="stun"; best.target=0
	if timed: c.game.monsters.stagger(best,p)
	emit_feedback(p,"deflect" if timed or poise<=0 else "attack")
	return true

func contact(p,attacker: Dictionary) -> bool:
	if not c.game.authority or not c.enabled or c.active: return false
	if clock()<p.hurt_until or not c.game.monsters.eligible(p): return false
	if not c.vitals.damage(p,45 if attacker.get("kind","")=="brute" else 30,"",{"kind":attacker.get("kind","borrower"),"skin":attacker.get("key","")}): return false
	attacker.hit=true
	# Leave a real gap to clear the low gate before a second rush.
	attacker.mode="recover"
	attacker.until=clock()+(2.85 if attacker.get("kind","")=="brute" else 1.5)
	return true
func dangers(p) -> Array:
	var result=[]; var reach=Stats.sense(c.public)
	if reach<=0: return result
	var candidates=[]
	if not c.active and c.game.monsters.on_patrol_floor(p):
		for m in c.game.state.get("monsters",[]):
			# A borrowed face remains unclassified until it actually attacks.
			if m.kind=="borrower" and m.mode not in ["windup","attack","kill","stun"]: continue
			candidates.append(m.pos)
	for at in candidates:
		if p.position.distance_to(at)<=reach and c.game.clear_line(p.position+Vector3.UP*1.4,at+Vector3.UP*1.4): result.append(at)
	result.sort_custom(func(a,b): return p.position.distance_squared_to(a)<p.position.distance_squared_to(b))
	return result
func tick(delta: float):
	for p in c.game.players.values(): p.impact.tick(p,delta)
	c.vitals.tick(delta)

func refresh_hud(delta: float=0.0):
	# Loading can populate the read-only bars without advancing survival logic.
	if not is_instance_valid(health_bar): return
	var p=c.game.local_player
	var shown=c.enabled and c.game.phase=="playing" and is_instance_valid(p) and not c.game.ui_block and c.actions.talking.is_empty()
	if shown: shown=not p.captured and not p.fully_dead() and p.death_until<=clock() and not p.monitor
	if shown and is_instance_valid(c.handbook.phone.camera_app): shown=not c.handbook.phone.camera_app.live
	c.vitals.view.present(c,p,shown and not c.paused and not c.failure)
	close_call.present(c,p,shown and c.active and not c.paused and not c.failure and not p.downed)
	hunt_warning.present(c,p,shown and c.active and not c.paused and not c.failure and not p.downed)
	ration.present(c,p,shown and c.active and not c.paused and not c.failure and not p.downed)
	supply_gain.present(delta,shown and c.active and not c.paused and not c.failure and not p.downed and not ration.visible and not close_call.visible)
	update_deprivation(delta,shown and c.active and not c.paused and not c.failure and not p.downed)
	health_bar.visible=shown
	condition.update(p,shown and not c.active,delta)
	for key in needs_bars:
		needs_bars[key].visible=shown and c.active
		if shown and c.active:
			var value=c.Nutrition.state(c.public,p.peer_id)[key]; needs_bars[key].value=value
	blood.visible=not c.failure and not (is_instance_valid(p) and p.fully_dead()) and not (c.modal_key=="handbook" and c.handbook.page=="inventory")
	impact_time=maxf(0,impact_time-delta); impact.visible=shown and impact_time>0
	if not shown: return
	health_bar.max_value=Stats.health(c.public); health_bar.value=p.health
	c.handbook.stamina.max_value=p.max_stamina()
	var nearby=dangers(p)
	sensed=nearby
	if nearby.is_empty(): heartbeat=0; return
	heartbeat-=delta
	if heartbeat<=0:
		heartbeat=clampf(p.position.distance_to(nearby[0])*.15,.45,1.8); c.game.sound.effect("threat",-34)

func update_deprivation(delta: float,shown: bool):
	if not shown:
		deprivation_strength=0.0; deprivation_phase=0.0
		deprivation_overlay.hide(); return
	var target=c.Nutrition.deprivation(c.public,c.game.local_player.peer_id)
	deprivation_strength=lerpf(deprivation_strength,target,1.0-exp(-maxf(delta,0.0)*3.0)) if delta>0 else target
	deprivation_phase=fmod(deprivation_phase+maxf(delta,0.0)*1.6,TAU)
	deprivation_overlay.visible=deprivation_strength>0.001
	deprivation_overlay.material.set_shader_parameter("severity",deprivation_strength)
	deprivation_overlay.material.set_shader_parameter("breath",deprivation_phase)
