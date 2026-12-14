extends RefCounted
var phone
var tab="chat"
var role_page="profile"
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
var transfer_kind="receive"
var scanned_code=""
var amount: LineEdit
var error_label: Label
var balance_label: Label
var last_revision=-1
var network_seen=false
var chrome: Control
var content_margin: MarginContainer
var saved_margins={}
var content_drag: Node
const Icons=preload("res://scripts/campaign/phone_juxin_icons.gd")
const Drag=preload("res://scripts/campaign/phone_drag_scroll.gd")
const TABS=[["chat","聊天","TalkBubble"],["contacts","联系人","TwoPlayer"],["role","角色","Player"],["wallet","钱包","wallet"]]

func clear_chrome():
	close_tools()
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
	for key in ["margin_top","margin_bottom"]: saved_margins[key]=content_margin.get_theme_constant(key)
	content_margin.add_theme_constant_override("margin_top",64)
	content_margin.add_theme_constant_override("margin_bottom",90)
	# Sibling of the content scroller: the header and navigation never scroll away.
	chrome=Control.new(); chrome.name="JuxinChrome"; chrome.mouse_filter=Control.MOUSE_FILTER_IGNORE; c.panel.add_child(chrome); chrome.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content_drag=Drag.new(); c_scroll().add_child(content_drag); content_drag.setup(c_scroll())
	var header=HBoxContainer.new(); header.name="JuxinHeader"; header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE); header.offset_bottom=48; header.add_theme_constant_override("separation",10); chrome.add_child(header)
	var selected={}
	if tab=="chat" and not showing_code and transfer_peer==0:
		for person in a.contacts():
			if person.key==a.contact: selected=person; break
	var back=phone.button("",func():
		if showing_code or not unavailable_code.is_empty() or transfer_peer!=0: go(tab)
		elif not selected.is_empty(): a.contact=""; phone.open("juxin",false)
		else: phone.open("home"),44)
	back.name="JuxinBack"; a.Glass.circle(back,"back"); back.tooltip_text="返回" if showing_code or not unavailable_code.is_empty() or transfer_peer!=0 else "返回联系人" if not selected.is_empty() else "主屏幕"; header.add_child(back)
	if selected.is_empty():
		var title=a.text(header,CODES[code_kind][0] if showing_code else "巨信",22); title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	else:
		var identity=HBoxContainer.new(); identity.name="JuxinChatIdentity"; identity.size_flags_horizontal=Control.SIZE_EXPAND_FILL; identity.add_theme_constant_override("separation",10); header.add_child(identity)
		a.Avatar.add(identity,c,str(selected.key),str(selected.name),38)
		var summary=VBoxContainer.new(); summary.size_flags_horizontal=Control.SIZE_EXPAND_FILL; summary.add_theme_constant_override("separation",0); identity.add_child(summary)
		var title=a.text(summary,str(selected.name).get_slice(" · ",0),20); title.autowrap_mode=TextServer.AUTOWRAP_OFF; title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		a.text(summary,str(selected.note),12,a.MUTED)
	var plus=phone.button("",show_tools,44); plus.name="JuxinPlus"
	plus.tooltip_text="扫一扫与二维码"; a.Glass.circle(plus,"plus"); header.add_child(plus)
	var close=phone.button("",c.close_panel,44); a.Glass.circle(close,"close"); close.tooltip_text="收起手机"; header.add_child(close)
	var footer=VBoxContainer.new(); footer.name="JuxinBottomTabs"; footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE); footer.offset_top=-76; footer.add_theme_constant_override("separation",4); chrome.add_child(footer)
	footer.add_child(HSeparator.new())
	var nav=a.row(footer); nav.add_theme_constant_override("separation",0)
	for item in TABS:
		var b=Button.new(); b.name="JuxinTab_"+item[0]; b.custom_minimum_size=Vector2(0,68); b.size_flags_horizontal=Control.SIZE_EXPAND_FILL; b.tooltip_text=item[1]; b.pressed.connect(go.bind(item[0])); nav.add_child(b)
		for state in ["normal","hover","pressed","focus"]: b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		var stack=VBoxContainer.new(); stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); stack.offset_top=5; stack.mouse_filter=Control.MOUSE_FILTER_IGNORE; stack.add_theme_constant_override("separation",3); b.add_child(stack)
		var icon=TextureRect.new(); icon.name="JuxinTabIcon_"+item[0]; icon.texture=Icons.texture(item[2]); icon.custom_minimum_size=Vector2(Icons.SIZE); icon.size_flags_horizontal=Control.SIZE_SHRINK_CENTER; icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED; icon.mouse_filter=Control.MOUSE_FILTER_IGNORE; stack.add_child(icon)
		var label=a.text(stack,item[1],13,a.ACCENT if tab==item[0] else a.MUTED); label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		icon.modulate=a.ACCENT if tab==item[0] else a.MUTED
	c.panel_body.get_node("PhoneAppHeader").hide()
	# The generic app separator belongs to the scrolling header.
	for node in c.panel_body.get_children():
		if node is HSeparator: node.hide()

