extends RefCounted
const Passbook=preload("res://scripts/campaign/phone_passbook.gd")
const Records=preload("res://scripts/campaign/record_index.gd")
const Textbox=preload("res://scripts/dialogue/ev_textbox.gd")
const Caps=preload("res://scripts/pad_caps.gd")
const Experience=preload("res://scripts/campaign/five_day_experience.gd")
const OPTIONAL_RIDES=["D1-05/watch_light","D2-03/watch_power"]
const TOAST_MSEC=2800
const TOAST_GAP_MSEC=600
const ENTER_SECONDS=.14
const EXIT_SECONDS=.12
var services
var entries=[]
# Session-scoped peer IDs must never reopen another player’s private chat after reconnecting.
var live_threads={}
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
var serial=0
var robot_online=false
var pending=[]
var next_toast_at=0
var dirty=false
var ring_event=""
var waiting=""
var ring_count=0
var ring_next=0
# Keep the record and its captured photograph, but let the voice give away
# the answer. A fact can be available before the corresponding audio starts.
const FIELD_RECORDS=[
	"east_winch","five_aunt_sms","five_dead_line","five_plate","five_blueprint","five_bypass_indicator",
	"five_laundry_escape","five_fourth_drum","five_red_cord","five_hot_rice","five_cut_shadow","five_filament",
	"five_tv_baseline","five_wire_notice","five_radio_standby","five_correction","five_dawn_broadcast",
	"five_train_terminal","five_train_observed","morning_knock","morning_echo","morning_return",
	"morning_bowl","morning_stub","receipt","medic","meal"]
const CALL_FACTS=["exchange_carbon","exchange_101","five_repair_callback","five_aunt_callback","five_community_callback","five_courier_station","five_hospital_callback","five_group_callback","five_rear_detail","five_release_detail"]
func reset():
	inbox_filter="全部"; expanded_notice=""; entries.clear(); live_threads.clear(); seen.clear(); pending.clear(); primed=false; robot_online=false
	next_toast_at=0
	waiting=""; ring_event=""; ring_count=0; ring_next=0
	clear_toast()
func clear_toast():
	if toast_tween and toast_tween.is_valid(): toast_tween.kill()
	toast_tween=null; toast_fading=false
	if is_instance_valid(toast): toast.queue_free()
	toast=null; toast_until=0; toast_started=0
	toast_sender=""; toast_person=""; toast_page=""; toast_messages.clear(); toast_title=null; toast_preview=null; toast_skip=null

func reading_scene() -> bool:
	var c=services.c
	if urgent_scene(c.public): return true
	if c.panel.visible and c.modal_key=="handbook" and c.handbook.page=="tasks" and c.public.get("stage","")=="morning": return true
	if not c.actions.talking.is_empty(): return true
	var box=c.actions.textbox
	if is_instance_valid(box) and box.is_visible_in_tree() and not c.dialogue_audio.current.is_empty() and str(box.identity)==str(c.dialogue_audio.current.id): return true
	# Let the two matching voices play in the street. Leave unrelated
	# messages in the regular queue until the caption or its skip ends.
	if c.dialogue_audio.current.get("source_key","") in ["camp_survivor","camp_pursuer_1"]: return true
	if is_instance_valid(c.game.get("reception")) and c.game.reception.talking: return true
	return c.panel.visible and (c.modal_key!="handbook" or c.handbook.phone.reserves_header(c.handbook.page))

static func urgent_scene(view: Dictionary) -> bool:
	return Experience.foreground_scene(view)

func advance_pending():
	var c=services.c
	if is_instance_valid(toast) or pending.is_empty() or reading_scene() or Time.get_ticks_msec()<next_toast_at or c.phone_power.level()<=0 or c.phone_power.preference("quiet"): return
	var next=pending.pop_front()
	show_toast(next[0],next[1],next[2],next[3],str(next[4]) if next.size()>4 else "")

func skip_toast() -> bool:
	if not is_instance_valid(toast): return false
	# Dismiss only the preview, retaining unread entries and their full content.
	clear_toast()
	next_toast_at=Time.get_ticks_msec()+TOAST_GAP_MSEC
	advance_pending(); return true

