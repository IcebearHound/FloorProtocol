extends RefCounted
const Records=preload("res://scripts/campaign/record_index.gd")
const Textbox=preload("res://scripts/dialogue/ev_textbox.gd")
const TOAST_MSEC=2800
const TOAST_GAP_MSEC=600
const ENTER_SECONDS=.14
const EXIT_SECONDS=.12
var services
var entries=[]
var inbox_filter="全部"
var expanded_notice=""
var seen={}
var balance=0
var primed=false
var toast: PanelContainer
var toast_until=0
var toast_started=0
var toast_tween: Tween
var toast_fading=false
var toast_sender=""
var toast_person=""
var toast_page=""
var toast_messages=[]
var toast_title: Label
var toast_preview: Label
var toast_skip: Button
var toast_dialogue_id=0
var serial=0
var robot_online=false
var pending=[]
var next_toast_at=0
var dirty=false
var ring_event=""
var ring_count=0
var ring_next=0
# Keep the record and its captured photograph, but let the voice give away
# the answer. A fact can be available before the corresponding audio starts.
const CALL_FACTS=["five_repair_callback","five_aunt_callback","five_community_callback","five_courier_station","five_hospital_callback","five_group_callback","five_rear_detail","five_release_detail"]
func reset():
	inbox_filter="全部"; expanded_notice=""; entries.clear(); seen.clear(); pending.clear(); primed=false; robot_online=false
	next_toast_at=0
	ring_event=""; ring_count=0; ring_next=0
	clear_toast()
func clear_toast():
	if toast_tween and toast_tween.is_valid(): toast_tween.kill()
	toast_tween=null; toast_fading=false
	if is_instance_valid(toast): toast.queue_free()
	toast=null; toast_until=0; toast_started=0; toast_dialogue_id=0
	toast_sender=""; toast_person=""; toast_page=""; toast_messages.clear(); toast_title=null; toast_preview=null; toast_skip=null

func reading_scene() -> bool:
	var c=services.c
	if not c.actions.talking.is_empty(): return true
	# Let the two matching voices play in the street. Leave unrelated
	# messages in the regular queue until the caption or its skip ends.
	if c.dialogue_audio.current.get("source_key","") in ["camp_survivor","camp_pursuer_1"]: return true
	if is_instance_valid(c.game.get("reception")) and c.game.reception.talking: return true
	return c.panel.visible and (c.modal_key!="handbook" or c.handbook.page in ["call","records","monitor","spiderbot"])

func advance_pending():
	var c=services.c
	if is_instance_valid(toast) or pending.is_empty() or reading_scene() or Time.get_ticks_msec()<next_toast_at or c.phone_power.level()<=0 or c.phone_power.preference("quiet"): return
	var next=pending.pop_front()
	show_toast(next[0],next[1],next[2],next[3],str(next[4]) if next.size()>4 else "")

func skip_toast() -> bool:
	if not is_instance_valid(toast): return false
	# Dismiss only the preview, retaining unread entries and their full content.
	var dialogue_id=toast_dialogue_id
	clear_toast()
	next_toast_at=Time.get_ticks_msec()+TOAST_GAP_MSEC
	if dialogue_id>0: services.c.dialogue_audio.skip_current(dialogue_id)
	advance_pending(); return true

func dialogue_started(entry: Dictionary):
	if not primed: return
	var c=services.c
	push("dialogue:"+str(entry.id),str(c.game.roster.get(int(entry.get("actor",1)),{}).get("name","队友"))+" 与 "+str(entry.speaker),str(entry.text),"dialogue",str(entry.speaker),false)
	if entry.get("station","") in ["safe_wake","five_laundry_back","five_laundry_washer","laundry_service","five_laundry_exit","five_alley_panel","alley_light","five_shop_safe"] or entry.get("source_key","") in ["evac_receiver","train_pa","fuel_inspection","fuel_staff","fuel_intercom","hospital_logistics"] or entry.get("speaker","")=="周师傅 · 照片回访" or reading_scene():
		clear_toast()
		return
	if initiated_locally(entry):
		if toast_dialogue_id>0: clear_toast()
		return
	# Follow the utterance actually presented, never the latest committed log row.
	# An older preview is retained in history, but cannot remain over this line.
	clear_toast()
	show_toast("对话 · "+str(entry.speaker),str(entry.text),"dialogue",str(entry.speaker),"dialogue:"+str(entry.id))
	if is_instance_valid(toast): toast_dialogue_id=int(entry.id)

