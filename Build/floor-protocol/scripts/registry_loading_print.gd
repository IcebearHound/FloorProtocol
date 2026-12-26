extends Control
## Four relief prints share one paper size. Only the ink on the moving
## layer is re-recorded between frames; no camera, texture or shader pass.
const Visual=preload("res://scripts/registry_skin.gd")
const Lookout=preload("res://scripts/registry_lookout.gd")
const OFFSET=Vector2(773,111)
const PAPER=Color("eddec1")
const SOOT=Color("191b20")
const STEEL=Color("36363a")
const LIGHT=Color("ffd69c")
const SIGNAL=Color("ff7955")
var destination="home":
	set(value):
		if destination==value: return
		destination=value
		queue_redraw()
		if is_node_ready(): restart()
var moving=Control.new()
var clock=0.
var frame=-1

func _ready():
	mouse_filter=MOUSE_FILTER_IGNORE
	position=OFFSET; size=Vector2(536,678); clip_contents=true
	moving.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(moving); moving.size=size
	moving.draw.connect(impression)
	visibility_changed.connect(restart)
	restart()

func restart():
	clock=0.; frame=-1
	set_process(is_visible_in_tree())
	moving.queue_redraw()

func _process(delta: float):
	clock+=delta
	var next=int(clock*20.)
	if frame!=next:
		frame=next; moving.queue_redraw()

func face(points: Array,ink: Color):
	draw_colored_polygon(PackedVector2Array(points),ink)

func box(x: float,y: float,w: float,h: float,ink: Color):
	draw_rect(Rect2(x,y,w,h),ink)

func _draw():
	var title="槐荫里   /   住宅立面"
	var plate="01"
	match destination:
		"intake":
			title="SAFE-07   /   转运列车"; plate="02"
			train()
		"metro":
			title="地铁站台   /   到站列车"; plate="04"
			underground()
		"facility":
			title="设施区   /   电梯前厅"; plate="03"
			lift()
		_:
			tower()
	var ink=SOOT if plate=="01" else PAPER
	for i in range(2,630,4): box(0,i,536,1,Color(SOOT,.045))
	draw_string(Visual.INDEX,Vector2(23,43),"PL.  "+plate,HORIZONTAL_ALIGNMENT_LEFT,-1,20,ink)
	draw_line(Vector2(22,635),Vector2(514,635),Color(ink,.75),1.)
	draw_string(Visual.BODY,Vector2(22,662),title,HORIZONTAL_ALIGNMENT_LEFT,-1,16,ink)
	draw_string(Visual.INDEX,Vector2(400,662),"FIG.  "+plate+"—A",HORIZONTAL_ALIGNMENT_RIGHT,114,17,ink)

func skyline(ground: float,ink: Color):
	for i in 12:
		var x=45*i-3
		var height=39+(i*71)%107
		box(x,ground-height,46,height,ink)
		box(x+8,ground-height-8,17,9,ink)
		if i%3==0: box(x+25,ground-height-29,1,30,ink)
		for j in 7:
			if (j*14+i)%5>1: continue
			box(x+7+(j%3)*11,ground-height+9+int(j/3.)*10,6,4,Color(PAPER,.28))

