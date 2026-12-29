extends VBoxContainer
## Local views of the current account. Opening a profile, a result list or
## a saved text does not run a conversation's read/quest acknowledgement.
const Glass=preload("res://scripts/campaign/phone_glass_theme.gd")
var app
var a
var c
var list: VBoxContainer
var field: LineEdit
var results=[]
var more: Button
var empty: Label
var balance: Label
var roster_stamp=0
var saved_mode=false
var keys=[]

func mount(messenger):
	app=messenger; a=app.phone.apps; c=app.phone.c
	name="JuxinPage_"+app.section if not app.section.is_empty() else "JuxinPage_"+app.tab
	add_theme_constant_override("separation",14)
	c.panel_body.add_child(self)
	match app.section:
		"person","info": profile()
		"history","saved": lookup()
		_:
			if app.tab=="discover": discover()
			else: me()

func group() -> VBoxContainer:
	var panel=PanelContainer.new()
	panel.add_theme_stylebox_override("panel",Glass.plate(Glass.SURFACE,15,5))
	add_child(panel)
	var box=VBoxContainer.new()
	box.add_theme_constant_override("separation",0); panel.add_child(box)
	return box

func single(parent: Control,words: String,px: int,tone: Color=Glass.INK) -> Label:
	var label=a.text(parent,words,px,tone)
	label.autowrap_mode=TextServer.AUTOWRAP_OFF
	label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	return label

func menu(parent: Control,key: String,title: String,icon: String,tone: Color,callback: Callable,detail: String="") -> Button:
	if parent.get_child_count(): parent.add_child(HSeparator.new())
	var b=a.action(parent,"",callback)
	b.name=key; b.theme_type_variation=&"PhoneQuiet"
	b.custom_minimum_size.y=58
	b.accessibility_name=title+("，"+detail if not detail.is_empty() else "")
	var row=a.row(b)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left=13; row.offset_right=-11
	row.add_theme_constant_override("separation",13)
	symbol(row,icon,27,tone)
	single(row,title,18)
	if not detail.is_empty():
		var note=single(row,detail,15,Glass.MUTED)
		note.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		note.name="Value"
	symbol(row,"next",19,Glass.MUTED)
	for node in b.find_children("*","Control",true,false): node.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return b

func symbol(parent: Control,icon: String,extent: int,tone: Color):
	var mark=TextureRect.new()
	mark.texture=Glass.glyph(icon); mark.modulate=tone
	mark.custom_minimum_size.x=extent
	mark.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(mark)

func own_key() -> String:
	return "peer:"+str(c.game.multiplayer.get_unique_id())

func identity(key: String,title: String,note: String,edit=false):
	var box=group()
	var b=a.action(box,"",app.push.bind("character") if edit else app.portrait.bind(key,title))
	b.name="JuxinProfile"; b.custom_minimum_size.y=106
	b.theme_type_variation=&"PhoneQuiet"
	b.accessibility_name=title+"，"+note+("，编辑资料" if edit else "，查看头像")
	var head=a.row(b)
	head.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	head.offset_left=12; head.offset_right=-14
	var icon=a.Avatar.add(head,c,key,title,76)
	icon.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var words=VBoxContainer.new()
	words.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	words.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	words.add_theme_constant_override("separation",7)
	head.add_child(words)
	single(words,title,23)
	single(words,note,16,Glass.MUTED)
	if edit: symbol(head,"next",20,Glass.MUTED)
	for child in b.find_children("*","Control",true,false): child.mouse_filter=Control.MOUSE_FILTER_IGNORE

func me():
	identity(own_key(),str(c.game.local_player.name_tag),"个人资料与衣着",true)
	var money=menu(group(),"JuxinTab_wallet","服务与钱包","wallet",Glass.GREEN,app.push.bind("wallet"),c.social.formatted())
	balance=money.find_child("Value",true,false)
	var private_items=group()
	menu(private_items,"MyFriendCode","我的二维码","share_friend",Glass.BLUE,app.show_code.bind("friend"))
	menu(private_items,"MySaved","收藏","star",Glass.APRICOT,app.push.bind("saved"),"%d 条"%app.saved.size() if not app.saved.is_empty() else "")
	menu(private_items,"MyTraining","能力训练","training",Glass.GREEN,app.push.bind("training"))
	menu(private_items,"MyAlbum","相册","album",Glass.BLUE,app.phone.open.bind("gallery"))
	menu(group(),"MyPhoneSettings","手机设置","settings",Glass.MUTED,app.phone.open.bind("settings"))

