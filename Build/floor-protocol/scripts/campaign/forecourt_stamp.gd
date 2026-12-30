extends "res://scripts/campaign/residential_mesh.gd"
## One surface per ring group. The colour alpha stores a material class,
## not transparency: paint, glass, live filaments or the printed lantern.
const Print=preload("res://scripts/campaign/forecourt_print.gd")
const ENAMEL=Color(1.,1.,1.,.8)
const COLLAR=Color("2a211b")
const YELLOW=Color("edaa32")
const GOLD=Color("bc691f")
const NICKEL=Color("aca79c")
const GLASS=Color(.12,.18,.22,.55)
const RUBBER=Color("191a1e")
const BULB=Color(1.,.87,.58,.28)
const TAIL=Color(.96,.131,.04,.28)
const ALLOY=Color(.6,.6,.6,.10)
const SEALED_BEAM=Color(1.,.88,.64,.18)
const AXLE=Basis(Vector3.BACK,-PI*.5)

func panel(a: Vector3,b: Vector3,c: Vector3,d: Vector3,out: Vector3,ink: Color):
	var normal=(b-a).cross(d-a).normalized()
	if normal.dot(out)<0.: normal=-normal
	var k=count
	for v in [a,b,c,d]: point(v,normal,ink)
	# Two-sided film. Keep vertex normals pointing towards the viewer.
	tri(k,k+1,k+2); tri(k,k+2,k+3)

# Half-width, shoulder, belt, glass and the crown in a transverse section.
# Split at the base of both windows so the bonnet is never tinted glass.
func sections_at(z: float,side: int,level: int) -> Array:
	var deck=.774-.113*smoothstep(1.08,2.13,z)
	var cabin=smoothstep(-1.56,-.88,z)*(1.-smoothstep(.31,1.13,z))
	var w=side*(.848-.138*smoothstep(1.79,2.18,absf(z)))
	var base=.161+.093*smoothstep(1.77,2.19,absf(z))
	if level>0:
		var u=absf(absf(z)-1.29)
		if u<=.359: base=.25+sqrt(maxf(0.,.36*.36-u*u))
	return [Vector3(w*.96,base,z),Vector3(w,.59,z),Vector3(w*.952,deck,z),
		Vector3(w*(.864-.135*cabin),deck+.458*cabin+.013,z),
		Vector3(0,deck+.511*cabin+.023,z)]

# Start this surface with UVs. Both faces get the actual 03 taxi artwork;
# unlike the three hero cabs these cars have no individual sign nodes.
func roof_lamp(roof: float,level: int):
	use(PAINT)
	var centre=Vector3(0,roof+(.133 if level>0 else .082),-.14)
	var rim=Vector3.RIGHT*.248
	var rise=Vector3.UP*.0825
	var depth=Vector3.BACK*.137
	var cell=Vector2((Print.TAXI%2)*.5,floorf(Print.TAXI*.5)*.25)
	var guard=.006 if level==2 else .012
	for end in [-1,1]:
		var k=count
		for corner in [Vector2.ZERO,Vector2.DOWN,Vector2.ONE,Vector2.RIGHT]:
			tool.set_uv(cell+Vector2.ONE*guard+corner*(Vector2(.5,.25)-Vector2.ONE*guard*2.))
			var point_on_face=centre+depth*end+rim*(2.*corner.x-1.)*end+rise*(1.-2.*corner.y)
			point(point_on_face,Vector3.BACK*end,ENAMEL)
		tri(k,k+1,k+2); tri(k,k+2,k+3)
	tool.set_uv(Vector2.ZERO)
	if level==0:
		# The outer rings retain the two printed faces and four dark
		# edges at the same twelve triangles as the old plain light.
		for axis in [rim,rise]:
			var along=rise if axis==rim else rim
			for side in [-1,1]:
				var edge=centre+axis*side
				panel(edge-depth-along,edge+depth-along,edge+depth+along,edge-depth+along,axis*side,COLLAR)
		return
	var saddle=Vector3(0,roof+.018,-.14)
	if level==1:
		box(saddle,Vector3(.592,.058,.31),RUBBER)
		box(centre,Vector3(.539,.192,.26),COLLAR)
		return
	soft(saddle,Vector3(.595,.058,.32),.062,RUBBER,PAINT,Basis.IDENTITY,.012)
	soft(centre,Vector3(.543,.195,.266),.043,COLLAR,PAINT,Basis.IDENTITY,.017)
	for side in [-1,1]:
		box(saddle+Vector3(.201*side,.028,0),Vector3(.044,.021,.302),NICKEL)