func tower():
	box(0,0,536,678,Color("c8664c"))
	draw_circle(Vector2(392,149),93,Color("efae73"),true,-1,true)
	skyline(489,Color("ad5746"))
	skyline(572,Color("95493e"))
	face([Vector2(0,572),Vector2(536,572),Vector2(536,629),Vector2(0,629)],Color("b65743"))
	face([Vector2(76,520),Vector2(335,609),Vector2(536,583),Vector2(536,521),Vector2(450,521)],Color("713936"))
	# The viewpoint is shared with the inverse projection in NightWindows.
	var corner=Lookout.CORNER-OFFSET
	var u=Lookout.FRONT; var v=Lookout.SIDE; var h=Vector2(0,392)
	var front=Color("403b3a"); var side=Color("28272b"); var lit=Color("e2c693")
	face([corner+u,corner,corner+h,corner+u+h],front)
	face([corner,corner+v,corner+v+h,corner+h],side)
	face([corner+u,corner+u+v,corner+v,corner],Color("a39078"))
	for line in [[corner+u,corner],[corner,corner+v],[corner+u,corner+u+v],[corner+v,corner+u+v]]:
		draw_line(line[0],line[1],Color("716252"),5,true)
		draw_line(line[0]-Vector2(0,3),line[1]-Vector2(0,3),PAPER,1.8,true)
	var p=corner+u*.5+v*.2
	var a=u*.28; var b=v*.36; var up=Vector2(0,-37)
	face([p+a,p,p+up,p+a+up],front); face([p,p+b,p+b+up,p+up],side)
	face([p+up+a,p+up,p+up+b,p+up+a+b],lit)
	var door=p+a*.09
	face([door,door+a*.29,door+a*.29+up*.8,door+up*.8],SOOT)
	for i in 4:
		var q=p+a*.54+up*(.31+i*.105)
		draw_line(q,q+a*.34,SOOT,2,true)
	var aerial=p+up+a*.7+b*.7
	draw_line(aerial,aerial-Vector2(0,42),side,2,true)
	for j in 3:
		var top=aerial-Vector2(0,20+j*8)
		draw_line(top-Vector2(14,-4),top+Vector2(11,-3),side,1.3,true)
	for i in 3:
		var vent=corner+v*.76+u*(.12+i*.085)
		box(vent.x,vent.y-16,9,16,side); box(vent.x-2,vent.y-17,13,3,front)
		box(vent.x-2,vent.y-18,13,1,lit)
	for floor_index in 11:
		var floor_at=corner+Vector2(0,12+floor_index*34)
		draw_line(floor_at+u,floor_at,Color("92816e"),2,true)
		draw_line(floor_at,floor_at+v,Color("635951"),1.3,true)
		for column in 12:
			var front_pane=column<8
			var axis=u/8. if front_pane else v/4.
			var q=floor_at+axis*(column%8+.22)+Vector2(0,6)
			var w=axis*.61; var down=Vector2(0,19)
			var cell=Vector2i(column,floor_index)
			var glow=lit if front_pane else Color("927d68")
			var ink=SIGNAL if cell==Lookout.START else glow if Lookout.illuminated(cell) else SOOT
			face([q,q+w,q+w+down,q+down],ink)
			draw_line(q+w*.56,q+w*.56+down,front if front_pane else side,1.1,true)
			if (floor_index*5+column)%4==0:
				draw_line(q+down*.38,q+down*.38+w,side,2.,true)
	for edge in [corner+u,corner+v,corner]:
		draw_line(edge,edge+h,Color("17151b"),3.,true)
		draw_line(edge+Vector2(2,0),edge+h+Vector2(2,0),Color("84766a"),1.,true)

