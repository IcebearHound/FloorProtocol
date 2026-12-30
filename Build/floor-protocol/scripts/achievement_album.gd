extends Control
## The same folio lies over the title room or over an existing pause slip.
## Its own layer keeps square seals even on the independently scaled menu.
const Ink=preload("res://scripts/registry_skin.gd")
const Seal=preload("res://scripts/night_seal.gd")
const Paper=preload("res://assets/ui/registry/rain/docket.png")
const FORM=Rect2(692,234,682,551)
const PRINT=Rect2(759,278,236,236)
const BACK=Rect2(1198,65,150,56)
const PALE=Color("f4e7c9")
const DIM=Color("b7b7a6")
const RUST=Color("ed9171")
const INK=Color("30261e")
const FAINT=Color("695440")
const RED=Color("982f22")
const RULE=Color("6050397a")
var owner_layer
var ledger
var source: Control
var page=0
var row=0
var tabs=[]
var rows=[]
var back: Button
var print_key: Button
var picture: Texture2D
var enlarged=false
var listening=0.
var answered=false

func mount(layer,anchor: Control):
	owner_layer=layer
	ledger=layer.ledger
	source=anchor
	name="AchievementAlbum"
	size=Vector2(1440,900)
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var shade=ColorRect.new()
	shade.color=Color("0d1615fc") if layer.hud.game.phase=="playing" else Color("080e0eea")
	shade.position=-size*4; shade.size=size*9
	add_child(shade)
	layer.add_child(self)
	shade.show_behind_parent=true
	get_viewport().size_changed.connect(fit); fit()
	var column=1248./ledger.SECTIONS.size()
	for i in ledger.SECTIONS.size():
		tabs.append(hit("Section"+str(i),Rect2(96+i*column,149,column-4,65),turn.bind(i)))
	for i in ledger.PER_PAGE:
		rows.append(hit("Entry"+str(i),Rect2(96,247+85*i,551,81),pick.bind(i)))
	back=hit("CloseAlbum",BACK,close)
	back.accessibility_name="返回"
	print_key=hit("InspectPrint",PRINT,zoom)
	ledger.changed.connect(refresh)
	source.visibility_changed.connect(check_source)
	source.tree_exiting.connect(dismiss)
	if not layer.latest.is_empty():
		var n=ledger.ids.find(layer.latest)
		if n>=0:
			page=ledger.page_for(n)
			row=n-ledger.first(page)
	refresh()
	create_tween().tween_property(self,"modulate:a",1.,.17).from(0.)

func fit():
	var extent=get_viewport_rect().size
	scale=Vector2.ONE*minf(extent.x/size.x,extent.y/size.y)
	position=((extent-size*scale)*.5).round()

func hit(key: String,area: Rect2,action: Callable) -> Button:
	var b=Button.new()
	b.name=key; b.position=area.position; b.size=area.size
	b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	b.focus_mode=FOCUS_NONE
	b.self_modulate=Color.TRANSPARENT
	b.mouse_entered.connect(queue_redraw)
	b.mouse_exited.connect(queue_redraw)
	b.pressed.connect(action)
	b.set_meta("ui_audio_bound",true)
	add_child(b)
	return b

func check_source():
	if not source.is_visible_in_tree(): dismiss()

func dismiss():
	hide()
	set_process_input(false)
	queue_free()

func close():
	if not visible: return
	if enlarged: zoom(); return
	var hud=owner_layer.hud
	dismiss()
	if hud.modal=="achievements":
		hud.close_modal()
		var stage=hud.game.menu_stage
		if not stage.pointer_mode: stage.buttons.achievements.grab_focus()
	else:
		hud.game.sound.ui("close")
		source.grab_focus()

func _input(event):
	if not visible or not owner_layer.hud.game.pointer.owns_focus(): return
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		pick(row+(-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1))
	elif event is InputEventKey and event.pressed:
		var k=event.physical_keycode if event.physical_keycode else event.keycode
		match k:
			KEY_ESCAPE:
				if not event.echo: close()
			KEY_ENTER,KEY_SPACE:
				if not event.echo and picture: zoom()
			KEY_Q,KEY_LEFT,KEY_PAGEUP: turn(page-1)
			KEY_E,KEY_RIGHT,KEY_PAGEDOWN: turn(page+1)
			KEY_UP,KEY_W: pick(row-1)
			KEY_DOWN,KEY_S: pick(row+1)
			KEY_F11: return
	else: return
	get_viewport().set_input_as_handled()

