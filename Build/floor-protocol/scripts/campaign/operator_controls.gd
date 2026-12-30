extends RefCounted
const Ink=preload("res://scripts/registry_skin.gd")
const PRINT=preload("res://assets/fieldwork/shift_prints.png")
const MINT=Color("a8d4ff")
const AMBER=Color("ffcd8c")
const QUIET=Color("b1bfde")
const INK=Color("f4edde")
const DEEP=Color("0e1326")
const BODY=Ink.BODY
const DIGIT=Ink.INDEX
const STRIPS=[Color("ffc58a"),Color("90c9ff")]

static func crop(frame: int) -> AtlasTexture:
	var photo=AtlasTexture.new()
	photo.atlas=PRINT
	var cell=Vector2(PRINT.get_size())/Vector2(3,2)
	photo.region=Rect2(Vector2(frame%3,frame/3)*cell+Vector2.ONE*2,cell-Vector2.ONE*4)
	photo.filter_clip=true
	return photo

static func label(parent: Control,caption: String,px: int,ink=INK,font: Font=BODY) -> Label:
	var node=Label.new()
	node.text=caption; node.mouse_filter=Control.MOUSE_FILTER_IGNORE
	Ink.type(node,font,px,ink)
	node.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	node.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(node)
	return node

static func clear(b: Button):
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.focus_mode=Control.FOCUS_ALL
	var empty=StyleBoxEmpty.new()
	for state in ["normal","hover","focus","pressed","disabled","hover_pressed"]: b.add_theme_stylebox_override(state,empty)

class Counter extends Control:
	var count=1
	func _ready(): mouse_filter=MOUSE_FILTER_IGNORE
	func _draw():
		var y=size.y*.5
		for i in 9:
			var h=[4,7,9,6,13,10,3,8,6][i]
			draw_line(Vector2(4+i*4,y-h),Vector2(4+i*4,y+h),MINT,2)
		draw_circle(Vector2(61,y),13,Color("864537"),true,-1,true)
		draw_string(DIGIT,Vector2(49,y+6),str(count),HORIZONTAL_ALIGNMENT_CENTER,24,16,INK)

class Roll extends Button:
	var photo: Texture2D
	var title: String
	var state: String
	var current=false
	var filled=false
	var number: String
	func _ready():
		accessibility_name=number+"  "+title+"  "+state
	func _draw():
		var lit=current or has_focus() or is_hovered()
		var y=size.y*.5
		var w=clampf(size.y-16,42,69)
		if lit:
			draw_arc(Vector2(12+w*.5,y),w*.62,PI*.62,PI*1.38,24,AMBER if current else QUIET,3.,true)
			draw_line(Vector2(w+24,size.y-5),Vector2(size.x-12,size.y-10),AMBER if current else QUIET,1.4,true)
		draw_texture_rect(photo,Rect2(12,y-w*.5,w,w),false,Color.WHITE if lit else Color(.81,.82,.82))
		draw_rect(Rect2(12,y-w*.5,w,w),Color(AMBER,.46 if current else .15),false,1.)
		var x=w+24
		draw_string(DIGIT,Vector2(x,y-4),number,HORIZONTAL_ALIGNMENT_LEFT,-1,17,AMBER if current else QUIET)
		draw_string(BODY,Vector2(x+33,y-4),state,HORIZONTAL_ALIGNMENT_LEFT,-1,15,MINT if filled else QUIET)
		draw_string(BODY,Vector2(x,y+22),title,HORIZONTAL_ALIGNMENT_LEFT,-1,18,INK)
		if not lit: draw_line(Vector2(12,size.y),Vector2(size.x-12,size.y),Color("373d40"))

class Cut extends Button:
	var tag=""
	var cue=""
	var marks=PackedFloat32Array()
	var time=0.
	var total=0.
	var playing=false
	var aimed=false
	var tint=AMBER
	var message: Label
	var key=""
	func _ready():
		accessibility_name="试听 "+tag+"  "+cue
		message.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		message.offset_left=82; message.offset_right=-17
		message.offset_top=28; message.offset_bottom=-5
	func _draw():
		var over=is_hovered() or has_focus()
		draw_line(Vector2(78,1),Vector2(size.x-9,1),Color(tint,.72 if aimed else .4 if over else .22),1.,true)
		var y=size.y*.5
		var center=Vector2(41,y)
		var f=clampf(time/maxf(total,.01),0.,1.)
		draw_circle(center,23,tint if aimed else DEEP,true,-1,true)
		if playing:
			for i in [-1,1]: draw_rect(Rect2(center+Vector2(i*4-2,-8),Vector2(4,16)),DEEP)
		else:
			draw_colored_polygon([center+Vector2(-5,-9),center+Vector2(10,0),center+Vector2(-5,9)],DEEP if aimed else tint)
		draw_arc(center,25,-PI*.5,TAU*f-PI*.5,36,tint,2.,true)
		draw_string(BODY,Vector2(82,29),tag,HORIZONTAL_ALIGNMENT_LEFT,-1,17,tint)
		var left=146 if tag.length()<5 else 205
		if tag in ["A 轨","B 轨"]:
			var box=Rect2(132,11,23,22)
			draw_circle(box.get_center(),12,Color(tint,.48),false,1.,true)
			draw_string(DIGIT,Vector2(132,29),"1" if tag=="A 轨" else "2",HORIZONTAL_ALIGNMENT_CENTER,23,16,tint)
			left=174
		var right=size.x-78
		if right>left and marks.size()>1:
			var count=mini(marks.size(),int((right-left)*.25))
			for i in count:
				var a=marks[i*marks.size()/count]
				var height=1.6+14.*a
				var x=left+i*(right-left)/count
				draw_line(Vector2(x,22-height),Vector2(x,22+height),Color(tint,1. if i<f*count else .56 if aimed or over else .33),2.)
		if total>0:
			var clock=ceili(maxf(0.,total-time)) if playing else ceili(total)
			draw_string(DIGIT,Vector2(right+11,29),"%02d:%02d"%[clock/60,clock%60],HORIZONTAL_ALIGNMENT_LEFT,-1,17,tint)
		if aimed or over: draw_arc(center,31,-1.2,3.7,48,Color(tint,.9 if aimed else .53),2.,true)
		if aimed: draw_rect(Rect2(0,0,4,size.y),tint)
