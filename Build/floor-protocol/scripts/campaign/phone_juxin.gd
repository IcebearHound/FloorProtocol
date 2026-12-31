extends RefCounted
var phone
var tab="chat"
var showing_code=false
var world_show=false
var code_kind="friend"
var unavailable_code=""
var code_texture: TextureRect
var present_code: Button
var tools: Button
var last_contact=""
const CODES={
	"friend":["好友码","对方扫码后，将你存入联系人",Color("a9cedd")],
	"receive":["收款码","对方扫码，向你转账",Color("eeca91")],
	"pay":["付款码","对方扫码后，由你确认付款",Color("e8ac9f")]
}
var transfer_peer=0
var transfer_pair=""
var transfer_kind="receive"
var scanned_code=""
var amount: LineEdit
var send_transfer: Button
var amount_stamp=[]
var error_label: Label
var balance_label: Label
const Finance=preload("res://scripts/campaign/phone_finance.gd")
var borrowing=false
var gifts_stamp=0
var book=preload("res://scripts/campaign/phone_passbook.gd").new()
var last_revision=-1
var network_seen=false
var chrome: Control
var content_margin: MarginContainer
var saved_margins={}
var content_drag: Node
const Directory=preload("res://scripts/campaign/juxin_directory.gd")
const Glass=preload("res://scripts/campaign/phone_glass_theme.gd")
const Drag=preload("res://scripts/campaign/phone_drag_scroll.gd")
const TABS=[["chat","巨信","talk"],["contacts","通讯录","contact"],["discover","发现","compass"],["role","我","person"]]
var directory: Directory
var queries={}
var unread_only=false
var return_tab="chat"
var return_offset=0
var reveal=""
var training_stamp=0
var unread_badge: Label
var code_scroll=0
var badge_revision=-1

# Navigation retains only data (including search snapshots), never Controls.
# A visit to another app returns to its caller until the phone is put away.
const Pages=preload("res://scripts/campaign/juxin_pages.gd")
const TITLES={"chat":"巨信","contacts":"通讯录","discover":"发现","role":"我","wallet":"巨信钱包",
	"person":"详细资料","info":"聊天信息","history":"查找聊天记录","saved":"我的收藏","character":"个人资料","training":"能力训练"}
var pages: Pages
var stack=[]
var section=""
var subject=""
var needle=""
var saved={}
var pinned={}
var history=[]
var reveal_id=""
var restore_thread=-1
var lookup_limit=24
var outbound={}

func clear_routes():
	outbound.clear()
	stack.clear(); section=""; subject=""; needle=""
	reveal_id=""; reveal=""; restore_thread=-1; lookup_limit=24

func new_session():
	clear_routes()
	saved.clear(); pinned.clear(); history.clear()
	tab="chat"; return_tab="chat"; return_offset=0
	queries.clear(); unread_only=false
	last_contact=""; borrowing=false

func current_frame() -> Dictionary:
	var a=phone.apps
	var y=c_scroll().scroll_vertical
	if is_instance_valid(a.chat_body): y=-1 if a.at_tail() else a.chat_scroll.scroll_vertical
	return {"tab":tab,"contact":a.contact,"section":section,"subject":subject,
		"query":needle,"y":y,"limit":lookup_limit,"history":history if section in ["info","history"] else []}

func visit_app(destination: String):
	if destination=="terminal" and phone.c.phone_facility.active(): destination="monitor"
	outbound={"page":destination,"frame":current_frame()}
	phone.open(destination)
	if phone.c.handbook.page!=destination: outbound.clear()

func linked(page: String) -> bool:
	return outbound.get("page","")==page

func return_from_app():
	var previous=outbound.frame
	outbound.clear()
	restore_frame(previous)

func redraw():
	c_scroll().scroll_vertical=0
	phone.open("juxin",false)

func push(kind: String,key: String=""):
	close_tools()
	stack.append(current_frame())
	section=kind; subject=key; needle=""; lookup_limit=24
	if kind=="wallet":
		book.reset(); tab="wallet"; section=""
	redraw()

func restore_frame(frame: Dictionary,hit: String=""):
	tab=frame.tab; section=frame.section
	subject=frame.subject; needle=frame.query; lookup_limit=frame.limit
	history=frame.history
	phone.apps.contact=frame.contact
	var conversation=section.is_empty() and tab=="chat" and not frame.contact.is_empty()
	restore_thread=frame.y if conversation and hit.is_empty() else -1
	reveal_id=hit
	redraw()
	if not conversation: restore_list(chrome,maxi(0,int(frame.y)))

