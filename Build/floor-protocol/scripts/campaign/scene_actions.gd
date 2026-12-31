extends RefCounted
const FieldInput=preload("res://scripts/field_mouse.gd")
## Primary actions stay on E. More than one alternate uses the existing field panel.
const Water=preload("res://scripts/campaign/dispenser_meter.gd")
const CounterCards=preload("res://scripts/campaign/service_counter_cards.gd")
const FUEL_DIRECTIONS="fuel_counter_directions:"
const LATCH_NOTICE="visitor_latch:"
const Windows=preload("res://scripts/campaign/clinic_windows.gd")
const WINDOW_QUESTIONS={
	Windows.FEE:"02 窗 · 查余额和药价",
	Windows.DRAW:"04 窗 · 询问采血排队",
	Windows.LAB:"05 窗 · 询问检验和建档"
}
const KEYS=[KEY_E,MOUSE_BUTTON_LEFT]
const NAMES=["E","左键"]
var c
var gathering=false
var options=[]
var descriptions=[]
var talking=""
var counter_answers=[]
var speaker: Label
var subtitle: RichTextLabel
var textbox
var dialogue_actor: Node3D
var hidden_nameplates=[]
const DialogueActor=preload("res://scripts/dialogue/dialogue_actor.gd")
const DoorTalk=preload("res://scripts/campaign/door_conversation.gd")
const CabinetPolicy=preload("res://scripts/campaign/cabinet_policy.gd")
var camera: Camera3D
var lens: Control
var observation_hint: Control
var evidence_focus: Control
var transcript_until=0
var invitation_call_caption_layout={}
var handset_caption_layer={}
var receipt_caption_layout={}
var receipt_caption_retained=false
var latch_reach=-1
func mandatory() -> bool:
	if talking.is_empty(): return false
	return c.targets.has(talking) and c.targets[talking].get_meta("mandatory_dialogue",false)

var cached_key=""
var cached_revision=-1
var cache_time=-1

func setup(chapter,screen: Control):
	c=chapter
	textbox=preload("res://scripts/campaign/handset_caption.gd").new(); textbox.name="EvMeshProCampaign"
	textbox.silent=true; textbox.voiced=false; textbox.field_subtitles=true
	textbox.position=Vector2(200,575); textbox.size=Vector2(1040,0); textbox.bottom_limit=865; screen.add_child(textbox)
	textbox.listen_to(c.game)
	speaker=textbox.speaker; subtitle=textbox.body; textbox.hide()
	textbox.enable_choices(); textbox.choices.confirmed.connect(submit_choice)
	lens=preload("res://scripts/campaign/door_lens.gd").new()
	screen.add_child(lens); screen.move_child(lens,c.panel.get_index())
	observation_hint=preload("res://scripts/campaign/observation_hint.gd").new(chapter)
	screen.add_child(observation_hint); screen.move_child(observation_hint,c.panel.get_index())
	lens.phone_requested.connect(func():
		if lens.visible and c.Layout.base_key(talking)=="visitor" and not mandatory():
			finish(); c.handbook.open())
	evidence_focus=preload("res://scripts/campaign/safe07_evidence_focus.gd").new()
	screen.add_child(evidence_focus); screen.move_child(evidence_focus,c.panel.get_index())
	screen.move_child(textbox,c.panel.get_index())
	screen.move_child(textbox.choices,c.panel.get_index())

func conversation(key: String) -> bool:
	if key in Windows.INQUIRIES: return Windows.outpatient(c.public)
	if c.safe07.enabled() and key in ["register","medical","meal","alarm"]:
		return c.public.stage=="morning" and (key=="meal" or (key=="alarm" and not c.public.has("safe07_dispatch")))
	if c.five_day.enabled() and c.five_day.conversation(key): return true
	key=c.Layout.base_key(key)
	if c.State.Civic.SALES.has(key) or c.State.Civic.JOBS.values().any(func(j):return j.giver==key): return true
	return key.begins_with("neighbor_") or key in ["pet_keeper","phone","records","parcel_desk","register","medical","meal","alarm","visitor","vent"]

func collect(key: String,force: bool=false) -> Array:
	var revision=int(c.public.get("revision",0)); var time=int(c.public.get("clock",0))
	if not force and key!=c.State.Civic.Archive.DESK and key==cached_key and revision==cached_revision and time==cache_time: return options
	cached_key=key; cached_revision=revision; cache_time=time; options=[]; descriptions=[]
	if key.is_empty(): return options
	gathering=true
	if c.five_day.enabled() and c.five_day.conversation(key): c.five_day.dialogue_options(key)
	else: c.build_content(key)
	gathering=false
	return options

func add(text: String,action: String,value: String,station: String):
	if action=="close" or action=="civic_info" and value in counter_answers:return
	var physical=preload("res://scripts/campaign/physical_items.gd")
	if action=="five_act" and (physical.GRANTS.has(value) or physical.REQUIRED.has(value)): return
	if action in ["job_work","radio","help"]: return
	if action=="civic_visit" and station not in c.State.Civic.SALES:
		# These counters offer their work in conversation in the five-day street.
		if station not in ["civic_park",c.State.Civic.Archive.KEEP] or not c.five_day.enabled() or not c.State.Civic.open(c.public): return
	if action=="job_visit" and not c.five_day.enabled(): return
	var row={"text":text,"action":action,"value":value,"station":station if not station.is_empty() else cached_key}
	if action=="civic_visit": row["request_value"]=c.State.Civic.visit_request(c.public,value)
	options.append(row)

static func has_shortcut(text: String,shortcut: String) -> bool:
	var regex=RegEx.new(); regex.compile("\\[([^]]+)\\]")
	for match in regex.search_all(text):
		for key in match.get_string(1).split("/"):
			if key.strip_edges().trim_prefix("按住 ").strip_edges()==shortcut: return true
	return false

# The secondary action remains a nearby shortcut when there is someone to answer. Otherwise
# only advertise the lens when looking at the closed door, not at the room.
func offer_peephole(key: String,for_hint=false) -> bool:
	if not c.near_peephole(): return false
	if not c.five_day.enabled(): return true
	if c.public.flags.get("home_door_open",false): return false
	# During a visit the lens is deliberately forgiving, even when retreating.
	# Do not print a door command over unrelated furniture behind us.
	if (not for_hint or key in ["home_door","visitor"]) and not c.five_day.visitor_gate(c.public,"home_door").is_empty(): return true
	var eye=c.game.local_player.camera
	if -eye.global_basis.z.y<-.68: return false
	if key=="home_door": return true
	if not key.is_empty(): return false
	return -eye.global_basis.z.dot(eye.global_position.direction_to(c.targets.visitor.global_position))>.94