func train():
	var sky=Color("b4533f")
	var far=Color("8d453c")
	var rail=Color("362c2f")
	box(0,0,536,678,sky)
	draw_circle(Vector2(384,192),100,Color("e5b479"),true,-1,true)
	skyline(366,far)
	for i in 2:
		var mast=92+i*386
		box(mast,86,8,293,rail); box(mast-3,78,14,18,rail)
		box(mast-41,115,102,6,rail)
		draw_line(Vector2(mast,156),Vector2(mast+51,120),rail,4,true)
		for j in 3: box(mast-31+j*34,103,5,13,rail)
	for i in 3:
		var wire=PackedVector2Array()
		for j in 33:
			var x=j*17.
			wire.append(Vector2(x,105.+sin(clampf((x-60-i*34)/386.,0.,1.)*PI)*(38+i*17)))
		draw_polyline(wire,rail,1.5,true)
	# The car sides recede to the left, behind the platform signal.
	var nose=Color("dec9a2"); var side=Color("8f806b")
	box(0,443,536,235,rail)
	for i in 2:
		var x=290.+i*153.
		face([Vector2(x,486),Vector2(x+7,486),Vector2(x+50,628),Vector2(x+38,628)],SOOT)
		draw_line(Vector2(x,486),Vector2(x+39,627),Color("ae9273"),2.,true)
	for i in 8:
		var y=479.+i*i*2.9
		draw_line(Vector2(230,y),Vector2(535,y+11),SOOT,5,true)
	face([Vector2(0,330),Vector2(302,230),Vector2(302,494),Vector2(0,422)],side)
	face([Vector2(0,332),Vector2(302,235),Vector2(302,271),Vector2(0,344)],STEEL)
	face([Vector2(0,393),Vector2(302,411),Vector2(302,444),Vector2(0,405)],SIGNAL)
	for i in 9:
		var x=8.+i*17.+i*i*1.52
		var w=12.+2.7*i
		var y=351.-x*.22; var foot=386.+x*.035
		face([Vector2(x,y),Vector2(x+w,y-w*.22),Vector2(x+w,foot+w*.035),Vector2(x,foot)],SOOT)
		draw_line(Vector2(x+w*.38,y),Vector2(x+w*.38,foot),Color("675747"),1.)
		if i%3==1: draw_line(Vector2(x-4,y-11),Vector2(x-4,foot+26),STEEL,2.)
	box(294,437,185,68,SOOT)
	face([Vector2(280,495),Vector2(280,256),Vector2(302,230),Vector2(453,230),Vector2(477,255),Vector2(477,495)],nose)
	box(280,407,197,32,SIGNAL); box(280,465,197,20,STEEL)
	box(295,259,167,130,SOOT)
	box(301,285,70,97,rail); box(379,285,77,97,rail)
	face([Vector2(301,285),Vector2(364,285),Vector2(301,355)],Color(PAPER,.08))
	draw_line(Vector2(390,382),Vector2(435,339),SOOT,4,true)
	draw_string(Visual.INDEX,Vector2(300,278),"HY   /   07",HORIZONTAL_ALIGNMENT_CENTER,157,17,LIGHT)
	for x in [312,445]:
		draw_circle(Vector2(x,423),14.,SOOT)
		draw_circle(Vector2(x,423),9.,LIGHT)
	box(347,477,61,23,SOOT); box(365,478,25,16,STEEL)
	face([Vector2(0,400),Vector2(242,487),Vector2(242,560),Vector2(0,460)],SOOT)
	face([Vector2(0,463),Vector2(334,609),Vector2(334,630),Vector2(0,630)],Color("564642"))
	draw_line(Vector2(0,477),Vector2(325,627),PAPER,5,true)
	box(52,214,7,254,rail)
	box(33,210,45,91,SOOT)
	for y in [234,276]: draw_circle(Vector2(55,y),14.,STEEL)

