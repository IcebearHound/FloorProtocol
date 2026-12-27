extends RefCounted
## The story's physical envelope as it appears on the right-hand leaf. All
## drawing is ink on this book; it never invents a second pickup.
const Type=preload("res://scripts/registry_skin.gd")
const VERDIGRIS=Color("41645a")
const BASE=Color("d0c49b")
const RUBY=Color("a33b26")

static func parcel(p,at: Vector2):
	# Three faces of the carton, a separate lid and the same two red ties
	# and wax knots as the object on the projection table.
	p.draw_set_transform(at,-.037)
	var side=Vector2(53,-35)
	var top=Vector2(0,-76)
	var edge=Vector2(166,0)
	var o=Vector2.ZERO
	var label=Rect2(34,-51,96,36)
	p.draw_colored_polygon(PackedVector2Array([o+Vector2(-12,4),edge+Vector2(-12,8),edge+side+Vector2(20,4),side]),Color("39372724"))
	for a in range(0,26,3):
		p.edge(Vector2(-8,a-11),Vector2(184,a-13),Color("49412d4e"))
	for face in [[o,edge,edge+top,top],[edge,edge+side,edge+side+top,edge+top],[top,top+edge,top+edge+side,top+side]]:
		var tint=Color(VERDIGRIS,.25 if face[0]==o else .11 if face[0]==top else .58)
		p.draw_colored_polygon(PackedVector2Array(face),tint)
		p.path(face+[face[0]],p.PENCIL,1.6)
	p.path([top+Vector2(0,19),top+edge+Vector2(0,19),top+side+edge+Vector2(0,19)],VERDIGRIS,2.6)
	p.hatch(Rect2(0,-56,166,56),7.,.32)
	p.draw_rect(label,p.PAPER)
	p.draw_rect(label,VERDIGRIS,false,1.35)
	p.letter(Vector2(38,-27),"A02   /   07",18,p.BLUE,Type.INDEX,88,HORIZONTAL_ALIGNMENT_CENTER)
	for y in [-72,-12]:
		for x in [1,148]:
			p.draw_rect(Rect2(x,y,17,10),BASE)
			p.draw_rect(Rect2(x,y,17,10),p.PENCIL,false,1.)
			for d in [4,13]: p.draw_circle(Vector2(x+d,y+5),1.4,p.PENCIL)
	for x in [23,143]:
		var mid=top+Vector2(x,0)+side*.62
		p.path([Vector2(x,0),top+Vector2(x,0),top+Vector2(x,0)+side],RUBY,2.2)
		p.draw_circle(mid,5.,RUBY,true,-1.,true)
		for s in [-1.,1.]:
			var knot=[]
			for n in 20:
				var t=TAU*n/19.
				knot.append(mid+Vector2(s*12.*(1.-cos(t)),5.*sin(t)-8.*(1.-cos(t))))
			p.path(knot,RUBY,1.4)
		p.edge(mid,mid+Vector2(-10,10),RUBY,1.7)
	p.draw_set_transform(Vector2.ZERO)

static func draw(p,card: Dictionary):
	p.letter(Vector2(667,80),"随身夹页",20,p.BLUE,Type.DISPLAY)
	p.letter(Vector2(784,80),"底片交接凭条",17,p.PALE)
	p.plate(Vector2(657,108),506,true)
	p.letter(Vector2(689,158),"槐 荫 照 相 馆",23,p.BLUE,Type.DISPLAY)
	p.letter(Vector2(878,158),"A04    /    NO. 07",18,p.PALE,Type.INDEX,158,HORIZONTAL_ALIGNMENT_RIGHT)
	p.rule(691,1077,176,p.BLUE,1.5); p.rule(691,1077,180)
	parcel(p,Vector2(710,335))
	p.letter(Vector2(961,231),"档 案 箱",19,p.BLUE,Type.DISPLAY)
	p.letter(Vector2(962,261),"一 只",17,p.PALE)
	p.seal(Vector2(994,316),"已 付" if card.paid else "已 交" if card.step==2 else "勿 拆")
	for i in 3:
		var y=394+42*i
		var done=(card.step>i) if i<2 else card.paid
		p.draw_rect(Rect2(699,y-15,16,16),p.PALE,false,1.)
		if done: p.path([Vector2(698,y-9),Vector2(706,y-1),Vector2(722,y-19)],RUBY,2.8)
		p.letter(Vector2(736,y),["暗房取件","廊下交接","看护人签收"][i],19,p.INSIDE)
		p.letter(Vector2(873,y),["核对编号 07","检查蜡封","八元、恢复药一份"][i],17,p.PALE,Type.BODY,193,HORIZONTAL_ALIGNMENT_RIGHT)
		p.rule(695,1071,y+13)
	p.draw_dashed_line(Vector2(668,515),Vector2(1101,515),Color("374e4aa2"),1.35,5.)
	p.letter(Vector2(696,552),"留  言",17,RUBY,Type.DISPLAY)
	p.letter(Vector2(696,583),card.postscript,20,p.TEXT,Type.DISPLAY,391)
	p.clip(Vector2(1065,108))