# The secondary action points left only while the counter has a pending job. Registered and
# collected replies are status receipts, not directions to that window.
func fuel_notice_kind() -> String:
	if CounterCards.on_shift(c):
		var pending=c.State.FiveDay.available_rows(c.public,"fuel_counter")
		if not pending.is_empty(): return FUEL_DIRECTIONS+pending[0].id
	return "activity"

func refresh_fuel_directions(aimed: bool=false):
	if not c.notice_kind.begins_with(FUEL_DIRECTIONS): return
	if c.notice_time>0. and c.notice_kind==fuel_notice_kind():
		# A ray through the wrong side or a tray still in motion isn't an offer.
		if not aimed or c.game.ui_block or c.paused or c.failure or not c.game.pointer.gameplay(): return
		var p=c.game.local_player
		if not is_instance_valid(p) or p.downed or p.captured or p.hidden or p.traversing: return
		var fuel=c.five_day.fuel
		if not fuel.drawer or not fuel.counter_hint(p,c.public.five_day.done.has("isolate")).is_empty(): return
	c.notice.text=""; c.notice_time=0.; c.notice_kind=""

# A turn or an equipment swap isn't another operation. Only a new local
# reach at a different fitting or loose object supersedes this reply.
func refresh_latch_notice():
	if c.notice_time<=0. or not c.notice_kind.begins_with(LATCH_NOTICE): return
	var p=c.game.local_player
	if not is_instance_valid(p): return
	var reach=p.arm_motion.contact
	if reach.age<0. or reach.epoch!=c.session_clock_epoch or reach.started==latch_reach or not is_instance_valid(reach.part): return
	var door=c.door_pivot(c.notice_kind.trim_prefix(LATCH_NOTICE))
	if not is_instance_valid(door) or door==reach.part or door.is_ancestor_of(reach.part): return
	c.notice.text=""; c.notice_time=0.; c.notice_kind=""

func refresh_pickup_directions():
	if c.notice_kind!=CounterCards.PICKUP_DIRECTIONS or not CounterCards.awaiting_101(c): return
	if c.notice_time<=0. or c.notice.text.is_empty(): return
	if c.game.ui_block or c.paused or c.failure or not c.game.pointer.gameplay(): return
	# The desk is also a conversation target before the SMS. Retire the secondary
	# directions only when E can check the code on the sheet or the carton.
	var slip="短信取件码 %s · 请核对 101 面单"%c.public.five_day.codes.parcel
	if c.notice.text==slip: return
	var w=c.five_day
	if w.interaction.primary("parcel_desk").get("id","")!="parcel": return
	var physical=preload("res://scripts/campaign/physical_items.gd")
	var p=c.game.local_player
	if not physical.aimed(p,w.action_target("parcel_desk")) or physical.give_target(c,p)>0: return
	# Same deadline and pickup tag: no second chime, and collection by
	# either player retires the slip along with the reader.
	c.notice.text=slip

func context_hints(key: String) -> String:
	if key=="five_fuel_counter": refresh_fuel_directions(true)
	elif key=="parcel_desk": refresh_pickup_directions()
	if c.public.stage=="intake" and c.safe07.enabled():
		var id=c.game.multiplayer.get_unique_id()
		var activity=c.public.safe07.get("activities",{}).get(str(id),{})
		if not activity.is_empty() or key=="meal" and c.safe07.live_row(id).get("meal_taken",false): return ""
	var text=hints(key) if c.targets.has(key) else ""
	# The aimed interaction owns its keys; nearby peephole is only a fallback.
	if not has_shortcut(text,"左键") and not is_instance_valid(c.wardrobe.cabinets.rig(key)) and offer_peephole(key,true):
		text+=("\n" if not text.is_empty() else "")+"[ 左键 ] 看猫眼"
	return text

# Only the affected binding is dimmed. Secondary actions (e.g. the
# peephole or listening to the wired speaker) can still be usable.
func unavailable_key(key: String) -> String:
	if c.home_lighting.operable(key) and not c.home_lighting.powered(c.public): return "E"
	if key.begins_with("charger_") and not c.phone_power.dock_refusal(c.public,c.game.local_player.peer_id,key).is_empty(): return "E"
	if key.begins_with("arc_") and not c.rides.ready(): return "E"
	if key=="five_wired_speaker" and c.phone_power.level()<=0: return "左键"
	if key=="five_lower_stock" and c.five_day.preparation.reserve.deposit_blocked(): return "E"
	if c.furniture.bed_blocked(key): return "E"
	return ""

