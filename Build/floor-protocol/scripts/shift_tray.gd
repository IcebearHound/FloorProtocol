extends Control
## A new shift only borrows a blank book after explicit confirmation.
## Reading the plates never changes the campaign or the active save path.
const V=preload("res://scripts/registry_skin.gd")
const Archive=preload("res://scripts/shift_archive.gd")
const PAPER=preload("res://assets/fieldwork/waybill.png")
const PRINTS=preload("res://assets/fieldwork/shift_prints.png")
const LINING=preload("res://assets/fieldwork/blue_stock.png")
const DARK=Color("33291f")
const BROWN=Color("685139")
const GREEN=Color("145047")
const SEAL=Color("962e20")
const BRASS=Color("ffce8c")
const CREAM=Color("f7ebce")
const W=280.
const H=326.
const CARD=Vector2(W,H)
var cards=[]
var index=-1
var resume=false
var take: Button
var back: Button
var changed=false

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
		var tab=GREEN if record.ready else SEAL if record.used else BROWN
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

func install(hud,records: Array,reopen: bool,on_cancel: Callable,on_choice: Callable):
	name="ShiftTray"
	size=Vector2(1440,900)
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter=MOUSE_FILTER_STOP
	resume=reopen
	var latest=Archive.latest(records,hud.game.campaign.model.save_path)
	var suggested=records.find_custom(func(r):return not r.used) if not resume else -1
	if suggested<0: suggested=maxi(0,records.find(latest))
	for i in records.size():
		var book=Jacket.new()
		book.name="Book%d"%(i+1)
		book.position=Vector2(264+316*i,254)
		book.record=records[i]
		book.disabled=resume and not book.record.ready
		book.focus_mode=Control.FOCUS_NONE if book.disabled else Control.FOCUS_ALL
		book.mouse_default_cursor_shape=Control.CURSOR_ARROW if book.disabled else Control.CURSOR_POINTING_HAND
		book.accessibility_name="第 %d 卷　"%book.record.slot+(book.record.chapter+" "+book.record.beat if book.record.ready else "无法读取" if book.record.used else "空白卷")
		book.pressed.connect(select.bind(i))
		add_child(book); cards.append(book)
	back=hud.button(self,Rect2(264,661,280,60),"返回" if resume else "保留原卷，返回",on_cancel)
	back.name="CancelCampaignOverwrite"
	take=hud.button(self,Rect2(580,661,596,60),"",func(): on_choice.call(cards[index].record))
	take.name="ConfirmCampaignOverwrite"
	back.add_theme_font_override("font",V.BODY)
	back.add_theme_font_size_override("font_size",20)
	take.add_theme_font_override("font",V.BODY)
	take.add_theme_font_size_override("font_size",21)
	layout()
	get_viewport().size_changed.connect(layout)
	select(suggested)
	back.grab_focus.call_deferred()
	var tween=create_tween()
	tween.tween_property(self,"modulate:a",1.,.16).from(.1)

func layout():
	scale.x=minf(1.36,1.6/get_viewport().get_visible_rect().size.aspect())
	position.x=720.*(1.-scale.x)

func select(which: int):
	if changed or which<0 or which>=cards.size() or cards[which].disabled: return
	index=which
	for i in cards.size():
		cards[i].picked=i==index
		cards[i].refresh()
	var r=cards[index].record
	var word=("用备份继续" if r.backup else "继续") if resume else "覆盖" if r.used else "启用"
	take.text="%s  %02d  卷"%[word,r.slot]+("，开始新调查" if not resume else "　·　"+r.beat)
	var ink=SEAL if not resume and r.used else GREEN
	for state in ["normal","pressed","hover","hover_pressed"]:
		var box=StyleBoxFlat.new()
		box.bg_color=ink if state=="normal" else ink.lightened(.16)
		box.border_color=CREAM.darkened(.35)
		box.set_border_width_all(1)
		take.add_theme_stylebox_override(state,box)
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:
		take.add_theme_color_override(state,CREAM)
	var border=StyleBoxFlat.new()
	border.draw_center=false; border.border_color=BRASS; border.set_border_width_all(3)
	take.add_theme_stylebox_override("focus",border)
	queue_redraw()

func outdated():
	changed=true
	take.disabled=true
	take.text="请重新选卷"
	for book in cards: book.disabled=true
	back.grab_focus()
	queue_redraw()

func _draw():
	if index<0: return
	var r=cards[index].record
	var warning=not resume and r.used
	draw_rect(Rect2(214,126,1012,656),Color("00000066"))
	draw_texture_rect(LINING,Rect2(218,119,1004,641),false,Color("808684"))
	draw_rect(Rect2(224,125,992,629),Color("bc9c6970"),false,1)
	draw_string(V.DISPLAY,Vector2(262,196),"继续调查" if resume else "另起一卷",HORIZONTAL_ALIGNMENT_LEFT,-1,40,CREAM)
	draw_string(V.BODY,Vector2(455,194),"选一册值班档案",HORIZONTAL_ALIGNMENT_LEFT,-1,19,BRASS)
	draw_string(V.INDEX,Vector2(882,189),"07    /    NIGHT  REGISTRY",HORIZONTAL_ALIGNMENT_RIGHT,294,21,BRASS)
	draw_line(Vector2(264,212),Vector2(1176,212),Color("bc9c699d"))
	var detail="从上次保存的地方继续。" if resume else "原卷保留。新调查会写进这册空白卷。"
	if resume and r.backup: detail="原件无法读取。将从这册的备份继续。"
	if warning: detail="第 %02d 卷已有存档。开始后，原进度将被替换。"%r.slot
	if changed: detail="档案已变动或无法读取。请返回后重新选择。"
	var tint=V.RED if warning or changed else BRASS
	draw_rect(Rect2(264,609,5,25),tint)
	draw_string(V.BODY,Vector2(282,629),detail,HORIZONTAL_ALIGNMENT_LEFT,890,20,tint)
