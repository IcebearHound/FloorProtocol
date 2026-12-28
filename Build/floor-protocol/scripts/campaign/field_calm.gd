extends RefCounted
## Local, opt-in presentation only. Let unrelated corners go quiet separately;
## never toggle visibility or take control away from a scripted sequence.
const HOLD=5.
const FADE=.52
var watching=false
var dial=0.
var route=0.
var hand=0.
var vital=Vector3i.ZERO
var previous_goal=""
var previous_reason=""
var stage=""
var place=""
var last_item=""
var count=0
var previous_hint=""
var body=0

func glance():
	dial=HOLD+FADE
	route=HOLD+FADE
	hand=HOLD+FADE

func clear(c):
	if not watching: return
	watching=false
	set_corners(c,1.,1.)

func set_corners(c,pulse:float,pack:float):
	c.survival.health_bar.modulate.a=pulse
	c.survival.needs_bars.hunger.modulate.a=pulse
	c.survival.needs_bars.hydration.modulate.a=pulse
	c.handbook.stamina.modulate.a=pulse
	c.campaign_inventory.slots.modulate.a=pack
	c.handbook.quickbar.modulate.a=pack

func advance(c,delta:float):
	var p=c.game.local_player
	if not c.game.auto_watch or not is_instance_valid(p):
		clear(c)
		return
	# Time spent reading, paused or in the pad's quick selector never
	# consumes the next glance. No per-frame timers or pending fade tweens.
	var pad=c.game.field_pad
	var held=c.game.ui_block or c.paused or c.failure or not c.actions.talking.is_empty()
	if is_instance_valid(pad) and is_instance_valid(pad.receiver) and pad.receiver.opened: held=true
	if not watching or p.get_instance_id()!=body or held:
		watching=true
		body=p.get_instance_id()
		glance()
	else:
		var dt=minf(delta,.18)
		dial=maxf(0.,dial-dt)
		route=maxf(0.,route-dt)
		hand=maxf(0.,hand-dt)
	var bars=c.survival
	# Respond to damage and food immediately. Passive depletion shouldn't
	# pulse every simulation tick; show a reminder at each ten-point step.
	var now=Vector3i(ceili(p.health),ceili(bars.needs_bars.hunger.value*.1),ceili(bars.needs_bars.hydration.value*.1))
	if now!=vital or bars.ration.visible or bars.supply_gain.visible:
		dial=HOLD+FADE
		vital=now
	if p.stamina<c.handbook.stamina.max_value-.5 or bars.close_call.visible:
		dial=maxf(dial,1.6+FADE)
	if p.downed or p.health<=.35*bars.health_bar.max_value or mini(now.y,now.z)<=2:
		dial=HOLD+FADE

	var inv=c.campaign_inventory
	var item=p.inventory.equipped
	var amount=int(inv.cached_contents.get(item,0))
	var rail=inv.quiet_hud
	var hint=c.handbook.quickbar.text
	if item!=last_item or hint!=previous_hint or count!=amount:
		last_item=item
		previous_hint=hint
		count=amount
		hand=HOLD+FADE
	# Never bury the charger search, toasts, food controls or a wheel reveal.
	if rail and (rail.reveal_until>Time.get_ticks_msec() or (is_instance_valid(rail.finder) and rail.finder.visible) or (is_instance_valid(rail.toast_pin) and rail.toast_pin.visible)):
		hand=maxf(hand,2.+FADE)
	if c.phone_power.level()<=20. or c.phone_power.dropped() or c.five_day.pizza.seated(p.peer_id) or bars.ration.visible or bars.supply_gain.visible:
		hand=HOLD+FADE

	var meter=c.instrument
	if stage!=meter.stage or previous_goal!=meter.last_goal or previous_reason!=c.field_reason.text or place!=meter.target:
		route=HOLD+FADE
		previous_goal=meter.last_goal
		previous_reason=c.field_reason.text
		stage=meter.stage
		place=meter.target
	if meter.pin or meter.remaining>=0 or meter.sealed or not meter.service.is_empty() or c.hatch_meter.visible or c.task_progress_bar.visible or c.milestone_receipt.visible:
		route=HOLD+FADE
	# A lens may already have attenuated these two controls this frame.
	var opacity=smoothstep(0.,FADE,route)
	c.instrument.modulate.a*=opacity
	if c.aim_key.is_empty() and c.prompt.text.is_empty() and not (is_instance_valid(c.interaction_indicator) and c.interaction_indicator.visible):
		c.crosshair.modulate.a*=opacity
	set_corners(c,smoothstep(0.,FADE,dial),smoothstep(0.,FADE,hand))
