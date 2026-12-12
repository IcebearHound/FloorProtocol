extends Control
## Shared local CCTV receiver. A phone supplies the portable link; a player
## standing at the security desk uses the hardwired unit and no phone UI.
const Registry=preload("res://scripts/registry_skin.gd")
const FieldKey=preload("res://scripts/field_key.gd")
const MINT=Color("8bdeca")
const WARM=Color("ffbd89")
const RED=Color("f98974")
const PAPER=Color("efe9e1")
const MUTED=Color("a1b0b1")
var g
var feed: Control
var radar: Control
var bank=[]
var actions={}
var chosen=0
var timer=0.
var fixed=false
var channel=-1

func setup(game,station: bool):
	g=game; fixed=station; name="DispatchConsole"
	mouse_filter=MOUSE_FILTER_STOP
	custom_minimum_size=Vector2(1136,640)
	size_flags_horizontal=SIZE_SHRINK_CENTER
	feed=preload("res://scripts/surveillance.gd").new()
	radar=preload("res://scripts/radar_panel.gd").new()
	for view in [feed,radar]:
		view.game=g; add_child(view); view.position=Vector2(218,56)
		view.size=Vector2(760,480); view.mouse_filter=MOUSE_FILTER_IGNORE; view.clip_contents=true
	radar.hide()
	for i in 8:
		var b=Button.new(); b.name="Channel"+str(i+1); b.flat=true
		b.accessibility_name=g.monitoring.SHORT[i]
		b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
		for state in ["normal","focus","hover","pressed"]:
			b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		b.draw.connect(draw_channel.bind(b,i)); b.pressed.connect(select.bind(i))
		b.position=Vector2(15,56+61*i); b.size=Vector2(188,53); add_child(b)
		bank.append(b)
	for pair in [[KEY_V,"V","回灯"],[KEY_C,"C","重接"],[KEY_Q,"Q","标记"],[KEY_SPACE,"空格","诱导"],[KEY_F,"F","雷达"],[KEY_T,"T","派发"],[KEY_ESCAPE,"Esc","退出"]]:
		var b=FieldKey.new(); add_child(b)
		b.configure(pair[1],pair[2],invoke.bind(pair[0]),MINT)
		b.name="Key"+str(pair[0]); actions[pair[0]]=b
	actions[KEY_ESCAPE].position=Vector2(993,0)
	actions[KEY_F].position=Vector2(990,56)
	for pair in [[KEY_BRACKETLEFT,"‹"],[KEY_BRACKETRIGHT,"›"]]:
		var b=Button.new(); b.text=pair[1]; b.flat=true; b.add_theme_font_size_override("font_size",26)
		b.accessibility_name="上一项" if pair[0]==KEY_BRACKETLEFT else "下一项"
		b.position=Vector2(746 if pair[0]==KEY_BRACKETLEFT else 796,580)
		b.size=Vector2(46,45); b.pressed.connect(invoke.bind(pair[0])); add_child(b)
		actions[pair[0]]=b
	actions[KEY_T].position=Vector2(851,575)
	refresh()

func input(event: InputEvent) -> bool:
	if not is_visible_in_tree(): return false
	if event is InputEventKey and event.pressed:
		var code=event.physical_keycode if event.physical_keycode else event.keycode
		if code==KEY_TAB or fixed and code==KEY_E: code=KEY_ESCAPE
		if code>=KEY_1 and code<=KEY_8:
			if not event.echo: select(code-KEY_1)
			return true
		if actions.has(code):
			if not event.echo: invoke(code)
			return true
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_RIGHT: invoke(KEY_ESCAPE); return true
		if event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
			select(posmod(channel+(1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1),8)); return true
	return false

func select(index: int):
	g.local_player.channel=index
	g.sound.ui("tab")
	refresh()

func invoke(key: int):
	if not is_visible_in_tree(): return
	if key==KEY_ESCAPE:
		if fixed: g.campaign.phone_facility.leave_station()
		else: g.campaign.close_panel()
		return
	refresh()
	if not actions[key].visible: return
	var arg=str(channel)
	match key:
		KEY_F: radar.visible=not radar.visible; feed.visible=not radar.visible
		KEY_V: g.request_action("monitor_scan" if radar.visible else "verify",arg)
		KEY_C: g.request_action("monitor_reveal" if radar.visible else "monitor_purge",arg)
		KEY_Q: g.request_action("monitor_alert",arg+(":radar" if radar.visible else ""))
		KEY_SPACE: g.request_action("monitor_lure",arg)
		KEY_BRACKETLEFT,KEY_BRACKETRIGHT:
			chosen=posmod(chosen+(1 if key==KEY_BRACKETRIGHT else -1),g.monitoring.tasks(channel).size())
		KEY_T:
			var jobs=g.monitoring.tasks(channel)
			if chosen<jobs.size(): g.request_action("monitor_task",arg+":"+jobs[chosen].key)
	g.sound.ui("confirm")
	refresh()

func _process(delta):
	if not is_visible_in_tree(): return
	if not is_instance_valid(g.local_player) or g.phase!="playing" or g.subway.active() and fixed:
		if fixed: g.campaign.phone_facility.leave_station()
		return
	timer-=delta
	if timer<=0: timer=.13; refresh()

