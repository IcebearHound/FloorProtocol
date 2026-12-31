extends "res://scripts/room_exchange.gd"
## The night switchboard. Presentation and local feedback only; Game owns
## transport and the host owns every roll-call lamp.
var hud
var status: Label
var address_field: LineEdit
var name_field: LineEdit
var join_button: Button
var mode=""
var ready_key: Button
var copy_key: Button
var map_key: Button
var mapping_state=[]
var local_addresses: Array[String]=[]
var endpoint: Label
var endpoints: Array[String]=[]
var selected=0
var copied=0.
var sockets={}
var revision=-1
var meter: ProgressBar
var total=0

func build(owner,entry_mode: String=""):
	game=owner; hud=game.hud; name="NetworkPanel"
	mode=entry_mode
	size=Vector2(1096,632)
	_fit(); get_viewport().size_changed.connect(_fit)
	mount_set()
	connecting=game.phase=="connecting"
	var lobby=game.phase=="lobby"
	var heading="夜间联络"
	if lobby: heading="值班室"
	elif connecting: heading="正在拨号"
	elif mode!="": heading="加入房间" if mode=="join" else "创建房间"
	tag("NetworkTitle",heading,Rect2(462,29,145 if lobby else 342,67),37,BONE,Appearance.DISPLAY)
	key("NetworkBack","取消连接" if connecting else "离开房间" if lobby else "返回",Rect2(910,44,138,44),leave,"dark",18)
	ready_key=key("NetworkReady","按铃报到" if lobby else "试铃",Rect2(53,491,323,61),on_bell,"amber",22)
	ready_key.tooltip_text="告知同伴你已就绪，房主也可以直接开始" if lobby else "试一下总机铃声"
	ready_key.disabled=connecting
	if not connecting:
		# Picking up the set is equivalent to pressing the illuminated key.
		var hook=Button.new(); hook.name="Handset"
		hook.flat=true; hook.focus_mode=FOCUS_NONE
		hook.position=Vector2(108,117); hook.size=Vector2(208,220)
		hook.mouse_default_cursor_shape=CURSOR_POINTING_HAND
		for style in ["normal","hover","pressed"]: hook.add_theme_stylebox_override(style,StyleBoxEmpty.new())
		hook.pressed.connect(on_bell); add_child(hook)
	if connecting:
		ready_key.text="呼叫中"
		build_call()
	elif lobby:
		build_session()
	elif mode=="":
		build_choices()
	else:
		game.network_entry_mode=mode
		build_entry()

func _fit():
	var ratio=1.6/get_viewport().get_visible_rect().size.aspect()
	scale=Vector2(ratio,1.)*minf(1.,1376./(size.x*ratio))
	position=(Vector2(1440,900)-size*scale)*.5

func tag(id: String,value: String,r: Rect2,px=18,tint=BONE,face=Appearance.BODY,parent=self) -> Label:
	var l=Label.new(); l.name=id; l.text=value; l.mouse_filter=MOUSE_FILTER_IGNORE
	if id in ["NamePlate","NetworkRole","HostPlate","AddressPlate","LineType"]:
		var strip=StyleBoxFlat.new()
		strip.bg_color=Color.TRANSPARENT; strip.border_color=BRASS
		strip.border_width_left=3; strip.content_margin_left=12
		strip.expand_margin_top=-7; strip.expand_margin_bottom=-7
		l.add_theme_stylebox_override("normal",strip)
		px=18; tint=Color("dbdfe6")
	Appearance.type(l,face,px,tint)
	l.clip_text=true; l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.position=r.position; l.size=r.size; parent.add_child(l)
	return l

func key(id: String,value: String,r: Rect2,callback: Callable,kind="ivory",px=20) -> Button:
	var b=Button.new(); b.name=id; b.text=value
	b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	b.add_theme_font_override("font",Appearance.BODY); b.add_theme_font_size_override("font_size",px)
	coat(b,kind)
	b.pressed.connect(func():
		game.sound.effect("switch",-22)
		callback.call())
	b.position=r.position; b.size=r.size; add_child(b)
	return b