func discover():
	var places=group()
	var day=int(c.public.get("day",1))
	menu(places,"ReadCommunityNews","槐荫日报","news",Glass.GREEN,app.phone.open.bind("news"),"第 %d 天"%day)
	menu(places,"VisitNeighborhood","邻里互助","tasks",Glass.APRICOT,app.phone.open.bind("tasks"))
	menu(places,"OpenArchive","记录与核验","records",Glass.BLUE,app.phone.open.bind("records"))
	var service=group()
	menu(service,"FindScan","扫一扫","share_scan",Glass.BLUE,app.share.bind("scan"))
	menu(service,"FindMarket","槐荫商城","shop",Glass.APRICOT,visit_market)
	menu(service,"FindParcel","槐荫配送","parcel",Glass.APRICOT,app.to_chat.bind("delivery"))
	menu(group(),"FindHome","家庭设备","terminal",Glass.GREEN,app.phone.open.bind("terminal"))

func visit_market():
	a.store_section="商城"
	app.phone.open("shop")

func profile():
	var key=app.subject
	var person=app.lookup_person(key)
	roster_stamp=profile_stamp()
	if person.is_empty():
		a.text(self,"当前通讯录中没有这位联系人。",18,Glass.MUTED)
		return
	var group_chat=key=="team"
	var mine=key==own_key()
	var in_chat=key==a.contact and app.tab=="chat"
	var caption=str(person.name).get_slice(" · ",0)
	var subtitle=str(person.note)
	if key.begins_with("npc:") and person.has("preview"): subtitle="最近消息  ·  "+subtitle
	if mine: subtitle="个人资料与衣着"
	if group_chat:
		participants()
	else:
		identity(key,caption,subtitle,mine)
	if not mine:
		var prefs=group()
		if in_chat and not app.history.is_empty():
			menu(prefs,"SearchInChat","查找聊天记录","search",Glass.GREEN,app.push.bind("history",key))
		if key=="delivery" and c.five_day.enabled(): menu(prefs,"ProfileOrders","查看订单","orders",Glass.APRICOT,a.visit_orders)
		var pinned=app.pinned.has(key)
		menu(prefs,"PinChat","置顶聊天","pin",Glass.BLUE,toggle_pin,"已置顶" if pinned else "未置顶")
		var actions=group()
		var wording="返回聊天" if in_chat else "进入群聊" if group_chat else "发消息" if key.begins_with("peer:") else "查看消息"
		var send=menu(actions,"MessageContact",wording,"talk",Glass.GREEN,app.to_chat.bind(key))
		send.custom_minimum_size.y=62
		if key.begins_with("peer:"):
			var peer=int(key.trim_prefix("peer:"))
			var online=c.game.players.has(peer) and app.phone.online()
			var pay=menu(actions,"ProfileTransfer","转账","wallet",Glass.APRICOT,app.transfer_to.bind(peer),"" if online else "暂不可用")
			pay.disabled=not online
	else:
		menu(group(),"MyCode","好友码","share_friend",Glass.GREEN,app.show_code.bind("friend"))

func profile_stamp() -> int:
	return hash([c.game.players.keys(),c.game.roster,c.social.own.get("friends",[]),app.phone.online()])

func participants():
	var group_box=group()
	var summary=single(group_box,"  队伍群聊  ·  %d 人在线"%c.game.players.size(),17)
	summary.custom_minimum_size.y=40
	var members=GridContainer.new()
	members.columns=4; members.add_theme_constant_override("v_separation",4)
	group_box.add_child(members)
	for id in c.game.players:
		var key="peer:"+str(id)
		var who=str(c.game.roster.get(id,{}).get("name",c.game.players[id].name_tag))
		var button=a.action(members,"",app.push.bind("person",key))
		button.theme_type_variation=&"PhoneQuiet"
		button.name="TeamMember_"+str(id); button.accessibility_name=who
		button.custom_minimum_size=Vector2(74,90)
		var portrait=a.Avatar.add(button,c,key,who,50)
		portrait.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		portrait.offset_left=-25; portrait.offset_right=25; portrait.offset_top=6; portrait.offset_bottom=56
		var title=single(button,"我" if key==own_key() else who,15,Glass.MUTED)
		title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		title.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		title.offset_top=-30; title.offset_bottom=-4
		for node in button.find_children("*","Control",true,false): node.mouse_filter=Control.MOUSE_FILTER_IGNORE