func lookup_person(key: String) -> Dictionary:
	var own=phone.c.game.multiplayer.get_unique_id()
	if key=="peer:"+str(own):
		return {"key":key,"name":str(phone.c.game.local_player.name_tag),"note":"我"}
	for person in phone.apps.contacts():
		if person.key==key: return person
	return {}

func to_chat(key: String,hit: String=""):
	close_tools()
	if lookup_person(key).is_empty():
		phone.c.message("这段会话已不在当前通讯录中。"); return
	# A group member can lead through their profile to a private chat.
	# Returning to a chat already in this path must not create a loop.
	for i in range(stack.size()-1 if hit.is_empty() else -1,-1,-1):
		var entry=stack[i]
		if entry.tab=="chat" and entry.section.is_empty() and entry.contact==key:
			stack.resize(i+1)
			restore_frame(stack.pop_back(),hit)
			return
	stack.append(current_frame())
	section=""; subject=""; needle=""
	phone.apps.contact=key; tab="chat"; reveal_id=hit
	redraw()

func transfer_to(peer: int):
	if not phone.online() or not phone.c.game.players.has(peer): return
	code_scroll=c_scroll().scroll_vertical
	transfer_peer=peer; transfer_kind="receive"
	transfer_pair=phone.c.social.local_pair(peer)
	redraw()

func back():
	if close_tools() or unwind_detail(): return
	if not section.is_empty() or tab=="wallet": go("role")
	elif tab=="chat" and not phone.apps.contact.is_empty(): back_to_list()
	else: phone.open("home")

func unwind_detail() -> bool:
	if showing_code or not unavailable_code.is_empty() or transfer_peer!=0:
		back_detail()
	elif borrowing:
		borrowing=false; redraw()
	elif tab=="wallet" and not book.focus.is_empty():
		book.back(self)
	elif not stack.is_empty():
		restore_frame(stack.pop_back())
	else: return false
	return true

func open_person(key: String):
	if not lookup_person(key).is_empty(): push("person",key)

func portrait(key: String,title: String):
	var pane=sheet("PortraitSheet",332)
	var image=phone.apps.Avatar.add(pane,phone.c,key,title,216)
	image.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	var caption=phone.apps.text(pane,title,20)
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	caption.autowrap_mode=TextServer.AUTOWRAP_OFF
	caption.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	phone.apps.action(pane,"完成",close_tools).theme_type_variation=&"PhoneQuiet"

func sheet(id: String,height: int) -> VBoxContainer:
	close_tools()
	tools=Button.new(); tools.name="JuxinTools"; tools.focus_mode=Control.FOCUS_NONE
	chrome.add_child(tools); tools.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim=Glass.plate(Color("050a0eba"),14)
	for state in ["normal","hover","pressed"]: tools.add_theme_stylebox_override(state,dim)
	tools.pressed.connect(close_tools)
	var tray=PanelContainer.new(); tray.name=id
	tray.add_theme_stylebox_override("panel",Glass.plate(Color("19232c"),20,14))
	tools.add_child(tray); tray.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	tray.offset_top=-height
	var pane=VBoxContainer.new()
	pane.add_theme_constant_override("separation",10)
	tray.add_child(pane)
	var move=tray.create_tween().set_ignore_time_scale(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	move.tween_property(tray,"offset_top",-float(height),.16).from(40.-height)
	return pane

func message_menu(item: Dictionary,from_saved=false):
	var a=phone.apps
	var pane=sheet("MessageActions",322)
	var line=a.row(pane)
	var avatar=a.Avatar.add(line,phone.c,item.person,item.speaker.get_slice(" · ",0),36)
	avatar.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var title=a.text(line,item.speaker,17,Glass.MUTED)
	title.autowrap_mode=TextServer.AUTOWRAP_OFF
	title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var scroller=ScrollContainer.new()
	scroller.custom_minimum_size.y=110
	scroller.size_flags_vertical=Control.SIZE_EXPAND_FILL
	pane.add_child(scroller)
	var drag=Drag.new(); scroller.add_child(drag); drag.setup(scroller)
	a.text(scroller,item.text,18)
	var row=a.row(pane)
	row.add_theme_constant_override("separation",8)
	var options=[["copy","复制"],["star","取消收藏" if saved.has(item.id) else "收藏"]]
	if from_saved: options.append(["talk","原会话"])
	elif is_instance_valid(a.composer): options.append(["quote","引用"])
	for action in options:
		var b=a.action(row,action[1],message_action.bind(item,action[0],from_saved))
		b.name="Message_"+action[0]
		b.icon=Glass.glyph(action[0])
		b.expand_icon=true; b.add_theme_constant_override("icon_max_width",27)
		b.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP; b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_font_size_override("font_size",16); b.custom_minimum_size.y=68
		if action[0]=="star" and saved.has(item.id): b.add_theme_color_override("icon_normal_color",Glass.APRICOT)
		if action[0]=="copy": b.disabled=not DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD)
	a.action(pane,"取消",close_tools).theme_type_variation=&"PhoneQuiet"

