extends "res://dev/rain_atelier.gd"
## A shroud is fitted over the brow, sockets, nose, cheek and jaw. Contours
## in the print are measured in pixels so a stitch can follow the same form
## as the cloth beneath it. The back of the cranium has its own UV return.
const SKULL=[
	[.267,.001,.002,-.023],[.264,.032,.034,-.021],[.252,.063,.068,-.019],
	[.229,.093,.103,-.015],[.204,.108,.123,-.01],[.173,.116,.132,-.006],
	[.137,.113,.13,-.002],[.118,.115,.127,.002],[.092,.109,.122,.004],
	[.073,.101,.115,.007],[.044,.091,.099,.016],[.024,.074,.075,.035],
	[.009,.049,.056,.057],[-.002,.033,.037,.07],[-.011,.006,.009,.079]]
const PAPER=[
	[.229,239,235,0],[.203,273,265,0],[.179,294,283,0],
	[.148,302,302,0],[.129,296,304,0],[.103,281,276,0],
	[.085,262,256,0],[.065,239,239,0],[.042,215,218,0],
	[.025,179,191,0],[.01,131,155,0],[-.007,82,98,0]]
const ORIGIN=Vector2(485.,1301.)
const TOP=.226
const STEP=.000273
const THREAD=Color("6f2419")

func span(y: float) -> float:
	var px=line(PAPER,y)
	return px.y if ash else px.x

func face(a: float,y: float) -> Vector3:
	var p=line(SKULL,y)
	var x=sin(a)*p.x
	var z=p.z+cos(a)*p.y
	var w=absf(x)
	var dx=x/(.107 if ash else .113)
	var frontal=smoothstep(.05,.68,cos(a))
	var v=y
	if frontal>0.:
		var fx=.041 if ash else .043
		var brow=.153 if ash else .147
		var nose=.107 if ash else .087
		var lid=ridge((w-fx)/.036)
		var correction=.008*lid*ridge((y-brow-.019-.004*dx)/.011)
		correction-=.013*lid*ridge((y-brow+.009-.004*dx)/.017)
		correction+=.008*ridge((w-.062)/.028)*ridge((y-.109)/.02)
		correction-=.005*ridge((w-.072)/.021)*ridge((y-.071)/.024)
		# Nose bridge, soft tip, alar wings, twin depressions and the
		# tension line left by the winding over the upper lip.
		correction+=.016*ridge(x/.016)*ridge((y-nose-.021)/.036)
		correction+=.022*ridge(x/.015)*ridge((y-nose)/.012)
		correction+=.011*ridge((w-.016)/.009)*ridge((y-nose+.003)/.009)
		correction-=.006*ridge((w-.011)/.005)*ridge((y-nose+.009)/.004)
		correction-=.003*ridge((w-.023-(nose-y)*.47)/.004)*ridge((y-nose+.017)/.02)
		if ash:
			# Under the second veil the jaw is open. Pull the gauze into
			# a concavity; the dark threads span it, they do not trace it.
			var mouth=Vector2(x/.039,(y-.050)/.034).length()
			correction+=.009*ridge((mouth-1.)/.22)
			correction-=.029*(1.-smoothstep(.23,1.,mouth))
		else:
			var lip=.047-.005*dx*dx+.0015*cos(163.*x)
			correction+=.008*ridge(x/.039)*ridge((y-lip)/.013)
			correction-=.004*ridge(x/.037)*ridge((y-lip)/.0024)
			correction-=.004*ridge(x/.03)*ridge((y-.03)/.006)
		correction+=.006*ridge(x/.033)*ridge((y-.017)/.012)
		z+=frontal*correction
	# The binding is taut over the face and bunched behind the ears.
	var pull=.0016*sin(a*8.+y*113.)+.0011*cos(21.*a-y*173.)+.0007*sin(14.*a+y*215.)
	pull*=smoothstep(-.01,.041,y)*(1.-smoothstep(.198,.263,y))*(1.-frontal*.76)
	v+=.004*dx*dx*smoothstep(.078,.025,y)
	return Vector3(x,v,z)+axis(a)*pull

func on_cloth(p: Vector2,offset=.0) -> Vector3:
	var y=TOP-STEP*p.y
	var a=asin(clampf((p.x-ORIGIN[int(ash)])/span(y),-.998,.998))
	return face(a,y)+axis(a)*offset