func hints(key: String) -> String:
	if key in [CounterCards.SPARES,CounterCards.SHIPPING]: return CounterCards.hint(c,key)
	if key.begins_with("arc_"): return preload("res://scripts/campaign/arc_showroom.gd").hint(c,key)
	var safe_hint=c.safe07.hint(key)
	# A completed intake counter already shows its own stamped display.
	# Do not resurrect the legacy interaction on top of the returned slip.
	if not safe_hint.is_empty() or (c.public.get("stage","")=="intake" and key in ["register","medical","meal","safe_meal_table"]): return safe_hint
	if key.begins_with("charger_"): return c.phone_power.dock_hint(key)
	var light_hint=c.home_lighting.hint(key)
	if not light_hint.is_empty(): return light_hint
	var furniture_hint=c.furniture.hint(key)
	if not furniture_hint.is_empty(): return furniture_hint
	if key.begins_with("water_") and c.Layout.active(c):
		return Water.offer(c,key).hint
	var cabinet=c.wardrobe.cabinets.rig(key)
	if is_instance_valid(cabinet):
		CabinetPolicy.apply(cabinet)
		if c.Layout.base_key(key)=="bath_storage": return "[ E ] 打开应急物资箱"
		if cabinet.can_hide and c.five_day.enabled() and c.Household.carrying(c.public,c.game.multiplayer.get_unique_id()):
			return "[ G ] 放下包裹"
		return "[ E ] 进入躲藏" if cabinet.can_hide else "[ E ] 储物" if CabinetPolicy.storage(key) else "[ E ] 检修柜" if CabinetPolicy.network(key) else ""
	if key.begins_with("access_"): return c.access.hint(key)
	var station=key; key=c.Layout.base_key(key)
	if key=="duty_partition":
		return "[ E ] 敲门" if is_instance_valid(c.elevator.landing_door) and c.elevator.landing_door.reachable(c,c.game.local_player) else ""
	if key=="lift_control": return "[ E ] 选择楼层"
	if key=="records" and talking.is_empty(): return "[ E ] 与保安核对登记"
	if key=="bath_window":
		match c.spiderbot.window_action(station):
			"open": return "[ E ] 开窗"
			"close": return "[ E ] 关窗"
			"window_out": return "[ E ] 关窗  [ 左键 ] 放出机器狗"
			"window_in": return "[ E ] 关窗  [ 左键 ] 收回机器狗"
		return ""
	if station in c.door_keys():
		if c.State.FiveDay.refuge_door_locked(c.public,station): return ""
		if c.five_day.enabled():
			var hold=c.five_day.intrusion.bedroom_hold(c.public,c.game.multiplayer.get_unique_id(),station)
			if not hold.is_empty(): return hold
			if c.five_day.refuge.stopped(station) or c.five_day.night.crossing(c.public,station): return ""
			if c.five_day.reinforcement.stowed(c.public.five_day,station): return ""
		if station==c.five_day.laundry.BACK and c.five_day.enabled() and c.public.five_day.world.get("laundry",{}).get("latched",false):
			return ""
		if c.ExitGate.locked(c.public,station): return "[ E ] 试门"
		if c.door_pivot(station).get_meta("door_obstructed",false):
			return "[ E ] 反向操作"
		if c.Layout.active(c) and not c.State.Jobs.door_job(c.public,station).is_empty(): return "[ E ] 开关门  [ 左键 ] 敲门 / 邻里委托"
		if key!="home_door": return "[ E ] 开关门"
		var held=c.five_day.enabled() and c.five_day.latch_held(c.public,station)
		var door_text="[ E ] 试门" if held else "[ E ] 开关门"
		if offer_peephole(station): door_text+="  [ 左键 ] 看猫眼"
		var extras=door_options(station)
		if not extras.is_empty(): door_text+="  [ R ] "+(extras[0].text if extras.size()==1 else "门口事务")
		return door_text
	if station in c.Fruit.TARGETS: return c.Fruit.hint(c,station)
	if key=="fridge": return "[ E ] 打开冰箱"
	if key=="bath_storage": return "[ E ] 打开应急物资箱"
	if key=="journal": return "[ E ] 查看通讯录与留存录像"
	if key=="computer": return "[ E ] 家庭终端" if c.five_day.enabled() and c.public.cameras.is_empty() else "[ E ] 查看监控"
	if key=="wardrobe": return "[ E ] 更衣 / 改名　[ 左键 ] 躲藏"
	if key=="parcel_desk" and not c.public.get("home_tasks",{}).get("parcel_done",false): return "[ E ] 拿起包裹  [ 左键 ] 与配送员核对面单"
	if key=="errand_cargo": return "[ E ] 接手现场货物"
	# Only the fitted clinic has numbered windows. The duty nurse stays
	# after the inquiry shutters close; 03 follows the till's own hours.
	if talking.is_empty() and c.targets.has(Windows.FEE):
		if key==Windows.FRONT: return "[ E ] 01 窗 · "+("咨询挂号分诊" if Windows.outpatient(c.public) else "询问值班护士")
		if WINDOW_QUESTIONS.has(key): return "[ E ] "+WINDOW_QUESTIONS[key] if conversation(key) else ""
	if key=="visitor": return "[ 左键 ] 看猫眼" if offer_peephole(station) else ""
	if conversation(key) and talking.is_empty(): return "[ E ] 交谈"
	var actions=collect(station); var parts=[]
	if uses_choices(actions): return "[ E ] "+actions[0].text+"   [ 左键 ] 更多操作"
	for i in range(mini(actions.size(),KEYS.size())): parts.append("[ %s ] %s"%[NAMES[i],actions[i].text])
	return "   ".join(parts)+( "\n[ Esc ] 结束交谈" if not talking.is_empty() else "")

func uses_choices(rows: Array) -> bool:
	# Feeding a teammate's pet still needs a deliberate selection, not
	# an immediate debit on the key that opens the care panel.
	return rows.size()>KEYS.size() or (rows.size()==2 and rows[0].action=="pet" and rows[1].value.begins_with("feed:"))