func dialogue_started(entry: Dictionary):
	if not primed: return
	var c=services.c
	push("dialogue:"+str(entry.id),str(c.game.roster.get(int(entry.get("actor",1)),{}).get("name","队友"))+" 与 "+str(entry.speaker),str(entry.text),"dialogue",str(entry.speaker),false)
	# DialogueAudio invokes this only once the matching caption is on
	# screen. Its Backspace prompt owns this line, even in co-op. Keep
	# the full entry in the phone, never another preview of the caption.
	# Return a just-arrived SMS or evidence slip to the ordinary queue.
	if is_instance_valid(toast):
		if not toast_fading and toast_page!="dialogue" and not toast_messages.is_empty() and Time.get_ticks_msec()-toast_started<1200:
			pending.push_front([toast_person,toast_messages.back(),toast_page,toast_person,toast_sender])
		clear_toast()

static func skip_key(event: InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed or event.echo or event.ctrl_pressed or event.alt_pressed or event.meta_pressed: return false
	return (event.physical_keycode if event.physical_keycode else event.keycode)==KEY_BACKSPACE

func skip_preview_input(event: InputEvent) -> bool:
	# Facility previews own only the displayed card, never story dialogue.
	if not is_instance_valid(toast) or not toast.is_visible_in_tree() or toast_fading: return false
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
	if c.panel.visible and (c.modal_key=="pause" or (c.modal_key=="handbook" and c.handbook.page in ["setup","lock"])): return false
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
		toast=null; toast_tween=null; toast_fading=false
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
	if entries.size()>150: live_threads.erase(entries.pop_back().key)
	services.revision+=1
	if primed and banner and not c.phone_power.preference("quiet"):
		# Keep all receipts in history, but do not read obsolete balances
		# out over the shop (or ahead of the next resident's call).
		if page=="wallet":
			pending=pending.filter(func(row): return row[2]!="wallet")
			if toast_page=="wallet" and not toast_fading and is_instance_valid(toast):
				toast_sender=sender_key(person,identity)
				toast_messages=[body]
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
	waiting=""
	var f=c.public.get("five_day",{})
	var event=f.get("event","")
	if event!=ring_event: ring_count=0; ring_next=0; ring_event=event
	if event not in ["D1-04","D2-04"]: return
	if c.failure or c.paused or not c.game.pointer.focused or not c.active or c.life_view.sleeping: return
	if not c.phone_power.voice_online() or c.phone_power.preference("quiet") or c.phone_power.docked(): return
	var target="incoming" if event=="D1-04" else "call"
	if event=="D1-04" and f.get("world",{}).get("community_call",{}).get("phase","idle")!="idle": return
	if not c.State.FiveDay.tasks(c.public,"phone").any(func(task): return task.id==target): return
	# The receiver stays on the lock screen until the call is handled.
	# Only the first two audible rings should interrupt the room.
	waiting=event+"/"+target
	if ring_count>=2 or Time.get_ticks_msec()<ring_next: return
	c.game.sound.handset_ring()
	ring_count+=1; ring_next=Time.get_ticks_msec()+4700

func observe():
	var c=services.c; var d=c.public
	if primed: ring(c)
	var busy=urgent_scene(d)
	if busy or c.phone_power.preference("quiet"):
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
		var quiet=fact.has("registration") or key.begins_with("measure:") or key in CALL_FACTS or key.begins_with("rule:") or key.begins_with("five_evac_") or key in FIELD_RECORDS
		push("fact:"+key,"新证据 · "+str(fact.source),str(fact.text).left(90),"evidence",person,not reading and not quiet,identity)
	var home_visible=c.panel.visible and c.modal_key=="handbook" and c.handbook.page=="terminal"
	for key in d.get("cameras",{}):
		push("camera:"+key+":"+str(d.cameras[key].get("installed_at",0)),"新摄像头已安装",c.Layout.camera_label(key)+"已安装，打开「家庭」查看状态。","terminal","设备管家",not home_visible and d.get("five_day",{}).get("event","")!="D2-01")
	for row in d.get("phone_orders",[]):
		var status=str(row.get("status","claimed")); var id=str(row.get("id",hash(row)))
		push("order:"+id+":"+status,"新物品送达" if status in ["station","door"] else "配送进度",preload("res://scripts/campaign/item_catalog.gd").title(row.item)+" · "+c.Delivery.status(row),"messages","槐荫配送")
	var robot=d.get("spiderbot",{}); var destroyed=robot.get("destroyed",false)
	var first_pair=robot.get("paired",false) and not destroyed and not seen.has("robot:paired")
	if first_pair: push("robot:paired","机器狗已配对","打开「家庭」，点 SpiderBot 接入移动镜头。","spiderbot","设备管家",not home_visible)
	var online=not destroyed and robot.get("paired",false) and not robot.get("packed",true) and float(robot.get("battery",0))>0
	if online and not robot_online and not first_pair:
		push("robot:online:"+str(d.get("total_time",0)),"机器狗已就绪","移动镜头已上线，可查看画面或远程操控。","spiderbot","设备管家",not home_visible)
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
		# A numeric id can come back from JSON with ".0". Keep the old
		# notification, not a second receipt for the same payment.
		var key=Passbook.receipt_key(transaction)
		if seen.has(key) or seen.has(key+".0"): continue
		# The physical order already shows the price, including credit.
		# File this buyer's wallet entry without a second toast over the hands.
		var event=d.get("five_day",{})
		var sale=event.get("counter_sale",{})
		var at_till=event.get("event","")=="D4-02" and int(sale.get("buyer",0))==c.game.local_player.peer_id and sale.get("wallet_title","")==transaction.title
		push(key,"零钱收入" if int(transaction.delta)>0 else "零钱支出",Passbook.preview(transaction),"wallet","巨信钱包",not at_till,key)
	balance=c.social.cents()
	for index in d.get("dialogue_log",[]).size():
		var line=d.dialogue_log[index]
		# Task/activity history is retained, but never staged as an NPC message.
		# This also recognizes untyped task rows from older five-day saves.
		if five_day_route() and c.State.FiveDay.procedural_history(line): continue
		var actor=c.game.roster.get(int(line.get("actor",1)),{}).get("name","队友")
		# History can arrive several utterances ahead of the audible caption queue.
		# Once audible, that line has a single presentation in the scene.
		push("dialogue:"+str(line.get("id",index)),str(actor)+" 与 "+str(line.speaker),str(line.text),"dialogue",str(line.speaker),false)
	observe_sms(d.get("five_day",{}).get("messages",[]))
	# A fresh message can arrive in the very snapshot that starts a chase.
	# Keep it unread, not queued for a belated interruption on escape.
	if busy: pending.clear()
	if c.phone_power.level()<=0: clear_toast()
	if is_instance_valid(toast) and Time.get_ticks_msec()>toast_until: dismiss_toast()
	advance_pending()
	if dirty: dirty=false; save()
# Choose the lead of a conversation without changing its timeline. A
# voluntary run is delivered alongside, never instead of, the main request.
static func sms_previews(messages: Array) -> Dictionary:
	var leads={}
	for index in range(messages.size()-1,-1,-1):
		var note=messages[index]
		var sender=str(note.from)
		if leads.has(sender):
			var latest=leads[sender]
			if latest.get("message_id","") not in OPTIONAL_RIDES: continue
			if latest.get("day")!=note.get("day") or latest.get("time")!=note.get("time"): continue
		leads[sender]=note
	return leads

func store_sms(note: Dictionary,key: String,preview: bool):
	if seen.has(key): return
	var sender=str(note.from)
	push(key,"新短信 · "+sender,str(note.text),"messages",sender,preview,"npc:"+sender)
	var entry=entries.front()
	entry.day=int(note.get("day",entry.day))
	entry.time=str(note.get("time",entry.time))

func observe_sms(messages: Array):
	var announced={}
	for note in messages:
		var key=sms_key(note)
		if seen.has(key): continue
		var sender=str(note.from)
		var lead=not announced.has(sender) and note.get("message_id","") not in OPTIONAL_RIDES
		if lead: announced[sender]=true
		store_sms(note,key,lead and services.c.phone_power.level()>0)

# The three original 101 texts predate message IDs. Their live dictionary
# order differs from JSON's sorted order, so one read receipt used to become
# two notifications after reloading. Keep the already saved, sorted key.
func sms_key(item:Dictionary) -> String:
	if item.has("message_id") or not item.has("day") or not item.has("time"):
		return "npc-sms:"+str(hash(item))
	var day=int(item.day)
	var key="npc-sms:"+str(hash({"day":day,"from":item.from,"text":item.text,"time":item.time}))
	var old="npc-sms:"+str(hash({"from":item.from,"day":day,"time":item.time,"text":item.text}))
	if old==key or not seen.has(old): return key
	seen.erase(old)
	seen[key]=true
	var retained={}
	var duplicates=[]
	for i in entries.size():
		var row=entries[i]
		if row.key!=old and row.key!=key: continue
		if retained.is_empty():
			retained=row
			row.key=key
		else:
			retained.read=retained.read or row.read
			duplicates.append(i)
	duplicates.reverse()
	for i in duplicates: entries.remove_at(i)
	services.revision+=1
	dirty=true
	return key

func post_chat(entry: Dictionary,thread: String,preview: String,banner: bool):
	# A restored save can repeat the game clock and the sending peer's
	# sequence. Never attach its archived alert to a different chat.
	var base="sms:%s:%s:%s"%[entry.from,entry.get("nonce",0),entry.time]
	var key=base
	var suffix=seen.size()
	while seen.has(key):
		suffix+=1; key=base+":"+str(suffix)
	live_threads[key]=thread
	var title="队伍群聊 · " if thread=="team" else "新消息 · "
	push(key,title+str(entry.name),preview,"messages",str(entry.name),banner,thread)
	entries.front().time=str(entry.time)

func mark_thread_read(thread: String):
	services.unread.erase(thread)
	var changed=false
	for entry in entries:
		if not entry.read and live_threads.get(entry.key,"")==thread:
			entry.read=true
			changed=true
	if toast_page=="messages" and toast_sender==thread: dismiss_toast()
	pending=pending.filter(func(row): return row[2]!="messages" or row[4]!=thread)
	if changed: save(); services.revision+=1

func mark_npc_sms_read(messages: Array):
	var changed=false
	var senders={}
	for item in messages:
		senders["npc:"+str(item.from)]=true
		var key=sms_key(item)
		# Reconcile an already stored record before marking the displayed chat read.
		store_sms(item,key,false)
		for entry in entries:
			if str(entry.get("key",""))==key and not entry.get("read",false): entry.read=true; changed=true
	# The thread is already on screen. Withdraw only those invitations,
	# not another resident's message or a live dialogue caption.
	if toast_page=="messages" and senders.has(toast_sender): dismiss_toast()
	if not pending.is_empty():
		pending=pending.filter(func(row): return row[2]!="messages" or not senders.has(row[4]))
	if changed: save(); services.revision+=1
func read_transcript(fact: String):
	# Expanding one slip should not dismiss a different resident's call,
	# or read the other branch of the investigation for the player.
	var key="fact:"+fact
	if toast_page=="evidence" and toast_sender==key: clear_toast()
	if not pending.is_empty():
		pending=pending.filter(func(row): return row[2]!="evidence" or row.size()<5 or row[4]!=key)
	for entry in entries:
		if entry.key==key and not entry.read:
			entry.read=true; save(); services.revision+=1
			break

func read_receipt(row: Dictionary):
	var key=Passbook.receipt_key(row)
	if key.is_empty(): return
	for item in entries:
		if item.page=="wallet" and str(item.key).trim_suffix(".0")==key and not item.read and Passbook.matches(row,item.body):
			item.read=true; save(); services.revision+=1
			break
	if not pending.is_empty():
		pending=pending.filter(func(p): return p[2]!="wallet" or p.size()<5 or p[4]!=key)
	if toast_page=="wallet" and toast_sender==key: dismiss_toast()

func update_toast_copy():
	if not is_instance_valid(toast) or not is_instance_valid(toast_preview): return
	toast_title.text=toast_person+(" · %s 条"%toast_messages.size() if toast_messages.size()>1 else "")
	# Show the latest message; a burst must not turn the overlay into a chat log.
	var last=str(toast_messages.back())
	toast_preview.text=last if toast_page=="wallet" else last.replace("\n"," ").left(180)
	# Read the preview without racing the next banner. Longer threads
	# stay in the phone; never queue a whole paragraph over the sight.
	toast_until=Time.get_ticks_msec()+TOAST_MSEC+clampi(toast_preview.text.length()-17,0,31)*80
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
	var apps=c.handbook.phone.apps; toast_title=apps.text(header,toast_person,17)
	toast_title.autowrap_mode=TextServer.AUTOWRAP_OFF; toast_title.clip_text=true; toast_title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	toast_skip=Button.new(); toast_skip.name="SkipPhoneNotification"; toast_skip.tooltip_text="只收起这条预览，通知仍会保留。"
	toast_skip.add_theme_font_size_override("font_size",13); toast_skip.custom_minimum_size=Vector2(76,26); toast_skip.focus_mode=Control.FOCUS_NONE; header.add_child(toast_skip)
	toast_skip.pressed.connect(skip_toast)
	toast_preview=apps.text(content,"",16,apps.INK); toast_preview.max_lines_visible=3; toast_preview.clip_text=true; toast_preview.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS; toast_preview.custom_minimum_size.y=20
	toast_preview.resized.connect(fit_toast)
	var hint=apps.text(content,"",14,apps.MUTED); hint.name="OpenPhoneNotificationHint"; hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	Caps.watch(notification_keys)
	notification_keys()
	update_toast_copy()
	for child in toast.find_children("*","Control",true,false): child.mouse_filter=Control.MOUSE_FILTER_IGNORE
	toast_skip.mouse_filter=Control.MOUSE_FILTER_STOP
	toast.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and not toast_fading:
			open_toast())
	var animation=new_toast_tween(); animation.set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	animation.tween_property(toast,"modulate:a",1.0,ENTER_SECONDS)
	toast_started=Time.get_ticks_msec()
	c.game.sound.ui("notify",&"wallet" if page=="wallet" else &"")

