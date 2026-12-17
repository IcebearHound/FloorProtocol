extends Control
## One condensation mask viewed through the pane. The person on the other
## side does not copy the writing. A different memory answers the telephone.
const BOOTH=preload("res://assets/fieldwork/exchange_night.png")
const HAND=preload("res://assets/fieldwork/behind_glass.png")
const SIGN=[
	[[20,9],[47,8],[88,6]],[[56,9],[47,17],[41,22]],
	[[27,22],[28,52]],[[28,21],[47,20],[68,19],[74,20],[72,52]],
	[[32,31],[69,29]],[[29,42],[61,39]],[[31,52],[53,51],[71,50]],
	[[42,52],[31,66],[15,78]],[[42,62],[56,61],[74,59],[60,74],[36,87],[13,94]],
	[[32,66],[50,77],[73,85],[90,88]],
	[[175,7],[160,13],[118,22]],[[109,40],[147,38],[193,34]],
	[[151,17],[152,45],[151,93]],[[149,40],[137,57],[121,74],[104,86]],
	[[154,42],[166,57],[180,71],[195,78]]
]
const INK=Color("051013")
var office=false
var view: SubViewport
var glass: ShaderMaterial
var amount=0.
var time=0.
var last_ink=-1

func install(pane: MeshInstance3D,inside: bool):
	office=inside; glass=pane.material_override
	view=SubViewport.new(); view.name="DoubleExposure"
	view.size=Vector2i(960,712); view.transparent_bg=true; view.disable_3d=true
	pane.add_child(view); size=Vector2(view.size); view.add_child(self)
	glass.set_shader_parameter("second_exposure",view.get_texture())
	glass.set_shader_parameter("booth",office)
	refresh(0.,false,0.)

func refresh(t: float,looking: bool,delta: float):
	if looking and t>.36: time=minf(3.75,time+delta)
	if not looking and t<.1: time=0.
	amount=smoothstep(.08,.84,t)
	glass.set_shader_parameter("reveal",amount)
	var frame=int(time*36.)
	if frame==last_ink: return
	last_ink=frame
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	queue_redraw()

func oval(at: Vector2,radius: Vector2,color: Color,roll=0.):
	draw_set_transform(at,roll,radius)
	draw_circle(Vector2.ZERO,1.,color,true,-1.,true)
	draw_set_transform(Vector2.ZERO)

func shadow(at: Vector2):
	# Backlit hair, collar, shoulders.
	oval(at+Vector2(-11,126),Vector2(140,69),INK,-.16)
	draw_rect(Rect2(at+Vector2(-123,122),Vector2(244,290)),INK)
	oval(at+Vector2(-8,57),Vector2(44,56),INK)
	oval(at,Vector2(64,81),INK,-.09)
	oval(at+Vector2(9,-17),Vector2(63,74),INK,-.29)
	if not office:
		oval(at+Vector2(-53,41),Vector2(36,104),INK,.04)
		oval(at+Vector2(55,42),Vector2(34,108),INK,-.17)
	for i in 13:
		oval(at+Vector2(42-i*6,-72+10*sin(i*3.5)),Vector2(13,11),INK,.46)

func handset():
	draw_texture_rect_region(BOOTH,Rect2(316,163,644,433),Rect2(Vector2(0,BOOTH.get_height()*.5),Vector2(BOOTH.get_width()*.5,BOOTH.get_height()*.5)))
	draw_rect(Rect2(457,190,494,234),Color("be863f77"))
	for i in 7: draw_rect(Rect2(449,201+30*i,490,3),Color("301e178a"))
	shadow(Vector2(835,318))
	var rise=smoothstep(.31,1.39,time)
	var cup=Vector2(610,459).lerp(Vector2(763,327),rise)
	var axis=Vector2(63,4).lerp(Vector2(14,62),rise)
	var hand=cup-Vector2(18,-12)
	draw_line(Vector2(711,518),hand,INK,47.,true)
	oval(hand,Vector2(28,37),INK,-.53)
	draw_line(cup-axis,cup+axis,INK,24.,true)
	for end in [-1,1]: oval(cup+axis*end,Vector2(24,20),INK)
	var last=cup+axis
	for i in 43:
		var u=i/42.
		var p=(cup+axis).lerp(Vector2(559,539),u)
		p+=Vector2(5.*sin(101.*u),sin(PI*u)*77.)
		draw_line(last,p,INK,4.,true); last=p
	for i in [340,455,923]: draw_rect(Rect2(i,145,24,487),Color("041014"))

func write_name():
	var index=SIGN.size()*smoothstep(.0,3.62,time)
	for i in SIGN.size():
		if index<i: break
		var points=SIGN[i]
		var start=Vector2(316,236)
		var total=points.size()-1
		for j in total:
			var span=clampf((index-i)*total-j,0.,1.)
			if span<=0.: break
			var a=start+Vector2(points[j][0],points[j][1])*1.75
			var b=start+Vector2(points[j+1][0],points[j+1][1])*1.75
			b=a.lerp(b,span)
			var r=4.+.69*sin(i+3*j)
			draw_line(a,b,Color("d1eaea"),r*2.,true)
			for end in [a,b]: draw_circle(end,r,Color("d1eaea"),true,-1.,true)
			if span<1. and time<3.54: draw_circle(b,r*1.43,Color.WHITE,true,-1.,true)
func _draw():
	if office:
		handset()
	else:
		shadow(Vector2(769,322))
		draw_texture_rect(HAND,Rect2(202,257,117,147),false,Color(1.,1.,1.,.58))
		write_name()
