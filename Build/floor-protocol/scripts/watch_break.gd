extends Control
## Field pause. The left rail shares its actions with the settings footer;
## the objective is a read-only mirror of the watch, including personal leads.
const Ink=preload("res://scripts/registry_skin.gd")
const Plate=preload("res://scripts/settings_skin.gd")
const Rest=preload("res://scripts/campaign/rest_ballot.gd")
const Shift=preload("res://scripts/campaign/camera_watch_shift.gd")
const Status=preload("res://scripts/campaign/snoblin_status_strip.gd")
const Needs=preload("res://scripts/campaign/nutrition_rules.gd")
const Notes=preload("res://scripts/campaign/night_pages.gd")
const Caps=preload("res://scripts/pad_caps.gd")
const LEFT=50.
const WIDTH=540.
const MUTED=Color("c6bfb1")
const KEYS=["health","hunger","hydration","phone"]
const TITLES=["生命","饱食","水分","手机电量"]
var c
var facility=false
var header: Heading
var context: Label
var brief=VBoxContainer.new()
var subject=Label.new()
var objective=Label.new()
var detail=Label.new()
var remark=Label.new()
var tabs: HBoxContainer
var pages: Control
var bar: HBoxContainer
var actions=BoxContainer.new()
var pager: Label
var settings: Button
var stamps: Button
var save: Button
var keys=[]
var tally: Label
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
var retry=RetryHold.new()
var retry_available=false
var refusal=""

# A held field action, an old device or focus returning to a held key
# cannot initiate a rollback. Only a fresh, uninterrupted press counts.
class RetryHold extends RefCounted:
	const SECONDS=2.
	var ready=false
	var source=""
	var elapsed=0.

	func cancel():
		ready=false; source=""; elapsed=0.

	func step(key: String,dt: float) -> bool:
		if key.is_empty():
			cancel()
			ready=true
		elif ready:
			if source.is_empty(): source=key
			elif source!=key: cancel()
			else:
				elapsed+=minf(dt,.1)
				if elapsed>=SECONDS:
					cancel()
					return true
		return false

class Heading extends Plate.Masthead:
	var landing=false
	func _draw():
		if not landing:
			super._draw()
			return
		var mark=Vector2(LEFT+12,40)
		draw_rect(Rect2(mark-Vector2(12,12),Vector2(24,24)),Plate.RED)
		for side in [-1,1]:
			draw_colored_polygon(PackedVector2Array([mark+Vector2(-8,side),mark+Vector2(8,side),mark+Vector2(0,10*side)]),Plate.DARK)
		draw_string(serif,Vector2(LEFT-3,127),heading,HORIZONTAL_ALIGNMENT_LEFT,-1,62,Plate.PAPER)

# The same dry brush as the opening menu. Crop only the transparent padding.
class Selection extends StyleBox:
	const BRUSH=preload("res://assets/ui/registry/rain/stroke.png")
	func _draw(item: RID,rect: Rect2):
		var source=Rect2(Vector2(0,BRUSH.get_height()*.34),BRUSH.get_size()*Vector2(1.,.32))
		BRUSH.draw_rect_region(item,Rect2(rect.position+Vector2(10,0),Vector2(396,rect.size.y)),source,Color(1.,.9,.86,.88))

