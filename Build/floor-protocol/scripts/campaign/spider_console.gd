extends Control
## Drive and spectate through the same instrument. Only the active action gets
## the E position; the video never moves when the set of verbs changes.
const Keycap=preload("res://scripts/field_key.gd")
const Registry=preload("res://scripts/registry_skin.gd")
const ICE=Color("a7e1d7")
const AMBER=Color("ffc185")
const BAR=68
var feed: TextureRect
var status: Label
var team: Label
var route: Label
var alarm: Label
var badge: Label
var strip: HBoxContainer
var legends: Label
var horizon: Control
var buttons={}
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
	name="SpiderConsole"; custom_minimum_size=Vector2(0,666); size_flags_vertical=SIZE_EXPAND_FILL
	feed=TextureRect.new(); feed.texture=bot.viewport.get_texture()
	feed.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; add_child(feed)
	feed.set_anchors_and_offsets_preset(PRESET_FULL_RECT); feed.offset_bottom=-BAR
	feed.mouse_filter=MOUSE_FILTER_IGNORE; feed.clip_contents=true
	horizon=Control.new(); feed.add_child(horizon); horizon.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	horizon.mouse_filter=MOUSE_FILTER_IGNORE; horizon.draw.connect(instruments)
	status=readout(feed,"连接中",Vector2(46,18),360,20,ICE)
	team=readout(feed,"",Vector2(34,66),440,17,Registry.INK)
	alarm=readout(feed,"",Vector2.ZERO,580,20,AMBER,HORIZONTAL_ALIGNMENT_RIGHT)
	alarm.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT,PRESET_MODE_KEEP_SIZE,24)
	alarm.offset_top=18
	route=readout(feed,"",Vector2.ZERO,960,22,Registry.INK,HORIZONTAL_ALIGNMENT_CENTER)
	route.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM,PRESET_MODE_KEEP_SIZE,24)
	strip=HBoxContainer.new(); add_child(strip); strip.alignment=BoxContainer.ALIGNMENT_CENTER
	strip.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE); strip.offset_top=-BAR
	strip.add_theme_constant_override("separation",10)
	var c=bot.c
	dead=bot.state().get("destroyed",false)
	if not dead:
		legends=readout(strip,"WASD  移动     ← →  转向",Vector2.ZERO,0,18,Registry.MUTED)
		legends.custom_minimum_size.x=232
		for item in [["Space","接入","connect"],["Space","小跳","jump"],["F","开灯","lamp"],["R","鸣笛","alarm"],["E","检修","inspect"],["Q","放手","release"]]:
			if item[2]=="alarm" and not c.five_day.enabled(): continue
			add_key(item[0],item[1],item[2],c.request.bind("spider",item[2],""))
		if c.five_day.enabled() and c.public.five_day.event=="D4-04":
			var relay=add_key("E","停固定警报 · 看侧院","handoff",c.five_day.lure.handoff_and_watch)
			relay.name="WatchRelay"; relay.accessibility_name="关闭固定警报，查看侧院"
			strip.move_child(relay,strip.get_child_count()-2)
	else:
		badge=readout(strip,"",Vector2.ZERO,0,19,Registry.INK)
		badge.custom_minimum_size.x=452
	if c.five_day.enabled(): c.five_day.lure.loss.page(self)
	horizon.queue_redraw()

func add_key(key: String,verb: String,action: String,callback: Callable) -> Button:
	var b=Keycap.new()
	b.configure(key,verb,callback,AMBER if action in ["alarm","inspect","handoff","save"] else ICE)
	strip.add_child(b); buttons[action]=b
	return b

func steer(bot,s: Dictionary,online: bool,joined: bool):
	var c=bot.c
	var label="操控中" if joined else "旁观"
	if not online: label="已收起" if s.packed else "电量耗尽" if s.battery<=0 else "断线"
	status.text="%s     /     %d%%"%[label,ceili(s.battery)]
	var yaw=posmod(roundi(-rad_to_deg(bot.actor.rotation.y)),360)
	if heading!=yaw: heading=yaw; horizon.queue_redraw()
	team.visible=c.game.players.size()>1
	if team.visible: team.text=bot.team_text(s)
	route.text=""; alarm.text=""
	if not online: return
	var f=c.public.get("five_day",{})
	if c.five_day.enabled() and f.event in ["D4-02","D4-04"]:
		var ready=f.done.has("power") if f.event=="D4-02" else f.done.has("clear")
		if ready and joined:
			route.text=c.five_day.preparation.robot.guidance().strip_edges()
			if f.event=="D4-02": alarm.text=c.five_day.preparation.robot.drill_alarm_feedback()
			elif f.world.get("preparation",{}).get("bot_alarm",false): alarm.text="机载警报响起"
		elif not ready:
			route.text="等待通电" if f.event=="D4-02" else "先看卧室门前的监控"

func instruments():
	var area=horizon.size
	if area.x<200: return
	var center=area*.5
	for i in 36:
		var alpha=pow(1.-float(i)/36.,2.)*.095
		horizon.draw_rect(Rect2(0,0,area.x,30+i*3),Color(.01,.04,.04,alpha))
		horizon.draw_rect(Rect2(0,area.y-30-i*3,area.x,30+i*3),Color(.01,.04,.04,alpha))
	horizon.draw_circle(Vector2(29,36),5,AMBER if dead else ICE)
	if dead: return
	for i in range(-30,31):
		var angle=posmod(heading+i,360)
		if angle%5!=0: continue
		var x=center.x+float(i)*5.6
		var tick=11 if angle%15==0 else 5
		horizon.draw_line(Vector2(x,24),Vector2(x,24+tick),Color(ICE,.72),2.)
		if angle%90==0:
			horizon.draw_string(Registry.INDEX,Vector2(x-20,57),["N","E","S","W"][angle/90],HORIZONTAL_ALIGNMENT_CENTER,40,18,ICE)
	horizon.draw_colored_polygon(PackedVector2Array([Vector2(center.x-5,13),Vector2(center.x+5,13),Vector2(center.x,20)]),AMBER)
	for side in [-1,1]:
		var at=center+Vector2(side*50,0)
		horizon.draw_line(at,at+Vector2(side*34,0),Color(ICE,.63),1.5)
		horizon.draw_line(at-Vector2(0,6),at+Vector2(0,6),Color(ICE,.63),1.5)