func casting(level: int) -> ArrayMesh:
	roof_lamp(1.305,level)
	var slices=[-2.13,-1.56,-.88,.31,1.13,2.13]
	if level>0:
		slices.append_array([-1.86,-.21,.0,1.84])
		for sign_z in [-1.,1.]:
			for j in 9: slices.append(sign_z*(1.29+.358*cos(PI*j/8.)))
		slices.sort()
	for side in [-1,1]:
		var flank=Vector3.RIGHT*side
		var last=[]
		for z in slices:
			var edge=sections_at(z,side,level)
			if not last.is_empty():
				var mid=(last[0].z+z)*.5
				var window=mid> -1.56 and mid<1.13
				var screens=window and (mid<-.88 or mid>.31)
				for j in 4:
					var glass=(window and j==2) or (screens and j==3)
					var ink=GLASS if glass else GOLD if j==0 else YELLOW
					panel(last[j],last[j+1],edge[j+1],edge[j],flank if j<3 else Vector3.UP,ink)
				if level>0:
					panel(Vector3(0,.178,last[0].z),last[0],edge[0],Vector3(0,.178,z),Vector3.DOWN,RUBBER)
				elif side==1:
					# One sill-to-sill belly pan instead of a centre seam
					# buys ten triangles per distant car for the close wheels.
					var across=Vector3(-1,1,1)
					panel(last[0]*across,last[0],edge[0],edge[0]*across,Vector3.DOWN,RUBBER)
			last=edge
		for end in [-1,1]:
			var z=2.13*end
			var row=sections_at(z,side,level)
			var face=Vector3.BACK*end
			panel(Vector3(0,.179,z),row[0],row[2],row[4],face,YELLOW)
			var x=.503*side
			var lens=Vector3(x,.527,z+end*.009)
			var u=Vector3.RIGHT*.186
			var v=Vector3.UP*.059
			panel(lens-u-v,lens+u-v,lens+u+v,lens-u+v,face,BULB if end>0 else TAIL)
			if level==0:
				# At the horizon a single dark patch under each shoulder
				# keeps the tyres separate from the bright grille.
				var foot=Vector3(side*.756,.147,end*1.29)
				var depth=Vector3.BACK*.24
				var rise=Vector3.UP*.147
				panel(foot-depth-rise,foot-depth+rise,foot+depth+rise,foot+depth-rise,flank,RUBBER)
				continue
			var hub=Vector3(side*.731,.303,1.29*end)
			var pivot=AXLE if side==1 else AXLE.inverse()
			turn(hub,[Vector2(.0,-.101),Vector2(.282,-.101),Vector2(.303,.08),Vector2(.243,.116),Vector2(.0,.116)],RUBBER,PAINT,12,pivot)
			turn(hub,[Vector2(.178,.117),Vector2(.153,.126),Vector2(0.,.131)],NICKEL,PAINT,10,pivot)
			if level==2:
				for k in 8:
					var rot=Basis(Vector3.RIGHT,TAU*k/8.)
					box(hub+rot*Vector3(side*.128,.117,0.),Vector3(.012,.063,.034),RUBBER,PAINT,rot)
		if level==0: continue
		for line in [[-1.544,-.863],[-.226,-.192],[1.112,.303]]:
			rod(Vector3(side*.811,.764,line[0]),Vector3(side*.634,1.239,line[1]),.035,YELLOW,PAINT,6)
		box(Vector3(side*.853,.553,-.081),Vector3(.021,.068,1.733),RUBBER)
		box(Vector3(side*.857,.802,.731),Vector3(.196,.109,.169),GOLD)
		if level==2:
			for j in 15:
				box(Vector3(side*.867,.54+.029*(j%2),-.844+.106*j),Vector3(.012,.032,.061),IVORY)
			for z in [-.74,.091]:
				box(Vector3(side*.846,.682,z),Vector3(.032,.028,.158),NICKEL)
			for j in 5:
				box(Vector3(side*(.367+.063*j),.542,2.144),Vector3(.009,.112,.004),NICKEL)
	if level>0:
		for end in [-1,1]:
			box(Vector3(0,.311,2.13*end),Vector3(1.452,.076,.048),NICKEL)
			box(Vector3(0,.324,2.163*end),Vector3(.413,.135,.032),Color("15345c"))
		box(Vector3(0,.498,2.132),Vector3(.599,.201,.036),RUBBER)
		for j in 4: box(Vector3(0,.43+.042*j,2.151),Vector3(.534,.01,.017),NICKEL)
	return bake()

