extends VBoxContainer
## The two indexes share a row, not a read receipt. Filtering or changing tabs
## must never visit an SMS, advance a story step, or acknowledge a payment.
const Glass=preload("res://scripts/campaign/phone_glass_theme.gd")
var app
var a
var c
var people=false
var search: LineEdit
var list: VBoxContainer
var empty: Label
var matches=[]
var history={}
var filter_button: Button
var only_unread=false

func mount(owner_app,contacts: bool):
	app=owner_app; a=app.phone.apps; c=app.phone.c
	people=contacts
	name="JuxinDirectory"
	add_theme_constant_override("separation",8)
	c.panel_body.add_child(self)
	# The filter belongs to the frame, like the tab bar: residents can
	# change a query without scrolling past a long contact list first.
	var tools=a.row(app.chrome)
	tools.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	tools.offset_top=66; tools.offset_bottom=110
	tools.offset_left=9; tools.offset_right=-9
	app.content_margin.add_theme_constant_override("margin_top",118)
	tools.add_theme_constant_override("separation",8)
	search=LineEdit.new()
	search.name="JuxinSearch"
	search.placeholder_text="搜索联系人" if people else "搜索会话或消息"
	search.max_length=60
	search.text=app.queries.get(app.tab,"")
	Glass.search(search)
	tools.add_child(search)
	search.text_changed.connect(filter)
	search.text_submitted.connect(open_first)
	if people:
		var code=app.phone.button("好友码",app.show_code.bind("friend"),100)
		code.icon=Glass.glyph("share_friend")
		code.add_theme_constant_override("icon_max_width",24)
		code.theme_type_variation=&"PhoneMint"
		tools.add_child(code)
	else:
		only_unread=app.unread_only
		filter_button=app.phone.button("未读",toggle_unread,84)
		filter_button.name="JuxinUnread"
		filter_button.icon=null
		tools.add_child(filter_button)
	list=VBoxContainer.new()
	list.add_theme_constant_override("separation",0)
	add_child(list)
	empty=a.text(self,"",17,Glass.MUTED)
	empty.custom_minimum_size.y=112
	empty.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	empty.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	refresh()

func open_first(_value: String):
	for record in matches:
		if record.node.visible:
			open_result(record.key)
			return

func open_result(key: String):
	if people and key not in ["delivery","notice"]:
		app.push("person",key)
		return
	for record in matches:
		if record.key==key:
			app.reveal=record.match_text
			break
	app.open_thread(key)

func toggle_unread():
	only_unread=not only_unread
	app.unread_only=only_unread
	filter(search.text)

func filter(value: String):
	app.queries[app.tab]=value
	app.c_scroll().scroll_vertical=0
	apply_filter()

func apply_filter():
	var query=search.text.strip_edges()
	var found=0
	for record in matches:
		var show_row=not only_unread or record.count>0
		record.match_text=""
		if show_row and not query.is_empty() and not record.words.containsn(query):
			# A hit in an older message should name that message, not a
			# seemingly unrelated latest reply. Search only locally visible rows.
			var log=history.get(record.key,[])
			for i in range(log.size()-1,-1,-1):
				if log[i].containsn(query):
					record.match_text=log[i]
					break
			show_row=not record.match_text.is_empty()
		record.node.visible=show_row
		if not show_row: continue
		found+=1
		var sample=record.preview
		if not record.match_text.is_empty():
			var start=maxi(0,record.match_text.findn(query)-4)
			sample=("…" if start else "")+record.match_text.substr(start).replace("\n"," ")
		record.label.text=sample
	empty.visible=found==0
	empty.text="没有匹配的联系人" if people else ("没有未读消息" if query.is_empty() and only_unread else "没有匹配的会话")
	if not people:
		filter_button.text="全部" if only_unread else "未读"
		filter_button.tooltip_text="显示全部会话" if only_unread else "只看未读消息"
		filter_button.theme_type_variation=&"PhoneMint" if only_unread else &"Button"

func remember(key: String,body: String):
	if not history.has(key): history[key]=[]
	history[key].append(body)

