extends RefCounted
const Stats=preload("res://scripts/campaign/progression.gd")
var c
var health_bar: TextureProgressBar
var needs_bars={}
var warning: Label
var impact: ColorRect
var deprivation_overlay: ColorRect
var deprivation_strength=0.0
var deprivation_phase=0.0
var impact_time=0.0
var heartbeat=0.0
var close_call
var ration
var cooldowns={}
var blood: Control
func setup(chapter,screen: Control):
	c=chapter
	c.vitals.c=c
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
	health_bar.position=Vector2(52,744); screen.add_child(health_bar)
	for spec in [["hunger",52],["hydration",175]]:
		var bar=preload("res://scripts/campaign/pixel_status_bar.gd").create(spec[0])
		bar.position=Vector2(spec[1],808); bar.size.x=119
		screen.add_child(bar); needs_bars[spec[0]]=bar
	ration=preload("res://scripts/campaign/field_ration.gd").new(); screen.add_child(ration)
	warning=c.label("",19); warning.position=Vector2(490,620); warning.size=Vector2(460,45); warning.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; warning.add_theme_color_override("font_color",Color("d9a98f")); preload("res://scripts/horror_typography.gd").apply(warning); screen.add_child(warning)
	impact=ColorRect.new(); impact.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); impact.mouse_filter=Control.MOUSE_FILTER_IGNORE; impact.color=Color(0,0,0,0); screen.add_child(impact)
	blood=preload("res://scripts/blood_overlay.gd").new(); screen.add_child(blood)
func input(event: InputEvent) -> bool:
	if not c.enabled or not c.game.pointer.gameplay() or c.game.ui_block or c.failure or c.paused: return false
	if not c.actions.talking.is_empty() or c.game.speech.is_open(): return false
	if c.active and is_instance_valid(ration) and ration.input(c,event): return true
	if is_instance_valid(c.game.local_player) and event.is_action("interact") and (c.game.local_player.downed or c.vitals.target(c.game.local_player)!=null): return true
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
		var p=c.game.local_player
		# Use a held document or food in the residential campaign; other
		# equipment and facility melee keep their original route.
		if is_instance_valid(p):
			var item=p.inventory.equipped
			if ((item=="blueprint" and c.active) or c.campaign_inventory.allows_food_right_click(item)) and c.campaign_inventory.input(event): return true
		c.request("melee"); return true
	return false
func clock() -> float: return float(c.model.data.get("total_time",0)) if c.active and c.game.authority else float(c.public.get("total_time",0)) if c.active else float(c.game.state.get("elapsed",0))
func usable(p) -> bool:
	return not p.downed and p.revive_target==0 and not p.captured and not p.hidden and not p.lift_riding and p.death_until<=clock() and not p.monitor and not p.inventory.bag_open and not p.inventory.busy(p)
func reachable(p,at: Vector3,reach: float=2.1) -> bool:
	var delta=at-p.position
	if delta.length()>reach: return false
	var forward=Vector3.FORWARD.rotated(Vector3.UP,p.yaw if p.local else p.target_yaw)
	if delta.length()>.1 and forward.dot(delta.normalized())<.5: return false
	return c.game.clear_line(p.position+Vector3.UP*1.3,at+Vector3.UP*1.3)
func feedback(id: int,kind: String):
	var p=c.game.players.get(id)
	if not is_instance_valid(p): return
	if is_instance_valid(p.avatar): p.avatar.play_action("hurt" if kind=="hurt" else "attack",.38)
	if p.local:
		if kind=="hurt":
			blood.impact(blood.get_viewport_rect().size*Vector2(.54,.46),randi()%3)
			p.set_meta("community_impact",Time.get_ticks_msec())
			c.game.sound.effect("attack_hit",-16)
		if kind!="hurt": p.set_meta("counterstrike_until",Time.get_ticks_msec()+380)
		impact_time=.20 if kind=="hurt" else .10
		impact.color=Color(.55,.03,.02,.16) if kind=="hurt" else Color(.65,.56,.40,.045)
		c.game.sound.effect("threat" if kind=="hurt" else "cloth",-22 if kind=="hurt" else -26)
func emit_feedback(p,kind: String):
	feedback(p.peer_id,kind)
	if not c.game.practice: c._survival_feedback.rpc(p.peer_id,kind)
