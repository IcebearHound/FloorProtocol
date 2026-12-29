extends Control
## Two small silver prints on the glass. The negative underneath is left
## intact. All distances are in print space, including the punched edges.
const Ink=preload("res://scripts/registry_skin.gd")
const PAPER=Color("e0d1ad")
const SOOT=Color("141518")
const SILVER=Color("9db4ad")
const RED=Color("8b281f")
const PLATE=Vector2(360.,212.)
var first=false
var subjects=""
var lift=0.
var t=-1.

func setup(before: bool,names: Array):
	first=before
	subjects="  /  ".join(names)
	name="Before" if first else "After"
	mouse_filter=MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	present(0.,-1.)

func present(age: float,stamp: float):
	var next=smoothstep(0.,.43,age)
	if next==lift and t==stamp: return
	lift=next
	t=stamp
	modulate.a=lift
	queue_redraw()

func dot(at: Vector2,r: float,dye: Color):
	draw_circle(at,r,dye,true,-1.,true)

func thread(a: Vector2,b: Vector2,dye: Color,w:=1.):
	draw_line(a,b,dye,w,true)

func person(x: float,d: float,drop: float):
	# The two people are in profile. You can count the lit handsets.
	var at=Vector2(x,80.)
	var edge=Vector2(d,0.)
	var palm=at+edge*57.+Vector2(-d*34.,56.)*drop+Vector2.DOWN*13.
	var elbow=at+edge*34.+Vector2.DOWN*66.
	var rim=Color("67746e")
	thread(at+Vector2.DOWN*7.,at+Vector2.DOWN*55.,SOOT,21.)
	draw_colored_polygon(PackedVector2Array([
		at+Vector2(-d*44.,84.),at+Vector2(-d*40.,48.),at+Vector2(-d*14.,29.),
		at+Vector2(d*19.,37.),at+Vector2(d*33.,84.)]),SOOT)
	thread(at+edge*14.+Vector2.DOWN*46.,elbow,rim,19.)
	thread(at+edge*14.+Vector2.DOWN*46.,elbow,SOOT,17.)
	thread(elbow,palm,rim,15.)
	thread(elbow,palm,SOOT,12.)
	dot(elbow,9.,SOOT)
	dot(at+Vector2.UP*5.,24.,SOOT)
	dot(at+edge*5.+Vector2.DOWN*5.,18.,SOOT)
	draw_colored_polygon(PackedVector2Array([at+edge*18.-Vector2.DOWN*11.,at+edge*29.+Vector2.DOWN*5.,at+edge*16.+Vector2.DOWN*10.]),SOOT)
	thread(at+edge*19.-Vector2.DOWN*10.,at+edge*28.+Vector2.DOWN*5.,rim,1.4)
	thread(at+edge*10.+Vector2.DOWN*21.,at+edge*20.+Vector2.DOWN*15.,rim,1.2)
	var shine=Color("bfded4").lerp(Color("46504c"),drop)
	dot(at+edge*17.-Vector2.DOWN*3.,1.6,shine)
	if drop>.89: return
	draw_rect(Rect2(palm.x-6.,palm.y-24.,12.,32.),SOOT)
	thread(palm-edge*5.-Vector2.DOWN*22.,palm-edge*5.+Vector2.DOWN*5.,shine,3.)
	for i in 3:
		thread(palm+edge*7.-Vector2.DOWN*i*4.,palm+edge*3.-Vector2.DOWN*(i*4.+1.5),rim,2.)

func photographer():
	# A neck uncurls into the space between the two ordinary screens.
	# The aperture blinks a fraction *after* the body has stopped moving.
	var rise=smoothstep(.54,1.93,t)
	if rise<.005: return
	var tip=Vector2(180.+9.*sin(t*2.31)*(1.-rise),135.-75.*rise)
	var spine=Vector2(179.,156.)
	thread(spine,tip,SOOT,17.)
	dot(tip,21.,SOOT)
	dot(tip+Vector2(1.,12.),16.,SOOT)
	for side in [-1.,1.]:
		var joint=Vector2(180.+35.*side,158.-44.*rise)
		thread(tip.lerp(spine,.4),joint,SOOT,15.)
		thread(joint,Vector2(180.+41.*side,163.),SOOT,11.)
		draw_arc(tip,19.,-.81*PI*side,-.49*PI*side,13,Color("a18b6c"),1.2,true)
		var eye=tip+Vector2(8.*side,1.)
		dot(eye,2.6,PAPER)
		dot(eye+Vector2(0.,1.),1.8,SOOT)
	var up=smoothstep(1.58,2.56,t)
	if up<.001: return
	var lens=Vector2(180.,129.-70.*up)
	var phone=Rect2(lens-Vector2(18.,11.),Vector2(36.,minf(61.,164.-lens.y+11.)))
	draw_rect(phone,SOOT)
	draw_rect(phone,Color("968875"),false,1.6,true)
	for side in [-1.,1.]:
		var wrist=lens+Vector2(23.*side,31.)
		thread(Vector2(180.+40.*side,157.),wrist,SOOT,10.)
		for j in 5:
			var nail=lens+Vector2(side*(10.+absf(j-2)*2.),8.+j*4.9)
			thread(wrist+Vector2(side*1.,(j-4)*4.),nail,Color("a99272"),2.7)
			dot(nail,1.63,PAPER)
	dot(lens,8.6,Color("897565"))
	dot(lens,7.,Color("210e0e"))
	var blink=1.-smoothstep(.01,.116,absf(t-3.17))
	thread(lens-Vector2(5.,0.),lens+Vector2(5.,0.),PAPER,6.-5.6*blink)
	dot(lens+Vector2(1.5,0.),2.9,SOOT)
	dot(lens+Vector2(2.7,-1.2),1.1,Color("ffdfb0"))

