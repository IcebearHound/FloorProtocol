extends Control
## The inset and the live console in the moving car use the same face.
## Its eight centres are measured on the pressed steel plate, not a grid
## stretched by the menu layout. A seventh-floor bell is never a stop.
const Ink=preload("res://scripts/registry_skin.gd")
const PLATE=preload("res://assets/fieldwork/brushed_call.png")
const LED=Color("#ff9a48")
const GREEN=Color("#85ebba")
const DEEP=Color("#271e18")
const ROWS=[1302,1062,829,594]
const SEGMENTS=[0x3f,0x06,0x5b,0x4f,0x66,0x6d,0x7d,0x07,0x7f,0x6f]
const STOP_NAMES=["大堂","住户","空置","空置","空置","空置","检修"]
var names=[]
var digits=[]
var at=-1
var active=-1
var direction=0
var phase=""
var lit=0
var busy=false
var hot=-1
var down=-1
var local_names=false

static func position_of(n: int) -> Vector2:
	return Vector2(350 if n%2==0 else 672,ROWS[n>>1])

static func nearest(levels: Array,y: float) -> int:
	var n=0
	for k in range(1,levels.size()):
		if absf(y-float(levels[k]))<absf(y-float(levels[n])): n=k
	return n

static func lights(s: Dictionary) -> int:
	var result=0
	for i in s.queue: result|=1<<int(i)
	if s.phase in ["closing","moving"]: result|=1<<int(s.target)
	return result

func configure(labels: Array):
	mouse_filter=MOUSE_FILTER_IGNORE
	names=labels
	local_names=names.size()==7 and str(names[0]).begins_with("1F")
	for label in names: digits.append(str(label).get_slice(" ",0).trim_suffix("F"))

func legend(i: int) -> String:
	if i<0 or i>=names.size(): return ""
	if not local_names: return str(names[i]).trim_prefix(str(digits[i])+"F").strip_edges()
	return STOP_NAMES[i]

func indicate(floor_index: int,target: int,motion: int,stage: String,selection: int,call: bool) -> bool:
	if floor_index==at and target==active and motion==direction and stage==phase and selection==lit and call==busy: return false
	at=floor_index; active=target; direction=motion
	phase=stage; lit=selection; busy=call
	queue_redraw()
	return true

func _draw():
	if at<0: return
	var k=size.x/1024.
	draw_set_transform(Vector2.ZERO,0.,Vector2(k,k))
	# Clip the black studio surround to the rolled edge.
	var corners=PackedVector2Array()
	var uv=PackedVector2Array()
	for corner in 4:
		var mid=[Vector2(929,59),Vector2(929,1475),Vector2(94,1475),Vector2(94,59)][corner]
		for step in 11:
			var point=mid+Vector2.from_angle((corner-1+step*.1)*PI*.5)*47.
			corners.append(point)
			uv.append(point/Vector2(1024,1536))
	draw_polygon(corners,PackedColorArray([Color.WHITE]),uv,PLATE)
	readout()
	for n in names.size(): cap(n)
	if local_names: cap(7)

func string_mid(text: String,font: Font,px: int,point: Vector2,color: Color,width: float):
	var baseline=point.y+(font.get_ascent(px)-font.get_descent(px))*.5
	draw_string(font,Vector2(point.x-width*.5,baseline),text,HORIZONTAL_ALIGNMENT_CENTER,width,px,color)

