extends RefCounted
## Opening tutorial uses real phone screens and the authoritative purchase path.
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
				if phone.settings.section=="network":
					target=phone.settings.network_label
					detail="留意 House Wi-Fi 的连接状态。" if key=="wifi_check" else "在住宅内确认 House Wi-Fi 显示已联网，即可完成核查。"
				elif phone.settings.section.is_empty():
					target=named_control(phone,"Settings_网络与连接")
					detail="进入「网络与连接」，查看 House Wi-Fi 是否可以上网。"
			if page=="home": target=text_button(phone,"设置"); detail="打开设置，检查 House Wi-Fi 的连接状态。"
		"data_pack":
			title="暂时使用蜂窝网络"
			if page=="settings" and phone.settings.section=="network":
				target=text_button(phone,"购买蜂窝时长包")
				detail="Wi-Fi 暂时无法上网。前往流量商店，开通蜂窝时长。"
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
	if not is_instance_valid(target):
		target=named_control(phone,"JuxinBack" if page=="juxin" else "PhoneBack")
		detail="返回上一页，继续"+("联系周师傅。" if key=="repair_sms" else "设置网络。")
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

func complete(id: int,key: String):
	var c=w.c
	if current(c.model.data)!=key: return
	var who={"id":id,"station":"phone","online":c.game.players.keys()}
	var result=w.Rules.act(c.model,"D1-01",key,who)
	if not result.ok: return
	if key=="repair_sms":
		c.model.data.five_day.branches["repair_sms_sent"]=true
		w.Rules.publish_story_sms(c.model,"D1-01/repair_reply","周师傅 · 通讯录","收到，我一会儿到门口。维修单尾号 "+str(c.model.data.five_day.codes.repair)+"，物业已登记，开门前可以回拨核对。")
		w.spawn_actor("repair",2,c.Layout.home_point(c,"Visitor")-c.ORIGIN+Vector3(0,0,4),"arriving")
	w.commit()

func request(id: int,key: String):
	var c=w.c; var p=c.game.players.get(id)
	if not c.game.authority or c.paused or c.failure or not is_instance_valid(p) or p.downed or p.hidden or p.traversing or c.phone_power.level_for(id)<=0: return
	if key not in ["wifi_check","repair_sms"] or current(c.model.data)!=key: return
	if key=="wifi_check" and (not c.phone_power.wifi_connected(id) or c.phone_power.wifi_online(id)): return
	if key=="repair_sms" and not c.phone_power.cellular_online(id):
		c.send_message(id,"请先在商店购买流量包，并开启蜂窝数据。"); return
	complete(id,key)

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
		phone.open.call_deferred(c.handbook.page,false)

func navigate(phone,key: String):
	match key:
		"wifi_check": phone.settings.navigate("network")
		"network_check": phone.settings.navigate("network")
		"data_pack": phone.apps.store_section="蜂窝时长"; phone.open("shop")
		"repair_sms": phone.apps.contact=CONTACT; phone.open("messages")

func shortcut(phone,parent: Control,home: bool):
	var key=current(phone.c.public)
	var f=phone.c.public.five_day
	if home and f.event=="D1-02" and not f.done.has("sms") and f.get("messages",[]).any(func(m): return m.from=="张阿姨 · 通讯录"):
		var open_thread=func():
			phone.apps.contact="npc:张阿姨 · 通讯录"
			phone.open("messages")
		var sms=phone.apps.action(parent,"张阿姨    /    查看三条短信",open_thread)
		sms.name="AuntThread"; sms.theme_type_variation=&"PhonePrimary"
		return
	if f.event=="D1-01" and f.done.has("pliers") and not f.done.has("network"): key="network_check"
	if key.is_empty(): return
	var callback=navigate.bind(phone,key)
	var caption=""
	match key:
		"wifi_check","network_check":
			if not home: return
			caption="住处断网  ·  检查连接" if key=="wifi_check" else "维修结束  ·  测试连接"
		"data_pack":
			if home: caption="临时上网  ·  选择流量包"
			else:
				if not phone.c.phone_power.voice_online(): return
				var price=int(phone.c.social.PACKS["2"].price)
				if phone.c.social.cents()<price: return
				caption="开通 2 分钟流量  ·  "+phone.c.social.Accounts.money(price)
				callback=phone.c.social.request.bind("pack","2")
		"repair_sms":
			if not phone.cellular_online(): return
			caption="联系周师傅报修"
	var b=phone.apps.action(parent,caption,callback)
	b.name="FaultAction"; b.theme_type_variation=&"PhonePrimary"
	b.custom_minimum_size.y=50

func render(phone):
	clear_overlay()
	if not ready(phone): return
	var key=current(phone.c.public)
	var story=phone.c.public.get("five_day",{})
	if key.is_empty() and story.get("event","")=="D1-01" and story.get("done",{}).has("pliers") and not story.done.has("network"): key="network_check"
	if key.is_empty(): return
	var guide=guide_target(phone,key)
	if not is_instance_valid(guide.target): return
	# Presentation tracks the existing native control, without changing its
	# text, theme, size, callback, or ownership of the underlying story action.
	overlay=preload("res://scripts/campaign/phone_guide_overlay.gd").new()
	phone.c.panel.add_child(overlay)
	overlay.setup(guide.target,guide.title,guide.detail,STEPS.find(key),key=="network_check")

func compose(apps,parent: Control):
	if not ready(apps.phone) or apps.contact!=CONTACT or current(apps.c.public)!="repair_sms": return
	apps.text(parent,"待发送  /  住宅报修",14,apps.ACCENT)
	if not apps.phone.cellular_online():
		apps.text(parent,"蜂窝网络不可用，请补充流量并在设置中开启蜂窝数据。",14,apps.MUTED)
		apps.action(parent,"购买流量包",navigate.bind(apps.phone,"data_pack"))
		apps.action(parent,"网络设置",navigate.bind(apps.phone,"wifi_check"))
	apps.text(parent,REPORT,16)
	var b=apps.action(parent,"发送报修短信",func(): apps.c.request("five_phone_intro","repair_sms","phone")); b.name="SendRepairSMS"; b.disabled=not apps.phone.cellular_online()
