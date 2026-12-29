extends Control
## The illustrations on the carbon copies share landmarks, colour and the
## drum order of the physical props. All coordinates are in printer's space.
const Type=preload("res://scripts/registry_skin.gd")
const PENCIL=Color("2b3f40")
const RED=Color("9f3527")
const PAPER=Color("f2e6c9")
const BOOK=preload("res://shaders/night_book.gdshader")
const SHEET=Rect2(40,30,1120,638)
const TEXT=Color("282e2a")
const BLUE=Color("154e51")
const RULE=Color("3d53564f")
const PALE=Color("536056")
const INSIDE=Color("303f40")
const TAPE=Color("a88a55")
var grain=RandomNumberGenerator.new()
var ground=ColorRect.new()

func mount_paper():
	ground.name="Foolscap"
	ground.position=SHEET.position; ground.size=SHEET.size
	ground.mouse_filter=MOUSE_FILTER_IGNORE
	ground.material=ShaderMaterial.new()
	ground.material.shader=BOOK
	ground.show_behind_parent=true
	add_child(ground)
	var back=Control.new()
	back.mouse_filter=MOUSE_FILTER_IGNORE
	back.show_behind_parent=true
	back.name="Bookcloth"
	add_child(back); move_child(back,0)
	back.draw.connect(cover.bind(back))

func cover(back):
	for i in range(18,0,-1):
		back.draw_rect(Rect2(23-i,22-i*.34,1154+2*i,671+i),Color("070c0d25"))
	back.draw_rect(Rect2(19,13,1162,674),Color("141819"))
	back.draw_rect(Rect2(22,16,1156,666),Color("273c37"))
	for i in 2:
		back.draw_rect(Rect2(26+i,20+i,1148-2*i,658-2*i),Color("b3986a53"),false,1.)
	for side in [-1,1]:
		for top in [0,1]:
			var at=Vector2(600+side*578,17+664*top)
			var shoe=PackedVector2Array([at,at-Vector2(side*38,0),at+Vector2(0,38-76*top)])
			back.draw_colored_polygon(shoe,Color("76583a"))
			back.draw_line(shoe[1],shoe[2],Color("d3ad76"),2.,true)
	for j in range(7,0,-1):
		var r=SHEET.grow_individual(j*.95,-j*.19,j*.95,j*1.51)
		back.draw_rect(r,[Color("8a7353"),Color("ceb48d"),Color("a58d68")][j%3])
	back.draw_rect(Rect2(578,16,44,665),Color("212221"))
	back.draw_rect(Rect2(550,29,100,650),Color("685841"))
	# Page marker hangs past the deckle, with a cut swallow-tail.
	back.draw_colored_polygon(PackedVector2Array([Vector2(104,645),Vector2(136,645),Vector2(138,704),Vector2(120,694),Vector2(105,705)]),Color("903e2d"))
	back.draw_line(Vector2(109,668),Vector2(110,697),Color("c27b55"))

func rule(x1: float,x2: float,y: float,c: Color=RULE,w=1.):
	draw_line(Vector2(x1,y),Vector2(x2,y),c,w,true)

func binding():
	draw_line(Vector2(600,31),Vector2(600,666),Color("3a2d20a0"),2.)
	for y in range(50,653,43):
		for at in [Vector2(599,y),Vector2(601,y+21)]:
			draw_circle(at,3.,Color("342318b2"))
		draw_line(Vector2(600,y),Vector2(602,y+21),Color("231c16"),3.,true)
		draw_line(Vector2(598,y),Vector2(600,y+21),Color("bc9e73"),1.5,true)
		draw_line(Vector2(601,y+1),Vector2(603,y+21),Color("8b7451"),1.,true)

func letter(origin: Vector2,s: String,pt: int,col: Color=TEXT,face: Font=Type.BODY,span: float=-1,align=HORIZONTAL_ALIGNMENT_LEFT):
	draw_string(face,origin,s,align,span,pt,col)

