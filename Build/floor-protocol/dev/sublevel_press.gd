extends "res://scripts/campaign/residential_mesh.gd"
## 04 is stamped on every return door. The shaft, door leaf and casing
## can move separately, without waking the district physics scene.
const FACE=Basis(Vector3.RIGHT,PI/2.)
const TEAL=Color("477674")
const RUST=Color("893e29")
const IRON=Color("423e35")
const PAPER=Color("e4dfc1")
const TILE=Color("94aaa3")
const SEAL=Color("141e1e")
const WIDTH=2.62
var rng=RandomNumberGenerator.new()

func cast_piece(key: String) -> ArrayMesh:
	rng.seed=18004
	match key:
		"leaf": door()
		"frame": frame()
		"pump": pump()
		"well": well()
		"rack": rack()
		"tag": tag()
		"chain": chains()
		"ward": ward()
	var mesh=bake()
	var index=0
	for finish in sections:
		if finish!=CLOTH:
			var material=ShaderMaterial.new()
			material.shader=preload("res://shaders/sublevel_mineral.gdshader")
			material.set_shader_parameter("metal",1. if finish==METAL else 0.)
			mesh.surface_set_material(index,material)
		index+=1
	return mesh

func washer(at: Vector3,r: float,rot: Basis=FACE):
	turn(at,[Vector2(0,0),Vector2(r*.81,.015),Vector2(r*.82,.052)],SEAL,PAINT,40,rot)
	turn(at,[Vector2(r,0),Vector2(r,.054),Vector2(r*.95,.082),Vector2(r*.83,.082),Vector2(r*.80,.047)],Color("b2aca1"),METAL,40,rot)
	turn(at,[Vector2(r*.8,.046),Vector2(r*.83,.073),Vector2(r*.77,.083),Vector2(0,.05)],Color("111818"),PAINT,40,rot)
	for j in 10:
		var a=j*TAU/10.
		var pos=at+rot*Vector3(.9*r*cos(a),.089,.9*r*sin(a))
		rod(pos,pos+rot.y*.009,.013,IRON,METAL,6)

func enamel(center: Vector3,size: Vector3,tile: float):
	box(center+Vector3.FORWARD*.035,size+Vector3.BACK*.045,IRON)
	var cols=roundi(size.x/tile)
	var rows=roundi(size.y/tile)
	var step=Vector3(size.x/cols,size.y/rows,0)
	for x in cols:
		for y in rows:
			var at=center+step*Vector3(x+.5-cols*.5,y+.5-rows*.5,0)
			var tone=TEAL if at.y<1.1 else TILE if at.y>1.45 else RUST
			if rng.randf()>.972: continue
			box(at,Vector3(step.x-.007,step.y-.007,size.z),tone.darkened(rng.randf()*.25),GLAZE)

func door():
	box(Vector3(.68,1.3,0),Vector3(1.36,2.6,.112),TEAL)
	for x in [.043,1.317]:
		box(Vector3(x,1.3,.065),Vector3(.046,2.48,.033),IRON,METAL)
	for y in [.125,.38,2.5]:
		box(Vector3(.68,y,.068),Vector3(1.25,.045,.04),IRON,METAL)
	washer(Vector3(.68,1.643,.067),.358)
	for i in 6:
		var at=Vector3(.68,.554+.057*i,.064)
		box(at,Vector3(.64,.037,.028),SEAL)
		box(at+Vector3(0,.021,.023),Vector3(.69,.028,.041),TEAL,PAINT,Basis(Vector3.RIGHT,.32))
	# A tarnished grab handle, service stamp and dripping return slot.
	for x in [.147,1.207]:
		for y in [.65,1.215,1.99]: rod(Vector3(x,y,.049),Vector3(x,y,.098),.021,IRON,METAL)
	box(Vector3(1.19,1.12,.074),Vector3(.157,.35,.036),IRON,METAL)
	rod(Vector3(1.19,1.185,.085),Vector3(1.19,1.185,.206),.049,BRASS)
	rod(Vector3(1.19,1.185,.206),Vector3(1.005,1.185,.206),.028,BRASS)
	box(Vector3(.68,1.077,.071),Vector3(.41,.093,.048),IRON)
	box(Vector3(.68,1.077,.102),Vector3(.31,.035,.025),SEAL)
	box(Vector3(.68,2.247,.068),Vector3(.54,.304,.036),PAPER)
	for i in 2:
		var p=Vector3(.58+i*.198,2.247,.095)
		for side in [-1.,1.]:
			if i==0:
				box(p+Vector3(.066*side,0,0),Vector3(.038,.22,.012),SEAL)
				box(p+Vector3(0,.1*side,0),Vector3(.132,.029,.012),SEAL)
			else:
				box(p+Vector3(.032,-.007,0),Vector3(.038,.22,.012),SEAL)
				box(p+Vector3(-.003,-.028,.001),Vector3(.175,.029,.012),SEAL)
				box(p+Vector3(-.027,.045,.002),Vector3(.036,.146,.012),SEAL,PAINT,Basis(Vector3.BACK,-.62))

