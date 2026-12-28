extends RefCounted
## Memory of the three real garments. Indexes match the horizontal
## order through the timber, not a global roster of discovered clues.
const INK=Color("313735")
const BLUE=Color("16505a")
const OXIDE=Color("9d3324")
const CABLE=Color("b47f31")
const IVORY=Color("ede3c8")
const PALE=Color("776a50")
const DIM=Color("34434678")
const NOTES=[
	["周师傅的测线仪","从上数，第七格是红的。","线头还垂在他腰上。"],
	["白大褂","软管两头，各一块听头。","我没找到耳塞。"],
	["张阿姨的白花","花换了边。","红绳打的还是那个结。"]]

static func rows(mask: int) -> Array:
	var known=[]
	for i in 3:
		if mask & (1<<i): known.append(i)
	return known

static func afterword(mask: int,again: bool) -> String:
	if again:
		if mask&4: return "到了白线外，第一眼又看见那朵花。"
		if mask&2: return "核验区里，那副听诊器又出现了。"
		return "到了核验区，我先找那截黄线。"
	if mask==7: return "我看谁，谁就把脸转过来。"
	return "我没出声。窗缝只有这么宽。"

static func describe(mask: int,again: bool) -> String:
	var lines=PackedStringArray(["北窗速写"])
	for i in rows(mask): lines.append_array(PackedStringArray(NOTES[i]))
	lines.append(afterword(mask,again))
	return "。".join(lines).replace("。。","。")

static func pen(b,points: Array,col: Color=INK,width=1.35):
	var path=[]
	for i in range(0,points.size(),2): path.append(Vector2(points[i],points[i+1]))
	b.path(path,col,width)

static func wire(b,points: Array,col: Color,width: float):
	pen(b,points,INK,width+1.6)
	pen(b,points,col,width)

static func ring(b,p: Vector2,r: float,ink: Color=INK):
	b.draw_circle(p,r,IVORY)
	b.draw_arc(p,r,.2,TAU+.2,37,ink,1.6,true)
	b.draw_arc(p+Vector2(.61,-.75),r*.98,-1.75,4.44,29,Color(ink,.61),.96,true)

static func tester(b):
	pen(b,[-31,-17,-24,-39,-14,-46,6,-51,26,-44,36,-26,41,29,30,43,-29,44,-36,29,-31,-17],DIM)
	b.hatch(Rect2(16,-16,17,45),4.)
	var loop=[-10,-29,-13,-40,-24,-43,-38,-39,-44,-30,-42,-12,-32,-5,-27,-2]
	wire(b,loop,CABLE,3.1)
	b.draw_rect(Rect2(-28,-32,42,66),INK)
	b.draw_rect(Rect2(-26,-30,38,62),CABLE)
	b.draw_rect(Rect2(-22,-27,30,54),IVORY)
	b.hatch(Rect2(-20,-25,26,11),3.1,.6)
	pen(b,[-20,-14,-20,-25,6,-25,6,-14,-20,-14])
	for i in 8:
		var p=Vector2(-15.,-9.+i*4.25)
		b.draw_circle(p,1.62,OXIDE if i==6 else BLUE)
		b.edge(p+Vector2(6,0),p+Vector2(17,0),DIM)
	b.draw_arc(Vector2(-14,16.5),6.,-2.,PI*1.52,17,OXIDE,1.6,true)
	pen(b,[-22,18,-43,28,-45,34],OXIDE)
	for i in 3:
		b.draw_arc(Vector2(29,15),13.+2.5*i,0.,TAU,24,INK,1.5,true)
		b.draw_arc(Vector2(29,15),13.+2.5*i,-.7,PI*.82,18,CABLE,1.,true)
	pen(b,[13,14,13,24,6,36,14,38,14,44],BLUE,2.3)
	pen(b,[11,41,17,41,17,47,11,47,11,41])

