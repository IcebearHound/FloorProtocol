extends Control
## A-02. The same luminous dial on the wall and in the bedside view.
## The needle follows shared time. Opening the eyes never spends a second.
const Ink=preload("res://scripts/registry_skin.gd")
const Threshold=preload("res://scripts/campaign/bath_threshold.gd")
const MINT=Color("a5dac8")
const AMBER=Color("ffc187")
const CASE=Color("131b1d")
var progress=0.
var closed=0.
var resting=false
var status=""
var peeking=false
var solo=true
var stalled=false
var opening=0.

func _init():
	mouse_filter=MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func sync(fraction: float,phase: float,alone: bool,asleep: bool,stall: String,peek: bool):
	if fraction<progress or resting!=asleep: opening=0.
	progress=fraction
	resting=asleep
	solo=alone
	stalled=not stall.is_empty()
	peeking=resting and peek and not stalled
	opening=move_toward(opening,1. if peeking else 0.,get_process_delta_time()*(7. if peeking else 3.8))
	var t=progress*8.
	# Blink through the change of viewpoint. Leave the lower strip of
	# light visible through the lids, even without holding the peek key.
	closed=(.83+.15*cos(t*1.7))*(1.-smoothstep(.79,1.,phase))*(1.-opening) if resting and not stalled else 0.
	if stalled: status=stall
	elif t<2.16: status="碎玻璃上，有脚步声"
	elif t<Threshold.TOUCH: status="停在门外了"
	elif t<5.2: status="门把手响了一下"
	elif t<6.9: status="没听见脚步离开"
	else: status="水管又开始响了"
	queue_redraw()

static func dial(canvas: Control,at: Vector2,r: float,fraction: float):
	var angle=lerpf(PI/6.,PI,fraction)
	var metal=Color("667674")
	var dial_ink=AMBER.lerp(MINT,smoothstep(.62,.97,fraction))
	canvas.draw_circle(at+Vector2(0,4),r+4,Color("03070996"),true,-1,true)
	canvas.draw_circle(at,r,CASE,true,-1,true)
	canvas.draw_arc(at,r-1.,0.,TAU,96,metal,1.5,true)
	canvas.draw_arc(at,r-4.,-2.9,-.5,40,Color("9aa697"),1.4,true)
	canvas.draw_circle(at,r*.91,Color("091114"),true,-1,true)
	canvas.draw_arc(at,r*.70,-PI/3.,PI/2.,50,Color("345556"),3.,true)
	canvas.draw_arc(at,r*.70,-PI/3.,angle-PI/2.,50,dial_ink,3.,true)
	for i in 60:
		var dir=Vector2.UP.rotated(TAU*i/60.)
		var major=i%5==0
		canvas.draw_line(at+dir*r*.88,at+dir*r*(.76 if major else .84),Ink.INK if major else metal,2.2 if major else 1.,true)
	# Fixed dawn pip. Hour and minute hands travel at their real ratio.
	canvas.draw_circle(at+Vector2.DOWN*r*.70,3.6,MINT,true,-1,true)
	var short=Vector2.UP.rotated(angle)
	var long=Vector2.UP.rotated(fraction*5.*TAU)
	canvas.draw_line(at-long*r*.13,at+long*r*.73,Ink.INK,2.3,true)
	canvas.draw_line(at-short*r*.14,at+short*r*.53,dial_ink,5.,true)
	canvas.draw_circle(at,r*.072,dial_ink,true,-1,true)
	canvas.draw_circle(at,1.8,CASE,true,-1,true)

func word(at: Vector2,text: String,px: int,tint: Color,face: Font=Ink.BODY):
	draw_string_outline(face,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,4,Color(0,0,0,.78))
	draw_string(face,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)

func key(at: Vector2,letter: String,label: String,held=false):
	var w=46. if letter=="空格" else 28.
	var tint=AMBER if held else Ink.INK
	var box=Rect2(at,Vector2(w,27.))
	if preload("res://scripts/pad_caps.gd").draw(self,Rect2(at,Vector2(28,28)),letter,tint,held):
		word(at+Vector2(37,20),label,18,tint)
		return
	draw_rect(box,tint if held else CASE)
	draw_rect(box,tint,false,1.,true)
	draw_string(Ink.BODY,at+Vector2(0,20),letter,HORIZONTAL_ALIGNMENT_CENTER,w,17,CASE if held else tint)
	word(at+Vector2(w+9,20),label,18,tint)

func lids():
	draw_rect(Rect2(Vector2.ZERO,size),Color(.02,.03,.04,.08+.37*closed))
	var depth=size.y*(.055+.345*closed)
	for side in [-1,1]:
		var edge=0. if side>0 else size.y
		draw_rect(Rect2(0,edge if side>0 else edge-depth,size.x,depth),Color(.008,.015,.019,.985))
		var strip=size.y*.105/32.
		for i in 32:
			var y=edge+side*depth+strip*(i if side>0 else -i-1)
			draw_rect(Rect2(0,y,size.x,strip+.1),Color(.008,.015,.019,.985*(1.-smoothstep(0.,32.,i))))

func sound_marks(at: Vector2,tint: Color):
	var t=progress*8.
	for i in 11:
		var energy=.0
		for beat in [.15,.84,1.5,2.16,Threshold.TOUCH,6.15,7.38]:
			var dt=(t-beat)*23.-i
			energy=maxf(energy,exp(-dt*dt*.34))
		var h=1.+energy*[6.,12.,4.,9.][i%4]
		draw_line(at+Vector2(i*4,-h),at+Vector2(i*4,h),tint,2.,true)

func _draw():
	if resting:
		lids()
		# Keep the luminous face legible over the brass bars of the hatch.
		var strip=size.y*.35/40.
		for i in 40:
			draw_rect(Rect2(0,size.y*.65+i*strip,size.x,strip+.05),Color(.008,.015,.019,.82*smoothstep(0.,22.,i)))
	var minutes=60+floori(progress*60)*5
	var ink=AMBER.lerp(MINT,smoothstep(.62,.95,progress))
	var time="%02d:%02d"%[minutes/60,minutes%60]
	# Keep the guard's reticle and movement clear, with the handover above.
	var at=Vector2(roundf(size.x*.5)-61.,roundf(size.y*.835) if resting else 87.)
	dial(self,at-Vector2(100,0),72. if resting else 55.,progress)
	word(at+Vector2(0,-17),time,36,ink,Ink.INDEX)
	var role="独自守夜" if solo else "同伴守门" if resting else "你守门"
	word(at+Vector2(98,-20),role,18,MINT)
	if not stalled: sound_marks(at+Vector2(0,9),ink)
	word(at+Vector2(0 if stalled else 54,16),status,19,Ink.INK)
	if resting and not stalled:
		key(at+Vector2(0,34),"F","松开闭眼" if peeking else "按住睁眼",peeking)
		key(at+Vector2(133,34),"Esc","起身")
	else:
		key(at+Vector2(0,34),"Esc","起身" if resting else "取消轮班")
