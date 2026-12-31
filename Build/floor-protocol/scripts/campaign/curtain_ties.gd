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
const WINDOWS=[
	["west",Vector3(-7.353,6.435,-1.132),PI/2,1.186,1.718,.285],
	["west_front",Vector3(-5.309,6.50,4.821),PI,1.887,2.535,.405],
	["south",Vector3(1.726,6.34,-6.61),0,1.702,1.763,.397],
	["north_room",Vector3(1.737,6.50,7.137),PI,2.033,2.30,.385],
	["north",Vector3(2.615,3.246,7.109),PI,4.728,2.610,.54],
	["east",Vector3(5.64,3.246,.772),-PI/2,4.737,2.610,.508]]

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

static func draw_set() -> Dictionary:
	var windows={}
	for row in WINDOWS:
		var drawing={"ties":draw_ties(row[3],row[4],row[5])}
		for direction in [-1,1]:
			drawing[direction]=draw_panel(row[3],row[4],row[5],direction)
		windows[row[0]]=drawing
	return windows

static func draw_panel(width: float,height: float,panel: float,direction: int) -> Array:
	var surface=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	const NX=40
	const NY=22
	for row in NY+1:
		var t=float(row)/NY
		var gather=smoothstep(0.0,.62,t)*(1.-smoothstep(.62,1.,t))
		var spread=panel*(1.-.69*gather)
		for col in NX+1:
			var u=float(col)/NX
			var phase=u*TAU*4.+.96*sin(t*6.+2.*u)
			var fold=cos(phase)
			var x=direction*(width*.5-(u-.19)*spread+.021*sin(t*4.))
			var y=-height*t-.013+.012*cos(phase*.53)*t
			var z=.018+.028*fold*(1.-.41*gather)+.042*sin(t*PI)+t*.026*u
			surface.set_uv(Vector2(u,t))
			surface.set_color(Color(.57+.43*fold,1. if direction>0 else 0.,1.))
			surface.set_normal(Vector3(-direction*.76*sin(phase),.08,1).normalized())
			surface.add_vertex(Vector3(x,y,z))
			if col==0 or row==0: continue
			var k=row*(NX+1)+col
			for index in [k-NX-2,k-NX-1,k,k-NX-2,k,k-1]:
				surface.add_index(index)
	return surface.commit_to_arrays()

static func draw_ties(width: float,height: float,panel: float) -> Dictionary:
	var m=Form.new()
	for side in [-1.,1.]:
		eyelets(m,width,panel,side)
		var middle=Vector3(side*(width*.5-.31*panel*.31+.021*sin(BELT*4.)),-height*BELT-.013,.018+.042*sin(BELT*PI)+BELT*.013)
		braid(m,middle,panel*.155+.014)
		knot(m,middle+Vector3(-side*panel*.055,0,.041),side)
	return m.cut_pattern()

static func install(rod: Node3D,width: float,height: float,panel: float,layer: int,faces: Dictionary={}):
	if faces.is_empty(): faces=draw_ties(width,height,panel)
	var m=Form.new()
	var parts=m.mount_mesh(rod,"WovenTies",m.pattern_mesh(faces),layer,8.5)
	parts.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return parts
