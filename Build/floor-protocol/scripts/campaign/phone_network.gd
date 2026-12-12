extends RefCounted
var phone
var member_signature=0
var stat_labels={}
var pending_id=0
var pending_ban=false
var invite_field: LineEdit
var address_choice: OptionButton

func signature() -> int:
	var g=phone.c.game
	return hash([g.roster,g.practice,g.network_session.bans if g.authority else {},phone.c.public.get("housing",{}),phone.c.public.get("team_requirements",{})])

func page():
	var c=phone.c; var g=c.game; var ui=phone.apps; var session=g.network_session
	stat_labels.clear()
	ui.heading("联机管理","%s / 8 人在线 · %s · 协议 %s"%[g.roster.size(),"你是房主" if g.authority else "房主负责队伍管理",g.NETWORK_PROTOCOL])
	ui.text(c.panel_body,"网络状态每秒更新，显示各玩家与房主之间的往返延迟和丢包率。",14,ui.MUTED)
	if g.practice:
		ui.text(c.panel_body,"当前为单人游戏。开启联机后保留当前位置和剧情进度。",16,ui.MUTED)
		ui.action(c.panel_body,"开启联机 · 邀请玩家",func():
			if session.open_session(): phone.open("network",false),"talk").name="NetworkEnableSession"
	else:
		var invite=ui.card(c.panel_body,"邀请玩家","复制连接地址给朋友，对方从主菜单「加入游戏」进入。")
		var addresses=session.invite_addresses()
		var local_row=ui.row(invite)
		address_choice=OptionButton.new(); address_choice.name="NetworkInviteAddress"; address_choice.custom_minimum_size.y=42; address_choice.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		for address in addresses: address_choice.add_item(address)
		local_row.add_child(address_choice)
		ui.action(local_row,"复制邀请地址",copy_invite,"talk").name="NetworkCopyInvite"
		if g.authority:
			var remote_row=ui.row(invite)
			invite_field=LineEdit.new(); invite_field.name="NetworkPublicAddress"; invite_field.placeholder_text="远程邀请：填写 UDP 域名:外网端口"; invite_field.custom_minimum_size.y=42; invite_field.size_flags_horizontal=Control.SIZE_EXPAND_FILL; invite_field.text=session.invitation_address; remote_row.add_child(invite_field)
			ui.action(remote_row,"复制远程地址",copy_public,"talk").name="NetworkCopyPublicInvite"
		ui.text(invite,"同一网络使用局域网地址；127.0.0.1 仅限本机。远程联机需要自备 UDP 映射。",14,ui.MUTED)
	var requirements=c.public.get("team_requirements",{})
	if c.active and c.Layout.active(c):
		ui.text(c.panel_body,"床位按当前人数动态分配 · 过夜最低面包 %s 份 / 饮水 %s 份"%[requirements.get("bread",g.players.size()*2),requirements.get("water",g.players.size()*2)],16,ui.MUTED)
	var grid=ui.grid(c.panel_body,360); grid.name="NetworkPlayerGrid"
	var ids=g.roster.keys(); ids.sort()
	for id in ids:
		var member=g.roster[id]; var badges=" · 房主" if id==1 else ""
		if id==g.multiplayer.get_unique_id(): badges+=" · 你"
		var card=ui.card(grid,str(member.name)+badges,g.ROLES[clampi(int(member.role),0,g.ROLES.size()-1)])
		card.name="NetworkPlayer_"+str(id)
		var network=ui.text(card,"正在获取网络状态…",16); network.name="NetworkTelemetry_"+str(id); stat_labels[id]=network
		var home=c.public.get("housing",{}).get(str(id),{})
		if not home.is_empty(): ui.text(card,"卧室 %s · 休息位 %s"%[int(home.room)+1,int(home.slot)+1],15,ui.MUTED)
		if g.authority and id!=1:
			var row=ui.row(card)
			ui.action(row,"剔出",confirm.bind(id,false),"exit").name="NetworkKick_"+str(id)
			ui.action(row,"封禁",confirm.bind(id,true),"lock").name="NetworkBan_"+str(id)
	if pending_id>1 and g.authority and g.roster.has(pending_id):
		var confirm_card=ui.card(c.panel_body,("封禁 " if pending_ban else "剔出 ")+str(g.roster[pending_id].name))
		confirm_card.name="NetworkModerationConfirm"
		ui.text(confirm_card,"该客户端会被断开，并在此房主之后的房间中禁止加入，直到解除封禁。" if pending_ban else "该玩家会被断开，可以重新申请加入。",16,ui.MUTED)
		var row=ui.row(confirm_card)
		ui.action(row,"确认封禁" if pending_ban else "确认剔出",apply_moderation,"lock").name="NetworkConfirmAction"
		ui.action(row,"取消",func(): pending_id=0; phone.open("network",false),"back")
	if g.authority and not session.bans.is_empty():
		var banned=ui.card(c.panel_body,"封禁名单","名单保存在房主本地；封禁依据客户端身份凭证。")
		for key in session.bans:
			var row=ui.row(banned); ui.text(row,str(session.bans[key].get("name","未知玩家")),17)
			ui.action(row,"解除封禁",func():
				if session.unban(key): g.hud.notify("已解除封禁。",4); phone.open("network",false),"open").name="NetworkUnban_"+key
	member_signature=signature(); update_stats()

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
	DisplayServer.clipboard_set(address); phone.c.game.hud.notify("已复制邀请地址："+address,5)

func copy_public():
	var g=phone.c.game; var endpoint=g.JoinEndpoint.parse(invite_field.text,g.listen_port)
	if invite_field.text.strip_edges().is_empty(): g.hud.notify("请填写 UDP 映射地址。",4); return
	if not endpoint.error.is_empty(): g.hud.notify(endpoint.error,6); return
	g.network_session.invitation_address=endpoint.display
	DisplayServer.clipboard_set(endpoint.display); g.hud.notify("远程邀请地址已复制。",4)

func update_stats():
	var g=phone.c.game
	for id in stat_labels:
		if not is_instance_valid(stat_labels[id]): continue
		var s=g.network_session.statuses.get(id,{})
		stat_labels[id].text="正在获取网络状态…" if s.is_empty() else "%s · 延迟 %s ms · 丢包 %.1f%%"%[s.state,s.rtt,s.loss]

func tick():
	if member_signature!=signature(): phone.open("network",false); return
	update_stats()
