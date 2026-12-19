extends Control
## An echo in the glass, not a fourth conversation record. It only exists
## while the handset / receiver is up. Never send, save or award a receipt.
const Ink=preload("res://scripts/registry_skin.gd")
const Avatar=preload("res://scripts/campaign/phone_avatar.gd")
const Film=preload("res://scripts/campaign/five_day_broadcast.gd")
const AUNT="张阿姨 · 通讯录"
const COOL=Color("a3d9d0")
const WARM=Color("ffbc91")
const HEIGHT=122.
const SPAN=4.6
var key=Button.new()
var left=""
var right=""
var fm=false
var age=-1.
var face: Control
var room
var glass=StyleBoxFlat.new()

static func stamps(f: Dictionary) -> Array:
	var thread=f.get("messages",[]).filter(func(item): return item.get("from","")==AUNT)
	if thread.size()!=3: return []
	var times=thread.map(func(item): return str(item.get("time","")))
	return times if times==["11:00","11:01","11:02"] else []

func attach(parent: Control,c,times: Array,receiver=false):
	room=c; fm=receiver
	name="CrossedMinutes"
	mouse_filter=MOUSE_FILTER_IGNORE
	custom_minimum_size=Vector2(270,HEIGHT)
	size_flags_horizontal=SIZE_EXPAND_FILL
	parent.add_child(self)
	left=Film.wire_time(c.public.five_day.codes) if fm else times.front()
	right=Film.correction_time(c.public.five_day.codes) if fm else times.back()
	if fm:
		position=Vector2(119,592); size=Vector2(474,HEIGHT)
	key.name="ClockPair"
	key.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	key.accessibility_name=("有线 "+left+"，正式频道 "+right if fm else "本机 "+left+"，短信 "+right)+"，对时"
	for state in ["normal","hover","pressed","focus","disabled"]:
		key.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	add_child(key)
	key.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	key.offset_top=5; key.offset_bottom=49
	key.draw.connect(dials)
	key.pressed.connect(tune)
	for event in [key.mouse_entered,key.mouse_exited,key.focus_entered,key.focus_exited]:
		event.connect(key.queue_redraw)
	glass.set_corner_radius_all(14)
	visibility_changed.connect(func():
		if not is_visible_in_tree(): quiet())
	set_process(false)

func tune():
	if age>=0.:
		quiet(); return
	if not is_instance_valid(face):
		var contact="npc:"+AUNT if fm else "peer:"+str(room.game.multiplayer.get_unique_id())
		face=Avatar.add(self,room,contact,AUNT if fm else "我",38)
		face.size=face.custom_minimum_size
		face.hide()
	age=0.
	room.game.sound.effect("click",-19,.72)
	set_process(true); key.queue_redraw()

func quiet():
	age=-1.
	set_process(false)
	if is_instance_valid(face): face.hide()
	queue_redraw(); key.queue_redraw()

func _process(dt: float):
	var last=age
	age+=dt
	if age>=SPAN:
		quiet(); return
	if last<.68 and age>=.68:
		if fm and room.targets.has("five_hatch"):
			room.game.sound.spatial("locker_tap",room.targets.five_hatch.global_position,-18)
		else:
			room.game.sound.effect("locker_tap",-20,.84)
	face.position=Vector2(0 if fm else size.x-38,72)
	face.modulate.a=opacity()
	face.visible=face.modulate.a>0.
	queue_redraw(); key.queue_redraw()

func opacity() -> float:
	return smoothstep(.53,.86,age)*(1.-smoothstep(SPAN-.5,SPAN,age))

func dials():
	var hot=key.is_hovered() or key.has_focus()
	var w=key.size.x
	glass.bg_color=Color("323f40dd" if hot or age>=0. else "242e31c9")
	glass.border_color=Color(COOL,.59 if hot else .16)
	glass.set_border_width_all(1)
	key.draw_style_box(glass,Rect2(Vector2.ZERO,key.size))
	for side in 2:
		var a=WARM if (side==0)==fm else COOL
		var start=13. if side==0 else w-105.
		var title=(["有线","调频"] if fm else ["本机","短信"])[side]
		key.draw_string(Ink.BODY,Vector2(start,28),title,HORIZONTAL_ALIGNMENT_LEFT,40,16,a)
		key.draw_string(Ink.INDEX,Vector2(start+40,30),right if side else left,HORIZONTAL_ALIGNMENT_LEFT,58,21,Ink.INK)
	var center=Vector2(w*.5,22)
	# Two tick marks meet as the earlier clock catches the later one.
	var offset=1.-smoothstep(0.,.68,age)
	var bright=COOL if hot or age>=0. else Ink.INK
	for i in [-1.,1.]:
		var line=center+Vector2(i*26,0)
		key.draw_line(line,Vector2(w-118. if i>0 else 118.,22),Color(bright,.34),1,true)
	key.draw_arc(center,13,.15,TAU-.15,32,Color(bright,.65),1.5,true)
	key.draw_line(center,center+Vector2(0,-8),bright,2,true)
	key.draw_line(center,center+Vector2(7,3),bright,2,true)
	key.draw_arc(center,17,-PI*.5,-PI*.5+.16+1.37*offset,18,WARM,2.6,true)
	key.draw_circle(center,2.,bright,true,-1,true)

func _draw():
	if age<.53: return
	var alpha=opacity()
	var x=46. if fm else size.x-192.
	var tone=COOL if fm else WARM
	var tag=("101   ·   "+right if fm else right+"   ·   已送达")
	var width=238. if fm else 146.
	draw_string(Ink.BODY,Vector2(x,71),tag,HORIZONTAL_ALIGNMENT_LEFT if fm else HORIZONTAL_ALIGNMENT_RIGHT,width,15,Color(tone,alpha))
	glass.set_border_width_all(0)
	glass.bg_color=Color(Color("293939") if fm else Color("694b40"),alpha)
	draw_style_box(glass,Rect2(x,78,width,43))
	if age<1.34:
		for i in 3:
			var phase=clampf((age-.6-.14*i)*4.,0.,1.)
			draw_circle(Vector2(x+width*.5+(i-1)*14,99.-sin(phase*PI)*5.),3.,Color(tone,alpha),true,-1,true)
	else:
		var reply="这回，换我进来了。" if fm else "我进来了。"
		draw_string(Ink.BODY,Vector2(x,106),reply,HORIZONTAL_ALIGNMENT_CENTER,width,19,Color(Ink.INK,alpha))