func edge(a: Vector2,b: Vector2,color=PENCIL,width=1.):
	var jitter=Vector2(grain.randf_range(-.6,.6),grain.randf_range(-.6,.6))
	draw_line(a,b+jitter,color,width,true)
	draw_line(a-jitter*1.5,b+jitter*2.,Color(color,color.a*.39),1.,true)

func path(points: Array,color=PENCIL,width=1.):
	for index in range(1,points.size()): edge(points[index-1],points[index],color,width)

func hatch(box: Rect2,spacing=5.,opacity=.43):
	var d=0.
	while d<box.size.x+box.size.y:
		var start=Vector2(minf(d,box.size.x),maxf(0.,d-box.size.x))
		var end=Vector2(maxf(0.,d-box.size.y),minf(d,box.size.y))
		edge(box.position+start,box.position+end,Color(PENCIL,opacity*grain.randf_range(.28,.82)))
		d+=spacing*grain.randf_range(.81,1.22)

func seal(at: Vector2,label: String,angle=-.11):
	draw_set_transform(at,angle)
	var ink=Color(RED,.83)
	draw_rect(Rect2(-57,-23,114,46),ink,false,2.4,true)
	draw_rect(Rect2(-53,-19,106,38),Color(ink,.61),false,1.,true)
	letter(Vector2(-53,8),label,23,ink,Type.DISPLAY,106,HORIZONTAL_ALIGNMENT_CENTER)
	for i in 95:
		var dot=Vector2(grain.randf_range(-57,57),grain.randf_range(-23,23))
		draw_line(dot,dot+Vector2(grain.randf_range(-1,3),.18),Color(PAPER,.5),.7,true)
	draw_set_transform(Vector2.ZERO)

func clip(at: Vector2):
	draw_set_transform(at,-.17)
	var pts=PackedVector2Array()
	for i in range(10): pts.append(Vector2(cos(PI+i*PI/9.),sin(PI+i*PI/9.))*11.)
	pts.append(Vector2(11.,55))
	for i in range(11): pts.append(Vector2(2.,55.)+Vector2(cos(i*PI/10.),sin(i*PI/10.))*9.)
	pts.append(Vector2(-7,3))
	for i in range(10): pts.append(Vector2(-1.,3.)+Vector2(cos(PI+i*PI/9.),sin(PI+i*PI/9.))*6.)
	pts.append(Vector2(5.,48))
	for j in 3:
		var p=pts.duplicate()
		for i in p.size(): p[i]+=[Vector2(1.8,2.8),Vector2.ZERO,Vector2(-.5,-.5)][j]
		draw_polyline(p,[Color("33261944"),Color("433d32"),Color("b79462")][j],[4.,3.,1.25][j],true)
	draw_set_transform(Vector2.ZERO)

func plate(base: Vector2,height: float,water: bool):
	# Offset carbon paper and the torn pin-feed edge of the overlying slip.
	var paper=Color("eee2c5") if not water else Color("e6dfc7")
	draw_set_transform(base,-.016)
	draw_rect(Rect2(4,6,458,height+4),Color("28333567"))
	draw_rect(Rect2(1,1,458,height),Color("425961"))
	draw_set_transform(base,.009)
	for i in range(6,0,-1):
		draw_rect(Rect2(i*.72,i*.76,458.,height),Color("2a29201c"))
	draw_rect(Rect2(0,0,458,height),paper)
	for dot in 650:
		var v=Vector2(grain.randf_range(0,458),grain.randf_range(0,height))
		draw_line(v,v+Vector2(grain.randf_range(.5,2.6),0),Color("634e3524"))
	if water:
		for x in [11.,447.]:
			draw_dashed_line(Vector2(x,0),Vector2(x,height),RULE,1.,3.)
			for y in range(13,int(height)-8,21):
				draw_circle(Vector2(x+(-5. if x<100 else 5.),y),2.7,Color("585648"))
		rule(12,446,height*.57,Color("bea98949"))
		rule(12,446,height*.57+1.5,Color("fff4de8f"))
	draw_set_transform(Vector2.ZERO)