func winding(line_px: Array,r: float,dye: Color):
	var p=PackedVector3Array()
	for j in line_px.size()-1:
		var a: Vector2=line_px[j]; var b: Vector2=line_px[j+1]
		var n=ceili(a.distance_to(b)/13.)
		for k in n: p.append(on_cloth(a.lerp(b,k/float(n)),r*.72))
	p.append(on_cloth(line_px.back(),r*.24))
	sweep(p,r,dye,CLOTH,6)

func nail(at: Vector2,tilt: Vector3):
	var p=on_cloth(at,.002)
	var q=p+tilt
	rod(p-tilt*.49,q,.00135,COPPER,METAL,8)
	seed_bead(q,Vector3.ONE*.0046,GILT)
	seed_bead(q+Vector3(0,0,.0038),Vector3.ONE*.00126,GREEN,METAL,7)

func bind():
	if ash:
		var a=on_cloth(Vector2(1078,679),.006)
		var b=on_cloth(Vector2(1421,654),.005)
		var c=on_cloth(Vector2(1521,481),.003)
		nail(Vector2(1078,679),Vector3(-.007,-.001,.005))
		nail(Vector2(1517,481),Vector3(.019,.016,.005))
		var pin_base=Vector2(1463,113)
		nail(pin_base,on_cloth(Vector2(1505,29),.006)-on_cloth(pin_base,.002))
		for k in 2:
			var path=curve([a,Vector3(-.042,.037,.126+k*.002),Vector3(-.012,.038+k*.002,.132),Vector3(.017,.043,.129),b,on_cloth(Vector2(1486,601),.002),c],4)
			sweep(path,.00095,THREAD if k else OXBLOOD,CLOTH,5)
		var end=a-Vector3(.005,.061,-.01)
		sweep(curve([a,a+Vector3(-.003,-.022,.004),end]),.001,THREAD,CLOTH,5)
		seed_bead(b,Vector3(.0029,.0041,.0035),OXBLOOD,CLOTH)
		sweep(curve([b,b+Vector3(.002,-.026,.004),on_cloth(Vector2(1444,751),.004)]),.00118,THREAD,CLOTH,5)
	else:
		for k in 3:
			var d=Vector2(0,k*5.-5.)
			var color=KNOT if k==0 else THREAD
			winding([Vector2(433,174)+d,Vector2(552,267)+d,Vector2(682,366)+d,Vector2(742,421)+d,Vector2(767,462)+d],.00143,color)
			winding([Vector2(511,346)+d,Vector2(607,332)+d,Vector2(724,299)+d,Vector2(768,267)+d],.00128,color)
		var seam=[Vector2(382,5),Vector2(307,88),Vector2(271,196),Vector2(235,318)]
		for k in 9:
			var a=seam[k/3].lerp(seam[k/3+1],(k%3)/3.)
			winding([a-Vector2(11,5),a+Vector2(6,4)],.00095,Color("6a4935"))
		# A few broken hairs caught on the stamped side of the blindfold.
		for k in 6:
			var root=on_cloth(Vector2(241+k*3.,339),.002)
			var middle=on_cloth(Vector2(304+k*4.,505+k*11.),.004)
			var tip=on_cloth(Vector2(353+k*9.,711+k*23.),.003)
			sweep(curve([root,middle,tip],7),.00054,COAL,HAIR,4)

func fall(a: float,t: float,fringe: float) -> Vector3:
	var length=(.643 if ash else .519)+.058*sin(7.*a)+.069*sin(13.*a+.3)+.041*cos(23.*a)+fringe
	var y=.261-length*t
	var p=face(a,minf(.261,maxf(.114,y)))
	var hang=smoothstep(.115,-.148,y)
	p.y=y
	var shape=axis(a)
	var s=sin(22.*a+t*4.3)+.4*sin(a*41.-t*6.1)
	p+=shape*(.006+.004*s+.012*t)
	var front=1.-smoothstep(1.25,1.68,absf(a))
	p.z-=.003+hang*(.093-.017*sin(a)*sin(a))
	p.x+=hang*(shape.x*(.052+.012*sin(8.*a))+.011*sin(8.*t+3.*a))
	p.z+=.011*t*sin(t*11.+a*7.)+.207*hang*front
	p.x+=.009*t*sin(6.*a+7.*t)+.006*sin(14.*t+13.*a)*hang
	return p

