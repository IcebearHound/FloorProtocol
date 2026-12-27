extends "res://dev/rain_atelier.gd"
## The cape, tunic, both sleeves and three layers of the skirt are a single
## skinned garment. All distances are in metres in the binding stance.
const CHEST=[
	[.661,.107,.111,.008],[.611,.107,.111,-.003],[.574,.144,.133,-.012],
	[.532,.203,.147,-.012],[.47,.232,.157,-.008],[.394,.235,.168,-.004],
	[.325,.225,.161,-.005],[.248,.218,.154,-.007],[.177,.207,.154,-.01],
	[.137,.215,.157,-.008],[.117,.202,.147,-.007],[.08,.196,.144,-.001],
	[.054,.209,.151,.0],[-.034,.228,.162,0.]]
const FRONT=[
	[.661,6,49,47],[.604,45,62,62],[.553,72,96,104],[.451,139,115,120],
	[.344,208,131,131],[.222,277,117,119],[.129,313,108,115],
	[.099,331,103,112],[.061,353,101,110],[-.034,404,114,123]]
const SLEEVE=[
	[.078,.024,.038,.0],[.054,.069,.084,.0],[.0,.087,.104,.0],
	[-.079,.09,.105,.0],[-.175,.083,.098,.0],[-.222,.086,.091,.0],
	[-.265,.072,.081,.0],[-.306,.085,.09,.0],[-.341,.078,.081,.0],
	[-.391,.086,.092,.0],[-.435,.076,.086,.0],[-.506,.082,.084,.0],
	[-.579,.078,.08,.0],[-.631,.076,.076,.0],[-.651,.078,.079,.0]]
const JET=Color("453332")
const SILK=Color("9c855d")

func frock(a: float,y: float) -> Vector3:
	var p=line(CHEST,y)
	var centre=smoothstep(.1,.4,absf(a))
	var gather=smoothstep(.101,.185,y)*(1.-smoothstep(.445,.562,y))
	var fold=.008*sin(a*17.+y*2.2)+.004*sin(a*31.+sin(y*8.))+.003*sin(a*11.-y*8.)
	var wrap=.005*sin(y*58.-a*4.5)+.004*sin(y*41.+a*2.+sin(y*23.))
	var w=(centre*fold+.6*wrap)*gather+.002*cos(4.*a-45.*y)
	var collar=.004*sin(a*8.+y*38.)*smoothstep(.54,.62,y)
	return Vector3(sin(a)*(p.x+w),y+.004*sin(a*3.)*gather,p.z+cos(a)*(p.y+w+collar))

func tunic():
	pin(Rig.BACK)
	# Under the collar the cloth continues to the nape even with a full
	# head tilt. The back uses unmarked folds, not a second set of frogs.
	panel(WEFT,56,23,func(u,v):
		var a=(u-.5)*TAU
		var r=.064+.009*smoothstep(.25,.66,v)+.003*cos(v*31.+3.*sin(a))
		var p=Vector3(sin(a)*r,.721-.175*v,cos(a)*(r+.014)+.029-.02*v)
		return [p,swatch(u*2.,v*.56,not ash),Color("b4a599")]
	)
	panel(ROBE,90,58,func(u,v):
		var a=(u-.5)*TAU
		var y=lerpf(.661,-.034,v)
		var m=line(FRONT,y)
		var x=(1082. if ash else 444.)+sin(a)*(m.z if ash else m.y)
		var uv=Vector2(x,m.x)
		if absf(a)>1.624:
			uv=Vector2((892 if ash else 262)+35.*sin(a),254.+210.*v)
		var shade=.94+.06*cos(a)*smoothstep(.08,.22,y)-.22*ridge((y-.121)/.026)-.18*ridge((y-.577)/.056)
		return [frock(a,y),uv/CUT_SIZE,tint(Color.WHITE,shade)]
	)
	collar()
	for j in (3 if ash else 4):
		var y=[.391,.279,.168][j] if ash else [.553,.451,.344,.222][j]
		var a=(-.348 if ash else 0.)
		var at=frock(a,y)+axis(a)*.005
		var r=Basis(Vector3.UP,a*.71)*Basis(Vector3.BACK,.079 if ash else -.02)
		for s in [-1.,1.]:
			var path=[]
			for d in [Vector3(0,.005,0),Vector3(.035,.004,0),Vector3(.044,.007,-.002),Vector3(.05,0,-.003),Vector3(.044,-.007,-.002),Vector3(.03,-.004,0),Vector3(0,-.005,0)]:
				path.append(at+r*Vector3(d.x*s,d.y,d.z))
			sweep(curve(path,2),.0037,FLAX if ash else Color("594636"),CLOTH,6)
		seed_bead(at+r.z*.004,Vector3(.011,.011,.009),FLAX if ash else GILT,CLOTH if ash else METAL,14,r)
		if not ash: seed_bead(at+r.z*.011,Vector3(.005,.005,.003),GREEN,METAL,8,r)

