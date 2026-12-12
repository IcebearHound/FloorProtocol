extends PanelContainer
## Presentation for menu, connecting and lobby; Game owns the ENet session.
const Appearance=preload("res://scripts/registry_skin.gd")
var game
var hud
var status: Label
var address_field: LineEdit
var name_field: LineEdit
var join_button: Button
var mode=""
var host_page: VBoxContainer
var join_page: VBoxContainer
var waiting=false

func build(owner,entry_mode: String=""):
	game=owner; hud=game.hud; name="NetworkPanel"
	mode=entry_mode
	set_process(false)
	position=Vector2(200,100); size=Vector2(1040,700)
	waiting=game.phase in ["lobby","connecting"]
	if not waiting and mode.is_empty():
		build_choices()
		return
	var body=column(self,16)
	var header=HBoxContainer.new(); body.add_child(header)
	var title=label(header,"联机值守" if waiting else "加入游戏" if mode=="join" else "创建游戏",32); title.size_flags_horizontal=SIZE_EXPAND_FILL
	var back=action(header,"取消连接" if game.phase=="connecting" else "离开房间" if waiting else "返回上一级  Esc",leave)
	back.name="NetworkBack"; back.size_flags_horizontal=SIZE_SHRINK_END
	label(body,"槐荫里夜间联络处  /  2–8 人合作",15,true)
	body.add_child(HSeparator.new())
	status=label(body,"",18); status.name="NetworkStatus"; status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size.y=54; update_status()
	var columns=HBoxContainer.new(); columns.add_theme_constant_override("separation",30)
	columns.size_flags_vertical=SIZE_EXPAND_FILL; body.add_child(columns)
	var left=column(columns,12); left.custom_minimum_size.x=470; left.size_flags_horizontal=SIZE_EXPAND_FILL
	columns.add_child(VSeparator.new())
	var right=column(columns,12); right.custom_minimum_size.x=370; right.size_flags_horizontal=SIZE_EXPAND_FILL
	if waiting:
		build_session(left); build_members(right)
	else:
		build_entry(left); build_guide(right)
	body.add_child(HSeparator.new())
	label(body,"版本 %s   ·   联机协议 %s   ·   UDP %s"%[game.VERSION,game.NETWORK_PROTOCOL,game.PORT],14,true)
	if not waiting:
		game.network_entry_mode=mode
		(address_field if mode=="join" else name_field).grab_focus()
	else:
		back.grab_focus()
	set_process(game.phase=="connecting")

func build_choices():
	position=Vector2(390,168); size=Vector2(660,595)
	var body=column(self,24)
	var header=HBoxContainer.new(); body.add_child(header)
	var title=label(header,"联机值守",32); title.size_flags_horizontal=SIZE_EXPAND_FILL
	var back=action(header,"返回  Esc",leave); back.name="NetworkBack"; back.size_flags_horizontal=SIZE_SHRINK_END
	label(body,"选择今晚的联机方式",17,true)
	body.add_child(HSeparator.new())
	var top=Control.new(); top.size_flags_vertical=SIZE_EXPAND_FILL; body.add_child(top)
	var join_choice=action(body,"加入游戏",func(): game.menu_stage.present_network(hud,"join"),true)
	join_choice.name="NetworkChooseJoin"; join_choice.custom_minimum_size.y=72
	var host_choice=action(body,"创建游戏",func(): game.menu_stage.present_network(hud,"host"))
	host_choice.name="NetworkChooseHost"; host_choice.custom_minimum_size.y=72
	var bottom=Control.new(); bottom.size_flags_vertical=SIZE_EXPAND_FILL; body.add_child(bottom)
	join_choice.grab_focus()

func column(parent: Node,separation: int=12) -> VBoxContainer:
	var box=VBoxContainer.new(); box.add_theme_constant_override("separation",separation); parent.add_child(box); return box

func label(parent: Node,value: String,font_size: int=18,muted: bool=false) -> Label:
	var l=Label.new(); l.text=value; l.mouse_filter=MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size",font_size)
	if font_size>=30: l.add_theme_font_override("font",Appearance.DISPLAY)
	if muted: l.add_theme_color_override("font_color",Appearance.MUTED)
	parent.add_child(l); return l

