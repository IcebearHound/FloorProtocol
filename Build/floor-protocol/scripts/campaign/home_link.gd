extends VBoxContainer
## The owner's panel is also the installation remote: an empty lens sets
## a waypoint, a fitted lens opens its existing, authoritative optical feed.
const Ink=preload("res://scripts/registry_skin.gd")
const Items=preload("res://scripts/item_icons.gd")
const Glass=preload("res://scripts/campaign/phone_glass_theme.gd")
const Desk=preload("res://scripts/campaign/camera_desk.gd")
const GREEN=Color("97e2d0")
const AMBER=Color("f6c285")
const COLD=Color("94b8d6")
const Posts=preload("res://scripts/campaign/camera_watch_posts.gd")
const Flow=preload("res://scripts/campaign/camera_watch_flow.gd")
const SITE_NAMES={"room0":"西卧室","room1":"南卧室","room2":"北卧室","garage":"车库","yard":"侧院",
	"entry":"门前","living":"客厅","backyard":"后院","elevator":"北侧","south":"西南侧","west":"西侧"}
var c
var phone
var previews=[]
var preview_timer=0.

static func short_name(key: String) -> String:
	var site=key.trim_prefix("b_")
	return ("B·" if site!=key else "")+SITE_NAMES.get(site,Posts.NAMES.get(site,site))

static func readout(chapter) -> Dictionary:
	var power=chapter.phone_power
	var view=chapter.public
	var handset=chapter.handbook.phone
	var prep=view.get("five_day",{}).get("world",{}).get("preparation",{})
	var bot=view.get("spiderbot",{})
	var connected=handset.device_online("monitor")
	var slots=[]
	var work=false
	if chapter.five_day.enabled():
		var fittings=chapter.five_day.preparation.surveillance
		work=fittings.installing()
		if work: slots=fittings.required()
	var cameras=view.get("cameras",{})
	# Keep old cameras on the switchboard, not on today's installation bill.
	var coverage=""
	if work:
		var installed=slots.filter(func(key): return cameras.has(key)).size()
		if installed<slots.size(): coverage="已装 %d / %d  ·  点空位标记"%[installed,slots.size()]
	for key in cameras:
		if key not in slots: slots.append(key)
	var sockets=[]
	var live=0
	for key in slots:
		var fitted=cameras.has(key)
		var sending=connected and fitted and chapter.Household.camera_online(view,key)
		if sending: live+=1
		sockets.append([key,short_name(key),fitted,sending,chapter.handbook.tracked_place=="camera_"+key,chapter.Layout.camera_label(key)])
	var available=power.router_powered()
	var supply=("市电" if power.mains(view) else "备用电源") if available else "断电"
	var controller=[]
	if bot.get("owned",false):
		var status="等待配对"
		if bot.get("destroyed",false): status="已损毁"
		elif bot.get("paired",false): status="已配对" if handset.device_online("spiderbot") else "信号中断"
		controller=[status,roundi(float(bot.get("battery",100)))]
	var alarm={}
	if prep.get("stock_received",false):
		var f=view.five_day
		var level=ceili(float(prep.get("alarm_energy",100)))
		var status="响铃中" if prep.get("alarm_on",false) else "没电了" if level<=0 else "待机" if prep.get("alarm_tested",false) else "待测试"
		var mode="locate" if chapter.targets.has("five_fixed_alarm") else ""
		var blocked=""
		if f.get("event","") in ["D5-03","D5-04"]:
			if f.world.get("well_aid",{}).get("alarm_on",false):
				status="外墙喇叭响着"
				mode="monitor" if connected and not cameras.is_empty() and view.get("flags",{}).get("terminal_unlocked",false) else ""
			elif connected and preload("res://scripts/campaign/five_day_well_aid.gd").can_start(f):
				mode="outside"
				status="外墙喇叭待机"
		elif Flow.Shift.remote_alarm(f):
			mode="monitor"
			if Flow.Shift.alarm_shortcut(f) and not bot.get("destroyed",false):
				mode="start"
				blocked=chapter.five_day.lure.alarm_start_blocker(f) if connected else "请先连接家庭网络或开启蜂窝数据。"
		alarm={"status":status,"level":level,"mode":mode,"blocked":blocked}
	var shipment=""
	var order=view.get("five_day",{}).get("order",{})
	if slots.is_empty() and order.get("status","")=="paid":
		shipment=preload("res://scripts/campaign/phone_market.gd").story_status(order,int(view.day))
	return {"link":power.wifi_status(),"wire":power.household_link(),"wan":power.wifi_online(),"shipment":shipment,
		"connected":connected,"wifi":power.wifi_connected(),
		"gate_monitor":chapter.five_day.enabled() and chapter.five_day.evacuation.observation.available(view.five_day),
		"cell":power.cellular_in_use(),"supply":supply,"router":available,
		"sockets":sockets,"fitted":cameras.size(),"live":live,"work":work,"coverage":coverage,
		"duty":Flow.Shift.assigned(chapter),
		"bot":controller,"alarm":alarm,"unlocked":view.get("flags",{}).get("terminal_unlocked",false)}