func melee(p) -> bool:
	if not c.game.authority or not usable(p) or c.failure or c.paused or c.game.subway.frozen(): return false
	if c.active: return false
	var now=clock()
	if now<float(cooldowns.get(p.peer_id,-1)): return false
	cooldowns[p.peer_id]=now+.85
	emit_feedback(p,"attack")
	var hit=false; var damage=Stats.damage(c.model.data)
	if not c.active:
		var best=null; var distance=INF
		for m in c.game.state.get("monsters",[]):
			if m.mode=="kill" or not reachable(p,m.pos): continue
			var d=p.position.distance_to(m.pos)
			if d<distance: distance=d; best=m
		if best!=null:
			var poise=int(best.get("poise",60))-damage
			best.poise=60 if poise<=0 else poise
			best.mode="stun"; best.until=now+(4.0 if poise<=0 else .35); best.target=0; hit=true
	if hit: c.send_message(p.peer_id,"反击命中 · 冲击 %s，趁空隙拉开距离。"%damage)
	return hit
func contact(p,attacker: Dictionary) -> bool:
	if not c.game.authority or not c.enabled or c.active: return false
	if clock()<p.hurt_until or not c.game.monsters.eligible(p): return false
	c.vitals.damage(p,45 if attacker.get("kind","")=="brute" else 30)
	attacker.hit=true
	if p.downed: attacker.mode="recover"; attacker.until=clock()+1.5; return true
	attacker.mode="recover"; attacker.until=clock()+1.5
	return true
func dangers(p) -> Array:
	var result=[]; var reach=Stats.sense(c.public)
	if reach<=0: return result
	var candidates=[]
	if not c.active:
		for m in c.game.state.get("monsters",[]):
			# A borrowed face remains unclassified until it actually attacks.
			if m.kind=="borrower" and m.mode not in ["windup","attack","kill","stun"]: continue
			candidates.append(m.pos)
	for at in candidates:
		if p.position.distance_to(at)<=reach and c.game.clear_line(p.position+Vector3.UP*1.4,at+Vector3.UP*1.4): result.append(at)
	result.sort_custom(func(a,b): return p.position.distance_squared_to(a)<p.position.distance_squared_to(b))
	return result
func tick(delta: float):
	c.vitals.tick(delta)

func refresh_hud(delta: float=0.0):
	# Loading can populate the read-only bars without advancing survival logic.
	if not is_instance_valid(health_bar): return
	var p=c.game.local_player
	var shown=c.enabled and c.game.phase=="playing" and is_instance_valid(p) and not c.game.ui_block and c.actions.talking.is_empty()
	if shown: shown=not p.captured and p.death_until<=clock() and not p.monitor
	close_call.present(c,p,shown and c.active and not c.paused and not c.failure)
	ration.present(c,p,shown and c.active and not c.paused and not c.failure and not p.downed)
	update_deprivation(delta,shown and c.active and not c.paused and not c.failure and not p.downed)
	health_bar.position.y=776 if c.active else 744
	health_bar.visible=shown; warning.visible=shown
	for key in needs_bars:
		needs_bars[key].visible=shown and c.active
		if shown and c.active:
			var value=c.Nutrition.state(c.public,p.peer_id)[key]; needs_bars[key].value=value
	blood.visible=not c.failure
	impact_time=maxf(0,impact_time-delta); impact.visible=shown and impact_time>0
	if not shown: return
	health_bar.max_value=Stats.health(c.public); health_bar.value=p.health
	c.handbook.stamina.max_value=p.max_stamina()
	var nearby=dangers(p); warning.text=c.vitals.hint(p)
	if not warning.text.is_empty(): return
	if nearby.is_empty(): heartbeat=0; return
	var direction=nearby[0]-p.position; direction.y=0
	var angle=Vector3.FORWARD.rotated(Vector3.UP,p.yaw).signed_angle_to(direction.normalized(),Vector3.UP)
	var arrow="↑" if absf(angle)<.65 else "↓" if absf(angle)>2.5 else "←" if angle>0 else "→"
	warning.text=arrow+"  察觉异动 · %s m"%roundi(p.position.distance_to(nearby[0]))+"   右键反击"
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
