extends RefCounted
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const Workflow=preload("res://scripts/campaign/five_day_workflow.gd")
const Brief=preload("res://scripts/campaign/field_brief.gd")
const Receiver=preload("res://scripts/campaign/handset_call.gd")
const Print=preload("res://scripts/campaign/archive_print.gd")
const WatchDesk=preload("res://scripts/campaign/watch_desk.gd")
const Flow=preload("res://scripts/campaign/camera_watch_flow.gd")
const STATIONS=["phone","phone_shop","phone_map","bedroom_monitor"]
var c
var work_zone=""
var work_session=[]
var medical_card_expanded=false
var medical_archive_seed=-1

# The HUD chooses the job (including the local pilot's share of parallel
# work). Only a job that actually uses the handset displaces the launcher.
func entry_page(phone) -> String:
	var chapter=phone.c
	var f=chapter.public.five_day
	if f.failed or chapter.failure or chapter.paused: return "home"
	if chapter.five_day.evacuation.observation.available(f) and not f.done.has("observe"): return "gate_monitor"
	if Flow.Shift.night_fault(chapter.public) in ["alarm","backup","unplugged"]: return "tasks"
	if f.event in ["D5-03","D5-04"]:
		var step=chapter.handbook.fifth_day_step()
		return step_page(phone,step)
	# The visitors can be turned away without investigating. While a scan
	# is still possible, give the phone a direct route to the original lens.
	if f.event=="D4-01" and Rules.available(chapter.public,Rules.find_task(chapter.public,"camera")):
		return monitor_page(phone,"entry",true)
	var task=chapter.task_focus.current(chapter) if f.event in Workflow.WORK_EVENTS else Rules.primary(Rules.available_rows(chapter.public))
	if task.is_empty() or task.has("group"): return "home"
	# The ringing receiver and free reservation are native Home controls.
	if f.event+"/"+task.id in ["D1-04/incoming","D2-04/call","D4-02/order"]: return "home"
	if f.event=="D4-02" and task.id=="cameras": return "terminal"
	if f.event=="D4-02" and task.id in ["lure","rest"]:
		return "spiderbot" if robot_remote(chapter,task) else "home"
	if Rules.guide_station(f,task) not in STATIONS: return "home"
	return task_page(phone,f,task)

static func robot_remote(chapter,task: Dictionary) -> bool:
	if chapter.public.five_day.event!="D4-02": return false
	if task.get("id","")=="rest": return chapter.five_day.preparation.robot_step(chapter.public).has("phone")
	if task.get("id","")!="lure": return false
	var bot=chapter.public.get("spiderbot",{})
	return bot.get("paired",false) and not bot.get("packed",true) and not bot.get("destroyed",false) and float(bot.get("battery",100))>0

func step_page(phone,step: Dictionary) -> String:
	match step.get("phone",""):
		"settings": return phone.settings.prepare("network")
		"monitor": return monitor_page(phone,step.channel)
		"terminal": return "terminal"
	return "home"

func monitor_page(phone,lens: String,recorded: bool=false) -> String:
	var chapter=phone.c
	if not lens.is_empty() and chapter.public.cameras.has(lens):
		if not recorded or phone.device_online("monitor"):
			chapter.channel=lens
			return "monitor"
	if recorded:
		phone.apps.records_tab="回拨与资料"
		return "records"
	return "terminal" if chapter.public.cameras.is_empty() else "monitor"

func task_page(phone,f: Dictionary,task: Dictionary) -> String:
	if f.event=="E-01" and task.id=="observe": return "gate_monitor"
	if f.event=="D4-02" and task.id=="route": return "tasks"
	if f.event=="D4-04":
		if task.station=="spider_lure" or (task.station in ["fixed_alarm","outdoor_monitor"] and not Workflow.relay_recovery(f).is_empty()): return "spiderbot"
		if task.station in ["fixed_alarm","outdoor_monitor"]: return monitor_page(phone,"yard")
	if task.station=="bedroom_monitor" or (task.id=="record" and Flow.Shift.needs_record(f)):
		return monitor_page(phone,Flow.destination(phone.c),task.id=="record")
	if f.event=="D1-01":
		var intro=phone.c.five_day.phone_intro
		if task.id=="network": return intro.prepare_page(phone,"network_check")
		if task.id in intro.STEPS: return intro.prepare_page(phone,task.id)
	if f.event=="D1-02" and task.id=="sms":
		phone.apps.contact="npc:张阿姨 · 通讯录"
		return "messages"
	if task.station=="phone_shop":
		if phone.online(): phone.apps.store_section="商城"
		return "shop"
	if task.station=="phone_map": return "map"
	phone.apps.records_tab="回拨与资料"
	return "records"

