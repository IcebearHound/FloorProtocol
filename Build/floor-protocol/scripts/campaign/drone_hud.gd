extends Control
## The cockpit is a single canvas over the game camera. No off-screen world,
## no viewport texture copies. Only transient menus allocate extra controls.
const Power=preload("res://scripts/campaign/drone_power.gd")
const Freight=preload("res://scripts/campaign/drone_freight.gd")
const Cargo=preload("res://scripts/campaign/fleet_load.gd")
const Art=preload("res://scripts/campaign/drone_art.gd")
const Items=preload("res://scripts/campaign/item_catalog.gd")
const Gauge=preload("res://assets/fonts/Oswald-Variable.ttf")
const Mint=Color("61f2c1")
const Amber=Color("ffc263")
const Coral=Color("ff786a")
const Night=Color("07161d")
const Glass=Color(.023,.054,.074,.78)
const Pale=Color("d3e1e7")
const Shadow=Color(0,.025,.04,.58)
const White=Color("f8fcff")
signal action(key: String, value: String)
signal dragged(delta: Vector2)

var buttons={}
var channels={}
var goods={}
var own=true
var live=false
var ready_count=0
var load_key=""
var offer={}
var page=""
var popup: Control
var note=""
var note_time=0.
var grid=false
var clear_view=false
var zoom=1
var precision=false
var boosted=false
var yaw=0.
var pitch=0.
var speed=0.
var climb=0.
var height=-1.
var distance=0.
var home=Vector2.ZERO
var battery=100 # local phone, even while monitoring a teammate
var energy=0.
var seconds=0
var cells=0
var serial=0
var phase="packed"
var site="door"
var rate=0.
var pad_offset=Vector2.ZERO
var pad_distance=0.
var strip=box(Color(.014,.043,.062,.65),14,Color(1,1,1,.14))
var backdrop: TextureRect
var dragging=false
var orbit=false
var origin=Vector2.ZERO
var stick=Vector2.ZERO
var drop_ready=false
var looking_down=false
var telemetry_shade=box(Color(.02,.05,.07,.4),17)
var note_shade=box(Glass,12)
var light_font: Font
var coach
var coach_shade=box(Glass,12)
var keycap=box(Color(Mint,.12),6,Color(Mint,.56))

func _ready():
	mouse_filter=MOUSE_FILTER_STOP
	name="FlightDeck"
	light_font=get_theme_default_font()
	backdrop=TextureRect.new()
	backdrop.mouse_filter=MOUSE_FILTER_IGNORE
	backdrop.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	backdrop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	backdrop.show_behind_parent=true
	add_child(backdrop)
	resized.connect(layout)

func fit(bounds: Vector2):
	var k=minf(1.0,minf(bounds.x/1152.,bounds.y/696.))
	scale=Vector2.ONE*k
	size=bounds/k

static func vignette(in_air: bool) -> GradientTexture2D:
	var ramp=GradientTexture2D.new()
	ramp.width=128; ramp.height=256
	ramp.gradient=Gradient.new()
	if in_air:
		ramp.fill_to=Vector2.DOWN
		ramp.gradient.offsets=PackedFloat32Array([0.,.14,.68,.89,1.])
		ramp.gradient.colors=PackedColorArray([Color(.005,.015,.03,.8),Color(.005,.015,.03,0),Color(.005,.015,.03,0),Color(.005,.015,.03,.36),Color(.005,.015,.03,.82)])
	else:
		ramp.fill=GradientTexture2D.FILL_RADIAL
		ramp.fill_from=Vector2(.5,.45); ramp.fill_to=Vector2(.5,1.1)
		ramp.gradient.colors=PackedColorArray([Color("193441"),Color("050d15")])
	return ramp

func shade():
	backdrop.texture=vignette(live)
	backdrop.visible=not clear_view

static func box(color: Color,r: int,border=Color.TRANSPARENT) -> StyleBoxFlat:
	var style=StyleBoxFlat.new()
	style.bg_color=color; style.set_corner_radius_all(r)
	if border.a>0:
		style.set_border_width_all(1); style.border_color=border
	return style

