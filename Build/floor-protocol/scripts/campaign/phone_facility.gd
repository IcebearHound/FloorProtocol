extends RefCounted
## Adapts the phone to the existing authoritative second-act systems.
var c
var refresh_clock=0.0
var observed_inventory={}
var inventory_initialized=false
var last_record=""
var receiver: Control
var station: Control
const Dispatch=preload("res://scripts/campaign/dispatch_console.gd")
func active() -> bool: return c.enabled and not c.active and c.game.phase=="playing"
func input(event: InputEvent) -> bool:
	if not active() or not c.game.pointer.focused: return false
	var focus=c.game.get_viewport().gui_get_focus_owner()
	if focus is LineEdit and not event.is_action_pressed("pause"): return false
	var p=c.game.local_player
	if not is_instance_valid(p) or p.captured or p.hidden or p.death_until>c.game.state.get("elapsed",0): return false
	if c.game.hud.modal!="" or c.game.hud.backpack.visible: return false
	if is_instance_valid(station): return station.input(event)
	if c.modal_key=="handbook" and c.handbook.page=="monitor" and is_instance_valid(receiver) and receiver.input(event): return true
	if event is InputEventKey and event.pressed and not event.echo:
		var key=event.physical_keycode if event.physical_keycode else event.keycode
		if c.campaign_inventory.drop_selection(event): return true
		if c.campaign_inventory.bind_pocket(event): return true
		if key==KEY_BACKSPACE and not focus is TextEdit and route_tasks_active():
			if not (p.downed or p.monitor or c.paused or c.failure or c.game.ui_block or c.game.hud.rules_visible or c.panel.visible or not c.modal_key.is_empty()):
				if c.services.notifications.skip_preview_input(event): return true
		if key in [KEY_BRACKETLEFT,KEY_BRACKETRIGHT] and c.modal_key=="handbook" and c.handbook.page=="tasks" and route_tasks_active():
			c.game.guidance.cycle(-1 if key==KEY_BRACKETLEFT else 1)
			return true
		if key in [KEY_TAB,KEY_B,KEY_F10,KEY_R]:
			var page="inventory" if key==KEY_B else "debug" if key==KEY_F10 else ("tasks" if route_tasks_active() else "evidence") if key==KEY_R else "home"
			if c.modal_key=="handbook" and (key==KEY_TAB or c.handbook.page==page): c.close_panel()
			else: c.handbook.open(page)
			return true
		if key==KEY_ESCAPE and c.modal_key=="handbook" and c.handbook.page=="inventory" and c.handbook.phone.exit_inspection(): return true
		if key==KEY_ESCAPE and c.modal_key in ["handbook","item_intro"]: c.close_panel(); return true
	if c.modal_key in ["handbook","item_intro"]: return false # Let Control receive mouse and scrolling.
	return c.campaign_inventory.input(event)
func tick(delta: float):
	var p=c.game.local_player
	if is_instance_valid(station) and (not active() or not is_instance_valid(p) or not p.monitor or not c.game.monitoring.fixed(p) or p.captured or p.downed or p.death_until>c.game.state.get("elapsed",0)): leave_station()
	if not active(): inventory_initialized=false; observed_inventory={}; return
	if not is_instance_valid(p): return
	if p.captured or p.death_until>c.game.state.get("elapsed",0):
		if c.modal_key in ["handbook","item_intro"]: c.close_panel()
		c.ui.hide(); return
	c.ui.show()
	for n in [c.objective_hud,c.prompt,c.notice,c.crosshair,c.stamina_status]: n.hide()
	c.handbook.phone.tick(); c.campaign_inventory.tick()
	var held=c.campaign_inventory.contents()
	if inventory_initialized:
		# A handoff or installation retires the old pickup immediately,
		# even when the same item is collected again within one toast.
		var redraw=false
		for key in observed_inventory:
			if int(held.get(key,0))<int(observed_inventory[key]) and c.item_intro.recent.erase(key): redraw=true
		if redraw and not c.item_intro.recent.is_empty():
			c.item_intro.show_passive([],Time.get_ticks_msec())
		for key in held:
			var gained=int(held[key])-int(observed_inventory.get(key,0))
			if gained>0: c.item_intro.pending.append({"key":key,"count":gained,"facility":true})
	observed_inventory=held.duplicate(); inventory_initialized=true
	c.item_intro.tick()
	c.campaign_inventory.slots.visible=not c.game.ui_block and not p.monitor and not p.hidden and not c.game.field_devices.inspecting() and not c.game.field_devices.pulling()
	c.handbook.quickbar.visible=c.campaign_inventory.slots.visible
	c.handbook.stamina.visible=c.campaign_inventory.slots.visible
	preload("res://scripts/campaign/pixel_status_bar.gd").update_stamina(c.handbook.stamina,p)
	refresh_clock+=delta
	if refresh_clock>=1 and c.modal_key=="handbook":
		refresh_clock=0
		if c.handbook.page=="monitor" and is_instance_valid(receiver) and p.battery<=0: c.handbook.open("monitor",false)