func finder(x: float,y: float,colour: Color):
	for h in [-1.,1.]:
		for v in [-1.,1.]:
			var corner=Vector2(x+32.*h,y+35.*v)
			thread(corner,corner-Vector2(11.*h,0.),colour,1.8)
			thread(corner,corner-Vector2(0.,11.*v),colour,1.8)

func _draw():
	if lift<=0.: return
	var k=minf(1.56,minf((size.x-14.)/PLATE.x,(size.y-16.)/PLATE.y))
	if k<=0.: return
	var mid=Vector2(size.x-PLATE.x*k*.5-7. if first else PLATE.x*k*.5+7.,size.y*(1.5-lift))
	var angle=-.021 if first else .018
	draw_set_transform(mid-(PLATE*.5*k).rotated(angle),angle,Vector2.ONE*k)
	draw_rect(Rect2(Vector2(2.,5.),PLATE),Color("00000083"))
	draw_rect(Rect2(Vector2.ZERO,PLATE),PAPER)
	draw_rect(Rect2(9.,8.,342.,160.),SOOT)
	for i in 24:
		var z=i/23.
		var width=336.-8.*i
		var bg=Color("273232").lerp(SILVER,z)
		draw_rect(Rect2(180.-width*.5,11.+i*.55,width,154.-i),bg)
	for i in 7:
		var x=48.+i*44.
		thread(Vector2(x,11.),Vector2(x-8.,164.),Color("1b292664"),2.)
	draw_arc(Vector2(180.,78.),64.,PI,TAU,36,Color("d6ccae66"),2.,true)
	if not first: photographer()
	person(62.,1.,0.)
	person(298.,-1.,smoothstep(.01,.45,t))
	for i in 76:
		var pt=Vector2(15.+fposmod(i*85.531,325.),13.+fposmod(i*41.73,146.))
		thread(pt,pt+Vector2(1.+(i%7),0.),Color("e5dbb236"))
	for i in 15:
		draw_rect(Rect2(12.,14.+10.*i,5.,5.),PAPER)
		draw_rect(Rect2(343.,14.+10.*i,5.,5.),PAPER)
	var count=3 if t>=1.77 else 2
	if not first and t<0.:
		draw_rect(Rect2(18.,11.,324.,153.),Color("141618dc"))
		draw_string(Ink.BODY,Vector2(18.,94.),"请对面的人收起手机",HORIZONTAL_ALIGNMENT_CENTER,324.,21,PAPER)
	else:
		finder(62.,78.,SILVER)
		finder(298.,78.,SILVER)
		if count==3: finder(180.,62.,Color("ff8a65"))
		if t>=0. and t<.46:
			var h=76.*(1.-smoothstep(.18,.46,t))
			for y in [11.,164.-h]: draw_rect(Rect2(18.,y,324.,h),SOOT)
		if t>2.57 and t<2.91:
			draw_rect(Rect2(18.,11.,324.,153.),Color(1.,.81,.56,.19*sin((t-2.57)*PI/.34)))
	var caption=subjects if first else "第 3 份送到 101" if t>2.65 else "等候冲印"
	var mark="%02d 人"%count if first or t>=0. else "重拍"
	draw_string(Ink.BODY,Vector2(14.,198.),caption,HORIZONTAL_ALIGNMENT_LEFT,244.,18,SOOT)
	draw_rect(Rect2(270.,174.,76.,31.),RED,false,1.7,true)
	draw_string(Ink.BODY,Vector2(270.,196.),mark,HORIZONTAL_ALIGNMENT_CENTER,76.,18,RED)