func underground():
	# Platform edge, tiled concourse and a route board in front of a
	# side-on train. A single passenger is visible only in the glass.
	var tile=Color("406268")
	var enamel=Color("a2b9ac")
	var petrol=Color("213437")
	var pane=Color("324d50")
	box(0,0,536,678,petrol)
	for y in [63,83,103,123]: box(0,y,536,2,Color("4c605c"))
	for x in [122,360]:
		box(x,61,7,133,SOOT)
		box(x,61,2,133,tile)
	for i in 4:
		box(6+i*140,84,117,9,Color("bcd8bf"))
		box(6+i*140,93,117,3,Color(PAPER,.25))
	# The platform sign hides the fluorescent strip behind it.
	box(79,109,335,81,SOOT)
	box(85,115,68,69,Color("c15c43"))
	draw_string(Visual.INDEX,Vector2(84,170),"07",HORIZONTAL_ALIGNMENT_CENTER,68,49,PAPER)
	draw_string(Visual.BODY,Vector2(169,148),"站 台",HORIZONTAL_ALIGNMENT_LEFT,-1,25,PAPER)
	draw_string(Visual.INDEX,Vector2(170,173),"PLATFORM",HORIZONTAL_ALIGNMENT_LEFT,-1,17,enamel)
	draw_line(Vector2(310,149),Vector2(381,149),PAPER,6.)
	draw_polyline(PackedVector2Array([Vector2(360,128),Vector2(382,149),Vector2(360,170)]),PAPER,6.,true)
	box(0,203,536,23,tile)
	box(0,211,536,258,enamel)
	box(0,219,536,18,petrol)
	box(0,404,536,10,tile)
	box(0,418,536,25,Color("aa583d"))
	box(0,460,536,12,SOOT)
	for x in [-36,351]:
		box(x,258,214,122,petrol)
		box(x+7,265,200,108,pane)
		box(x+7,265,200,7,Color(PAPER,.58))
		box(x+7,334,200,2,Color(enamel,.35))
		for j in 2: box(x+33+141*j,273,5,100,petrol)
		face([Vector2(x+60,265),Vector2(x+130,265),Vector2(x+56,373),Vector2(x+8,373),Vector2(x+8,342)],Color(PAPER,.09))
	for x in [231,306]:
		box(x-37,246,75,222,petrol)
		box(x-34,250,68,214,Color("73918a"))
		box(x-28,263,56,104,SOOT)
		box(x-24,267,48,95,pane)
		box(x-24,267,48,6,Color(PAPER,.58))
		box(x-34,404,68,10,tile)
		box(x-34,418,68,25,Color("aa583d"))
	# His reflection has no one standing opposite.
	draw_circle(Vector2(304,313),13.,SOOT)
	face([Vector2(282,362),Vector2(285,335),Vector2(300,325),Vector2(308,325),Vector2(326,334),Vector2(330,362)],SOOT)
	box(282,310,48,2,Color(enamel,.22))
	box(0,477,536,150,Color("385053"))
	for i in 9:
		var x=16.+63.*i
		draw_line(Vector2(x,476),Vector2(x+(i-4)*46,627),petrol,2.)
	for y in [487,518,556,608]: box(0,y,536,2,petrol)
	box(0,489,536,12,Color("c88857"))
	for i in 33: box(i*17,491,14,6,LIGHT)
	for x in [113,385]:
		face([Vector2(x,480),Vector2(x+45,480),Vector2(x+67,618),Vector2(x+7,618)],Color(enamel,.1))
	# Structural column on the near platform.
	box(23,71,69,488,petrol); box(25,71,50,488,tile)
	for i in 14: box(25,82+34*i,50,2,Color(petrol,.55))
	box(21,63,73,27,SOOT); box(21,522,73,42,SOOT)
	box(36,222,28,102,petrol)
	for y in [242,273,304]: draw_circle(Vector2(50,y),7,STEEL)
	face([Vector2(21,564),Vector2(94,564),Vector2(155,627),Vector2(54,627)],Color(SOOT,.5))

func lift():
	box(0,0,536,678,Color("382d2d"))
	face([Vector2(0,0),Vector2(536,0),Vector2(460,111),Vector2(76,111)],Color("483831"))
	face([Vector2(0,0),Vector2(78,110),Vector2(78,540),Vector2(0,620)],Color("815043"))
	face([Vector2(536,0),Vector2(458,110),Vector2(458,540),Vector2(536,620)],Color("603b34"))
	for i in 3:
		box(161+i*76,53,64,9,Color("e6b777"))
	box(78,110,380,437,Color("ad674d"))
	box(110,151,312,395,STEEL); box(119,160,294,386,SOOT)
	box(205,117,126,26,SOOT)
	draw_string(Visual.INDEX,Vector2(211,139),"07",HORIZONTAL_ALIGNMENT_CENTER,41,23,LIGHT)
	box(429,322,20,54,SOOT); draw_circle(Vector2(439,358),5,SIGNAL)
	face([Vector2(0,621),Vector2(78,542),Vector2(458,542),Vector2(536,621),Vector2(536,629),Vector2(0,629)],Color("735044"))
	for i in 5:
		var y=543.+i*i*5.
		draw_line(Vector2(0,y),Vector2(536,y),Color(SOOT,.6),2.)
	for i in 7:
		var x=95.+57.*i
		draw_line(Vector2(x,544),Vector2(x+(i-3)*28,628),Color(SOOT,.6),2.)
	box(117,536,298,7,Color("be9d73"))

