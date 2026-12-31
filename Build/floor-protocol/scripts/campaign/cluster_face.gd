extends Node2D
## Backlit face of the physical dials. Texture width is fixed at 1024;
## height follows the aperture, not the aspect ratio of the game window.
const Type=preload("res://scripts/registry_skin.gd")
const Power=preload("res://scripts/campaign/ride_power.gd")
const START=PI*.76
const ARC=PI*1.48
const RED=Color("ff4638")
const DARK=Color("090b10")
var classic=false
var speed=-1
var rpm=0
var gear=""
var fuel=0
var sport=false
var paper: Color
var accent: Color

func sample(v,level: float) -> bool:
	var m=v.motion
	var kmh=roundi(absf(m.speed)*3.6)
	var revs=roundi(m.rpm/25.)*25
	var shift="P" if v.seats[0]==0 or (v.parking or v.locked) and not v.rolling() else "R" if m.speed<-.065 else str(m.gear)
	var tank=Power.percent(level)
	if speed==kmh and rpm==revs and gear==shift and fuel==tank and sport==v.boost: return false
	speed=kmh; rpm=revs; gear=shift; fuel=tank; sport=v.boost
	queue_redraw()
	return true

func lettering(centre: Vector2,text: String,height: float,tint: Color):
	var font=Type.INDEX
	var size=roundi(height)
	var span=font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	var base=centre+Vector2(-span*.5,size*.40)
	draw_string(font,base.round(),text,HORIZONTAL_ALIGNMENT_LEFT,-1,size,tint)

func dial(at: Vector2,r: float,tach: bool):
	# Satin rolled rim, recessed black plate, painted index and needle.
	draw_circle(at,r+4.,Color("050609"),true,-1.,true)
	draw_circle(at,r,Color("584940" if classic else "384252"),true,-1.,true)
	draw_arc(at,r-1.,PI,TAU,64,Color(paper,.78),3.,true)
	draw_circle(at,r-5.,DARK,true,-1.,true)
	draw_circle(at,.78*r,Color("1b191b" if classic else "111a26"),true,-1.,true)
	draw_arc(at,.91*r,START,START+ARC,92,Color(paper,.46),2.,true)
	if tach: draw_arc(at,.88*r,START+.875*ARC,START+ARC,20,RED,r*.083,true)
	var divisions=8 if tach else 9
	for tick in range(divisions*5+1):
		var major=tick%5==0
		var portion=tick/(5.*divisions)
		var radial=Vector2.from_angle(START+portion*ARC)
		var ink=RED if tach and portion>=.875 else paper
		draw_line(at+radial*r*(.74 if major else .82),at+radial*r*.91,ink,4.5 if major else 2.,true)
		if major:
			var mark=roundi(portion*(8. if tach else 180.))
			lettering(at+radial*r*.607,str(mark),r*(.231 if tach else .184),ink)
	lettering(at+Vector2.DOWN*r*.62,"RPM × 1000" if tach else "km/h",r*.154,paper)
	var value=rpm/8000. if tach else speed/180.
	var axis=Vector2.from_angle(START+ARC*clampf(value,0.,1.))
	var wing=axis.orthogonal()*r*.036
	var tail=at-axis*r*.19
	draw_line(tail+Vector2.DOWN*4.,at+axis*r*.88+Vector2.DOWN*4.,Color.BLACK,r*.066,true)
	draw_colored_polygon(PackedVector2Array([tail-wing,tail+wing,at+axis*r*.93]),Color("ff7633" if classic else "ff3831"))
	draw_line(at,at+axis*r*.82,Color("ffba74"),1.9,true)
	draw_circle(at,r*.108,paper,true,-1.,true)
	draw_circle(at,r*.081,Color("24252a"),true,-1.,true)

func fuel_scale(base: Vector2):
	var tone=RED if fuel<=Power.WARNING else accent
	lettering(base-Vector2.RIGHT*82.,"E",25.,tone)
	lettering(base+Vector2.RIGHT*82.,"F",25.,paper)
	var span=Vector2.RIGHT*63.
	draw_line(base-span,base+span,Color(paper,.24),10.,true)
	if fuel>0: draw_line(base-span,base-span+span*2.*fuel/100.,tone,10.,true)
	for i in range(1,4):
		var notch=base+span*(i*.5-1.)
		draw_line(notch-Vector2.DOWN*6.,notch+Vector2.DOWN*6.,DARK,3.,true)

# The Shū has a 63 mm slot, not room for two legible round clocks.
func sports_strip(mid: Vector2):
	for i in 32:
		var foot=mid+Vector2(-278.+i*5.,5.)
		var tone=RED if i>=28 else accent
		var fill=tone if rpm>i*250 else Color(tone,.25)
		draw_line(foot,foot+Vector2(9.,-18.-i),fill,3.6,true)
	lettering(mid+Vector2(-196.,30.),"%d RPM"%rpm,27.,paper)
	lettering(mid+Vector2(-30.,-9.),str(speed),100.,paper)
	lettering(mid+Vector2(-30.,44.),"km/h",23.,paper)
	lettering(mid+Vector2(65.,0.),gear,66.,RED if rpm>=7000 else accent)
	lettering(mid+Vector2(200.,-16.),"%d%%"%fuel,44.,paper)
	fuel_scale(mid+Vector2(200.,27.))

func _draw():
	var extent=get_viewport_rect().size
	var mid=extent*.5
	paper=Color("ffebc2" if classic else "e6f4ff")
	accent=Color("ffb34f" if classic or sport else "55deff")
	draw_rect(Rect2(Vector2.ZERO,extent),Color("121012" if classic else "080e19"))
	if extent.y<220.:
		sports_strip(mid)
	else:
		var radius=minf(extent.x*.109,extent.y*.435)
		var offset=Vector2.RIGHT*extent.x*.201
		var centre=mid+Vector2.DOWN*extent.y*.029
		dial(centre-offset,radius,true)
		dial(centre+offset,radius,false)
		# Reserve a fixed column for gear even at three digits.
		lettering(mid+Vector2(-22.,-30.),str(speed),87.,paper)
		lettering(mid+Vector2(61.,-22.),gear,46.,RED if rpm>=7000 else accent)
		lettering(mid+Vector2(-22.,20.),"km/h",26.,paper)
		fuel_scale(mid+Vector2.DOWN*62.)
	# A soft falloff under the instrument hood, with no transparent mesh
	# competing with windscreens and door glass for draw order.
	var glare=Color("accee91b")
	var shade=Color(glare,0.)
	var edge=Vector2.DOWN*extent.y*.4
	draw_polygon(PackedVector2Array([Vector2.ZERO,Vector2.RIGHT*extent.x,Vector2.RIGHT*extent.x+edge,edge]),
		PackedColorArray([glare,glare,shade,shade]))
