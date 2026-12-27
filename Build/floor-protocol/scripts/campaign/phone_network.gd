extends RefCounted
const Reserve=preload("res://scripts/campaign/five_day_reserve.gd")
const MINT=Color("9bddb7")
var provisions={}
var radio_bars={}
var local_hint: Label
var remote_hint: Label
var phone
var member_signature=0
var stat_labels={}
var pending_id=0
var pending_ban=false
var invite_field: LineEdit
var address_choice: OptionButton
var map_key: Button
var settings_key: Button
var mapping_state=[]

func signature() -> int:
	var g=phone.c.game
	return hash([g.roster,g.practice,g.network_session.bans if g.authority else {},phone.c.public.get("housing",{}),phone.c.public.get("team_requirements",{})])

func panel_size() -> Vector2:
	var g=phone.c.game
	var extended=g.roster.size()>2 or pending_id>1 or (g.authority and not g.network_session.bans.is_empty())
	return Vector2(1288 if g.roster.size()>1 else 978,806 if extended else 680 if g.authority and not g.practice else 610 if g.authority else 538)

func page():
	var c=phone.c; var g=c.game; var ui=phone.apps; var session=g.network_session
	stat_labels.clear(); radio_bars.clear(); provisions.clear()
	var spread=ui.row(c.panel_body)
	spread.add_theme_constant_override("separation",26)
	var roster=VBoxContainer.new(); roster.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	roster.add_theme_constant_override("separation",16)
	spread.add_child(roster)
	var desk=VBoxContainer.new(); desk.custom_minimum_size.x=456
	desk.add_theme_constant_override("separation",16)
	spread.add_child(desk)
	var strip=ui.row(roster); strip.name="NetworkRosterTitle"
	var title=ui.text(strip,"同住人" if c.active else "值班组",24)
	title.autowrap_mode=TextServer.AUTOWRAP_OFF; title.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	var seats=Control.new(); seats.custom_minimum_size=Vector2(142,40); strip.add_child(seats)
	var present=g.roster.size()
	seats.draw.connect(func():
		for i in 8:
			seats.draw_circle(Vector2(8+18*i,20),5,MINT if i<present else Color("505456")))
	var summary=ui.text(strip,"%s / 8"%present,19,MINT); summary.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	summary.autowrap_mode=TextServer.AUTOWRAP_OFF; summary.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	var header=ui.text(strip,("到房主的连接    /    " if present>1 else "")+"协议  %s"%g.NETWORK_PROTOCOL,16,ui.MUTED)
	header.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT; header.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var grid=ui.grid(roster,340); grid.name="NetworkPlayerGrid"
	var ids=g.roster.keys(); ids.sort()
	for id in ids:
		resident(grid,id)
	if c.paper_ghost.offered(c):
		mask_option(roster)
	if c.active and c.Layout.active(c):
		var supply=ui.card(desk,"过夜储备")
		var needs=c.public.get("team_requirements",{})
		for item in ["bread","water"]:
			stock(supply,item,int(needs.get(item,g.players.size()*2)))
	if g.practice:
		var single=ui.card(desk,"独自值守","同伴加入后，从你现在的进度继续。")
		var invite=ui.action(single,"打开房间",func():
			if session.open_session(): phone.open("network",false),"network")
		invite.name="NetworkEnableSession"; invite.theme_type_variation="PhonePrimary"
	else:
		invitation(desk)
	if pending_id>1 and g.authority and g.roster.has(pending_id):
		var confirm_card=ui.card(c.panel_body,("封禁 " if pending_ban else "剔出 ")+str(g.roster[pending_id].name))
		confirm_card.name="NetworkModerationConfirm"
		ui.text(confirm_card,"该客户端会被断开，并在此房主之后的房间中禁止加入，直到解除封禁。" if pending_ban else "该玩家会被断开，可以重新申请加入。",16,ui.MUTED)
		var row=ui.row(confirm_card)
		ui.action(row,"确认封禁" if pending_ban else "确认剔出",apply_moderation,"lock").name="NetworkConfirmAction"
		ui.action(row,"取消",func(): pending_id=0; phone.open("network",false),"back").name="NetworkCancelAction"
	if g.authority and not session.bans.is_empty():
		var banned=ui.card(c.panel_body,"封禁名单","名单保存在房主本地；封禁依据客户端身份凭证。")
		for key in session.bans:
			var row=ui.row(banned); ui.text(row,str(session.bans[key].get("name","未知玩家")),17)
			ui.action(row,"解除封禁",func():
				if session.unban(key): g.hud.notify("已解除封禁。",4); phone.open("network",false),"open").name="NetworkUnban_"+key
	member_signature=signature(); update_stats()