func initiated_locally(entry: Dictionary) -> bool:
	var c=services.c; var id=c.game.multiplayer.get_unique_id()
	if int(entry.get("actor",0))==id: return true
	if not c.actions.talking.is_empty() and str(entry.get("station",""))==c.actions.talking: return true
	# Repair chatter is authored as a nearby broadcast, but its actual tool
	# handoff operator is still the initiating player (including old saves).
	if str(entry.get("station",""))==preload("res://scripts/campaign/five_day_repair_tool.gd").WORKER:
		var repair=c.public.get("five_day",{}).get("world",{}).get("repair_tool",{})
		return int(repair.get("operator",0))==id and str(repair.get("operator_token","")) in ["",c.game.reconnect_token.sha256_text()]
	return false

static func skip_key(event: InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed or event.echo or event.ctrl_pressed or event.alt_pressed or event.meta_pressed: return false
	return (event.physical_keycode if event.physical_keycode else event.keycode)==KEY_BACKSPACE

func skip_preview_input(event: InputEvent) -> bool:
	# Facility previews own only the displayed card, never story dialogue.
	if not is_instance_valid(toast) or not toast.is_visible_in_tree() or toast_fading or toast_dialogue_id!=0: return false
	if not skip_key(event) or event.shift_pressed: return false
	return skip_toast()

func input(event: InputEvent) -> bool:
	if not services.c.game.pointer.focused: return false
	var focus=services.c.get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit or not skip_key(event): return false
	if is_instance_valid(toast): return skip_toast()
	var audio=services.c.dialogue_audio; var box=services.c.actions.textbox
	if not audio.current.is_empty() and is_instance_valid(box) and box.is_visible_in_tree() and str(box.identity)==str(audio.current.id): return audio.skip_current(int(audio.current.id))
	return false
func quick_open_input(event: InputEvent) -> bool:
	# Resolve only notification TAB here; other keys retain their story priority.
	if not is_instance_valid(toast) or not event is InputEventKey: return false
	var code=event.physical_keycode if event.physical_keycode else event.keycode
	if code!=KEY_TAB or not event.pressed or event.ctrl_pressed or event.alt_pressed or event.meta_pressed or event.shift_pressed: return false
	var c=services.c
	if not c.game.pointer.focused or c.game.phase!="playing" or c.paused or c.failure or c.life_view.sleeping or c.actions.mandatory() or c.dialogue_audio.replay.active: return false
	if is_instance_valid(c.game.speech) and c.game.speech.is_open(): return false
	if not c.ui.visible: return false
	var focus=c.get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit: return false
	if c.panel.visible and c.modal_key=="handbook" and c.handbook.page in ["setup","lock"]: return false
	# Keep held/repeated TAB from closing the page during the banner exit.
	if not event.echo and not toast_fading: open_toast()
	return true

func open_toast() -> bool:
	if not is_instance_valid(toast) or toast_fading: return false
	if not open_notification(toast_page,toast_person,toast_sender): return false
	dismiss_toast(); return true

func new_toast_tween() -> Tween:
	if toast_tween and toast_tween.is_valid(): toast_tween.kill()
	toast_tween=toast.create_tween().bind_node(toast)
	toast_tween.set_ignore_time_scale(true); toast_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	return toast_tween
func dismiss_toast():
	if not is_instance_valid(toast) or toast_fading: return
	toast_fading=true; toast.mouse_filter=Control.MOUSE_FILTER_IGNORE
	if is_instance_valid(toast_skip): toast_skip.disabled=true
	var banner=toast; var animation=new_toast_tween()
	animation.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	animation.tween_property(banner,"modulate:a",0.0,EXIT_SECONDS)
	animation.tween_callback(func():
		if toast!=banner: return
		toast=null; toast_tween=null; toast_fading=false; toast_dialogue_id=0
		toast_sender=""; toast_person=""; toast_page=""; toast_messages.clear(); toast_title=null; toast_preview=null; toast_skip=null
		next_toast_at=Time.get_ticks_msec()+TOAST_GAP_MSEC
		banner.queue_free())
func sender_key(person: String,identity: String="") -> String:
	return identity if not identity.is_empty() else person.get_slice(" · ",0).strip_edges()
func push(key: String,title: String,body: String,page: String,person: String="社区值守",banner: bool=true,identity: String=""):
	if seen.has(key): return
	seen[key]=true; serial+=1
	var c=services.c
	entries.push_front({"key":key,"title":title,"body":body,"page":page,"person":person,"read":false,"day":c.public.get("day",1),"time":Time.get_time_string_from_system().left(5)})
	if entries.size()>150: entries.pop_back()
	services.revision+=1
	if primed and banner and not c.phone_power.preference("quiet"):
		# Keep all receipts in history, but do not read obsolete balances
		# out over the shop (or ahead of the next resident's call).
		if page=="wallet":
			pending=pending.filter(func(row): return row[2]!="wallet")
			if toast_page=="wallet" and not toast_fading and is_instance_valid(toast):
				toast_messages=[body]
				toast_until=Time.get_ticks_msec()+TOAST_MSEC
				update_toast_copy()
				dirty=true
				return
		pending.append([title,body,page,person,identity])
	dirty=true
func presents_fact(key: String) -> bool:
	if not is_instance_valid(toast) or toast_fading or not toast.is_visible_in_tree() or toast.modulate.a<=0.0: return false
	if toast_page!="evidence" or toast_sender!="fact:"+key: return false
	var power=services.c.phone_power
	return power.level()>0 and not power.preference("quiet")

func five_day_route() -> bool:
	return int(services.c.public.get("five_day",{}).get("version",0))==preload("res://scripts/campaign/five_day_rules.gd").VERSION
func unread() -> int: return entries.filter(func(e): return not e.read and (not five_day_route() or not str(e.get("key","")).begins_with("notice:"))).size()
func save():
	if services.album.is_empty(): return
	var file=FileAccess.open(services.album+"/notifications.json",FileAccess.WRITE)
	if file: file.store_string(JSON.stringify({"entries":entries,"seen":seen}))
func init():
	var path=services.album+"/notifications.json"
	if FileAccess.file_exists(path):
		var data=JSON.parse_string(FileAccess.get_file_as_string(path))
		if data is Dictionary and data.get("entries") is Array and data.get("seen") is Dictionary: entries=data.entries; seen=data.seen
	balance=services.c.social.cents()
	observe(); primed=true
func ring(c):
	var f=c.public.get("five_day",{})
	var event=f.get("event","")
	if event!=ring_event: ring_count=0; ring_next=0; ring_event=event
	if event not in ["D1-04","D2-04"] or ring_count>=2 or Time.get_ticks_msec()<ring_next: return
	if c.failure or c.paused or not c.game.pointer.focused or not c.active or c.life_view.sleeping: return
	if not c.phone_power.voice_online() or c.phone_power.preference("quiet") or c.phone_power.docked(): return
	var target="incoming" if event=="D1-04" else "call"
	if event=="D1-04" and f.get("world",{}).get("community_call",{}).get("phase","idle")!="idle": return
	if not c.State.FiveDay.tasks(c.public,"phone").any(func(task): return task.id==target): return
	c.game.sound.handset_ring()
	ring_count+=1; ring_next=Time.get_ticks_msec()+4700

func observe():
	var c=services.c; var d=c.public
	if primed: ring(c)
	if c.phone_power.preference("quiet"):
		pending.clear()
		dismiss_toast()
	var facts=services.facts()
	for key in facts:
		var fact=facts[key]
		var person=c.State.RESIDENTS[int(fact.person)][0] if int(fact.get("person",-1)) in range(6) else str(fact.source)
		var identity="fact:"+key
		# Already reading the restored text? Keep the archive without
		# obscuring its controls with a second copy of the same text.
		var reading=c.panel.visible and c.modal_key=="handbook" and c.handbook.page=="records"
		# The station's physical display and the HUD have already given
		# the result. Keep the transcript, not a third, full-width popup.
		var quiet=fact.has("registration") or key in CALL_FACTS or key.begins_with("rule:") or key.begins_with("five_evac_") or key in ["five_aunt_sms","five_dead_line","five_plate","five_blueprint","five_bypass_indicator","five_laundry_escape","five_train_terminal","five_train_observed","morning_knock","morning_echo","morning_return","morning_bowl","morning_stub","receipt","medic","meal"]
		push("fact:"+key,"新证据 · "+str(fact.source),str(fact.text).left(90),"evidence",person,not reading and not quiet,identity)
	for key in d.get("cameras",{}): push("camera:"+key+":"+str(d.cameras[key].get("installed_at",0)),"新摄像头已安装",c.Layout.camera_label(key)+"已接入，可以查看实时画面。","terminal","设备管家")
	for row in d.get("phone_orders",[]):
		var status=str(row.get("status","claimed")); var id=str(row.get("id",hash(row)))
		push("order:"+id+":"+status,"新物品送达" if status in ["station","door"] else "配送进度",preload("res://scripts/campaign/item_catalog.gd").title(row.item)+" · "+c.Delivery.status(row),"messages","槐荫配送")
	var robot=d.get("spiderbot",{}); var destroyed=robot.get("destroyed",false)
	if robot.get("paired",false) and not destroyed: push("robot:paired","机器狗上线","SpiderBot 已配对，可以从摄像头 APP 进入移动镜头。","spiderbot","设备管家")
	var online=not destroyed and robot.get("paired",false) and not robot.get("packed",true) and float(robot.get("battery",0))>0
	if online and not robot_online: push("robot:online:"+str(d.get("total_time",0)),"机器狗已就绪","移动镜头已上线，可查看画面或远程操控。","spiderbot","设备管家")
	robot_online=online
	if destroyed:
		var key="robot:destroyed:"+str(robot.get("destroyed_at",0))
		if not seen.has(key):
			pending=pending.filter(func(row): return row[2]!="spiderbot")
			var title="机器狗已损毁"; var message="移动镜头传输中断，最后坐标与诱导记录已保存。今夜无需取回设备。"
			push(key,title,message,"spiderbot","设备管家")
	# Newest first on the host; push() prepends, so replay a snapshot
	# in chronological order even if several charges arrived together.
	var ledger=c.social.own.get("ledger",[])
	for i in range(ledger.size()-1,-1,-1):
		var transaction=ledger[i]
		if not transaction.has("id"): continue
		var key="wallet:"+str(transaction.id)
		if seen.has(key): continue
		push(key,"账户余额变动",str(transaction.title)+" · "+c.social.Accounts.money(int(transaction.delta))+" · 余额 "+c.social.Accounts.money(int(transaction.balance)),"wallet","巨信钱包")
	balance=c.social.cents()
	for index in d.get("dialogue_log",[]).size():
		var line=d.dialogue_log[index]
		# Task/activity history is retained, but never staged as an NPC message.
		# This also recognizes untyped task rows from older five-day saves.
		if five_day_route() and c.State.FiveDay.procedural_history(line): continue
		var actor=c.game.roster.get(int(line.get("actor",1)),{}).get("name","队友")
		# History can arrive several utterances ahead of the audible caption queue.
		# Only dialogue_audio.play may stage a banner when that exact caption starts.
		push("dialogue:"+str(line.get("id",index)),str(actor)+" 与 "+str(line.speaker),str(line.text),"dialogue",str(line.speaker),false)
	for item in d.get("five_day",{}).get("messages",[]): push("npc-sms:"+str(hash(item)),"新短信 · "+str(item.from),str(item.text),"messages",str(item.from),c.phone_power.level()>0,"npc:"+str(item.from))
	if c.phone_power.level()<=0: clear_toast()
	if is_instance_valid(toast) and Time.get_ticks_msec()>toast_until: dismiss_toast()
	advance_pending()
	if dirty: dirty=false; save()
func mark_npc_sms_read(messages: Array):
	var changed=false
	var senders={}
	for item in messages:
		senders["npc:"+str(item.from)]=true
		var key="npc-sms:"+str(hash(item))
		# Reconcile an already stored record before marking the displayed chat read.
		push(key,"新短信 · "+str(item.from),str(item.text),"messages",str(item.from),false)
		for entry in entries:
			if str(entry.get("key",""))==key and not entry.get("read",false): entry.read=true; changed=true
	# The thread is already on screen. Withdraw only those invitations,
	# not another resident's message or a live dialogue caption.
	if toast_page=="messages" and senders.has(toast_sender): dismiss_toast()
	if not pending.is_empty():
		pending=pending.filter(func(row): return row[2]!="messages" or not senders.has(row[4]))
	if changed: save(); services.revision+=1
func update_toast_copy():
	if not is_instance_valid(toast) or not is_instance_valid(toast_preview): return
	toast_title.text=toast_person+(" · %s 条"%toast_messages.size() if toast_messages.size()>1 else "")
	# Show the latest message; a burst must not turn the overlay into a chat log.
	toast_preview.text=str(toast_messages.back()).replace("\n"," ").left(180)
	fit_toast.call_deferred()
	toast.reset_size.call_deferred()
	toast.tooltip_text=toast_person+"\n"+"\n".join(toast_messages)

func show_toast(title: String,body: String,page: String,person: String,identity: String=""):
	var c=services.c
	if c.phone_power.level()<=0 or c.phone_power.preference("quiet"): return
	if is_instance_valid(toast):
		pending.append([title,body,page,person,identity]); return
	toast_sender=sender_key(person,identity); toast_person=Textbox.display_name(person.get_slice(" · ",0).strip_edges()); toast_page=page; toast_messages=[body if not body.is_empty() else title]
	toast=PanelContainer.new(); toast.name="PhoneNotificationBanner"
	preload("res://scripts/campaign/phone_glass_theme.gd").apply_notification(toast,12); c.panel.get_parent().add_child(toast)
	toast.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT); toast.grow_horizontal=Control.GROW_DIRECTION_BEGIN; toast.grow_vertical=Control.GROW_DIRECTION_END
	if not toast.get_parent().resized.is_connected(layout_toast): toast.get_parent().resized.connect(layout_toast)
	layout_toast()
	toast.modulate.a=0
	toast.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND; toast.tooltip_text=title+"\n"+body
	var row=HBoxContainer.new(); row.add_theme_constant_override("separation",10); toast.add_child(row)
	var portrait=add_source_icon(row,page,person,identity,32)
	if is_instance_valid(portrait): portrait.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	var content=VBoxContainer.new(); content.add_theme_constant_override("separation",4); content.size_flags_horizontal=Control.SIZE_EXPAND_FILL; row.add_child(content)
	var header=HBoxContainer.new(); header.add_theme_constant_override("separation",8); content.add_child(header)
	var apps=c.handbook.phone.apps; toast_title=apps.text(header,toast_person,16)
	toast_title.autowrap_mode=TextServer.AUTOWRAP_OFF; toast_title.clip_text=true; toast_title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	toast_skip=Button.new(); toast_skip.name="SkipPhoneNotification"; toast_skip.text="跳过 · ⌫"; toast_skip.tooltip_text="跳过当前通知（Backspace），完整内容仍保留在通知中心。"
	toast_skip.add_theme_font_size_override("font_size",13); toast_skip.custom_minimum_size=Vector2(76,26); toast_skip.focus_mode=Control.FOCUS_NONE; header.add_child(toast_skip)
	toast_skip.pressed.connect(skip_toast)
	toast_preview=apps.text(content,"",14,apps.INK); toast_preview.max_lines_visible=3; toast_preview.clip_text=true; toast_preview.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS; toast_preview.custom_minimum_size.y=20
	toast_preview.resized.connect(fit_toast)
	var hint=apps.text(content,"TAB 打开",12,apps.MUTED); hint.name="OpenPhoneNotificationHint"; hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	update_toast_copy()
	for child in toast.find_children("*","Control",true,false): child.mouse_filter=Control.MOUSE_FILTER_IGNORE
	toast_skip.mouse_filter=Control.MOUSE_FILTER_STOP
	toast.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and not toast_fading:
			open_toast())
	var animation=new_toast_tween(); animation.set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	animation.tween_property(toast,"modulate:a",1.0,ENTER_SECONDS)
	toast_started=Time.get_ticks_msec(); toast_until=toast_started+TOAST_MSEC
	c.game.sound.ui("notify",&"wallet" if page=="wallet" else &"")