func notification_keys():
	if not is_instance_valid(toast) or not is_instance_valid(toast_skip): return
	var hint=toast.find_child("OpenPhoneNotificationHint",true,false)
	if not hint: return
	hint.text=Caps.label("Tab")+"  打开"
	toast_skip.text="收起" if Caps.active else "退格  收起"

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
	# With clipping, omitting the interline advance makes Godot replace
	# the entire second line with an ellipsis even though its space is reserved.
	var height=lines*toast_preview.get_line_height()+(lines-1)*toast_preview.get_theme_constant("line_spacing")+2
	if not is_equal_approx(toast_preview.custom_minimum_size.y,height):
		toast_preview.custom_minimum_size.y=height; toast.reset_size()
func open_notification(page_key: String,person: String,identity: String="") -> bool:
	var c=services.c
	if c.actions.mandatory() or c.phone_power.level()<=0 or (c.panel.visible and c.modal_key=="pause"): return false
	var phone=c.handbook.phone
	if c.phone_power.docked() and not c.phone_power.can_pickup():
		c.message("手机在充电座上，请靠近后按 E 或 TAB 拿起。")
		return false
	if page_key=="messages":
		var apps=phone.apps
		var contact_key=identity if identity=="team" or identity.begins_with("peer:") or identity.begins_with("npc:") else str({"槐荫配送":"delivery","社区值守":"npc:社区值守"}.get(person,""))
		if not apps.contacts().any(func(item): return str(item.key)==contact_key): contact_key=""
		apps.contact=contact_key
		phone.juxin.return_tab="chat"; phone.juxin.return_offset=0
		phone.juxin.showing_code=false; phone.juxin.world_show=false; phone.juxin.unavailable_code=""; phone.juxin.transfer_peer=0
	if page_key=="wallet":
		var app=phone.juxin
		app.showing_code=false; app.world_show=false; app.unavailable_code=""; app.transfer_peer=0
		app.book.reset(identity)
		if c.panel.visible: app.c_scroll().scroll_vertical=0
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
	# Only the conversation on screen can mark a burst as read.
	if not thread.archive and item.page=="messages" and not thread.target.is_empty():
		expanded_notice=""
		open_notification("messages",str(item.person),thread.target)
		return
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
	var messages=services.c.public.get("five_day",{}).get("messages",[])
	var leads=sms_previews(messages)
	var known={}
	for note in messages: known[sms_key(note)]=true
	for item in entries:
		var key=Records.normalize(str(item.key))
		if five and key.begins_with("notice:"): continue
		var group=key
		var archive=false
		var shelter=false
		var target=key if item.page in ["evidence","dialogue"] else ""
		var title=str(item.title)
		if key.begins_with("sms:"):
			archive=not live_threads.has(item.key)
			target=key if archive else str(live_threads[item.key])
			group=target
			if target=="team": title="队伍群聊"
		if key.begins_with("npc-sms:"):
			title=str(item.person)
			archive=not known.has(key)
			target=key if archive else "npc:"+title
			group=target
		if item.page=="evidence":
			var source=key.trim_prefix("fact:")
			# The station and SAFE-07 share day 6. Follow the record desk, not the handset clock.
			shelter=Records.shelter_fact(source) or facts.get(source,{}).has("registration")
			title=Records.LABELS.get(source,title.trim_prefix("新证据 · "))
			archive=not facts.has(source)
		if item.page=="wallet":
			target=key
			var record=Passbook.find(services.c.social.own.get("ledger",[]),key)
			# A branch retry can reuse an id. Do not jump from an old local
			# receipt to a different purchase with the same serial.
			archive=record.is_empty() or not Passbook.matches(record,item.body)
		if item.page=="dialogue":
			title=Textbox.display_name(str(item.person))
			# After log eviction or a branch rewind the original alert may be
			# all that remains. Never open an unrelated line in its place.
			archive=not history.rows.has(key) or history.rows[key].entry.text!=item.body
			if not archive:
				var reel=history.rows[key].reel
				shelter=reel.day==0
				group=reel.ids[0]
				title=reel.title
		if not groups.has(group): groups[group]={"title":title,"target":target,"items":[],"archive":archive,"shelter":shelter}
		groups[group].items.append(item)
		if known.has(key) and leads.has(title): groups[group]["preview"]=leads[title]
	return groups.values()