func mask_option(parent: Control):
	var g=phone.c.game; var ui=phone.apps
	var row=ui.row(ui.card(parent))
	var icon=TextureRect.new()
	icon.texture=load(preload("res://scripts/campaign/paper_ghost_cue.gd").ART)
	icon.custom_minimum_size=Vector2(56,70)
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(icon)
	var body=VBoxContainer.new(); body.size_flags_horizontal=Control.SIZE_EXPAND_FILL; row.add_child(body)
	ui.text(body,"队友互坑  ·  "+("参与中" if g.paper_pranks else "已退出"),20,MINT if g.paper_pranks else ui.MUTED)
	var controls="面对面按 Z 扇巴掌（−%d 体力），蹲下能躲。\n绕到背后按 X 扮鬼，按住 Alt 或中键回头反吓。"%int(phone.c.paper_ghost.SLAP_COST)
	if preload("res://scripts/pad_caps.gd").active:
		controls="面对面用 View·Z 扇巴掌（−%d 体力），B 蹲下。\n绕到背后用 View·X 扮鬼，按住 R3 回头反吓。"%int(phone.c.paper_ghost.SLAP_COST)
	ui.text(body,controls if g.paper_pranks else "你和队友不能互扇巴掌或扮鬼吓人。\n不影响剧情里的异响和追逐。",16,ui.MUTED)
	var toggle=action_key(row,phone.c.paper_ghost.option_label(g),func():
		phone.c.paper_ghost.toggle(g)
		phone.open("network",false))
	toggle.name="PaperGhostToggle"
	toggle.size_flags_horizontal=Control.SIZE_SHRINK_END
	toggle.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	toggle.custom_minimum_size.x=124

func action_key(parent: Control,caption: String,handler: Callable,icon="") -> Button:
	var b=phone.apps.action(parent,caption,handler,icon)
	b.add_theme_stylebox_override("normal",phone.apps.Glass.style("field",9))
	return b

func resident(grid: Control,id: int):
	var c=phone.c; var g=c.game; var ui=phone.apps
	var member=g.roster[id]
	var card=ui.card(grid); card.add_theme_constant_override("separation",19); card.name="NetworkPlayer_"+str(id)
	var top=ui.row(card)
	ui.Avatar.add(top,c,"peer:"+str(id),member.name,96)
	var details=VBoxContainer.new(); details.size_flags_horizontal=Control.SIZE_EXPAND_FILL; top.add_child(details)
	details.add_theme_constant_override("separation",7)
	var label=ui.text(details,member.name,22)
	label.autowrap_mode=TextServer.AUTOWRAP_OFF; label.clip_text=true
	label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	preload("res://scripts/member_label.gd").fit(label,member.name)
	top.tooltip_text=member.name
	var role=g.ROLES[clampi(int(member.role),0,g.ROLES.size()-1)]
	if id==1: role+="    房主"
	if id==g.multiplayer.get_unique_id(): role+="    我"
	ui.text(details,role,16,ui.ACCENT)
	var home=c.public.get("housing",{}).get(str(id),{})
	if not home.is_empty():
		ui.text(details,"卧室 %02d   /   床位 %02d"%[int(home.room)+1,int(home.slot)+1],15,ui.MUTED)
	var row=ui.row(card)
	var signal_bars=Control.new(); signal_bars.custom_minimum_size=Vector2(28,26); row.add_child(signal_bars)
	signal_bars.draw.connect(draw_link.bind(signal_bars,id))
	radio_bars[id]=signal_bars
	var network=ui.text(row,"接通中",16); network.name="NetworkTelemetry_"+str(id); stat_labels[id]=network
	network.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	if g.authority and id!=1:
		var actions=ui.row(card)
		action_key(actions,"剔出",confirm.bind(id,false),"exit").name="NetworkKick_"+str(id)
		action_key(actions,"封禁",confirm.bind(id,true),"lock").name="NetworkBan_"+str(id)