func close_tools() -> bool:
	if not is_instance_valid(tools): return false
	tools.get_parent().remove_child(tools)
	tools.queue_free(); tools=null
	return true

func show_tools():
	if close_tools(): return
	# The tray stays on the glass. Tapping outside dismisses it without
	# replacing a conversation, a draft or the scroll position underneath.
	tools=Button.new(); tools.name="JuxinTools"; tools.focus_mode=Control.FOCUS_NONE
	chrome.add_child(tools); tools.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim=StyleBoxFlat.new(); dim.bg_color=Color("0b0c10d4"); dim.set_corner_radius_all(12)
	for state in ["normal","hover","pressed"]: tools.add_theme_stylebox_override(state,dim)
	tools.pressed.connect(close_tools)
	var sheet=PanelContainer.new(); sheet.name="ShareTray"
	sheet.add_theme_stylebox_override("panel",phone.apps.Glass.style("base",14))
	tools.add_child(sheet); sheet.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	sheet.offset_top=-246
	var column=VBoxContainer.new(); column.add_theme_constant_override("separation",12); sheet.add_child(column)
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
	var motion=sheet.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	motion.tween_property(sheet,"offset_top",-246.,.16).from(-192.)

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
	workspace.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); workspace.offset_top=60; workspace.offset_bottom=-84
	return workspace
func go(value: String):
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
	code_texture=null
	build_chrome()
	if not unavailable_code.is_empty(): unavailable_code_page(); return
	if showing_code: code_page(); return
	if transfer_peer!=0: transfer_page(); return
	if tab=="contacts" and not phone.online(): a.offline(); return
	match tab:
		"chat":
			a.messages()
		"contacts":
			var title=a.row(c.panel_body)
			a.text(title,"联系人",23).vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			var mine=phone.button("好友码",show_code.bind("friend"),128)
			mine.icon=a.Glass.glyph("share_friend"); mine.expand_icon=true
			mine.add_theme_constant_override("icon_max_width",24)
			title.add_child(mine)
			var people=a.contacts()
			var matched=people.filter(func(person): return person.key==last_contact)
			if not matched.is_empty():
				people.erase(matched[0]); people.push_front(matched[0])
			for person in people:
				var line=a.row(c.panel_body)
				var id=int(str(person.key).trim_prefix("peer:")) if str(person.key).begins_with("peer:") else 0
				var added=id!=0 and person.key==last_contact and c.social.own.get("friends",[]).any(func(f):return int(f.get("peer",0))==id)
				a.contact_row(line,person,added)
				if id>0:
					var send=phone.button("转账",func(): transfer_peer=id; transfer_kind="receive"; phone.open("juxin",false),76)
					send.name="TransferTo_"+str(id); send.icon=null; send.autowrap_mode=TextServer.AUTOWRAP_OFF
					send.add_theme_font_size_override("font_size",16)
					line.add_child(send)
		"role":
			var controls=a.row(c.panel_body); a.action(controls,"资料",func(): role_page="profile"; phone.open("juxin",false)); a.action(controls,"训练",func(): role_page="training"; phone.open("juxin",false)); a.action(controls,"好友码",show_code.bind("friend"))
			if role_page=="training": a.upgrades()
			else: c.character_panel.c=c; c.character_panel.page(phone)
		"wallet": wallet()
func wallet():
	var a=phone.apps; var c=phone.c
	var balance=a.card(c.panel_body,"我的零钱")
	balance_label=a.text(balance,c.social.formatted(),40,a.ACCENT)
	var buttons=a.row(balance); a.action(buttons,"支付",show_code.bind("pay")).disabled=not phone.online(); a.action(buttons,"收款",show_code.bind("receive")).disabled=not phone.online()
	for item in c.social.pending:
		var body=a.card(c.panel_body,item.name+" 请求收款",c.social.Accounts.money(int(item.cents)))
		var row=a.row(body); a.action(row,"确认支付",func(): c.social.request("approve",str(item.id))); a.action(row,"拒绝",func(): c.social.request("decline",str(item.id)))
	for item in c.social.own.get("ledger",[]):
		var body=a.card(c.panel_body,str(item.title)); var row=a.row(body)
		a.text(row,("＋" if int(item.delta)>0 else "−")+c.social.Accounts.money(absi(int(item.delta))),23,a.ACCENT if int(item.delta)>0 else a.INK)
		a.text(body,"余额 "+c.social.Accounts.money(int(item.balance)),13,a.MUTED)
	if c.social.own.get("ledger",[]).is_empty(): a.text(c.panel_body,"暂无交易记录",16,a.MUTED)