func collar():
	# Return the top edge in toward the neck. The two overlapping folds
	# close at opposite sides so a deep listening tilt still shows cloth.
	panel(WEFT,66,9,func(u,v):
		var a=(u-.5)*TAU
		var p=frock(a,.658)
		p+=axis(a)*(.006-.054*v)
		p.y+=.014*sin(PI*v)+.004*cos(a*6.)+.017*v
		return [p,swatch(2.*u,v*.32,ash),Color("988973").darkened(.57*v)]
	)
	for sign_side in [-1.,1.]:
		panel(WEFT,94,10,func(u,v):
			var a=(u-.5)*TAU
			var lap=.027*sign_side*sin(a)
			var edge=.66+.006*cos(3.*a)-.011*cos(a)+lap
			var y=edge-v*.067+.002*cos(13.*a+4.*v)
			var p=frock(a,y)
			p+=axis(a)*(.008+.009*v+.005*sin(10.*v-.44*sin(4.*a))+.004*sign_side)
			var source=.42*v+.33 if ash else .984-.306*v
			var dark=.75+.2*v+.05*sin(11.*v)
			return [p,swatch(2.*u+.11*sign_side,source,ash),tint(Color.WHITE,dark)]
		)

func shoulder_pin(a: float,amount: float):
	pin(Rig.BACK,Rig.CANE if a<0 else Rig.BELL,amount)

func mantle(u: float,v: float,layer: int) -> Array:
	var high=layer==1
	var open=.312 if not ash else .49
	var a=lerpf(open,TAU-open,u)
	var side=absf(sin(a))
	var fore=cos(a)
	var fold=sin(14.*a+.51*sin(4.*v+a))+.45*sin(25.*a-1.61*v)+.24*sin(37.*a+v*2.3)
	var fringe=0.
	if ash: fringe=(.032*cos(9.*a)+.019*sin(24.*a)+.016*cos(61.*a)+.014*cos(113.*a))*pow(v,8.)
	var rim=(.337 if high else .238)+.028*side+.011*fold
	if ash: rim+=.047*sin(a*4.+1.4)+(.033 if high else -.054)
	var y=lerpf(.608,rim,v)+fringe+.009*cos(a*4.)-.014*sin(PI*v)*side
	var xz=lerpf(.119,.356 if high else .372,pow(v,.487))
	var rz=lerpf(.13,.211 if high else .215,pow(v,.65))
	var w=.012*fold*smoothstep(.0,.92,v)+(.009 if high else .0)
	var p=Vector3(sin(a)*(xz+w),y,fore*(rz+w)-.014)
	# Let the shoulder pull the cape up with the arm. Its inner edge
	# remains held under the neckband even at maximum extension.
	var lift=sin(a)*smoothstep(.081,.311,absf(p.x))
	shoulder_pin(lift,.61*absf(lift)*smoothstep(.07,.95,v))
	var end=1. if not high or ash else .82
	var uv=swatch(3.47*u+.23*layer+.04*sin(7.*a),v*end,ash)
	var ao=(.862+.076*fold)*(.71+.27*v if not high else 1.)
	return [p,uv,tint(Color.WHITE,ao)]

func cape():
	for layer in 2:
		panel(WEFT,166,19,func(u,v): return mantle(u,v,layer),false)
		# A curled edge with a broken binding or threads pulled from the
		# selvage. It has thickness even when seen directly from below.
		panel(CLOTH,166,3,func(u,v):
			var p: Vector3=mantle(u,1.,layer)[0]
			var radial=Vector3(p.x,0,p.z).normalized()
			p+=radial*(.004*cos(v*PI))+Vector3.DOWN*(.003*sin(v*PI))
			return [p,Vector2.ZERO,(FLAX if ash else SILK).darkened(.2*v)]
		,false)
		if ash:
			for j in 93:
				var u=fposmod(j*.61803,.999)
				var p=mantle(u,1.,layer)[0]
				var tip=p+Vector3(.013*cos(j),-.028-.024*sin(j*7.),.012*cos(j*3.))
				strand([p,p.lerp(tip,.47)+Vector3(.002,-.006,-.004),tip],[.00162,.00092,.00018],FLAX,CLOTH,4)
	pin(Rig.BACK)

func sleeve_pin(side: int,y: float):
	var b=Rig.CANE if side<0 else Rig.BELL
	var joint=-Rig.UPPER
	if y>-.083:
		pin(Rig.BACK,b,smoothstep(.083,-.065,y))
	elif y>joint:
		pin(b,b+1,smoothstep(joint+.117,joint,y))
	else:
		pin(b+1,b+2,smoothstep(joint,joint-.125,y))