func setup(handset):
	name="HomeLink"; phone=handset; c=phone.c
	var view=readout(c)
	add_theme_constant_override("separation",11)
	var rail=device("network","House Wi-Fi",view.link,-1,"网络设置",network)
	var circuit=Circuit.new()
	circuit.name="Supply"; circuit.state=view
	circuit.custom_minimum_size.y=117 if view.sockets.is_empty() and view.bot.is_empty() else 68
	circuit.mouse_filter=Control.MOUSE_FILTER_IGNORE
	circuit.accessibility_name=view.supply+"，"+("路由器通电" if view.router else "路由器断电")+"，"+("家庭网络已连接" if view.wire else "家庭网络未连接")
	rail.add_child(circuit)
	if view.gate_monitor:
		device("camera","地下双闸","排水道栅栏 · 车站铁门",-1,"查看双闸监控",phone.open.bind("gate_monitor"))
	if not view.shipment.is_empty():
		device("camera","家用摄像头 ×2",view.shipment,-1,"配送进度",delivery_chat)
	if not view.sockets.is_empty():
		var feeds="%d 路在线   /   %d 个镜头"%[view.live,view.fitted]
		if not view.coverage.is_empty(): feeds=view.coverage
		var enabled=view.fitted>0 and view.unlocked
		var action="打开实时画面" if view.live>0 else "查看监控" if view.connected else "检查连接"
		var connect_feed=phone.open.bind("monitor")
		if not view.duty.is_empty() and view.connected:
			action="查看 · "+short_name(view.duty)
			connect_feed=choose.bind(view.duty,true)
		var bar=device("camera","联防监控" if view.sockets.any(func(s):return s[0] in Posts.STREET) else "住宅监控",feeds,-1,action if enabled else "",connect_feed)
		bar.add_child(lens_grid(view.sockets))
	if not view.bot.is_empty():
		device("spiderbot","SpiderBot",view.bot[0],view.bot[1],"查看设备",phone.open.bind("spiderbot"))
	if not view.alarm.is_empty():
		var alarm=view.alarm
		if alarm.mode=="outside":
			device("fixed_alarm","一楼警报器",alarm.status,alarm.level,"开外墙喇叭",
				c.request.bind("five_well_aid","phone_on",c.public.five_day.event),"HomeSpeakerStart")
		elif alarm.mode=="start":
			device("fixed_alarm","独立警报器",alarm.status,alarm.level,"开启固定警报",
				c.request.bind("five_lure","alarm_on","handbook"),"HomeAlarmStart",alarm.blocked)
		else:
			var action="查看监控" if alarm.mode=="monitor" else "定位设备" if alarm.mode=="locate" else ""
			device("fixed_alarm","独立警报器",alarm.status,alarm.level,action,Flow.open_alarm.bind(c) if alarm.mode=="monitor" else locate)