func draw_link(node: Control,id: int):
	var g=phone.c.game
	var s=g.network_session.statuses.get(id,{})
	var bars=0 if s.is_empty() else 1 if s.state=="不稳定" else 2 if s.state=="延迟较高" else 4
	var tint=MINT if bars==4 else Color("fda787")
	for i in 4:
		var height=5+4*i
		node.draw_rect(Rect2(1+7*i,22-height,5,height),tint if i<bars else Color("555655"))

func stock(parent: Control,item: String,goal: int):
	var ui=phone.apps
	var row=ui.row(parent)
	var icon=TextureRect.new(); icon.texture=ui.Catalog.ui_icon(item); icon.custom_minimum_size=Vector2(48,48)
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED; row.add_child(icon)
	var body=VBoxContainer.new(); body.size_flags_horizontal=Control.SIZE_EXPAND_FILL; row.add_child(body)
	var heading=ui.row(body)
	ui.text(heading,"面包" if item=="bread" else "饮水",17)
	var counter=ui.text(heading,"",17)
	counter.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var meter=ProgressBar.new(); meter.custom_minimum_size.y=7; meter.show_percentage=false; meter.max_value=maxi(1,goal)
	meter.add_theme_stylebox_override("background",ui.Glass.style("field",0))
	body.add_child(meter)
	provisions[item]={"goal":goal,"label":counter,"meter":meter,"held":-1}

func invitation(parent: Control):
	var g=phone.c.game; var ui=phone.apps; var session=g.network_session
	var invite=ui.card(parent,"邀请同伴")
	var local_row=ui.row(invite)
	address_choice=OptionButton.new(); address_choice.name="NetworkInviteAddress"
	address_choice.custom_minimum_size.y=42; address_choice.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	address_choice.fit_to_longest_item=false; address_choice.clip_text=true
	local_row.add_child(address_choice)
	var copy=action_key(local_row,"复制",copy_invite)
	copy.name="NetworkCopyInvite"; copy.size_flags_horizontal=Control.SIZE_SHRINK_END; copy.custom_minimum_size.x=86
	local_hint=ui.text(invite,"",15,ui.MUTED)
	address_choice.item_selected.connect(hint)
	if not g.authority:
		fill_addresses()
	else:
		var controls=ui.row(invite)
		map_key=action_key(controls,"",session.toggle_mapping)
		map_key.name="NetworkMap"
		settings_key=action_key(controls,"配置",session.setup_mapping)
		settings_key.name="NetworkMapSetup"; settings_key.size_flags_horizontal=Control.SIZE_SHRINK_END
		var remote_row=ui.row(invite)
		invite_field=LineEdit.new(); invite_field.name="NetworkPublicAddress"; invite_field.placeholder_text="UDP 域名:外网端口"
		invite_field.custom_minimum_size.y=42; invite_field.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		invite_field.text=session.invitation_address; remote_row.add_child(invite_field)
		var public_copy=action_key(remote_row,"复制",copy_public)
		public_copy.name="NetworkCopyPublicInvite"; public_copy.size_flags_horizontal=Control.SIZE_SHRINK_END; public_copy.custom_minimum_size.x=86
		remote_hint=ui.text(invite,"",15,ui.MUTED)
		mapping_state=[]
		sync_mapping()
		invite_field.text_changed.connect(func(_value):
			remote_hint.text="远程联机需要 UDP 映射"
			remote_hint.add_theme_color_override("font_color",ui.MUTED))

func sync_mapping():
	var session=phone.c.game.network_session; var tunnel=session.tunnel
	var state=tunnel.ui_state()
	if mapping_state==state: return
	mapping_state=state
	map_key.text="SakuraFrp  "+tunnel.button_text()
	settings_key.disabled=tunnel.running()
	remote_hint.text=tunnel.message if not tunnel.message.is_empty() else "也可以手动填写已有的公网地址"
	remote_hint.add_theme_color_override("font_color",Color("ff9e89") if tunnel.phase=="error" else phone.apps.MUTED)
	fill_addresses()

