extends Control
## A live carbon slip on the pause desk. Read the same mirrored objective
## as the watch, including personal leads. Never tick the quest from here.
const Chit=preload("res://assets/ui/registry/shift_stub.png")
const Ink=preload("res://scripts/registry_skin.gd")
const Plate=preload("res://scripts/settings_skin.gd")
const Rest=preload("res://scripts/campaign/rest_ballot.gd")
const Status=preload("res://scripts/campaign/snoblin_status_strip.gd")
const Needs=preload("res://scripts/campaign/nutrition_rules.gd")
const Notes=preload("res://scripts/campaign/night_pages.gd")
const Caps=preload("res://scripts/pad_caps.gd")
const CHARCOAL=Color("29231f")
const STAMP=Color("9d2c20")
const FAINT=Color("705740")
const RULE=Color("543c2861")
const TITLES=["生命","饱食","水分","手机"]
var c
var header
var context: Label
var remark: Label
var pager: Label
var done: Button
var mode_switch=FieldSwitch.new()
var vote: Button
var resume_key: Button
var next_read=0.
var entry={}
var event=""
var clock=""
var section=""
var goal=""
var aside=""
var day=1
var meters=[]
var ratios=[]

# Goes in the spare space opposite the key legends. This is a local
# preference, not an action to send to the host.
class FieldSwitch extends Button:
	const Face=preload("res://scripts/registry_skin.gd")
	const Pad=preload("res://scripts/pad_caps.gd")
	var hint:Label
	func install(session,bar:HBoxContainer):
		hint=Label.new()
		hint.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		Face.type(hint,Face.BODY,21,Color("d6cbb8"))
		bar.add_child(hint)
		name="AutoWatch"
		custom_minimum_size=Vector2(253,54)
		size_flags_vertical=Control.SIZE_SHRINK_CENTER
		toggle_mode=true
		flat=true
		mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		set_pressed_no_signal(session.auto_watch)
		accessibility_name="闲时收起仪表"
		tooltip_text="独自或联机值班时，暂时收起任务、状态和快捷栏。按 F2 或收起手柄快捷盘可以查看。受伤和换手时会自动显示。"
		accessibility_description=tooltip_text
		toggled.connect(func(on):
			session.auto_watch=on
			session.save_settings()
			legend())
		bar.add_child(self)
		Pad.changes.changed.connect(legend)
		legend()
	func legend():
		hint.text=("收起快捷盘查看" if Pad.active else "F2  查看仪表") if button_pressed else ""
		queue_redraw()
	func _draw():
		var tint=Color("ffdbb3") if has_focus() or is_hovered() else Color("efe7d5")
		draw_string(Face.BODY,Vector2(9,36),"闲时收起仪表",HORIZONTAL_ALIGNMENT_LEFT,160,24,tint)
		var x=Vector2(193,27)
		var y=x+Vector2(33,0)
		var shell=Color("8dd2be") if button_pressed else Color("ac9f89")
		draw_line(x,y,shell,26.,true)
		for p in [x,y]: draw_circle(p,13,shell,true,-1,true)
		draw_line(x,y,Color("121612"),21.,true)
		for p in [x,y]: draw_circle(p,10.5,Color("121612"),true,-1,true)
		draw_circle(y if button_pressed else x,8.,shell,true,-1,true)

static func shortcut(body: Control,event_key: InputEvent) -> bool:
	if not event_key is InputEventKey or not event_key.pressed or event_key.echo: return false
	if event_key.is_command_or_control_pressed() or event_key.alt_pressed: return false
	var k=event_key.physical_keycode if event_key.physical_keycode else event_key.keycode
	if k not in [KEY_Q,KEY_E,KEY_PAGEUP,KEY_PAGEDOWN]: return false
	var tabs=body.find_child("SettingsTabs",true,false)
	if not tabs or not tabs.is_visible_in_tree() or body.get_viewport().gui_get_focus_owner() is LineEdit: return false
	var current=tabs.get_children().find_custom(func(b):return b.button_pressed)
	if current<0: return false
	var b=tabs.get_child(posmod(current+(-1 if k in [KEY_Q,KEY_PAGEUP] else 1),tabs.get_child_count()))
	b.grab_focus()
	b.pressed.emit()
	return true