# The stock proxy has its four tyres baked into the distant shell. The
# two nearest rings share these turned shoulders and pressed wheel faces
# with the roof fittings. Unit-disc UVs keep the vents round on both sides.
func disc(at: Vector3,axis: Basis,radius: float,crown: float,steps: int,finish: Color):
	var k=count
	tool.set_uv(Vector2.ZERO)
	point(at+axis.y*crown,axis.y,finish)
	for i in steps:
		var a=TAU*i/steps
		var uv=Vector2(cos(a),sin(a))
		tool.set_uv(uv)
		point(at+(axis.x*uv.x+axis.z*uv.y)*radius,axis.y,finish)
	for i in steps:
		tri(k,k+1+i,k+1+(i+1)%steps)
	tool.set_uv(Vector2.ZERO)

func running_gear(hubs: PackedVector3Array):
	for hub in hubs:
		var axis=AXLE if hub.x>0. else AXLE.inverse()
		var r=hub.y
		var lip=r*.69
		turn(hub,[Vector2(0.,-.083),Vector2(r*.89,-.083),Vector2(r,-.056),
			Vector2(r,.056),Vector2(r*.90,.084),Vector2(lip,.092)],RUBBER,PAINT,20,axis)
		disc(hub+axis.y*.092,axis,lip,.008,20,ALLOY)

func nose_trim():
	# Split the grille at the radiator spine; seat each pair of chrome
	# bezels on the receding wings rather than a flat bar across the nose.
	for side in [-1,1]:
		var face=Basis(Vector3.UP,side*.10)*Basis(Vector3.RIGHT,PI*.5)
		for lens in [Vector3(.402*side,.535,2.067),Vector3(.558*side,.535,2.051)]:
			turn(lens,[Vector2(.077,-.023),Vector2(.064,0.)],NICKEL,PAINT,12,face)
			disc(lens,face,.064,.007,12,SEALED_BEAM)
		var spine=Vector3(0,.537,2.069)
		var edge=Vector3(.323*side,.537,2.055)
		var rise=Vector3.UP*.076
		panel(spine-rise,spine+rise,edge+rise,edge-rise,Vector3.BACK,RUBBER)
		for j in 5:
			var line=Vector3(0,(j-2)*.035,.005)
			var lip=Vector3(0,.011,.006)
			panel(spine+line,spine+line+lip,edge+line+lip,edge+line,Vector3.BACK,NICKEL)
		var rail=Vector3(.322*side,.62,2.06)
		var arch=Vector3(.683*side,.609,2.023)
		var bevel=Vector3(0,.013,.004)
		panel(rail,rail+bevel,arch+bevel,arch,Vector3.BACK,NICKEL)

func lanterns(hubs: PackedVector3Array) -> ArrayMesh:
	roof_lamp(1.217,2)
	running_gear(hubs)
	nose_trim()
	for side in [-1,1]:
		box(Vector3(side*.816,.53,-.018),Vector3(.011,.074,1.706),RUBBER)
		for j in 14:
			var at=Vector3(side*.83,.511+.038*(j%2),-.799+.12*j)
			var u=Vector3.BACK*.058
			var v=Vector3.UP*.0185
			panel(at-u-v,at+u-v,at+u+v,at-u+v,Vector3.RIGHT*side,IVORY)
	return bake()