func lens_grid(sockets: Array) -> GridContainer:
	# Balance up to eleven sockets (nine new, two from the previous nights).
	var row=GridContainer.new()
	var span=5 if sockets.any(func(s):return str(s[0]).begins_with("b_")) else 6
	row.columns=ceili(float(sockets.size())/maxi(1,ceili(float(sockets.size())/span)))
	row.add_theme_constant_override("h_separation",5)
	row.add_theme_constant_override("v_separation",5)
	for slot in sockets:
		var camera=Socket.new(); row.add_child(camera); camera.setup(slot)
		camera.pressed.connect(choose.bind(slot[0],slot[2]))
		if slot[3] and c.public.get("flags",{}).get("terminal_unlocked",false):
			camera.attach(Desk.sample(c,slot[0]))
			previews.append(camera)
	return row

func _process(delta: float):
	if previews.is_empty() or not is_visible_in_tree(): return
	preview_timer-=delta
	if preview_timer>0: return
	preview_timer=.35
	var access=phone.device_online("monitor") and c.public.get("flags",{}).get("terminal_unlocked",false)
	for item in previews:
		if not is_instance_valid(item): continue
		var id=item.status[0]
		item.attach(Desk.sample(c,id) if access else null)

func network():
	phone.settings.navigate("network")

func delivery_chat():
	phone.apps.contact="delivery"
	phone.juxin.return_tab="chat"; phone.juxin.return_offset=0
	phone.open("messages")

func locate():
	phone.apps.track_place("five_fixed_alarm",true)

func choose(key: String,fitted: bool):
	# Do not turn a late host update under the pointer into a different action.
	if fitted:
		if c.public.cameras.has(key) and c.public.flags.get("terminal_unlocked",false):
			c.channel=key; phone.open("monitor")
	elif c.five_day.enabled() and c.five_day.preparation.surveillance.mark_site(key):
		c.close_panel()

func device(icon: String,title: String,detail: String,power: int,action: String,callback: Callable,primary_id: String="",blocked: String="") -> VBoxContainer:
	var plate=PanelContainer.new(); plate.name=icon.capitalize().replace(" ",""); add_child(plate)
	plate.add_theme_stylebox_override("panel",Glass.style("panel",11))
	var group=VBoxContainer.new(); plate.add_child(group)
	group.add_theme_constant_override("separation",6)
	var row=HBoxContainer.new(); row.add_theme_constant_override("separation",10); group.add_child(row)
	var picture=TextureRect.new()
	picture.custom_minimum_size=Vector2(61,58)
	picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture=Glass.glyph("terminal",true) if icon=="network" else Items.texture(icon)
	picture.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.mouse_filter=Control.MOUSE_FILTER_IGNORE
	row.add_child(picture)
	var column=VBoxContainer.new(); row.add_child(column)
	column.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation",3)
	var label=Label.new(); label.text=title; label.add_theme_font_size_override("font_size",20); column.add_child(label)
	var status=HBoxContainer.new(); column.add_child(status); status.add_theme_constant_override("separation",7)
	var subtitle=Label.new(); subtitle.text=detail; status.add_child(subtitle)
	subtitle.add_theme_font_size_override("font_size",15)
	subtitle.add_theme_color_override("font_color",Ink.RED if detail in ["响铃中","信号中断","已损毁"] else Ink.MUTED)
	if power>=0:
		var meter=Charge.new(); meter.power=power; status.add_child(meter)
		meter.accessibility_name="电量 %d%%"%power
		meter.custom_minimum_size=Vector2(76,24)
		meter.mouse_filter=Control.MOUSE_FILTER_IGNORE
	if not action.is_empty():
		var primary=icon=="camera" or not primary_id.is_empty()
		var key=phone.button(action,callback,127 if primary else 107)
		key.icon=null; key.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		if not primary_id.is_empty(): key.name=primary_id
		if primary: key.theme_type_variation="PhonePrimary"
		if not blocked.is_empty():
			key.disabled=true
			phone.apps.text(group,blocked,16,AMBER)
		row.add_child(key)
	return group