func show_code(kind: String):
	c_scroll().scroll_vertical=0
	tab="role" if kind=="friend" else "wallet"
	code_kind=kind; transfer_peer=0; world_show=false
	if not phone.online():
		showing_code=false; unavailable_code=kind; phone.open("juxin",false); return
	unavailable_code=""
	showing_code=true; world_show=false; code_kind=kind; transfer_peer=0
	phone.c.social.request("pose",kind); phone.open("juxin",false)
func unavailable_code_page():
	var a=phone.apps; var c=phone.c
	a.action(c.panel_body,"返回",func(): unavailable_code=""; phone.open("juxin",false),"back")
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
	var hint=a.text(work,CODES[code_kind][1],17,CODES[code_kind][2])
	hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	present_code=phone.button("",func(): world_show=true; c.close_panel())
	present_code.name="ShowHandset"; present_code.theme_type_variation="PhonePrimary"
	present_code.custom_minimum_size=Vector2(318,54); present_code.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	present_code.icon=a.Glass.glyph("share_raise"); present_code.expand_icon=true
	present_code.add_theme_constant_override("icon_max_width",32)
	present_code.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
	present_code.add_theme_font_size_override("font_size",20)
	work.add_child(present_code)
	refresh_code()

func scanned(result: Dictionary):
	var c=phone.c
	if result.kind=="friend":
		c.social.request("friend",result.payload)
		last_contact="peer:"+str(result.peer)
		tab="contacts"; transfer_peer=0
	else: transfer_peer=int(result.peer); transfer_kind=result.kind; scanned_code=result.payload; tab="wallet"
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
	amount.max_length=12; amount.custom_minimum_size.y=68; amount.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	amount.add_theme_font_size_override("font_size",30); line.add_child(amount)
	var funds=a.row(bill)
	a.text(funds,"可用零钱",16,a.MUTED)
	balance_label=a.text(funds,c.social.formatted(),18)
	balance_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	error_label=a.text(work,"",16,Color("ffb5ae"))
	var buttons=a.row(work)
	var cancel=phone.button("取消",go.bind("wallet"),102)
	cancel.icon=null; buttons.add_child(cancel)
	var send=phone.button("确认转账" if transfer_kind=="receive" else "请求对方确认付款",submit_transfer)
	send.name="JuxinSend"; send.icon=null; send.custom_minimum_size.y=56; send.theme_type_variation="PhonePrimary"
	buttons.add_child(send)
func submit_transfer():
	var clean=amount.text.strip_edges(); var pieces=clean.split(".")
	if pieces.size()>2 or pieces[0].is_empty() or not pieces[0].is_valid_int() or clean.begins_with("-") or clean.begins_with("+") or (pieces.size()==2 and (pieces[1].length()>2 or pieces[1].is_empty() or not pieces[1].is_valid_int())): transfer_error("请输入有效金额，最多两位小数。"); return
	var value=int(pieces[0])*100+(int((pieces[1]+"00").left(2)) if pieces.size()==2 else 0)
	if value<=0 or value>100000000: transfer_error("请输入大于零的金额。"); return
	if transfer_kind=="receive" and value>phone.c.social.cents(): transfer_error("零钱余额不足。"); return
	var nonce=Crypto.new().generate_random_bytes(12).hex_encode()
	phone.c.social.request("transfer",str(transfer_peer)+"|"+str(value)+"|"+nonce) if transfer_kind=="receive" else phone.c.social.request("collect",scanned_code+"|"+str(value))
	transfer_peer=0; phone.open("juxin",false)
func transfer_error(text: String):
	error_label.text=text; phone.c.game.sound.ui("error")
func tick():
	if network_seen!=phone.online():
		if phone.online() and not unavailable_code.is_empty(): show_code(unavailable_code); return
		if not phone.online() and showing_code and code_kind=="friend": unavailable_code="friend"
		showing_code=false; transfer_peer=0; phone.open("juxin",false); return
	if transfer_peer!=0 and not phone.c.game.players.has(transfer_peer):
		go(tab)
		return
	if is_instance_valid(tools): return
	# The host assigns the QR nonce asynchronously for clients. Refresh the
	# texture when its reply arrives without replacing the QR page's buttons.
	if showing_code and is_instance_valid(code_texture) and last_revision!=phone.c.social.revision:
		refresh_code(); last_revision=phone.c.social.revision
	if is_instance_valid(balance_label): balance_label.text=phone.c.social.formatted()
	if tab=="chat" and not showing_code and transfer_peer==0:
		if phone.apps.chat_revision!=phone.c.services.revision: phone.apps.refresh_chat()
		if not is_instance_valid(phone.apps.chat_body) and phone.apps.contact_signature!=phone.apps.contacts_revision(): phone.open("juxin",false); return
	if transfer_peer!=0 and is_instance_valid(amount): return
	if is_instance_valid(phone.apps.entry) and phone.apps.entry.has_focus(): return
	if last_revision!=phone.c.social.revision and tab in ["wallet","contacts"]: phone.open("juxin",false)
