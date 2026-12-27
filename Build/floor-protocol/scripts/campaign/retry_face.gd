extends "res://scripts/campaign/field_face.gd"
## A lost passenger is not a routine failure. Only the red lever consents
## to a household rollback. Walking, inventory keys and Escape never vote.
const Sign=preload("res://scripts/campaign/rainmark_sign.gd")
const Signs=preload("res://scripts/campaign/wayfinding.gd")
var enamel: Texture2D
var total=-2
var confirmed=0
const Caps=preload("res://scripts/pad_caps.gd")
var mine=false
var vote: Button

func open(owner):
	mount(owner.c,287)
	Caps.watch(queue_redraw)
	name="PlatformVotes"
	enamel=load(Sign.TEX)
	dock.get_child(1).rename_verb("留在这里")
	owner.retry_status=self
	vote=Button.new()
	vote.name="Consent"
	vote.focus_mode=FOCUS_ALL
	vote.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	vote.custom_minimum_size=Vector2(268,52)
	vote.add_theme_font_override("font",Ink.BODY)
	vote.add_theme_font_size_override("font_size",19)
	for state in ["normal","hover","pressed","disabled"]:
		var style=StyleBoxFlat.new()
		style.bg_color=Color("773e36") if state in ["hover","pressed"] else Color("322322") if state=="normal" else Color("242524")
		style.border_color=Ink.RED if state!="disabled" else STEEL
		style.border_width_left=3
		vote.add_theme_stylebox_override(state,style)
	vote.pressed.connect(c.request.bind("five_false_platform","vote",""))
	dock.add_child(vote); dock.move_child(vote,0)
	owner.retry_confirm=vote
	vote.disabled=true

func tally(yes: int,count: int,voted: bool):
	if count==total and yes==confirmed and mine==voted: return
	confirmed=yes; total=count; mine=voted
	accessibility_name="正在同步在线名单" if total<0 else "全员同意才回退，%d / %d。%s"%[confirmed,total,"你已同意" if mine else "你尚未同意"]
	queue_redraw()

func _draw():
	Sign.plate(self,enamel,Rect2(Vector2.ZERO,size))
	draw_rect(Rect2(23,22,52,46),Sign.GOLD)
	word(23,56,"02",33,Color("191a24"),52,HORIZONTAL_ALIGNMENT_CENTER,Ink.INDEX)
	word(91,55,"有人没能走出站台",24,Ink.INK)
	if total<0:
		word(size.x-223,52,"正在同步在线名单…",18,PAPER)
	else:
		# These are anonymous tally lamps, not claims about which peer voted.
		var first=size.x-101.-maxi(0,total-1)*20.
		for i in total:
			var center=Vector2(first+i*20.,35)
			draw_circle(center,8,Color("151419"),true,-1,true)
			draw_circle(center,5.7,MINT if i<confirmed else Color("605252"),true,-1,true)
			if i<confirmed:
				draw_circle(center,10,Color(MINT,.15),true,-1,true)
				draw_circle(center-Vector2(1,1),2,Ink.INK)
		word(size.x-80,43,"%d / %d"%[confirmed,total],22,MINT,56,HORIZONTAL_ALIGNMENT_RIGHT,Ink.INDEX)
		word(size.x-258,68,"已同意  ·  等队友" if mine and confirmed<total else "已同意" if mine else "全员同意才回退",17,MINT if mine else PAPER,234,HORIZONTAL_ALIGNMENT_RIGHT)
	rule(25,84,size.x-50,Color("a28c7e77"))
	var mid=Vector2(size.x*.5,106)
	for i in 2:
		var x=size.x*(.25+i*.5)
		var col=Sign.REV if i==0 else MINT
		var rail=PackedVector2Array([mid,Vector2(mid.x+(i*2-1)*49,135),Vector2(x,135)])
		draw_polyline(rail,Color("110f14"),10,true)
		draw_polyline(rail,col,4,true)
		draw_circle(Vector2(x,135),23,col,true,-1,true)
		draw_circle(Vector2(x,135),19,Color("221e23"),true,-1,true)
		draw_texture_rect(Signs.icon("radio" if i==0 else "parcel"),Rect2(x-13,122,26,26),false,col)
		word(x-144,190,"广播前" if i==0 else "现在",23,col,288,HORIZONTAL_ALIGNMENT_CENTER)
		word(x-144,220,"全队放弃广播后的进度" if i==0 else "幸存者带着物资继续",18,Ink.INK,288,HORIZONTAL_ALIGNMENT_CENTER)
	draw_circle(mid,8,PAPER,true,-1,true)
	draw_circle(mid,4,PEN)
	rule(25,234,size.x-50,Color("a28c7e77"))
	if Caps.active: Caps.glyph(self,Rect2(27,245,24,23),"View·J",PAPER)
	else:
		draw_rect(Rect2(27,245,24,23),Color("ada198"),false,1.)
		word(27,263,"J",17,PAPER,24,HORIZONTAL_ALIGNMENT_CENTER,Ink.INDEX)
	word(60,263,"关闭后可重开",16,Ink.MUTED)
	word(size.x-278,263,"换人需重新投票",16,Ink.MUTED,250,HORIZONTAL_ALIGNMENT_RIGHT)