class Charge extends Control:
	var power=0
	func _draw():
		var tint=Ink.RED if power<16 else GREEN
		var at=Vector2(1,roundf(size.y*.5))
		draw_rect(Rect2(at+Vector2(0,-6),Vector2(25,12)),tint,false,1.)
		draw_rect(Rect2(at+Vector2(26,-2),Vector2(2,4)),tint)
		draw_rect(Rect2(at+Vector2(2,-4),Vector2(21*clampf(power*.01,0.,1.),8)),tint)
		draw_string(Ink.BODY,at+Vector2(34,6),"%d%%"%power,HORIZONTAL_ALIGNMENT_LEFT,-1,15,tint)

class Socket extends Button:
	var status
	var preview: Desk.Preview
	func attach(texture: Texture2D):
		if not is_instance_valid(preview):
			preview=Desk.Preview.new()
			add_child(preview)
			preview.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
			preview.offset_top=5; preview.offset_bottom=41
			preview.offset_left=3; preview.offset_right=-3
		var was_on=preview.visible
		preview.visible=texture!=null
		preview.display(texture,true)
		if was_on!=preview.visible: queue_redraw()
	func setup(slot: Array):
		status=slot
		name="Lens_"+slot[0]
		flat=true; custom_minimum_size=Vector2(55,68)
		size_flags_horizontal=Control.SIZE_EXPAND_FILL
		mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		accessibility_name=slot[5]+"，"+("在线" if slot[3] else "离线" if slot[2] else "已标记" if slot[4] else "待安装")
		tooltip_text=("查看" if slot[3] else "离线 · " if slot[2] else "标记安装位 · ")+slot[5]
	func _draw():
		if not status: return
		var fit=status[2]; var live=status[3]; var marked=not fit and status[4]
		var tint=GREEN if live else Ink.RED if fit else AMBER if marked else Ink.MUTED
		var center=Vector2(size.x*.5,22)
		draw_style_box(Glass.plate(Color(tint,.17 if is_hovered() or has_focus() else .07),10),Rect2(1,1,size.x-2,size.y-2))
		if fit:
			if not is_instance_valid(preview) or not preview.visible:
				draw_texture_rect(Desk.Symbols.glyph("camera" if live else "lost"),Rect2(center-Vector2(16,16),Vector2(32,32)),false,tint)
		else:
			for j in 9: draw_arc(center,13,j*TAU/9.,(j+.62)*TAU/9.,4,tint,1.6,true)
			if marked: draw_circle(center,6,tint,true,-1,true)
			else:
				for axis in [Vector2.RIGHT,Vector2.DOWN]: draw_line(center-axis*6,center+axis*6,tint,2.)
		draw_string(Ink.BODY,Vector2(0,58),status[1],HORIZONTAL_ALIGNMENT_CENTER,size.x,16,tint)

class Circuit extends Control:
	var state
	func _draw():
		var wide=size.y>82.
		var h=size.y-26
		var a=Vector2(46,roundf(h*.5))
		var b=Vector2(size.x*.5,a.y)
		var d=Vector2(size.x-46,a.y)
		var tint=GREEN if state.router else Ink.RED
		var online=state.wan or state.cell
		var route=COLD if state.cell else GREEN if online else Ink.RED
		for path in [[a,b,state.router,tint],[b,d,state.wan,route]]:
			var start=path[0]+Vector2(25,0); var end=path[1]-Vector2(25,0)
			if path[2]:
				draw_line(start,end,Color(path[3],.61),1.8,true)
				draw_circle((start+end)*.5,3.,path[3],true,-1,true)
			else:
				draw_dashed_line(start,end,Color("6e747b"),1.8,4.)
				for axis in [Vector2(1,1),Vector2(-1,1)]:
					draw_line((start+end)*.5-4*axis,(start+end)*.5+4*axis,Ink.RED,1.9,true)
		var cut=not online and not state.wifi
		var endpoint="手机离线" if cut else "蜂窝上网" if state.cell else "互联网" if online else "外网中断"
		for pair in [[a,tint,state.supply],[b,tint,"路由器"],[d,route,endpoint]]:
			if wide: draw_circle(pair[0],30,Color(pair[1],.075),true,-1,true)
			draw_string(Ink.BODY,Vector2(pair[0].x-46,size.y-4),pair[2],HORIZONTAL_ALIGNMENT_CENTER,92,15,pair[1])
		if state.supply=="备用电源":
			Items.draw(self,"portable_power",Rect2(a-Vector2(21,21),Vector2(42,42)))
		else:
			draw_polyline(PackedVector2Array([a+Vector2(5,-15),a+Vector2(-10,2),a+Vector2(1,2),a+Vector2(-4,15),a+Vector2(10,-2),a+Vector2(-1,-2),a+Vector2(5,-15)]),tint,2.,true)
		draw_rect(Rect2(b+Vector2(-16,5),Vector2(32,10)),tint,false,2.)
		for i in 3: draw_circle(b+Vector2(-10+i*5,10),1.3,tint)
		for i in 3: draw_arc(b+Vector2(0,1),4.+i*6,-2.41,-.73,18,tint,2.,true)
		if cut:
			draw_rect(Rect2(d-Vector2(9,15),Vector2(18,30)),route,false,2.,true)
			draw_line(d+Vector2(-3,10),d+Vector2(3,10),route,1.6,true)
			draw_line(d+Vector2(-15,-14),d+Vector2(15,14),route,2.5,true)
			return
		draw_circle(d,15,route,false,2.,true)
		draw_line(d-Vector2(15,0),d+Vector2(15,0),route,1.6,true)
		for side in [-1,1]:
			var around=PackedVector2Array()
			for i in 16:
				var t=PI*i/15.
				around.append(d+Vector2(sin(t)*7*side,cos(t)*15))
			draw_polyline(around,route,1.6,true)