func facility_toast_layout() -> bool:
	var g=services.c.game
	return is_instance_valid(g.guidance) and g.guidance.campaign_facility()

func layout_toast():
	if not is_instance_valid(toast): return
	var parent=toast.get_parent()
	var width=minf(360,maxf(200,parent.size.x-32))
	toast.custom_minimum_size=Vector2(width,0)
	# The base HUD clock and emergency row extend through logical y98.
	var top=16.0
	if facility_toast_layout():
		var hud_scale_y=parent.get_viewport_rect().size.y/services.c.game.hud.canvas.size.y
		top=106.0*maxf(1.0,hud_scale_y)
	toast.offset_right=-16; toast.offset_left=-16-width; toast.offset_top=top; toast.offset_bottom=top
	toast.reset_size()

func fit_toast():
	if not is_instance_valid(toast) or not is_instance_valid(toast_preview): return
	var lines=clampi(toast_preview.get_line_count(),1,3)
	var height=lines*toast_preview.get_line_height()
	if facility_toast_layout(): height+=(lines-1)*toast_preview.get_theme_constant("line_spacing")
	if not is_equal_approx(toast_preview.custom_minimum_size.y,height):
		toast_preview.custom_minimum_size.y=height; toast.reset_size()
func open_notification(page_key: String,person: String,identity: String="") -> bool:
	var c=services.c
	if c.actions.mandatory() or c.phone_power.level()<=0: return false
	var phone=c.handbook.phone
	if c.phone_power.docked() and not c.phone_power.can_pickup():
		c.message("手机在充电座上，请靠近后按 E 或 TAB 拿起。")
		return false
	if page_key=="messages":
		var apps=phone.apps
		var contact_key=identity if identity.begins_with("npc:") else str({"槐荫配送":"delivery","社区值守":"notice"}.get(person,""))
		if not apps.contacts().any(func(item): return str(item.key)==contact_key): contact_key=""
		apps.contact=contact_key
		phone.juxin.showing_code=false; phone.juxin.world_show=false; phone.juxin.unavailable_code=""; phone.juxin.transfer_peer=0
	if page_key in ["evidence","dialogue"]:
		phone.apps.record_target=identity
	c.handbook.open(page_key)
	return c.modal_key=="handbook" and c.panel.visible or phone.pickup_page==page_key