func pick(index: int):
	if enlarged: zoom()
	row=posmod(index,ledger.count(page))
	owner_layer.hud.game.sound.ui("tab")
	refresh()

func turn(index: int):
	page=posmod(index,tabs.size()); pick(0)

func label(id: String) -> String:
	return ledger.title(id)

func selected() -> String:
	return ledger.ids[ledger.first(page)+row]

func zoom():
	enlarged=not enlarged
	var hitbox=Rect2(Vector2.ZERO,size) if enlarged else PRINT
	print_key.position=hitbox.position
	print_key.size=hitbox.size
	print_key.accessibility_name="收起插画" if enlarged else "放大插画"
	queue_redraw()

func refresh():
	owner_layer.read_stamp(selected())
	picture=Seal.picture(ledger,selected())
	print_key.visible=picture!=null
	print_key.accessibility_name="收起插画" if enlarged else "放大插画"
	if selected()!="callback":
		listening=0.; answered=false
	set_process(not answered and ledger.unlocked.has("callback") and selected()=="callback")
	for i in tabs.size(): tabs[i].accessibility_name="%s  %d / %d"%[ledger.SECTIONS[i],ledger.tally(i),ledger.count(i)]
	for i in rows.size():
		rows[i].visible=i<ledger.count(page)
		if not rows[i].visible: continue
		var n=ledger.first(page)+i
		var id=ledger.ids[n]
		rows[i].accessibility_name="%02d  %s  %s"%[n+1,label(id),"已解锁" if ledger.unlocked.has(id) else "未解锁"]
	queue_redraw()

# A live annotation, not a new achievement or a saved name. Look away
# from the callback form and the operator loses the connection.
func _process(delta: float):
	if enlarged or not owner_layer.hud.game.pointer.owns_focus(): return
	listening+=delta
	if listening>=7.:
		answered=true
		set_process(false)
		queue_redraw()

func write(x: float,y: float,line: String,px: int,color: Color,font: Font=Ink.BODY,width=-1,align=HORIZONTAL_ALIGNMENT_LEFT):
	draw_string(font,Vector2(x,y),line,align,width,px,color)