func coat(button: Button,kind: String):
	var fill={"dark":Color("45566c"),"ivory":Color("ded6bd"),"amber":Color("efb576"),"green":Color("98dfbd")}[kind]
	var ink=BONE if kind=="dark" else TYPE
	var lip=fill.darkened(.38)
	button.add_theme_stylebox_override("normal",plate(fill,6,lip,6))
	button.add_theme_stylebox_override("hover",plate(fill.lightened(.16),6,lip,6))
	button.add_theme_stylebox_override("pressed",plate(fill.darkened(.18),5,lip,1))
	button.add_theme_stylebox_override("disabled",plate(Color("313d4f"),5,WELL,4))
	var rim=plate(Color.TRANSPARENT,7); rim.border_color=Color("fff0c6"); rim.set_border_width_all(2)
	rim.expand_margin_left=3; rim.expand_margin_right=3; rim.expand_margin_top=3; rim.expand_margin_bottom=3
	button.add_theme_stylebox_override("focus",rim)
	for prop in ["font_color","font_pressed_color","font_hover_color","font_focus_color","font_hover_pressed_color"]:
		button.add_theme_color_override(prop,ink)
	button.add_theme_color_override("font_disabled_color",Color("9eabbc"))

func _draw():
	super._draw()
	stamp("Esc",869,73,15,DULL)
	if mode=="" and game.phase=="menu":
		for i in 2:
			var x=467+301*i
			emboss(Rect2(x-6,176,287,357),Color("0e1520"),12)
	elif connecting:
		for i in 6:
			lamp(Vector2(514+i*96,219),BRASS,i==int(Time.get_ticks_msec()/210)%6)

func channel(id: String,join_room: bool,x: float):
	var k=key(id,"",Rect2(x,182,275,345),func(): game.menu_stage.present_network(hud,"join" if join_room else "host"),"ivory" if join_room else "dark")
	k.tooltip_text="加入房间" if join_room else "创建房间"
	k.draw.connect(func():
		var tint=TYPE if join_room else BONE
		var line=Color(tint,.55)
		var center=Vector2(137,123)
		k.draw_string(Appearance.INDEX,Vector2(23,46),"01" if join_room else "02",HORIZONTAL_ALIGNMENT_LEFT,-1,27,tint)
		for i in 3:
			k.draw_circle(Vector2(215+i*13,35),3,tint if i==0 else line)
		k.draw_arc(center,62,-.91,4.06,60,line,1.5,true)
		k.draw_arc(center,54,-.91,4.06,60,line,1.5,true)
		k.draw_circle(center,34,tint)
		k.draw_circle(center,26,Color("bc945c"))
		k.draw_circle(center,20,WELL)
		var offset=Vector2(73,0)
		var tip=center+(Vector2(43,0) if join_room else offset)
		var v=1 if join_room else -1
		k.draw_line(center+offset,center+Vector2(43,0),tint,4,true)
		for side in [-1,1]: k.draw_line(tip,tip+Vector2(12*v,12*side),tint,4,true)
		k.draw_string(Appearance.BODY,Vector2(0,248),k.tooltip_text,HORIZONTAL_ALIGNMENT_CENTER,275,32,tint)
		k.draw_string(Appearance.BODY,Vector2(0,291),"我有房主地址" if join_room else "邀请同伴来值班",HORIZONTAL_ALIGNMENT_CENTER,275,18,tint))
	return k

func build_choices():
	channel("NetworkChooseJoin",true,467).grab_focus()
	channel("NetworkChooseHost",false,768)

func field(id: String,value: String,placeholder: String,y: float) -> LineEdit:
	var f=LineEdit.new(); f.name=id; f.text=value; f.placeholder_text=placeholder
	for state in ["normal","focus"]:
		var box=plate(Color("101924"),4,LIME if state=="focus" else Color("586a80"),2)
		box.content_margin_left=14; box.content_margin_right=14
		f.add_theme_stylebox_override(state,box)
	f.add_theme_font_override("font",Appearance.BODY); f.add_theme_font_size_override("font_size",21)
	f.add_theme_color_override("font_color",LIME); f.add_theme_color_override("font_placeholder_color",DULL)
	f.add_theme_color_override("caret_color",LIME)
	f.position=Vector2(462,y); f.size=Vector2(586,53); add_child(f)
	return f