func message_action(item: Dictionary,kind: String,from_saved: bool):
	close_tools()
	match kind:
		"copy":
			DisplayServer.clipboard_set(item.text)
			notice("已复制")
		"star":
			if not saved.erase(item.id): saved[item.id]=item.duplicate()
			if from_saved:
				var offset=c_scroll().scroll_vertical
				redraw()
				restore_list(chrome,offset)
			notice("已收藏" if saved.has(item.id) else "已取消收藏")
		"quote":
			if item.thread==phone.apps.contact and is_instance_valid(phone.apps.composer):
				phone.apps.composer.quote(item)
		"talk": to_chat(item.thread,item.id)

func notice(words: String):
	if not is_instance_valid(chrome): return
	var label=phone.apps.text(chrome,words,17)
	label.autowrap_mode=TextServer.AUTOWRAP_OFF
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.add_theme_stylebox_override("normal",Glass.plate(Color("304451f5"),17,12))
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	label.offset_left=-94; label.offset_right=94; label.offset_top=-27; label.offset_bottom=27
	var t=label.create_tween().set_ignore_time_scale(true)
	t.tween_interval(.85)
	t.tween_property(label,"modulate:a",0.,.18)
	t.tween_callback(label.queue_free)

func unread_counts() -> Dictionary:
	var services=phone.c.services
	var counts=services.unread.duplicate()
	# Older branches can leave an archived notification but no longer
	# expose that conversation in this save. Do not create phantom badges.
	var known={}
	for item in phone.c.public.get("five_day",{}).get("messages",[]):
		known[services.notifications.sms_key(item)]=true
	for alert in services.notifications.entries:
		if alert.read or not known.has(alert.key): continue
		var key="npc:"+str(alert.person)
		counts[key]=int(counts.get(key,0))+1
	return counts

func unread_total() -> int:
	var total=0
	for count in unread_counts().values(): total+=int(count)
	return total

func open_thread(key: String):
	stack.clear(); restore_thread=-1; reveal_id=""
	return_tab=tab
	return_offset=c_scroll().scroll_vertical
	phone.apps.contact=key
	tab="chat"
	c_scroll().scroll_vertical=0
	phone.open("juxin",false)

func back_to_list():
	phone.apps.contact=""
	reveal=""
	tab=return_tab
	# A read conversation should not land on an apparently empty inbox.
	if unread_only and unread_total()==0: unread_only=false
	phone.open("juxin",false)
	restore_list(chrome,return_offset)
	return_tab="chat"; return_offset=0

func restore_list(page_view: Control,offset: int):
	if offset<=0 or not is_instance_valid(page_view): return
	await page_view.get_tree().process_frame
	if is_instance_valid(page_view) and chrome==page_view:
		c_scroll().scroll_vertical=offset

func clear_chrome():
	close_tools()
	directory=null; unread_badge=null; pages=null
	balance_label=null; amount=null; send_transfer=null; amount_stamp=[]
	if is_instance_valid(content_drag): content_drag.cancel(); content_drag.get_parent().remove_child(content_drag); content_drag.queue_free()
	content_drag=null
	if is_instance_valid(chrome):
		chrome.get_parent().remove_child(chrome); chrome.queue_free()
	chrome=null
	if is_instance_valid(content_margin):
		for key in saved_margins: content_margin.add_theme_constant_override(key,int(saved_margins[key]))
	content_margin=null; saved_margins.clear()
	if phone!=null and phone.c!=null:
		phone.c.panel_body.get_parent().show()

