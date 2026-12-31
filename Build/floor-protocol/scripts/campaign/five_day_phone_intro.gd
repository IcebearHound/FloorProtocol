extends RefCounted
## Opening tutorial uses real phone screens and the authoritative purchase path.
const Trace=preload("res://scripts/campaign/return_signal.gd")
const Ticket=preload("res://scripts/campaign/repair_ticket.gd")
const QUESTION="周师傅，我家断网了，麻烦您来看看。刚才敲门的是您吗？"
const STEPS=["wifi_check","data_pack","repair_sms"]
const CONTACT="npc:周师傅 · 通讯录"
const REPORT="周师傅，我家的 Wi-Fi 连上后不能上网，麻烦您来帮忙修一下网络。"
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
	set(value): _world=weakref(value)
var shown_step=""
var last_request=0
var overlay: Control

func clear_overlay():
	if is_instance_valid(overlay):
		overlay.get_parent().remove_child(overlay); overlay.queue_free()
	overlay=null

func at_destination(phone,key: String) -> bool:
	match key:
		"wifi_check": return phone.c.handbook.page=="settings" and phone.settings.section=="network"
		"network_check": return phone.c.handbook.page=="settings" and phone.settings.section=="network"
		"data_pack": return phone.c.handbook.page=="shop" and phone.apps.store_section=="蜂窝时长"
		"repair_sms": return phone.c.handbook.page=="juxin" and phone.juxin.tab=="chat" and phone.apps.contact==CONTACT
	return false

func named_control(phone,node_name: String) -> Control:
	return phone.c.panel.find_child(node_name,true,false) as Control

func text_button(phone,text: String) -> Button:
	for button in phone.c.panel.find_children("*","Button",true,false):
		if button.text==text and not button.disabled: return button
	return null

func guide_target(phone,key: String) -> Dictionary:
	var page=phone.c.handbook.page
	var target: Control
	var title=""
	var detail=""
	var shortcut=named_control(phone,"FaultAction")
	if is_instance_valid(shortcut): return {"target":shortcut,"title":"","detail":""}
	match key:
		"wifi_check","network_check":
			title="查看住宅网络" if key=="wifi_check" else "确认网络已恢复"
			if page=="settings":
				if phone.settings.section.is_empty():
					target=named_control(phone,"Settings_网络与连接")
					detail="点「网络与连接」。"
			if page=="home": target=text_button(phone,"设置"); detail="从设置查看 Wi-Fi。"
		"data_pack":
			title="先用蜂窝网络"
			if page=="settings" and phone.settings.section=="network":
				target=text_button(phone,"购买蜂窝时长包")
				detail="Wi-Fi 连着，但上不了网。"
			elif page=="shop":
				if phone.apps.store_section=="蜂窝时长":
					target=named_control(phone,"BuyDataPack_2")
					detail="先购买 2 分钟流量包，用来联系维修师傅。"
				else: target=text_button(phone,"蜂窝时长"); detail="切换到「蜂窝时长」，查看可购买的流量包。"
			elif page=="home": target=text_button(phone,"商店"); detail="打开商店，购买临时使用的蜂窝时长。"
		"repair_sms":
			title="联系周师傅"
			if page=="shop" and phone.apps.store_section=="蜂窝时长" and is_instance_valid(named_control(phone,"OpenRepairChat")):
				target=named_control(phone,"OpenRepairChat"); detail="流量已开通，前往周师傅的会话。"
			elif page=="juxin":
				if phone.juxin.tab!="chat": target=named_control(phone,"JuxinTab_chat"); detail="切换到聊天，找到周师傅的会话。"
				elif phone.apps.contact==CONTACT:
					target=named_control(phone,"SendRepairSMS")
					detail="发送这条报修短信，周师傅收到后会前来维修。"
				else:
					target=named_control(phone,("JuxinConversation_"+CONTACT).validate_node_name())
					detail="打开周师傅的会话，向他说明网络故障。"
			elif page=="home": target=text_button(phone,"巨信"); detail="蜂窝网络已开通。打开巨信，联系周师傅报修。"
	# Guide only an actionable next step. Other apps own their workspace.
	return {"target":target,"title":title,"detail":detail}

func ready(phone) -> bool:
	if not phone.lock.unlocked or phone.c.handbook.page in ["setup","lock"]: return false
	return not phone.lock.session.is_empty()

func current(data: Dictionary) -> String:
	if data.get("five_day",{}).get("event","")!="D1-01": return ""
	for key in STEPS:
		if not data.five_day.done.has(key): return key
	return ""