func frame():
	for side in [-1.,1.]:
		enamel(Vector3(side*1.061,1.45,0),Vector3(.505,3.48,.26),.253)
		var at=Vector3(side*.765,1.29,.016)
		box(at,Vector3(.13,2.8,.35),SEAL)
		box(at+Vector3(0,0,.188),Vector3(.088,2.8,.064),IRON,METAL)
		for y in [.39,2.2]:
			var point=Vector3(.706*side,y,.197)
			rod(point,point+Vector3.UP*.205,.038,RUST)
		if side>0.:
			rod(Vector3(1.18,-.36,.245),Vector3(1.18,3.62,.245),.044,RUST)
			for y in [.75,1.87,2.86]: rod(Vector3(1.18,y,.245),Vector3(1.18,y+.054,.245),.073,IRON)
		else:
			box(Vector3(-1.054,1.45,.185),Vector3(.267,.421,.15),TEAL)
			box(Vector3(-1.054,1.51,.277),Vector3(.183,.116,.036),SEAL)
			rod(Vector3(-1.054,1.365,.277),Vector3(-1.054,1.365,.306),.037,RUST)
			rod(Vector3(-1.054,1.625,.219),Vector3(-1.054,3.35,.219),.019,IRON)
	enamel(Vector3(0,2.958,0),Vector3(1.623,.47,.26),.245)
	box(Vector3(0,2.67,.057),Vector3(1.65,.163,.308),SEAL)
	box(Vector3(0,2.868,.294),Vector3(1.02,.183,.256),IRON,METAL)
	box(Vector3(0,2.89,.33),Vector3(1.17,.063,.44),TEAL,METAL)
	box(Vector3(0,1.32,-2.66),Vector3(1.67,3.02,.116),SEAL)
	for side in [-1.,1.]: box(Vector3(side*.96,1.42,-1.51),Vector3(.18,3.04,2.79),IRON)
	box(Vector3(0,.03,.197),Vector3(1.6,.155,.702),IRON,METAL)

func pump():
	# The horizontal mains travel over all three doors, then down through
	# the water. There is no ceiling, only the shaft above the catch basin.
	for side in [-1.,1.]:
		enamel(Vector3(side*4.96,1.85,0),Vector3(2.035,4.47,.26),.349)
		for j in 5:
			var at=Vector3(side*(4.08+j*.3),0,.21+j*.086)
			rod(at-Vector3.UP*.47,at+Vector3.UP*(6.+j),.136-j*.014,IRON if j%2 else RUST)
			for y in [.37,1.01,1.16,2.92,3.3]:
				rod(at+Vector3.UP*y,at+Vector3.UP*(y+.09),.172-j*.014,Color("677e72"))
	box(Vector3(0,5.3,-.27),Vector3(11.5,4.22,.48),Color("263637"))
	for j in 5:
		var height=3.375+.253*j
		var at=Vector3(0,height,.11+j*.116)
		rod(at+Vector3.LEFT*5.54,at+Vector3.RIGHT*5.54,.102,TEAL if j%2 else RUST)
		for x in [-4.,-2.36,-.35,1.9,3.9]:
			rod(at+Vector3.RIGHT*x,at+Vector3.RIGHT*(x+.097),.131,IRON)
	for i in 13:
		var x=(i-6)*.83
		var path=PackedVector3Array()
		for j in 22:
			var f=j/21.
			path.append(Vector3(lerpf(-5.5,x+1.,f),4.08-.91*sin(f*PI)+i*.042,.65+f*i*.084))
		sweep(path,.011 if i%3 else .022,SEAL)