func build_chrome():
	var c=phone.c; var a=phone.apps
	content_margin=c.panel_body.get_parent().get_parent() as MarginContainer
	for key in ["margin_top","margin_bottom","margin_left","margin_right"]: saved_margins[key]=content_margin.get_theme_constant(key)
	content_margin.add_theme_constant_override("margin_top",66)
	content_margin.add_theme_constant_override("margin_bottom",84)
	for side in ["margin_left","margin_right"]: content_margin.add_theme_constant_override(side,9)
	# Sibling of the content scroller: header, composer and tabs stay put.
	chrome=Control.new(); chrome.name="JuxinChrome"
	chrome.mouse_filter=Control.MOUSE_FILTER_IGNORE
	c.panel.add_child(chrome)
	content_drag=Drag.new(); c_scroll().add_child(content_drag); content_drag.setup(c_scroll())
	var header=HBoxContainer.new()
	header.name="JuxinHeader"; header.add_theme_constant_override("separation",10)
	chrome.add_child(header)
	header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	header.offset_bottom=50
	var selected={}
	if section.is_empty() and tab=="chat" and not showing_code and unavailable_code.is_empty() and transfer_peer==0 and not a.contact.is_empty():
		for person in a.contacts():
			if person.key==a.contact: selected=person; break
	var detail=showing_code or not unavailable_code.is_empty() or transfer_peer!=0
	var forward=tab=="wallet" or not section.is_empty() or not stack.is_empty()
	var return_button=phone.button("",back,44)
	return_button.name="JuxinBack"; Glass.circle(return_button,"back")
	return_button.tooltip_text="返回" if detail or forward or not selected.is_empty() else "主屏幕"
	return_button.accessibility_name=return_button.tooltip_text
	header.add_child(return_button)
	if selected.is_empty():
		var caption=TITLES[section if not section.is_empty() else tab]
		if showing_code or not unavailable_code.is_empty(): caption=CODES[code_kind][0]
		elif transfer_peer!=0: caption="转账" if transfer_kind=="receive" else "收款请求"
		elif borrowing: caption="借款与抵押"
		elif tab=="wallet" and not book.focus.is_empty(): caption="账单详情"
		if section=="info" and subject=="team" and not detail: caption="群聊信息"
		var title=a.text(header,caption,22)
		title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		title.autowrap_mode=TextServer.AUTOWRAP_OFF
		title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	else:
		var identity=a.row(header)
		identity.name="JuxinChatIdentity"
		identity.add_theme_constant_override("separation",11)
		a.chat_avatar(identity,str(selected.key),str(selected.name),42,push.bind("info",a.contact)).size_flags_vertical=Control.SIZE_SHRINK_CENTER
		var summary=VBoxContainer.new()
		summary.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		summary.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		summary.add_theme_constant_override("separation",0); identity.add_child(summary)
		var title=a.text(summary,str(selected.name).get_slice(" · ",0),19)
		title.add_theme_font_override("font",Glass.emphasis())
		var note=a.text(summary,str(selected.note),14,Glass.MUTED)
		for text in [title,note]:
			text.autowrap_mode=TextServer.AUTOWRAP_OFF
			text.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	if not selected.is_empty():
		var info=phone.button("",push.bind("info",a.contact),44)
		info.name="JuxinChatInfo"; info.tooltip_text="聊天信息"; info.accessibility_name=info.tooltip_text
		Glass.circle(info,"more"); header.add_child(info)
	elif transfer_peer==0 and section.is_empty() and not borrowing:
		var plus=phone.button("",show_tools,44); plus.name="JuxinPlus"
		plus.tooltip_text="扫一扫与二维码"; plus.accessibility_name=plus.tooltip_text
		Glass.circle(plus,"plus"); header.add_child(plus)
		plus.add_theme_color_override("icon_normal_color",Glass.GREEN)
	var close=phone.button("",c.close_panel,44)
	Glass.circle(close,"close"); close.tooltip_text="收起手机"; header.add_child(close)
	c.panel_body.get_node("PhoneAppHeader").hide()
	if not selected.is_empty() or detail or forward:
		content_margin.add_theme_constant_override("margin_bottom",10)
		return
	make_tabs()

func make_tabs():
	var a=phone.apps
	var footer=VBoxContainer.new()
	footer.name="JuxinBottomTabs"; chrome.add_child(footer)
	footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	footer.offset_top=-72; footer.add_theme_constant_override("separation",5)
	footer.add_child(HSeparator.new())
	var nav=a.row(footer); nav.add_theme_constant_override("separation",4)
	for item in TABS:
		var active=tab==item[0]
		var button=a.action(nav,item[1],go.bind(item[0]))
		button.name="JuxinTab_"+item[0]
		button.theme_type_variation=&"PhoneQuiet"
		button.custom_minimum_size.y=66
		button.icon=Glass.glyph(item[2])
		button.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		button.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP
		button.add_theme_constant_override("icon_max_width",31)
		button.add_theme_constant_override("v_separation",1)
		button.add_theme_font_size_override("font_size",14)
		var color=Glass.GREEN if active else Glass.MUTED
		button.add_theme_color_override("font_color",color)
		button.add_theme_color_override("icon_normal_color",color)
		if active:
			button.accessibility_description="已选中"
			button.add_theme_font_override("font",Glass.emphasis())
		if item[0]=="chat":
			unread_badge=Glass.badge(button,0)
			unread_badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
			unread_badge.offset_left=-39; unread_badge.offset_right=-13
			unread_badge.offset_top=0; unread_badge.offset_bottom=23
			update_badge()