func render(apps,page: String):
	c=apps.c
	var f=c.public.five_day
	if page in ["messages","shop"] and not apps.phone.online(): apps.text(c.panel_body,"手机离线 · 可以查看已有记录；联网操作需在设置中恢复连接。",15,apps.MUTED)
	if page=="tasks" and (str(f.event) in Workflow.WORK_EVENTS or Flow.Shift.night_fault(c.public) in ["backup","unplugged"]):
		# Give the player the working control before the illustrated receipt.
		next_sheet(apps,f)
		if f.event=="D4-02": preload("res://scripts/campaign/daylight_list.gd").show_list(apps)
		night_notes(apps)
		WatchDesk.errands(apps)
	elif page=="tasks":
		var ordered=c.task_focus.ordered(c)
		var focus=str(ordered.front().id) if not ordered.is_empty() else ""
		var brief=Brief.story(f,focus,c.public.get("evidence",{}))
		var lead=""
		var talking=c.in_conversation()
		if c.inquiry.current(c.public):
			brief=[c.inquiry.heading(),c.goal_text()]
			# The clue belongs on its own route tile. Don't repeat the
			# heading as the tile title or hint at an unchosen response.
			if not talking and not ordered.is_empty() and not ordered[0].has("group") and c.inquiry.key==f.event+"/"+focus and c.inquiry.key!="D1-02/sms":
				lead=brief[1]
		if f.event=="D5-07" and f.done.has("record") and not f.branches.has("power_priority"):
			var powered=float(f.world.get("preparation",{}).get("backup_seconds",0))>0
			brief[1]="把电留给监控，床边就得靠手电。" if powered else "监控备用电源耗尽了。床边的灯还能用。"
		if f.event=="D1-02" and f.done.has("threshold") and not f.branches.has("invitation"):
			brief=["101 的茶桌","倒水声响了，桌上唯一的杯子却是倒扣的。"]
		# Opening the phone mid-call must not reveal the reply first.
		apps.heading(brief[0],"第 %d 天 · 行动记录"%int(c.public.day))
		if not talking and lead.is_empty() and not brief[1].is_empty():
			apps.text(c.panel_body,brief[1],17,apps.INK)
		# The threshold changes the decision. Do not bury the way back
		# below an optional follow-up question that may still be available.
		if f.event=="D1-02" and f.done.has("threshold"):
			ordered=ordered.filter(func(t): return t.has("group"))+ordered.filter(func(t): return not t.has("group"))
		var choices={}
		for task in ordered:
			if task.has("group"):
				if not choices.has(task.group):
					choices[task.group]=true
					decision_card(apps,task.group,ordered.filter(func(t): return t.get("group","")==task.group))
				continue
			task_row(apps,c.panel_body,f,task,false,lead if task.id==focus else "")
		night_notes(apps)
		apps.line_page.shortcut(apps)
		WatchDesk.errands(apps)
	elif page=="records":
		records(apps,f)
	elif page=="shop":
		if int(c.public.day)<5 and f.event=="D1-04":
			preload("res://scripts/campaign/phone_market.gd").header(apps,f)
			equipment_order(apps,c.panel_body)
			return
		c.five_day.delivery.render_shop(apps)

func equipment_order(apps,parent: Control):
	var f=apps.c.public.five_day
	var sheet=preload("res://scripts/campaign/handset_order.gd").new()
	sheet.prepare(apps.c)
	parent.add_child(sheet)
	if f.event=="D4-02" and f.has("local_order"):
		var code=str(f.local_order.number).trim_prefix("LOCAL-")
		var row=apps.row(parent)
		var number=apps.text(row,"取件码  "+code,22,apps.Glass.APRICOT)
		number.name="LocalPickupCode"
		number.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		var station=apps.c.five_day.physical_key("parcel_desk")
		var direction=apps.action(row,"标出驿站",track.bind(apps,station,str(f.event)),"map")
		direction.name="LocalPickupMap"
		direction.theme_type_variation=&"PhoneOrder"
		return
	if not Rules.tasks(apps.c.public,"phone_shop").is_empty():
		actions(apps,parent,"phone_shop")
		return
	var label="先核对社区巡查路线"
	if f.event=="D1-04": label="回拨社区登记号码" if f.done.has("incoming") else "查看来电"
	var contact_button=apps.action(parent,label,func():
		apps.records_tab="回拨与资料"
		apps.phone.open("records"),"call")
	contact_button.name="EquipmentCall"

