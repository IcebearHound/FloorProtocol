extends Control
## A local recording, below the field HUD. Its glass never captures the pointer.
signal watching
const Ink=preload("res://scripts/registry_skin.gd")
const Field=preload("res://scripts/campaign/field_ink.gd")
const Caps=preload("res://scripts/pad_caps.gd")
const PAD=7.
const BAR=41.
const LIGHT=Color("e1eee6")
const METAL=Color("252c2c")
const EDGE=Color("5a6360")
const AMBER=Color("ffcd8d")
var image: TextureRect
var stamp: Label
var travel=0.
var held=false
var keyboard=false
var mouse=false

func mount(tape: Texture2D,optics: ShaderMaterial):
	name="LandingMonitor"
	Caps.watch(queue_redraw)
	process_mode=Node.PROCESS_MODE_ALWAYS
	mouse_filter=MOUSE_FILTER_IGNORE
	modulate.a=0
	image=TextureRect.new()
	image.mouse_filter=MOUSE_FILTER_IGNORE
	image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	image.position=Vector2(PAD,PAD)
	image.material=optics; image.texture=tape
	add_child(image)
	var channel=caption("CAM  01",18)
	channel.position=Vector2(PAD+15,PAD+8)
	stamp=caption("",21)
	stamp.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	stamp.size.x=108
	advance(0,0,-1,false,false,false)

func _process(_delta):
	watching.emit()

func caption(copy: String,px: int) -> Label:
	var label=Label.new()
	Ink.type(label,Ink.INDEX,px,LIGHT)
	label.add_theme_color_override("font_shadow_color",Color("070c0c"))
	label.add_theme_constant_override("shadow_offset_x",1)
	label.add_theme_constant_override("shadow_offset_y",2)
	label.mouse_filter=MOUSE_FILTER_IGNORE
	label.text=copy
	add_child(label)
	return label

func advance(delta: float,clock: float,age: float,closeup: bool,key_hold: bool,side_hold: bool):
	if keyboard!=key_hold or mouse!=side_hold:
		keyboard=key_hold; mouse=side_hold
		held=keyboard or mouse
		queue_redraw()
	travel=move_toward(travel,1. if held else 0.,delta/.17)
	var zoom=smoothstep(0.,1.,travel)
	var canvas=get_viewport_rect().size
	var margin=Vector2(42,28)
	# Anchor the same upper corner in both positions. The center ray, tool
	# and subtitles stay clear even at maximum magnification.
	var max_height=canvas.y*.5-margin.y-BAR-PAD-14
	var width=minf(canvas.x*.45,max_height*16./9.)
	var aperture=roundf(lerpf(minf(canvas.x*.326,width*.75),width,zoom))
	var extent=Vector2(aperture,roundf(aperture*9./16.))
	if image.size!=extent:
		image.size=extent
		size=extent+Vector2(PAD*2,PAD+BAR)
		stamp.position=Vector2(size.x-PAD-15-stamp.size.x,PAD+6)
		queue_redraw()
	position=Vector2(canvas.x-margin.x-size.x,margin.y)
	# The tape cuts to the original face. Only after the time jump does
	# the framing push down to the lever and two shadows on the mat.
	var frame=Vector3(.399,.555,.743).lerp(Vector3(.337,.563,.653),zoom)
	if closeup: frame=Vector3(.50,.5,.985)
	elif age>=0.:
		var detail=Vector3(.282,.64,.512).lerp(Vector3(.278,.65,.433),zoom)
		frame=frame.lerp(detail,smoothstep(.44,1.03,age))
	image.material.set_shader_parameter("framing",frame)
	stamp.text="23:17:%02d"%int(24+clock) if age<0. else "23:21:%02d"%int(13+age)
	stamp.modulate=Color("ffc07d") if age>=0. and age<.74 else Color.WHITE

func keycap(x: float,legend: String,pressed: bool):
	var at=Vector2(x,size.y-BAR+8)
	var key=Rect2(at,Vector2(36,24))
	draw_rect(key.grow(1.),Color("090e0f"))
	draw_rect(key,AMBER if pressed else EDGE)
	draw_rect(key.grow(-1.),Color("eeb776") if pressed else METAL)
	draw_line(key.end-Vector2(key.size.x,0),key.end,Color("080d0e"),2)
	var side=legend=="侧键"
	draw_string(Ink.BODY if side else Ink.INDEX,at+Vector2(0,18),legend,HORIZONTAL_ALIGNMENT_CENTER,36,14 if side else 16,METAL if pressed else LIGHT)

func _draw():
	var housing=Rect2(Vector2.ZERO,size)
	Field.shade(self,housing)
	draw_rect(housing,Color("0b1011"))
	draw_rect(housing.grow(-1.),EDGE)
	draw_rect(housing.grow(-2.),METAL)
	draw_line(Vector2(3,2),Vector2(size.x-3,2),Color("808783"))
	draw_rect(Rect2(image.position,image.size).grow(3.),Color("090d0d"))
	var y=size.y-20
	draw_circle(Vector2(19,y),5.,Color("111615"))
	draw_circle(Vector2(19,y),3.,AMBER)
	draw_string(Ink.BODY,Vector2(33,y+6),"昨夜  /  101 门前",HORIZONTAL_ALIGNMENT_LEFT,-1,16,LIGHT)
	for x in range(162,int(size.x-286),5):
		draw_line(Vector2(x,y-6),Vector2(x,y+6),Color("0c1314"),2)
		draw_line(Vector2(x+1,y-6),Vector2(x+1,y+6),Color("424a48"))
	if Caps.active:
		Caps.glyph(self,Rect2(size.x-228,y-15,31,30),"LT",AMBER if held else LIGHT,held)
	else:
		keycap(size.x-274,"M",keyboard)
		keycap(size.x-230,"侧键",mouse)
	draw_string(Ink.BODY,Vector2(size.x-185,y+6),"松开缩回" if held else "按住放大",HORIZONTAL_ALIGNMENT_LEFT,-1,16,AMBER if held else LIGHT)
	if not Caps.draw(self,Rect2(size.x-95,y-14,35,28),"Esc",LIGHT): keycap(size.x-96,"Esc",false)
	draw_string(Ink.BODY,Vector2(size.x-51,y+6),"关闭",HORIZONTAL_ALIGNMENT_LEFT,-1,16,LIGHT)