func update_badge():
	if not is_instance_valid(unread_badge): return
	badge_revision=phone.c.services.revision
	var count=unread_total()
	unread_badge.text="99+" if count>99 else str(count)
	unread_badge.visible=count>0

func close_tools() -> bool:
	if not is_instance_valid(tools): return false
	tools.get_parent().remove_child(tools)
	tools.queue_free(); tools=null
	return true

func show_tools():
	if close_tools(): return
	# The tray stays on the glass. Tapping outside dismisses it without
	# replacing a conversation, a draft or the scroll position underneath.
	var column=sheet("ShareTray",246)
	var scan=tray_key(column,"scan","扫一扫",Color("a8e1c4"))
	scan.custom_minimum_size.y=88
	scan.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
	var deck=phone.apps.Glass.style("button",16).duplicate()
	deck.bg_color=Color("223e38"); deck.content_margin_left=32
	scan.add_theme_stylebox_override("normal",deck)
	scan.grab_focus()
	var codes=phone.apps.row(column)
	for kind in ["friend","receive","pay"]:
		var key=tray_key(codes,kind,CODES[kind][0],CODES[kind][2])
		key.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP; key.custom_minimum_size.y=112
		key.add_theme_constant_override("v_separation",10)

func tray_key(parent: Control,kind: String,title: String,tone: Color) -> Button:
	var key=Button.new(); key.name="Juxin_"+kind; key.text=title
	key.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	key.size_flags_horizontal=Control.SIZE_EXPAND_FILL; key.icon=phone.apps.Glass.glyph("share_"+kind)
	key.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER; key.expand_icon=true
	key.add_theme_constant_override("h_separation",14)
	key.add_theme_constant_override("icon_max_width",46)
	key.add_theme_font_size_override("font_size",22 if kind=="scan" else 18)
	for state in ["normal","hover","pressed","focus"]: key.add_theme_color_override("icon_"+state+"_color",tone)
	key.pressed.connect(share.bind(kind))
	parent.add_child(key)
	return key

func share(kind: String):
	close_tools()
	if kind=="scan":
		showing_code=false; world_show=false; unavailable_code=""; transfer_peer=0
		phone.open("scan")
	else: show_code(kind)

func conversation_workspace() -> VBoxContainer:
	c_scroll().hide()
	var workspace=VBoxContainer.new(); workspace.name="JuxinChatWorkspace"; workspace.add_theme_constant_override("separation",8); chrome.add_child(workspace)
	workspace.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); workspace.offset_top=66; workspace.offset_left=5; workspace.offset_right=-5; workspace.offset_bottom=-2
	return workspace
func go(value: String):
	clear_routes()
	borrowing=false
	phone.apps.contact=""
	return_tab="chat"; return_offset=0
	if value==tab: queries.erase(value); unread_only=false
	book.reset()
	(c_scroll() as ScrollContainer).scroll_vertical=0
	last_contact=""
	tab=value; showing_code=false; world_show=false; unavailable_code=""; transfer_peer=0; phone.open("juxin",false)
func c_scroll() -> ScrollContainer: return phone.c.panel_body.get_parent() as ScrollContainer
func page():
	var a=phone.apps; var c=phone.c
	network_seen=phone.online()
	# Every view, including offline, QR and transfer views, consumes this revision.
	# Otherwise tick() replaces its controls between mouse press and release.
	last_revision=c.social.revision
	gifts_stamp=hash(c.social.own.get("packets",[]))
	code_texture=null
	build_chrome()
	if not unavailable_code.is_empty(): unavailable_code_page(); return
	if showing_code: code_page(); return
	if transfer_peer!=0: transfer_page(); return
	if section=="character":
		c.character_panel.c=c
		c.character_panel.page(phone)
		return
	if section=="training":
		training_stamp=hash([c.social.cents(),c.public.get("upgrades",{})])
		a.upgrades()
		return
	if not section.is_empty() or tab in ["role","discover"]:
		pages=Pages.new(); pages.mount(self)
		return
	match tab:
		"chat":
			a.messages()
		"contacts": show_directory(true)
		"wallet": wallet()