func refresh():
	# Keep the field (including uncommitted IME text) and the list position
	# alive when a resident comes online or the next message arrives.
	for node in list.get_children():
		list.remove_child(node); node.queue_free()
	matches.clear(); history.clear()
	var rows=a.contacts()
	var previews={}
	var id=c.game.multiplayer.get_unique_id()
	if not people:
		for sms in c.public.get("five_day",{}).get("messages",[]):
			remember("npc:"+str(sms.from),str(sms.text))
		for item in c.services.messages:
			var own=int(item.from)==id
			var key="team" if int(item.to)==0 else "peer:"+str(item.to if own else item.from)
			var words=str(item.body)
			remember(key,words)
			if c.services.EMOJI.has(item.emoji): words+="["+c.services.EMOJI[item.emoji][0]+"]"
			if own: words="我："+words
			elif key=="team": words=str(item.name)+"："+words
			previews[key]={"time":str(item.time),"text":words}
	var unread=app.unread_counts()
	if not people:
		app.Finance.packets(a,list,true)
		# Keep the original order within the two groups, including the
		# authored priority of simultaneous story and optional messages.
		rows=rows.filter(func(row):return unread.has(row.key))+rows.filter(func(row):return not unread.has(row.key))
		rows=rows.filter(func(row):return app.pinned.has(row.key))+rows.filter(func(row):return not app.pinned.has(row.key))
	else:
		var recent=rows.filter(func(person):return person.key==app.last_contact)
		if not recent.is_empty():
			rows.erase(recent[0]); rows.push_front(recent[0])
	for person in rows:
		var key=str(person.key)
		var stamp=""
		var words=str(person.note)
		if not people:
			if person.has("preview"):
				stamp=str(person.note)
				words=str(person.preview).trim_prefix(stamp+"　")
			elif previews.has(key):
				stamp=previews[key].time; words=previews[key].text
			elif key=="delivery" and c.five_day.enabled():
				words=a.delivery_preview()
			if not str(a.drafts.get(key,"")).strip_edges().is_empty(): words="[草稿] "+a.drafts[key]
		var count=int(unread.get(key,0))
		var line=a.row(list)
		line.add_theme_constant_override("separation",6)
		var peer=int(key.trim_prefix("peer:")) if key.begins_with("peer:") else 0
		var fresh=people and peer>0 and key==app.last_contact
		var label=contact_button(line,person,words,stamp,count,fresh)
		if people and peer>0:
			var pay=app.phone.button("转账",app.transfer_to.bind(peer),72)
			pay.name="TransferTo_"+str(peer)
			pay.size_flags_vertical=Control.SIZE_SHRINK_CENTER
			pay.icon=null; pay.add_theme_font_size_override("font_size",16)
			pay.disabled=not c.game.players.has(peer) or not app.phone.online()
			if pay.disabled: pay.tooltip_text="对方离线"
			line.add_child(pay)
		matches.append({"key":key,"count":count,"node":line,"label":label,"preview":words,
			"words":str(person.name)+" "+str(person.note)+" "+words,"match_text":""})
	a.contact_signature=a.contacts_revision()
	apply_filter()

func single_line(label: Label):
	label.autowrap_mode=TextServer.AUTOWRAP_OFF
	label.clip_text=true
	label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS

func contact_button(parent: Control,person: Dictionary,words: String,stamp: String,count: int,fresh: bool):
	var key=str(person.key)
	var title=str(person.name).get_slice(" · ",0) if key.begins_with("npc:") else str(person.name)
	var pinned=not people and app.pinned.has(key)
	var tile=a.action(parent,"",open_result.bind(key))
	tile.name=("JuxinConversation_"+key).validate_node_name()
	tile.custom_minimum_size.y=75 if people else 80
	tile.theme_type_variation=&"PhoneQuiet"
	tile.accessibility_name=title+"，"+words
	if count>0: tile.accessibility_description="%d 条未读"%count
	if pinned:
		tile.add_theme_stylebox_override("normal",Glass.plate(Color("1b2a30"),9))
		tile.accessibility_description+="，已置顶"
	if fresh: tile.add_theme_stylebox_override("normal",Glass.plate(Color("1d443e"),14))
	var row=a.row(tile)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left=7; row.offset_right=-7
	row.add_theme_constant_override("separation",13)
	var face=a.Avatar.add(row,c,key,title,48 if people else 52)
	face.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var col=VBoxContainer.new()
	col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	col.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	col.add_theme_constant_override("separation",2)
	row.add_child(col)
	var heading=a.row(col)
	heading.add_theme_constant_override("separation",6)
	var caption=a.text(heading,title,18)
	caption.add_theme_font_override("font",Glass.emphasis())
	single_line(caption)
	if pinned:
		var pin=TextureRect.new()
		pin.texture=Glass.glyph("pin"); pin.modulate=Glass.GREEN
		pin.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; pin.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pin.custom_minimum_size.x=18; heading.add_child(pin)
	if not stamp.is_empty():
		var time=a.text(heading,stamp,14,Glass.GREEN if count else Glass.MUTED)
		time.size_flags_horizontal=Control.SIZE_SHRINK_END
		time.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		time.autowrap_mode=TextServer.AUTOWRAP_OFF
	var bottom=a.row(col)
	bottom.add_theme_constant_override("separation",8)
	var preview=a.text(bottom,words,16,Glass.GREEN if fresh or words.begins_with("[草稿]") else Glass.MUTED)
	single_line(preview)
	if count>0: Glass.badge(bottom,count)
	for part in tile.find_children("*","Control",true,false): part.mouse_filter=Control.MOUSE_FILTER_IGNORE
	tile.draw.connect(func():
		var y=tile.size.y-1
		tile.draw_line(Vector2(71,y),Vector2(tile.size.x-7,y),Glass.RULE))
	return preview