func source_app(page_key: String,person: String) -> String:
	if person=="槐荫配送": return "shop"
	if person=="社区值守": return "news"
	return {"wallet":"juxin","messages":"juxin","spiderbot":"terminal","dialogue":"juxin","evidence":"records"}.get(page_key,page_key if page_key in services.c.handbook.phone.app_icons else "notifications")
func add_source_icon(parent: Control,page_key: String,person: String,identity: String,extent: int) -> Control:
	if page_key=="dialogue" or identity.begins_with("npc:") or identity.begins_with("peer:"):
		return preload("res://scripts/campaign/phone_avatar.gd").add(parent,services.c,identity,person,extent)
	var icon=TextureRect.new(); icon.name="NotificationSourceLogo"
	icon.custom_minimum_size=Vector2(extent,extent); icon.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture=services.c.handbook.phone.app_icons.get(source_app(page_key,person))
	icon.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR; icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(icon); return icon
func visit(thread: Dictionary):
	var item=thread.items[0]
	for row in thread.items: row.read=true
	save(); services.revision+=1
	if thread.archive:
		expanded_notice="" if expanded_notice==thread.target else thread.target
		services.c.handbook.phone.open("notifications",false)
		return
	expanded_notice=""
	open_notification(str(item.page),str(item.person),thread.target)