func show_directory(people: bool=false):
	directory=Directory.new()
	directory.mount(self,people)

func wallet():
	if borrowing:
		Finance.loans(self)
	else: balance_label=book.build(self)

func borrow_page():
	borrowing=true
	c_scroll().scroll_vertical=0
	phone.open("juxin",false)

func back_detail():
	var code=showing_code or not unavailable_code.is_empty() or transfer_peer!=0
	showing_code=false; world_show=false; unavailable_code=""; transfer_peer=0
	phone.open("juxin",false)
	if code: restore_list(chrome,code_scroll)

func show_code(kind: String):
	if not showing_code and unavailable_code.is_empty(): code_scroll=c_scroll().scroll_vertical
	c_scroll().scroll_vertical=0
	code_kind=kind; transfer_peer=0; world_show=false
	if not phone.online():
		showing_code=false; unavailable_code=kind; phone.open("juxin",false); return
	unavailable_code=""
	showing_code=true; world_show=false; code_kind=kind; transfer_peer=0
	phone.c.social.request("pose",kind); phone.open("juxin",false)
func unavailable_code_page():
	var a=phone.apps; var c=phone.c
	a.card(c.panel_body,"好友二维码需要联网" if unavailable_code=="friend" else "二维码需要联网","连接已修好的 Wi-Fi，或使用已购买的蜂窝时长包。联网后会自动显示二维码。")
	a.action(c.panel_body,"网络设置",func(): phone.settings.navigate("network"),"settings")
func refresh_code():
	var c=phone.c
	var id=c.game.multiplayer.get_unique_id()
	var value=c.social.payload(id,code_kind)
	# Don't show a machine-readable placeholder before the host confirms
	# this player's pose. The on-screen and in-world codes must agree.
	var ready=c.social.verify_code(value,code_kind)==id
	code_texture.texture=c.social.QR.texture(value) if ready else null
	present_code.disabled=not ready
	present_code.text="举着手机回到现场" if ready else "正在接通…"