func paragraph(parent: Node,value: String,font_size: int=16) -> Label:
	var l=label(parent,value,font_size,true); l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; return l

func action(parent: Node,value: String,callback: Callable,primary: bool=false) -> Button:
	var b=Button.new(); b.text=value; b.custom_minimum_size.y=46; b.size_flags_horizontal=SIZE_EXPAND_FILL
	b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	if primary: b.theme_type_variation=&"BloodlinesPrimary"
	b.pressed.connect(callback); parent.add_child(b); return b

func field(parent: Node,value: String,placeholder: String) -> LineEdit:
	var f=LineEdit.new(); f.text=value; f.placeholder_text=placeholder; f.custom_minimum_size.y=48; parent.add_child(f); return f

func build_entry(parent: Node):
	var identity=HBoxContainer.new(); identity.add_theme_constant_override("separation",12); parent.add_child(identity)
	name_field=field(identity,game.display_name,"登记姓名"); name_field.name="NetworkName"; name_field.max_length=16; name_field.size_flags_horizontal=SIZE_EXPAND_FILL
	name_field.tooltip_text="队友看到的姓名，最多 16 字"
	var roles=OptionButton.new(); roles.name="NetworkRole"; roles.custom_minimum_size=Vector2(180,48)
	for role in game.ROLES: roles.add_item(role)
	roles.select(game.selected_role); roles.item_selected.connect(func(index): game.selected_role=index); identity.add_child(roles)
	if mode=="host":
		host_page=column(parent); host_page.name="NetworkHostPage"
		paragraph(host_page,"你将担任房主。房间创建后，可以等待队友进入，再选择今晚的值守内容。")
		action(host_page,"创建游戏 · 等待队友",host,true).name="NetworkHost"
		return
	join_page=column(parent); join_page.name="NetworkJoinPage"
	label(join_page,"房主地址",16)
	address_field=field(join_page,game.join_address,"IP 或域名:端口，例如 192.168.1.8:24572")
	address_field.name="NetworkAddress"; address_field.max_length=300; hud.ip_field=address_field
	address_field.text_changed.connect(func(value): game.join_address=value; join_button.disabled=value.strip_edges().is_empty())
	address_field.text_submitted.connect(func(_value): join())
	join_button=action(join_page,"接通线路 · 加入房间",join,true); join_button.name="NetworkJoin"; join_button.disabled=game.join_address.strip_edges().is_empty()
	paragraph(join_page,"未填写端口时使用 24572。可粘贴房主提供的完整 UDP 地址。",14)

func commit_identity():
	game.display_name=name_field.text.strip_edges()
	if game.display_name.is_empty(): game.display_name="夜班员工"
	game.save_settings()

func host():
	if game.phase!="menu": return
	commit_identity(); game.host_game()

func join():
	if game.phase!="menu" or address_field.text.strip_edges().is_empty(): return
	game.join_address=address_field.text.strip_edges(); commit_identity(); game.join_game(game.join_address)

func build_guide(parent: Node):
	label(parent,"如何与队友会合",22)
	paragraph(parent,"01  房主创建房间\n02  将连接地址发给队友\n03  队友填写地址并加入\n04  房主选择剧情或设施夜班",17)
	parent.add_child(HSeparator.new())
	paragraph(parent,"同一局域网：使用房主电脑的局域网 IP。\n远程联机：使用房主提供的 UDP 映射域名与外网端口。")
	paragraph(parent,"请使用相同联机协议的版本。游戏暂未提供自动匹配或公网中继。",14)

static func local_endpoints(port: int) -> Array[String]:
	var addresses: Array[String]=[]
	for address in IP.get_local_addresses():
		if address.contains(".") and not address.begins_with("127.") and not address.begins_with("169.254.") and address!="0.0.0.0":
			var endpoint=address+":"+str(port)
			if not addresses.has(endpoint): addresses.append(endpoint)
	addresses.sort(); return addresses