func inbox() -> Array:
	# A long call has one place in the inbox, not one alert per sentence.
	# Keep all of its rows in the ledger and in the conversation itself.
	var history=Records.new()
	history.add_log(services.c.public.get("dialogue_log",[]),false)
	var groups={}
	var facts=services.facts()
	var five=five_day_route()
	for item in entries:
		var key=Records.normalize(str(item.key))
		if five and key.begins_with("notice:"): continue
		var group=key
		var archive=false
		var target=key if item.page in ["evidence","dialogue"] else ""
		var title=str(item.title)
		if key.begins_with("npc-sms:"):
			target="npc:"+str(item.person)
			title=str(item.person)
		if item.page=="evidence":
			var source=key.trim_prefix("fact:")
			title=Records.LABELS.get(source,title.trim_prefix("新证据 · "))
			archive=not facts.has(source)
		if item.page=="dialogue":
			title=Textbox.display_name(str(item.person))
			# After log eviction or a branch rewind the original alert may be
			# all that remains. Never open an unrelated line in its place.
			archive=not history.rows.has(key) or history.rows[key].entry.text!=item.body
			if not archive:
				var reel=history.rows[key].reel
				group=reel.ids[0]
				title=reel.title
		if not groups.has(group): groups[group]={"title":title,"target":target,"items":[],"archive":archive}
		groups[group].items.append(item)
	return groups.values()

