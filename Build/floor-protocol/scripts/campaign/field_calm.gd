extends RefCounted
## Local presentation clocks, independent of the enquiry and story clocks.
## Only fold the explanation. The action, route, requests for help and
## progress stay in the director's hands, including during an inspection.
const HOLD=5.
const FADE=.52
const Rain=preload("res://scripts/campaign/rain_rules.gd")
const Pad=preload("res://scripts/pad_caps.gd")
var lanes=preload("res://scripts/campaign/field_lanes.gd").new()
var detail: VBoxContainer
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
var best=-1
var stalled=0.
var previous_mode=""
var previous_pad=false
var previous_slots=[]

func install(c):
	lanes.bind(c)
	# Give the reason its own fold. The director can suppress its label
	# for speech without two writers fighting over visibility every frame.
	var parent=c.field_reason.get_parent()
	var index=c.field_reason.get_index()
	detail=VBoxContainer.new()
	detail.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(detail)
	parent.move_child(detail,index)
	c.field_reason.reparent(detail,false)

func explain(c,opacity: float):
	detail.modulate.a=opacity
	detail.visible=c.field_reason.visible and opacity>0.

func glance():
	dial=HOLD+FADE
	route=HOLD+FADE
	hand=HOLD+FADE

func clear(c):
	if not watching: return
	watching=false
	best=-1; stalled=0.
	explain(c,1.)
	set_corners(c,1.,1.)

func set_corners(c,pulse:float,pack:float):
	c.survival.health_bar.modulate.a=pulse
	c.survival.needs_bars.hunger.modulate.a=pulse
	c.survival.needs_bars.hydration.modulate.a=pulse
	c.handbook.stamina.modulate.a=pulse
	c.campaign_inventory.slots.modulate.a=pack
	c.handbook.quickbar.modulate.a=pack

func advance(c,delta:float):
	if not is_instance_valid(detail): install(c)
	var p=c.game.local_player
	if not c.game.auto_watch or not is_instance_valid(p):
		clear(c)
		explain(c,1.)
		return
	# Time spent reading, paused or in the pad's quick selector never
	# consumes the next glance. No per-frame timers or pending fade tweens.
	var pad=c.game.field_pad
	var held=c.game.ui_block or c.paused or c.failure or not c.actions.talking.is_empty()
	if is_instance_valid(pad) and is_instance_valid(pad.receiver) and pad.receiver.opened: held=true
	var dt=minf(delta,.18)
	var changed_device=previous_pad!=Pad.active
	previous_pad=Pad.active
	if not watching or p.get_instance_id()!=body or held:
		watching=true
		body=p.get_instance_id()
		glance()
		best=-1; stalled=0.
	else:
		dial=maxf(0.,dial-dt)
		if c.objective_hud.visible and c.detail_focus<.1 and not c.in_conversation():
			route=maxf(0.,route-dt)
		hand=maxf(0.,hand-dt)
	var bars=c.survival
	var rain=c.public.get("five_day",{}).get("world",{}).get("rain",{})
	var danger=bars.close_call.visible or bars.hunt_warning.visible or c.vitals.view.busy() or Rain.running(rain)
	if not danger: danger=c.Experience.pacing(c.public).get("cue","")=="story_danger"
	# Respond to damage and food immediately. Passive depletion shouldn't
	# pulse every simulation tick; show a reminder at each ten-point step.
	var now=Vector3i(ceili(p.health),ceili(bars.needs_bars.hunger.value*.1),ceili(bars.needs_bars.hydration.value*.1))
	if now!=vital or bars.ration.visible or bars.supply_gain.visible:
		dial=HOLD+FADE
		vital=now
	if p.stamina<c.handbook.stamina.max_value-.5 or c.handbook.stamina.low or c.handbook.stamina.energy>0:
		dial=maxf(dial,1.6+FADE)
	if danger or p.downed or p.health<=.35*bars.health_bar.max_value or mini(now.y,now.z)<=2:
		dial=HOLD+FADE

	var inv=c.campaign_inventory
	var item=p.inventory.equipped
	var amount=int(inv.cached_contents.get(item,0))
	var rail=inv.quiet_hud
	var hint=c.handbook.quickbar.text
	if changed_device or item!=last_item or hint!=previous_hint or count!=amount or previous_slots!=inv.quick:
		previous_slots=inv.quick.duplicate()
		last_item=item
		previous_hint=hint
		count=amount
		hand=HOLD+FADE
	# Never bury the charger search, toasts, food controls or a wheel reveal.
	if rail and (rail.reveal_until>Time.get_ticks_msec() or (is_instance_valid(rail.finder) and rail.finder.visible) or (is_instance_valid(rail.toast_pin) and rail.toast_pin.visible)):
		hand=maxf(hand,2.+FADE)
	if danger or c.phone_power.level()<=20. or c.phone_power.dropped() or c.five_day.pizza.seated(p.peer_id) or bars.ration.visible or bars.supply_gain.visible:
		hand=HOLD+FADE

	var meter=c.instrument
	if stage!=meter.stage or previous_goal!=meter.last_goal or previous_reason!=c.field_reason.text or place!=meter.target or previous_mode!=meter.mode:
		route=8.+FADE
		best=-1; stalled=0.
		previous_goal=meter.last_goal
		previous_reason=c.field_reason.text
		stage=meter.stage
		place=meter.target
		previous_mode=meter.mode
	# Observe the measured path, never a straight line through a wall.
	# Reading a sign while standing still is not getting lost.
	if meter.mode=="walk" and not held and not c.in_conversation() and c.detail_focus<.1:
		if best<0 or meter.meters<=best-2:
			best=meter.meters; stalled=0.
		elif p.velocity.length_squared()>.16:
			stalled+=dt
		if meter.meters>=best+5 or stalled>=10.:
			route=HOLD+FADE
			best=meter.meters; stalled=0.
	if danger or meter.mode=="level" or meter.pin or meter.remaining>=0 or meter.sealed or not meter.service.is_empty() or c.hatch_meter.visible or c.task_progress_bar.visible or c.milestone_receipt.visible:
		route=HOLD+FADE
	# Never dim the current instruction, dial, route metres, findings,
	# compass or the interaction key. Respect the inspection lens opacity.
	var opacity=smoothstep(0.,FADE,route)
	explain(c,opacity)
	if c.aim_key.is_empty() and c.prompt.text.is_empty() and not (is_instance_valid(c.interaction_indicator) and c.interaction_indicator.visible):
		c.crosshair.modulate.a*=opacity
		# The shared cue starts before each resident crosses and outlasts their return.
		if stage=="D2-03" and c.public.five_day.world.get("fuel",{}).has("road") and c.five_day.fuel.passage.inside(p.global_position):
			c.crosshair.hide()
	set_corners(c,smoothstep(0.,FADE,dial),smoothstep(0.,FADE,hand))