func number(n: int,origin: Vector2):
	var key=str(digits[n])
	if not key.is_valid_int():
		string_mid(key,Ink.INDEX,104,origin+Vector2(44,67),LED,140)
		return
	var mask=SEGMENTS[int(key)]
	var p=[Vector2(0,0),Vector2(73,0),Vector2(73,70),Vector2(73,140),Vector2(0,140),Vector2(0,70)]
	for i in 7:
		var a=p[i] if i<6 else p[5]
		var b=p[(i+1)%6] if i<6 else p[2]
		var d=a.direction_to(b)
		var glow=mask&(1<<i)
		if glow: draw_line(origin+a+d*5.,origin+b-d*5.,Color(LED,.105),24.,true)
		var shape=PackedVector2Array()
		for u in [Vector2(3,0),Vector2(9,-6),Vector2(-9,-6),Vector2(-3,0),Vector2(-9,6),Vector2(9,6)]:
			shape.append(origin+(a if u.x>0 else b)+d*u.x+d.orthogonal()*u.y)
		draw_colored_polygon(shape,LED if glow else Color("#291b14"))

func readout():
	number(at,Vector2(252,155))
	var room=hot if hot>=0 else active if direction!=0 else at
	var note="通话中" if busy else "值班对讲" if room==7 and local_names else legend(room)
	var tint=GREEN if busy else LED
	var mark="停靠"
	if phase=="opening": mark="开门"
	elif phase=="closing": mark="关门"
	elif phase=="moving": mark="上行" if direction>0 else "下行"
	if hot>=0 and hot<names.size():
		mark=str(digits[hot])+"F"
		if local_names and hot<2: mark+="   "+("101 – 104" if hot==0 else "201 – 204")
	elif direction!=0: mark+="   "+str(digits[active])+"F"
	elif hot==7 and local_names and not busy: mark="呼叫"
	if direction!=0:
		var y=-24*direction
		draw_polyline(PackedVector2Array([Vector2(377,223-y),Vector2(416,223+y),Vector2(455,223-y)]),LED,12,true)
	else:
		draw_line(Vector2(417,170),Vector2(417,277),Color("#58331d"),3,true)
	string_mid(note,Ink.BODY,57,Vector2(638,194),tint,329)
	string_mid(mark,Ink.BODY,38,Vector2(638,269),Color("#f1bd87"),329)

func cap(n: int):
	var bell=n==7 and local_names
	var lit_here=busy if bell else (lit&(1<<n))!=0
	var led=GREEN if bell else LED
	var centre=position_of(n)
	var ink=DEEP
	if down==n: draw_circle(centre,87,Color("#321f1260"),true,-1,true)
	if lit_here or hot==n:
		var shade=led if lit_here else Color("#f9e6bf")
		draw_arc(centre,93,0,TAU,88,Color(shade,.18),29.,true)
		draw_arc(centre,93,0,TAU,88,shade,9. if lit_here else 5.,true)
		if hot==n: draw_arc(centre,111,0,TAU,88,Color(shade,.92),3.,true)
	var pos=centre+Vector2(0,5 if down==n else -2)
	if bell:
		var c=Color("#711f11")
		draw_circle(pos+Vector2(0,-39),9,c,true,-1,true)
		draw_circle(pos+Vector2(0,34),10,c,true,-1,true)
		draw_circle(pos+Vector2(0,-9),31,c,true,-1,true)
		draw_colored_polygon(PackedVector2Array([pos+Vector2(-31,-10),pos+Vector2(31,-10),pos+Vector2(34,11),pos+Vector2(44,23),pos+Vector2(-44,23),pos+Vector2(-34,11)]),c)
		draw_arc(pos,56,-2.96,-2.3,18,c,6,true)
		draw_arc(pos,56,-.84,-.18,18,c,6,true)
	else:
		var label=digits[n]
		var px=103 if label.length()==1 else 80
		string_mid(label,Ink.INDEX,px,pos+Vector2(0,3),Color("#fff3d6b0"),152)
		string_mid(label,Ink.INDEX,px,pos,ink,152)
	if local_names and n in [0,1,6]:
		# Engraved wayfinding on the steel, outside the pressable caps.
		var side=Vector2(208 if n==1 else -208,-1)
		string_mid(legend(n),Ink.BODY,41,centre+side+Vector2(0,3),Color("#f6deb4a0"),130)
		string_mid(legend(n),Ink.BODY,41,centre+side,DEEP,130)