func input(event: InputEvent) -> bool:
	if c.life_view.sleeping: return true
	if not c.game.ui_block and c.game.pointer.gameplay() and c.fence_vault.input(event,c.game.local_player): return true
	if not talking.is_empty():
		if not c.game.pointer.focused: return true
		if event.is_action_pressed("fullscreen"): return false
		refresh_choices()
		if talking=="alarm" and c.safe07.enabled() and c.safe07.fittings.intercom.input(event): return true
		if textbox.choices.input(event): return true
		if event is InputEventKey and event.pressed and not event.echo:
			var key=event.physical_keycode if event.physical_keycode else event.keycode
			if key==KEY_ESCAPE: c.game.sound.ui("close"); finish()
			elif key==KEY_SPACE:
				if textbox.complete(): c.game.sound.ui("tab")
		return true
	var code=FieldInput.pressed(event)
	if code not in KEYS and code!=KEY_R: return false
	if c.game.ui_block and talking.is_empty(): return false
	var key=talking if not talking.is_empty() else c.aim()
	var base=c.Layout.base_key(key)
	if c.safe07.input(key,code): return true
	if key in [CounterCards.SPARES,CounterCards.SHIPPING]:
		var reply_text=CounterCards.notice(c,key,code)
		if reply_text.is_empty(): return false
		var kind="activity"
		if code==MOUSE_BUTTON_LEFT:
			if key==CounterCards.SHIPPING and CounterCards.awaiting_101(c): kind=CounterCards.PICKUP_DIRECTIONS
			elif key==CounterCards.SPARES: kind=fuel_notice_kind()
		c.message(reply_text,5.,kind)
		return true
	if key.begins_with("arc_") and code==KEY_E:
		preload("res://scripts/campaign/arc_showroom.gd").interact(c,key)
		return true
	var cabinet=c.wardrobe.cabinets.rig(key)
	if is_instance_valid(cabinet):
		CabinetPolicy.apply(cabinet)
		if code==KEY_E and CabinetPolicy.storage(key): c.wardrobe.cabinets.open_storage(key); return true
		if code==KEY_E and CabinetPolicy.network(key): c.request("cabinet","toggle",key); return true
		if code==KEY_E and cabinet.can_hide: c.request("cabinet","hide",key); return true
		return false
	if key=="duty_partition":
		if code==KEY_E and is_instance_valid(c.elevator.landing_door) and c.elevator.landing_door.reachable(c,c.game.local_player):
			c.request("lift","knock",key)
			return true
		return false
	if key=="lift_control":
		if code==KEY_E: c.open_panel("lift_control"); return true
		return false
	if key in c.door_keys():
		if base=="bath_window":
			var action=c.spiderbot.window_action(key)
			if code==KEY_E and not action.is_empty(): c.request_door(key); return true
			if code==MOUSE_BUTTON_LEFT and action in ["window_out","window_in"]:
				c.request("spider",action,key); return true
			return false
		if code==KEY_E: c.request_door(key); return true
		if base=="home_door" and code==KEY_R:
			var extras=door_options(key)
			if extras.size()>1: open_choices(key,extras)
			elif not extras.is_empty(): c.request(extras[0].action,"",key)
			return not extras.is_empty()
		if code==MOUSE_BUTTON_LEFT and c.Layout.active(c):
			var job=c.State.Jobs.door_job(c.public,key)
			if not job.is_empty(): c.request("job_visit",job,key); return true
		if base=="home_door" and code==MOUSE_BUTTON_LEFT and offer_peephole(key):
			if c.five_day.enabled(): begin(c.peephole_key())
			else: c.open_panel(c.peephole_key())
			return true
		return false
	if base=="bath_storage" and code==KEY_E: c.open_panel(key); return true
	if base=="journal" and code==KEY_E:
		c.item_intro.show_journal()
		return true
	if key in c.Fruit.TARGETS and code==KEY_E:
		if not c.Fruit.hint(c,key).is_empty(): c.request("taste_fruit","",key)
		return true
	if base=="fridge" and code==KEY_E:
		c.request("fridge","open",key); c.open_panel(key); return true
	if base=="computer" and code==KEY_E: c.open_panel("monitor"); return true
	if base=="wardrobe" and code==KEY_E: c.handbook.open("character"); return true
	if base=="wardrobe" and code==MOUSE_BUTTON_LEFT: c.request("wardrobe","hide",key); return true
	if code==KEY_E and c.Household.carrying(c.public,c.game.multiplayer.get_unique_id()) and c.game.local_player.inventory.equipped in ["parcel","water_cargo"]:
		if base=="pantry": c.request("home_unload","",key); return true
	if base=="visitor": return code==KEY_E # Only the dedicated peephole shortcut opens the lens.
	if conversation(key) and talking.is_empty():
		if code==KEY_E:
			begin(key)
			return true
		return false
	# Recheck at key-down. A grey Drink binding must never shift Fill onto E.
	if key.begins_with("water_") and c.Layout.active(c) and code in [KEY_E,MOUSE_BUTTON_LEFT]:
		var tap=Water.offer(c,key)
		if (tap.drink if code==KEY_E else tap.fill):
			c.request("water_source","drink" if code==KEY_E else "fill",key)
		else:
			c.message(tap.state if not tap.state.is_empty() else "水分已满。",2.5,"activity")
		return true
	var index=KEYS.find(code)
	if index>=0:
		collect(key,true)
		if code==MOUSE_BUTTON_LEFT and uses_choices(options):
			open_choices(key,options.slice(1)); return true
		if index<options.size(): execute(index); return true
	return false

func door_options(key: String) -> Array:
	var house=c.Layout.house_for_key(key)
	var rows=[]
	if c.public.get("phone_orders",[]).any(func(o):return o.get("status","")=="door" and o.get("house","HouseA")==house):
		rows.append({"text":"签收快递","action":"delivery_claim","station":key,"value":""})
	if offer_peephole(key) and c.State.can_reinforce_frame(c.public,house):
		rows.append({"text":"加固门框","action":"reinforce","station":key,"value":""})
	return rows

func open_choices(station: String,rows: Array):
	c.open_panel("field_choices")
	var pet_id=station.trim_prefix("pet_")
	if station.begins_with("pet_") and c.State.Companions.valid_key(pet_id):
		c.field_panel.companion(c,pet_id)
	else:
		c.heading(str(c.targets[station].get_meta("title","选择操作")))
	for row in rows:
		c.field_panel.verb(c,row.text,row.action,choose_action.bind(station,choice_id(row)))
	c.field_panel.finish(c)

func choose_action(station: String,identity: String):
	if not c.panel.visible or c.modal_key!="field_choices": return
	c.close_panel()
	if c.aim()!=station: return
	# The host may have changed stock while the panel was open. Never
	# substitute a different operation just because it moved up one row.
	if c.Layout.base_key(station)=="home_door":
		for row in door_options(station):
			if choice_id(row)==identity: c.request(row.action,"",station); return
		return
	collect(station,true)
	for index in options.size():
		if choice_id(options[index])==identity: execute(index); return

func execute(index: int):
	var action=options[index].duplicate()
	if action.action==c.civic_view.Windows.QUERY:
		# Local directions and price checks have no network verb. submit_choice
		# has rechecked LOS and rebuilt the options against the current shift.
		if talking==action.station: reply(c.civic_view.Windows.answer(c,talking,action.value))
		return
	if action.action=="archive_hand":
		c.campaign_inventory.equip(c.State.Civic.Archive.FILE); return
	if action.action=="archive_scope":
		c.open_panel(c.State.Civic.Archive.MODAL); return
	if action.action=="pet_profile": open_choices(action.station,[]); return
	if action.action=="civic_info": counter_answers.append(action.value)
	if action.action=="install": c.camera_install.c=c; c.camera_install.begin(action.station); return
	c.request(action.action,action.get("request_value",action.value),action.station)
	collect(talking if not talking.is_empty() else cached_key,true)

static func choice_id(option: Dictionary) -> String:
	return JSON.stringify([option.station,option.action,option.get("request_value",option.value)])

# Objectives describe what happened. Here the player needs a line to say.
const REPLIES={
	"D1-02/parcel":"101 的件。取件码在这儿。",
	"D1-05/flashlight":"这支手电我要了。试试灯。",
	"D1-05/paper_map":"地图也给我一份吧。",
	"E-02/batch":"麻烦举高一点。我对一下证件和批次。"
}

func response(option: Dictionary) -> String:
	if option.action=="five_delivery":
		var verb=option.value.get_slice(":",0)
		return "打给驿站" if verb=="callback" else c.five_day.delivery.REFUSAL if verb=="reject" else option.text
	if option.action=="five_act":
		if option.value=="D4-02/water":
			var quote=c.State.FiveDay.Run.quote(c.public,"water",c.game.players.size(),int(c.social.money()))
			return "买"+quote.items+"　"+quote.price
		if option.value=="D4-02/pickup": return c.State.FiveDay.Run.pickup_text(c.public,c.game.players.size())
		return DoorTalk.WORDS.get(option.value,REPLIES.get(option.value,option.text))
	return option.text

