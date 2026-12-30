extends Control
## Picking a cover never changes the campaign or the active save path.
## On the main desk, reading and replacing share the same selected book.
const V=preload("res://scripts/registry_skin.gd")
const Archive=preload("res://scripts/shift_archive.gd")
const Wallet=preload("res://scripts/campaign/ticket_wallet.gd")
const JACKET=preload("res://assets/shift_folio/jacket.png")
const PAPER=preload("res://assets/fieldwork/waybill.png")
const PRINTS=preload("res://assets/fieldwork/shift_prints.png")
const LINING=preload("res://assets/fieldwork/blue_stock.png")
const DARK=Color("33291f")
const BROWN=Color("685139")
const COBALT=Color("20396c")
const SEAL=Color("962e20")
const BRASS=Color("ffce8c")
const CREAM=Color("f7ebce")
const W=280.
const H=326.
const CARD=Vector2(W,H)
var cards=[]
var index=-1
var mode: Archive.Mode
var confirming=false
var overwrite: Button
var take: Button
var back: Button
var changed=false
var ribbon: Button
var folio: Control
var unlocked=false

class Jacket extends Button:
	var record: Dictionary
	var picked=false
	var lift: Tween

	func _init():
		size=CARD
		for state in ["normal","pressed","hover","hover_pressed","disabled","focus"]:
			add_theme_stylebox_override(state,StyleBoxEmpty.new())
		mouse_entered.connect(refresh)
		mouse_exited.connect(refresh)
		focus_entered.connect(refresh)
		focus_exited.connect(refresh)

	func refresh():
		if lift: lift.kill()
		var y=238. if picked else 246. if has_focus() or (is_hovered() and not disabled) else 254.
		lift=create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		lift.tween_property(self,"position:y",y,.14)
		queue_redraw()

	func ink(at: Vector2,line: String,px: int,color: Color,font: Font=V.BODY):
		draw_string(font,at,line,HORIZONTAL_ALIGNMENT_LEFT,W-at.x-10,px,color)

	func _draw():
		var active=not disabled and (is_hovered() or has_focus())
		var tone=Color.WHITE if active or picked else Color("ded0ba") if not disabled else Color("908775")
		var tab=COBALT if record.ready else SEAL if record.used else BROWN
		draw_rect(Rect2(5,13,W+3,H-4),Color("0000005a"))
		draw_rect(Rect2(2,8,W,H),tab.darkened(.27))
		draw_rect(Rect2(4,8,W-7,H-3),Color("ae9377"))
		draw_texture_rect_region(PAPER,Rect2(Vector2.ZERO,CARD),Rect2(PAPER.get_size()*Vector2(.082,.323),PAPER.get_size()*Vector2(.76,.4)),tone)
		draw_rect(Rect2(0,0,11,H),tab)
		draw_rect(Rect2(26,0,49,48),tab)
		ink(Vector2(37,34),"%02d"%record.slot,25,CREAM,V.INDEX)
		ink(Vector2(90,34),record.chapter if record.ready else "原卷不可读" if record.used else "空白卷",21,tab)
		var window=Rect2(30,62,229,139)
		if record.ready:
			draw_rect(window.grow(6),Color("271e1744"))
			draw_rect(window.grow(4),Color("f8f3df"))
			var part=PRINTS.get_size()/Vector2(3,2)
			var cell=Vector2((record.day-1)%3,floori((record.day-1)/3.))
			draw_texture_rect_region(PRINTS,window,Rect2(cell*part+part*Vector2(.012,.205),part*Vector2(.976,.59)),tone)
			# Clip goes through the top of the contact print.
			var wire=PackedVector2Array([Vector2(214,74),Vector2(214,26)])
			for a in 14: wire.append(Vector2(224,26)+Vector2.from_angle(PI+a*PI/13)*10)
			wire.append(Vector2(234,86))
			for a in 15: wire.append(Vector2(227,86)+Vector2.from_angle(a*PI/14)*7)
			wire.append(Vector2(220,34))
			draw_polyline(wire,Color("463626"),4.,true)
			draw_polyline(wire,Color("c99e5d"),2.1,true)
			ink(Vector2(28,243),record.beat,25,DARK,V.DISPLAY)
			draw_line(Vector2(28,263),Vector2(258,263),Color("74593897"))
			var zone=Time.get_time_zone_from_system()
			var d=Time.get_datetime_dict_from_unix_time(record.when+int(zone.get("bias",0))*60)
			ink(Vector2(29,299),"%04d.%02d.%02d   %02d:%02d"%[d.year,d.month,d.day,d.hour,d.minute],19,BROWN,V.INDEX)
			if record.backup: stamp("备 份",SEAL)
		else:
			draw_rect(window,Color("70452a12"))
			for i in 5:
				draw_line(Vector2(30,62+34*i),Vector2(259,62+34*i),Color("714c3451"))
			if record.used:
				stamp("破 损",SEAL,Vector2(146,129))
				ink(Vector2(28,244),"进度无法读取",24,SEAL,V.DISPLAY)
				ink(Vector2(28,295),"存档损坏或版本不同",18,BROWN)
			else:
				var at=window.get_center()
				draw_circle(at,28,BROWN,false,1.7,true)
				draw_line(at-Vector2(12,0),at+Vector2(12,0),BROWN,2,true)
				draw_line(at-Vector2(0,12),at+Vector2(0,12),BROWN,2,true)
				ink(Vector2(28,244),"未启用",24,BROWN,V.DISPLAY)
				draw_texture_rect_region(PAPER,Rect2(30,273,142,30),Rect2(PAPER.get_size()*Vector2(.12,.76),PAPER.get_size()*Vector2(.49,.17)),tone)
		if picked or active:
			var c=CREAM if active else BRASS
			draw_rect(Rect2(-5,-5,W+10,H+17),c,false,2.4,true)
		if picked:
			var at=Vector2(W-17,H-15)
			draw_circle(at,17,tab,true,-1.,true)
			draw_polyline(PackedVector2Array([at+Vector2(-8,-1),at+Vector2(-2,5),at+Vector2(8,-6)]),CREAM,3,true)

	func stamp(message: String,tint: Color,at=Vector2(217,288)):
		draw_set_transform(at,-.085)
		draw_rect(Rect2(-32,-16,64,32),tint,false,2.,true)
		draw_rect(Rect2(-29,-13,58,26),tint,false,.8,true)
		draw_string(V.BODY,Vector2(-32,7),message,HORIZONTAL_ALIGNMENT_CENTER,64,18,tint)
		draw_set_transform(Vector2.ZERO)