# A neutral test raster. Never keep drawing the last live frame after
# the connection goes down, even if the feed had a valid picture.
class BrokenFeed extends CenterContainer:
	func _draw():
		var bounds=Rect2(Vector2.ZERO,size)
		draw_rect(bounds,Color("101619"))
		for y in range(2,int(size.y),5):
			draw_line(Vector2(0,y),Vector2(size.x,y),Color("96bbce09"))
		for i in 3:
			draw_arc(size*.5,158.+55.*i,0,TAU,96,Color("85b8c011"),1.8,true)
		for x in [-1.,1.]:
			for y in [-1.,1.]:
				var corner=size*.5+(size*.5-Vector2(22,22))*Vector2(x,y)
				draw_polyline(PackedVector2Array([corner-Vector2(28*x,0),corner,corner-Vector2(0,28*y)]),Color("92a8a77c"),1.8,true)

static func disconnected(handset):
	var apps=handset.apps
	var container=handset.c.panel_body
	var power=handset.c.phone_power
	var robot=handset.c.handbook.page=="spiderbot"
	var item="spiderbot" if robot else "camera"
	var read=readout(handset.c)
	var panel=BrokenFeed.new(); panel.name="LinkBreak"; panel.clip_contents=true
	panel.size_flags_vertical=Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size.y=maxf(365.,handset.c.panel.size.y-154.)
	container.add_child(panel)
	var group=VBoxContainer.new(); group.custom_minimum_size.x=440
	group.add_theme_constant_override("separation",22); panel.add_child(group)
	var signal_icon=TextureRect.new()
	signal_icon.custom_minimum_size.y=138
	signal_icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	signal_icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	signal_icon.texture=Items.texture(item)
	group.add_child(signal_icon)
	var issue=power.wifi_status()
	if robot and power.wireless_enabled(): issue="靠近机器狗，恢复直连信号"
	elif not robot and not read.router: issue="路由器断电了，检查备用电源"
	elif not robot and power.wifi_connected() and not power.wifi_repaired(): issue="家里的宽带还没修好"
	apps.text(group,issue,21).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	if not robot:
		var circuit=Circuit.new(); circuit.state=read; circuit.custom_minimum_size.y=80
		group.add_child(circuit)
	var options=apps.row(group)
	var settings=apps.action(options,"网络设置",handset.settings.navigate.bind("network"),"settings")
	settings.custom_minimum_size.y=52
	settings.theme_type_variation="PhonePrimary"
	apps.action(options,"返回家庭",handset.open.bind("terminal"),"terminal").custom_minimum_size.y=52