func refresh_choices():
	if talking.is_empty(): return
	collect(talking)
	# A resolved visit has no further choices, on both the host and peers.
	if c.Layout.base_key(talking)=="visitor" and options.is_empty() and not c.five_day.enabled():
		finish(); return
	var listening=is_instance_valid(lens) and lens.visible and c.dialogue_audio.door_busy()
	var rows=[]
	for option in options:
		var row={"id":choice_id(option),"text":response(option)}
		if listening and (DoorTalk.WORDS.has(option.value) or option.action=="five_delivery"): row["disabled"]=true
		if talking=="alarm" and c.safe07.enabled(): row["disabled"]=not c.safe07.fittings.intercom.can_report()
		rows.append(row)
	if not mandatory(): rows.append({"id":"__end","text":"结束交谈"})
	textbox.choices.context_active=true
	textbox.choices.set_options(rows)
	var clue=visitor_guidance()
	textbox.details(clue)
	if is_instance_valid(lens) and lens.visible:
		# Optional questions never take away the independent phone check.
		var call=options.all(func(row): return row.action==DoorTalk.FOLLOW_UP) and not c.State.FiveDay.tasks(c.public,"phone").is_empty()
		textbox.facts.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		lens.hint_callback(call)
		var f=c.public.five_day
		if DoorTalk.parcel_at_eye(f):
			lens.hint_callback(false)
			lens.parcel(c.five_day.delivery.optical_props().get("label"))
		elif f.event=="D1-01":
			lens.service_visit(c.five_day.visitors.repair_label,f)
			# The rim carries the next action. Keep guidance in text-only
			# conversations or if an actual optical control isn't available.
			if lens.primary!=-1:
				textbox.details("")
				clue=""
		elif f.event=="D1-03":
			lens.caller=c.five_day.actors.get("aunt")
		elif f.event=="D2-01":
			var doorstep=c.five_day.visitors
			lens.parcel(doorstep.delivery_label if f.world.get("delivery_placed",false) else doorstep.fake_label)
		if listening and str(c.dialogue_audio.current.get("id",0))==str(textbox.identity):
			textbox.details(clue,"退格  跳过")
		textbox.visible=not textbox.source_text.is_empty() or not clue.is_empty()
		return
	# The active conversation owns the caption's lifetime. Passive speech
	# deadlines cannot hide the dialogue while its camera/input remain locked.
	textbox.show()

func visitor_guidance() -> String:
	if not c.five_day.enabled() or c.Layout.base_key(talking)!="visitor" or str(c.public.five_day.event)!="D1-01": return ""
	var done=c.public.five_day.done
	var tasks=c.State.FiveDay.current(c.public).tasks
	if tasks.any(func(task): return task.id=="repair_sms") and not done.has("repair_sms"): return "先联网，给周师傅发短信。"
	if tasks.any(func(task): return task.id=="notice") and not done.has("notice"): return "玄关有张维修通知，先看登记号码。"
	if not done.has("ask"): return ""
	if not done.has("slip"): return "看清他手机上的维修单。"
	if not done.has("callback"): return "回拨物业：手机，或玄关座机拨 07。"
	if not done.has("admit"): return "预约对上了。离开猫眼，按 E 开门。"
	return "到弱电柜旁找周师傅。"

func submit_choice(id: String):
	if talking.is_empty() or not c.game.pointer.focused: return
	if id=="__end": finish(); return
	if talking=="alarm" and c.safe07.enabled() and not c.safe07.fittings.intercom.can_report(): return
	if not c.targets.has(talking) or not c.Reach.accessible(c.game.local_player,c.targets[talking]): finish(); return
	collect(talking,true)
	for i in options.size():
		if choice_id(options[i])==id:
			textbox.complete(); execute(i); refresh_choices(); return
	refresh_choices() # The authoritative state removed this option while selecting.