func _draw():
	if not ledger: return
	if enlarged:
		draw_rect(Rect2(Vector2.ZERO,size),Color("0c1514"))
		draw_rect(Rect2(359,49,722,722),PALE)
		draw_texture_rect(picture,Rect2(365,55,710,710),false)
		write(360,824,label(selected()),34,PALE,Ink.DISPLAY)
		write(780,820,"点击或 Esc 收起",20,DIM,Ink.BODY,300,HORIZONTAL_ALIGNMENT_RIGHT)
		return
	var total=ledger.ids.size()
	var count=ledger.unlocked.size()
	write(95,70,"槐荫里   /   七楼值班室",17,DIM)
	write(91,129,"夜班成就",52,PALE,Ink.DISPLAY)
	write(355,117,"%02d  /  %02d"%[count,total],30,PALE,Ink.INDEX)
	var pitch=660./total
	for i in total:
		draw_rect(Rect2(475+i*pitch,103,pitch-4,8),RUST if i<count else Color("49504b"))
	if back.is_hovered(): draw_rect(BACK,Color("483732"))
	write(1212,102,"Esc   返回",23,RUST if back.is_hovered() else PALE)
	draw_line(Vector2(96,213),Vector2(1344,213),Color("756f5f"),1.)
	for i in tabs.size():
		var area=tabs[i].get_rect()
		var tint=PALE if i==page or tabs[i].is_hovered() else DIM
		if i==page:
			draw_rect(area,Color("49322d"))
			draw_rect(Rect2(area.position.x,210,area.size.x,4),RUST)
		write(area.position.x+14,191,ledger.SECTIONS[i],26,tint)
		write(area.end.x-73,190,"%d / %d"%[ledger.tally(i),ledger.count(i)],21,tint,Ink.INDEX,56,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in ledger.count(page): draw_entry(i)
	draw_sheet()
	var note="本机留存   ·   三卷共用" if not ledger.unsaved else "本次进度尚未写入磁盘"
	write(96,834,note,19,RUST if ledger.unsaved else DIM)
	var keys="左右键切页      上下键或滚轮选记录"
	if picture: keys+="      回车放大插画"
	write(724,834,keys,19,DIM,Ink.BODY,613,HORIZONTAL_ALIGNMENT_RIGHT)

func draw_entry(i: int):
	var n=ledger.first(page)+i
	var id=ledger.ids[n]
	var done=ledger.unlocked.has(id)
	var title=label(id)
	var r=rows[i].get_rect()
	var y=r.position.y+40.
	var color=PALE if done or i==row else DIM
	if i==row or rows[i].is_hovered():
		draw_rect(r,Color("3b4842") if i==row else Color("26342f"))
		if i==row: draw_rect(Rect2(r.position.x,y-40,4,81),RUST)
	draw_line(Vector2(96,y+42),Vector2(647,y+42),Color("a19f8450"))
	write(114,y+8,"%02d"%(n+1),19,DIM,Ink.INDEX)
	Seal.stamp(self,"" if ledger.sealed(id) else id,Vector2(185,y),26,RUST if done else Color("9b9d90"),-.13)
	write(233,y+10,title,26,color)
	var status="已解锁" if done else ledger.progress(id)
	if status.is_empty(): status="未解锁"
	write(506,y+7,status,18,RUST if done else DIM,Ink.BODY,117,HORIZONTAL_ALIGNMENT_RIGHT)

func draw_sheet():
	var n=ledger.first(page)+row
	var id=ledger.ids[n]
	var data=ledger.ENTRIES[id]
	var done=ledger.unlocked.has(id)
	var sealed=ledger.sealed(id)
	draw_texture_rect(Paper,FORM,false)
	if picture:
		draw_rect(PRINT.grow(4),RED if print_key.is_hovered() else INK)
		draw_texture_rect(picture,PRINT,false)
		write(1020,302,"异常留存联    /    %02d"%(n+1),19,FAINT,Ink.BODY,264,HORIZONTAL_ALIGNMENT_CENTER)
		draw_line(Vector2(1022,317),Vector2(1282,317),RULE,1.5)
		Seal.stamp(self,"" if answered else id,Vector2(1152,382),49,RED if done else FAINT,-.12)
		if not done: write(1020,484,"点击插画放大",19,FAINT,Ink.BODY,264,HORIZONTAL_ALIGNMENT_CENTER)
	else:
		write(755,304,"异常留存联    /    %02d"%(n+1),19,FAINT)
		draw_line(Vector2(754,321),Vector2(1224,321),RULE,1.5)
		Seal.stamp(self,"",Vector2(1028,420),72,FAINT,-.12)
	write(750,565,label(id),42,INK,Ink.DISPLAY,556,HORIZONTAL_ALIGNMENT_CENTER)
	var body=ledger.description(id)
	var note=data[2] if done else ""
	if answered:
		var reader=owner_layer.hud.game.display_name.strip_edges().left(16)
		note="正在查阅："+reader+"\n「你身后那位，麻烦也报一下名字。」"
	accessibility_name=label(id)+"。"+body+note
	draw_multiline_string(Ink.BODY,Vector2(770,606),body,HORIZONTAL_ALIGNMENT_CENTER,520,22,2,INK,TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE)
	draw_line(Vector2(755,655),Vector2(1305,655),RULE,1.)
	if done:
		draw_multiline_string(Ink.BODY if answered else Ink.DISPLAY,Vector2(768,688),note,HORIZONTAL_ALIGNMENT_CENTER,520,24,2,RED)
		draw_set_transform(Vector2(1152,478),-.12)
		draw_rect(Rect2(-86,-31,172,62),RED,false,2.8,true)
		write(-85,-3,"已  解  锁",23,RED,Ink.DISPLAY,170,HORIZONTAL_ALIGNMENT_CENTER)
		write(-85,20,ledger.unlocked[id],16,RED,Ink.BODY,170,HORIZONTAL_ALIGNMENT_CENTER)
		draw_set_transform(Vector2.ZERO)
	else:
		note="留下记录后，显出原文。" if sealed else "尚未盖章"
		if id=="echo" and ledger.replies>0: note="已听见第四声  /  "+("07 号门" if ledger.replies==1 else "雨窗")
		if ledger.SETS.has(id): note="单卷最佳    "+ledger.progress(id)
		write(764,695,note,21,FAINT,Ink.BODY,528,HORIZONTAL_ALIGNMENT_CENTER)