func sleeve_point(a: float,y: float,side: int) -> Vector3:
	var p=line(SLEEVE,y)
	var elbow=ridge((y+Rig.UPPER)/.138)
	var fold=sin(95.*y+2.*sin(a+.5)+.86*sin(y*41.))
	var pinch=sin(y*141.-a*2.+2.1*sin(31.*y+a))
	var rip=.0036*sin(9.*a+y*5.)+.0028*sin(a*6.-16.*y)
	var deep=(.0077*fold+.0049*pinch)*(.36+elbow*.74)+rip
	deep*=1.-smoothstep(.548,.63,-y)
	if ash: deep+=.017*smoothstep(.39,.62,-y)+.005*sin(a*9.+4.*y)
	var hem=smoothstep(.6,.65,-y)
	var t=y+hem*(.004*cos(a*4.)+(.013*sin(a*13.)+.011*cos(a*6.) if ash else 0.))
	var pos=Vector3(sin(a)*(p.x+deep),t,cos(a)*(p.y+deep))
	return Rig.socket(side)+pos

func sleeve(side: int):
	panel(WEFT,50,68,func(u,v):
		var a=(u-.5)*TAU
		var y=lerpf(.078,-.651,v)
		var p=sleeve_point(a,y,side)
		sleeve_pin(side,y)
		var shade=.89+.065*cos(a)-.235*ridge((y+.122)/.097)
		var color=Color("661b16") if ash and side>0 and absf(y+.194+.015*sin(a))<.036 else Color.WHITE
		return [p,swatch(u+.023*sin(3.*a)*v,v,ash),tint(color,shade)]
	)
	# Fold the cuff back around the wrist. The shadow in the open end is
	# part of the mesh, not a dark ring painted onto the outside.
	panel(WEFT,50,5,func(u,v):
		var a=(u-.5)*TAU
		var out=sleeve_point(a,-.651,side)
		sleeve_pin(side,-.651)
		var p=out.lerp(Rig.socket(side)+Vector3.DOWN*.627+axis(a)*.032,pow(v,1.45))
		p.y-=.006*sin(v*PI)
		return [p,swatch(u,1.-v*.14,ash),Color.WHITE.darkened(.77*v)]
	)
	if ash:
		sleeve_pin(side,-.65)
		for i in 31:
			var a=i*TAU/31.
			var p=sleeve_point(a,-.651,side)
			var end=p+Vector3(sin(a)*.011,-.039+.032*cos(i),.007*cos(i))
			if side<0: end=p+Vector3(.005*sin(a),-.011,-.025+.017*cos(i))
			strand([p,p.lerp(end,.55)+Vector3(.004,0,.003),end],[.0014,.00092,.0003],FLAX,CLOTH,4)
	pin(Rig.BACK)

func skirt_pin(a: float,y: float):
	var thigh=Rig.LEFT_KNEE if a<0 else Rig.RIGHT_KNEE
	var weight=smoothstep(.072,-.27,y)
	var train=smoothstep(.85,2.55,absf(a))*weight
	if y>-.293:
		pin(Rig.BACK,thigh,weight,train)
	else:
		pin(thigh,thigh+1,smoothstep(-.293,-.63,y),train)

func skirt(side: int,layer: int):
	var inside=layer==0
	var rag=layer==2
	var n=48 if rag else 76
	panel(ROBE,n,36,func(u,v):
		var flare=smoothstep(.09,.97,v)
		var start=(-.085 if inside else .19 if rag else .018)+flare*(.264 if inside else .53 if rag else .35)
		var finish=1.424 if rag else PI+.14
		var a=side*lerpf(start,finish,u)
		var gate=sin(11.*a+.66*sin(4.*v))
		var seam=sin(23.*a+.47*sin(4.*v+5.*a))+.39*sin(35.*a-1.4*v)+.28*gate
		var fold=.0135*seam+.008*gate+.005*sin(13.*a+1.87*v)
		var edge=.053*sin(6.*a+.5)+.029*seam+.017*cos(63.*a)+.012*sin(101.*a)
		if not ash: edge*=.52
		var ht=.825 if ash else .778
		if inside: ht-=.042+.083*ridge((a-side*start)/.95)
		if rag: ht-=.223+.082*cos(a*6.)
		if not inside: ht-=.135*ridge((a-side*start)/.69)
		var y=.082-v*ht+edge*pow(v,7.)
		var taper=smoothstep(.0,.34,v)
		var layer_pad=(-.03 if inside else .019 if rag else 0.)*taper
		var rel=(fold*(.37+taper*.69)+layer_pad)
		var x=.178+.066*taper+.062*v+rel
		var z=.129+.073*taper+.06*v+rel
		var p=Vector3(sin(a)*x,y,cos(a)*z-.072*v*v)
		var seep=side*sin(absf(a))
		var width=lerpf(108.,191.,pow(v,.61))
		var uv=Vector2((1082. if ash else 444.)+seep*width,lerpf(339.,966. if not rag else 772.,v))
		if inside or cos(a)<-.255:
			uv=Vector2((1044. if ash else 428.)+seep*48.,lerpf(447.,963.,v))
		var shade=(.872+.069*seam)*(.61 if inside else 1.)*(1.-.36*pow(v,4.))*(.79+.21*smoothstep(0.,.164,v))
		skirt_pin(side*maxf(.01,absf(a)),y)
		return [p,uv/CUT_SIZE,tint(Color.WHITE,shade)]
	,false,side<0)
	pin(Rig.BACK)

