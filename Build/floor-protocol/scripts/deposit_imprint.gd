extends Control
## Receipt for the host's real file replacement. The in-world watch is not
## a disk timestamp. Other players never claim to have a local copy.
const Ledger=preload("res://scripts/shift_archive.gd")
const Ink=preload("res://scripts/registry_skin.gd")
const Paper=preload("res://assets/fieldwork/waybill.png")
const RED=Color("982c1e")
var book=1
var copy=false
var model
var c
var popup=false
var failed=false
var last_clock=""
var stroke=0.
var press: Tween

func listen(chapter,only_problem=false):
	name="SaveAlarm" if only_problem else "SaveStamp"
	c=chapter
	model=c.model
	popup=only_problem
	mouse_filter=MOUSE_FILTER_IGNORE
	if popup:
		custom_minimum_size=Vector2(220,62)
		set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
		offset_top=35; offset_bottom=97; offset_left=-260; offset_right=-40
	else:
		# A child of Save: the whole row, including the receipt, retries a failure.
		set_anchors_preset(PRESET_CENTER_RIGHT)
		offset_left=-236; offset_right=-18
		offset_top=-21; offset_bottom=21
	model.deposit_changed.connect(accept)
	accept(false)

func accept(changed=true):
	var state=model.deposit
	var slot=Ledger.original(model.save_path)
	book=Ledger.paths(slot).find(slot)+1
	copy=slot!=model.save_path
	var linked=state.get("path","")==model.save_path
	last_clock=state.clock if linked and state.ok else ""
	failed=linked and not state.ok
	accessibility_name=("%02d 复查  " if copy else "%02d 卷  ")%book+("保存失败，"+model.error if failed else "上次保存  "+last_clock if last_clock!="" else "本机存档")
	if not popup:
		tooltip_text=model.error if failed else ""
		get_parent().tooltip_text=tooltip_text
		get_parent().accessibility_description=accessibility_name
	if popup:
		set_process(failed); sync_visibility()
	if press: press.kill()
	stroke=1.
	if changed and is_visible_in_tree():
		press=create_tween()
		press.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		press.tween_method(sign_here,0.,1.,.38).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	queue_redraw()

func sync_visibility():
	visible=failed and c.game.authority and c.active and not c.panel.visible

func _process(_delta):
	if popup: sync_visibility()

func sign_here(value: float):
	stroke=value
	queue_redraw()

func _draw():
	if not popup:
		var tone=Color("ff8972") if failed else Color("bfd6ff")
		var message="保存失败，请重试" if failed else last_clock if last_clock!="" else "尚未保存"
		var signed=not failed and last_clock!=""
		var room=size.x-(28. if signed else 0.)
		draw_string(Ink.BODY,Vector2(0,28),("%02d 复查 · %s" if copy else "%02d 卷   ·   %s")%[book,message],HORIZONTAL_ALIGNMENT_RIGHT,room,19,tone)
		if signed:
			var start=Vector2(size.x-17,21)
			var bend=start+Vector2(6,6)
			draw_line(start,bend,tone,2.,true)
			draw_line(bend,bend+Vector2(10,-14)*stroke,tone,2.,true)
		return
	# Outside the menu only the failure alarm is visible.
	var tint=RED
	var rect=Rect2(Vector2.ZERO,size)
	draw_rect(rect.grow(3),Color("080807b0"))
	draw_texture_rect_region(Paper,rect,Rect2(Vector2.ZERO,Paper.get_size()*Vector2(1.,.65)))
	draw_rect(Rect2(0,0,10,size.y),tint)
	var font=Ink.BODY
	draw_string(font,Vector2(19,25),("%02d 复查" if copy else "%02d 卷")%book,HORIZONTAL_ALIGNMENT_LEFT,-1,18,tint)
	draw_line(Vector2(19,31),Vector2(149,31),Color(tint,.51),1.)
	draw_string(font,Vector2(74,25),"保存失败",HORIZONTAL_ALIGNMENT_LEFT,-1,18,tint)
	draw_string(font,Vector2(19,53),"Esc   查看存档",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("3b3429"))
	var at=Vector2(size.x-34,size.y*.5)
	draw_line(Vector2(160,5),Vector2(160,size.y-5),Color(tint,.6),1.)
	draw_set_transform(at,-.19,Vector2.ONE*(1.+.36*(1.-stroke)))
	draw_circle(Vector2.ZERO,19,tint,false,2.,true)
	draw_line(Vector2(0,-11),Vector2(0,4),tint,4.,true)
	draw_circle(Vector2(0,10),2.5,tint)