func button(parent: Control,id: String,symbol: String,caption: String,tip: String,extent: Vector2,callback: Callable,primary=false) -> Button:
	var b=Button.new()
	b.name=id; b.text=caption; b.tooltip_text=tip
	b.size=extent; b.focus_mode=FOCUS_NONE; b.flat=false
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size",18)
	b.add_theme_constant_override("h_separation",10)
	b.add_theme_constant_override("icon_max_width",25)
	b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER if caption=="" else HORIZONTAL_ALIGNMENT_LEFT
	if symbol!="": b.icon=Art.icon(symbol)
	var radius=int(extent.y*.5) if extent.x==extent.y else 13
	for state in ["normal","hover","pressed"]:
		var color=Mint if primary else Glass
		if state=="hover": color=Color("98ffda") if primary else Color("25414b")
		if state=="pressed": color=Color("48c8a1") if primary else Color("375c66")
		var style=box(color,radius,Color(1,1,1,.24) if not primary else Color.TRANSPARENT)
		var margin=16 if caption!="" and symbol!="" else 0
		style.content_margin_left=margin; style.content_margin_right=margin
		b.add_theme_stylebox_override(state,style)
		var tint=Night if primary else Mint if state=="hover" else White
		b.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",tint)
		b.add_theme_color_override("icon_"+state+"_color",tint)
	b.pressed.connect(callback)
	parent.add_child(b)
	if parent==self: buttons[id]=b
	return b

func command(key: String,value=""):
	action.emit(key,value)

func tool(id: String,symbol: String,tip: String,callback: Callable,diameter=50.):
	return button(self,id,symbol,"",tip,Vector2.ONE*diameter,callback)

func configure(in_air: bool,pilot: bool,channel: String,loaded: String,count: int):
	menu("")
	for b in buttons.values():
		remove_child(b); b.queue_free()
	buttons.clear()
	live=in_air; own=pilot; load_key=loaded; ready_count=count
	offer={}
	if not live: clear_view=false; zoom=1; precision=false
	elif phase!="manual": clear_view=false
	shade()
	tool("Back","back","返回手机主页",command.bind("home"))
	if channels.size()>1:
		var selector=button(self,"Channel","quad",channel.left(7),"切换图传",Vector2(204,50),menu.bind("channels"))
		selector.clip_text=true
	tool("Guide","help","操控指南  ·  H",menu.bind("help"))
	tool("Exit","close","关闭遥控器  ·  Esc",command.bind("close"))
	if live:
		tool("Clean","hide","隐藏或显示仪表  ·  V",toggle_clear)
		tool("Grid","grid","构图辅助线  ·  X",toggle_grid)
		button(self,"Zoom","","%d×"%zoom,"滚轮变焦  ·  1× / 2× / 4×",Vector2(56,56),change_zoom.bind(1,true))
		if own:
			if phase=="manual":
				tool("Gimbal","gimbal","垂直俯视 / 回正  ·  G",command.bind("gimbal"))
				tool("Mode","mode","切换精细操控  ·  C",command.bind("mode"))
				if loaded=="":
					button(self,"DroneLoad","cargo","装货","选择一件背包物品  ·  F",Vector2(128,56),menu.bind("cargo"))
				elif loaded not in Freight.STORY:
					drop_ready=height>=0. and height<=6.
					button(self,"DroneUnload","down","放下货物","在空地上方卸货  ·  F",Vector2(162,56),command.bind("unload"),true)
					button(self,"DroneLow","down","降至 6 m","降到卸货高度，再次点击或用方向控制取消",Vector2(162,56),command.bind("lower")).self_modulate=Amber
				if loaded=="" or loaded in Freight.STORY:
					button(self,"DroneExchange","cargo","取箱  F" if loaded=="" else "交接  F","在当前交接点取货或送达",Vector2(128,56),exchange,true)
				button(self,"DroneHome","rth","召回","自动返航至充电底座  ·  R",Vector2(128,56),command.bind("return")).self_modulate=Mint
			elif phase=="return" and energy>Power.RETURN:
				button(self,"DroneResume","manual","接管","退出返航，恢复手动飞行  ·  R",Vector2(128,56),command.bind("resume"))
			button(self,"DronePack","pack","回收","连同剩余货物收回背包",Vector2(128,56),command.bind("pack"))
	elif serial>0:
		if phase=="packed":
			button(self,"DroneSite","dock",Power.SITES[site],"选择充电底座位置",Vector2(168,50),menu.bind("site"))
			button(self,"DronePlace","bolt","停靠充电" if rate>0. else "停靠底座","将这架无人机放在底座上",Vector2(174,60),command.bind("place"),energy<=Power.RETURN)
			if count>1:
				tool("Previous","back","上一架",command.bind("cycle","prev"),42.)
				tool("Next","next","下一架",command.bind("cycle","next"),42.)
		else:
			button(self,"DronePack","pack","召回背包","连同货物一起回收",Vector2(174,60),command.bind("pack"))
		if energy>Power.RETURN:
			button(self,"DroneLaunch","launch","起飞   ·   空格","面向空地起飞" if phase=="packed" else "从停机处起飞",Vector2(204,60),command.bind("launch"),true)
	else:
		button(self,"DroneStore","shop","前往商城","购买飞行无人机",Vector2(204,60),command.bind("shop"),true)
	if own and serial>0:
		var swap=button(self,"DroneSwap","cell","换电  ×%d"%cells if cells else "备用电池","更换无人机备用电池",Vector2(148 if live else 168,48 if live else 50),menu.bind("swap"))
		swap.self_modulate=Amber if energy<=Power.WARNING else White
	layout()
	update_tools()

