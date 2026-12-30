extends Control
## One shared line in the paper register, one admission task per person.
const KEY="operator_roll"
const ACTION="operator_strike"
const RESIDENT="passenger"
const Broadcast=preload("res://scripts/campaign/five_day_broadcast.gd")
const Band=preload("res://scripts/campaign/replacement.gd")
const Type=preload("res://scripts/registry_skin.gd")
const Serif=preload("res://assets/fonts/汇文明朝体.otf")
const Pad=preload("res://scripts/pad_caps.gd")
const DESK="res://assets/backline/relief_desk.png"
const PASS="res://assets/backline/lineman.png"
const INK=Color("322133")
const BLUE=Color("183858")
const RED=Color("94271d")
const SHEET=Vector2(1200,714)
const CLIP=Vector2(315,284)
const PASS_RECT=Rect2(-181,-121,362,242)
const ROWS=[RESIDENT,"operator","intake"]
var c
var desk: Texture2D
var badge: Texture2D
var start=""
var correction=""
var resident=""
var serial=""
var focus=1
var turn=0.
var reverse=false
var wrong=-1
var stroke=-1.
var submitted=false
var wait=0.

static func pending(data: Dictionary) -> bool:
	var proof=data.get("evidence",{})
	return data.get("stage")=="intake" and proof.has("line_brake") and not proof.has("line_receipt") and not proof.has("line_verified") and not preload("res://scripts/campaign/night_line.gd").routing(data.get("five_day",{})).is_empty()

static func strike(safe,id: int,value: String,station: String):
	var chapter=safe.c
	if not chapter.game.authority or not safe.enabled() or station!="register" or value!=RESIDENT: return
	if not pending(chapter.model.data) or not safe.operable(id,station) or safe.work.has(id): return
	if safe.profile(id).get("register",true) or chapter.Household.carrying(chapter.model.data,id): return
	if safe.work.values().any(func(task): return task.station==station): return
	chapter.model.fact("line_verified","接待台 · 交班簿","划掉住户联上那个夏禾。检修道响了三声，工牌从门底下递了出来。")
	# Walking away can interrupt admission, not undo the shared strike.
	safe.perform(id,"safe07","register",station)

func install(chapter):
	c=chapter
	name="OperatorRoll"
	custom_minimum_size=SHEET
	size=SHEET
	c.panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	c.panel.size=SHEET+Vector2(52,40)
	c.panel.position=(c.panel.get_parent().size-c.panel.size)*.5
	mouse_filter=MOUSE_FILTER_STOP
	desk=load(DESK); badge=load(PASS)
	var card=Band.public_card(c.public)
	resident=card.name; serial=card.serial
	start=Broadcast.wire_time(c.public.five_day.codes)
	correction=Broadcast.correction_time(c.public.five_day.codes)
	c.panel_body.add_child(self)
	c.game.sound.effect("cloth",-21,.87)

func _process(delta: float):
	if not is_visible_in_tree() or c.modal_key!=KEY: return
	if not pending(c.public):
		c.close_panel()
		return
	var target=1. if reverse else 0.
	if turn!=target:
		turn=move_toward(turn,target,delta*3.8)
		queue_redraw()
	if stroke<0.: return
	if not submitted:
		stroke=minf(1.,stroke+delta*2.6)
		queue_redraw()
		if stroke==1.:
			submitted=true
			c.request(ACTION,RESIDENT,"register")
	else:
		wait+=delta
		if wait>=2.5: c.close_panel()

func flip():
	if stroke>=0.: return
	reverse=not reverse
	c.game.sound.effect("cloth",-19,1.1)

func mark(row: int):
	if stroke>=0. or not pending(c.public): return
	focus=row
	wrong=-1
	if ROWS[row]==RESIDENT:
		c.game.sound.effect("work",-23,1.2)
		stroke=0.
	else:
		wrong=row
		if not reverse: flip()
		else: c.game.sound.effect("switch",-25,.86)
	queue_redraw()

