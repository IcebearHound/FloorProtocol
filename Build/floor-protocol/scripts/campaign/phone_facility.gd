extends RefCounted
## Adapts the phone to the existing authoritative second-act systems.
var c
var refresh_clock=0.0
var observed_inventory={}
var inventory_initialized=false
var monitor_status: Label
func active() -> bool: return c.enabled and not c.active and c.game.phase=="playing"
func input(event: InputEvent) -> bool:
	if not active() or not c.game.pointer.focused: return false
	var focus=c.game.get_viewport().gui_get_focus_owner()
	if focus is LineEdit and not event.is_action_pressed("pause"): return false
	var p=c.game.local_player
	if not is_instance_valid(p) or p.captured or p.hidden or p.death_until>c.game.state.get("elapsed",0): return false
	if c.game.hud.modal!="" or c.game.hud.backpack.visible: return false
	if c.modal_key=="handbook" and c.handbook.page=="messages" and is_instance_valid(c.game.speech.entry) and c.game.speech.entry.has_focus(): return false
	if event is InputEventKey and event.pressed and not event.echo:
		var key=event.physical_keycode if event.physical_keycode else event.keycode
		if key==KEY_BACKSPACE and not focus is TextEdit and route_tasks_active():
			if not (p.downed or p.monitor or c.paused or c.failure or c.game.ui_block or c.game.hud.rules_visible or c.panel.visible or not c.modal_key.is_empty()):
				if c.services.notifications.skip_preview_input(event): return true
		if key in [KEY_TAB,KEY_B,KEY_I,KEY_F10,KEY_R]:
			var page="inventory" if key in [KEY_B,KEY_I] else "debug" if key==KEY_F10 else ("tasks" if route_tasks_active() else "evidence") if key==KEY_R else "home"
			if c.modal_key=="handbook" and (key==KEY_TAB or c.handbook.page==page): c.close_panel()
			else: c.handbook.open(page)
			return true
		if key==KEY_ESCAPE and c.modal_key in ["handbook","item_intro"]: c.close_panel(); return true
	if c.modal_key in ["handbook","item_intro"]: return false # Let Control receive mouse and scrolling.
	return c.campaign_inventory.input(event)
func tick(delta: float):
	if not active(): inventory_initialized=false; observed_inventory={}; return
	var p=c.game.local_player
	if not is_instance_valid(p): return
	if p.captured or p.death_until>c.game.state.get("elapsed",0):
		if c.modal_key in ["handbook","item_intro"]: c.close_panel()
		c.ui.hide(); return
	c.ui.show()
	for n in [c.objective_hud,c.prompt,c.notice,c.crosshair,c.stamina_status,c.handbook.nav]: n.hide()
	c.handbook.phone.tick(); c.campaign_inventory.tick()
	var held=c.campaign_inventory.contents()
	if inventory_initialized:
		for key in held:
			var gained=int(held[key])-int(observed_inventory.get(key,0))
			if gained>0: c.item_intro.pending.append({"key":key,"count":gained,"facility":true})
	observed_inventory=held.duplicate(); inventory_initialized=true
	c.item_intro.tick()
	if c.modal_key=="handbook" and c.handbook.page=="monitor" and is_instance_valid(monitor_status): monitor_status.text="SAFE–07 · %s%% · %s"%[roundi(p.battery),c.game.monitoring.probe_status(p.channel)]
	c.campaign_inventory.slots.visible=not c.game.ui_block and not p.monitor
	c.handbook.quickbar.visible=c.campaign_inventory.slots.visible
	c.handbook.stamina.visible=c.campaign_inventory.slots.visible
	preload("res://scripts/campaign/pixel_status_bar.gd").update_stamina(c.handbook.stamina,p)
	refresh_clock+=delta
	if refresh_clock>=1 and c.modal_key=="handbook":
		refresh_clock=0
		if c.handbook.page=="monitor" and not c.game.monitoring.fixed(p) and p.battery<=0: c.handbook.open("monitor",false)
func use_item(key: String):
	var g=c.game; var p=g.local_player
	if not p.inventory.available(key,p): return
	if key=="terminal": c.handbook.open("terminal"); return
	if key=="fuse": g.hud.notify("到配电面板使用已收集的保险丝。",3); return
	if key=="tapes":
		var tapes=p.inventory.tape_ids
		if not tapes.is_empty(): g.hud.notify(g.expedition.RECORDS[int(str(tapes[-1]).trim_prefix("tape_"))],8)
		return
	if c.panel.visible: c.close_panel()
	if key=="flashlight": g.request_action("inventory_equip","none" if p.inventory.equipped==key else key)
	elif key=="badge": p.badge_until=g.state.elapsed+2.5
	elif p.inventory.USE_ACTIONS.has(key): g.request_action(p.inventory.USE_ACTIONS[key],key if key in ["battery","aid","lure"] else "")