func at_station() -> bool:
	return not offer.is_empty() and offer.reason==""

func exchange():
	if at_station(): command("exchange",offer.key)
	elif not offer.is_empty(): toast(offer.reason)
	else: toast("在身边悬停，退出图传后对准无人机按 E 接货")

func update_tools():
	for id in buttons:
		buttons[id].visible=not clear_view or id=="Clean"
	buttons.Guide.visible=not clear_view
	if live:
		buttons.Clean.modulate.a=.45 if clear_view else 1.
		buttons.Grid.self_modulate=Mint if grid else White
		buttons.Zoom.text="%d×"%zoom
		if own and phase=="manual":
			buttons.Mode.self_modulate=Mint if precision else White
			looking_down=pitch< -1.2
			buttons.Gimbal.icon=Art.icon("level" if looking_down else "gimbal")
			if buttons.has("DroneExchange"):
				buttons.DroneExchange.visible=not clear_view and at_station()
				if buttons.has("DroneLoad"): buttons.DroneLoad.visible=not clear_view and not at_station()
			if buttons.has("DroneUnload"):
				drop_ready=height>=0. and height<=6.
				buttons.DroneUnload.visible=drop_ready and not clear_view
				buttons.DroneLow.visible=not drop_ready and not clear_view
	backdrop.visible=not clear_view
	queue_redraw()

func place(id: String,x: float,y: float):
	if buttons.has(id): buttons[id].position=Vector2(x,y).round()

func layout():
	place("Back",28,23)
	place("Channel",256 if live and size.x>=1340 else 28 if live else 94,85 if live and size.x<1340 else 23)
	place("Guide",size.x-144,23)
	place("Exit",size.x-78,23)
	place("Clean",size.x-210 if size.x>=1340 else size.x-78,23 if size.x>=1340 else 88)
	var middle=roundf(size.y*.5)
	place("Zoom",size.x-90,middle-28)
	place("Grid",size.x-87,middle-98)
	place("Gimbal",size.x-87,middle+48)
	place("Mode",size.x-87,middle+116)
	place("DroneLoad",size.x-308,size.y-94)
	place("DroneExchange",size.x-308,size.y-94)
	place("DroneUnload",size.x-342,size.y-94)
	place("DroneLow",size.x-342,size.y-94)
	var mid=size.x*.5
	if live:
		place("DronePack",size.x-164,size.y-94)
		place("DroneHome",size.x-486 if load_key!="" else size.x-452,size.y-94)
		place("DroneResume",size.x-308,size.y-94)
		place("DroneSwap",size.x-192,94)
		if size.x<1340: place("DroneSwap",size.x-244,90)
	else:
		place("Previous",mid-169,middle-257)
		place("Next",mid+127,middle-257)
		place("DroneSite",mid-457,middle+78)
		place("DroneSwap",mid+289,middle+78)
		var left=mid-197 if buttons.has("DroneLaunch") else mid-87
		place("DronePack",left,middle+211)
		place("DronePlace",left,middle+211)
		place("DroneLaunch",mid-7,middle+211)
		place("DroneStore",mid-102,middle+211)
	if is_instance_valid(popup):
		match page:
			"cargo": popup.position=Vector2(size.x-36-popup.size.x,size.y-112-popup.size.y)
			"channels": popup.position=buttons.Channel.position+Vector2(0,62)
			_: popup.position=(size-popup.size)*.5
	queue_redraw()

func toggle_clear():
	menu("")
	clear_view=not clear_view
	update_tools()

func toggle_grid():
	grid=not grid; update_tools()

func change_zoom(direction: int,cycle=false):
	if not live: return
	var value=zoom*2 if direction>0 else zoom>>1
	zoom=1 if cycle and value>4 else clampi(value,1,4)
	update_tools()

func toast(text: String):
	note=text; note_time=2.4; queue_redraw()

func release_stick():
	if orbit: queue_redraw()
	stick=Vector2.ZERO; dragging=false; orbit=false

