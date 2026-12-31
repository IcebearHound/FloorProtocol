extends RefCounted
const Passbook=preload("res://scripts/campaign/phone_passbook.gd")
const Records=preload("res://scripts/campaign/record_index.gd")
const Textbox=preload("res://scripts/dialogue/ev_textbox.gd")
const Banner=preload("res://scripts/campaign/phone_banner.gd")
const Receiver=preload("res://scripts/campaign/handset_call.gd")
const Experience=preload("res://scripts/campaign/five_day_experience.gd")
const Findings=preload("res://scripts/campaign/field_findings.gd")
const Lanes=preload("res://scripts/campaign/field_lanes.gd")
const OPTIONAL_RIDES=["D1-05/watch_light","D2-03/watch_power"]
# Only live errands expire. Personal notes, player chat, receipts and
# restored history don't share the lifetime of a direction to a counter.
const REQUEST_END={
	"D1-01/repair_reply":"admit", "D1-05/zhou_blackout":"flashlight",
	"D2-02/laundry":"ticket", "D2-03/community_power_forecast":"register",
	"D2-03/check_crew":"rollcall", "D2-03/crew_return":"isolate", "D2-04/zhou_fence":"isolate",
	"D3-01/transfer":"cargo", "D3-02/window":"visit_note", "D3-02/phone":"visit_line",
	"D4-02/checklist":"route", "D4-02/linen_return":"pickup", "D4-02/night_shift":"rest",
	"D4-02/split_line":"cameras", "D5-02/community_blue_folder":"folder"
}
const TOAST_MSEC=2800
const TOAST_GAP_MSEC=600
const ENTER_SECONDS=.21
const EXIT_SECONDS=.12
const RING_INTERVAL=4700
signal silence_ring
var services
var entries=[]
# A checkpoint can issue the same dialogue number or seal the other side
# of a reel. Each local receipt keeps its own text and read state.
var record_copies={}
# Session-scoped peer IDs must never reopen another player’s private chat after reconnecting.
var live_threads={}
var inbox_filter="全部"
var expanded_notice=""
var seen={}
var balance=0
var primed=false
var toast: Banner
var toast_until=0
var toast_started=0
var toast_tween: Tween
var toast_fading=false
var toast_sender=""
var toast_person=""
var toast_page=""
var toast_row=[]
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
var shelved=false
# Keep the record and its captured photograph, but let the voice give away
# the answer. A fact can be available before the corresponding audio starts.
const FIELD_RECORDS=[
	"east_winch","five_aunt_sms","five_dead_line","five_plate","five_blueprint","five_bypass_indicator",
	"five_dispatch_half","five_crew_return","five_find_guilan","five_factory_window","five_visit_line",
	"five_group_camera","five_injury_record",
	"five_laundry_escape","five_fourth_drum","five_red_cord","five_hot_rice","five_cut_shadow","five_filament",
	"five_tv_baseline","five_wire_notice","five_radio_standby","five_correction","five_dawn_broadcast",
	"five_train_terminal","five_train_observed","morning_knock","morning_echo","morning_return",
	"morning_bowl","morning_stub","receipt","medic","meal"]
const CALL_FACTS=["exchange_carbon","exchange_101","five_repair_callback","five_aunt_callback","five_community_callback","five_courier_station","five_hospital_callback","five_group_callback","five_rear_detail","five_release_detail"]
func reset():
	inbox_filter="全部"; expanded_notice=""; entries.clear(); live_threads.clear(); seen.clear(); pending.clear(); primed=false; robot_online=false
	record_copies.clear()
	next_toast_at=0
	waiting=""; ring_event=""; ring_count=0; ring_next=0; shelved=false
	clear_toast()
func clear_toast():
	if toast_page in ["call","voicemail"]: silence_ring.emit()
	if toast_tween and toast_tween.is_valid(): toast_tween.kill()
	toast_tween=null; toast_fading=false
	if is_instance_valid(toast): toast.hide(); toast.queue_free()
	toast=null; toast_until=0; toast_started=0
	toast_sender=""; toast_person=""; toast_page=""; toast_row=[]; toast_preview=null; toast_skip=null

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

