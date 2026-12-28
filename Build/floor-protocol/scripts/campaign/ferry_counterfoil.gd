extends RefCounted
## Standing in the queue, the cutter wasn't a fourth fare. The counterfoil
## stays in this binding even if the main portion leaves at the platform.
const ART=preload("res://assets/after_hours/crossing.png")
const Letter=preload("res://scripts/campaign/porters_tag.gd")
const SEA=Color("203d3b")
const LAKE=Color("426056")
const RED=Color("943322")
const MEMORY=["小时候去渡口，我得踮起脚，","才够得着售票亭的小窗。","里面那个人，总让我数一遍船上有几个人。"]
const OTHER=["我每回都数错。","他拿剪票钳敲三下玻璃，笑着说：","“再数数。剪票的，可不算乘客。”"]
const AFTER=["我递过去的时候，电话那头，","有人拿什么敲了三下玻璃。","这回我没把他算进去。"]

static func read(reverse:bool,sent:bool) -> String:
	if sent: return "槐荫渡，004 号票根。"+"".join(AFTER)
	return "槐荫渡，004 号返程票。"+"".join(OTHER if reverse else MEMORY)

# A disk drawn over the edge looks like a printed mark. The same three
# bites should reveal the desk or the ruled leaf through the paper.
static func remnant(p,rect:Rect2,n:int):
	var points=PackedVector2Array([Vector2.ZERO,Vector2(1,0)])
	for i in clampi(n,0,3):
		var center=Vector2(1.,.24+.26*i)
		for j in 13:
			var a=Vector2.from_angle(-PI*.5-PI*j/12.)
			points.append(center+Vector2(.2225,.049)*a)
	points.append(Vector2.ONE)
	points.append(Vector2(0,1))
	var uv=PackedVector2Array()
	var outline=PackedVector2Array()
	for v in points:
		uv.append(Vector2(.78+.22*v.x,v.y))
		outline.append(rect.position+v*rect.size)
	for i in range(4,0,-1):
		var shade=Transform2D(0.,Vector2(.4,.64)*rect.size.y*.01*i)
		p.draw_colored_polygon(shade*outline,Color("241b1236"))
	p.draw_colored_polygon(outline,Color.WHITE,uv,ART)
	for i in n:
		var start=2+i*13
		p.draw_polyline(outline.slice(start,start+13),Color("5b331999"),1.,true)

static func draw(p,reverse:bool,sent:bool):
	p.letter(Vector2(669,147),"剪 票 人" if not sent else "黄 线 外",25,RED,p.Type.DISPLAY)
	p.letter(Vector2(886,147),"西卧室  /  窗下" if not sent else "站台  /  值守台",17,LAKE,p.Type.BODY,225,HORIZONTAL_ALIGNMENT_RIGHT)
	p.rule(666,1113,164,LAKE,1.5)
	p.draw_set_transform(Vector2(889,310),.047 if reverse else -.047)
	var paper=Rect2(-218,-109,436,218)
	if sent:
		# Only the perforated number remains. A grease-pencil tracing
		# shows where the removed half used to sit against the corner.
		p.draw_rect(paper,Color("77532814"))
		p.draw_rect(paper,Color("614a3046"),false,1)
		p.draw_string(p.Type.DISPLAY,Vector2(-154,9),"本 联 已 交",HORIZONTAL_ALIGNMENT_CENTER,220,24,Color("9c452589"))
		paper=Rect2(122,-109,96,218)
		remnant(p,paper,3)
	else:
		for i in 5: p.draw_rect(Rect2(paper.position+Vector2(1.+i*.7,2.+i*1.1),paper.size),Color("3b2c1c23"))
	if not sent and not reverse:
		p.draw_texture_rect(ART,paper,false)
	elif not sent:
		p.draw_rect(paper,Color("e2cca0"))
		p.draw_set_transform(Vector2(889,310),.047,Vector2(-1.,1.))
		p.draw_texture_rect(ART,paper,false,Color(1,1,1,.106))
		p.draw_set_transform(Vector2(889,310),.047)
		p.draw_dashed_line(Vector2(-122,-109),Vector2(-122,109),Color("4c4733b2"),2,5,true,true)
		p.draw_rect(Rect2(-208,-99,416,198),Color("70372550"),false,1.3)
		p.draw_string(p.Type.INDEX,Vector2(-195,16),"004",HORIZONTAL_ALIGNMENT_LEFT,75,31,Color(RED,.69))
		p.draw_string(Letter.FACE,Vector2(-72,-47),"收班以后",HORIZONTAL_ALIGNMENT_LEFT,205,21,SEA)
		p.draw_string(Letter.FACE,Vector2(-19,5),"在黄线外等我。",HORIZONTAL_ALIGNMENT_LEFT,220,23,SEA)
		p.draw_line(Vector2(4,14),Vector2(76,12),RED,1.7,true)
		p.draw_string(Letter.FACE,Vector2(104,79),"爸",HORIZONTAL_ALIGNMENT_LEFT,66,26,SEA)
	p.draw_set_transform(Vector2.ZERO)
	var lines=AFTER if sent else OTHER if reverse else MEMORY
	for i in 3:
		p.rule(669,1110,483+36*i)
		p.letter(Vector2(671,474+36*i),lines[i],21 if i==2 else 20,RED if i==2 and (sent or reverse) else SEA,Letter.FACE,444)
	p.letter(Vector2(667,596),"下一班船，几点回来？" if sent else "西卧室的铁皮船吐出来的。",17,p.BLUE)