func migrate():
	var f=w.c.model.data.five_day
	if f.event!="D1-01" or f.world.get("phone_intro_version",0)==2: return
	f.world["phone_intro_version"]=2
	# Preserve the door/repair progress of saves from the former notice opening.
	if f.event=="D1-01" and (f.done.has("notice") or f.done.has("ask")):
		for key in STEPS: f.done[key]=true
	elif not f.done.has("repair_sms"):
		f.world.actors.erase("repair")
		if is_instance_valid(w.actors.get("repair")): w.actors.repair.queue_free()
		w.actors.erase("repair")

static func covered(power,id: int=0) -> bool:
	return power.cellular_remaining(id)>0 or power.state(id).get("repair_text",false)

static func can_send(power,id: int=0) -> bool:
	return power.cellular_online(id) or (power.voice_online(id) and power.state(id).get("repair_text",false))

func complete(id: int,key: String,ask=false):
	var c=w.c
	if current(c.model.data)!=key: return
	var who={"id":id,"station":"phone","online":c.game.players.keys()}
	var result=w.Rules.act(c.model,"D1-01",key,who)
	if not result.ok: return
	# A pack bought in the operator shop before the fault check already
	# belongs to this identity. Do not send the player through checkout twice.
	if key=="wifi_check" and covered(c.phone_power,id):
		w.Rules.act(c.model,"D1-01","data_pack",who)
	if key=="repair_sms":
		c.phone_power.state(id).erase("repair_text")
		var f=c.model.data.five_day
		f.branches["repair_sms_sent"]=true
		if ask: f.branches["asked_about_knock"]=true
		var line="不是我。我还在路口。先别开门，等我把单子举起来。" if ask else "行，我这就过来。到了我把手机举起来，你从猫眼看单号。"
		w.Rules.publish_story_sms(c.model,"D1-01/repair_reply","周师傅 · 通讯录",line+"　维修单尾号 "+str(f.codes.repair)+"，物业已登记。")
		w.spawn_actor("repair",2,c.Layout.home_point(c,"Visitor")-c.ORIGIN+Vector3(0,0,4),"arriving")
	w.commit()

func request(id: int,key: String):
	var c=w.c
	if not c.game.authority or c.paused or c.failure or not c.phone_power.can_operate(id) or c.phone_power.level_for(id)<=0: return
	if c.phone_power.docked(id) or c.game.players[id].captured: return
	if key.begins_with("echo:"):
		Trace.save_trace(w,id,key.trim_prefix("echo:"))
		return
	if key=="starter_pack":
		if current(c.model.data) not in ["data_pack","repair_sms"] or covered(c.phone_power,id): return
		c.social.perform(id,"pack","2")
		return
	var ask=key=="repair_knock"
	if ask:
		if not Trace.valid_offsets(c.model.data.evidence.get(Trace.KEY,{}).get("offsets")): return
		key="repair_sms"
	if key not in ["wifi_check","repair_sms"] or current(c.model.data)!=key: return
	if key=="wifi_check" and (not c.phone_power.wifi_connected(id) or c.phone_power.wifi_online(id)): return
	if key=="repair_sms" and not can_send(c.phone_power,id):
		c.send_message(id,"短信没发出去，检查蜂窝连接。"); return
	complete(id,key,ask)

func tick(phone):
	var c=phone.c
	if not c.five_day.enabled() or c.modal_key!="handbook" or not c.panel.visible or c.handbook.page in ["inventory","fridge"]: return
	if not ready(phone): return
	var key=current(c.public)
	if Time.get_ticks_msec()-last_request>=300:
		last_request=Time.get_ticks_msec()
		if key=="wifi_check" and c.handbook.page=="settings" and phone.settings.section=="network" and phone.wifi_connected() and not phone.wifi_online(): c.request("five_phone_intro",key,"phone")
	if key!=shown_step:
		shown_step=key
		if at_destination(phone,"wifi_check"):
			# The signal pad and its sound live across the purchase.
			phone.settings.sync_link()
			render(phone)
		else: phone.open.call_deferred(c.handbook.page,false)

func prepare_page(phone,key: String) -> String:
	match key:
		"wifi_check","network_check": return phone.settings.prepare("network")
		"data_pack": phone.apps.store_section="蜂窝时长"; return "shop"
		"repair_sms": phone.apps.contact=CONTACT; return "messages"
	return "home"

func navigate(phone,key: String):
	phone.open(prepare_page(phone,key))