# The optional sixth column lives only in the presentation queue, never
# in the notification album, the SMS dictionary or its read-receipt key.
static func request_id(row: Array) -> String:
	return str(row[5]) if row.size()>5 else ""

static func relevant(row: Array,f: Dictionary) -> bool:
	var id=request_id(row)
	if not REQUEST_END.has(id): return true
	var event=id.get_slice("/",0)
	if id=="D3-01/transfer":
		# The nurse makes this request at the door, not at the hospital.
		if f.get("event","")=="D3-01": return true
		event="D3-02"
	if f.get("event","")!=event or f.get("done",{}).has(REQUEST_END[id]): return false
	if id=="D2-03/check_crew": return preload("res://scripts/campaign/forecourt_shift.gd").calling(f)
	return true

func advance_pending():
	var c=services.c
	var f=c.public.get("five_day",{})
	if is_instance_valid(toast) and not relevant(toast_row,f): dismiss_toast()
	# A banner hides the direction finder. Keep unread previews queued
	# until the owner retrieves the phone instead of masking Tab's result.
	if c.phone_power.dropped():
		interrupt_preview(true)
		return
	if is_instance_valid(toast) or pending.is_empty() or reading_scene() or Time.get_ticks_msec()<next_toast_at or c.phone_power.level()<=0 or c.phone_power.preference("quiet"): return
	if Lanes.hold_post(c): return
	while not pending.is_empty():
		var next=pending.pop_front()
		if not relevant(next,f): continue
		show_toast(next[0],next[1],next[2],next[3],str(next[4]) if next.size()>4 else "",request_id(next))
		break

func skip_toast() -> bool:
	if not is_instance_valid(toast): return false
	# Dismiss only the preview, retaining unread entries and their full content.
	if toast_page=="call": shelved=true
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
	interrupt_preview(Time.get_ticks_msec()-toast_started<1200)

func interrupt_preview(resume: bool):
	if not is_instance_valid(toast): return
	# Preserve the original thread/receipt key and unabridged sender.
	# A live receiver is rebuilt from the story, never replayed by the queue.
	if resume and not toast_fading and toast_page not in ["call","voicemail","dialogue"]:
		pending.push_front(toast_row)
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
	# The kit and the dropped-phone locator both own Tab before the banner.
	if c.phone_power.dropped() or c.phone_power.away_from_dock(): return false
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
	var destination=toast_page
	if toast_page=="call":
		# Home owns the real E/receiver action on both days. A glance or
		# a PIN challenge must never answer a call on the player's behalf.
		if incoming_call(services.c)!=toast_sender: clear_toast(); return false
		destination="home"
	elif toast_page=="voicemail": destination="dialogue"
	if not open_notification(destination,toast_person,toast_sender): return false
	dismiss_toast(); return true

func new_toast_tween() -> Tween:
	if toast_tween and toast_tween.is_valid(): toast_tween.kill()
	toast_tween=toast.create_tween().bind_node(toast)
	toast_tween.set_ignore_time_scale(true); toast_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	return toast_tween
func dismiss_toast():
	if not is_instance_valid(toast) or toast_fading: return
	if toast_page=="call": shelved=true
	if toast_page in ["call","voicemail"]: silence_ring.emit()
	toast_fading=true; toast.mouse_filter=Control.MOUSE_FILTER_IGNORE
	if is_instance_valid(toast_skip): toast_skip.disabled=true
	var banner=toast; var animation=new_toast_tween()
	animation.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	animation.tween_property(banner,"modulate:a",0.0,EXIT_SECONDS)
	animation.parallel().tween_property(banner,"position:y",banner.position.y-8.,EXIT_SECONDS)
	animation.tween_callback(func():
		if toast!=banner: return
		toast_tween=null; clear_toast()
		next_toast_at=Time.get_ticks_msec()+TOAST_GAP_MSEC
	)
