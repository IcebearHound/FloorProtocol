extends "res://dev/cast/stitch.gd"
## Zhou brought cable and a tester, but not the crimping pliers he asks for.
## Keep the old polo visible through the open centre of the work vest.
var navy=cloth("324954")
var piping=cloth("152934")
var tape=cloth("ccdccf")
var amber=cloth("d99540")
var nickel=metal("c5c0ad")
var brass=metal("cc985b")
var ink=rubber("192326")
var heel=rubber("393e40")
var lead=rubber("e4c061")

func edge(y: float) -> float:
	return 116.+14.*smoothstep(1230.,1370.,y)-9.*smoothstep(1440.,1500.,y)

func neck(y: float) -> float:
	return 15.+7.*smoothstep(1210.,1365.,y)+68.*smoothstep(1330.,1515.,y)

func pad(s: float,y: float,lift: float=9.,rear: bool=false) -> Vector3:
	var v=absf(s)
	var amount=3.5*sin(.87+v*.022)+1.6*sin(.051*y+v*4.)+1.3*sin(.093*y-v*7.)
	return on(s,y,lift+amount,rear)

func yoke(side: float,rear: bool):
	var rows=[]
	var seam=[]
	var zip=[]
	var rail=[]
	for j in 36:
		var y=1012.+j*14.
		var start=neck(y) if not rear else -.25
		var end=edge(y)
		var row=[]
		for i in 10:
			var p=pad(side*lerpf(start,end,i/9.),y,11.,rear)
			row.append(p)
		rows.append(row)
		seam.append(row[-1])
		rail.append(row[0])
		if not rear: zip.append(row[0]+Vector3(-side*4,0,-1))
	panel(rows,navy,rear)
	tube(seam,3.,piping,5)
	tube(rows[0],4.,piping,5)
	if not rear:
		tube(rail,4.,piping,5)
		tube(zip,1.65,brass,5)
		for i in range(1,19):
			var p=rail[i].lerp(rail[i+1],.32)
			tube([p+Vector3(-side*5,0,1),p+Vector3(-side*1.,0,2)],1.2,brass,5)
	# The safety stripe wraps around the back but leaves the placket readable.
	for spec in [[1186.,37.,tape],[1207.,8.,amber],[1166.,5.,amber],[1404.,15.,amber],[1390.,8.,tape]]:
		var band=[]
		for s in [-.5,0.,.5]:
			var row=[]
			var y=spec[0]+s*spec[1]
			for i in 10:
				var x=side*lerpf(neck(y) if not rear else -.25,edge(y),i/9.)
				row.append(pad(x,y,15.,rear))
			band.append(row)
		panel(band,spec[2],rear)

func joining(side: float):
	var strap=[]
	var rise=[0.,14.,22.,32.,38.,45.,50.,54.,54.,49.,24.,0.]
	for line in rise.size():
		var layer=[]
		for col in 7:
			var x=side*lerpf(neck(1502.),edge(1502.),col/6.)
			var t=line/float(rise.size()-1)
			var p=pad(x,1502.,11.).lerp(pad(x,1502.,11.,true),t)
			p.y+=rise[line]+(3.+10.*(1.-smoothstep(93.,116.,absf(x))))*sin(t*PI)
			layer.append(p)
		strap.append(layer)
	for j in range(1,strap.size()):
		for i in range(1,strap[j].size()):
			quad(strap[j-1][i-1],strap[j-1][i],strap[j][i],strap[j][i-1],UP,navy)
	for col in [0,6]:
		var seam=[]
		for layer in strap: seam.append(layer[col])
		tube(seam,2.6,piping,6)
	for y in [1070.,1230.,1320.]:
		var strip=[]
		for h in [y-20.,y+20.]:
			var here=pad(side*edge(h),h,10.)
			var there=pad(side*edge(h),h,10.,true)
			var row=[]
			for i in 8:
				var t=i/7.
				var p=here.lerp(there,t)
				var slack=49. if y==1070. else 30. if y==1230. else 39.
				p.x+=side*pow(maxf(0.,sin(PI*t)),.83)*slack
				row.append(p)
			strip.append(row)
		for i in 7:
			var a=strip[0]; var b=strip[1]
			quad(a[i],a[i+1],b[i+1],b[i],SIDE*side,piping)
		for row in strip: tube(row,1.31,navy,5)

