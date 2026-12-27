extends "res://scripts/field_prompt.gd"
## The verb follows the replicated command. The miniature leaf follows the
## actual hinge or runner, including the distance still left to travel.
const Rubber=preload("res://assets/fieldwork/vulcanite.png")
const VERBS={
	"shutter":["升起卷帘","降下卷帘"],
	"overhead":["抬起车库门","放下车库门"],
	"sliding":["拉开移门","合上移门"],
	"hinge":["开门","关门"]
}
var motion=""
var aperture=-1.

var lock_status={}
var mark_at=0.
func seal(data: Dictionary):
	lock_status=data
	motion="sealed"
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	accessibility_name=data.hint
	text=data.hint
	mark_at=ceilf(Ink.BODY.get_string_size(data.door,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x)+55.
	var detail=Ink.BODY.get_string_size(data.reason,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x
	custom_minimum_size=Vector2(mark_at+81.+ceilf(detail),48.)

func draw_seal():
	const Glyphs=preload("res://scripts/action_ui.gd")
	var pulse=minf(1.,absf(shake)*.44)
	var lock_color=Color("ff996d").lerp(Color("fff1cb"),pulse)
	draw_rect(Rect2(Vector2.ZERO,size),Color("0b1015eb"))
	var plate=Rect2(0,0,mark_at,48)
	draw_texture_rect_region(Rubber,plate,Rect2(24,53,plate.size.x*2.,99.),Color(.96,.94,.85,.73))
	draw_rect(plate,Color(lock_color,.076+.16*pulse))
	draw_line(Vector2(0.,.5),Vector2(mark_at,.5),Color(lock_color,.54),1.)
	draw_texture_rect(Glyphs.glyph(&"lock"),Rect2(9+shake,10,27,27),false,lock_color)
	draw_string(Ink.BODY,Vector2(41.,31.),lock_status.door,HORIZONTAL_ALIGNMENT_LEFT,-1,19,Ink.INK)
	for i in 3: draw_circle(Vector2(mark_at+9.+i*6.,24.),1.5,Color(lock_color,.94-i*.2),true,-1,true)
	draw_texture_rect(Glyphs.glyph(lock_status.glyph),Rect2(mark_at+31.,11.,26.,26.),false,LIT)
	draw_string(Ink.BODY,Vector2(mark_at+65.,30.),lock_status.reason,HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color("e6dcc9"))

func watch(leaf: Node3D,open: bool):
	if motion=="sealed": return
	if text=="试门":
		if motion!="bolt":
			motion="bolt"; custom_minimum_size.x+=35.; queue_redraw()
		return
	var kind="iris" if binding=="Q" else str(leaf.get_meta("door_motion","hinge"))
	if kind!="iris" and not VERBS.has(kind): kind="hinge"
	var action="看猫眼" if kind=="iris" else VERBS[kind][int(open)]
	if action!=text or kind!=motion:
		configure(binding,action,primary)
		custom_minimum_size.x+=35.
		motion=kind
		queue_redraw()
	if motion=="iris": return
	var pos=0.
	match motion:
		"sliding","shutter": pos=float(leaf.get_meta("opening",0.))
		"overhead": pos=absf(leaf.rotation.x)/(PI*.5)
		_: pos=absf(leaf.rotation.y)/(PI*.5)
	pos=snappedf(clampf(pos,0.,1.),.025)
	if not is_equal_approx(pos,aperture):
		aperture=pos
		queue_redraw()

var shake=0.:
	set(value):
		shake=value
		queue_redraw()
var turn: Tween
func rattle():
	if turn and turn.is_valid(): turn.kill()
	turn=create_tween()
	for step in [3.,-2.,1.,0.]:
		turn.tween_property(self,"shake",step,.045)

func _draw():
	if motion=="sealed":
		draw_seal()
		return
	var face=Rect2(Vector2.ZERO,size)
	draw_rect(face,Color("080b0ff2"))
	draw_texture_rect_region(Rubber,face,Rect2(22,90,size.x*1.5,69),Color(.66,.68,.73,.56))
	var ink=LIT if primary else Color("dbd8ce")
	var box=Rect2(8,7,33,32)
	if not Pad.draw(self,box,binding,ink,primary):
		draw_rect(box,ink,primary, -1. if primary else 1.)
		draw_string(Ink.BODY,Vector2(8,29),binding,HORIZONTAL_ALIGNMENT_CENTER,33,17,Color("1b1614") if primary else ink)
	draw_string(Ink.BODY,Vector2(84,30),text,HORIZONTAL_ALIGNMENT_LEFT,-1,19,Ink.INK)
	draw_line(Vector2(0,.5),Vector2(size.x,.5),Color(ink,.39),1.)
	draw_set_transform(Vector2(63,23))
	if motion=="bolt":
		draw_set_transform(Vector2(63+shake,23))
		draw_arc(Vector2(0,-4),6.,PI,TAU,20,ink,2.,true)
		for x in [-6,6]: draw_line(Vector2(x,-4),Vector2(x,0),ink,2.)
		draw_rect(Rect2(-9,-2,18,13),ink)
		draw_circle(Vector2(0,3),2.,Color("171414"),true,-1.,true)
		draw_line(Vector2(0,3),Vector2(0,8),Color("171414"),2.)
		return
	if motion=="iris":
		draw_circle(Vector2.ZERO,11.,ink,false,1.5,true)
		draw_circle(Vector2.ZERO,7.5,Color(ink,.42),false,1.,true)
		draw_circle(Vector2.ZERO,5.,Color("83aeab"),true,-1.,true)
		draw_circle(Vector2(0,1),3.,Color("0e1116"),true,-1.,true)
		draw_circle(Vector2(-2,-2),1.6,Color.WHITE,true,-1.,true)
		return
	draw_rect(Rect2(-10,-12,20,24),Color(ink,.11+.34*aperture))
	draw_polyline(PackedVector2Array([Vector2(-10,12),Vector2(-10,-12),Vector2(10,-12),Vector2(10,12)]),ink,1.6,true)
	draw_line(Vector2(-13,12),Vector2(13,12),ink,1.,true)
	if motion in ["shutter","overhead"]:
		var hem=roundf(10.-aperture*20.)
		draw_rect(Rect2(-8,-10,16,hem+10),Color("332e2b"))
		for row in range(-9,int(hem),4):
			draw_line(Vector2(-8,row),Vector2(8,row),Color(ink,.76),1.5,true)
		draw_line(Vector2(-8,hem),Vector2(8,hem),ink,2.,true)
	else:
		var rim=8.-(13. if motion=="sliding" else 14.)*aperture
		var tip=0. if motion=="sliding" else 3.*aperture
		var panel=PackedVector2Array([Vector2(-8,-10),Vector2(rim,-10-tip),Vector2(rim,10+tip),Vector2(-8,10)])
		draw_colored_polygon(panel,Color("342e2b"))
		draw_polyline(PackedVector2Array([panel[0],panel[1],panel[2],panel[3]]),ink,1.5,true)
		draw_circle(Vector2(maxf(-7,rim-3),1),1.5,ink,true,-1.,true)