func page(phone):
	var a=phone.apps; var root=a.c.panel_body
	var nav=a.row(root); nav.add_theme_constant_override("separation",6)
	var filters={"全部":"","线索":"evidence","对话":"dialogue"}
	for title in filters:
		var b=a.action(nav,title,func():
			inbox_filter=title; expanded_notice=""
			phone.open("notifications",false)
			root.get_parent().set_deferred("scroll_vertical",0))
		b.custom_minimum_size.x=62
		if title==inbox_filter: b.theme_type_variation=&"PhonePrimary"
	var mark=a.action(nav,"全部已读",func():
		for item in entries: item.read=true
		save(); services.revision+=1; phone.open("notifications",false))
	mark.custom_minimum_size.x=110; mark.disabled=unread()==0
	var count=0
	for thread in inbox():
		var item=thread.items[0]
		if inbox_filter!="全部" and item.page!=filters[inbox_filter]: continue
		count+=1
		var fresh=thread.items.any(func(entry):return not entry.read)
		var unfolded=thread.archive and expanded_notice==thread.target
		var button=phone.button("",visit.bind(thread))
		button.icon=null; button.name="Notice"+str(count)
		button.custom_minimum_size.y=94; button.set_meta("target",thread.target)
		button.accessibility_name=thread.title+"  "+str(item.body)
		button.tooltip_text=button.accessibility_name+"\n本机记录  "+str(item.get("time",""))
		button.add_theme_stylebox_override("normal",a.Glass.style("notification" if fresh else "panel",5))
		root.add_child(button)
		var row=a.row(button); row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left=12; row.offset_right=-9; row.offset_top=9; row.offset_bottom=-7
		var icon=add_source_icon(row,"records" if item.page=="dialogue" else str(item.page),item.person,thread.target,38)
		if item.page=="dialogue":
			icon.texture=a.Glass.glyph("juxin")
			icon.modulate=Color("95d6c3") if fresh else a.MUTED
		icon.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		var body=VBoxContainer.new(); row.add_child(body)
		body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var top=a.row(body); top.add_theme_constant_override("separation",4)
		var title=a.text(top,thread.title,18,a.ACCENT if fresh else a.INK)
		title.autowrap_mode=TextServer.AUTOWRAP_OFF; title.clip_text=true
		title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		var stamp="仅存通知" if thread.archive else "D%02d"%int(item.day)
		if thread.items.size()>1: stamp=str(thread.items.size())+" 句   "+stamp
		var date=a.text(top,stamp,14,a.MUTED)
		date.autowrap_mode=TextServer.AUTOWRAP_OFF; date.size_flags_horizontal=Control.SIZE_SHRINK_END
		var preview=a.text(body,str(item.body).replace("\n"," "),16,a.INK if fresh else a.MUTED)
		if unfolded:
			button.custom_minimum_size.y=70+ceilf(str(item.body).length()/16.)*26
		else:
			preview.max_lines_visible=2; preview.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		row.mouse_filter=Control.MOUSE_FILTER_IGNORE
		for node in row.find_children("*","Control",true,false): node.mouse_filter=Control.MOUSE_FILTER_IGNORE
	if count==0: a.text(root,"暂时没有通知。" if inbox_filter=="全部" else "还没有"+inbox_filter+"。",18,a.MUTED)