func route_tasks_active() -> bool:
	return active() and c.game.guidance.campaign_facility()

func tasks(phone):
	var g=c.game; var apps=phone.apps; var sheet=phone.task_sheet
	g.guidance.refresh()
	var job=g.guidance.current()
	if not job.is_empty():
		var cue: Dictionary=job.get("cue",{})
		var body=apps.card(c.panel_body,str(cue.get("title",job.label)))
		var hint=str(cue.get("detail",job.get("hint","")))
		var place=str(cue.get("area",""))
		var progress=str(cue.get("progress",""))
		if not place.is_empty(): apps.text(body,place+((" · "+progress) if not progress.is_empty() else ""),17,apps.INK)
		if not hint.is_empty(): apps.text(body,hint,16,apps.MUTED)
		if job.key=="rescue": apps.text(body,"解救同伴后恢复选中的行动。",16,apps.MUTED)
		sheet.action(apps,body,"沿路前进",c.close_panel,"track",true).name="FacilityResumeAction"
	else:
		apps.card(c.panel_body,"暂无线下行动","留意现场通知。")
	var pump=g.guidance.prefer_maintenance
	var routes=apps.card(c.panel_body,"导航  /  "+("泵房维护道" if pump else "正门电梯"))
	apps.text(routes,"主配电 → 转运名单 → 泵房旁路 → 全员集合" if pump else "恢复供电，完成值班任务，护送档案到电梯",17,apps.MUTED)
	var switcher=apps.action(routes,"切回正门电梯" if pump else "改走泵房维护道",route_change.bind(not pump),"track")
	switcher.name="FacilityRouteSwitch"
	var details: VBoxContainer=sheet.details(apps,"facility",g.guidance.entries.size()>1)
	apps.action(details,"现场规则与核验记录",phone.open.bind("evidence"),"records").name="FacilityEvidence"
	for other in g.guidance.entries:
		if other.key==job.get("key",""): continue
		var button=apps.action(details,("可选 · " if other.optional else "")+other.label,track_task.bind(str(other.key)),"track")
		button.name="FacilityTrack_"+str(other.key)
		button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART

func route_change(maintenance: bool):
	c.game.guidance.choose_route(maintenance)
	c.handbook.open("tasks")

func track_task(key: String):
	c.game.guidance.track(key)
	c.close_panel()


func terminal(phone):
	var g=c.game; var p=g.local_player
	if not g.monitoring.fixed(p) and p.battery<=0:
		p.monitor=false; phone.line("终端电量耗尽。使用背包电池，或到安保室充电。"); return
	p.monitor=true
	monitor_status=phone.line("SAFE–07  /  "+("外接电源" if g.monitoring.fixed(p) else "电池 %s%%"%roundi(p.battery)),18)
	var channels=GridContainer.new(); channels.columns=4; c.panel_body.add_child(channels)
	for i in range(8): channels.add_child(phone.button("%02d · %s"%[i+1,g.monitoring.SHORT[i]],func(): p.channel=i; phone.open("monitor",false)))
	var feed=load("res://scripts/surveillance.gd").new(); feed.game=g; feed.channel=p.channel; feed.custom_minimum_size=Vector2(0,450); c.panel_body.add_child(feed)
	phone.line("安全教育示意影像 · "+g.monitoring.probe_status(p.channel),15)
	for pair in [["回灯核验 · 消耗 8%","verify"],["隔离旧片 / 重接 · 消耗 6%","monitor_purge"],["标记危险区域","monitor_alert"],["扫描回波 · 消耗 10%","monitor_scan"],["显形核验 · 消耗 12%","monitor_reveal"],["固定终端扬声器诱导","monitor_lure"]]:
		c.panel_body.add_child(phone.button(pair[0],func(): g.request_action(pair[1],str(p.channel))))
	var radar=load("res://scripts/radar_panel.gd").new(); radar.game=g; radar.custom_minimum_size=Vector2(0,230); c.panel_body.add_child(radar)
	for job in g.monitoring.tasks(p.channel): c.panel_body.add_child(phone.button("派发 · "+job.label,func(): g.request_action("monitor_task",str(p.channel)+":"+job.key)))