static func bells(b):
	pen(b,[-48,-9,-43,-21,-27,-30,-14,-46,-12,-35,0,-26,12,-35,15,-46,28,-29,43,-22,49,-7],DIM)
	pen(b,[-17,-39,-25,-18,-14,-22,-17,-13,2,21,18,-12,13,-18,23,-15,18,-36],DIM)
	pen(b,[-45,43,-41,-10,-43,2,-42,33,-44,41],DIM)
	pen(b,[44,43,39,-6,42,15,41,36],DIM)
	var hose=[-24,27,-27,16,-26,-6,-24,-23,-20,-39,-12,-45,-3,-47,12,-46,19,-41,24,-27,26,-12,24,5,23,16]
	wire(b,hose,BLUE,3.9)
	pen(b,[-26,22,-27,0,-22,-29,-19,-38],Color(IVORY,.58),.7)
	for p in [Vector2(-24,34),Vector2(22,21)]:
		b.edge(p-Vector2(0,4),p-Vector2(0,16),INK,4.)
		b.edge(p-Vector2(3,14),p+Vector2(3,-14),PALE,2.)
		ring(b,p,11.8)
		ring(b,p,9.,BLUE)
		ring(b,p,3.6)
		b.draw_circle(p,1.65,INK)
	b.draw_arc(Vector2(22,21),16.,-1.1,4.96,25,OXIDE,1.6,true)
	pen(b,[7,25,-3,30,-6,34],OXIDE)
	pen(b,[1,34,-7,34,-3,27],OXIDE)

static func flower(b):
	# The pin is on the viewer's left, as on the returning cardigan.
	pen(b,[-49,-9,-36,-24,-14,-32,-4,-41,-6,-24,3,3,12,-18,14,-40,30,-29,43,-24,46,25],DIM)
	pen(b,[-7,-22,10,29,12,46,13,44,11,29,-5,-22],BLUE)
	pen(b,[13,-30,3,-13,-5,-19,-6,-23,1,-19,11,-32],DIM)
	pen(b,[27,-28,33,43,40,43,34,-26,31,-27,37,42],PALE)
	b.hatch(Rect2(-39,-15,20,49),3.4,.46)
	b.draw_colored_polygon(PackedVector2Array([Vector2(-24,1),Vector2(-45,19),Vector2(-29,16)]),BLUE)
	pen(b,[-28,6,-43,18,-31,14,-21,5],INK)
	var centre=Vector2(-24,-5)
	for j in 2:
		for i in range(6 if j==0 else 5):
			var v=Vector2.UP.rotated((i+j*.47)*TAU/(6-j))
			var s=v.orthogonal()
			var edge=(17. if i!=1 else 15.)-j*5.
			var points=[centre,centre+v*5.-s*5.,centre+v*(edge-3.)-s*6.,centre+v*edge-s*4.,centre+v*(edge+1.)+s*2.,centre+v*(edge-3.)+s*6.,centre+v*4.+s*3.,centre]
			b.draw_colored_polygon(PackedVector2Array(points.slice(0,-1)),IVORY)
			b.path(points,INK,.9)
			b.edge(centre,centre+v*edge*.62,DIM,.8)
	b.draw_circle(centre,3.5,CABLE)
	ring(b,Vector2(-3,31),9.)
	pen(b,[-8,36,-31,31,-34,34,-34,38,-29,40,-14,36],CABLE,2.7)
	pen(b,[2,25,9,19,4,13,1,18,8,18,20,4,24,2,20,12,8,18,18,28,25,30],OXIDE,2.6)

static func draw(b,mask: int,again: bool):
	var shown=rows(mask)
	var n=shown.size()
	b.letter(Vector2(663,80),"随身夹页",20,BLUE,b.Type.DISPLAY)
	b.plate(Vector2(657,108),506,false)
	b.letter(Vector2(686,160),"北 窗 速 写",27,INK,b.Type.DISPLAY)
	b.letter(Vector2(887,159),"A02    /    07:00",20,PALE,b.Type.INDEX,157,HORIZONTAL_ALIGNMENT_RIGHT)
	b.rule(685,1082,177,BLUE,1.6)
	b.rule(685,1082,181,BLUE,.75)
	for j in n:
		var index=shown[j]
		var y=245+j*114 if n==3 else 276+j*165
		var scale=1.04 if n==3 else 1.29
		var panel=Vector2(758,y)
		var text=Vector2(850,y-24)
		if n==1:
			scale=1.91
			panel=Vector2(879,301)
			text=Vector2(733,441)
		b.draw_set_transform(panel,[-.16,.025,-.105][index],Vector2.ONE*scale)
		match index:
			0: tester(b)
			1: bells(b)
			2: flower(b)
		b.draw_set_transform(Vector2.ZERO)
		var entry=NOTES[index]
		b.letter(text,entry[0],21,INK,b.Type.DISPLAY)
		b.letter(text+Vector2(0,29),entry[1],18,BLUE)
		b.letter(text+Vector2(0,55),entry[2],18,BLUE)
		if j<n-1: b.rule(687,1084,y+(57 if n==3 else 81))
	b.rule(685,1082,541,PALE)
	b.letter(Vector2(688,580),afterword(mask,again),19,OXIDE,b.Type.DISPLAY,386)
	b.clip(Vector2(1065,108))