func mount(chapter,holder,mast,location,scope,finish,bar):
	c=chapter; header=mast; context=location; done=finish
	name="WatchBreak"
	mouse_filter=MOUSE_FILTER_IGNORE
	size_flags_vertical=SIZE_EXPAND_FILL
	texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	holder.add_child(self)
	pager=Label.new()
	bar.add_child(pager)
	bar.move_child(pager,1)
	pager.mouse_filter=MOUSE_FILTER_IGNORE
	pager.size_flags_vertical=SIZE_SHRINK_CENTER
	Ink.type(pager,Ink.BODY,22,Color("d6cbb8"))
	remark=Label.new()
	remark.name="DutyMarginalia"
	remark.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	remark.mouse_filter=MOUSE_FILTER_IGNORE
	remark.add_theme_color_override("font_shadow_color",Color.BLACK)
	remark.add_theme_constant_override("shadow_offset_y",2)
	remark.add_theme_color_override("font_outline_color",Color("100f0dee"))
	remark.add_theme_constant_override("outline_size",5)
	remark.add_theme_constant_override("line_spacing",6)
	Ink.type(remark,Ink.DISPLAY,25,Plate.PAPER)
	scope.instruments.add_child(remark)
	mode_switch.install(c.game,bar)
	visibility_changed.connect(turned)
	turned()

func place_buttons(resume: Button,actions: Control):
	resume_key=resume
	if not c.game.practice:
		vote=load("res://scripts/settings_ui.gd").action(actions,Rest.button(c),Callable())
		vote.name="RestBallot"
		vote.pressed.connect(func(): Rest.submit(c,vote.text); refresh())
	refresh()

func turned():
	if not is_instance_valid(remark): return
	var active=is_visible_in_tree()
	done.visible=not active
	mode_switch.visible=active
	mode_switch.hint.visible=active
	remark.visible=active
	refresh()

func _process(dt):
	if not c.panel.visible or c.modal_key!="pause": return
	next_read-=dt
	if next_read>0.: return
	next_read=.14
	refresh()

func set_title(line: String):
	if header.heading!=line:
		header.heading=line
		header.queue_redraw()

func refresh():
	var solo=c.game.practice
	var live=not c.paused
	var status="已暂停" if not live else "值班中"
	var room="单人调查" if solo else "%d 人联机"%c.game.players.size()
	var head=c.handbook.phone.time_text() if c.public.stage=="home" else "SAFE-07"
	var count=Rest.count(c) if not solo else 0
	if not solo:
		if not live: status="全员暂停"
		elif count: room="暂停投票   %d / %d"%[count,c.game.players.size()]
		if vote: vote.text=Rest.button(c)
		if resume_key: resume_key.text="继续游戏" if live else "回到现场"
	if context: context.text=room if is_visible_in_tree() else "%s   /   %s   ·   %s"%[head,room,status]
	pager.text="LB  /  RB   切页" if Caps.active else "Q  /  E   切页"
	if not is_visible_in_tree(): set_title("设 置"); return
	set_title(status)
	if not is_instance_valid(c.game.local_player): return
	var p=c.game.local_player
	var story=c.public.stage=="home" and c.State.FiveDay.active(c.public)
	var f=c.public.five_day
	var key=f.event if story else str(c.public.stage)
	var next_day=int(c.public.day) if story else 6
	var places=c.field_heading.text
	var line=c.instrument.field_line
	var note=""
	if story:
		var reader=Notes.reader_for(c)
		var row=Notes.live_key(f,reader)
		if entry.get("source")!=row:
			var leaves=Notes.pages(c.public,"",reader)
			entry=leaves[-1] if not leaves.is_empty() else {}
			entry["source"]=row
		note=entry.get("body","")
	elif c.public.stage in ["intake","morning","safe_night"]:
		var record=c.public.get("safe07",{}).get("live",{}).get(str(p.peer_id),{})
		var bed=int(record.get("bed",-1))
		if bed>=0 and record.get("register",false): note="SAFE-07    /    %02d 号床"%(bed+1)
	if not solo:
		if not live: note="全员已暂停。任意队员都可以恢复世界。"
		elif count: note="现场还在继续。等其他队员同意。" if Rest.cast(c) else "同伴想暂停。全员同意后，现场才会停下。"
		else: note="联机时打开菜单，现场仍在继续。"
	var hint=footer_note(story)
	var needs=Needs.state(c.public,p.peer_id)
	var values=[roundi(p.health),roundi(needs.hunger),roundi(needs.hydration),c.phone_power.shown_percent()]
	if remark.text!=note:
		remark.text=note
	if clock==head and meters==values and section==places and goal==line and event==key and aside==hint and day==next_day: return
	day=next_day; clock=head; section=places; goal=line; event=key; aside=hint; meters=values
	ratios=[p.health/maxf(1.,p.max_health()),needs.hunger*.01,needs.hydration*.01,values[3]*.01]
	accessibility_name="%s。%s。%s。生命 %d，饱食 %d，水分 %d，手机电量 %d%%。"%[section,goal,aside,values[0],values[1],values[2],values[3]]
	queue_redraw()