func waist_point(a: float,t: float) -> Vector3:
	var p=Vector3(sin(a)*.219,.094+.033*t+.009*sin(a*3.-1.),cos(a)*.165-.003)
	return p+axis(a)*(.004*cos(9.*a+t*3.)+.003*sin(53.*a+t))

func belt():
	pin(Rig.BACK)
	panel(ROBE,84,9,func(u,v):
		var a=(u-.5)*TAU
		var p=waist_point(a,1.-v*2.)-axis(a)*.003
		var uv=Vector2((1083. if ash else 443.)+96.*sin(a),315.+v*33.)/CUT_SIZE
		return [p,uv,Color.WHITE]
	)
	for j in 5:
		var p=PackedVector3Array()
		for i in 99:
			var a=TAU*i/98.
			var t=lerpf(-.84,.86,j*.25)+.19*sin(a*3.+j*1.7)
			p.append(waist_point(a,t))
		var hue=(OXBLOOD if j in [1,3] or ash else JET).darkened(.22+.085*cos(j*2.))
		sweep(p,.0076,hue,CLOTH,7)
	# Two turns and a draw loop at the same pin as the hanging cords.
	var k=Rig.KNOT+Vector3(.0,.0,.016)
	for side in [-1.,1.]:
		var loop=[k+Vector3(-.018,-.015*side,-.014),k+Vector3(0,-.021*side,.016),k+Vector3(.015,.0,.021),k+Vector3(.009,.025*side,.01),k+Vector3(-.013,.018*side,.0),k+Vector3(-.024,.0,-.012)]
		sweep(curve(loop,4),.008,OXBLOOD if ash else JET,CLOTH,7)
	# The tails of the knot and the folded papers are constrained to a
	# separate pendulum, rather than swimming across the moving knees.
	pin(Rig.CORD)
	for i in 3:
		var path=PackedVector3Array()
		for j in 24:
			var t=j/23.
			path.append(k+Vector3(.024*(i-1)*t+.008*sin(8.*t+i),-(.31+.081*i)*t,.011+.076*t+.018*sin(3.*t)))
		sweep(path,.0046,OXBLOOD if i else KNOT,CLOTH,6)
		seed_bead(path[-3],Vector3(.009,.012,.009),GILT,METAL,9)
		for j in 4:
			var tip=path[-1]+Vector3(.014*cos(j*5.),-.059+.018*cos(j),.013*sin(j*5.))
			strand([path[-3],path[-1],tip],[.003,.0025,.00034],OXBLOOD,CLOTH,4)
	if ash:
		slip(k,0); slip(k,1); slip(k,2)
	else:
		pin(Rig.BACK)
		slip(Vector3(-.118,.109,.152),-1)
	pin(Rig.BACK)

func slip(at: Vector3,index: int):
	var copied=index<0
	var length=.176 if copied else .228+.045*index
	var offset=Vector3.ZERO if copied else Vector3(.042*(index-1),-.087-.041*index,.043+index*.013)
	var top=at+offset
	if not copied: sweep(curve([at,at.lerp(top,.32)+Vector3(.007,0,.012),top]),.0034,OXBLOOD,CLOTH,5)
	var rot=Basis(Vector3.BACK,.18 if copied else (index-.65)*.13)
	panel(ROBE,14,16,func(u,v):
		var x=u-.5
		var z=.046*v+.012*sin(5.*v)+.021*x*x
		if copied: z+=.019*x
		var y=-v*length+(.008*sin(35.*u)+.006*cos(u*17.))*pow(v,11.)
		var p=top+rot*Vector3(x*(.069 if copied else .061),y,z)
		var uv=Vector2(376.-v*18.+x*29.,334.+v*91.) if copied else Vector2(1149.+v*16.+x*31.,418.+v*133.)
		return [p,uv/CUT_SIZE,Color.WHITE.darkened(.045*sin(v*7.))]
	,false)
	seed_bead(top+Vector3(0,-.008,.005),Vector3(.004,.005,.003),GREEN)

func make():
	skinned=true
	tunic()
	for side in [-1,1]:
		sleeve(side)
		for layer in (3 if ash else 2): skirt(side,layer)
	cape()
	belt()
	return bake()
