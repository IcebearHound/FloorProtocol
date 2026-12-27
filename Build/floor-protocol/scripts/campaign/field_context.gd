extends Control
## A status is not a shortcut. Keep its full text, even on the second line
## of an action or when a condition is too long for a single keycap.
const Ink=preload("res://scripts/registry_skin.gd")
const Prompt=preload("res://scripts/field_prompt.gd")
const Pad=preload("res://scripts/pad_caps.gd")
var text=""
var binding=""
var copy=TextParagraph.new()
var inset=0.
var urgent=false
var available=0.

func configure(words: String,limit: float,key: String=""):
	text=words; binding=key
	mouse_filter=Control.MOUSE_FILTER_IGNORE; focus_mode=Control.FOCUS_NONE
	available=limit
	urgent=["缺少","受伤","警报","断电","无法","已锁","不足"].any(func(token):return token in words)
	copy.add_string(words,Ink.BODY,18)
	if not binding.is_empty(): Pad.watch(refresh_caps)
	refresh_caps()

func refresh_caps():
	accessibility_name=(Pad.label(binding)+" "+text).strip_edges()
	inset=42. if binding.is_empty() else Prompt.key_width(binding)+26.
	copy.break_flags=TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE
	copy.width=available-inset-15.
	custom_minimum_size=Vector2(ceilf(copy.get_size().x)+inset+15.,maxf(46.,ceilf(copy.get_size().y)+16.))
	queue_redraw()

func _draw():
	var tint=Ink.RED if urgent else Ink.WARM
	var bounds=Rect2(Vector2.ZERO,size)
	draw_rect(bounds,Color("0b1015ec"))
	draw_rect(Rect2(0,0,2,size.y),Color(tint,.8))
	var center=Vector2(22,size.y*.5)
	if not binding.is_empty():
		var key=Rect2(10,center.y-15,inset-24,30)
		if not Prompt.pad_key(self,key,binding,tint,true):
			draw_rect(key,tint)
			draw_string(Ink.BODY,key.position+Vector2(0,21),binding,HORIZONTAL_ALIGNMENT_CENTER,key.size.x,16,Ink.BASE)
	else:
		draw_arc(center,9,0,TAU,32,tint,1.6,true)
		var sign=-1 if urgent else 1
		draw_circle(center-Vector2(0,sign*4),1.4,tint,true,-1,true)
		draw_line(center-Vector2(0,sign),center+Vector2(0,sign*5),tint,2.2,true)
	copy.draw(get_canvas_item(),Vector2(inset,roundf((size.y-copy.get_size().y)*.5)),Ink.INK if not binding.is_empty() else Color("ded8cc"))