func sender_key(person: String,identity: String="") -> String:
	return identity if not identity.is_empty() else person.get_slice(" · ",0).strip_edges()

static func record_slot(key: String) -> String:
	if key.begins_with("dialogue:"): return Records.normalize(key.get_slice("#",0))
	if key.begins_with("fact:line_") and preload("res://scripts/campaign/night_line.gd").ROLLS.has(key.get_slice("#",0).trim_prefix("fact:line_")):
		return key.get_slice("#",0)
	return ""

func record_key(slot: String,person: String,body: String) -> String:
	if record_copies.has(slot):
		for item in record_copies[slot]:
			if item.person==person and item.body==body: return item.key
	# The two tape sides have durable IDs even after the 150-row inbox
	# evicts an old preview. Their link to the archive remains unsuffixed.
	if slot.begins_with("fact:line_") and person.right(1) in ["A","B"]:
		if not seen.has(slot) or seen.has(slot+"#A") or seen.has(slot+"#B"):
			return slot+"#"+person.right(1)
	if not record_copies.has(slot): return slot
	var suffix=seen.size()
	while seen.has(slot+"#"+str(suffix)): suffix+=1
	return slot+"#"+str(suffix)

func index_record(item: Dictionary):
	var slot=record_slot(str(item.key))
	if slot.is_empty(): return
	if item.key==slot and slot.begins_with("fact:line_") and str(item.person).right(1) in ["A","B"]:
		seen[slot+"#"+str(item.person).right(1)]=true
	if str(item.key).ends_with(".0"): seen[slot]=true; seen[item.key]=true
	if not record_copies.has(slot): record_copies[slot]=[]
	record_copies[slot].append(item)

func push(key: String,title: String,body: String,page: String,person: String="社区值守",banner: bool=true,identity: String="",request: String=""):
	var slot=record_slot(key)
	if not slot.is_empty(): key=record_key(slot,person,body)
	if seen.has(key): return
	seen[key]=true; serial+=1
	var c=services.c
	entries.push_front({"key":key,"title":title,"body":body,"page":page,"person":person,"read":false,"day":c.public.get("day",1),"time":Time.get_time_string_from_system().left(5)})
	index_record(entries.front())
	if entries.size()>150:
		var expired=entries.pop_back()
		live_threads.erase(expired.key)
		var old_slot=record_slot(expired.key)
		if record_copies.has(old_slot):
			record_copies[old_slot].erase(expired)
			if record_copies[old_slot].is_empty(): record_copies.erase(old_slot)
	services.revision+=1
	if primed and banner and not c.phone_power.preference("quiet"):
		# Keep all receipts in history, but do not read obsolete balances
		# out over the shop (or ahead of the next resident's call).
		if page=="wallet":
			pending=pending.filter(func(row): return row[2]!="wallet")
			if toast_page=="wallet" and not toast_fading and is_instance_valid(toast):
				toast_sender=sender_key(person,identity)
				toast_row=[title,body,page,person,identity]
				update_toast_copy()
				dirty=true
				return
		# One knock per conversation. New authored SMS replace only the
		# same NPC's queued preview, never the open card, chat log or a peer.
		if page=="messages" and identity.begins_with("npc:") and not request.is_empty():
			pending=pending.filter(func(row): return request_id(row).is_empty() or row[4]!=identity)
		pending.append([title,body,page,person,identity,request])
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
func restore_entries(data):
	if not data is Dictionary or not data.get("entries") is Array or not data.get("seen") is Dictionary: return
	entries=data.entries; seen=data.seen
	record_copies.clear()
	for item in entries: index_record(item)

func init():
	var path=services.album+"/notifications.json"
	if FileAccess.file_exists(path):
		restore_entries(JSON.parse_string(FileAccess.get_file_as_string(path)))
	balance=services.c.social.cents()
	observe(); primed=true
