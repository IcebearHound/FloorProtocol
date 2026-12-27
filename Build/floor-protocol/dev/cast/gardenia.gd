extends "res://dev/cast/stitch.gd"
## The same enamel gardenia is pinned to the other side of the cardigan on
## the return visit. Mirror the pin only. Don't mirror her hands or bag.
var wine=cloth("733939")
var piping=rubber("432327")
var gold=metal("c49a57")
var cord=cloth("a15641")
var leaves=glaze("3b6960")
var white=glaze("eef9ff")

func petal(p: Vector3,t: float,r: float,w: float,tint: Color):
	var axis=UP.rotated(FRONT,t)
	var cross_axis=SIDE.rotated(FRONT,t)
	var rows=[]
	for j in 5:
		var u=j*.25
		var row=[]
		for k in [-1.,0.,1.]:
			var x=k*w*sqrt(1.-pow(u*1.72-.81,2.))
			var y=(u*r)+1.7*(1.-k*k)*u
			var z=3.2*sin(PI*u)+1.8*k*k+4.*u*u
			row.append(p+axis*y+cross_axis*x+FRONT*z)
		rows.append(row)
	panel(rows,tint)
	var wire=[]
	for row in rows: wire.append(row[0])
	wire.append(rows[-1][1])
	for j in range(4,-1,-1): wire.append(rows[j][2])
	if r>14.: tube(wire,.38,gold,5)

func brooch(side: float):
	tack(on(70.*side,1396.,7.),Basis(UP,.17*side)*Basis(SIDE,-.115))
	disc(Vector3(0,0,-3),18.,5.,gold)
	var p=Vector3(0,0,1)
	petal(p,2.42,37.,9.,leaves)
	petal(p,-2.83,31.,8.,leaves)
	for i in 6:
		petal(p,i*TAU/6.-.12,17. if i==1 else 30.,11.5,white)
	for i in 5: petal(Vector3(0,0,5),i*TAU/5.+.27,15.,7.,glaze("ffffff"))
	disc(Vector3(0,0,10),5.,4.,gold,16)
	for i in 7:
		var at=Vector3(0,0,12)+SIDE.rotated(FRONT,i*TAU/7.)*5.
		disc(at,1.5,2.7,glaze("fff9d4"),8)
	unpin()

func satchel():
	# The doubled leather seam is sewn over a softer gusset.
	var path=[]
	for y in range(1090,1501,14):
		path.append(Vector2(108.-10.*sin(y*.011),y))
	ribbon(path,24.,9.,piping)
	ribbon(path,19.,11.5,wine)
	ribbon(path,24.,7.,piping,true)
	var over=[]
	var rise=[0.,14.,24.,34.,43.,48.,50.,51.,48.,42.,24.,0.]
	for i in rise.size():
		var t=i/float(rise.size()-1)
		var p=path[-1]
		over.append(on(p.x,p.y,10.).lerp(on(p.x,p.y,9.,true),t)+UP*rise[i])
	tube(over,10.,wine,8)
	var top=on(path[0].x,path[0].y,10.)
	tube([top,top+Vector3(7,-33,7),Vector3(121,1016,141)],9.3,piping,8)
	tack(on(107.,955.,33.),Basis(UP,.3)*Basis(FRONT,-.09))
	tile(Vector3(0,0,-11),Vector3(153,137,49),piping,29)
	tile(Vector3(0,-4,9),Vector3(155,134,20),wine,31)
	tile(Vector3(0,-3,17),Vector3(141,121,13),cloth("873f3b"),34)
	var arch=[Vector3(-66,8,18),Vector3(-55,43,18),Vector3(-38,60,18),Vector3(38,60,18),Vector3(55,43,18),Vector3(66,8,18)]
	tube(arch,5.,gold,8)
	for s in [-1.,1.]:
		var at=Vector3(13*s,65,19)
		tube([at,at+Vector3(-5*s,8,0)],3.,gold)
		disc(at+Vector3(-5*s,9,0),7.,12.,gold,10)
		tube([Vector3(61*s,8,23),Vector3(61*s,-26,23),Vector3(38*s,-53,23),Vector3(0,-53,23)],1.5,cord,5)
	# Sprigs stitched to the body echo the brooch.
	var stem=[Vector3(-27,-38,25),Vector3(-7,-19,25),Vector3(-2,5,25),Vector3(15,17,25),Vector3(17,35,25)]
	tube(stem,1.35,cloth("b29458"),6)
	for i in 3:
		var p=stem[i+1]
		for s in [-1.,1.]:
			var tip=p+Vector3(18*s,14,1)
			quad(p,p+Vector3(6*s,13,2),tip,p+Vector3(14*s,2,2),FRONT,cloth("bc9859"))
	unpin()