func door_symbol(at: Vector2,inside: bool):
	draw_set_transform(at)
	if inside:
		draw_rect(Rect2(-13,-18,26,36),BLUE,false,2.)
		draw_rect(Rect2(-10,-15,20,30),Color(BLUE,.12))
		draw_circle(Vector2(9,1),1.9,BLUE)
		rule(-7,6,-3,BLUE,3.)
		draw_rect(Rect2(-5,-2,9,9),RED)
		rule(-18,18,18,BLUE,2.)
	else:
		# Match the box above the two downpipes on the porch engraving.
		draw_rect(Rect2(-16,-17,32,21),BLUE,false,2.)
		rule(-19,19,-20,BLUE,2.)
		rule(-10,10,-11,BLUE,3.)
		draw_circle(Vector2(0,13),6.,RED,false,2.,true)
		for dir in [-1,1]:
			path([Vector2(7*dir,13),Vector2(11*dir,13),Vector2(11*dir,20)],BLUE,2.)
	draw_set_transform(Vector2.ZERO)

func sight_symbol(at: Vector2):
	draw_circle(at,13.,BLUE,false,2.,true)
	draw_circle(at,3.5,RED,true,-1,true)
	for d in [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]:
		edge(at+d*8.,at+d*19.,BLUE,2.)

func entry(at: Vector2,locate_meter=false):
	# An elevation traced from the porch: timber post, cage light, A02 box,
	# five-panel leaf, camera and the return that hides the front window.
	draw_set_transform(at,-.012)
	var graphite=Color(PENCIL,.51)
	for y in range(19,188,14):
		edge(Vector2(grain.randf_range(4,41),y),Vector2(346,y),graphite)
		edge(Vector2(346,y),Vector2(405,(y-113)*1.3+113),graphite)
	hatch(Rect2(50,19,62,166),4.,.68)
	for r in [Rect2(46,14,69,176),Rect2(207,16,100,177),Rect2(210,20,93,173)]:
		draw_rect(r,Color(PENCIL,.95),false,1.7)
	draw_rect(Rect2(212,22,89,168),Color("c3c2a8"))
	hatch(Rect2(212,22,89,168),6.,.3)
	hatch(Rect2(213,23,9,165),2.6,.77)
	for r in [Rect2(227,33,29,44),Rect2(263,33,29,44),Rect2(227,93,65,23),Rect2(227,134,29,45),Rect2(263,134,29,45)]:
		draw_rect(r,PENCIL,false,1.2)
		edge(r.position,r.position+Vector2(r.size.x,0),PENCIL,2.1)
		hatch(Rect2(r.position,Vector2(5,r.size.y)),2.)
	edge(Vector2(202,16),Vector2(312,16),PENCIL,3.6)
	edge(Vector2(198,194),Vector2(316,194),PENCIL,2.)
	draw_circle(Vector2(259,85),2.8,PENCIL)
	draw_rect(Rect2(239,121,39,6),PENCIL,false,1.4)
	draw_rect(Rect2(217,106,6,20),PENCIL)
	edge(Vector2(219,114),Vector2(230,114),PENCIL,2.8)
	draw_rect(Rect2(149,74,41,29),PENCIL)
	edge(Vector2(146,71),Vector2(193,71),PENCIL,2.)
	letter(Vector2(159,96),"A02",16,PAPER,Type.INDEX)
	var dial=Vector2(170,133)
	draw_circle(dial,14.,PAPER)
	draw_circle(dial,14.,PENCIL,false,2.)
	draw_arc(dial,10.,.4,4.9,25,PENCIL,1.5,true)
	edge(dial,dial+Vector2(-6,-6),RED)
	for dir in [-1,1]:
		path([dial+Vector2(14*dir,0),dial+Vector2(21*dir,0),dial+Vector2(21*dir,56)],PENCIL,2.)
	edge(Vector2(348,5),Vector2(348,194),PENCIL,1.4)
	for j in 2:
		var o=Vector2(j*5,j*4)
		path([Vector2(380,-3)+o,Vector2(380,151)+o,Vector2(412,160)+o],PENCIL,1.55)
	hatch(Rect2(388,26,26,123),3.,.92)
	edge(Vector2(388,28),Vector2(417,11),PENCIL,3.)
	path([Vector2(16,194),Vector2(346,194),Vector2(416,221)],PENCIL,1.7)
	for j in 9:
		var end=grain.randf_range(30.,172.)
		edge(Vector2(end,195+j*2),Vector2(313.-j*9,194+j*2),Color(PENCIL,.23))
	for x in [94,114]:
		edge(Vector2(x,-4),Vector2(x,216),PENCIL,1.2)
	draw_rect(Rect2(95,-4,19,219),Color("d1c6a9"))
	hatch(Rect2(95,-3,9,217),2.5,.7)
	draw_rect(Rect2(93,187,23,30),PENCIL)
	edge(Vector2(93,194),Vector2(116,194),PAPER,1.3)
	for i in 4:
		edge(Vector2(150,1+i*2),Vector2(341,1+i*2),graphite)
	# Two slightly misregistered pencil passes, with uneven pressure.
	for j in 2:
		draw_arc(dial+Vector2(j*2,j),24.+j,.37,6.51+j*.4,41,RED,1.+j*.4,true)
	path([Vector2(145,142),Vector2(70,165),Vector2(38,165)],RED)
	if locate_meter:
		draw_rect(Rect2(10,126,55,35),Color("e6dfc7"))
		letter(Vector2(15,153),"水表",22,RED,Type.DISPLAY)
	else:
		letter(Vector2(25,154),"?",21,RED,Type.INDEX)
	draw_set_transform(Vector2.ZERO)