func incoming_call(c) -> String:
	var f=c.public.get("five_day",{})
	var event=f.get("event","")
	if event not in ["D1-04","D2-04"]: return ""
	var target="incoming" if event=="D1-04" else "call"
	if event=="D1-04" and f.get("world",{}).get("community_call",{}).get("phase","idle")!="idle": return ""
	if not c.State.FiveDay.tasks(c.public,"phone").any(func(task): return task.id==target): return ""
	return event+"/"+target

func alerts_enabled(c) -> bool:
	if not c.active or c.failure or c.paused or c.life_view.sleeping or not c.game.pointer.focused: return false
	if c.game.campaign_loading.busy or c.game.campaign_loading.foreground_claimed: return false
	return c.phone_power.carried() and c.phone_power.voice_online() and not c.phone_power.preference("quiet")

func ring(c):
	var incoming=incoming_call(c)
	if incoming!=ring_event:
		if toast_page=="call": clear_toast()
		ring_event=incoming; ring_count=0; ring_next=0; shelved=false
	waiting=incoming if not incoming.is_empty() and alerts_enabled(c) else ""
	if toast_page=="voicemail" and not alerts_enabled(c): clear_toast()
	if waiting.is_empty() or shelved or reading_scene() or not c.ui.visible or (c.panel.visible and c.handbook.page in ["setup","lock"]):
		if toast_page=="call" and not toast_fading: clear_toast()
		return
	if toast_page!="call":
		interrupt_preview(true)
		var contact=Receiver.CONTACTS[waiting]
		show_toast(contact[0],contact[1],"call",contact[0],waiting)
	# Two rings, one card. After it recedes, the physical lock screen and
	# the receiver on Home still show the call until somebody answers.
	if ring_count>=2 or Time.get_ticks_msec()<ring_next: return
	ring_count+=1; ring_next=Time.get_ticks_msec()+RING_INTERVAL
	ring_pulse()

func ring_pulse():
	var game=services.c.game
	toast.pulse()
	silence_ring.emit()
	game.sound.handset_ring(silence_ring)
	if is_instance_valid(game.local_player): game.local_player.set_meta(&"phone_ring_ms",Time.get_ticks_msec())

func vibration() -> float:
	return toast.vibration if is_instance_valid(toast) and not toast_fading else 0.

static func teammate(row: Array) -> bool:
	return row.size()>4 and row[2]=="messages" and (row[4]=="team" or str(row[4]).begins_with("peer:"))

func observe():
	var c=services.c; var d=c.public
	if primed: ring(c)
	var busy=urgent_scene(d)
	var quiet_phone=c.phone_power.preference("quiet")
	if quiet_phone:
		pending.clear()
		dismiss_toast()
	elif is_instance_valid(toast) and not toast_fading and toast_page not in ["call","voicemail"] and (busy or Lanes.hold_post(c)):
		# A new line may arrive between two voice ticks. Never replay old
		# receipts after a chase, but keep the other player's message.
		interrupt_preview(teammate(toast_row) or (not busy and Time.get_ticks_msec()-toast_started<1200))
		next_toast_at=Time.get_ticks_msec()+TOAST_GAP_MSEC
	if d.get("stage","")=="home" and d.get("five_day",{}).get("event","")=="D4-02":
		push("daylight:4:"+str(d.get("seed",0)),"做足准备","今晚的清单到了。先看看哪条路还能走。","tasks","邻里互助",true,"","D4-02/checklist")
	if d.get("five_day",{}).get("event","")=="E-01":
		var bedside=d.five_day.get("world",{}).get("medical_care",{})
		var shift=bedside.get("rotation",{})
		if bedside.get("rested",false) and shift.get("finished",false) and shift.get("line_waiting",false):
			push("night-line:"+str(d.get("seed",0)),"07 回线 · 夏禾","天亮了，夏禾的线路已断开。","tasks","卫生间收音机")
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
		# FieldStamp owns the observation. In particular the licence plates
		# at bay 03 must be seen before the archive explains the procession.
		var quiet=Findings.FACTS.has(key) or fact.has("registration") or key.begins_with("measure:") or key in CALL_FACTS or key.begins_with("rule:") or key.begins_with("five_evac_") or key in FIELD_RECORDS
		push("fact:"+key,"新证据 · "+str(fact.source),str(fact.text),"evidence",person,not reading and not quiet,identity)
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
		var key="dialogue:"+str(line.get("id",index))
		var previous=serial
		push(key,str(actor)+" 与 "+str(line.speaker),str(line.text),"dialogue",str(line.speaker),false)
		# The pizzeria leaves a recorded invitation, not an answerable task.
		# Offer the saved message once, never when restoring the log.
		if primed and serial!=previous and d.get("five_day",{}).get("event","")=="D3-03" and line.speaker==c.five_day.pizza.CALLER and alerts_enabled(c):
			interrupt_preview(true)
			pending.push_front(["电话留言",str(line.text),"voicemail",str(line.speaker),key])
	observe_sms(d.get("five_day",{}).get("messages",[]))
	# Retire stale story previews without reading them. Peer requests
	# still have a recipient waiting for a reply after the chase.
	if busy and not pending.is_empty(): pending=pending.filter(teammate)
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