func page(phone):
	var a=phone.apps; var root=a.c.panel_body
	var nav=a.row(root); nav.add_theme_constant_override("separation",6)
	var filters={"全部":"","未读":"","线索":"evidence","对话":"dialogue"}
	for title in filters:
		var b=a.action(nav,title,func():
			inbox_filter=title; expanded_notice=""
			phone.open("notifications",false)
			root.get_parent().set_deferred("scroll_vertical",0))
		b.custom_minimum_size.x=59
		b.add_theme_font_size_override("font_size",16)
		b.theme_type_variation=&"PhoneTab" if title==inbox_filter else &"PhoneQuiet"
		if title==inbox_filter: b.add_theme_color_override("font_color",a.ACCENT)
	var mark=a.action(nav,"全部已读",func():
		for item in entries: item.read=true
		services.unread.clear()
		pending=pending.filter(func(row): return row[2]!="messages")
		if toast_page=="messages": dismiss_toast()
		save(); services.revision+=1; phone.open("notifications",false))
	mark.name="MarkAllNotices"
	mark.custom_minimum_size.x=99; mark.disabled=unread()==0; mark.add_theme_font_size_override("font_size",16)
	var count=0
	for thread in inbox():
		var item=thread.items[0]
		var lead=thread.get("preview",{})
		var words=str(lead.get("text",item.body))
		var fresh=thread.items.any(func(entry):return not entry.read)
		if inbox_filter=="未读" and not fresh: continue
		if inbox_filter not in ["全部","未读"] and item.page!=filters[inbox_filter]: continue
		count+=1
		var unfolded=thread.archive and expanded_notice==thread.target
		var button=phone.button("",visit.bind(thread))
		button.icon=null; button.name="Notice"+str(count)
		button.custom_minimum_size.y=100; button.set_meta("target",thread.target)
		button.accessibility_name=thread.title+"  "+words
		button.tooltip_text=button.accessibility_name+("\n本机记录  " if lead.is_empty() else "\n短信时间  ")+str(lead.get("time",item.get("time","")))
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
		var day=int(lead.get("day",item.get("day",1)))
		var stamp="第 %d 天"%day
		if thread.archive: stamp="仅存通知"
		elif thread.shelter: stamp="SAFE-07"
		elif (str(item.key).begins_with("npc-sms:") or str(item.key).begins_with("sms:")) and day==int(a.c.public.get("day",1)):
			stamp=str(lead.get("time",item.get("time","")))
		if thread.items.size()>1: stamp=str(thread.items.size())+(" 条   " if item.page=="messages" else " 句   ")+stamp
		var date=a.text(top,stamp,14,a.MUTED)
		date.name="NoticeStamp"
		date.autowrap_mode=TextServer.AUTOWRAP_OFF; date.size_flags_horizontal=Control.SIZE_SHRINK_END
		var preview=a.text(body,words if item.page=="wallet" else words.replace("\n"," "),16,a.INK if fresh else a.MUTED)
		if unfolded:
			button.custom_minimum_size.y=70+ceilf(str(item.body).length()/16.)*26
		else:
			preview.max_lines_visible=2; preview.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		row.mouse_filter=Control.MOUSE_FILTER_IGNORE
		for node in row.find_children("*","Control",true,false): node.mouse_filter=Control.MOUSE_FILTER_IGNORE
	if count==0:
		var caption={"全部":"暂时没有通知","未读":"通知已全部读完"}.get(inbox_filter,"还没有"+inbox_filter+"记录")
		var empty=a.text(root,caption,17,a.MUTED)
		empty.custom_minimum_size.y=150
		empty.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		empty.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