func code_page():
	var a=phone.apps; var c=phone.c
	var work=conversation_workspace()
	work.name="CodeWallet"
	work.alignment=BoxContainer.ALIGNMENT_CENTER
	work.add_theme_constant_override("separation",12)
	var id=c.game.multiplayer.get_unique_id()
	var identity=a.row(work)
	identity.alignment=BoxContainer.ALIGNMENT_CENTER
	var who=c.social.player_name(id)
	a.Avatar.add(identity,c,"peer:"+str(id),who,44)
	var owner_name=a.text(identity,who,20)
	owner_name.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	owner_name.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	owner_name.autowrap_mode=TextServer.AUTOWRAP_OFF
	owner_name.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	owner_name.custom_minimum_size.x=minf(302,owner_name.get_theme_font("font").get_string_size(who,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x+4)
	var ticket=PanelContainer.new()
	var paper=StyleBoxFlat.new()
	paper.bg_color=Color.WHITE; paper.set_corner_radius_all(16); paper.set_content_margin_all(9)
	ticket.add_theme_stylebox_override("panel",paper)
	ticket.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	work.add_child(ticket)
	code_texture=TextureRect.new(); code_texture.name="JuxinQRCode"
	code_texture.custom_minimum_size=Vector2(222,222)
	code_texture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	code_texture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	code_texture.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	ticket.add_child(code_texture)
	var hints=a.row(work)
	hints.add_theme_constant_override("separation",6)
	for kind in CODES:
		var pick=a.action(hints,CODES[kind][0],show_code.bind(kind))
		pick.name="CodePicker_"+kind
		pick.disabled=kind==code_kind
		if pick.disabled:
			pick.add_theme_color_override("font_disabled_color",Glass.GREEN)
			pick.add_theme_stylebox_override("disabled",Glass.plate(Color("173d36"),12,7))
		else: pick.theme_type_variation=&"PhoneQuiet"
	var hint=a.text(work,CODES[code_kind][1],17,CODES[code_kind][2])
	hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	present_code=phone.button("",func(): world_show=true; c.close_panel())
	present_code.name="ShowHandset"; present_code.theme_type_variation="PhoneMint"
	present_code.custom_minimum_size=Vector2(318,54); present_code.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	present_code.icon=a.Glass.glyph("share_raise"); present_code.expand_icon=true
	present_code.add_theme_constant_override("icon_max_width",32)
	present_code.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
	present_code.add_theme_font_size_override("font_size",20)
	work.add_child(present_code)
	refresh_code()

func scanned(result: Dictionary):
	clear_routes(); phone.apps.contact=""
	var c=phone.c
	if result.kind=="friend":
		c.social.request("friend",result.payload)
		queries.erase("contacts")
		last_contact="peer:"+str(result.peer)
		tab="contacts"; transfer_peer=0
	else:
		transfer_peer=int(result.peer); transfer_kind=result.kind; scanned_code=result.payload; tab="wallet"
		transfer_pair=str(result.get("payment_pair",""))
	showing_code=false; world_show=false; phone.open("juxin",false)
func transfer_page():
	var a=phone.apps; var c=phone.c
	var work=conversation_workspace()
	work.name="PeerTransfer"; work.alignment=BoxContainer.ALIGNMENT_CENTER
	work.add_theme_constant_override("separation",14)
	var other=c.social.player_name(transfer_peer)
	var header=a.row(work)
	a.Avatar.add(header,c,"peer:"+str(transfer_peer),other,58)
	var to=VBoxContainer.new(); to.size_flags_horizontal=Control.SIZE_EXPAND_FILL; header.add_child(to)
	a.text(to,"向对方转账" if transfer_kind=="receive" else "请对方付款",16,a.MUTED)
	var who=a.text(to,other,22)
	who.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS; who.autowrap_mode=TextServer.AUTOWRAP_OFF
	var bill=a.card(work)
	var line=a.row(bill)
	var unit=a.text(line,"¥",32,a.ACCENT); unit.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	unit.custom_minimum_size.x=32; unit.autowrap_mode=TextServer.AUTOWRAP_OFF
	unit.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; unit.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	amount=LineEdit.new(); amount.name="JuxinTransferAmount"; amount.placeholder_text="0.00"
	amount.virtual_keyboard_type=LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
	amount.max_length=12; amount.custom_minimum_size.y=68; amount.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	amount.add_theme_font_size_override("font_size",30); line.add_child(amount)
	var funds=a.row(bill)
	a.text(funds,"可用零钱",16,a.MUTED)
	balance_label=a.text(funds,c.social.formatted(),18)
	balance_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	error_label=a.text(work,"",16,Color("ffb5ae"))
	var buttons=a.row(work)
	var cancel=phone.button("取消",back_detail,102)
	cancel.icon=null; buttons.add_child(cancel)
	send_transfer=phone.button("转账" if transfer_kind=="receive" else "发起收款",submit_transfer)
	send_transfer.name="JuxinSend"; send_transfer.icon=null
	send_transfer.custom_minimum_size.y=56; send_transfer.theme_type_variation="PhoneMint"
	buttons.add_child(send_transfer)
	amount.text_changed.connect(func(_text): refresh_amount())
	refresh_amount()

func refresh_amount():
	var cents=phone.c.social.cents()
	var current=[amount.text,cents]
	if current==amount_stamp: return
	amount_stamp=current
	var value=Finance.Bank.amount(amount.text)
	var empty=amount.text.strip_edges().is_empty()
	var pay=transfer_kind=="receive"
	var issue=""
	if not empty:
		if value<=0: issue="请输入大于零的金额，最多两位小数。"
		elif value>100000000: issue="单笔金额不能超过 ¥1,000,000。"
		elif pay and value>cents: issue="零钱不足，还差 "+Finance.Cash.money(value-cents)
	send_transfer.disabled=empty or not issue.is_empty()
	error_label.add_theme_color_override("font_color",Glass.GREEN if issue.is_empty() else Glass.DANGER)
	if empty: error_label.text=""
	elif not issue.is_empty(): error_label.text=issue
	elif pay: error_label.text="转账后零钱 "+Finance.Cash.money(cents-value)
	else: error_label.text="对方确认后，收款 "+Finance.Cash.money(value)

func submit_transfer():
	if transfer_pair.is_empty() or transfer_pair!=phone.c.social.local_pair(transfer_peer):
		transfer_error("联系人状态有变，请重新选择。"); return
	var value=Finance.Bank.amount(amount.text)
	if value<=0: transfer_error("请输入有效金额，最多两位小数。"); return
	if value>100000000: transfer_error("单笔金额不能超过 ¥1,000,000。"); return
	if transfer_kind=="receive" and value>phone.c.social.cents(): transfer_error("零钱余额不足。"); return
	var pane=sheet("ReviewTransfer",271)
	var a=phone.apps
	var title="确认转账" if transfer_kind=="receive" else "确认发起收款"
	a.text(pane,title,19,Glass.MUTED).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var recipient=phone.c.social.player_name(transfer_peer)
	var who=a.text(pane,("转给  " if transfer_kind=="receive" else "向其收款  ")+recipient,20)
	who.autowrap_mode=TextServer.AUTOWRAP_OFF; who.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	who.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	a.text(pane,Finance.Cash.money(value),32).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var confirm=a.action(pane,title,confirm_transfer.bind(transfer_peer,recipient,value))
	confirm.name="JuxinTransferConfirm"; confirm.custom_minimum_size.y=48
	confirm.theme_type_variation=&"PhoneMint"
	a.action(pane,"返回修改",close_tools).theme_type_variation=&"PhoneQuiet"

func confirm_transfer(peer: int,recipient: String,value: int):
	close_tools()
	if peer!=transfer_peer or not is_instance_valid(amount) or value!=Finance.Bank.amount(amount.text): return
	var c=phone.c
	if not phone.online() or not c.game.players.has(peer) or recipient!=c.social.player_name(peer) or transfer_pair.is_empty() or transfer_pair!=c.social.local_pair(peer):
		transfer_error("联系人状态有变，请重新核对。"); return
	if transfer_kind=="receive":
		if value>c.social.cents(): transfer_error("零钱余额不足。"); return
		var nonce=Crypto.new().generate_random_bytes(12).hex_encode()
		c.social.request("transfer",str(peer)+"|"+str(value)+"|"+nonce)
	else:
		if c.social.verify_code(scanned_code,"pay")!=peer:
			transfer_error("付款码已更新，请重新扫码。"); return
		c.social.request("collect",scanned_code+"|"+str(value))
	back_detail()

func transfer_error(text: String):
	error_label.text=text; phone.c.game.sound.ui("error")
func tick():
	var online=phone.online()
	if network_seen!=online:
		# An outage changes send availability, not the active editor. Rebuilding
		# it would drop keyboard, IME and pad focus in the middle of a draft.
		var lookup=is_instance_valid(pages) and is_instance_valid(pages.field)
		if phone.c.active and (is_instance_valid(phone.apps.composer) or is_instance_valid(directory) or lookup):
			network_seen=online
			if is_instance_valid(directory): directory.refresh()
			elif is_instance_valid(phone.apps.composer): phone.apps.sync_composer()
		else:
			if online and not unavailable_code.is_empty(): show_code(unavailable_code); return
			if not online and showing_code: unavailable_code=code_kind
			showing_code=false; transfer_peer=0; phone.open("juxin",false); return
	if transfer_peer!=0 and not phone.c.game.players.has(transfer_peer):
		back_detail()
		return
	if is_instance_valid(tools): return
	if badge_revision!=phone.c.services.revision: update_badge()
	# The host assigns the QR nonce asynchronously for clients. Refresh the
	# texture when its reply arrives without replacing the QR page's buttons.
	if showing_code and is_instance_valid(code_texture) and last_revision!=phone.c.social.revision:
		refresh_code(); last_revision=phone.c.social.revision
	if is_instance_valid(balance_label): balance_label.text=phone.c.social.formatted()
	if is_instance_valid(pages):
		pages.tick()
		return
	if section=="training":
		var c=phone.c
		if training_stamp!=hash([c.social.cents(),c.public.get("upgrades",{})]): phone.open("juxin",false)
		return
	if section=="character": return
	if tab=="chat" and not showing_code and transfer_peer==0:
		var stamp=hash(phone.c.social.own.get("packets",[]))
		if stamp!=gifts_stamp:
			gifts_stamp=stamp
			if is_instance_valid(directory): directory.refresh()
			else: phone.apps.refresh_chat()
		if is_instance_valid(phone.apps.chat_body):
			if phone.apps.chat_revision!=phone.c.services.revision or phone.apps.delivery_changed(): phone.apps.refresh_chat()
			phone.apps.sync_composer()
	if is_instance_valid(directory):
		if phone.apps.contact_signature!=phone.apps.contacts_revision():
			directory.refresh()
		last_revision=phone.c.social.revision
		return
	if transfer_peer!=0 and is_instance_valid(amount):
		refresh_amount()
		return
	if is_instance_valid(phone.apps.entry) and phone.apps.entry.has_focus(): return
	if last_revision!=phone.c.social.revision and tab in ["wallet","contacts"]: phone.open("juxin",false)