func records(apps,f: Dictionary):
	var root: Control=c.panel_body
	var world: Dictionary=f.get("world",{})
	var event: String=f.event
	var entrance: Array=world.get("intrusion",{}).get("frames",[])
	var door: Array=world.get("group_visit",{}).get("frames",[])
	var has_blueprint: bool=f.items.get("blueprint",false)
	var has_medical: bool=f.items.get("medical_card",false)
	var archive=c.five_day.intrusion
	var entries=[]
	if world.has("broadcast"):
		entries.append(["StoryArchiveBroadcast","国家应急广播 · 编号与完整规则",c.five_day.tv.open_record,event=="D5-01" and not f.done.has("broadcast")])
	if has_blueprint:
		entries.append(["StoryArchiveBlueprint","旧检修图纸 · 车站和排水道",c.five_day.underground.open_archive,event=="D5-02" and Rules.available(c.public,Rules.find_task(c.public,"route"))])
	if event=="D4-03" or not entrance.is_empty():
		var title="入口离线 · 回看入口影像" if archive.garage_disconnected() else "回看入口影像"
		entries.append(["StoryArchiveEntrance",title,archive.open_replay,not entrance.is_empty() and event=="D4-03" and Rules.available(c.public,Rules.find_task(c.public,"record"))])
	if not door.is_empty():
		entries.append(["StoryArchiveDoor","门前录像 · 运动物体识别",c.five_day.group_visit.open_replay.bind("phone"),event=="D4-01" and Rules.available(c.public,Rules.find_task(c.public,"camera"))])

	var has_calls=contact(apps.phone,false,entries.is_empty() and not has_medical)
	if entries.is_empty() and not has_medical:
		if not has_calls: apps.text(root,"还没有可查看的记录。",17,apps.MUTED)
		return
	if not has_calls:
		for i in entries.size():
			if entries[i][3]:
				entries.push_front(entries.pop_at(i)); break
	var count=entries.size()+int(has_medical)
	var shelf=GridContainer.new(); shelf.name="ContactPrints"
	shelf.columns=mini(count,3)
	shelf.add_theme_constant_override("h_separation",20)
	shelf.add_theme_constant_override("v_separation",18)
	if count==1:
		shelf.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		shelf.custom_minimum_size.x=570
	root.add_child(shelf)
	var height=312 if count<=2 else 202
	for item in entries:
		var tile=Print.new()
		tile.setup(item[0],item[1],height,item[3])
		tile.pressed.connect(item[2]); shelf.add_child(tile)
		match tile.name:
			"StoryArchiveDoor": tile.recording(world.group_visit,true)
			"StoryArchiveEntrance": tile.recording(world.get("intrusion",{}),false)
			"StoryArchiveBroadcast": tile.broadcast(f.codes)
			"StoryArchiveBlueprint": tile.blueprint()
	if has_medical: medical_record(apps,root,shelf,height,world.get("medical_care",{}).get("record",{}))