func key_input(event: InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed or event.echo: return false
	var code=event.physical_keycode if event.physical_keycode else event.keycode
	match code:
		KEY_1,KEY_2,KEY_3: mark(code-KEY_1)
		KEY_UP,KEY_W: focus=posmod(focus-1,3)
		KEY_DOWN,KEY_S: focus=posmod(focus+1,3)
		KEY_Q,KEY_TAB: flip()
		KEY_ENTER,KEY_KP_ENTER,KEY_E,KEY_SPACE: mark(focus)
		_: return false
	queue_redraw()
	return true

func _gui_input(event: InputEvent):
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
		accept_event(); c.close_panel(); return
	var left=event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT
	if not left and not event is InputEventMouseMotion: return
	var point=event.position
	var over=PASS_RECT.has_point((point-CLIP).rotated(.091)) or Rect2(188,411,253,46).has_point(point)
	var exit_page=Rect2(12,636,148,76).has_point(point)
	var row=-1
	if Rect2(543,200,450,264).has_point(point): row=floori((point.y-200)/88.)
	mouse_default_cursor_shape=CURSOR_POINTING_HAND if over or exit_page or row>=0 else CURSOR_ARROW
	if row>=0 and row!=focus:
		focus=row
		queue_redraw()
	if not left: return
	accept_event()
	if row>=0: mark(row)
	elif over: flip()
	elif exit_page: c.close_panel()

func ink(at: Vector2,words: String,pt: int,tint: Color=INK,face: Font=Serif):
	draw_string(face,at,words,HORIZONTAL_ALIGNMENT_LEFT,-1.,pt,tint)

func _draw():
	if desk==null or badge==null: return
	draw_texture_rect(desk,Rect2(Vector2.ZERO,SHEET),false)
	# The page spans x=520..1016. All letterpress is live type.
	ink(Vector2(557,118),"夜 班 交 接",39)
	ink(Vector2(856,115),"槐荫  /  07",21,BLUE)
	draw_line(Vector2(554,140),Vector2(982,140),RED,2.3,true)
	draw_line(Vector2(554,145),Vector2(982,145),RED,1.,true)
	ink(Vector2(616,182),"时刻",19)
	ink(Vector2(742,182),"姓名",19)
	ink(Vector2(862,182),"存根",19)
	var rows=[[start,"夏禾","住户  13"],[correction,"夏禾","检修  04"],["待核",resident,serial]]
	for i in 3:
		var y=244.+88.*i
		draw_line(Vector2(556,y-44),Vector2(980,y-44),Color("70453e99"),1.,true)
		if focus==i and stroke<0.:
			draw_polyline(PackedVector2Array([Vector2(554,y+2),Vector2(563,y),Vector2(555,y-4)]),RED,2.,true)
			draw_line(Vector2(727,y+23),Vector2(813,y+20),RED,2.,true)
		ink(Vector2(572,y+8),str(i+1),20,RED,Type.INDEX)
		ink(Vector2(609,y+10),rows[i][0],26,BLUE,Serif if i==2 else Type.INDEX)
		var who=str(rows[i][1])
		if who.length()>4: who=who.left(3)+"…"
		ink(Vector2(725,y+11),who,30 if who.length()<=3 else 23,BLUE,Type.BODY if i==2 else Serif)
		ink(Vector2(855,y+9),rows[i][2],23)
	draw_line(Vector2(555,464),Vector2(982,464),RED,1.2,true)
	if stroke>=0.:
		var last=Vector2(570,250).lerp(Vector2(966,234),stroke)
		draw_line(Vector2(570,250),last,RED,3.1,true)
		draw_line(Vector2(570,253),last+Vector2(0,1),Color("a72c2070"),1.2,true)
		ink(Vector2(571,529),"请开检修道。",28,RED)
	else:
		var note="「替我把名字划掉。」"
		if wrong==1: note="工 04 还压着下层制动。"
		if wrong==2: note="这张腕带还没签。"
		ink(Vector2(560,529),note,26,RED)
		ink(Vector2(567,603),"↑ ↓   选一行       "+Pad.label("E")+"   划掉",19,BLUE,Type.BODY)
	draw_pass()
	ink(Vector2(238,443),Pad.label("Q")+"   翻工牌",20,INK,Type.BODY)
	ink(Vector2(31,678),Pad.label("Esc")+"   合上",19,Color("ffe0a9"),Type.BODY)

func draw_pass():
	var scale_x=maxf(.02,absf(cos(PI*turn)))
	draw_set_transform(CLIP+Vector2(7,9),-.091,Vector2(scale_x,1.))
	draw_texture_rect(badge,PASS_RECT,false,Color("200c1685"))
	draw_set_transform(CLIP,-.091,Vector2(scale_x,1.))
	draw_texture_rect(badge,PASS_RECT,false)
	if turn<.5:
		ink(Vector2(-19,-39),"槐荫应急通信",22,BLUE)
		ink(Vector2(-20,6),"夏  禾",33)
		ink(Vector2(-18,43),"工 04  /  接线",21,BLUE)
		ink(Vector2(-18,79),"职工通道",19,RED)
	else:
		draw_texture_rect_region(desk,Rect2(-161,-70,318,163),Rect2(801,287,449,244))
		ink(Vector2(-147,-37),"医院分机     总机房     闸下",21)
		draw_polyline(PackedVector2Array([Vector2(-109,-22),Vector2(115,-22),Vector2(115,10),Vector2(-98,10)]),BLUE,2.,true)
		for pos in [Vector2(-109,-22),Vector2(6,-22),Vector2(115,-22),Vector2(-98,10)]:
			draw_circle(pos,5,RED)
		ink(Vector2(-148,44),"检修道   →   接待台后门",21,BLUE)
		ink(Vector2(-146,78),"工牌上车，不领住户号。",20,RED)
	draw_set_transform(Vector2.ZERO)