# Local preference, never an action to send to the host.
class FieldSwitch extends Button:
	const Face=preload("res://scripts/registry_skin.gd")
	const Pad=preload("res://scripts/pad_caps.gd")
	var hint:Label
	func install(session,parent:Control):
		hint=Label.new()
		Face.type(hint,Face.BODY,17,MUTED)
		hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		hint.mouse_filter=MOUSE_FILTER_IGNORE
		parent.add_child(hint)
		name="AutoWatch"
		size=Vector2(183,50)
		position=Vector2(LEFT+WIDTH-size.x,241)
		hint.position=position+Vector2(0,46)
		hint.size=Vector2(size.x,30)
		toggle_mode=true
		flat=true
		mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		set_pressed_no_signal(session.auto_watch)
		accessibility_name="闲时收起仪表"
		tooltip_text="保留当前任务和方向，闲时收起补充说明、状态和快捷栏。按 F2 或收起手柄快捷盘查看。关闭此项可常显。"
		accessibility_description=tooltip_text
		toggled.connect(func(on):
			session.auto_watch=on
			session.save_settings()
			legend())
		parent.add_child(self)
		Pad.changes.changed.connect(legend)
		legend()
	func legend():
		hint.text=("收起快捷盘查看" if Pad.active else "F2  查看仪表") if button_pressed else ""
		queue_redraw()
	func _draw():
		var tint=Plate.PAPER if has_focus() or is_hovered() else MUTED
		draw_string(Face.BODY,Vector2(12,32),"闲时收起仪表",HORIZONTAL_ALIGNMENT_LEFT,120,19,tint)
		var x=Vector2(151,25)
		var y=x+Vector2(21,0)
		var shell=Color("8dd2be") if button_pressed else Color("ac9f89")
		draw_line(x,y,shell,22.,true)
		for p in [x,y]: draw_circle(p,11,shell,true,-1,true)
		draw_line(x,y,Color("121612"),18.,true)
		for p in [x,y]: draw_circle(p,9,Color("121612"),true,-1,true)
		draw_circle(y if button_pressed else x,6.5,shell,true,-1,true)

static func shortcut(body: Control,event_key: InputEvent) -> bool:
	if not event_key is InputEventKey or not event_key.pressed or event_key.echo: return false
	if event_key.is_command_or_control_pressed() or event_key.alt_pressed: return false
	var k=event_key.physical_keycode if event_key.physical_keycode else event_key.keycode
	if k not in [KEY_Q,KEY_E,KEY_PAGEUP,KEY_PAGEDOWN]: return false
	var strip=body.find_child("SettingsTabs",true,false)
	if not strip or not body.is_visible_in_tree() or body.get_viewport().gui_get_focus_owner() is LineEdit: return false
	var current=strip.get_children().find_custom(func(b):return b.button_pressed)
	if current<0: return false
	var b=strip.get_child(posmod(current+(-1 if k in [KEY_Q,KEY_PAGEUP] else 1),strip.get_child_count()))
	b.pressed.emit()
	return true

func mount(chapter,holder,mast,location,switches,stack,tools,footer):
	c=chapter; header=mast; context=location
	facility=not c.active
	tabs=switches; pages=stack; bar=tools
	name="WatchBreak"
	mouse_filter=MOUSE_FILTER_IGNORE
	size_flags_vertical=SIZE_EXPAND_FILL
	texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	holder.add_child(self)
	footer.add_child(actions)
	pager=Label.new()
	bar.add_child(pager)
	bar.move_child(pager,1)
	pager.mouse_filter=MOUSE_FILTER_IGNORE
	pager.size_flags_vertical=SIZE_SHRINK_CENTER
	Ink.type(pager,Ink.BODY,22,Color("d6cbb8"))
	brief.position=Vector2(LEFT,44)
	brief.size=Vector2(WIDTH,189)
	brief.alignment=BoxContainer.ALIGNMENT_CENTER
	add_child(brief)
	for line in [subject,objective,detail,remark]:
		line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		line.max_lines_visible=2 if line==objective or line==remark else 1
		line.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		line.mouse_filter=MOUSE_FILTER_PASS
		line.mouse_entered.connect(func(): line.tooltip_text=line.text if line.get_line_count()>line.max_lines_visible else "")
		brief.add_child(line)
	Ink.type(subject,header.serif,25,Ink.WARM)
	Ink.type(objective,Plate.bold(),27,Plate.PAPER)
	Ink.type(detail,Ink.BODY,19,Plate.MINT)
	remark.name="DutyMarginalia"
	remark.add_theme_constant_override("line_spacing",4)
	Ink.type(remark,Ink.DISPLAY,21,MUTED)
	mode_switch.install(c.game,self)
	for i in 4:
		var tip=Control.new()
		tip.position=Vector2(LEFT+i*91,242)
		tip.size=Vector2(86,56)
		tip.mouse_filter=MOUSE_FILTER_PASS
		tip.tooltip_text=TITLES[i]
		add_child(tip)