# An authored line break ends the first complete thought. Don't split a
# name, receipt number, peer message or one of the original three 101 texts.
static func sms_glance(words: String) -> String:
	return words.get_slice("\n",0)

func store_sms(note: Dictionary,key: String,preview: bool):
	if seen.has(key): return
	var sender=str(note.from)
	push(key,"新短信 · "+sender,str(note.text),"messages",sender,preview,"npc:"+sender,str(note.get("message_id","")))
	var entry=entries.front()
	entry.day=int(note.get("day",entry.day))
	entry.time=str(note.get("time",entry.time))

func observe_sms(messages: Array):
	var announced={}
	for note in messages:
		var key=sms_key(note)
		if seen.has(key): continue
		var sender=str(note.from)
		var id=str(note.get("message_id",""))
		# Unnumbered 101 messages arrive together: start with the request,
		# not the code. Numbered stories update the single queued preview.
		var lead=id not in OPTIONAL_RIDES and (not announced.has(sender) or not id.is_empty())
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
	if record_copies.has(key):
		var current=services.facts().get(fact,{})
		if current.is_empty(): return
		key=record_key(key,str(current.source),str(current.text))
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
	var title=str(toast_row[0])
	var body=str(toast_row[1])
	var headline=toast_person if toast_page in ["messages","call","voicemail","dialogue"] else title
	if toast_page=="evidence": headline=title.trim_prefix("新证据 · ")
	if toast_person=="槐荫配送": headline=title
	toast.title.text=headline
	if body.is_empty(): toast_preview.text=title
	elif toast_page=="wallet": toast_preview.text=body
	elif toast_page=="messages" and toast_sender.begins_with("npc:"): toast_preview.text=sms_glance(body)
	else: toast_preview.text=body.replace("\n"," ").left(180)
	var duration=TOAST_MSEC+clampi(toast_preview.text.length()-17,0,31)*80
	toast_until=Time.get_ticks_msec()+(RING_INTERVAL*2 if toast_page=="call" else duration)
	toast.fit_preview.call_deferred()
	toast.reset_size.call_deferred()
	toast.tooltip_text=headline+"\n"+body
	toast.accessibility_name=toast.tooltip_text

