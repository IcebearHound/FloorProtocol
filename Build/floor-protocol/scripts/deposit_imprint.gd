extends Control
## Receipt for the host's real file replacement. The in-world watch is not
## a disk timestamp. Other players never claim to have a local copy.
const Ledger=preload("res://scripts/shift_archive.gd")
const Ink=preload("res://scripts/registry_skin.gd")
const Paper=preload("res://assets/fieldwork/waybill.png")
const BLUE=Color("13504b")
const RED=Color("982c1e")
var book=1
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
	size_flags_vertical=SIZE_SHRINK_CENTER
	custom_minimum_size=Vector2(220,62)
	if popup:
		set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
		offset_top=35; offset_bottom=97; offset_left=-260; offset_right=-40
	model.deposit_changed.connect(accept)
	accept(false)

func accept(changed=true):
	var state=model.deposit
	book=Ledger.paths(model.save_path).find(model.save_path)+1
	var linked=state.get("path","")==model.save_path
	last_clock=state.clock if linked and state.ok else ""
	failed=linked and not state.ok
	accessibility_name="%02d 卷  "%book+("保存失败，检查磁盘后重试" if failed else "上次保存  "+last_clock if last_clock!="" else "本机存档")
	if not popup:
		tooltip_text=model.error if failed else ""
		mouse_filter=MOUSE_FILTER_PASS if failed else MOUSE_FILTER_IGNORE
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
	var tint=RED if failed else BLUE
	var rect=Rect2(Vector2.ZERO,size)
	draw_rect(rect.grow(3),Color("080807b0"))
	draw_texture_rect_region(Paper,rect,Rect2(Vector2.ZERO,Paper.get_size()*Vector2(1.,.65)))
	draw_rect(Rect2(0,0,10,size.y),tint)
	var font=Ink.BODY
	draw_string(font,Vector2(19,25),"%02d 卷"%book,HORIZONTAL_ALIGNMENT_LEFT,-1,18,tint)
	draw_line(Vector2(19,31),Vector2(149,31),Color(tint,.51),1.)
	var description="保存失败" if failed else "最近保存" if last_clock!="" else "本机存档"
	draw_string(font,Vector2(74,25),description,HORIZONTAL_ALIGNMENT_LEFT,-1,18,tint)
	var next="Esc   查看存档" if popup else "检查磁盘后重试"
	if not failed: next="本机  "+last_clock if last_clock!="" else "还没有写入"
	draw_string(font,Vector2(19,53),next,HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("3b3429"))
	var at=Vector2(size.x-34,size.y*.5)
	draw_line(Vector2(160,5),Vector2(160,size.y-5),Color(tint,.6),1.)
	draw_set_transform(at,-.19,Vector2.ONE*(1.+.36*(1.-stroke)))
	if failed:
		draw_circle(Vector2.ZERO,19,tint,false,2.,true)
		draw_line(Vector2(0,-11),Vector2(0,4),tint,4.,true)
		draw_circle(Vector2(0,10),2.5,tint)
	elif last_clock!="":
		draw_circle(Vector2.ZERO,19,tint,false,2.,true)
		draw_circle(Vector2.ZERO,16,tint,false,.9,true)
		draw_polyline(PackedVector2Array([Vector2(-11,-2),Vector2(-3,9),Vector2(12,-8)]),tint,3.,true)
	else:
		draw_line(Vector2(-9,0),Vector2(9,0),tint,2.)