func pocket(side: float,y: float,tall: bool):
	var h=110. if tall else 98.
	var width=41. if tall else 44.
	tack(on(side*69.,y,22.),Basis(UP,.125*side))
	var low=Vector3(0,-h*.5,3.)
	tile(Vector3(0,0,-2),Vector3(width*2.,h,19),piping,7.)
	tile(Vector3(0,-3,8),Vector3(width*2.-4,h-4,7),navy,6.)
	for s in [1.,-1.]:
		var at=SIDE*s*(width-7.)+FRONT*12.
		tube([at+UP*(h*.42),at-UP*(h*.46),low+FRONT*9.],.92,cloth("92a39c"),4)
	if tall:
		tile(Vector3(0,h*.5-9,15),Vector3(width*2.,27,6),cloth("405962"),5.)
		if side>0:
			# A folded service chit and a pen inside the welt.
			tile(Vector3(-7,55,4),Vector3(44,35,2),cloth("efe4bb"),1.,.1)
			tile(Vector3(-10,66,6),Vector3(30,3,1),rubber("b55f3c"),.5,.1)
			tube([Vector3(24,53,4),Vector3(24,85,4)],5.,ink,8)
			tube([Vector3(24,80,4),Vector3(24,86,4)],5.4,brass,8)
			tube([Vector3(24,80,7),Vector3(24,75,20),Vector3(24,41,20)],1.6,nickel,6)
			tube([Vector3(-23,1,13),Vector3(-2,19,13),Vector3(19,1,13)],2.9,amber,6)
			for q in [-1,1]: tube([Vector3(12*q-2,3,13),Vector3(12*q-2,-10,13)],2.4,tape,5)
			tube([Vector3(-14,-11,13),Vector3(10,-11,13)],2.3,tape,5)
	else:
		tile(Vector3(0,h*.5-10,14),Vector3(width*2.,33,8),cloth("4c6268"),5.)
		disc(Vector3(0,h*.5-16,19),5.,3.,brass,12)
	unpin()

func tester():
	tack(on(-70,1309,40.),Basis(UP,-.115)*Basis(FRONT,-.073))
	tile(Vector3.ZERO,Vector3(50,110,26),ink,7.)
	tile(Vector3(0,0,13),Vector3(45,106,9),rubber("eab051"),6.)
	tile(Vector3(0,5,18),Vector3(35,81,2),heel,3.)
	tile(Vector3(0,30,19),Vector3(29,19,3),glaze("a5bdaf"),1.)
	for i in 8:
		var p=Vector3(-9,12-6*i,20)
		disc(p,1.94,1.2,glaze("b56841" if i==6 else "81b895"),8)
		tile(p+SIDE*11.,Vector3(8,1.5,1.),rubber("d4ddc3"),.3)
	tile(Vector3(3,-44,18),Vector3(17,11,4),ink,1.)
	tile(Vector3(0,58,1),Vector3(13,12,11),heel,1.)
	tube([Vector3(0,61,0),Vector3(0,77,0),Vector3(-8,88,0),Vector3(-27,91,0),Vector3(-45,81,0),Vector3(-52,59,0),Vector3(-51,34,-8),Vector3(-38,16,-17)],3.5,lead)
	unpin()

func spool():
	tack(on(73.,1085.,49.),Basis(UP,.19))
	for j in 4:
		var wire=[]
		for i in 37:
			var a=TAU*i/36.
			var r=51.+sin(a*3.+j)*2.
			wire.append(Vector3(r*cos(a)-3.*j,r*sin(a)*1.16,5.2*j+sin(a*2.)*3.))
		tube(wire,3.,lead,6)
	for p in [Vector3(-4,58,8),Vector3(-5,-58,8)]:
		tile(p,Vector3(12,15,25),ink,2.)
	tube([Vector3(-49,-21,8),Vector3(-43,-48,12),Vector3(-41,-72,12)],3.,lead)
	tile(Vector3(-41,-78,12),Vector3(13,19,10),rubber("6f8580"),2.)
	for i in 6: tube([Vector3(-45+i*1.6,-82,17),Vector3(-45+i*1.6,-87,17)],.63,brass,4)
	unpin()

func cut():
	for side in [-1.,1.]:
		yoke(side,false); yoke(side,true)
		joining(side)
		pocket(side,1292.,true)
		pocket(side,1084.,false)
	tester()
	spool()