func toggle_pin():
	var key=app.subject
	if app.pinned.has(key): app.pinned.erase(key)
	else: app.pinned[key]=true
	app.redraw()

func lookup():
	saved_mode=app.section=="saved"
	var tools=a.row(app.chrome)
	tools.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	tools.offset_top=64; tools.offset_bottom=108; tools.offset_left=9; tools.offset_right=-9
	app.content_margin.add_theme_constant_override("margin_top",120)
	field=LineEdit.new()
	field.name="JuxinLookup"; field.max_length=64
	field.text=app.needle; field.placeholder_text="搜索收藏内容或联系人" if saved_mode else "搜索这段聊天"
	Glass.search(field); tools.add_child(field)
	field.text_changed.connect(filter)
	field.text_submitted.connect(open_top)
	list=VBoxContainer.new(); list.add_theme_constant_override("separation",2)
	add_child(list)
	more=a.action(self,"",load_more)
	more.name="JuxinMoreHits"; more.theme_type_variation=&"PhoneQuiet"
	empty=a.text(self,"",17,Glass.MUTED)
	empty.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	empty.custom_minimum_size.y=128; empty.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var items=app.saved.values() if saved_mode else app.history.duplicate()
	items.reverse()
	for item in items:
		if saved_mode or item.thread==app.subject: keys.append(item)
	filter(field.text)
	if not saved_mode and field.text.is_empty(): field.grab_focus.call_deferred()

func filter(value: String):
	if app.needle!=value: app.lookup_limit=24
	app.needle=value
	app.c_scroll().scroll_vertical=0
	for node in list.get_children(): list.remove_child(node); node.queue_free()
	results.clear()
	var query=value.strip_edges()
	for item in keys:
		if not query.is_empty() and not (item.speaker+" "+item.text).containsn(query): continue
		results.append(item)
	empty.visible=results.is_empty()
	empty.text="未找到相关记录" if not query.is_empty() else "长按聊天气泡，即可收藏消息。" if saved_mode else "还没有聊天记录"
	render_results()

func load_more():
	app.lookup_limit+=24
	render_results()

func render_results():
	var query=app.needle.strip_edges()
	var limit=mini(app.lookup_limit,results.size())
	for i in range(list.get_child_count(),limit):
		var item=results[i]
		var found=a.action(list,"",open_result.bind(item))
		found.name="JuxinHit_"+str(i+1)
		found.custom_minimum_size.y=81; found.theme_type_variation=&"PhoneQuiet"
		found.accessibility_name=item.speaker+"，"+item.text
		var row=a.row(found)
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left=9; row.offset_right=-9
		var face=a.Avatar.add(row,c,item.person,item.speaker.get_slice(" · ",0),43)
		face.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		var words=VBoxContainer.new()
		words.size_flags_horizontal=Control.SIZE_EXPAND_FILL; words.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		row.add_child(words)
		single(words,item.speaker,16,Glass.GREEN)
		var index=maxi(0,item.text.findn(query)-5) if not query.is_empty() else 0
		single(words,("…" if index>0 else "")+item.text.substr(index).replace("\n"," "),17)
		symbol(row,"next",18,Glass.MUTED)
		for node in found.find_children("*","Control",true,false): node.mouse_filter=Control.MOUSE_FILTER_IGNORE
	more.visible=results.size()>limit
	more.text="查看更多  ·  还有 %d 条"%(results.size()-limit)

func open_top(_value: String):
	if not results.is_empty(): open_result(results.front())

func open_result(item: Dictionary):
	if saved_mode: app.message_menu(item,true)
	else: app.to_chat(item.thread,item.id)

func tick():
	if is_instance_valid(balance): balance.text=c.social.formatted()
	if app.section in ["person","info"] and roster_stamp!=profile_stamp(): app.redraw()
