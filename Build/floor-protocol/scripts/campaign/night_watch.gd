extends Control
## Display only: the world owns time, consent, and the watch change.
const Ink=preload("res://scripts/registry_skin.gd")
var progress=0.
var closed=0.
var resting=false
var status=""

func _init():
	mouse_filter=MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func sync(fraction: float,phase: float,solo: bool,asleep: bool,stall: String):
	progress=fraction
	resting=asleep
	closed=smoothstep(0.,.23,minf(phase,1.-phase)) if resting and stall.is_empty() else 0.
	if not stall.is_empty(): status=stall
	elif progress>.88: status="天快亮了。"
	elif solo: status="脚步声停在门外。" if progress<.4 else "只剩下水管里的滴答声。"
	else: status="同伴守着门。" if resting else "轮到你守门。"
	queue_redraw()

func caption(face: Font,words: String,y: float,px: int,ink: Color):
	var point=Vector2(0,y)
	draw_string_outline(face,point,words,HORIZONTAL_ALIGNMENT_CENTER,size.x,px,4,Color(0,0,0,.65))
	draw_string(face,point,words,HORIZONTAL_ALIGNMENT_CENTER,size.x,px,ink)

func _draw():
	# Keep a slit of the real bathroom visible between the two lids.
	if resting:
		draw_rect(Rect2(Vector2.ZERO,size),Color(.02,.03,.04,.21+.47*closed))
		var depth=size.y*(.05+.37*closed)
		for side in [-1,1]:
			var edge=0. if side>0 else size.y
			draw_rect(Rect2(0,edge if side>0 else edge-depth,size.x,depth),Color(.009,.016,.02,.97))
			for i in 16:
				var y=edge+side*depth
				var strip=size.y*.09/16
				y+=strip*(i if side>0 else -i-1)
				draw_rect(Rect2(0,y,size.x,strip+.3),Color(.009,.016,.02,.97*(1.-smoothstep(0.,16.,i))))
	var y=size.y*.26 if resting else 76.
	var ink=Color("ffc182").lerp(Color("b7e2e6"),smoothstep(.62,.95,progress))
	var minutes=60+floori(progress*60)*5
	caption(Ink.INDEX,"%02d:%02d"%[minutes/60,minutes%60],y,48 if resting else 32,ink)
	var x=size.x*.5-125.
	for i in 51:
		var h=12 if i%10==0 else 4
		var a=Vector2(x+i*5,y+23)
		draw_line(a,a-Vector2(0,h),ink if i<=progress*50 else Color(.77,.78,.74,.43),2.)
	draw_circle(Vector2(x+250.*progress,y+30),3,ink)
	caption(Ink.BODY,status,y+65,21,Ink.INK)
	caption(Ink.BODY,"[ 空格 ]   起身",size.y-57,18,Ink.INK)