func impression():
	match destination:
		"metro":
			var at=Vector2(50,304)
			moving.draw_circle(at,13.+sin(clock*3.)*2.,Color("a4dabb",.2))
			moving.draw_circle(at,7.,Color("a4dabb"))
			var x=560.-fposmod(clock*167.,730.)
			for pane in [Rect2(92,265,79,108),Rect2(207,267,48,95),Rect2(282,267,48,95),Rect2(358,265,178,108)]:
				for step in 3:
					var reflection=pane.intersection(Rect2(x+step*24.,265,14,108))
					if reflection.has_area(): moving.draw_rect(reflection,Color(PAPER,.24-.07*step))
			for j in 7:
				var light=pow(.5+.5*cos(clock*6.-j),4.)
				moving.draw_rect(Rect2(170+j*16,559,11,4),Color(LIGHT,.12+.88*light))
		"intake":
			var at=Vector2(55,234)
			var ink=SIGNAL
			moving.draw_circle(at,22.+sin(clock*3.)*4.,Color(ink,.17))
			moving.draw_circle(at,10.,ink)
			for i in 9:
				var x=8.+i*17.+i*i*1.52
				var y=351.-x*.22
				var phase=fposmod(clock*.55-i*.10,1.)
				var light=Color(LIGHT,.12+.75*pow(1.-phase,4.))
				var w=8.+2.7*i
				var foot=384.+x*.035
				moving.draw_colored_polygon(PackedVector2Array([Vector2(x+2,y+3),Vector2(x+w+2,y+3-w*.22),Vector2(x+w+2,foot+w*.035),Vector2(x+2,foot)]),light)
			for x in [312,445]:
				moving.draw_circle(Vector2(x,423),19,Color(LIGHT,.26))
				var drift=sin(clock*2.)*4.
				moving.draw_colored_polygon(PackedVector2Array([Vector2(x-6,423),Vector2(x+6,423),Vector2(x+84+drift,615),Vector2(x-8+drift,615)]),Color(LIGHT,.14))
		"facility":
			var gap=5.+43.*smoothstep(.15,1.65,clock)
			moving.draw_rect(Rect2(266-gap,169,gap*2.,366),LIGHT)
			moving.draw_colored_polygon(PackedVector2Array([Vector2(266-gap,542),Vector2(266+gap,542),Vector2(266+gap*2.,627),Vector2(266-gap*2.,627)]),Color(LIGHT,.55))
			for sign_x in [-1.,1.]:
				var x=266.+sign_x*gap
				moving.draw_rect(Rect2(130 if sign_x<0 else x,169,136-gap,366),Color("574641"))
				moving.draw_line(Vector2(x,169),Vector2(x,535),PAPER,3.)
				for offset in [7,13,24]:
					moving.draw_line(Vector2(x+sign_x*offset,170),Vector2(x+sign_x*offset,535),Color("8f735c"),1.)
			for i in 7:
				moving.draw_circle(Vector2(254+11*i,130),3.,LIGHT if i==int(clock*5.)%7 else Color("776050"))
		_:
			var aerial=Lookout.CORNER-OFFSET+Lookout.FRONT*.696+Lookout.SIDE*.452-Vector2(0,79)
			var pulse=pow(.5+.5*cos(clock*2.5),5.)
			moving.draw_circle(aerial,3.+pulse*5.,Color(SIGNAL,.35))
			moving.draw_circle(aerial,2.3,Color(PAPER,.6+.4*pulse))
			for i in 6:
				var cell=Vector2i((i*7+1)%8,(i*5+1)%11)
				var t=fposmod(clock*.125+i*.166,1.)
				if t>.3 or Lookout.illuminated(cell): continue
				var point=Lookout.center(cell)-OFFSET
				var w=Lookout.FRONT*.035
				var h=Vector2(0,8)
				moving.draw_colored_polygon(PackedVector2Array([point-w-h,point+w-h,point+w+h,point-w+h]),Color(LIGHT,.78*sin(PI*t/.3)))
				moving.draw_line(point-h,point+h,STEEL,1.)