func shortcut(phone,parent: Control):
	var key=current(phone.c.public)
	var f=phone.c.public.five_day
	if f.event=="D1-02" and not f.done.has("sms") and f.get("messages",[]).any(func(m): return m.from=="张阿姨 · 通讯录"):
		var open_thread=func():
			phone.apps.contact="npc:张阿姨 · 通讯录"
			phone.open("messages")
		var times=preload("res://scripts/campaign/errand_tile.gd").aunt_times(f)
		var caption="张阿姨    ·    三条短信"
		if times.size()==3: caption+="      "+str(times[-1])
		var sms=phone.apps.action(parent,caption,open_thread,"juxin")
		sms.name="AuntThread"; sms.custom_minimum_size.y=52
		sms.add_theme_font_size_override("font_size",19)
		sms.add_theme_color_override("icon_normal_color",Color("96e2c6"))
		sms.tooltip_text=""
		return
	if f.event=="D1-01" and f.done.has("pliers") and not f.done.has("network"): key="network_check"
	if key.is_empty(): return
	var dest="wifi_check"
	var caption="住处断网  ·  检查连接"
	if key=="network_check": caption="维修结束  ·  测试连接"
	elif key=="data_pack": caption="临时上网  ·  查看线路"
	elif key=="repair_sms":
		if can_send(phone.c.phone_power):
			caption="联系周师傅报修"; dest=key
		else: caption="恢复蜂窝连接"
	var b=phone.apps.action(parent,caption,navigate.bind(phone,dest),"juxin" if dest=="repair_sms" else "settings")
	b.name="FaultAction"; b.theme_type_variation=&"PhonePrimary"
	b.custom_minimum_size.y=50

func render(phone):
	clear_overlay()
	if not ready(phone): return
	var key=current(phone.c.public)
	shown_step=key
	var story=phone.c.public.get("five_day",{})
	if key.is_empty() and story.get("event","")=="D1-01" and story.get("done",{}).has("pliers") and not story.done.has("network"): key="network_check"
	if key.is_empty(): return
	if at_destination(phone,"wifi_check") and (not is_instance_valid(phone.settings.primary) or not phone.settings.primary.visible): return
	var guide=guide_target(phone,key)
	if not is_instance_valid(guide.target): return
	# Presentation tracks the existing native control, without changing its
	# text, theme, size, callback, or ownership of the underlying story action.
	overlay=preload("res://scripts/campaign/phone_guide_overlay.gd").new()
	phone.c.panel.add_child(overlay)
	overlay.setup(guide.target,guide.title,guide.detail,STEPS.find(key),key=="network_check")

func thread(apps):
	var data=apps.c.public
	var branch=data.five_day.branches
	if branch.get("repair_sms_sent",false):
		apps.bubble("你",QUESTION if branch.get("asked_about_knock",false) else REPORT,"",true)
	elif current(data)=="repair_sms":
		var slip=Ticket.new(); apps.chat_body.add_child(slip); slip.setup("")
		if Trace.valid_offsets(data.evidence.get(Trace.KEY,{}).get("offsets")):
			var graph=Trace.new(); apps.chat_body.add_child(graph)
			graph.setup(apps.c,data.evidence[Trace.KEY])

func reply(apps,sms: Dictionary):
	var words=str(sms.text).trim_suffix("　维修单尾号 "+str(apps.c.public.five_day.codes.repair)+"，物业已登记。")
	apps.bubble(str(sms.from)+" · "+str(sms.time),words)
	var slip=Ticket.new(); apps.chat_body.add_child(slip)
	slip.setup(str(apps.c.public.five_day.codes.repair))

func compose(apps,parent: Control):
	if not ready(apps.phone) or apps.contact!=CONTACT or current(apps.c.public)!="repair_sms": return
	var c=apps.c
	if not can_send(c.phone_power):
		var recover=apps.action(parent,"检查蜂窝连接",navigate.bind(apps.phone,"wifi_check"))
		recover.name="FaultAction"
		return
	var text=PanelContainer.new()
	text.add_theme_stylebox_override("panel",apps.Glass.style("panel",15))
	parent.add_child(text)
	var copy=apps.text(text,REPORT,18)
	var option: CheckBox
	if Trace.valid_offsets(c.public.evidence.get(Trace.KEY,{}).get("offsets")):
		option=CheckBox.new(); option.name="AskAboutKnock"; option.text="顺便问问刚才的敲门声"
		option.custom_minimum_size.y=45; option.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		option.toggled.connect(func(ask): copy.text=QUESTION if ask else REPORT)
		parent.add_child(option)
	var submit=func():
		c.request("five_phone_intro","repair_knock" if is_instance_valid(option) and option.button_pressed else "repair_sms","phone")
	var b=apps.action(parent,"发送报修短信" if apps.phone.cellular_online() else "发送预留报修短信",submit)
	b.name="SendRepairSMS"; b.theme_type_variation=&"PhonePrimary"; b.custom_minimum_size.y=50