func address_row(parent: Node,value: String):
	var row=HBoxContainer.new(); row.add_theme_constant_override("separation",8); parent.add_child(row)
	var f=field(row,value,""); f.editable=false; f.size_flags_horizontal=SIZE_EXPAND_FILL; f.tooltip_text=value
	var copy=action(row,"复制",func(): DisplayServer.clipboard_set(value); hud.notify("连接地址已复制。",3))
	copy.size_flags_horizontal=SIZE_SHRINK_END; copy.tooltip_text="复制 "+value

func build_session(parent: Node):
	if game.authority and game.phase=="lobby":
		label(parent,"房间已创建",22)
		paragraph(parent,"队友在「加入房间」填写下列地址。多张网卡时，选择与队友处于同一网络的地址。")
		var scroll=ScrollContainer.new(); scroll.name="NetworkAddresses"; scroll.custom_minimum_size.y=125
		scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED; scroll.follow_focus=true; parent.add_child(scroll)
		var rows=column(scroll,8); rows.size_flags_horizontal=SIZE_EXPAND_FILL
		var addresses=local_endpoints(game.PORT)
		if addresses.is_empty(): paragraph(rows,"未检测到局域网 IPv4 地址。请检查网络连接。")
		for endpoint in addresses: address_row(rows,endpoint)
		address_row(parent,"127.0.0.1:"+str(game.PORT))
		paragraph(parent,"127.0.0.1 仅供本机测试。远程队友请填写 UDP 映射地址；房主本地端口为 %s。"%game.PORT,14)
	else:
		label(parent,"正在接通线路" if game.phase=="connecting" else "已加入房间",22)
		address_row(parent,game.connecting_endpoint)
		paragraph(parent,"正在等待房主接纳，请稍候。可随时取消并修改地址。" if game.phase=="connecting" else "等待房主开始。房主的剧情进度与值班安排会同步给所有队员。",17)

func build_members(parent: Node):
	label(parent,"在线成员  %s / 8"%game.roster.size(),22).name="NetworkMemberCount"
	var scroll=ScrollContainer.new(); scroll.name="NetworkMembers"; scroll.custom_minimum_size.y=190; scroll.size_flags_vertical=SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED; scroll.follow_focus=true; parent.add_child(scroll)
	var rows=column(scroll,8); rows.size_flags_horizontal=SIZE_EXPAND_FILL
	var ids=game.roster.keys(); ids.sort()
	for id in ids:
		var member=game.roster[id]
		var tags="  ·  房主" if id==1 else ""
		if id==game.multiplayer.get_unique_id(): tags+="  ·  你"
		var row=label(rows,"%s%s\n%s"%[member.name,tags,game.ROLES[clampi(int(member.role),0,game.ROLES.size()-1)]],17)
		row.name="NetworkMember_"+str(id); row.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	if ids.is_empty(): paragraph(rows,"连接成功后将在此显示成员。")
	if game.authority and game.phase=="lobby":
		action(parent,"全员入住 · 双幕剧情",func(): hud.request_new_campaign(func(): game.campaign_loading.begin()),true).name="NetworkStartCampaign"
		var resume=action(parent,"继续房主的档案",func(): game.campaign_loading.begin(true)); resume.name="NetworkResume"
		resume.disabled=not FileAccess.file_exists(game.campaign.model.save_path)
		action(parent,"全员交接 · 设施夜班",func(): game.start_round()).name="NetworkStartShift"
	else:
		paragraph(parent,"开局由房主操作。",15)

func update_status():
	if game.phase=="connecting":
		status.text="正在连接 "+game.connecting_endpoint+"  "+".".repeat(1+int(Time.get_ticks_msec()/500)%3)
	elif game.phase=="lobby":
		status.text="线路已接通 · 房主可开始值守" if game.authority else "线路已接通 · 等待房主开始"
	else:
		status.text=game.network_error if not game.network_error.is_empty() else "登记身份，创建房间或接通同事的线路。"
	status.add_theme_color_override("font_color",Appearance.RED if not game.network_error.is_empty() else Appearance.INK)

func _process(_delta):
	update_status()

func leave():
	if waiting: game.return_menu()
	elif not mode.is_empty():
		game.network_error=""
		game.menu_stage.present_network(hud)
	else: hud.show_menu()