func _gui_input(event: InputEvent):
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		release_stick()
		if event.pressed:
			if page!="": menu("")
			elif live and own and phase=="manual":
				dragging=true; origin=event.position
				orbit=event.button_index==MOUSE_BUTTON_RIGHT
				queue_redraw()
		accept_event()
	elif event is InputEventMouseMotion and dragging and live and own and page=="":
		if orbit and event.button_mask&MOUSE_BUTTON_MASK_RIGHT:
			stick=((event.position-origin)/74.).limit_length()
			queue_redraw()
		elif event.button_mask&MOUSE_BUTTON_MASK_LEFT:
			dragged.emit(event.relative)
		else: release_stick()
	if event is InputEventMouseButton and event.pressed and live and page=="" and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		change_zoom(1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1)
		accept_event()

func choose(key: String,value: String):
	menu("")
	command(key,value)

func menu(next: String):
	if is_instance_valid(popup):
		remove_child(popup); popup.queue_free(); popup=null
	if page==next: next=""
	page=next; release_stick()
	if page=="": queue_redraw(); return
	if page=="cargo" and goods.is_empty():
		page=""; toast("背包里没有可装载的物品"); return
	popup=Panel.new()
	popup.name="FlightMenu"
	popup.add_theme_stylebox_override("panel",box(Color(.025,.068,.084,.97),17,Color(1,1,1,.23)))
	add_child(popup)
	if page in ["swap","site"]:
		popup.size=Vector2(436,238)
		button(popup,"Dismiss","close","","关闭",Vector2(38,38),menu.bind("")).position=Vector2(381,16)
		if page=="site":
			var x=22
			for key in Power.SITES:
				button(popup,"Site_"+key,"dock",Power.SITES[key],"将底座放在"+Power.SITES[key],Vector2(188,55),choose.bind("site",key),key==site).position=Vector2(x,151)
				x+=204
		elif cells==0:
			button(popup,"BuyCell","shop","前往商城  ·  ¥%d"%Items.DEFINITIONS.drone_cell.price,"购买无人机备用电池",Vector2(244,55),choose.bind("shop",""),true).position=Vector2(96,151)
		elif energy<99.:
			button(popup,"SwapCell","cell","换上满电电池","消耗一块备用电池",Vector2(244,55),choose.bind("swap",str(serial)),true).position=Vector2(96,151)
		else:
			button(popup,"KeepCell","","继续","关闭",Vector2(200,55),menu.bind("")).position=Vector2(118,151)
		popup.draw.connect(draw_setting)
		popup.queue_redraw()
	elif page=="help":
		popup.size=Vector2(468,568)
		button(popup,"Dismiss","close","","关闭",Vector2(38,38),menu.bind("")).position=Vector2(409,15)
		popup.draw.connect(draw_help)
		popup.queue_redraw()
	elif page=="channels":
		popup.size=Vector2(234,channels.size()*52+20)
		var i=0
		for token in channels:
			var b=button(popup,"Feed"+str(i),"quad",str(channels[token]).left(8),"切换图传",Vector2(214,46),choose.bind("watch",token))
			b.position=Vector2(10,10+i*52)
			i+=1
	else:
		var columns=mini(5,goods.size())
		popup.size=Vector2(24+columns*82,24+ceili(float(goods.size())/columns)*76)
		var i=0
		for item in goods:
			var tip=Items.title(item)+"  ×"+str(goods[item])+"  ·  "+Cargo.kg(Cargo.flight_grams(item))+" kg / 件"
			if item in Freight.STORY: tip+="  ·  任务交接"
			var b=button(popup,"Load_"+item,"","",tip,Vector2(76,70),choose.bind("load",item))
			b.position=Vector2(14+(i%columns)*82,14+floori(float(i)/columns)*76)
			b.icon=Items.ui_icon(item)
			b.add_theme_constant_override("icon_max_width",52)
			if item in Freight.STORY:
				var badge=Label.new()
				badge.text="任务"; badge.position=Vector2(4,1)
				badge.add_theme_color_override("font_color",Mint)
				badge.add_theme_color_override("font_outline_color",Night)
				badge.add_theme_constant_override("outline_size",4)
				badge.add_theme_font_size_override("font_size",14)
				badge.mouse_filter=MOUSE_FILTER_IGNORE
				b.add_child(badge)
			i+=1
	layout()