func fill_addresses():
	address_choice.clear()
	for address in phone.c.game.network_session.invite_addresses():
		address_choice.add_item(address)
		address_choice.get_popup().set_item_tooltip(address_choice.item_count-1,address)
	if address_choice.item_count>0: address_choice.select(0); hint(0)

func hint(index: int):
	if index<0 or index>=address_choice.item_count: return
	var address=address_choice.get_item_text(index)
	address_choice.tooltip_text=address
	local_hint.text="仅供本机测试" if address.begins_with("127.") else "房主地址" if not phone.c.game.authority else "远程地址" if address==phone.c.game.network_session.invitation_address else "局域网地址"
	if address==phone.c.game.network_session.tunnel.address: local_hint.text="SakuraFrp  /  公网地址"
	local_hint.add_theme_color_override("font_color",phone.apps.MUTED)

func confirm(id: int,ban: bool):
	if not phone.c.game.authority or not phone.c.game.roster.has(id) or id<=1: return
	pending_id=id; pending_ban=ban; phone.open("network",false)
	# Containers need a layout frame before the new confirmation can be scrolled into view.
	await phone.c.get_tree().process_frame
	await phone.c.get_tree().process_frame
	if not phone.c.panel.visible or phone.c.handbook.page!="network": return
	var node=phone.c.panel_body.find_child("NetworkModerationConfirm",true,false)
	if node: phone.c.panel_body.get_parent().ensure_control_visible(node)

func apply_moderation():
	var id=pending_id; pending_id=0
	if phone.c.game.network_session.moderate(id,pending_ban): phone.open("network",false)

func copy_invite():
	if not is_instance_valid(address_choice) or address_choice.item_count==0: return
	var address=address_choice.get_item_text(address_choice.selected)
	DisplayServer.clipboard_set(address)
	hint(address_choice.selected)
	local_hint.text+="    /    已复制"
	local_hint.add_theme_color_override("font_color",MINT)

func copy_public():
	var g=phone.c.game; var endpoint=g.JoinEndpoint.parse(invite_field.text,g.listen_port)
	if invite_field.text.strip_edges().is_empty() or not endpoint.error.is_empty():
		remote_hint.text="请填写 UDP 映射地址" if endpoint.error.is_empty() else endpoint.error
		remote_hint.add_theme_color_override("font_color",Color("ff9e89"))
		return
	g.network_session.invitation_address=endpoint.display
	DisplayServer.clipboard_set(endpoint.display)
	remote_hint.text="远程地址已复制"
	remote_hint.add_theme_color_override("font_color",MINT)

func update_stats():
	var c=phone.c; var g=c.game
	if g.authority and not g.practice and is_instance_valid(map_key): sync_mapping()
	for id in stat_labels:
		if not is_instance_valid(stat_labels[id]): continue
		var s=g.network_session.statuses.get(id,{})
		var line="接通中" if s.is_empty() else "%s   %s ms   /   丢包 %.1f%%"%[s.state,s.rtt,s.loss]
		if id==1: line=("本机" if g.authority else "房主端") if not s.is_empty() else "接通中"
		if stat_labels[id].text!=line:
			stat_labels[id].text=line
			radio_bars[id].queue_redraw()
	for item in provisions:
		var slot=provisions[item]
		var held=Reserve.total(c.public,item)
		if held==slot.held: continue
		slot.held=held
		slot.label.text="%s / %s"%[held,slot.goal]
		if held<slot.goal: slot.label.text="缺 %s    ·    "%(slot.goal-held)+slot.label.text
		slot.meter.value=held
		var fill=StyleBoxFlat.new(); fill.set_corner_radius_all(3)
		fill.bg_color=MINT if held>=slot.goal else phone.apps.ACCENT
		slot.label.add_theme_color_override("font_color",fill.bg_color)
		slot.meter.add_theme_stylebox_override("fill",fill)

func tick():
	if member_signature!=signature(): phone.open("network",false); return
	update_stats()
