extends Control
## Drive and spectate through the same instrument. Only the active action gets
## the E position; the video never moves when the set of verbs changes.
const Drive=preload("res://scripts/campaign/spider_drive.gd")
const Keycap=preload("res://scripts/field_key.gd")
const Registry=preload("res://scripts/registry_skin.gd")
const Rules=preload("res://scripts/campaign/spiderbot_rules.gd")
const Desk=Drive.Desk
const Glass=Desk.Glass
const Marks=Drive.Marks
const Deck=Drive.Deck
const Bay=preload("res://scripts/campaign/fleet_load.gd")
const Items=preload("res://scripts/campaign/item_catalog.gd")
const ICE=Deck.Mint
const AMBER=Deck.Amber
const INSTRUMENT=Deck.Glass
var vignette: TextureRect
var instrument_box=Deck.box(Color(.014,.043,.062,.70),14,Color(1,1,1,.16))
var notice_box=Deck.box(INSTRUMENT,12)
var mode_letter="M"
var cargo_text=""
var cargo_label=""
const BAR=68
var feed: Drive.Lens
var status: Label
var team: Label
var detail: Button
var minimal=false
var live=false
var lamp_on=false
var docked=false
var dock_powered=false
var alerts=[]
var speed=0.
var separation=0.
var mode_color=ICE
var offline_hint=""
var badge: Label
var strip: Container
var legends: Drive.Steering
var horizon: Control
var buttons={}
var leaf=""
var closing=false
var dead=false
var heading=0
var echo

func readout(parent: Control,caption: String,point: Vector2,width: float,px: int,color: Color,align=HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l=Label.new()
	l.text=caption; l.position=point; l.size=Vector2(width,36)
	l.mouse_filter=MOUSE_FILTER_IGNORE; l.horizontal_alignment=align; l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font",Registry.BODY); l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",color); l.add_theme_color_override("font_outline_color",Color("070e10ca"))
	l.add_theme_constant_override("outline_size",5)
	parent.add_child(l)
	return l

func build(bot):
	name="SpiderConsole"; custom_minimum_size=Vector2(0,510); size_flags_vertical=SIZE_EXPAND_FILL
	feed=Drive.Lens.new(); feed.texture=bot.viewport.get_texture()
	feed.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; add_child(feed)
	feed.set_anchors_and_offsets_preset(PRESET_FULL_RECT); feed.offset_bottom=-BAR
	feed.mouse_filter=MOUSE_FILTER_IGNORE; feed.clip_contents=true
	vignette=TextureRect.new()
	vignette.mouse_filter=MOUSE_FILTER_IGNORE
	vignette.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	vignette.texture=Deck.vignette(true)
	feed.add_child(vignette); vignette.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	horizon=Control.new(); feed.add_child(horizon); horizon.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	horizon.mouse_filter=MOUSE_FILTER_IGNORE; horizon.draw.connect(instruments)
	var c=bot.c
	dead=bot.state().get("destroyed",false)
	if dead:
		status=readout(feed,"图传故障",Vector2(46,18),360,20,Desk.LOSS)
		var recorder=HBoxContainer.new()
		recorder.alignment=BoxContainer.ALIGNMENT_CENTER
		recorder.add_theme_constant_override("separation",10)
		strip=recorder
	else:
		feed.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		status=readout(feed,"连接中",Vector2(57,14),89,18,Deck.White)
		status.add_theme_constant_override("outline_size",0)
		status.add_theme_font_override("font",Glass.emphasis())
		team=readout(feed,"",Vector2(14,83),332,16,Deck.White)
		team.add_theme_constant_override("outline_size",0)
		team.add_theme_stylebox_override("normal",crew_plate())
		team.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		team.hide()
		detail=Desk.command(feed,"wide","精简视图  ·  V",toggle_detail)
		detail.name="SpiderView"; detail.icon=Deck.Art.icon("hide")
		for state in ["normal","hover","pressed"]:
			detail.add_theme_stylebox_override(state,Deck.box(Deck.Glass if state=="normal" else Color("25414b"),22,Color(1,1,1,.24)))
		detail.set_anchors_preset(PRESET_TOP_RIGHT)
		detail.position=Vector2(feed.size.x-55,11)
		detail.hide()
		strip=Drive.new()
	add_child(strip)
	strip.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE); strip.offset_top=-BAR
	if not dead:
		legends=Drive.Steering.new()
		strip.add_child(legends); legends.hide()
		for item in [["Space","接入操控","connect"],["Space","小跳","jump"],["F","开灯","lamp"],["R","鸣笛","alarm"],["E","检修","inspect"],["Q","旁观","release"]]:
			if item[2]=="alarm" and not c.five_day.enabled(): continue
			add_key(item[0],item[1],item[2],bot.context_action if item[2]=="inspect" else c.request.bind("spider",item[2],""))
		# An outstanding turn would immediately cancel E's return or route assist.
		buttons.inspect.pressed.connect(feed.release_drag)
		if c.five_day.enabled() and c.public.five_day.event=="D4-04":
			var relay=add_key("E","关楼内警报 · 看侧院","handoff",c.five_day.lure.handoff_and_watch)
			relay.name="WatchRelay"; relay.accessibility_name="关闭固定警报，查看侧院"
			strip.move_child(relay,strip.get_child_count()-2)
	else:
		badge=readout(strip,"",Vector2.ZERO,0,19,Registry.INK)
		badge.custom_minimum_size.x=452
	if c.five_day.enabled(): c.five_day.lure.loss.page(self)
	if strip is Drive: strip.prepare(feed,buttons,legends)
	horizon.queue_redraw()