func show_toast(title: String,body: String,page: String,person: String,identity: String="",request: String=""):
	var c=services.c
	if c.phone_power.level()<=0 or c.phone_power.preference("quiet"): return
	if is_instance_valid(toast):
		pending.append([title,body,page,person,identity,request]); return
	var voice=page in ["call","voicemail"]
	if voice and not alerts_enabled(c): return
	toast_row=[title,body,page,person,identity,request]
	toast_sender=sender_key(person,identity); toast_person=Textbox.display_name(person.get_slice(" · ",0).strip_edges()); toast_page=page
	toast=Banner.new()
	var app="phone" if voice else source_app(page,person)
	toast.build(c.handbook.phone,app,toast_person,identity,page=="call")
	toast_preview=toast.preview; toast_skip=toast.skip
	toast_skip.pressed.connect(skip_toast)
	var finder=c.handbook.phone.camera_app.finder
	var host=finder.get_parent() if is_instance_valid(finder) else c.panel.get_parent()
	host.add_child(toast)
	toast.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	toast.grow_horizontal=Control.GROW_DIRECTION_BEGIN; toast.grow_vertical=Control.GROW_DIRECTION_END
	place_banner(host)
	toast_started=Time.get_ticks_msec()
	update_toast_copy()
	toast.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and not toast_fading:
			open_toast())
	var animation=new_toast_tween(); animation.set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	toast.modulate.a=0
	animation.tween_property(toast,"modulate:a",1.0,ENTER_SECONDS)
	animation.tween_property(toast,"position:y",toast.position.y,ENTER_SECONDS).from(toast.position.y-14.)
	if page=="voicemail": ring_pulse()
	elif not voice: c.game.sound.ui("notify",&"wallet" if page=="wallet" else &"")

func facility_toast_layout() -> bool:
	var g=services.c.game
	return is_instance_valid(g.guidance) and g.guidance.campaign_facility()

func place_banner(host: Control):
	if not is_instance_valid(toast): return
	if toast.get_parent()!=host: toast.reparent(host,false)
	if not host.resized.is_connected(layout_toast): host.resized.connect(layout_toast)
	layout_toast()

func layout_toast():
	if not is_instance_valid(toast): return
	var parent=toast.get_parent()
	var width=minf(380,maxf(200,parent.size.x-32))
	toast.custom_minimum_size=Vector2(width,0)
	# The base HUD clock and emergency row extend through logical y98.
	var top=16.0
	if parent!=services.c.panel.get_parent():
		top=88. # Below the viewfinder's status and close button.
	elif facility_toast_layout():
		var hud_scale_y=parent.get_viewport_rect().size.y/services.c.game.hud.canvas.size.y
		top=106.0*maxf(1.0,hud_scale_y)
	toast.offset_right=-16; toast.offset_left=-16-width; toast.offset_top=top; toast.offset_bottom=top
	toast.reset_size()

func open_notification(page_key: String,person: String,identity: String="") -> bool:
	var c=services.c
	if c.actions.mandatory() or c.phone_power.level()<=0 or (c.panel.visible and c.modal_key=="pause"): return false
	var phone=c.handbook.phone
	if c.phone_power.dropped(): return false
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
	if page_key=="messages": return "juxin"
	return {"wallet":"juxin","spiderbot":"terminal","dialogue":"juxin","evidence":"records"}.get(page_key,page_key if page_key in services.c.handbook.phone.app_icons else "notifications")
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
		var slot=record_slot(str(item.key))
		var key=slot if not slot.is_empty() else Records.normalize(str(item.key))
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
			if not archive and not slot.is_empty():
				archive=facts[source].source!=item.person or facts[source].text!=item.body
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
			archive=not history.rows.has(key) or history.rows[key].entry.text!=item.body or history.rows[key].entry.speaker!=item.person
			if not archive:
				var reel=history.rows[key].reel
				shelter=reel.day==0
				group=reel.ids[0]
				title=reel.title
		if archive and not slot.is_empty():
			# A stale first sentence must not absorb the active reel's later replies.
			target="archive:"+str(item.key)
			group=target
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
		var summary=words if unfolded or item.page=="wallet" else words.replace("\n"," ")
		if not lead.is_empty(): summary=sms_glance(words)
		var preview=a.text(body,summary,16,a.INK if fresh else a.MUTED)
		if unfolded:
			var lines=0
			for part in words.split("\n"): lines+=maxi(1,ceili(part.length()/16.))
			button.custom_minimum_size.y=70+lines*26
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