func annotation(button: Button,width: int,right: int,cap=false) -> Label:
	var l=Label.new()
	l.mouse_filter=MOUSE_FILTER_IGNORE
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER if cap else HORIZONTAL_ALIGNMENT_RIGHT
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	Ink.type(l,Ink.BODY,18 if cap else 19,MUTED)
	if cap:
		var box=StyleBoxFlat.new()
		box.bg_color=Color("0e0e0c66")
		box.border_color=Color("c9c0b1ab")
		box.set_border_width_all(1)
		box.set_corner_radius_all(4)
		l.add_theme_stylebox_override("normal",box)
	button.add_child(l)
	l.set_anchors_preset(PRESET_CENTER_RIGHT)
	l.offset_left=-right-width; l.offset_right=-right
	l.offset_top=-16; l.offset_bottom=16
	return l

func bind_actions():
	keys=[annotation(resume_key,50,18,true),annotation(settings,38,62,true),annotation(settings,38,18,true)]
	tally=annotation(stamps,140,18)
	c.game.hud.achievements.ledger.changed.connect(update_tally)
	update_tally()
	Caps.watch(legends)
	legends()
	for button in actions.get_children():
		button.gui_input.connect(follow_mouse.bind(button))
	show_page(7)

func legends():
	keys[0].text=Caps.label("Esc")
	keys[1].text="LB" if Caps.active else "Q"
	keys[2].text="RB" if Caps.active else "E"
	pager.text="LB  /  RB   切页" if Caps.active else "Q  /  E   切页"

func update_tally():
	var ledger=c.game.hud.achievements.ledger
	tally.text="%d  /  %d"%[ledger.unlocked.size(),ledger.ids.size()]

func follow_mouse(input: InputEvent,button: Button):
	# A stationary pointer over Exit must never take the default Enter on open.
	if header.landing and input is InputEventMouseMotion and not input.relative.is_zero_approx():
		button.grab_focus()

func cast_vote():
	Rest.submit(c,vote.text)
	refresh()

func save_progress():
	if not facility:
		c.request("save","","pause")
		return
	if c.game.authority and c.phone_facility.active() and is_instance_valid(c.facility_story) and c.facility_story.can_write_rolling_checkpoint():
		c.game.sound.ui("open" if c.facility_story.checkpoint() else "error")

func leave():
	# The lower floors save a rolling world and private bags together.
	# return_menu keeps this sheet open when that write fails.
	if facility: c.game.return_menu()
	else: c.request("menu" if c.game.authority else "leave","","pause")

# Change the orientation and order of the live controls, not their owners.
# A player's vote, the save receipt and the same deck survive every page turn.
func show_page(index: int):
	var home=index==7
	if header.landing==home: return
	retry.cancel()
	retry_available=false
	header.landing=home
	header.custom_minimum_size.y=164 if home else 137
	header.queue_redraw()
	context.position=Vector2(88,24) if home else Vector2(290,11)
	Ink.type(context,Ink.BODY,20 if home else 22,MUTED)
	tabs.visible=not home
	bar.visible=not home
	pages.custom_minimum_size.y=330 if home else 503
	var footer=actions.get_parent()
	footer.get_parent().move_child(footer,1 if home else -1)
	actions.vertical=home
	actions.size_flags_horizontal=SIZE_SHRINK_BEGIN if home else SIZE_FILL
	actions.custom_minimum_size=Vector2(608,336) if home else Vector2.ZERO
	actions.add_theme_constant_override("separation",4 if home else 10)
	settings.visible=home
	stamps.visible=home
	keys[0].visible=home
	var blank=StyleBoxEmpty.new()
	blank.content_margin_left=LEFT
	var selection=Selection.new()
	for b in actions.get_children():
		b.size_flags_vertical=SIZE_EXPAND_FILL if home else SIZE_FILL
		b.custom_minimum_size=Vector2(0,42) if home else Vector2(352 if b==save else 0,56)
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT if home or b==save else HORIZONTAL_ALIGNMENT_CENTER
		if home:
			for state in ["normal","hover","pressed","hover_pressed","disabled"]:
				b.add_theme_stylebox_override(state,blank)
			b.add_theme_stylebox_override("focus",selection)
			b.add_theme_font_override("font",Plate.bold() if b==resume_key else Ink.BODY)
			b.add_theme_font_size_override("font_size",30 if b==resume_key else 27)
			b.add_theme_color_override("font_color",Color("e7e0d1"))
			b.add_theme_color_override("font_focus_color",Color("fff7e8"))
		else:
			b.remove_theme_font_override("font")
			Plate.button(b,b==resume_key)
	refresh()
	if home: resume_key.grab_focus.call_deferred()

