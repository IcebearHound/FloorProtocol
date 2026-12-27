extends RefCounted
## The cinch is centred on the narrowest row of home_memory's gathered
## panels. Fittings share one mesh per rod, no followers or physics bodies.
const Form=preload("res://scripts/campaign/residential_mesh.gd")
const ROPE=Color("9d3023")
const WORN=Color("cc6045")
const BEAD=Color("eeaf60")
const TWINE=Color("f3c599")
const PIN=Color("965128")
const BELT=.62

static func eyelets(m,width: float,panel: float,side: float):
	# Leave a finger-width free by the wooden stop.
	for n in 5:
		var u=.16+.193*n
		var x=side*(width*.5-(u-.19)*panel)
		var ring=PackedVector3Array()
		for i in 13:
			var a=TAU*i/12.
			ring.append(Vector3(x,.032*cos(a)-.003,.031*sin(a)))
		m.sweep(ring,.0035,BEAD,Form.METAL,5)
		m.rod(Vector3(x,-.027,.012),Vector3(x,-.063,.018),.006,PIN,Form.METAL,6)

static func braid(m,centre: Vector3,r: float):
	for n in [-1,0,1]:
		var rope=PackedVector3Array()
		for i in 21:
			var a=TAU*i/20.
			rope.append(centre+Vector3(cos(a)*r,n*.014+.012*cos(a)+n*.004*sin(a),.036*sin(a)))
		m.sweep(rope,.009,ROPE if n==0 else WORN,Form.CLOTH,6)
	# A paler twisted thread runs through the red tie, picking up the sun.
	var thread=PackedVector3Array()
	for i in 19:
		var a=PI*i/18.
		thread.append(centre+Vector3(cos(a)*(r+.009),.012*cos(a)+.006*sin(8.*a),.045*sin(a)))
	m.sweep(thread,.0021,TWINE,Form.CLOTH,5)

static func knot(m,at: Vector3,side: float):
	m.turn(at,[Vector2(.012,-.032),Vector2(.019,-.025),Vector2(.021,.016),Vector2(.014,.024),Vector2(.011,.032)],ROPE,Form.CLOTH,10)
	for y in [-.019,.011]:
		m.rod(at+Vector3.UP*y,at+Vector3.UP*(y+.004),.022,BEAD,Form.METAL,10)
	for i in [-1,1]:
		var dx=side*i
		var tail=at+Vector3(.027*dx,-.158-.021*dx,.026 if i>0 else .012)
		m.sweep(PackedVector3Array([at,at+Vector3(dx*.018,-.024,.001),at+Vector3(dx*.033,-.061,.014),tail]),.0047,ROPE,Form.CLOTH,6)
		m.turn(tail,[Vector2(.007,-.018),Vector2(.011,-.014),Vector2(.013,-.006),Vector2(.012,.004),Vector2(.007,.009)],BEAD,Form.METAL,10)
		m.turn(tail,[Vector2(.019,-.094),Vector2(.017,-.068),Vector2(.012,-.039),Vector2(.007,-.016)],ROPE,Form.CLOTH,9)
		m.rod(tail+Vector3.DOWN*.026,tail+Vector3.DOWN*.033,.012,TWINE,Form.CLOTH,9)
		for j in 7:
			var curl=Vector3(sin(j*TAU/7.),0,cos(j*TAU/7.))
			m.rod(tail+Vector3.DOWN*.04+curl*.009,tail+Vector3.DOWN*(.087+.013*sin(4.*j))+curl*.021,.0036,WORN if j%3==0 else ROPE,Form.CLOTH,5)

static func install(rod: Node3D,width: float,height: float,panel: float,layer: int):
	var m=Form.new()
	for side in [-1.,1.]:
		eyelets(m,width,panel,side)
		var middle=Vector3(side*(width*.5-.31*panel*.31+.021*sin(BELT*4.)),-height*BELT-.013,.018+.042*sin(BELT*PI)+BELT*.013)
		braid(m,middle,panel*.155+.014)
		knot(m,middle+Vector3(-side*panel*.055,0,.041),side)
	var parts=m.mount(rod,"WovenTies",layer,8.5)
	parts.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return parts
