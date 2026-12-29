extends RefCounted
## The two survey sheets use the same physical metre, key and direction of
## travel. A corridor and a locked service bay should read differently even
## before their names have been printed.
const Signs=preload("res://scripts/campaign/wayfinding.gd")
const Ink=preload("res://scripts/registry_skin.gd")
const PAPER=Color("e0e9e0")
const GROUND=Color("102326")
const FLOOR=Color("203e41")
const PASSAGE=Color("2c4d4e")
const STAFF=Color("172f33")
const DIM=Color("a5c6c0")
const GOLD=Color("ffca7b")
const AQUA=Color("86e7e0")
const ALERT=Color("ff8268")
const LEAF=Color("d2ba90")
const OPEN=Color("83c4b5")
const BORDER=Color("537578")

static func grid(canvas: Control,origin: Vector2,m: float):
	var dims=m*(1. if m>=15. else 5.)
	if dims<=0.: return
	for i in range(floori(-origin.x/dims),ceili((canvas.size.x-origin.x)/dims)):
		var x=roundf(origin.x+i*dims)
		canvas.draw_line(Vector2(x,0),Vector2(x,canvas.size.y),Color("90bfba21" if i%5==0 else "90bfba10"))
	for i in range(floori(-origin.y/dims),ceili((canvas.size.y-origin.y)/dims)):
		var y=roundf(origin.y+i*dims)
		canvas.draw_line(Vector2(0,y),Vector2(canvas.size.x,y),Color("90bfba21" if i%5==0 else "90bfba10"))

# Chevrons are spaced on the paper, independent of how many pathfinder
# samples happen to be in the current corridor. Don't put one on a turn.
static func route(canvas: Control,path: PackedVector2Array):
	if path.size()<2: return
	canvas.draw_polyline(path,Color("081317ee"),6.6,true)
	canvas.draw_polyline(path,GOLD,3.1,true)
	var next=44.
	for i in range(1,path.size()):
		var step=path[i]-path[i-1]
		var length=step.length()
		if length<.01: continue
		var v=step/length
		while next<=length:
			var at=path[i-1]+v*next
			if i<path.size()-1 or length-next>18.:
				var leg=v.orthogonal()*4.4
				canvas.draw_polyline(PackedVector2Array([at-v*5.6-leg,at,at-v*5.6+leg]),GOLD,2.3,true)
			next+=65.
		next-=length

static func ally(canvas: Control,at: Vector2,p,caption: bool):
	var tint=ALERT if p.downed else Color("b5cff8")
	canvas.draw_circle(at,8.,GROUND,true,-1.,true)
	canvas.draw_circle(at,5.,tint,true,-1.,true)
	if caption:
		var who=str(p.name_tag).left(8)
		canvas.draw_string_outline(Ink.BODY,at-Vector2(80,12),who,HORIZONTAL_ALIGNMENT_CENTER,160,16,4,GROUND)
		canvas.draw_string(Ink.BODY,at-Vector2(80,12),who,HORIZONTAL_ALIGNMENT_CENTER,160,16,tint)

static func compass_pointer(canvas: Control,at: Vector2,v: Vector2):
	canvas.draw_circle(at,15.,Color(GROUND,.93),true,-1.,true)
	canvas.draw_arc(at,15.5,0.,TAU,44,Color(AQUA,.75),1.4,true)
	canvas.draw_colored_polygon(PackedVector2Array([at+v*12.5,at+v.rotated(2.45)*10,at-v*4,at+v.rotated(-2.45)*10]),AQUA)

static func legend(canvas: Control,upper: bool,m: float,units: int):
	var mask=Color(GROUND,.94)
	canvas.draw_rect(Rect2(0,0,84,77),mask)
	Signs.stamp(canvas,Vector2(24,29),"north",25,PAPER)
	canvas.draw_string(Ink.INDEX,Vector2(38,39),"G" if upper else "07",HORIZONTAL_ALIGNMENT_CENTER,32,27,PAPER)
	canvas.draw_string(Ink.BODY,Vector2(3,63),"交接层" if upper else "设施层",HORIZONTAL_ALIGNMENT_CENTER,78,16,DIM)
	var length=m*units
	var y=canvas.size.y-21.
	canvas.draw_rect(Rect2(0,y-39,maxf(79,length+36),60),mask)
	canvas.draw_string(Ink.INDEX,Vector2(18,y-10),"%d m"%units,HORIZONTAL_ALIGNMENT_LEFT,-1,17,DIM)
	canvas.draw_line(Vector2(18,y),Vector2(18+length,y),DIM,1.65,true)
	for x in [18,18+length]:
		canvas.draw_line(Vector2(x,y-4),Vector2(x,y+4),DIM,1.65,true)
	canvas.draw_rect(Rect2(Vector2.ONE,canvas.size-Vector2(2,2)),BORDER,false,1.)