func _notification(what):
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT,NOTIFICATION_VISIBILITY_CHANGED] and retry!=null:
		retry.cancel()

func hold_retry(dt: float) -> bool:
	var pad=c.game.field_pad
	var album=c.game.hud.achievements.album
	var blocked=not c.paused or c.failure or not header.landing or not c.game.authority or not is_visible_in_tree()
	blocked=blocked or not c.game.pointer.focused or not c.game.pointer.owns_focus() or (is_instance_valid(album) and album.visible)
	blocked=blocked or (is_instance_valid(pad) and (pad.receiver.opened or pad.typist.opened)) or get_viewport().gui_get_focus_owner() is LineEdit
	var keyboard=Input.is_physical_key_pressed(KEY_R)
	var device=pad.pad if is_instance_valid(pad) else -1
	var button=device>=0 and Input.is_joy_button_pressed(device,JOY_BUTTON_X)
	if blocked or (keyboard and button) or Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_ALT) or Input.is_key_pressed(KEY_META) or Input.is_key_pressed(KEY_SHIFT):
		retry.cancel()
		return false
	var key="R" if keyboard else "X:"+str(device) if button else ""
	if not retry.step(key,dt): return false
	retry_available=false
	refusal=c.retry_night_watch()
	if not refusal.is_empty(): refresh()
	return true

func _process(dt):
	if facility:
		if not c.phone_facility.active() or c.game.hud.modal!="settings": return
	elif not c.panel.visible or c.modal_key!="pause": return
	if retry_available and hold_retry(dt): return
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
	var live=not c.paused and not (facility and solo)
	if facility and save:
		save.disabled=not is_instance_valid(c.facility_story) or not c.facility_story.can_write_rolling_checkpoint()
	var status="已暂停" if not live else "值班中"
	var room="单人调查" if solo else "%d 人联机"%c.game.players.size()
	var head=c.handbook.phone.time_text() if c.public.stage=="home" else "SAFE-07"
	var count=Rest.count(c) if not solo else 0
	if not solo:
		if not live: status="全员暂停"
		elif count: room="暂停投票   %d / %d"%[count,c.game.players.size()]
		if vote: vote.text=Rest.button(c)
		if resume_key: resume_key.text="继续游戏" if live else "回到现场"
	if not header.landing:
		context.text="%s   /   %s   ·   %s"%[head,room,status]
		set_title("设 置")
		return
	var next_day=int(c.public.get("day",1)) if c.public.stage=="home" else 6
	context.text="%s    /    第 %d 天      %s"%[room,next_day,head]
	set_title(status)
	if not is_instance_valid(c.game.local_player): return
	var p=c.game.local_player
	var story=c.public.stage=="home" and c.State.FiveDay.active(c.public)
	var f=c.public.five_day
	var key=f.event if story else str(c.public.stage)
	var places=c.field_heading.text
	var line=c.instrument.field_line
	var note=""
	if facility:
		var g=c.game
		var train=g.subway.active()
		key="platform" if train else "facility"
		places="末班车 · 站台" if train else g.world.layout.at(p.position).title
		line=g.guidance.current().get("label",g.subway.objective() if train else "核对交接记录")
		if save and save.disabled: note="当前保留上一个可继续的存档。"
	elif story:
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
	var fault=Shift.night_fault(c.public) if story else ""
	retry_available=false
	if not fault.is_empty():
		if live: hint="全员暂停后，房主可查看重试检查点"
		elif not c.game.authority: hint="房主重试会让全队回到本段检查点"
		elif not refusal.is_empty(): hint=refusal
		elif not Shift.usable_entry(c.model.data,fault): hint="检查点无法恢复这次故障"
		else:
			retry_available=true
			var keycap="X" if (retry.source.begins_with("X:") or retry.source.is_empty() and Caps.active) else "R"
			hint="长按 "+keycap+" 两秒，从本段检查点重试"
			if not retry.source.is_empty(): hint="重试 %d%%　·　松开 %s 取消"%[floori(100.*retry.elapsed/RetryHold.SECONDS),keycap]
			note="将撤销检查点之后的进度。" if solo else "全队将回到检查点，之后的进度会撤销。"
	if not retry_available: retry.cancel()
	var needs=Needs.state(c.public,p.peer_id)
	var values=[roundi(p.health),roundi(needs.hunger),roundi(needs.hydration),c.phone_power.shown_percent()]
	if clock==head and meters==values and section==places and goal==line and event==key and aside==hint and day==next_day and remark.text==note: return
	if section!=places or goal!=line or aside!=hint or remark.text!=note: update_brief(places,line,hint,note)
	day=next_day; clock=head; section=places; goal=line; event=key; aside=hint; meters=values
	ratios=[p.health/maxf(1.,p.max_health()),needs.hunger*.01,needs.hydration*.01,values[3]*.01]
	accessibility_name="%s。%s。%s。生命 %d，饱食 %d，水分 %d，手机电量 %d%%。"%[section,goal,aside,values[0],values[1],values[2],values[3]]
	if retry_available: accessibility_name+=note
	queue_redraw()

