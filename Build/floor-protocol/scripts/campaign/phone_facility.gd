extends RefCounted
## Adapts the phone to the existing authoritative second-act systems.
var c
const NO_TERMINAL="请捡回随身终端，或去安保室使用固定终端。"
const NO_CHARGE="终端没电了。换电池，或去安保室接入固定终端。"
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
		if c.campaign_inventory.bag_input(event): return true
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
		if key==KEY_ESCAPE and c.modal_key=="handbook" and c.handbook.phone.back_in_page(): return true
		if key==KEY_ESCAPE and c.modal_key in ["handbook","item_intro"]: c.close_panel(); return true
	if c.modal_key in ["handbook","item_intro"]: return false # Let Control receive mouse and scrolling.
	return c.campaign_inventory.input(event)
# The countdown is live on the host, even while a guest is inspecting a
# tape or holding a box lid. Give the camera back before the next pivot.
func break_away():
	var g=c.game
	var viewport=g.get_viewport()
	if viewport.gui_is_dragging(): viewport.gui_cancel_drag()
	if g.hud.recorder.open: g.hud.recorder.close_case(false)
	if g.hud.backpack.visible: g.hud.backpack.close()
	if is_instance_valid(station): leave_station()
	if c.panel.visible and c.modal_key in ["handbook","item_intro"]: c.close_panel()

func tick(_delta: float):
	var p=c.game.local_player
	if is_instance_valid(station) and (not active() or not is_instance_valid(p) or not p.monitor or not p.stationary_monitor or not c.game.monitoring.can_operate(p)): leave_station()
	if not active() or not is_instance_valid(p): return
	# Only retire an actual receiver. The explanation shown when a player
	# first opens the page without a terminal must remain readable.
	if c.modal_key=="handbook" and c.handbook.page=="monitor" and is_instance_valid(receiver):
		if not p.monitor or p.stationary_monitor or not c.game.monitoring.can_operate(p):
			receiver=null
			c.close_panel()
			if not p.inventory.available("terminal",p): c.game.hud.notify(NO_TERMINAL,4)
			elif p.battery<=0: c.game.hud.notify(NO_CHARGE,4)
	if c.game.hud.modal=="settings":
		c.ui.hide()
		return
	if p.captured or p.death_until>c.game.state.get("elapsed",0):
		if c.modal_key in ["handbook","item_intro"]: c.close_panel()
		c.ui.hide(); return
	c.ui.show()
	for n in [c.objective_hud,c.prompt,c.notice,c.crosshair,c.stamina_status]: n.hide()
	c.handbook.phone.tick(); c.campaign_inventory.tick()
	# Pickups, handoffs and stowing share one signed ticket. Diffing the
	# next inventory snapshot would announce the same item a second time.
	c.item_intro.tick()
	c.campaign_inventory.slots.visible=not c.game.ui_block and not p.monitor and not p.hidden and not c.game.field_devices.inspecting() and not c.game.field_devices.pulling()
	c.handbook.quickbar.visible=c.campaign_inventory.slots.visible
	c.handbook.stamina.visible=c.campaign_inventory.slots.visible
	preload("res://scripts/campaign/pixel_status_bar.gd").update_stamina(c.handbook.stamina,p)
func use_item(key: String):
	var g=c.game; var p=g.local_player
	if not p.inventory.available(key,p): return
	if key=="terminal": c.handbook.open("terminal"); return
	if key=="fuse":
		c.campaign_inventory.equip("none" if p.inventory.equipped=="fuse" else "fuse")
		return
	if key=="tapes":
		g.hud.recorder.review()
		return
	if c.panel.visible: c.close_panel()
	if key=="flashlight": g.request_action("inventory_equip","none" if p.inventory.equipped==key else key)
	elif key=="badge": p.badge_until=g.state.elapsed+2.5
	elif p.inventory.USE_ACTIONS.has(key): g.request_action(p.inventory.USE_ACTIONS[key],key if key in ["battery","aid","lure"] else "")
func route_tasks_active() -> bool:
	return active() and c.game.guidance.campaign_facility()

func tasks(phone):
	preload("res://scripts/campaign/evacuation_desk.gd").new().setup(phone)

func enter_station():
	var g=c.game; var p=g.local_player
	if not p.monitor or not p.stationary_monitor or not g.monitoring.can_operate(p):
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
	if not c.panel.visible and g.hud.modal.is_empty() and not g.hud.backpack.visible:
		g.ui_block=g.campaign_loading.busy
		if active(): g.pointer.resume_from_ui()
	g.sound.ui("close")

func terminal(phone):
	var g=c.game; var p=g.local_player
	receiver=null
	p.monitor=false
	if not p.inventory.available("terminal",p): phone.line(NO_TERMINAL); return
	if p.battery<=0: phone.line(NO_CHARGE); return
	p.monitor=true
	receiver=Dispatch.new()
	c.panel_body.add_child(receiver); receiver.setup(g,false)