func dial_face(at: Vector2,number: String,red: int,mini=false):
	draw_set_transform(at,0,Vector2.ONE*(.64 if mini else 1.))
	for dir in [-1,1]:
		for r in [Rect2(126*dir-46,-35,92,70),Rect2(135*dir-10,-44,20,88)]:
			draw_rect(r,Color("66756c")); draw_rect(r,PENCIL,false,2.)
			hatch(r,5.,.57)
		for x in range(145,174,4): edge(Vector2(dir*x,22),Vector2(dir*(x+3),36),PENCIL)
	for ring in [[116,Color("324747")],[111,Color("758273")],[106,Color("324747")],[99,Color("b7a16d")],[93,Color("203637")],[88,Color("e7dcc0")]]:
		draw_circle(Vector2.ZERO,ring[0],ring[1],true,-1,true)
	for i in 60:
		var step=Vector2.UP.rotated(TAU*i/60.)
		draw_line(step*79.,step*(69. if i%5==0 else 74.),Color(PENCIL,.72),1.9 if i%5==0 else .85,true)
		if i%15==0:
			draw_circle(step*103.,4.,Color("362e25"))
			draw_line(step*103.-step*3.,step*103.+step*3.,Color("a89577"),1.,true)
	letter(Vector2(-45,-39),"槐 荫",15,BLUE,Type.DISPLAY,90,HORIZONTAL_ALIGNMENT_CENTER)
	for i in 5:
		var x=-74.+i*30.
		var drum=Rect2(x,-26,28.,42)
		draw_rect(drum,RED if i==4 else Color("1b2629"))
		var glyph="—" if number=="" else str(red) if i==4 else number[i]
		letter(Vector2(x,7),glyph,29 if number!="" else 18,PAPER,Type.INDEX,28,HORIZONTAL_ALIGNMENT_CENTER)
		rule(x,x+28.,-21,Color("ffffff37"))
	for i in 8:
		var u=Vector2.UP.rotated(i*PI/4.)
		edge(Vector2(-21,40)+u*4,Vector2(-21,40)+u*13,RED,4.)
	draw_circle(Vector2(-21,40),4.,RED)
	letter(Vector2(8,48),"m³",23,BLUE,Type.INDEX)
	draw_set_transform(Vector2.ZERO)