func add_key(key: String,verb: String,action: String,callback: Callable) -> Button:
	var b=Keycap.new() if dead else Drive.Command.new()
	if not dead: b.action_id=action
	b.configure(key,verb,callback,AMBER if action in ["alarm","inspect","handoff","save"] else ICE)
	strip.add_child(b); buttons[action]=b
	return b

func crew_plate() -> StyleBoxFlat:
	var plate=Deck.box(INSTRUMENT,13,Color(1,1,1,.13))
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]: plate.set_content_margin(side,10)
	return plate

func toggle_detail():
	minimal=not minimal
	vignette.visible=not minimal
	detail.icon=Deck.Art.icon("level" if minimal else "hide")
	detail.tooltip_text="显示完整仪表  ·  V" if minimal else "精简视图  ·  V"
	detail.accessibility_name=detail.tooltip_text
	team.visible=not minimal and not team.text.is_empty()
	horizon.queue_redraw()

var nav={}
var charge=0
var frame_heading=0.
var optics: Camera3D
var chassis: Node3D

func steer(bot,s: Dictionary,online: bool,joined: bool,on_dock:=false,supplied:=true):
	var c=bot.c
	if is_instance_valid(legends):
		if not online or not joined: legends.hide()
		legends.sample(bot.sent_motion if legends.visible and c.game.pointer.focused else Vector3.ZERO)
	live=online
	detail.visible=live
	docked=on_dock
	dock_powered=supplied
	charge=100 if s.battery>=99.99 else mini(99,ceili(s.battery))
	lamp_on=live and s.lamp
	var sounding=live and c.five_day.enabled() and c.public.five_day.world.get("preparation",{}).get("bot_alarm",false)
	buttons.lamp.active=lamp_on
	if buttons.has("alarm"): buttons.alarm.active=sounding
	chassis=bot.actor; optics=bot.camera
	frame_heading=-chassis.rotation.y
	heading=posmod(roundi(rad_to_deg(frame_heading)),360)
	speed=float(s.get("speed",0.)) if live else 0.
	var local=c.game.multiplayer.get_unique_id()
	separation=c.game.players[local].global_position.distance_to(chassis.global_position) if live else 0.
	var members=bot.team_text(s) if live and c.game.players.size()>1 else ""
	if team.text!=members:
		team.text=members
		team.size.y=team.get_combined_minimum_size().y
	team.visible=not minimal and not members.is_empty()
	nav={}
	if live and not c.five_day.enabled():
		nav=bot.inspection_route(s,docked)
	elif live and joined:
		var f=c.public.five_day
		if f.event in ["D4-02","D4-04"]:
			if f.done.has("power" if f.event=="D4-02" else "clear"):
				nav=c.five_day.preparation.robot.navigation()
			else:
				nav={"mode":"wait","title":"等待通电" if f.event=="D4-02" else "先看卧室门前的监控"}
	alerts.clear()
	if sounding:
		var idle=joined and c.public.five_day.event=="D4-02" and nav.get("mode","")!="test"
		alerts.append(["alarm","鸣笛中 · 不计时" if idle else "机器狗正在鸣笛",AMBER])
	if near_limit(): alerts.append(["sensor","接近 %d m 直连上限"%int(Rules.RANGE),AMBER])
	if live and docked and not dock_powered: alerts.append(["power","底座断电 · 需备用电源",AMBER])
	elif live and charge<25 and not docked:
		var warning="低电量 · 回充或换电池" if dock_powered else "底座断电 · 需换电池"
		if c.five_day.enabled() and c.public.five_day.event=="D4-04" and c.public.five_day.world.get("lure",{}).get("source","")=="bot":
			warning="低电量 · 不要把它们引回家"
		alerts.append(["power",warning,battery_tint()])
	var manifest=Bay.manifest(Bay.hold(c.public,"spiderbot"))
	if c.public.get("five_day",{}).get("world",{}).get("preparation",{}).get("cargo",false): manifest={"battery":1}
	cargo_text=""; cargo_label=""
	if not manifest.is_empty():
		var lines=[]
		var grams=0
		for item in manifest:
			grams+=manifest[item]*Bay.GRAMS[item]
			lines.append(Items.title(item)+" ×"+str(manifest[item]))
		cargo_label="、".join(lines)
		cargo_text=lines.front()+(" 等%d种"%lines.size() if lines.size()>1 else "")+"  ·  "+Bay.payload("spiderbot",grams)
	mode_color=ICE if joined else Desk.COLD
	mode_letter="S" if not joined else "A" if nav.get("auto",false) else "M"
	var mode="协同操控" if s.get("inputs",{}).size()>1 else "手动操控"
	if not joined: mode="旁观模式"
	elif nav.get("auto",false):
		mode="沿线行驶" if nav.get("night",false) else "自动回充"
		mode_color=Desk.COLD
	if not live:
		mode="机器狗已收起" if s.packed else "机身电量耗尽" if charge<=0 else "图传中断"
		offline_hint="检查手机 Wi-Fi，靠近机器狗后重试"
		if s.packed: offline_hint="在充电座部署机器狗后即可接入"
		elif charge<=0:
			if docked and dock_powered: offline_hint="已接通充电座，请稍候"
			elif not c.five_day.enabled(): offline_hint="在机器狗旁更换电池，或放回有电的充电座"
			elif dock_powered: offline_hint="靠近机器狗按左键换电池，或按 E 收起带回车库充电"
			else: offline_hint="底座断电。靠近机器狗按左键换电池，或恢复备用供电"
	status.text=mode
	status.visible=live
	var description=mode
	if live:
		description+="，机身电量 %d%%，速度 %.1f 米每秒，距我 %.1f 米"%[charge,speed,separation]
		description+="，航向 %03d 度，"%heading+("已开灯" if lamp_on else "已关灯")
		if members!="": description+="，"+members.replace("\n","，")
		if docked: description+="，已停靠"
		if nav.has("title"): description+="，"+nav.title
		if cargo_label!="": description+="，运送"+cargo_label
	else: description+="，"+offline_hint
	if nav.has("recorded"):
		description+="，夜间路线已录 %d 段，共 %d 段"%[nav.recorded,nav.points.size()]
	for alert in alerts: description+="，"+alert[1]
	if description!=horizon.accessibility_name: horizon.accessibility_name=description
	horizon.queue_redraw()