func rack():
	for i in 4:
		var at=Vector3(i*1.05-1.575,0.,0)
		for j in 2:
			var p=at+Vector3.UP*(.65+j*1.35)
			box(p,Vector3(1.03,1.33,.91),TILE if i%2 else TEAL)
			washer(p+Vector3.BACK*.459,.411)
			box(p+Vector3(0,.519,.46),Vector3(.951,.19,.056),IRON)
			box(p+Vector3(-.23,.519,.51),Vector3(.35,.11,.028),SEAL)
			for k in 3:
				var knob=p+Vector3(.13+k*.102,.519,.49)
				rod(knob,knob+Vector3.BACK*.042,.036,PAPER)

func well():
	# Seen from the inside and from above. The metal ribs look increasingly
	# like the rings of a windpipe on the way down.
	turn(Vector3.ZERO,[Vector2(2.85,2.07),Vector2(2.85,-2.07)],TEAL,PAINT,48)
	for y in [-2.02,-.85,.17,1.27]:
		turn(Vector3.UP*y,[Vector2(2.88,.24),Vector2(2.42,.18),Vector2(2.37,.09),Vector2(2.39,0),Vector2(2.85,-.05)],RUST,METAL,48)
	for j in 16:
		var a=TAU*j/16.
		pose=Transform3D(Basis(Vector3.UP,a),Vector3.ZERO)
		rod(Vector3(0,-2.,2.31),Vector3(0,2.,2.31),.059,IRON)
		for k in 4:
			var p=Vector3(.23,-1.51+k*1.08,2.747)
			box(p,Vector3(.91,.883,.126),TILE)
			washer(p+Vector3.FORWARD*.07,.366,Basis(Vector3.RIGHT,-PI/2.))
	pose=Transform3D.IDENTITY

func tag():
	var prior=[]
	for j in 24:
		var y=j/23.
		var row=[]
		for i in 7:
			var x=i/6.
			row.append(Vector3((x-.5)*.295+.013*sin(y*9.+x),-y*.468,.023*sin(y*11.+x*3.)+.053*y+.053*sin(PI*y)))
		if not prior.is_empty():
			use(CLOTH)
			for i in 6:
				var a=prior[i];var b=prior[i+1];var c=row[i];var d=row[i+1]
				var n=(b-a).cross(a-c).normalized()
				var start=count
				var color=PAPER if j<21 else RUST if j==21 else PAPER
				for v in [a,b,c,d]: point(v,n,color)
				tri(start,start+1,start+2); tri(start+2,start+1,start+3)
		prior=row

func chains():
	for j in 21:
		var a=TAU*j/21.
		var shift=Vector3(cos(a),0,sin(a))*rng.randf_range(1.32,2.26)
		var length=rng.randf_range(2.,8.8)
		var path=PackedVector3Array()
		for k in 22:
			var t=k/21.
			path.append(shift+Vector3(.152*sin(6.*t+a),-length*t,.12*sin(8.*t+a)))
		sweep(path,.009 if j%3 else .019,SEAL)
		if j%2:
			var p=path[-1]+Vector3.DOWN*.213
			box(p,Vector3(.17,.425,.032),PAPER,CLOTH,Basis(Vector3.UP,a))
			box(p+Vector3.DOWN*.107,Vector3(.18,.039,.044),RUST,CLOTH,Basis(Vector3.UP,a))

func ward():
	for i in 9:
		var at=Vector3(0,1.69,-.24-i*1.06)
		for s in [-1.,1.]:
			box(at+Vector3(s*.853,0,0),Vector3(.137,3.44,1.05),PAPER)
			box(at+Vector3(s*.722,-.25,0),Vector3(.141,.093,1.05),TEAL)
		box(at+Vector3(0,1.414,0),Vector3(1.7,.158,1.05),TILE)
		box(at+Vector3(0,-1.55,0),Vector3(1.7,.059,1.05),TILE)
		if i%3==0:
			box(at+Vector3(0,1.21,0),Vector3(1.3,.097,.25),TILE)