func draw_setting():
	if not is_instance_valid(popup): return
	var title="底座位置" if page=="site" else "无人机备用电池"
	var detail="在底座附近低空悬停或下降，自动停靠充电。"
	if page=="swap":
		detail="背包里没有备用电池，可在商城补给区购买。" if cells==0 else "电量充足，无需更换。" if energy>=99. else "消耗 1 块备用电池，旧电池将被回收。"
	popup.draw_string(light_font,Vector2(26,45),title,HORIZONTAL_ALIGNMENT_LEFT,-1,21,Mint)
	popup.draw_string(light_font,Vector2(26,86),detail,HORIZONTAL_ALIGNMENT_LEFT,-1,17,White)
	var line="市电供电" if rate>100./Power.BACKUP_SECONDS else "住宅备用供电" if rate>0. else "底座停电，请接通住宅备用电源"
	if page=="swap": line="%02d 号机   ·   %d%%   →   100%%"%[serial,Power.percent(energy)]
	popup.draw_string(light_font,Vector2(26,119),line,HORIZONTAL_ALIGNMENT_LEFT,-1,16,Pale)

func draw_help():
	if not is_instance_valid(popup): return
	popup.draw_string(light_font,Vector2(26,43),"飞行操控",HORIZONTAL_ALIGNMENT_LEFT,-1,21,Mint)
	var y=85
	for pair in [["W A S D","前后与横移"],["空格  /  Ctrl","上升与下降"],["Shift  /  C","按住加速  /  切换精细模式"],["左拖  /  右拖","转动镜头  /  持续转向"],["滚轮  /  G","变焦  /  俯视与回正"],["F","身边装货，普通货物 6 米内放下"],["任务交接  /  F","在档案箱、交接桌或绿箱上方"],["地面接力  /  E","对准悬停的无人机装卸任务物品"],["R","返航或接管  ·  H 标记底座"],["V  /  X","收起仪表  /  构图线"],["Esc","退出图传，自动悬停"]]:
		popup.draw_string(light_font,Vector2(26,y),pair[0],HORIZONTAL_ALIGNMENT_LEFT,-1,17,White)
		popup.draw_string(light_font,Vector2(217,y),pair[1],HORIZONTAL_ALIGNMENT_LEFT,-1,16,Pale)
		y+=44

func label(at: Vector2,text: String,point=17,color=White,center=false,font: Font=null):
	if not font: font=light_font
	if center: at.x-=font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,point).x*.5
	at=at.round()
	draw_string(font,at+Vector2(1,2),text,HORIZONTAL_ALIGNMENT_LEFT,-1,point,Shadow)
	draw_string(font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,point,color)

func icon(key: String,at: Vector2,color=White,span=24.):
	draw_texture_rect(Art.icon(key),Rect2(at-Vector2.ONE*span*.5,Vector2.ONE*span),false,color)

func stroke(a: Vector2,b: Vector2,color=White,width=1.5):
	draw_line(a,b,color,width,true)

func crosshair(at: Vector2):
	for dir in [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]:
		stroke(at+dir*6.,at+dir*17.,Shadow,4.)
		stroke(at+dir*6.,at+dir*17.,White,1.8)
	draw_circle(at,2.2,Mint,true,-1,true)

func compass():
	var edge=clampf(size.x*.5-(534 if size.x>=1340 else 468),96.,194.)
	tape(self,Vector2(size.x*.5,28),-yaw,edge)

static func bearing_label(canvas: Control,at: Vector2,text: String,px: int,ink: Color):
	var pos=at.round()-Vector2(36,0)
	canvas.draw_string(Gauge,pos+Vector2(1,2),text,HORIZONTAL_ALIGNMENT_CENTER,72.,px,Color(Shadow,ink.a*.58))
	canvas.draw_string(Gauge,pos,text,HORIZONTAL_ALIGNMENT_CENTER,72.,px,ink)

static func tape(canvas: Control,center: Vector2,angle: float,edge: float):
	var heading=fposmod(rad_to_deg(angle),360.)
	var tick=roundi(heading/5.)
	for i in range(tick-10,tick+11):
		var diff=float(i*5)-heading
		var x=diff*3.7
		if absf(x)<36 or absf(x)>edge: continue
		var major=i%6==0
		var a=center+Vector2(x,0)
		var tone=Color(White,clampf((edge-absf(x))/38.,0.,.94))
		canvas.draw_line(a,a+Vector2(0,12 if major else 6),tone,2. if major else 1.3,true)
		if major:
			var n=posmod(i*5,360)
			bearing_label(canvas,a+Vector2(0,31),{0:"N",90:"E",180:"S",270:"W"}.get(n,str(n)),14,tone)
	canvas.draw_colored_polygon(PackedVector2Array([center+Vector2(-5,-11),center+Vector2(5,-11),center+Vector2(0,-5)]),Mint)
	bearing_label(canvas,center+Vector2(0,23),"%03d°"%posmod(roundi(heading),360),23,Mint)
	var direction=posmod(roundi(heading/45.),8)
	bearing_label(canvas,center+Vector2(0,44),["N","NE","E","SE","S","SW","W","NW"][direction],14,White)