func locks():
	# A continuous scalp, then flattened, tapering locks with irregular ends.
	# Their crown offset keeps the silhouette low instead of a radial brush.
	for s in [-1.,1.]:
		panel(HAIR,57,26,func(u,v):
			var a=lerpf(1.162,PI+.04,u)*s
			var p=fall(a,pow(v,1.54)*(.865+.031*sin(41.*a)),-.023)
			return [p,Vector2.ZERO,tint(Color("171419"),.88+.2*cos(a*45.+8.*v))]
		,false,s<0.)
		for i in 62:
			var a=s*(1.084+i*.0341+.019*sin(i*16.))
			var stray=i%3==1
			var radius=(.0019 if stray else .0066)*(.96+.23*cos(5.*i))
			var path=PackedVector3Array()
			var widths=PackedFloat32Array()
			for j in 21:
				var t=pow(j/20.,1.43)
				var pos=fall(a+.05*sin(10.*t+i)*t,t,.079*cos(12.*i))
				pos+=axis(a)*(.004+(.011 if stray else .005)*t+.015*t*cos(2.4*i))
				pos.x+=t*t*.016*sin(i*4.+t*14.)
				path.append(pos)
				widths.append(radius*(.41+.6*sin(t*2.6+.09))*(1.-.945*smoothstep(.67,1.,t)))
			strand(path,widths,tint(Color("1b1617"),.98+.24*sin(i)),HAIR,5,.48)
		for i in 9:
			var y=.138+i*.012
			var at=face(s*(1.19+.074*sin(i)),y)+Vector3(s*.001,0,.002)
			var end=at+Vector3(s*(.029+.011*sin(i)),i*.006-.245,.012*sin(i*3.))
			sweep(curve([at,at+Vector3(.019*s,-.067,-.011),end+Vector3(.008*s,.039,.01),end],5),.00081,Color("201d1d"),HAIR,4)

# Wind a frayed strip up from the side of the jaw. Its two edges lift
# clear of the stitching, particularly in profile or under the street lamp.
func selvage(side: float):
	var origin=1.074 if side>0. else 1.017
	panel(VEIL,8,38,func(u,v):
		var y=lerpf(.236,.018,v)
		var a=(origin+.147*cos(v*5.1)+.33*(u-.42)+.042*sin(16.*v)+.026*sin(71.*v)*(u-.5))*side
		var p=face(a,y)+axis(a)*(.003+.002*(.48+.52*cos(u*TAU))*sin(v*18.))
		var uv=Vector2(ORIGIN[int(ash)]+sin(a)*span(y),maxf(4.,absf(TOP-y)/STEP))/FACE_SIZE
		return [p,uv,tint(Color.WHITE,.92+.075*sin(7.*u))]
	,false,side<0.)
	for i in 14:
		var v=.14+i*.058
		var y=lerpf(.236,.018,v)
		var a=(origin+.147*cos(v*5.1)-.137+.042*sin(16.*v))*side
		var p=face(a,y)+axis(a)*.004
		var q=p+Vector3(.005*side,.003*sin(i),.002)
		strand([p,q,q+Vector3(0,-.007-.006*cos(i),.002)],[.00064,.00045,.0001],Color("655d56") if ash else FLAX,CLOTH,4)
	# Binding pulled under the chin, anchored in the collar.
	panel(VEIL,18,12,func(u,v):
		var a=side*lerpf(.48,2.27,u)
		var y=lerpf(.066,-.065,v)
		var p=face(a,maxf(.03,y))
		var q=Vector3(.067*sin(a),y,.075*cos(a)-.025)
		p=p.lerp(q,smoothstep(.062,-.043,y))
		p.y=y
		var uv=Vector2(ORIGIN[int(ash)]+side*(209.-u*53.),427.+v*159.)/FACE_SIZE
		return [p,uv,Color("8f8885")]
	,false,side<0.)

func make():
	panel(VEIL,104,82,func(u,v):
		var a=(u-.5)*TAU
		var y=lerpf(.267,-.011,v)
		var x=sin(a) if absf(a)<PI*.5 else signf(a)*(.7+.3*sin(absf(a)))
		var uv=Vector2(ORIGIN[int(ash)]+x*span(y),maxf(5.,absf((TOP-y)/STEP)))/FACE_SIZE
		var shade=.77+.23*smoothstep(-.3,.67,cos(a))
		return [face(a,y),uv,tint(Color.WHITE,shade)]
	)
	selvage(-1.)
	selvage(1.)
	bind()
	locks()
	return bake()