func begin(key: String):
	restore_handset_caption_layer()
	restore_invitation_call_caption_layout()
	c.game.sound.ui("open")
	if c.panel.visible: c.close_panel()
	finish();
	if not talking.is_empty(): return
	counter_answers.clear()
	talking=key; c.game.ui_block=true; c.game.pointer.suspend()
	c.services.notifications.clear_toast()
	var base=c.Layout.base_key(key)
	speaker.text=str(c.targets[key].get_meta("title","交谈")) if c.targets.has(key) else "交谈"
	if base=="phone": speaker.text="社区值守台 · 通话中"
	var character_name=c.State.Voice.speaker(base)
	# The keeper is on duty independently of the active visitor or phone call.
	var event_dialogue=c.five_day.enabled() and base!="pet_keeper"
	if event_dialogue:
		if c.civic_view.SPEAKERS.has(base) and c.five_day.tasks_for(key).is_empty():
			character_name=str(c.civic_view.SPEAKERS[base]).get_file()
		else:character_name=c.five_day.speaker(str(c.public.five_day.event))
		if base=="shop" and c.attended_checkout(): character_name="便利店 · 许店长"
		if base=="visitor" and DoorTalk.parcel_at_eye(c.public.five_day): character_name="快递员 · 预约配送"
	if not character_name.is_empty(): speaker.text=character_name
	collect(key,true)
	var greeting=c.State.Voice.greeting(base,c.public)
	if event_dialogue: greeting=""
	textbox.present(speaker.text,greeting if not greeting.is_empty() else str(descriptions[0]) if not descriptions.is_empty() else "",key); textbox.show()
	if not c.five_day.enabled() and key not in c.civic_view.Windows.INQUIRIES: c.request("dialogue_begin","",key)
	refresh_choices()
	if talking.is_empty(): return
	if base in ["visitor","vent"]:
		camera=Camera3D.new(); camera.near=.04; camera.far=240; camera.environment=c.environment; camera.cull_mask=5; c.add_child(camera)
		camera.global_position=c.ORIGIN+(Vector3(0,1.59,6.14) if key=="visitor" else Vector3(6.85,1.87,-1.88))
		camera.fov=105 if key=="visitor" else 75
		camera.look_at(c.ORIGIN+(Vector3(.65,1.55,8) if key=="visitor" else Vector3(4,1.35,.3)))
		if c.Layout.active(c):
			var home=c.Layout.house_for_key(key)
			if base=="visitor":
				camera.global_transform=preload("res://scripts/campaign/five_day_delivery_peek.gd").view_pose(c,home)
			else:
				camera.global_position=c.Layout.home_point(c,"VentEye",home)
				camera.look_at(c.Layout.home_point(c,"VentLook",home))
		camera.current=true
		if key=="visitor" and c.five_day.enabled() and not mandatory():
			var medical=c.public.five_day.event=="D3-01"
			if medical and c.Layout.active(c):
				camera.look_at(c.Layout.home_point(c,"Visitor")+Vector3.UP*1.34)
			lens.enter(camera,textbox.choices,medical)
			if medical: lens.ticket=c.five_day.hospital.carrier.label
			if c.dialogue_audio.current.get("station","")=="visitor":
				transcript(c.dialogue_audio.current)
			refresh_choices()
		if key=="visitor" and c.five_day.enabled(): c.five_day.visitors.peek.local_tick(0.)
		bind_actor(); return
	if base=="phone": return # Remain with the physical receiver, no invented remote portrait.
	var target=c.targets.get(key)
	if key=="parcel_desk" and is_instance_valid(c.household_view.courier): target=c.household_view.courier
	if key=="pet_keeper" and is_instance_valid(c.companions.keeper): target=c.companions.keeper
	if key=="records" and is_instance_valid(c.household_view.security_guard): target=c.household_view.security_guard; speaker.text="槐荫里公寓 · 值守保安"
	if not is_instance_valid(target): return
	var p=c.game.local_player
	camera=Camera3D.new(); camera.fov=56; camera.near=.06; camera.far=240; camera.environment=c.environment; camera.cull_mask=1; c.add_child(camera)
	camera.global_position=p.camera.global_position
	var face=target.global_position
	if target is Area3D: face.y=target.get_parent().global_position.y+1.55 if key.begins_with("neighbor_") else face.y+.25
	else: face.y+=1.55
	var civic_face=c.civic_view.face(c,key)
	if not civic_face.is_empty():
		face=civic_face.position; speaker.text=civic_face.name
		for plate in c.map.get_node(c.civic_view.SPEAKERS[key]).get_children():
			if plate is Label3D and plate.visible and plate.text==civic_face.name:
				hidden_nameplates.append(plate); plate.hide()
	if face.distance_to(camera.global_position)>.1: camera.look_at(face)
	camera.current=true
	if key=="alarm" and c.safe07.enabled():
		c.safe07.fittings.intercom.open(c,camera)
		evidence_focus.enter(c,key)
		refresh_choices()
		return
	bind_actor()
	if key=="meal" and c.public.stage=="morning" and c.safe07.enabled():
		camera.global_position=c.safe07.hot.to_global(Vector3(-.08,1.78,-3.17))
		camera.fov=50; camera.look_at(c.safe07.hot.to_global(Vector3(0,1.216,-5.22)))
		evidence_focus.enter(c,key)

func bind_actor():
	if talking=="shop" and c.attended_checkout():
		# Bind the real resident for this shift, never the nearest passerby.
		var area=c.targets.get("neighbor_3")
		var keeper=area.get_parent() if is_instance_valid(area) else null
		dialogue_actor=keeper if is_instance_valid(keeper) and keeper.is_visible_in_tree() and int(keeper.get_meta("resident_index",-1))==3 else null
	else: dialogue_actor=DialogueActor.for_station(c,talking)
	if is_instance_valid(dialogue_actor):
		dialogue_actor.begin_dialogue(camera if is_instance_valid(camera) else c.game.local_player.camera)
		if is_instance_valid(camera) and c.Layout.base_key(talking) not in ["visitor","vent"]:
			var face=DialogueActor.eye(dialogue_actor)
			if camera.global_position.distance_to(face)>.1: camera.look_at(face)

func reply(text: String,kind: String=""):
	if kind.begins_with(LATCH_NOTICE):
		var p=c.game.local_player
		latch_reach=p.arm_motion.contact.started if is_instance_valid(p) else -1
	if kind=="activity": return
	if talking.is_empty(): return
	if kind in ["parcel_callback","parcel_return"]:
		textbox.present("驿站 · 电话" if kind=="parcel_callback" else "预约包裹",text,"dispatch/"+str(c.public.get("revision",0)),false)
		return
	var records=c.public.get("dialogue_log",[])
	if not records.is_empty() and records.back().text==text:
		if preload("res://scripts/campaign/five_day_rules.gd").procedural_history(records.back()): return
		speaker.text=local_speaker(records.back())
	textbox.present(speaker.text,text,str(c.public.get("revision",0)))

func local_speaker(entry: Dictionary) -> String:
	var source=entry.get("source_key","")
	if entry.get("voice_source","")=="player" and entry.get("station","") in ["visitor","five_aunt","phone"]:
		return "我" if int(entry.actor)==c.game.multiplayer.get_unique_id() else "同伴"
	if source in ["fake_courier","real_courier"]: return "门外的声音"
	if source=="hospital_logistics" and c.public.five_day.event=="D3-01" and not c.public.five_day.done.has("hospital"): return "门外的男人"
	return str(entry.speaker)

func transcript(entry: Dictionary):
	if preload("res://scripts/campaign/five_day_rules.gd").procedural_history(entry): return
	if not talking.is_empty():
		# Another nearby conversation cannot replace this speaker while retaining
		# the current choices/camera. Its audio and phone history stay available.
		if str(entry.get("station",""))!=talking: return
		var name=local_speaker(entry)
		textbox.present(name,str(entry.text),str(entry.id)); textbox.show()
		transcript_until=Time.get_ticks_msec()+maxi(6500,str(entry.text).length()*85); return
	if c.life_view.sleeping: return
	var receipt_caption=int(entry.id)==c.item_intro.visible_caption_id() and int(entry.get("actor",0))==c.game.multiplayer.get_unique_id()
	var community_caption=preload("res://scripts/campaign/five_day_community_call.gd").caption_allowed(c,entry)
	# A short optical replay leaves a dedicated clear lane for the nearby
	# visitors and the caller's original independent response. Do not restart
	# the audio queue or narrate the recorded evidence over the images.
	var group_caption=c.panel.visible and c.modal_key=="five_group_replay" and c.public.five_day.event=="D4-01" and int(entry.get("day",0))==4 and (
		str(entry.get("source_key","")).begins_with("group_") or
		entry.get("voice_source","") in ["phone","player"] and entry.get("station","")=="phone")
	if c.panel.visible and not (handset_visible() or community_caption or group_caption or receipt_caption): return
	if not receipt_caption: restore_receipt_caption_layout()
	restore_handset_caption_layer()
	restore_invitation_call_caption_layout()
	textbox.choices.set_options([]); textbox.details("","")
	var unknown=entry.get("call_leg","")=="incoming" and entry.get("voice_source","")=="phone"
	var speaker="陌生男声" if unknown else local_speaker(entry)
	if entry.get("source_key","")=="fuel_inspection": speaker="三号位"
	if entry.get("station","")=="five_fuel_counter" and entry.get("voice_source","")=="player": speaker="我" if int(entry.actor)==c.game.multiplayer.get_unique_id() else "同伴"
	if entry.get("source_key","")=="five_fuel_call": speaker="02 岛 · 内线 101"
	if entry.get("source_key","")=="five_laundry_back": speaker="门后"
	if entry.get("station","")=="five_laundry_washer": speaker="我" if int(entry.actor)==c.game.multiplayer.get_unique_id() else "同伴"
	textbox.present(speaker,str(entry.text),str(entry.id)); textbox.show()
	transcript_until=Time.get_ticks_msec()+maxi(6500,str(entry.text).length()*85)
	if receipt_caption: layout_receipt_caption()
	else: layout_handset_caption(community_caption)