func install(hud,records: Array,entry_mode: Archive.Mode,on_cancel: Callable,on_choice: Callable,on_reopen: Callable=Callable()):
	name="ShiftTray"
	size=Vector2(1440,900)
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter=MOUSE_FILTER_STOP
	mode=entry_mode
	var latest=records.find(Archive.latest(records,hud.game.campaign.model.save_path))
	var blank=records.find_custom(func(r): return not r.used)
	var suggested=blank if blank>=0 and (mode==Archive.Mode.NEW_ONLY or latest<0) else maxi(0,latest)
	for i in records.size():
		var book=Jacket.new()
		book.name="Book%d"%(i+1)
		book.position=Vector2(264+316*i,254)
		book.record=records[i]
		book.disabled=mode==Archive.Mode.READ_ONLY and not book.record.ready
		book.focus_mode=Control.FOCUS_NONE if book.disabled else Control.FOCUS_ALL
		book.mouse_default_cursor_shape=Control.CURSOR_ARROW if book.disabled else Control.CURSOR_POINTING_HAND
		book.accessibility_name="第 %d 卷　"%book.record.slot+(book.record.chapter+" "+book.record.beat if book.record.ready else "无法读取" if book.record.used else "空白卷")
		book.pressed.connect(select.bind(i))
		add_child(book); cards.append(book)
	back=hud.button(self,Rect2(264,661,280,60),"返回",_back.bind(on_cancel))
	back.name="CancelCampaignOverwrite"
	overwrite=hud.button(self,Rect2(580,661,280,60),"",_ask_overwrite)
	overwrite.name="AskCampaignOverwrite"
	take=hud.button(self,Rect2(896,661,280,60),"",_take.bind(on_choice))
	take.name="UseCampaignBook" if mode==Archive.Mode.CHOOSE else "ConfirmCampaignOverwrite"
	ribbon=hud.button(self,Rect2(899,131,275,79),"",_inspect.bind(hud,records,on_reopen))
	ribbon.name="ReviewRibbon"
	ribbon.accessibility_name="调查卷复查与乘车存根"
	unlocked=mode!=Archive.Mode.NEW_ONLY and on_reopen.is_valid() and (records.any(func(r): return r.complete) or Wallet.won(Wallet.read(hud.game.campaign.model.save_path)))
	for button in [back,overwrite,take,ribbon]:
		for state in ["normal","pressed","hover","hover_pressed","disabled","focus"]:
			button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		button.add_theme_color_override("font_color",CREAM)
		for state in ["font_pressed_color","font_hover_color","font_focus_color","font_hover_pressed_color"]:
			button.add_theme_color_override(state,BRASS)
		button.focus_entered.connect(queue_redraw)
		button.focus_exited.connect(queue_redraw)
		button.mouse_entered.connect(queue_redraw)
		button.mouse_exited.connect(queue_redraw)
		button.add_theme_font_override("font",V.BODY)
		button.add_theme_font_size_override("font_size",20)
		button.clip_text=true
	take.add_theme_font_size_override("font_size",21)
	layout()
	get_viewport().size_changed.connect(layout)
	select(suggested)
	if mode==Archive.Mode.CHOOSE and records[index].ready: take.grab_focus.call_deferred()
	else: back.grab_focus.call_deferred()
	var tween=create_tween()
	tween.tween_property(self,"modulate:a",1.,.16).from(.1)