func refresh():
	var p=g.local_player; var s=g.state; var m=g.monitoring
	if channel!=p.channel: chosen=0
	channel=p.channel; feed.channel=channel
	var t=float(s.elapsed)
	var jobs=m.tasks(channel)
	chosen=clampi(chosen,0,maxi(0,jobs.size()-1))
	actions[KEY_T].visible=not jobs.is_empty() and t>=float(s.monitor_ping_next.get(p.peer_id,0))
	for key in [KEY_BRACKETLEFT,KEY_BRACKETRIGHT]: actions[key].visible=jobs.size()>1
	var aligned=m.probe_status(channel)=="回灯失配"
	var scan=s.get("radar_scans",{}).get(channel,{})
	var valid=not scan.is_empty() and not scan.pending and t<=scan.expires
	var probe=s.get("monitor_probes",{}).get(channel,{})
	var ready=m.available(channel)
	var cooling=t<float(s.radar_next.get(channel,0)) if radar.visible else not probe.is_empty() and t<float(probe.until)+2
	var first=10 if radar.visible else 8
	var second=12 if radar.visible else 6
	var ping=t>=float(s.monitor_ping_next.get(p.peer_id,0))
	actions[KEY_V].visible=ready and not cooling and (fixed or p.battery>=first)
	actions[KEY_C].visible=ready and (fixed or p.battery>=second) and (valid and s.power_done and t>=s.radar_reveal_next if radar.visible else aligned)
	actions[KEY_Q].visible=ready and ping and (not radar.visible or valid and scan.contacts.any(func(e):return not e.registered))
	actions[KEY_SPACE].visible=fixed and s.power_done and t>=s.monitor_lure_next and not s.noise_active and s.noise_at<=0
	actions[KEY_V].rename_verb(("扫回波" if radar.visible else "验回灯")+("" if fixed else " %s%%"%first))
	actions[KEY_C].rename_verb(("显形" if radar.visible else "重接")+("" if fixed else " %s%%"%second))
	actions[KEY_F].rename_verb("监控" if radar.visible else "雷达")
	var y=154
	for k in [KEY_V,KEY_C,KEY_Q,KEY_SPACE]:
		var b=actions[k]
		if b.visible:
			b.position=Vector2(983,y); y+=64
	for b in bank: b.queue_redraw()
	queue_redraw()

func draw_channel(b: Button,i: int):
	if not is_instance_valid(g.local_player): return
	var status=g.monitoring.probe_status(i)
	var ink=RED if status=="回灯失配" else MINT if i==channel else PAPER
	if i==channel or b.has_focus() or b.is_hovered():
		b.draw_rect(Rect2(Vector2.ZERO,b.size),Color(ink,.1))
		b.draw_rect(Rect2(0,0,3,53),ink)
	b.draw_string(Registry.BODY,Vector2(15,34),"%02d"%[i+1],HORIZONTAL_ALIGNMENT_LEFT,-1,17,ink)
	b.draw_string(Registry.BODY,Vector2(59,34),g.monitoring.SHORT[i],HORIZONTAL_ALIGNMENT_LEFT,-1,19,ink)
	if status in ["回灯失配","回灯一致"]: b.draw_circle(Vector2(168,28),4,RED if status=="回灯失配" else MINT)

func line_text(x,y,word,ink=PAPER,px=18):
	draw_string(Registry.BODY,Vector2(x,y),str(word),HORIZONTAL_ALIGNMENT_LEFT,-1,px,ink)

func _draw():
	if not is_instance_valid(g.local_player) or g.phase!="playing": return
	draw_rect(Rect2(Vector2.ZERO,size),Color("0e1519"))
	line_text(26,35,"SAFE   /   07",MINT,20)
	var status=g.monitoring.probe_status(channel)
	line_text(221,35,"外接电源" if fixed else "终端  %d%%"%roundi(g.local_player.battery),MUTED)
	line_text(418,35,status,RED if status=="回灯失配" else MINT)
	var s=g.state
	var quiet=s.get("rules",[]).has("quiet") and fmod(s.elapsed,72)>=52
	if quiet: line_text(720,35,"静默中 · 诱导会暴露",RED,17)
	elif g.is_yellow(): line_text(720,35,"黄灯 · 关闭手电",WARM,17)
	var log=s.get("monitor_log",[])
	if not log.is_empty(): line_text(221,564,log.front().message,MUTED,16)
	var jobs=g.monitoring.tasks(channel)
	line_text(26,609,"区域派单",MUTED,17)
	if jobs.is_empty(): line_text(221,609,"没有待办",MUTED,17)
	elif chosen<jobs.size(): line_text(221,609,"%s / %s    %s"%[chosen+1,jobs.size(),jobs[chosen].label],WARM)
	if radar.visible:
		var cooldown=ceilf(float(s.radar_next.get(channel,0))-s.elapsed)
		if cooldown>0: line_text(996,142,"复位  %02d s"%cooldown,MUTED,16)
	elif not actions[KEY_V].visible and not fixed and g.local_player.battery<8:
		line_text(996,142,"电量不足",RED,16)