func near_limit() -> bool: return separation>=Rules.RANGE*.9

func battery_tint() -> Color:
	if docked and dock_powered: return ICE
	return Deck.Coral if charge<=10 else AMBER if charge<25 else ICE

func line(a: Vector2,b: Vector2,color: Color,width:=2.):
	horizon.draw_line(a,b,color,width,true)

func caption(at: Vector2,value: String,color: Color,px:=20,font: Font=Registry.BODY):
	horizon.draw_string(font,at,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func triangle(at: Vector2,angle: float,r: float,color: Color):
	var arrow=PackedVector2Array()
	for pt in [Vector2(0,-1),Vector2(.7,.8),Vector2(0,.48),Vector2(-.7,.8)]: arrow.append(at+pt.rotated(angle)*r)
	horizon.draw_colored_polygon(arrow,color)

func glyph(texture: Texture2D,center: Vector2,side: float,tint: Color):
	horizon.draw_texture_rect(texture,Rect2(center-Vector2.ONE*side*.5,Vector2.ONE*side),false,tint)

func motion_readout(width: float):
	var wide=width>=860.
	var line_color=Color(Deck.White,.19)
	line(Vector2(143,18),Vector2(143,46),line_color,1.)
	if wide: glyph(Deck.Art.icon("mode"),Vector2(167,32),23,Deck.Pale)
	var x=186 if wide else 153
	caption(Vector2(x,40),"%.1f"%speed,Deck.White,23,Deck.Gauge)
	caption(Vector2(x+38,39),"m/s",Deck.Pale,15)
	var light=Vector2(270 if wide else 237,32)
	Drive.Command.lamp(horizon,light,ICE if lamp_on else Deck.Pale,lamp_on)
	if wide: caption(light+Vector2(19,6),"已开灯" if lamp_on else "已关灯",ICE if lamp_on else Deck.Pale,16)
	if width>=600:
		var span=clampf(width*.5-(368. if wide else 270.),0.,194.)
		Deck.tape(horizon,Vector2(roundf(width*.5),22),frame_heading,span)
	# Real separation, not simulated signal strength.
	var tint=AMBER if near_limit() else Deck.White
	var link=Vector2(width-(322 if wide else 238),32)
	glyph(Deck.Art.icon("distance"),link,23,tint)
	if wide: caption(link+Vector2(18,6),"距我",Deck.Pale,16)
	caption(link+Vector2(58 if wide else 17,7),"%.1f m"%separation,tint,19,Deck.Gauge)
	if wide: line(Vector2(width-208,18),Vector2(width-208,46),line_color,1.)

func telemetry(width: float):
	var wide=width>=860.
	var left=132 if minimal else 346 if wide else 250
	var right=205 if minimal else 344 if wide else 254
	horizon.draw_style_box(instrument_box,Rect2(8,7,left,50))
	horizon.draw_style_box(instrument_box,Rect2(width-right-7,7,right,50))
	if not minimal: motion_readout(width)
	horizon.draw_circle(Vector2(32,32),17,mode_color,true,-1,true)
	horizon.draw_string(Deck.Gauge,Vector2(15,39),mode_letter,HORIZONTAL_ALIGNMENT_CENTER,34,20,Deck.Night)
	var tint=battery_tint()
	if wide or minimal:
		var title="断电" if docked and not dock_powered else "满电" if docked and charge==100 else "充电" if docked else "机身"
		caption(Vector2(width-194,38),title,AMBER if docked and not dock_powered else ICE if docked else Deck.Pale,16)
	var at=Vector2(width-134,32)
	glyph(Deck.Art.icon("bolt" if docked and dock_powered else "cell"),at,26,tint)
	horizon.draw_rect(Rect2(at+Vector2(-11,13),Vector2(22,3)),Color(tint,.28))
	horizon.draw_rect(Rect2(at+Vector2(-11,13),Vector2(charge*.22,3)),tint)
	caption(at+Vector2(20,8),"%d%%"%charge,tint,21,Deck.Gauge)
	var y=77.
	for alert in alerts:
		var note=alert[1]
		var w=Registry.BODY.get_string_size(note,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+52
		var origin=Vector2(width-w-16,y)
		horizon.draw_style_box(notice_box,Rect2(origin,Vector2(w,36)))
		Marks.stamp(horizon,origin+Vector2(20,18),alert[0],21,alert[2])
		caption(origin+Vector2(38,24),note,alert[2],17)
		y+=42
	if not minimal and cargo_text!="":
		var w=Registry.BODY.get_string_size(cargo_text,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+58
		var pos=Vector2(roundf((width-w)*.5),horizon.size.y-60)
		if nav.is_empty() or pos.x>342.:
			horizon.draw_style_box(notice_box,Rect2(pos,Vector2(w,38)))
			glyph(Deck.Art.icon("cargo"),pos+Vector2(22,19),22,ICE)
			caption(pos+Vector2(42,25),cargo_text,Deck.White,16)

func no_feed(area: Vector2):
	# A disabled SubViewport can retain its last frame. Never present it as live.
	horizon.draw_rect(Rect2(Vector2.ZERO,area),Desk.WELL)
	var center=area*.5
	glyph(Desk.Symbols.glyph("lost"),center-Vector2(0,52),54,Desk.FAINT)
	horizon.draw_string(Glass.emphasis(),Vector2(0,center.y+13),status.text,HORIZONTAL_ALIGNMENT_CENTER,area.x,24,Glass.INK)
	horizon.draw_string(Registry.BODY,Vector2(0,center.y+55),offline_hint,HORIZONTAL_ALIGNMENT_CENTER,area.x,18,Desk.FAINT)

func receiver(center: Vector2,level: float,color: Color):
	horizon.draw_circle(center,32,INSTRUMENT)
	horizon.draw_arc(center,29,0,TAU,64,Color(color,.26),3,true)
	if level>0: horizon.draw_arc(center,29,-PI*.5,-PI*.5+TAU*minf(1,level),64,color,4,true)
	horizon.draw_circle(center,5,color)
	for r in [12,19]:
		for a in [0.,PI]: horizon.draw_arc(center,r,a-.79,a+.79,16,color,2.5,true)

# North-up inset. Connect bends in the real drive order; anchor the
# arrow to chassis heading rather than the lagging replicated yaw.
func strip_map(area: Vector2,tint: Color):
	var points: Array=nav.points
	var first: Vector3=points.front()
	var rect=Rect2(Vector2(first.x,first.z),Vector2.ZERO)
	for p in points: rect=rect.expand(Vector2(p.x,p.z))
	var here=Vector2(chassis.position.x,chassis.position.z)
	rect=rect.expand(here)
	var ratio=minf(11.,minf(164./maxf(1,rect.size.x),104./maxf(1,rect.size.y)))
	var center=area-Vector2(125,96)
	var offset=center-rect.get_center()*ratio
	horizon.draw_style_box(instrument_box,Rect2(center-Vector2(105,72),Vector2(210,144)))
	for i in range(-4,5):
		for j in range(-3,4): horizon.draw_circle(center+Vector2(20*i,20*j),1.1,Color(ICE,.26))
	Marks.stamp(horizon,center+Vector2(-92,-58),"north",17,ICE)
	var tip=offset+here*ratio
	for i in points.size():
		var at=offset+Vector2(points[i].x,points[i].z)*ratio
		var col=tint if i==nav.index else Color(ICE,.48 if i>nav.index else .27)
		if i>0:
			var prev=offset+Vector2(points[i-1].x,points[i-1].z)*ratio
			line(prev,at,col,2.5)
		if i==nav.index:
			line(at,tip,tint,2)
			horizon.draw_arc(at,9,0,TAU,32,tint,2,true)
		horizon.draw_circle(at,4,col)
	var end=offset+Vector2(points.back().x,points.back().z)*ratio
	if end.distance_to(tip)>22:
		horizon.draw_circle(end,10,INSTRUMENT,true,-1,true)
		Marks.stamp(horizon,end,"flag",16,tint)
	# Chassis direction in the north-up inset.
	var sector=PackedVector2Array([tip])
	for i in range(-6,7): sector.append(tip+Vector2.UP.rotated(frame_heading+i*.13)*19)
	horizon.draw_colored_polygon(sector,Color(ICE,.25))
	triangle(tip,frame_heading,14,Color("0b1419")); triangle(tip,frame_heading,11,Color.WHITE)

# Match KEEP_ASPECT_CENTERED rather than projecting across the letterbox.
func image_bounds(area: Vector2) -> Rect2:
	var pixels=Vector2(optics.get_viewport().size)
	var extent=pixels*minf(area.x/pixels.x,area.y/pixels.y)
	return Rect2((area-extent)*.5,extent)

func locator(area: Vector2,range_m: float,bearing: float,tint: Color):
	var focus=chassis.get_parent().to_global(nav.target if nav.has("checked") else nav.target+Vector3.UP*.1)
	var frame=image_bounds(area)
	var screen=frame.position+optics.unproject_position(focus)*frame.size/Vector2(optics.get_viewport().size)
	if optics.is_position_behind(focus) or screen.x<frame.position.x+54 or screen.x>frame.end.x-54:
		var side=-1. if bearing<0 else 1.
		var edge=Vector2(frame.position.x+42 if side<0 else frame.end.x-42,area.y*.5)
		horizon.draw_circle(edge,26,INSTRUMENT)
		for i in [-1,1]:
			var mid=edge+Vector2(side*(i*6+5),0)
			for j in [-1,1]: line(mid,mid+Vector2(-12*side,j*12),tint,3)
		return
	# Shallow perspectives put a close cell under the lens: pin the last
	# bracket to the frame edge until the actual pickup test succeeds.
	var r=clampf(70./maxf(.4,range_m-.25),23,66)
	screen.y=clampf(screen.y,maxf(60,frame.position.y)+r,frame.end.y-r-4)
	if nav.points.size()>1:
		for i in 2:
			var mid=screen-Vector2(0,13+12*i)
			for side in [-1,1]: line(mid,mid+Vector2(16*side,-9),tint,4.)
		# Chevrons along the route are bearings, not pads to stand on.
		if nav.index==nav.points.size()-1:
			horizon.draw_arc(screen,r,0,TAU,64,Color(tint,.84),2.5,true)
	else:
		for i in [-1,1]:
			for j in [-1,1]:
				var corner=screen+Vector2(i,j)*r
				for along in [Vector2(-i,0),Vector2(0,-j)]:
					line(corner,corner+along*15,INSTRUMENT,5)
					line(corner,corner+along*15,tint,3)

# Each slot represents a turn the pilot actually reached in daylight.
# Day: record as you travel. Night: only the lit section can steer for you.
func track_memory(area: Vector2):
	if not nav.has("recorded"): return
	var night=nav.get("night",false)
	var known=int(nav.recorded)
	if night and known==0: return
	var origin=area-Vector2(230,218)
	var count=nav.points.size()
	horizon.draw_style_box(notice_box,Rect2(origin,Vector2(210,42)))
	var following=nav.get("auto",false)
	var label="路线结束" if night and nav.index>=known and not following else "已录路线" if night else "路线录制"
	var hue=ICE if night else AMBER
	caption(origin+Vector2(10,28),label,hue,17)
	for i in count:
		var x=origin+Vector2(103+i*21,21)
		var passed=night and i<nav.index
		if i>0: line(x-Vector2(16,0),x-Vector2(6,0),Color(hue,.42),2.)
		if passed: horizon.draw_circle(x,3.,Color(ICE,.47),true,-1,true)
		elif i<known:
			horizon.draw_circle(x,5.,hue,true,-1,true)
			if following and i==nav.index: horizon.draw_circle(x,8.,hue,false,1.5,true)
		else: horizon.draw_circle(x,4.,Color(Registry.INK,.64),false,1.6,true)

func guidance(area: Vector2):
	var driving=nav.mode=="road"
	var tint=ICE if nav.get("auto",false) or nav.mode in ["home","lift"] else AMBER
	var origin=Vector2(22,area.y-110)
	var center=origin+Vector2(48,44)
	var size_x=320 if nav.mode in ["shutter","wait"] else 262
	horizon.draw_style_box(instrument_box,Rect2(origin,Vector2(size_x,88)))
	var label: String=nav.title
	var sub=""
	if driving:
		var delta: Vector3=nav.target-chassis.position; delta.y=0
		var bearing=wrapf(atan2(delta.x,-delta.z)-frame_heading,-PI,PI)
		var dist=delta.length()
		locator(area,dist,bearing,tint)
		horizon.draw_circle(center,31,Color(tint,.1),true,-1,true)
		horizon.draw_arc(center,30,0,TAU,56,Color(tint,.5),2,true)
		triangle(center,bearing,19,tint)
		if nav.points.size()>1:
			if not minimal and area.y>=286+alerts.size()*42:
				strip_map(area,tint)
				track_memory(area)
			for i in nav.points.size():
				var width=minf(23.,139./nav.points.size())
				horizon.draw_rect(Rect2(origin+Vector2(92+width*i,76),Vector2(width-4,3)),tint if i<=nav.index else Color(ICE,.25))
		sub="%.1f m"%dist
		if nav.has("checked"): sub+="    检修 %d / %d"%[nav.checked,Rules.RELAYS.size()]
		elif nav.get("auto",false): sub+="    移动即可接管"
		elif nav.get("cargo",false): sub+="    已装载"
		elif nav.points.size()>1: sub+="    %02d / %02d"%[nav.index+1,nav.points.size()]
	elif nav.mode=="test":
		receiver(center,nav.elapsed/nav.duration,tint)
		sub="%.1f / %.1f s"%[nav.elapsed,nav.duration]
	elif nav.mode in ["home","lift"]:
		horizon.draw_arc(center,29,0,TAU,64,tint,2.5,true)
		line(center+Vector2(-13,0),center+Vector2(-4,9),tint,4)
		line(center+Vector2(-4,9),center+Vector2(14,-10),tint,4)
		if nav.get("report",false): sub="到充电座上传报告"
		elif nav.mode=="home": sub="底座断电" if not dock_powered else "充电中" if charge<100 else "电量已满"
		else: sub="等待装载"
	elif nav.mode=="stay":
		receiver(center,1.,tint)
		sub=nav.get("detail","")
	else:
		for i in 4: line(center+Vector2(-19,-18+i*8),center+Vector2(19,-18+i*8),tint,3)
		if nav.mode=="shutter":
			label="升起车库卷帘"
			sub="靠近卷帘，按 E 操作"
	caption(origin+Vector2(92,36 if sub else 52),label,Glass.INK,21,Glass.emphasis())
	if sub: caption(origin+Vector2(92,64),sub,tint,17)

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Deck.Night)

func instruments():
	var area=horizon.size
	if area.x<200: return
	if dead:
		horizon.draw_style_box(notice_box,Rect2(12,12,238,48))
		glyph(Desk.Symbols.glyph("lost"),Vector2(30,36),23,Desk.LOSS)
		return
	if not live:
		no_feed(area)
		return
	if not nav.is_empty():
		guidance(area)
	elif not minimal:
		var center=area*.5
		for axis in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
			line(center+axis*7,center+axis*18,Color(Desk.WELL,.75),4)
			line(center+axis*7,center+axis*18,Glass.INK,1.5)
		horizon.draw_circle(center,2,ICE)
	telemetry(area.x)