func use_item(key: String):
	var g=c.game; var p=g.local_player
	if not p.inventory.available(key,p): return
	if key=="terminal": c.handbook.open("terminal"); return
	if key=="fuse":
		c.campaign_inventory.equip("none" if p.inventory.equipped=="fuse" else "fuse")
		return
	if key=="tapes":
		var tapes=p.inventory.tape_ids
		if not tapes.is_empty():
			last_record=tapes[(tapes.find(last_record)+1)%tapes.size()]
			if c.panel.visible: c.close_panel()
			g.sound.effect("record",-23)
			g.hud.notify(g.expedition.RECORDS[int(last_record.trim_prefix("tape_"))],8)
		return
	if c.panel.visible: c.close_panel()
	if key=="flashlight": g.request_action("inventory_equip","none" if p.inventory.equipped==key else key)
	elif key=="badge": p.badge_until=g.state.elapsed+2.5
	elif p.inventory.USE_ACTIONS.has(key): g.request_action(p.inventory.USE_ACTIONS[key],key if key in ["battery","aid","lure"] else "")
func route_tasks_active() -> bool:
	return active() and c.game.guidance.campaign_facility()

func tasks(phone):
	var guide=c.game.guidance; var apps=phone.apps
	guide.refresh()
	var job=guide.current()
	var row=apps.row(c.panel_body)
	for line in [false,true]:
		var chosen=guide.prefer_maintenance==line
		var tab=apps.action(row,"泵房维护道" if line else "正门电梯",route_change.bind(line))
		preload("res://scripts/campaign/wayfinding.gd").decorate(tab,"water" if line else "lift")
		tab.name="FacilityRouteSwitch" if not chosen else "FacilityCurrentRoute"
		tab.toggle_mode=true; tab.set_pressed_no_signal(chosen)
		if chosen: tab.theme_type_variation="PhonePrimary"
	var plan=preload("res://scripts/campaign/evacuation_plan.gd").new()
	plan.setup(c.game); c.panel_body.add_child(plan)
	if not job.is_empty():
		var cue: Dictionary=job.get("cue",{})
		var step=apps.row(c.panel_body)
		for direction in [-1,1]:
			var change=phone.button("‹" if direction<0 else "›",guide.cycle.bind(direction),46)
			change.icon=null; change.add_theme_font_size_override("font_size",26)
			change.disabled=guide.entries.size()<2 or job.key=="rescue"
			change.accessibility_name="上一个目标" if direction<0 else "下一个目标"
			change.name="PrevTarget" if direction<0 else "NextTarget"
			step.add_child(change)
			if direction==1: break
			var title=str(job.label).trim_suffix(" · 备用路线")
			if not cue.get("progress","").is_empty(): title+="   "+cue.progress
			var caption=apps.text(step,title,18,plan.HONEY)
			caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var footer=apps.row(c.panel_body)
	apps.action(footer,"现场规则",phone.open.bind("evidence"),"records").name="FacilityEvidence"
	phone.task_sheet.action(apps,footer,"继续行动",c.close_panel,"track",true).name="FacilityResumeAction"

func route_change(maintenance: bool):
	c.game.guidance.choose_route(maintenance)
	c.handbook.open("tasks")

func enter_station():
	var g=c.game; var p=g.local_player
	if not g.monitoring.fixed(p) or not p.monitor:
		p.monitor=false; p.stationary_monitor=false
		return
	station=Dispatch.new()
	g.hud.canvas.add_child(station); station.position=Vector2(152,130)
	station.setup(g,true)
	g.ui_block=true; g.pointer.suspend()

func leave_station():
	if not is_instance_valid(station): return
	station.hide(); station.queue_free(); station=null
	var g=c.game; var p=g.local_player
	if is_instance_valid(p):
		p.monitor=false; p.stationary_monitor=false
	if not c.panel.visible and g.hud.modal.is_empty():
		g.ui_block=false
		if active(): g.pointer.resume_from_ui()
	g.sound.ui("close")

func terminal(phone):
	var g=c.game; var p=g.local_player
	receiver=null
	if not p.inventory.available("terminal",p):
		p.monitor=false; phone.line("请捡回随身终端，或去安保室使用固定终端。"); return
	if p.battery<=0:
		p.monitor=false; phone.line("终端没电了。换电池，或去安保室接入固定终端。"); return
	p.monitor=true
	receiver=Dispatch.new()
	c.panel_body.add_child(receiver); receiver.setup(g,false)