func update_brief(places: String,line: String,hint: String,note: String):
	subject.text=places
	objective.text=line.replace("\n","")
	detail.text=hint
	detail.add_theme_color_override("font_color",Status.SIGNAL if c.instrument.remaining>=0 else Plate.MINT)
	remark.text=note
	var strong=Plate.bold()
	var dense=not hint.is_empty() and strong.get_string_size(objective.text,HORIZONTAL_ALIGNMENT_LEFT,-1,27).x>WIDTH
	brief.add_theme_constant_override("separation",3 if dense else 6)
	var px=23 if dense else 27
	while px>21 and strong.get_multiline_string_size(objective.text,HORIZONTAL_ALIGNMENT_LEFT,WIDTH,px).y>77: px-=1
	objective.add_theme_font_size_override("font_size",px)
	# Give an unusually long instruction the third line before shortening the note.
	var extended=strong.get_multiline_string_size(objective.text,HORIZONTAL_ALIGNMENT_LEFT,WIDTH,px).y>77
	objective.max_lines_visible=3 if extended else 2
	remark.max_lines_visible=1 if extended else 2
	for label in [subject,objective,detail,remark]:
		label.visible=not label.text.is_empty()

func footer_note(story: bool) -> String:
	if facility:
		var left=ceili(c.game.state.remaining)
		return "撤离倒计时   %02d:%02d"%[left/60,left%60]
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
	return ""

func _draw():
	if meters.size()!=4: return
	draw_rect(Rect2(LEFT,34,WIDTH,1),Color("d5ccb74d"))
	for i in 4: meter(i)

func meter(i: int):
	var offset=Vector2(LEFT+i*91,252)
	var key=KEYS[i]
	var tone=Status.COLORS.get(key,Plate.MINT)
	var amount=clampf(ratios[i],0.,1.)
	if amount<.25: tone=Status.SIGNAL
	if i<3:
		draw_texture_rect(Status._status_texture(key),Rect2(offset,Vector2(28,28)),false,tone)
	else:
		var box=Rect2(offset+Vector2(6,3),Vector2(14,22))
		draw_rect(box,tone,false,2.)
		draw_line(offset+Vector2(10,21),offset+Vector2(16,21),tone,2.)
	draw_string(Ink.INDEX,offset+Vector2(31,23),str(meters[i])+("%" if i==3 else ""),HORIZONTAL_ALIGNMENT_LEFT,61,25,tone if amount<.25 else Plate.PAPER)
	draw_rect(Rect2(offset+Vector2(3,38),Vector2(69,2)),Color("efe9da42"))
	draw_rect(Rect2(offset+Vector2(3,38),Vector2(69.*amount,2)),tone)