func scope():
	var y=size.y*.5
	var degrees=rad_to_deg(pitch)
	for mark in range(-90,61,5):
		var a=Vector2(32,y+(degrees-mark)*3.4)
		if absf(a.y-y)>131 or absf(a.y-y)<28: continue
		var heavy=mark%30==0
		stroke(a,a+Vector2(25 if heavy else 12 if mark%10==0 else 6,0),Color(White,.94 if heavy else .64),1.7 if heavy else 1.2)
		if heavy: label(a+Vector2(36,5),str(mark)+"°",14,Pale,false,Gauge)
	draw_rect(Rect2(26,y-17,63,34),Glass)
	draw_rect(Rect2(26,y-17,3,34),Mint)
	label(Vector2(57,y+7),"%d°"%roundi(degrees),18,White,true,Gauge)

func radar(at: Vector2):
	draw_circle(at,71,Glass,true,-1,true)
	draw_arc(at,70,0,TAU,72,Color(White,.48),1.4,true)
	draw_arc(at,40,0,TAU,48,Color(Pale,.3),1.,true)
	for i in 24:
		var axis=Vector2.UP.rotated(yaw+i*TAU/24.)
		stroke(at+axis*61,at+axis*67,Color(Pale,.55))
	var north=Vector2.UP.rotated(yaw)
	draw_circle(at+north*61,9,Night,true,-1,true)
	label(at+north*61+Vector2(0,5),"N",14,White,true,Gauge)
	var cone=PackedVector2Array([at])
	for i in 17: cone.append(at+Vector2.UP.rotated((i-8)*.094/zoom)*56)
	draw_colored_polygon(cone,Color(Mint,.2))
	if home.length()>.8:
		var operator=at+home.normalized().rotated(yaw)*clampf(home.length()*1.4,17.,45.)
		draw_circle(operator,5.,Night,true,-1,true)
		draw_circle(operator,3.4,White,true,-1,true)
	if pad_offset.length()>.35:
		var marker=at+pad_offset.normalized().rotated(yaw)*clampf(pad_offset.length()*1.4,30.,49.)
		stroke(at,marker,Color(Amber,.7),1.2)
		draw_circle(marker,10,Amber,true,-1,true)
		draw_string(Gauge,marker+Vector2(-4,5),"H",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Night)
	if not offer.is_empty():
		var to=Vector2(offer.offset.x,offer.offset.z).rotated(yaw)
		var mark=at+to.normalized()*clampf(to.length()*13.,0.,54.)
		draw_arc(mark,8.,0.,TAU,24,Night,5.,true)
		draw_arc(mark,8.,0.,TAU,24,Mint,2.5,true)
	draw_colored_polygon(PackedVector2Array([at+Vector2(0,-12),at+Vector2(10,9),at+Vector2(0,5),at+Vector2(-10,9)]),Mint)

func value(at: Vector2,symbol: String,number: String,unit: String):
	icon(symbol,at+Vector2(0,-9),Mint,22.)
	label(at+Vector2(21,0),number,28,White,false,Gauge)
	var w=Gauge.get_string_size(number,HORIZONTAL_ALIGNMENT_LEFT,-1,28).x
	label(at+Vector2(49+w,0),unit,16,Pale,true)