func finish(force: bool=false):
	if talking.is_empty() or mandatory() and not force: return
	if is_instance_valid(evidence_focus) and evidence_focus.visible: evidence_focus.leave()
	if talking=="alarm" and is_instance_valid(c.safe07.fittings): c.safe07.fittings.intercom.close()
	if is_instance_valid(dialogue_actor): dialogue_actor.end_dialogue()
	dialogue_actor=null
	for plate in hidden_nameplates:
		if is_instance_valid(plate): plate.show()
	hidden_nameplates.clear()
	if is_instance_valid(lens) and lens.visible:
		lens.leave()
		textbox.facts.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	talking=""
	if is_instance_valid(camera): camera.queue_free()
	camera=null
	if c.five_day.enabled() and c.five_day.visitors.peek.local_open: c.five_day.visitors.peek.local_tick(0.)
	if is_instance_valid(c.game.local_player): c.game.local_player.camera.current=true
	if is_instance_valid(textbox):
		textbox.choices.context_active=false; textbox.hide(); textbox.choices.set_options([])
	c.game.ui_block=false; c.game.pointer.resume_from_ui()

func restore_invitation_call_caption_layout(restore_details: bool=true):
	if invitation_call_caption_layout.is_empty(): return
	var previous=invitation_call_caption_layout; invitation_call_caption_layout={}
	if not is_instance_valid(textbox): return
	textbox.bottom_limit=previous.bottom_limit
	textbox.position=previous.position; textbox.size=previous.size
	# Another caption/conversation owns its new details. Restore ours only when
	# the exact same passive caption still carries the cleared presentation.
	if restore_details and str(textbox.identity)==str(previous.identity) and talking.is_empty() and textbox.facts.text.is_empty() and textbox.hints.text.is_empty():
		textbox.details(previous.facts,previous.hints)

func invitation_danger(f: Dictionary,id: int) -> bool:
	var world=f.get("world",{})
	var visitor=world.get("actors",{}).get("aunt",{})
	if visitor.get("chasing",false) and int(visitor.get("target",0))==id: return true
	var s=world.get("invitation",{})
	return s.get("contact_phase","")=="holding" and int(s.get("grabbed",0))==id and str(s.get("grab_token",""))==str(c.game.reconnect_token).sha256_text()

func held_invitation_call_caption() -> Dictionary:
	if not c.active or c.paused or c.failure or not talking.is_empty() or c.panel.visible or not is_instance_valid(textbox) or not textbox.is_visible_in_tree(): return {}
	var f=c.public.get("five_day",{})
	if str(f.get("event",""))!="D1-02" or not f.get("done",{}).has("private_call") or not c.public.get("evidence",{}).has("five_aunt_callback"): return {}
	var id=c.game.multiplayer.get_unique_id()
	if not invitation_danger(f,id): return {}
	var player=c.game.players.get(id)
	if not c.game.roster.has(id) or not is_instance_valid(player) or player!=c.game.local_player or int(player.peer_id)!=id: return {}
	var authored=preload("res://scripts/campaign/five_day_story_feedback.gd").SPOKEN.get("D1-02/private_call",[])
	if authored.size()!=1: return {}
	var entry={}
	for record in c.public.get("dialogue_log",[]):
		if str(record.get("id",0))==str(textbox.identity): entry=record; break
	if entry.is_empty() or int(entry.get("actor",0))!=id or str(entry.get("voice_source",""))!="phone" or str(entry.get("source_key",""))!="phone": return {}
	if str(entry.get("speaker",""))!=str(authored[0][0]) or str(entry.get("text",""))!=str(authored[0][1]) or textbox.source_text!=str(entry.text): return {}
	var current=c.dialogue_audio.current
	if int(current.get("id",0))!=int(entry.id) or int(current.get("actor",0))!=id or str(current.get("voice_source",""))!="phone" or str(current.get("source_key",""))!="phone": return {}
	if str(current.get("speaker",""))!=str(entry.speaker) or str(current.get("text",""))!=str(entry.text): return {}
	return entry

func layout_held_invitation_call_caption():
	var entry=held_invitation_call_caption()
	if entry.is_empty():
		restore_invitation_call_caption_layout(is_instance_valid(textbox) and textbox.is_visible_in_tree()); return
	if not invitation_call_caption_layout.is_empty() and str(invitation_call_caption_layout.identity)!=str(textbox.identity): restore_invitation_call_caption_layout()
	if invitation_call_caption_layout.is_empty():
		invitation_call_caption_layout={"identity":textbox.identity,"position":textbox.position,"size":textbox.size,"bottom_limit":textbox.bottom_limit,"facts":textbox.facts.text,"hints":textbox.hints.text}
	# Keep this same textbox, full original line and reveal state. No present(),
	# complete(), hide(), audio call, transcript deadline or gameplay write.
	textbox.details("","")
	textbox.bottom_limit=0
	var top=156.0
	if is_instance_valid(c.objective_hud): top=maxf(top,c.objective_hud.position.y+c.objective_hud.size.y+12.0)
	if is_instance_valid(c.milestone_receipt) and c.milestone_receipt.is_visible_in_tree():
		top=maxf(top,c.milestone_receipt.global_position.y+c.milestone_receipt.size.y+8.0)
	textbox.position=Vector2(36,top); textbox.size=Vector2(560,0)