func footer_note(story: bool) -> String:
	if c.instrument.remaining>=0: return "东门剩余   00:%02d"%c.instrument.remaining
	if c.task_progress_bar.visible and not c.task_progress.text.is_empty(): return c.task_progress.text
	if c.instrument.mode=="walk" and c.instrument.meters>0:
		var waypoint=c.instrument.via.text if c.instrument.via.visible else ""
		return "%s   /   %d 米    %s"%[c.instrument.turn,c.instrument.meters,waypoint]
	if c.instrument.via.visible: return c.instrument.via.text
	if story:
		if not c.instrument.prompt.is_empty():
			return "回到现场，按 %s 打开手机"%("LB" if Caps.active else "Tab")
		if entry.get("previous","")!="": return "已完成   /   "+entry.previous
		if c.instrument.mobile: return "回到现场，按 %s 打开手机"%("LB" if Caps.active else "Tab")
		return "随身记录   /   值夜簿"
	return "随身记录   /   接待单"

func write(text: String,at: Vector2,w: int,px: int,color: Color,font: Font=Ink.BODY,align=HORIZONTAL_ALIGNMENT_LEFT):
	draw_string(font,at,text,align,w,px,color)

func print_line():
	var sentence=goal.replace("\n","")
	if sentence.is_empty(): sentence=section
	var strong=Plate.bold()
	var px=33
	while px>23 and strong.get_multiline_string_size(sentence,HORIZONTAL_ALIGNMENT_LEFT,472.,px).y>103: px-=1
	draw_multiline_string(strong,Vector2(68,180),sentence,HORIZONTAL_ALIGNMENT_LEFT,472,px,3,CHARCOAL,TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE)

func _draw():
	if meters.size()!=4: return
	var paper=Rect2(8,6,676,338)
	draw_texture_rect(Chit,Rect2(paper.position+Vector2(4,7),paper.size),false,Color("000000af"))
	draw_texture_rect(Chit,paper,false,Color("fff9ed"))
	write(section,Vector2(54,73),364,40,CHARCOAL,Ink.DISPLAY)
	write(clock,Vector2(412,73),110,28,FAINT,Ink.INDEX,HORIZONTAL_ALIGNMENT_RIGHT)
	draw_line(Vector2(56,91),Vector2(530,91),RULE,2.)
	write("接下来",Vector2(60,132),115,21,STAMP,Plate.bold())
	draw_rect(Rect2(52,152,5,32),STAMP)
	print_line()
	draw_dashed_line(Vector2(56,258),Vector2(530,258),RULE,1.5,7.)
	write(aside,Vector2(56,303),482,22,FAINT)
	# The darker detachable stub records a day, not a count of future tasks.
	var x=564.
	write("第",Vector2(x,75),102,22,FAINT,Ink.DISPLAY,HORIZONTAL_ALIGNMENT_CENTER)
	write("%02d"%day,Vector2(x,178),102,76,STAMP,Ink.INDEX,HORIZONTAL_ALIGNMENT_CENTER)
	write("天",Vector2(x,222),102,24,FAINT,Ink.DISPLAY,HORIZONTAL_ALIGNMENT_CENTER)
	draw_set_transform(Vector2(615,279),-.14)
	draw_circle(Vector2.ZERO,30,Color(STAMP,.76),false,2.3,true)
	draw_circle(Vector2.ZERO,26,Color(STAMP,.58),false,1.,true)
	write("07",Vector2(-22,11),44,29,STAMP,Ink.INDEX,HORIZONTAL_ALIGNMENT_CENTER)
	draw_set_transform(Vector2.ZERO)
	for i in 4: meter(i)

func meter(i: int):
	var offset=Vector2(28+i*169.,383.)
	var key=["health","hunger","hydration","phone"][i]
	var tone=Status.COLORS.get(key,Plate.MINT)
	var amount=clampf(ratios[i],0.,1.)
	if amount<.25: tone=Status.SIGNAL
	if i<3:
		draw_texture_rect(Status._status_texture(key),Rect2(offset,Vector2(32,32)),false,tone)
	else:
		var box=Rect2(offset+Vector2(5,1),Vector2(19,30))
		draw_rect(box,tone,false,2.)
		draw_line(offset+Vector2(11,26),offset+Vector2(18,26),tone,2.)
	write(TITLES[i],offset+Vector2(42,25),84,22,Plate.PAPER)
	write(str(meters[i])+("%" if i==3 else ""),offset+Vector2(2,75),140,38,tone,Ink.INDEX)
	draw_rect(Rect2(offset+Vector2(2,89),Vector2(121,4)),Color("efe9da42"))
	draw_rect(Rect2(offset+Vector2(2,89),Vector2(121.*amount,4)),tone)