func build_entry():
	tag("NamePlate","值班姓名",Rect2(462,124,376,32),17,DULL)
	name_field=field("NetworkName",game.display_name,"夜班员工",162); name_field.max_length=16
	name_field.tooltip_text="队友看到的姓名，最多 16 字"
	tag("NetworkRole","设施岗位",Rect2(462,234,420,32),17,DULL)
	for i in game.ROLES.size():
		key("Role"+str(i),game.ROLES[i],Rect2(462+149*i,274,139,55),select_role.bind(i))
	select_role(game.selected_role)
	status=tag("NetworkStatus","",Rect2(462,446,586,48),17,DULL)
	if mode=="host":
		tag("HostPlate","本机端口",Rect2(462,348,380,34),17,DULL)
		tag("HostPort","UDP    /    %d"%game.listen_port,Rect2(462,384,230,52),27,LIME,Appearance.INDEX)
		tag("HostInfo","建好房间后，复制地址给同伴",Rect2(778,384,288,52),18,BONE)
		key("NetworkHost","创建房间",Rect2(462,504,586,64),host,"amber",23)
		name_field.text_submitted.connect(func(_value): host())
		name_field.grab_focus()
	else:
		tag("AddressPlate","房主地址",Rect2(462,348,380,34),17,DULL)
		address_field=field("NetworkAddress",game.join_address,"IP 或域名:端口",387)
		address_field.max_length=300; hud.ip_field=address_field
		name_field.text_submitted.connect(func(_value): address_field.grab_focus())
		address_field.text_changed.connect(validate)
		address_field.text_submitted.connect(func(_value): join())
		join_button=key("NetworkJoin","接通线路",Rect2(462,504,586,64),join,"amber",23)
		validate(address_field.text,false)
		address_field.grab_focus()
	if not game.network_error.is_empty():
		status.text=game.network_error
		status.add_theme_color_override("font_color",STOP)
	status.mouse_filter=MOUSE_FILTER_STOP; status.tooltip_text=status.text

func select_role(which: int):
	game.select_post(which)
	for i in game.ROLES.size():
		var b=get_node("Role"+str(i))
		coat(b,"green" if which==i else "dark")
		b.text=("●  " if which==i else "")+game.ROLES[i]

func validate(value: String,edited=true):
	if edited: game.network_error=""
	game.join_address=value
	var address=game.JoinEndpoint.parse(value,game.PORT)
	var blank=value.strip_edges().is_empty()
	var invalid=not address.error.is_empty()
	join_button.disabled=blank or invalid
	status.text="局域网 IP 或 UDP 映射地址    /    默认端口 %d"%game.PORT if blank else address.error if invalid else "UDP    /    "+address.display
	status.add_theme_color_override("font_color",STOP if invalid else DULL if blank else LIME)
	status.tooltip_text=status.text

func commit_identity():
	game.display_name=name_field.text.strip_edges()
	if game.display_name.is_empty(): game.display_name="夜班员工"
	game.save_settings()

func host():
	if game.phase!="menu": return
	commit_identity(); game.host_game()

func join():
	if game.phase!="menu" or join_button.disabled: return
	game.join_address=address_field.text.strip_edges(); commit_identity(); game.join_game(game.join_address)

static func local_endpoints(port: int) -> Array[String]:
	var addresses: Array[String]=[]
	for address in IP.get_local_addresses():
		if address.contains(".") and not address.begins_with("127.") and not address.begins_with("169.254.") and address!="0.0.0.0":
			var endpoint=address+":"+str(port)
			if not addresses.has(endpoint): addresses.append(endpoint)
	addresses.sort(); return addresses

func build_call():
	endpoint=tag("NetworkAddresses",game.connecting_endpoint,Rect2(462,283,586,55),24,LIME)
	endpoint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; endpoint.tooltip_text=endpoint.text; endpoint.mouse_filter=MOUSE_FILTER_STOP
	meter=ProgressBar.new(); meter.position=Vector2(463,372); meter.size=Vector2(585,9)
	meter.show_percentage=false; meter.max_value=game.connection_window()
	meter.add_theme_stylebox_override("background",plate(WELL))
	meter.add_theme_stylebox_override("fill",plate(BRASS))
	add_child(meter)
	status=tag("NetworkStatus","",Rect2(462,400,586,55),19,BONE)
	status.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER

func refresh_members():
	var previous=get_node_or_null("NetworkMembers")
	if is_instance_valid(previous):
		remove_child(previous); previous.queue_free()
		sockets.clear()
		echo=false; revision=-1
	var members=Control.new(); members.name="NetworkMembers"; members.mouse_filter=MOUSE_FILTER_IGNORE; add_child(members)
	var ids=game.roster.keys(); ids.sort()
	get_node("NetworkMemberCount").text="在线成员  %s / 8"%ids.size()
	for i in 8:
		var slot=Panel.new(); members.add_child(slot)
		slot.position=Vector2(462+298*(i%2),265+59*floori(i*.5)); slot.size=Vector2(288,51)
		slot.add_theme_stylebox_override("panel",plate(WELL,4,Color("435165"),2))
		if i>=ids.size():
			slot.draw.connect(empty_socket.bind(slot,i))
			continue
		var id=ids[i]; var member=game.roster[id]
		# One column for the name, one for the role. That keeps long names
		# from painting underneath the role or erasing the host's post.
		var label=tag("NetworkMember_"+str(id),member.name,Rect2(44,0,144,49),18,TYPE,Appearance.BODY,slot)
		preload("res://scripts/member_label.gd").fit(label,member.name)
		var role=game.ROLES[clampi(int(member.role),0,game.ROLES.size()-1)]
		var who="房主" if id==1 else ""
		if id==game.multiplayer.get_unique_id(): who+=" · 你" if who!="" else "你"
		var title=tag("Seat"+str(i),role,Rect2(194,0,78,49),16,Color("344051"),Appearance.BODY,slot)
		title.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		if who!="":
			label.position.y=1.; label.size.y=26
			tag("Badge"+str(i),who,Rect2(44,23,144,22),14,Color("663519"),Appearance.BODY,slot)
		slot.tooltip_text=member.name+"  /  "+role
		slot.draw.connect(occupied_socket.bind(slot,id))
		sockets[id]=slot
	sync_lamps()

func build_session():
	tag("NetworkMemberCount","",Rect2(462,217,250,38),18,DULL)
	status=tag("NetworkStatus","",Rect2(808,217,240,38),18,LIME)
	status.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	refresh_members()
	if game.authority:
		var session=game.network_session
		if not game.boot_args.has("--host-test"): local_addresses=local_endpoints(game.listen_port)
		local_addresses.append("127.0.0.1:"+str(game.listen_port))
		map_key=key("NetworkMap","",Rect2(610,44,241,44),session.toggle_mapping,"ivory",18)
		key("NetworkStartCampaign","新剧情",Rect2(462,520,190,56),func(): hud.request_new_campaign(func(): game.campaign_loading.begin()),"amber")
		var resume=key("NetworkResume","继续存档",Rect2(661,520,188,56),hud.request_resume_campaign)
		resume.disabled=not preload("res://scripts/shift_archive.gd").scan(game).any(func(r):return r.ready)
		if resume.disabled: resume.tooltip_text="房主没有可用的剧情存档"
		key("NetworkStartShift","设施夜班",Rect2(858,520,190,56),func(): game.start_round(),"dark")
	else:
		endpoints.append(game.connecting_endpoint)
		var wait=tag("AwaitHost","等待房主开始",Rect2(462,511,586,60),20,BONE)
		wait.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	endpoint=tag("NetworkAddresses","",Rect2(462,152,351,51),20,Color("b1d9ff"))
	tag("LineType","",Rect2(462,119,586,34),16,DULL)
	key("NetworkCycle","换地址",Rect2(824,149,108,54),cycle,"dark",17).hide()
	copy_key=key("NetworkCopy","复制",Rect2(942,149,106,54),copy_address,"ivory",17)
	if game.authority: sync_mapping()
	else: show_address()
	ready_key.grab_focus()

func empty_socket(slot: Panel,i: int):
	slot.draw_circle(Vector2(21,24),9,Color("4e5768"))
	slot.draw_circle(Vector2(21,24),7,Color("0a1019"))
	slot.draw_string(Appearance.INDEX,Vector2(42,31),"%02d"%(i+1),HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color("8490a1"))
	slot.draw_line(Vector2(76,24),Vector2(267,24),Color("30413c"))

func occupied_socket(slot: Panel,id: int):
	var active=game.network_session.has_reported(id)
	slot.draw_style_box(plate(Color("abd9b9") if active else Color("ddd5bd"),2),Rect2(34,4,250,41))
	slot.draw_circle(Vector2(17,24),9,Color("79694d"))
	slot.draw_circle(Vector2(17,24),7,LIME if active else BRASS)
	if active:
		slot.draw_polyline(PackedVector2Array([Vector2(13,24),Vector2(16,27),Vector2(21,21)]),TYPE,2,true)