func _inspect(hud,records: Array,on_reopen: Callable):
	if not ribbon.visible or changed or is_instance_valid(folio): return
	var selected=records[index]
	if not selected.complete:
		selected=Archive.latest(records.filter(func(r): return r.complete),hud.game.campaign.model.save_path)
		if not selected.is_empty(): select(records.find(selected))
	folio=load("res://scripts/review_folio.gd").new()
	add_child(folio)
	for item in cards+[take,back,overwrite,ribbon]: item.hide()
	folio.install(hud,records,selected,on_reopen,_return_to_tray)
	queue_redraw()

func _return_to_tray():
	folio.hide()
	folio.queue_free()
	folio=null
	for item in cards+[take,back]: item.show()
	_actions()
	if ribbon.visible: ribbon.grab_focus()
	else: back.grab_focus()

func layout():
	scale.x=minf(1.36,1.6/get_viewport().get_visible_rect().size.aspect())
	position.x=720.*(1.-scale.x)

func select(which: int):
	if changed or which<0 or which>=cards.size() or cards[which].disabled: return
	confirming=false
	index=which
	for i in cards.size():
		cards[i].picked=i==index
		cards[i].refresh()
	_actions()

func _back(on_cancel: Callable):
	if not confirming:
		on_cancel.call()
		return
	confirming=false
	_actions()
	overwrite.grab_focus()

func _ask_overwrite():
	if changed or not overwrite.visible: return
	confirming=true
	_actions()
	# The original click and a repeated Enter both land on Cancel, not Confirm.
	back.grab_focus()

func _take(on_choice: Callable):
	if changed or take.disabled: return
	var r=cards[index].record
	var read=r.used and not _replacing()
	if read and not r.ready: return
	on_choice.call(r,read)

func _replacing() -> bool:
	return cards[index].record.used and (mode==Archive.Mode.NEW_ONLY or confirming)