func flight():
	if grid:
		for i in [1.,2.]:
			stroke(Vector2(size.x*i/3.,0),Vector2(size.x*i/3.,size.y),Color(1,1,1,.36),1.)
			stroke(Vector2(0,size.y*i/3.),Vector2(size.x,size.y*i/3.),Color(1,1,1,.36),1.)
	var color=Coral if phase=="emergency" else Amber if boosted or phase=="return" else Mint
	var mode="!" if phase=="emergency" else "R" if phase=="return" else "S" if boosted else "C" if precision else "N"
	draw_circle(Vector2(114,48),20,color,true,-1,true)
	draw_string(Gauge,Vector2(97,56),mode,HORIZONTAL_ALIGNMENT_CENTER,34,23,Night)
	var status="监看" if not own else "极速" if boosted else "精细" if precision else "悬停中" if speed<.12 and absf(climb)<.12 else "飞行中"
	if phase=="return": status="自动返航"
	if phase=="emergency": status="紧急降落"
	label(Vector2(148,55),status,20,White)
	if (phase=="return" or energy<=Power.WARNING) and (note_time<=0 or page!=""):
		var alert="电量偏低  ·  10% 自动返航" if phase=="manual" else "紧急降落  ·  保留货物" if phase=="emergency" else "返航至%s    %.1f m"%[Power.SITES[site],pad_distance]
		var pos=Vector2(size.x*.5,111)
		draw_style_box(note_shade,Rect2(pos-Vector2(139,21),Vector2(278,42)))
		label(pos+Vector2(0,6),alert,17,Coral if phase=="emergency" else Amber,true)
	compass()
	scope()
	crosshair(size*.5)
	radar(Vector2(107,size.y-107))
	draw_style_box(telemetry_shade,Rect2(191,size.y-146,342,118))
	var at=Vector2(221,size.y-101)
	value(at,"vertical","%+.1f"%climb if absf(climb)>.05 else "0.0","m/s")
	value(at+Vector2(171,0),"horizontal","%.1f"%speed,"m/s")
	value(at+Vector2(0,53),"height","%.1f"%height if height>=0 else "—","m")
	value(at+Vector2(171,53),"distance","%.1f"%distance,"m")
	if own and phase=="manual" and (not offer.is_empty() or load_key in Freight.STORY):
		var text="悬停交接  ·  在地面对准无人机按 E 接货"
		if not offer.is_empty():
			text=offer.label+"  ·  按 F "+("接货" if load_key=="" else "交付") if at_station() else "%s  ·  %.1f m"%[offer.reason,offer.offset.length()]
		var width=light_font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+32
		var pos=size-Vector2(36+width,185)
		draw_style_box(note_shade,Rect2(pos,Vector2(width,36)))
		label(pos+Vector2(16,24),text,17,Mint)
	if not own:
		label(size-Vector2(135,62),"队友图传  /  只读",17,Pale,true)
	if load_key!="":
		var cargo_name=Items.title(load_key)+"   "+Cargo.payload("drone",Cargo.flight_grams(load_key))
		var text_width=light_font.get_string_size(cargo_name,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
		var point=size-Vector2(262 if phase=="manual" or buttons.has("DroneResume") else 188,123)
		draw_style_box(note_shade,Rect2(point-Vector2(text_width*.5+30,18),Vector2(text_width+60,36)))
		draw_texture_rect(Items.ui_icon(load_key),Rect2(point-Vector2(text_width*.5+21,13),Vector2(26,26)),false)
		label(point+Vector2(15,6),cargo_name,16,White,true)
	if coach and coach.hint!="" and page=="" and own and phase=="manual":
		teaching_cue()
	if orbit:
		draw_circle(origin,43,Color(Night,.46),true,-1,true)
		draw_arc(origin,43,0,TAU,48,Color(White,.55),1.5,true)
		draw_circle(origin+stick*38,10,Mint,true,-1,true)

func teaching_cue():
	var fade=coach.opacity()
	var at=Vector2(roundf(size.x*.5),size.y-180.)
	var cap=coach.hint
	var w=light_font.get_string_size(cap,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+22.
	var left=at.x-(w+72.)*.5
	draw_set_transform(Vector2(left,at.y))
	coach_shade.bg_color=Color(Glass,fade*.82)
	keycap.bg_color=Color(Mint,fade*.12); keycap.border_color=Color(Mint,fade*.56)
	draw_style_box(coach_shade,Rect2(0,-22,w+72.,44))
	draw_style_box(keycap,Rect2(7,-15,w,30))
	draw_string(light_font,Vector2(7,6),cap,HORIZONTAL_ALIGNMENT_CENTER,w,16,Color(Mint,fade))
	draw_string(light_font,Vector2(w+7.,6),coach.WORDS[cap],HORIZONTAL_ALIGNMENT_CENTER,60.,16,Color(White,fade))
	draw_set_transform(Vector2.ZERO)

func cell_color(level: float) -> Color:
	return Coral if level<=Power.RETURN else Amber if level<=Power.WARNING else Mint

func pad():
	var center=size*.5
	for x in range(-18,19):
		for y in range(-7,8):
			if abs(x)>9: draw_circle(center+Vector2(x*30,y*30),1,Color(.62,.82,.9,.15))
	draw_texture_rect(Art.blueprint(),Rect2(center-Vector2(238,207),Vector2(476,384)),false)
	var title="飞行准备" if serial>0 else "尚未配备无人机"
	var caption="商城  /  补给   ·   ¥%d   ·   含充电底座"%Items.DEFINITIONS.drone.price
	var tone=Pale
	if serial>0:
		caption="面向空地起飞  ·  底座在"+Power.SITES[site]
		if rate==0.:
			caption="底座停电  ·  接通住宅备用电源后可充电"; tone=Amber
		if phase=="docked":
			title="已停靠" if energy>=100. or rate==0. else "正在充电"
			if energy>=100.: caption=Power.SITES[site]+"  ·  电量已满"
			elif rate==0.:
				caption=Power.SITES[site]+"  ·  底座停电，请接通住宅备用电源"; tone=Amber
			else:
				var source="市电" if rate>100./Power.BACKUP_SECONDS else "备用电源"
				caption="%s  ·  %s  ·  %s 后充满"%[Power.SITES[site],source,Power.clock(ceili((100.-energy)/rate))]
				tone=Mint
		elif phase=="grounded":
			title="就地降落"
			caption="可直接换电，或收回背包后放上底座"
		elif energy<=Power.RETURN:
			caption="底座停电，请接通住宅备用电源或换电" if rate==0. else "电量需超过 10% 才能起飞，请充电或换电"
			tone=Amber
		if load_key!="": caption+="  ·  携带"+Items.title(load_key)
		title="%02d  /  "%serial+title
	label(center+Vector2(0,-223),title,29,White,true)
	for i in [-1,1]:
		var at=center+Vector2(i*373,-12)
		var tint=Color(.48,.8,.86,.52)
		stroke(at-Vector2(i*74,0),center+Vector2(i*238,-12),tint)
		draw_circle(center+Vector2(i*238,-12),3,Mint)
		var symbol="mode" if i<0 else "cargo"
		var value_text="23 m/s" if i<0 else "1"
		var name_text="最高速度" if i<0 else "载货件数"
		var accent=Mint
		if serial>0:
			symbol="bolt" if i<0 and phase=="docked" and rate>0. else "quad" if i<0 else "timer"
			value_text=str(Power.percent(energy))+"%" if i<0 else Power.clock(seconds)
			name_text="无人机电量" if i<0 else "预计巡航时间"
			accent=cell_color(energy)
		icon(symbol,at-Vector2(0,51),accent,30.)
		label(at+Vector2(0,7),value_text,34,White,true,Gauge)
		label(at+Vector2(0,43),name_text,16,Pale,true)
		if serial>0 and i<0:
			draw_rect(Rect2(at+Vector2(-60,59),Vector2(120,4)),Color(Pale,.24))
			draw_rect(Rect2(at+Vector2(-60,59),Vector2(1.2*energy,4)),accent)
	var cargo_text="载重   "+Cargo.payload("drone",Cargo.flight_grams(load_key))
	var seat=center+Vector2(0,138)
	draw_style_box(note_shade,Rect2(seat-Vector2(99,20),Vector2(198,40)))
	icon("cargo",seat-Vector2(74,0),Mint,21.)
	label(seat+Vector2(14,6),cargo_text,17,White,true)
	label(center+Vector2(0,193),caption,18,tone,true)

func meter(at: Vector2,symbol: String,caption: String,number: String,tint: Color,level=-1.):
	icon(symbol,at+Vector2(10,0),tint,23.)
	label(at+Vector2(30,-6),caption,14,Pale)
	label(at+Vector2(30,17),number,20,White,false,Gauge)
	if level>=0.:
		draw_rect(Rect2(at+Vector2(0,17),Vector2(20,3)),Color(White,.32))
		draw_rect(Rect2(at+Vector2(0,17),Vector2(level*.2,3)),tint)

func power_strip():
	var right=size.x-(224 if live and size.x>=1340 else 158)
	var origin=Vector2(right,48)
	if live:
		draw_style_box(strip,Rect2(origin-Vector2(297,32),Vector2(297,64)))
		meter(origin-Vector2(282,0),"quad","无人机",str(Power.percent(energy))+"%",cell_color(energy),energy)
		meter(origin-Vector2(183,0),"timer","续航",Power.clock(seconds),cell_color(energy))
		stroke(origin-Vector2(94,18),origin+Vector2(-94,18),Color(White,.23),1.)
	meter(origin-Vector2(78,0),"phone","手机",str(battery)+"%",cell_color(battery),battery)

func _draw():
	if buttons.is_empty(): return
	if not clear_view:
		if live: flight()
		else: pad()
	if not clear_view or energy<=Power.WARNING: power_strip()
	if note_time>0 and page=="":
		var y=111 if live else size.y-42
		var pos=Vector2(size.x*.5,y)
		var w=light_font.get_string_size(note,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+48
		draw_style_box(note_shade,Rect2(pos-Vector2(w*.5,22),Vector2(w,44)))
		label(pos+Vector2(0,6),note,17,cell_color(energy) if live and energy<=Power.WARNING else White,true)