func sync_mapping():
	var session=game.network_session; var tunnel=session.tunnel
	var state=tunnel.ui_state()
	if state==mapping_state: return
	mapping_state=state
	endpoints=local_addresses.duplicate()
	selected=maxi(0,endpoints.find(session.local_choice))
	if not tunnel.address.is_empty():
		endpoints.push_front(tunnel.address)
		selected=0
	var waiting=tunnel.phase in ["starting","stopping"]
	get_node("NetworkCycle").visible=not waiting and endpoints.size()>1
	map_key.text=tunnel.button_text()
	map_key.disabled=tunnel.phase=="stopping"
	map_key.tooltip_text=tunnel.message if tunnel.running() else "使用本机 SakuraFrp，自动匹配或创建本房间的 UDP 隧道"
	coat(map_key,"dark" if tunnel.running() else "ivory")
	copy_key.disabled=waiting
	show_address()

func cycle():
	selected=(selected+1)%endpoints.size()
	if endpoints[selected] in local_addresses: game.network_session.local_choice="" if endpoints[selected].begins_with("127.") else endpoints[selected]
	show_address()

func show_address():
	endpoint.text=endpoints[selected]; endpoint.tooltip_text=endpoint.text; endpoint.mouse_filter=MOUSE_FILTER_STOP
	endpoint.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	endpoint.clip_text=true
	endpoint.size.x=351 if endpoints.size()>1 else 460
	var kind="房主地址"
	if game.authority:
		kind="本机测试" if endpoint.text.begins_with("127.") else "局域网  /  复制给同网段的同伴"
		var tunnel=game.network_session.tunnel
		if endpoint.text==tunnel.address: kind="外网地址与端口  /  仅发给同伴"
		if endpoints.size()>1: kind+="      %s / %s"%[selected+1,endpoints.size()]
		if copy_key.disabled:
			kind="外网联机  /  SakuraFrp"
			endpoint.text=tunnel.message; endpoint.tooltip_text=""
		elif tunnel.phase=="error":
			kind=tunnel.message
			endpoint.text=("本机  " if endpoint.text.begins_with("127.") else "局域网  ")+endpoint.text
		get_node("LineType").add_theme_color_override("font_color",STOP if tunnel.phase=="error" else LIME if endpoint.text==tunnel.address else BONE)
		endpoint.add_theme_color_override("font_color",LIME if endpoint.text==tunnel.address else Color("b1d9ff"))
		coat(copy_key,"green" if endpoint.text==tunnel.address else "ivory")
	get_node("LineType").text=kind
	copied=0; copy_key.text="复制"

func copy_address():
	if copy_key.disabled: return
	game.network_session.copy_invitation.call(endpoints[selected])
	copy_key.text="已复制"; copied=1.85

func on_bell():
	if game.phase=="lobby":
		game.network_session.report(not game.network_session.requested_check)
	elif game.phase=="menu" and ringing<0: ring(true)

func sync_lamps():
	var previous=total; total=0
	for id in sockets:
		if game.network_session.has_reported(id): total+=1
		sockets[id].queue_redraw()
	if revision!=-1 and total>previous:
		var all_here=total==sockets.size() and total>=2
		if ringing<0 or (all_here and not echo): ring(all_here)
	revision=game.network_session.revision
	led=game.network_session.has_reported(game.multiplayer.get_unique_id())
	ready_key.text="取消报到" if led else "按铃报到"
	coat(ready_key,"green" if led else "amber")
	status.text="已就绪    %d / %d"%[total,sockets.size()]
	queue_redraw()

func _process(delta):
	if not is_instance_valid(game) or hud.menu_controls!=get_parent(): return
	tick_ring(delta)
	if connecting:
		var remaining=maxi(0,game.connection_deadline-Time.get_ticks_msec())
		meter.max_value=game.connection_window()
		meter.value=remaining
		var step="等待房主应答"
		if game.join_step==game.JoinStep.REGISTER: step="已接通，等待房主确认加入"
		elif game.join_step==game.JoinStep.ROUND: step="已加入，等待房主同步进度"
		status.text="%s    /    %d 秒"%[step,ceili(remaining*.001)]
		queue_redraw()
	elif not sockets.is_empty():
		if game.authority: sync_mapping()
		if copied>0:
			copied-=delta
			if copied<=0: copy_key.text="复制"
		if revision!=game.network_session.revision: sync_lamps()

func leave():
	if game.phase=="connecting":
		game.return_menu(); game.menu_stage.present_network(hud,"join")
	elif game.phase=="lobby": game.return_menu()
	elif not mode.is_empty():
		game.network_error=""
		game.menu_stage.present_network(hud)
	else: hud.show_menu()