func dismiss_completed_invitation_call():
	# Only retire the passive tail of this completed original phone evidence.
	# An active call/conversation, unrevealed text or any other caption remains.
	if not talking.is_empty() or c.panel.visible or not is_instance_valid(textbox) or not textbox.is_visible_in_tree() or textbox.reveal: return
	var f=c.public.get("five_day",{})
	if str(f.get("event",""))!="D1-02" or not f.get("done",{}).has("private_call") or not c.public.get("evidence",{}).has("five_aunt_callback"): return
	var id=c.game.multiplayer.get_unique_id()
	if not invitation_danger(f,id): return
	var player=c.game.players.get(id)
	if not c.game.roster.has(id) or not is_instance_valid(player) or player!=c.game.local_player or int(player.peer_id)!=id: return
	var authored=preload("res://scripts/campaign/five_day_story_feedback.gd").SPOKEN.get("D1-02/private_call",[])
	if authored.size()!=1: return
	var entry={}
	for record in c.public.get("dialogue_log",[]):
		if str(record.get("id",0))==str(textbox.identity): entry=record; break
	if entry.is_empty() or int(entry.get("actor",0))!=id or str(entry.get("voice_source",""))!="phone" or str(entry.get("source_key",""))!="phone": return
	if str(entry.get("speaker",""))!=str(authored[0][0]) or str(entry.get("text",""))!=str(authored[0][1]) or textbox.source_text!=str(entry.text): return
	var audio=c.dialogue_audio
	for pending_entry in audio.pending:
		if int(pending_entry.get("id",0))==int(entry.id): return
	var voice=audio.voices.get(str(entry.speaker)+"/phone/"+str(entry.source_key))
	# Natural voice completion retains its stream. A cancelled/missing clip has
	# no stream, and an asynchronous load remains active until the real finish.
	if not is_instance_valid(voice) or voice.active or not voice.pending_path.is_empty() or voice.single_request!=0 or not voice.sequence_requests.is_empty(): return
	if not is_instance_valid(voice.player) or voice.player.playing or voice.player.stream==null: return
	textbox.hide(); textbox.details("",""); transcript_until=0

func handset_visible() -> bool:
	return c.modal_key=="handbook" and c.panel.visible and is_instance_valid(c.handbook.phone.device) and c.handbook.phone.device.raised

# Keep one caption, skip target and reveal clock. If the player raises the
# phone mid-sentence, wrap the live words beside the glass, not behind it.
func layout_handset_caption(community: bool):
	var raised=handset_visible()
	if not talking.is_empty() or not textbox.is_visible_in_tree() or not (raised or community):
		restore_handset_caption_layer()
		return
	if handset_caption_layer.is_empty():
		restore_invitation_call_caption_layout()
		handset_caption_layer={"z":textbox.z_index,"position":textbox.position,"size":textbox.size,"bottom":textbox.bottom_limit}
	textbox.z_index=c.panel.z_index+1
	if raised:
		if textbox.beside(c.dialogue_audio,transcript_until,c.handbook.phone.device.rest.x): return
		var call=c.handbook.page=="call"
		var x=56. if call else 24.
		var width=c.handbook.phone.device.rest.x-x-24.
		textbox.bottom_limit=0.
		textbox.size=Vector2(width,textbox.get_combined_minimum_size().y)
		textbox.position=Vector2(x,minf(549. if call else 522.,textbox.get_parent().size.y-textbox.size.y-48.))
	else:
		textbox.leave_handset()
		textbox.bottom_limit=handset_caption_layer.bottom
		textbox.position=handset_caption_layer.position
		textbox.size=handset_caption_layer.size

func restore_handset_caption_layer():
	if handset_caption_layer.is_empty(): return
	if is_instance_valid(textbox):
		textbox.leave_handset()
		textbox.z_index=int(handset_caption_layer.z)
		textbox.bottom_limit=handset_caption_layer.bottom
		textbox.position=handset_caption_layer.position
		textbox.size=handset_caption_layer.size
	handset_caption_layer={}

func layout_receipt_caption():
	var serial=c.item_intro.visible_caption_id()
	if serial<=0 or not talking.is_empty() or not textbox.is_visible_in_tree() or str(textbox.identity)!=str(serial):
		restore_receipt_caption_layout()
		return
	if receipt_caption_layout.is_empty():
		receipt_caption_layout={"position":textbox.position,"size":textbox.size,"bottom_limit":textbox.bottom_limit,"identity":textbox.identity}
		textbox.bottom_limit=0
	# The existing compact receipt may settle once its single row is measured.
	textbox.position=c.panel.position+Vector2(0,c.panel.size.y+14)
	textbox.size.x=c.panel.size.x
	# RichTextLabel can briefly report a line wrapped at its pre-layout width.
	# Refresh height as the existing bottom anchor does; keep our position put.
	textbox.size.y=textbox.get_combined_minimum_size().y

func restore_receipt_caption_layout():
	if receipt_caption_layout.is_empty(): return
	# The live part of the line follows the player out of the receipt. A line
	# kept for reading after playback belongs only to this open receipt.
	if receipt_caption_retained and textbox.identity==receipt_caption_layout.identity: textbox.hide()
	textbox.bottom_limit=receipt_caption_layout.bottom_limit
	textbox.position=receipt_caption_layout.position; textbox.size=receipt_caption_layout.size
	receipt_caption_layout={}; receipt_caption_retained=false

func tick():
	layout_handset_caption(preload("res://scripts/campaign/five_day_community_call.gd").caption_allowed(c,c.dialogue_audio.current))
	layout_receipt_caption()
	layout_held_invitation_call_caption()
	if talking.is_empty():
		dismiss_completed_invitation_call()
		if not textbox.is_visible_in_tree(): restore_invitation_call_caption_layout(false)
		if transcript_until>0 and Time.get_ticks_msec()>transcript_until:
			if not receipt_caption_layout.is_empty():
				var audio=c.dialogue_audio
				if str(audio.current.get("id",0))==textbox.identity and is_instance_valid(audio.current_voice) and audio.current_voice.active: return
				# It is still the same caption, not a separate replay or a copy
				# in the item list. Give readers the rest of the receipt visit.
				textbox.details("","")
				textbox.size.y=0
				receipt_caption_retained=true
			else:
				textbox.hide()
				restore_invitation_call_caption_layout(false)
			transcript_until=0
		return
	if c.failure or not c.active or not c.targets.has(talking): finish(true); return
	if not c.game.pointer.focused: return
	refresh_choices()
	if talking.is_empty(): return
	if not is_instance_valid(dialogue_actor) and talking not in ["alarm","phone"]: bind_actor()
	var target=c.targets[talking]
	if not c.Reach.accessible(c.game.local_player,target): finish()