func call_key(chapter,event: InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed or event.echo or event.is_command_or_control_pressed() or event.alt_pressed: return false
	if chapter.handbook.page not in ["home","records","call"] or chapter.paused or chapter.failure: return false
	var code=event.physical_keycode if event.physical_keycode else event.keycode
	if code not in [KEY_E,KEY_SPACE] or chapter.get_viewport().gui_get_focus_owner() is LineEdit: return false
	var face=chapter.panel_body.find_child("HandsetCall",true,false)
	if not is_instance_valid(face) or not face.is_visible_in_tree(): return false
	if code==KEY_E and face.button.visible and not face.button.disabled:
		face.button.pressed.emit(); return true
	if code==KEY_SPACE and face.full and face.mine:
		var row=chapter.dialogue_audio.current; var box=chapter.actions.textbox
		if face.Call.caption_allowed(chapter,row) and box.is_visible_in_tree() and str(row.id)==box.identity:
			box.complete(false)
		return true
	return false

func contact(phone,full: bool=false,standalone: bool=false) -> bool:
	c=phone.c
	var f=c.public.five_day
	if full and f.event!="D1-04": return false
	var call=f.world.get("community_call",{})
	var chosen={}
	for task in Rules.tasks(c.public,"phone"):
		var key=str(f.event)+"/"+str(task.id)
		if key in Receiver.CONTACTS and not c.five_day.interaction.automatic(f.event,task):
			chosen=task; break
	var done=full and f.event=="D1-04" and call.get("phase","")=="complete"
	if f.event=="D2-04" and chosen.is_empty() and c.five_day.alley.offer():
		chosen={"id":"onsite","title":"回拨周师傅，询问如何验电"}
	if chosen.is_empty() and not done: return false
	var receiver=Receiver.new()
	c.panel_body.add_child(receiver)
	receiver.setup(phone,"D1-04/callback" if done else str(f.event)+"/"+str(chosen.id),chosen,full or standalone)
	if phone.c.handbook.page=="records":
		receiver.custom_minimum_size.x=480
		receiver.size_flags_horizontal=Control.SIZE_SHRINK_CENTER if standalone else Control.SIZE_SHRINK_BEGIN
	return true

func medical_record(apps,parent: Control,shelf: GridContainer,height: int,record: Dictionary):
	var seed: int=int(c.public.get("seed",0))
	if seed!=medical_archive_seed: medical_archive_seed=seed; medical_card_expanded=false
	var card=c.five_day.clinic.medical_card
	card.update_record(record)
	var button=Print.new()
	button.setup("StoryArchiveMedical","医院图示卡",height)
	button.still=card.texture
	button.toggle_mode=true
	shelf.add_child(button)
	var original: VBoxContainer=apps.card(parent)
	original.name="StoryArchiveMedicalOriginal"
	card.render_readonly(original)
	# Keep a real injury entry readable even before expanding the original diagram.
	var entry: Label
	if not record.is_empty(): entry=apps.text(parent,card.record_label.text,16)
	var show_original=func(expanded: bool):
		medical_card_expanded=expanded
		button.text="医院图示卡 · 收起原纸" if expanded else "医院图示卡 · 展开原纸"
		original.get_parent().visible=expanded
		if is_instance_valid(entry): entry.visible=not expanded
	button.set_pressed_no_signal(medical_card_expanded)
	show_original.call(medical_card_expanded)
	button.toggled.connect(func(expanded: bool):
		show_original.call(expanded)
		if expanded: reveal_medical_original(original.get_parent(),button))

func reveal_medical_original(paper: Control,disclosure: Button):
	var scroll: ScrollContainer=c.panel_body.get_parent()
	var previous_scroll=scroll.scroll_vertical
	var previous_focus=scroll.get_viewport().gui_get_focus_owner()
	# The visible original changes the VBox minimum and ScrollContainer range at layout.
	await scroll.get_tree().process_frame
	if not is_instance_valid(paper) or not is_instance_valid(disclosure) or not is_instance_valid(scroll): return
	if not paper.is_visible_in_tree() or not disclosure.button_pressed or not scroll.is_ancestor_of(paper): return
	if scroll.scroll_vertical!=previous_scroll or scroll.get_viewport().gui_get_focus_owner()!=previous_focus: return
	if paper.size.y>scroll.get_v_scroll_bar().page:
		# A tall original should open at its start, not at its final line.
		var top=scroll.get_global_transform_with_canvas().affine_inverse()*paper.get_global_transform_with_canvas().origin
		scroll.scroll_vertical+=roundi(top.y)
	else:
		scroll.ensure_control_visible(paper)

func night_notes(apps):
	var story=c.five_day.carbon
	if c.public.five_day.event=="D5-06": return
	var prompt=story.Record.marker(story.Record.phase(c.public))
	var title="值夜簿    /    "+(prompt if prompt!="" else "翻看手记")
	var b=apps.action(c.panel_body,title,story.open.bind(true),"records")
	b.name="NightNotes"

func next_sheet(apps,f: Dictionary):
	var root: Control=c.panel_body
	var fault=Flow.Shift.night_fault(c.public)
	if fault in ["alarm","backup","unplugged"]:
		var service=c.five_day.preparation.night_service(fault)
		apps.heading("楼下警报没电了" if fault=="alarm" else "监控断电了","先关好卧室门")
		if service.key.is_empty(): apps.text(root,service.title,20)
		else: route_pin(apps,root,"在地图中追踪","five_fixed_alarm" if fault=="alarm" else "pantry",service.title)
		return
	var ordered=c.task_focus.ordered(c)
	var watching=not ordered.is_empty() and ordered[0].id=="watch" and ordered[0].required
	if watching:
		task_row(apps,root,f,ordered.pop_front(),true)
		if ordered.is_empty(): return
	var construction=ordered.filter(func(t): return not Workflow.zone(f.event,t.id).is_empty())
	# Work is the page, not a list tucked behind the second action. Keep
	# unrelated actions and record access available underneath the plan.
	if not construction.is_empty() and (construction.any(func(task):return task.required) or ordered[0] in construction):
		# A shopper may still be at the parcel desk when the window plan
		# unlocks, or have pinned another station. Honour that job once.
		if f.event=="D4-02" and not watching and ordered[0] not in construction and not ordered[0].has("group"):
			task_row(apps,root,f,ordered.pop_front(),true)
		work_plan(apps,f,construction,root)
		var extra=ordered.filter(func(task): return Workflow.zone(f.event,task.id).is_empty())
		var more=apps.phone.task_sheet.details(apps,"plan:"+str(c.public.get("seed",0))+":"+str(f.event),not extra.is_empty())
		for task in extra: task_row(apps,more,f,task,false)
		apps.action(more,"核验记录",apps.phone.open.bind("records"),"records")
		return
	var status=Workflow.status(c.public)
	if not status.is_empty(): apps.text(root,status,16,apps.MUTED)
	if ordered.is_empty():
		apps.card(root,"暂无线下行动","查看现有记录或留意现场通知。")
	else:
		# Real decisions remain presented as choices, never as a recommendation.
		if not ordered[0].has("group"): task_row(apps,root,f,ordered[0],true)
		var groups={}
		for task in ordered:
			if task.has("group") and not groups.has(task.group):
				groups[task.group]=true
				decision_card(apps,task.group,ordered.filter(func(t): return t.get("group","")==task.group))
	var options=ordered.slice(1).filter(func(t): return not t.has("group"))
	if options.is_empty() and not ordered.is_empty(): return
	var detail: VBoxContainer=apps.phone.task_sheet.details(apps,"story:"+str(c.public.get("seed",0))+":"+str(f.event),not options.is_empty())
	apps.action(detail,"核验记录",apps.phone.open.bind("records"),"records")
	for task in options:
		if task not in construction: task_row(apps,detail,f,task,false)
	# Optional extra hardware stays on the map, not in front of the next job.
	if not construction.is_empty(): work_plan(apps,f,construction,detail)

# The map and errand sheet are two entrances to the same app. Only
# the destination handles read receipts, sending and purchase decisions.
func app_action(apps,f: Dictionary,task: Dictionary) -> Dictionary:
	var go=func(): apps.phone.open(task_page(apps.phone,f,task))
	if f.event=="E-01" and task.id=="observe": return {"title":"查看双闸监控","go":go}
	if f.event=="D4-01" and task.id=="camera":
		return {"title":"运动物体识别","go":apps.c.five_day.group_visit.open_phone}
	if f.event=="D4-02" and task.id=="route":
		return {"title":"确认补给路线","go":apps.c.request.bind("five_phone","D4-02/route","phone")}
	if f.event=="D4-04" and (task.id=="fixed" or Workflow.alarm_replaced(f)):
		return {"title":"打开警报控制","go":go}
	if task.id=="record" and Flow.Shift.needs_record(f):
		var title="回看车库录像" if f.world.intrusion.inner_broken else "查看车库入口"
		return {"title":title,"go":go}
	if task.id in ["watch","live","clear"] and f.event in ["D4-02","D4-03","D4-04"]:
		var lens=Flow.destination(apps.c)
		if not lens.is_empty():
			return {"title":"看"+Flow.Posts.LABELS[lens],"go":go}
	var intro=apps.c.five_day.phone_intro
	if f.event=="D1-01" and task.id in intro.STEPS:
		return {"title":{"wifi_check":"网络设置","data_pack":"选择流量包","repair_sms":"写短信"}[task.id],"go":go}
	if f.event=="D1-01" and task.id=="network":
		return {"title":"查看 House Wi-Fi","go":go}
	if f.event=="D1-02" and task.id=="sms":
		return {"title":"打开会话","go":go}
	var titles={"phone":"回拨与资料","phone_shop":"商店","phone_map":"地图","bedroom_monitor":"监控"}
	return {"title":"打开"+titles[task.station],"go":go}

func task_row(apps,parent: Control,f: Dictionary,task: Dictionary,compact: bool,lead: String=""):
	if f.event=="E-02" and task.id=="arrive":
		apps.text(parent,Rules.field_action(c.public,task,c.game.multiplayer.get_unique_id()),20)
		return
	if f.event=="D2-03" and task.id=="rollcall":
		# Only one witness is needed. A pin is local, never a team commitment.
		var checked=Rules.Forecourt.checked(f)
		apps.text(parent,"刚才是谁在喊？选一处问清楚",20)
		route_pin(apps,parent,"等候处 · 黄车司机",Rules.Forecourt.CLAIM,"看看取车联，值班员会关闸")
		var label="照派工单上的号码拨过去"
		if f.get("world",{}).get("fuel",{}).has("echo_at"): label="101 没有记录，改拨 "+Rules.Forecourt.crew(f)
		route_pin(apps,parent,"02 岛 · 值守内线",Rules.Forecourt.DESK,label)
		label="拉开两张工卡，看签退章"
		if not checked.is_empty(): label="还差 "+("24" if checked.has("17") else "17")+" 号的签退章"
		route_pin(apps,parent,"01 岛 · 签退卡",Rules.Forecourt.CLOCK_FACE,label)
		return
	if f.event=="D2-03" and task.id=="isolate" and Rules.Forecourt.attendant(f):
		route_pin(apps,parent,"领取窗 · 等值班员关闸","five_fuel_counter",Rules.task_instruction(c.public,task,c.game.multiplayer.get_unique_id()))
		return
	if (f.event=="D3-05" and task.id=="rest") or (f.event=="D3-06" and task.id=="dispose"):
		task=task.duplicate()
		task.station=Rules.guide_station(f,task)
	var step=c.handbook.fifth_day_step() if f.event=="D5-03" or (f.event=="D5-04" and task.id=="delay") else {}
	# Keep tracking the bed itself so the pin follows the live blockers.
	var bedtime=c.five_day.preparation.bedtime_step(c.public,c.game.multiplayer.get_unique_id()) if f.event in ["D4-02","D4-04"] and task.id=="rest" else {}
	var words=bedtime.get("title",step.get("title",Rules.field_action(c.public,task,c.game.multiplayer.get_unique_id())))
	if not lead.is_empty():
		words=lead
	elif f.event=="D4-02" and task.id=="route":
		words="昨晚封了门。今天能从哪儿出去？"
	elif c.inquiry.current(c.public) and not compact:
		words=c.inquiry.source_title(f,task,words)
	var notes=[]
	var path=f.event+"/"+str(task.id)
	var bonus=Rules.BOUNTIES.get(path,[])
	if not bonus.is_empty():
		match c.public.get("story_rewards",{}).get(path,""):
			"paid": notes.append("悬赏已结清")
			"pending": notes.append("悬赏待补发")
			_: notes.append("悬赏 ¥%d"%bonus[1])
	var button=func(label: String,callback: Callable):
		var tile=apps.phone.task_sheet.action(apps,parent,label,callback,"",compact)
		if not compact: tile.name="Errand_"+str(task.id)
		var face=preload("res://scripts/campaign/errand_tile.gd").new()
		face.mount(tile,apps,task,words,notes)
		return tile
	if compact:
		if not bedtime.is_empty():
			if c.targets.has(bedtime.key): notes.append(c.handbook.marker_title(bedtime.key))
		elif not step.is_empty():
			if not step.key.is_empty() and c.targets.has(step.key): notes.append(c.handbook.marker_title(step.key))
		elif Rules.guide_station(f,task) in STATIONS:
			if task.station=="phone_shop" and not apps.phone.online():
				notes.append("离线 · 联网后可下单；原记录仍可查看。")
		else:
			var goal=c.five_day.station_target(str(task.station))
			if is_instance_valid(goal):
				var label=str(goal.get_meta("title","")).get_slice("/",0)
				if not label.is_empty(): notes.append(label)
			var action=c.five_day.interaction.primary(c.five_day.action_key(task.station))
			var held: Dictionary=f.get("holds",{}).get(task.id,{})
			if not held.is_empty() and not held.get("released",false) and int(held.get("actor",0))!=c.game.multiplayer.get_unique_id():
				notes.append("同伴正在这里操作")
			elif not action.is_empty() and action.id==task.id and action.mode=="hold" and Workflow.zone(f.event,task.id)!="":
				var amount=float(held.get("progress",0))
				notes.append("按住 "+preload("res://scripts/field_mouse.gd").caption(c.five_day.hold_key(f.event,task.id))+(" · %d%%"%mini(100,roundi(amount/float(action.get("seconds",1))*100)) if amount>0 else ""))
	if bedtime.has("phone"):
		button.call("遥控机器狗",apps.phone.open.bind("spiderbot"))
	elif step.has("phone"):
		var labels={"terminal":"打开家庭","monitor":"打开监控","settings":"网络设置"}
		button.call(labels[step.phone],func(): apps.phone.open(step_page(apps.phone,c.handbook.fifth_day_step())))
	elif not step.get("key","").is_empty():
		button.call("在地图中追踪",track.bind(apps,step.key,str(f.event)))
	elif f.event=="D5-01" and task.id=="broadcast":
		var tv=c.five_day.tv
		if tv.live() and tv.can_receive(): button.call("看应急直播",tv.watch_phone)
		else: button.call("电视回放",tv.open_record)
	elif f.event=="D4-04" and task.station in ["spider_lure","fixed_alarm","outdoor_monitor"]:
		var labels={"outdoor_monitor":"打开侧院监控","fixed_alarm":"打开固定警报控制","spider_lure":"遥控机器狗"}
		var label=labels[task.station] if Workflow.relay_recovery(f).is_empty() else labels.spider_lure
		button.call(label,func(): apps.phone.open(task_page(apps.phone,f,task)))
	elif task.station in STATIONS or (f.event=="D4-01" and task.id=="camera"):
		var link=app_action(apps,f,task)
		button.call(link.title,link.go)
	else:
		var target=c.five_day.physical_key(task.station)
		button.call("在地图中追踪",track.bind(apps,target,str(f.event)))

func work_plan(apps,f: Dictionary,options: Array,root: Control):
	var doors=f.event=="D3-05"
	var session=[c.public.get("seed",0),f.event]
	if session!=work_session:
		work_session=session; work_zone=""
	var head=apps.row(root)
	var count=Workflow.done_in(f.done,Workflow.DOOR_KEYS) if doors else int(f.done.has("board_west_front"))+int(Workflow.bank_done(f.done))
	apps.text(head,"守住四道门" if doors else "选装 · 其余门窗" if count==2 else "西卧北窗 ＋ 一组木帘",22,apps.INK)
	var progress="余 %d 处"%options.size() if not doors and count==2 else "%02d / %02d"%[count,4 if doors else 2]
	var total=apps.text(head,progress,21,apps.ACCENT)
	total.size_flags_horizontal=Control.SIZE_SHRINK_END; total.autowrap_mode=TextServer.AUTOWRAP_OFF
	var selector=apps.row(root) if not doors else null
	var plans={}
	var message=Label.new(); message.add_theme_font_size_override("font_size",18)
	message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; message.add_theme_color_override("font_color",apps.INK)
	var zones=["门框"] if doors else Workflow.BOARD_ZONES.keys()
	var buttons=ButtonGroup.new()
	var first=Workflow.zone(f.event,options[0].id)
	if not options.any(func(task): return Workflow.zone(f.event,task.id)==work_zone): work_zone=first
	for zone in zones:
		var plan=preload("res://scripts/campaign/house_work_plan.gd").new()
		root.add_child(plan); plans[zone]=plan
		plan.setup(c,zone,options,message,func(target,event): track(apps,target,event))
		if not doors:
			var ids=Workflow.BOARD_ZONES[zone]
			var b=apps.action(selector,"%s %d/%d"%[zone,Workflow.done_in(f.done,ids),ids.size()],select_zone.bind(zone,plans))
			b.name="WorkZone_"+str(ids[0]); b.toggle_mode=true; b.button_group=buttons
			b.add_theme_font_size_override("font_size",16); b.disabled=plan.points.is_empty()
			b.set_pressed_no_signal(zone==work_zone)
	var footer=apps.row(root)
	footer.add_child(message); message.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var note=apps.text(footer,"点选地点开始导航",16,apps.ACCENT)
	note.autowrap_mode=TextServer.AUTOWRAP_OFF; note.size_flags_horizontal=Control.SIZE_SHRINK_END
	select_zone(work_zone,plans)

func select_zone(zone: String,plans: Dictionary):
	work_zone=zone
	for key in plans: plans[key].visible=key==zone
	plans[zone].activate()

# A pin means "take me there", not "choose this response". Group by
# real approach so one front door never becomes two competing errands.
const ROUTE_LABELS={
	"invitation":{"excuse":"借口离开","accuse":"当面质问","speaker":"电话外放","enter":"进屋","retreat":"退开"},
	"door":{"refuse":"不开门","open":"开门"},
	"courier":{"reject":"拒收","open":"让他进来"},
	"donation":{"donate":"交出帆布","decline":"留下帆布自用"},
	"visitors":{"reject":"隔门拒绝","open":"让三人进屋"},
	"power_priority":{"power_light":"照亮床边","power_camera":"保持监控"}
}
func route_pin(apps,body,place: String,target: String,preview: String):
	var b=apps.action(body,place,track.bind(apps,target,str(c.public.five_day.event)),"map")
	b.name="Pin_"+target
	b.accessibility_name="地图追踪："+place
	b.accessibility_description="到达后再决定："+preview
	preload("res://scripts/campaign/errand_tile.gd").pin(b,apps,preview)

func decision_card(apps,group: String,options: Array):
	var f=c.public.five_day
	if group=="broadcast_choice" and f.done.has("correction"): return
	var body=VBoxContainer.new()
	body.name="Decision_"+group
	body.add_theme_constant_override("separation",10)
	c.panel_body.add_child(body)
	var question=Rules.DECISIONS.get(group,"现场决定")
	if group=="invitation" and f.done.has("threshold"):
		question=Rules.task_instruction(c.public,{},c.game.multiplayer.get_unique_id())
		options=options.filter(func(t): return t.station=="aunt_threshold")+options.filter(func(t): return t.station!="aunt_threshold")
	apps.text(body,question,20)
	if group=="broadcast_choice":
		# Until the two comparisons are in, their own tiles already lead
		# to the speaker and receiver. Keep the receiver after they retire.
		if f.done.has_all(["archive","radio"]):
			route_pin(apps,body,"电池收音机","pipe","按左键加速等待，或按 E 查看频道")
		route_pin(apps,body,"活地板","five_hatch","下去看看。留在白线外就能原路返回")
		return
	var pins={}
	for task in options:
		var place="entry" if task.station in ["visitor","home_door"] else str(task.station)
		if not pins.has(place): pins[place]={"target":c.five_day.physical_key(task.station),"verbs":[]}
		pins[place].verbs.append(ROUTE_LABELS.get(group,{}).get(task.id,task.title))
	for place in pins:
		var label={"entry":"家门口","aunt_junction":"回家路口","aunt_threshold":"101 门口","bath_power":"急救台下的分电器"}.get(place,"现场")
		route_pin(apps,body,label,pins[place].target,"  ·  ".join(pins[place].verbs))

func track(apps,target: String,event: String):
	c.handbook.tracked_place=target; c.handbook.tracked_event=event; c.handbook.map_route_mode="task"
	c.handbook.map_frame_request=true
	apps.phone.open("map",false)

func actions(apps,parent: Control,station: String):
	c=apps.c
	for task in Rules.tasks(c.public,station):
		var event=str(c.public.five_day.event); var task_id=str(task.id)
		if c.five_day.interaction.automatic(event,task): continue
		if event=="D1-01" and (task_id=="network" or task_id in c.five_day.phone_intro.STEPS): continue
		if event=="D1-02" and task_id=="sms": continue
		var first_order=event=="D1-04" and task_id=="checkout" and station=="phone_shop"
		var reserve=event=="D4-02" and task_id=="order" and station=="phone_shop"
		var title="免费预约　·　今天去驿站取" if reserve else task.title
		var route=event+"/"+task_id
		var slip: Button
		if first_order:
			var quote=Rules.night_quote(c.public,task_id,int(c.social.money()))
			title="确认下单 · ¥%d"%quote.total
			if quote.cover>0:
				slip=preload("res://scripts/campaign/handset_order.gd").Counterfoil.new()
				slip.prepare(parent,quote)
				route+="/"+quote.claim
				title="确认下单 · 自付 ¥%d"%quote.due if quote.due>0 else "凭受理联下单 · 无需支付"
		var button=apps.action(parent,title,func():
			if station=="phone_map": c.handbook.tracked_place="shop"; c.handbook.tracked_event=event; c.handbook.map_route_mode="task"
			c.request("five_phone",route,station))
		if first_order: button.name="StoryFirstOrderCheckout"
		if station=="phone_shop":
			button.disabled=not apps.phone.online()
			if reserve: button.name="ReserveToday"
			button.accessibility_name=task.title if reserve else title
			button.theme_type_variation=&"PhoneOrder"; button.custom_minimum_size.y=54
			if slip:
				slip.disabled=button.disabled
				slip.connect_payment(button)