func _actions():
	var r=cards[index].record
	var split=mode==Archive.Mode.CHOOSE and r.used and not changed
	overwrite.visible=split and not confirming
	overwrite.text="覆盖 %02d 卷…"%r.slot
	back.text="取消覆盖" if confirming else "返回"
	back.size.x=596 if confirming else 280
	take.position.x=896 if split else 580
	take.size.x=280 if split else 596
	take.disabled=changed or (overwrite.visible and not r.ready)
	take.mouse_default_cursor_shape=CURSOR_ARROW if take.disabled else CURSOR_POINTING_HAND
	var replacing=_replacing()
	if changed: take.text="请重新选卷"
	elif confirming: take.text="确认覆盖 %02d 卷"%r.slot
	elif replacing: take.text="覆盖 %02d 卷，开始新调查"%r.slot
	elif not r.used: take.text="启用 %02d 卷，开始新调查"%r.slot
	elif not r.ready: take.text="无法读取"
	elif mode==Archive.Mode.READ_ONLY: take.text="%s  %02d  卷　·　%s"%["用备份继续" if r.backup else "继续",r.slot,r.beat]
	else: take.text=("读取 %02d 卷备份" if r.backup else "读取 %02d 卷")%r.slot
	take.add_theme_color_override("font_color",V.RED if replacing else BRASS)
	ribbon.visible=unlocked and not confirming and not changed
	queue_redraw()

func outdated():
	changed=true
	confirming=false
	for book in cards: book.disabled=true
	_actions()
	back.grab_focus()

func _draw():
	if index<0 or is_instance_valid(folio): return
	var r=cards[index].record
	var warning=_replacing()
	draw_rect(Rect2(214,126,1012,656),Color("00000066"))
	draw_texture_rect(LINING,Rect2(218,119,1004,641),false,Color("afbffa"))
	draw_rect(Rect2(224,125,992,629),Color("bc9c6970"),false,1)
	var title="选择存档"
	if mode==Archive.Mode.READ_ONLY: title="继续调查"
	if mode==Archive.Mode.NEW_ONLY: title="另起一卷"
	if confirming: title="覆盖存档"
	draw_string(V.DISPLAY,Vector2(262,196),title,HORIZONTAL_ALIGNMENT_LEFT,-1,40,CREAM)
	draw_string(V.BODY,Vector2(455,194),"值班档案　/　第 %02d 卷"%r.slot,HORIZONTAL_ALIGNMENT_LEFT,-1,19,BRASS)
	if ribbon.visible:
		var hot=ribbon.has_focus() or ribbon.is_hovered()
		draw_set_transform(Vector2(970,172-5*int(hot)),.047 if hot else -.072)
		draw_texture_rect(JACKET,Rect2(-27,-35,54,70),false)
		draw_set_transform(Vector2.ZERO)
		draw_string(V.DISPLAY,Vector2(1016,186),"调查卷复查",HORIZONTAL_ALIGNMENT_LEFT,-1,29,CREAM if hot else BRASS)
		if hot: draw_line(Vector2(1016,196),Vector2(1163,193),BRASS,2.,true)
	else:
		draw_string(V.INDEX,Vector2(882,189),"07    /    NIGHT  REGISTRY",HORIZONTAL_ALIGNMENT_RIGHT,294,21,BRASS)
	for item in [back,overwrite,take]:
		if not item.visible or item.disabled: continue
		var at=item.position+Vector2(item.size.x*.5,51)
		var hot=item.has_focus() or item.is_hovered()
		var tint=V.RED if item==take and warning else BRASS
		if hot:
			draw_line(at-Vector2(78,1),at+Vector2(86,0),tint,2.,true)
			draw_line(at-Vector2(66,-3),at+Vector2(50,1),Color(tint,.62),1.,true)
	draw_line(Vector2(264,212),Vector2(1176,212),Color("bc9c699d"))
	var detail="空白卷，第一天。"
	if changed: detail="档案已变动或无法读取。请返回后重新选择。"
	elif warning: detail="确定从第一天重新开始？第 %02d 卷的原进度将被替换。"%r.slot
	elif r.backup: detail="原件无法读取。可从这册的备份继续。"
	elif r.complete: detail="已交班。读取重看交班，复查另用一页。"
	elif r.ready: detail="从上次保存的地方继续。"
	elif r.used: detail="这册存档无法读取。可覆盖重开，或选择其他卷。"
	var tint=V.RED if warning or changed or (r.used and not r.ready) else BRASS
	draw_rect(Rect2(264,609,5,25),tint)
	draw_string(V.BODY,Vector2(282,629),detail,HORIZONTAL_ALIGNMENT_LEFT,890,20,tint)
