extends "res://scripts/campaign/residential_mesh.gd"
## The other side of a porthole. Metres, local +Z is towards the viewer.
## No DCC, runtime subdivision or hand-placed coordinates in the street.
const BONE=Color("d2c6ac")
const WOUND=Color("431820")
const GUM=Color("661b20")
const VOID=Color("0a060b")
const WAX=Color("baa989")
const WET=Color("25181c")
const COAL=Color("11171a")
const EYE=5
const SKIN=6
const SCRIM=7
const LASH=8
const FORWARD=Basis(Vector3.RIGHT,PI*.5)
var rng=RandomNumberGenerator.new()

func _init():
	rng.seed=40717

func surface(finish: int) -> StandardMaterial3D:
	if finish<5: return super.surface(finish)
	var mat=super.surface(GLAZE if finish==EYE else PAINT)
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	if finish==EYE:
		mat.emission_enabled=true
		mat.emission=Color("ffd7a0")
		mat.emission_energy_multiplier=1.6
	elif finish==SKIN:
		mat.roughness=.56
		mat.uv1_triplanar=true
		mat.uv1_scale=Vector3.ONE*2.4
		mat.albedo_texture=preload("res://assets/fieldwork/old_zinc.png")
		mat.albedo_color=Color(1.46,1.38,1.27)
	elif finish==LASH:
		mat.roughness=.31
		mat.metallic_specular=.26
	else: mat.roughness=.76
	return mat

# Indexed rings with a common meridian at the right temple. Use finite
# tangents for the nose, tear ducts and folds instead of sphere normals.
func skin(grid: Array,colors: Array,finish: int):
	use(finish)
	var steps=grid[0].size()
	for j in grid.size():
		for i in steps:
			var dx=grid[j][(i+1)%steps]-grid[j][i-1]
			var dy=grid[mini(j+1,grid.size()-1)][i]-grid[maxi(j-1,0)][i]
			point(grid[j][i],dy.cross(dx).normalized(),colors[j][i])
		if j: join(count-steps*2,steps)

func egg(at: Vector3,size: Vector3,col: Color,finish:=PAINT,basis:=Basis.IDENTITY,steps:=14):
	var grid=[]; var colors=[]
	for j in steps/2+1:
		var lat=lerpf(-1.556,1.556,2.*j/steps)
		var row=[]; var dyes=[]
		for i in steps:
			var a=TAU*i/steps
			row.append(at+basis*(Vector3(cos(a)*cos(lat),sin(lat),sin(a)*cos(lat))*size))
			dyes.append(col)
		grid.append(row); colors.append(dyes)
	skin(grid,colors,finish)

func bell(x: float,y: float,a: float,b: float) -> float:
	return exp(-x*x/(a*a)-y*y/(b*b))

func cranium():
	var grid=[]; var colors=[]
	for j in 87:
		var y=lerpf(-.066,.153,float(j)/86.)
		var row=[]; var dyes=[]
		for i in 136:
			var a=i*TAU/136.
			var r=sqrt(maxf(.0001,1.-pow((y-.018)/.1351,2)))
			var x=.099*r*cos(a)*(.78+.22*smoothstep(-.062,-.012,y))
			var z=.111*r*sin(a)-.018
			var u=absf(x)-.044
			var v=y-.014-.13*u-.002*signf(x)
			var orbit=bell(u,v,.031,.025)
			var rim=bell(u,v,.039,.032)
			var ridge=bell(u,v-.027,.044,.015)
			var cheek=bell(u-.015,v+.034,.031,.031)
			var stain=bell(u+.007+.003*sin(y*138),0.,.009,1.)*smoothstep(-.01,.025,-v)
			var bridge=bell(x,y-.002,.012,.048)
			var tip=bell(x,y+.022,.012,.013)
			var nostril=bell(absf(x)-.012,y+.026,.007,.007)
			var line=bell(absf(x)-.031+.63*(y+.046),y+.05,.003,.022)
			var fat=smoothstep(-.03,.075,sin(a))
			z+=fat*(.009+ridge*.015+cheek*.021+bridge*.029+tip*.026+nostril*.014-orbit*.041-line*.004)
			z-=smoothstep(.051,.104,y)*.004
			var lip=smoothstep(-.048,-.066,y)
			row.append(Vector3(x,y+lip*(.006+.01*pow(absf(x)/.075,2)),z+lip*.004))
			var dye=BONE.lerp(Color("76645b"),clampf(.12+.27*(1.-fat)-.16*cheek+sin(x*73+y*35)*.074,0.,1.))
			dye=dye.lerp(Color("604344"),clampf((rim+line*.56+stain*.93+lip*.88)*fat,0.,1.))
			var scab=(sin(x*743.+y*62.+3.*sin(y*193.))*.18+.76)*stain
			dye=dye.lerp(VOID,maxf(smoothstep(.07,.59,orbit),scab)*fat)
			dye=dye.lerp(WOUND,clampf(bell(y+.052,absf(x)-.034,.016,.045)*fat*.86,0.,1.))
			dye=dye.lerp(WOUND,.24*nostril*fat)
			dyes.append(dye*rng.randf_range(.82,1.08))
		grid.append(row); colors.append(dyes)
	skin(grid,colors,SKIN)
	for side in [-1.,1.]:
		var socket=Vector3(side*.044,.014+side*.002,.074)
		egg(socket,Vector3(.027,.016,.015),VOID,SCRIM,Basis(Vector3.BACK,side*.14),32)
		for j in 10:
			var d=rng.randf_range(-.026,.009)
			var trail=PackedVector3Array()
			var span=rng.randf_range(.022,.059)
			for i in 12:
				var k=i/11.
				var x=absf(socket.x)+d+.003*sin(k*4.+j)
				var y=.003-k*span
				var r=sqrt(maxf(.0,1.-pow((y-.018)/.1351,2)))
				var z=.111*r*sqrt(maxf(.0,1.-pow(x/(.098*r),2)))-.008
				z+=bell(x-.059,y+.020,.037,.036)*.021
				trail.append(Vector3(side*x,y,z))
			sweep(trail,rng.randf_range(.0003,.0016),Color("31151c"),LASH,5)
		egg(Vector3(side*.009,-.030,.127),Vector3(.005,.0029,.0045),VOID,LASH,Basis(Vector3.FORWARD,side*.32))
		egg(Vector3(side*.092,-.006,-.016),Vector3(.013,.032,.021),WAX,SKIN)
		# Fine sutures over one temple; they are anchored to the skull,
		# not painted shadows stretching with the lower mandible.
		for j in 6:
			var s=side*(.064-j*.005)
			var h=.052+j*.009
			var end=Vector3(s,h,.082-j*.0018)
			if side>0: rod(end+Vector3(-.004,0,-.001),end+Vector3(.004,.003,-.003),.001,WOUND,LASH,6)
	# Wet palate. The jaw has its own hinge and the throat stretches behind it.
	egg(Vector3(0,-.054,.055),Vector3(.061,.014,.052),WOUND,GLAZE)
	teeth(1.)
	hair()

func teeth(side: float):
	for i in range(-8,9):
		var a=i*.153
		var root=Vector3(.056*sin(a),-.061 if side>0 else -.022,.046+.054*cos(a))
		var len=rng.randf_range(.011,.019)+(.007 if absi(i) in [4,5] else 0.)
		var turn_=Basis(Vector3.UP,a)*Basis(Vector3.RIGHT,rng.randf_range(-.21,.14))*Basis(Vector3.BACK,rng.randf_range(-.115,.115))
		var stain=WAX.lerp(Color("e9d1aa"),rng.randf())
		egg(root+Vector3.UP*side*.002,Vector3(.0078,.0068,.006),GUM,GLAZE,turn_)
		egg(root-Vector3.UP*side*(len*.34),Vector3(.0044,len*.63,.0044),stain,SKIN,turn_,10)
		if absi(i)%2==1:
			egg(root-Vector3(0,side*.003,.016),Vector3(.003,len*.96,.0041),WAX,SKIN,turn_,8)

func jaw():
	egg(Vector3(0,-.039,.037),Vector3(.061,.022,.064),WAX,SKIN,Basis.IDENTITY,32)
	egg(Vector3(0,-.025,.05),Vector3(.057,.013,.056),GUM,GLAZE,Basis.IDENTITY,32)
	egg(Vector3(0,-.018,.047),Vector3(.045,.012,.043),WOUND,GLAZE)
	for side in [-1.,1.]:
		egg(Vector3(.053*side,-.025,.017),Vector3(.014,.018,.058),WAX,SKIN,Basis(Vector3.RIGHT,.43))
		rod(Vector3(.044*side,-.037,.071),Vector3(.024*side,-.057,.087),.0017,WET,LASH,6)
	teeth(-1.)

func hair():
	# Bundles part in the middle and reveal the face. A second fringe
	# hangs lower on the left, leaving a cutout for both eyes.
	egg(Vector3(0,.038,-.051),Vector3(.112,.124,.109),COAL,LASH,Basis.IDENTITY,38)
	for i in 132:
		var side=1. if i%2 else -1.
		var offset=rng.randf_range(-.17,.16)
		var end=rng.randf_range(-.29,-.081)
		var path=PackedVector3Array()
		var edge=rng.randf_range(.065,.127)
		for j in 18:
			var t=j/17.
			var a=lerpf(offset,PI*.52+offset,t)
			var z=.062-absf(offset)*.66-.034*t
			path.append(Vector3(side*(sin(a)*edge+.025*t),.014+.146*cos(a),z+.086*sin(t*2.78)))
		var root=path[-1]
		for j in range(1,9):
			var t=j/8.
			path.append(root+Vector3(side*(.018*t+.004*sin(t*8+offset)),(end-root.y)*t,.029*t+.006*cos(t*7)))
		sweep(path,rng.randf_range(.001,.0058),Color("161319").lerp(Color("423035"),rng.randf()*.64),LASH,5)
	for i in 39:
		var x=rng.randf_range(-.092,.087)
		if absf(x)<.045 and i>13: continue
		var strand=PackedVector3Array()
		var drop=rng.randf_range(.10,.35)
		for j in 23:
			var t=j/22.
			strand.append(Vector3(x*(.19+.94*t)+.005*sin(i+t*5.),.149-drop*t,.085+.046*sin(t*2.)+.008*t))
		sweep(strand,rng.randf_range(.00024,.00098),COAL,LASH,4)

func pupil():
	egg(Vector3.ZERO,Vector3(.007,.007,.006),Color("3e332d"),GLAZE,Basis.IDENTITY,22)
	egg(Vector3(0,0,.005),Vector3(.005,.005,.002),Color("8c6241"),GLAZE)
	egg(Vector3(0,0,.007),Vector3(.0034,.0034,.0016),VOID,PAINT)
	egg(Vector3(.002,.003,.009),Vector3(.0012,.0013,.0012),Color.WHITE,EYE)

func shroud():
	var rows=[]; var colors=[]
	for j in 66:
		var t=j/65.
		var row=[]; var dye=[]
		for i in 96:
			var a=i*TAU/96.
			var seam=sin(a*21.+t*3.)
			var h=lerpf(-.88,.72,t)
			var f=.034*sin(13.*a+t)+.012*sin(21.*a-t*2.)
			var width=.16+.048*pow(1.-t,3)+.129*bell(t-.91,0.,.13,1.)-.19*smoothstep(.92,1.,t)
			var depth=.107+.049*sin(t*3.)+.052*(1.-t)-.068*smoothstep(.91,1.,t)
			var fold=(seam*.015+f)*(.35+.65*(1.-t))
			row.append(Vector3(cos(a)*(width+fold),h+f*1.6*pow(1.-t,7),sin(a)*(depth+fold)+.04*t*t))
			var rim=smoothstep(.76,.99,t)
			var c=Color("182123").lerp(Color("635955"),rim)
			c=c.lerp(Color("392324"),.58*smoothstep(.12,.0,t))
			var band=absf(t-.65+.026*sin(a*2.+1.))
			if band<.016: c=Color("804035")
			dye.append(c*(.79+seam*.18+f*2.))
		rows.append(row); colors.append(dye)
	skin(rows,colors,CLOTH)
	for i in 24:
		var a=TAU*i/24
		var foot=Vector3(.193*cos(a),-.775,.15*sin(a))
		rod(foot,foot+Vector3(.015,rng.randf_range(-.29,-.065),.09*cos(a)),rng.randf_range(.002,.009),WET,SCRIM,6)
	for i in 10:
		var band=PackedVector3Array()
		for j in 34:
			var a=j*TAU/33.
			band.append(Vector3(.092*cos(a),.65+i*.014+.026*sin(a+.15*i),.05+.095*sin(a)))
		sweep(band,.009,Color("877562") if i%3!=0 else Color("622222"),CLOTH,6)

func sleeve():
	turn(Vector3.ZERO,[Vector2(.052,-.46),Vector2(.073,-.44),Vector2(.052,-.4),Vector2(.061,-.25),Vector2(.089,-.08),Vector2(.084,0),Vector2(.043,.061),Vector2(.001,.07)],Color("2c3232"),CLOTH,20)
	for i in 3: rod(Vector3(0,-.39+.014*i,0),Vector3(0,-.38+.014*i,0),.064,WOUND,CLOTH,14)

func wrist():
	turn(Vector3.ZERO,[Vector2(.028,-.45),Vector2(.024,-.417),Vector2(.031,-.32),Vector2(.055,-.136),Vector2(.045,-.03),Vector2(.038,.02)],WAX,SKIN,14)
	for i in 7:
		var a=i*TAU/7
		rod(Vector3(.029*sin(a),-.35,.029*cos(a)),Vector3(.045*sin(a),-.09,.045*cos(a)),.003,WET,LASH,6)

func claw():
	egg(Vector3(0,-.045,0),Vector3(.054,.079,.023),WAX,SKIN,Basis.IDENTITY,22)
	for i in 5:
		var x=(i-1.5)*.025
		var start=Vector3(x,-.091+.006*absf(i-2.),0)
		if i==4: start=Vector3(.043,-.025,0.)
		var curl=Vector3(x*.67,-[.075,.086,.089,.066,.058][i],-.025)
		var a=start+curl
		var b=a+Vector3(.006,-.032,-.049)
		var nail=b+Vector3(-.009,.003,-.044)
		rod(start,a,.011,WAX,SKIN,10); rod(a,b,.0089,BONE,SKIN,9)
		egg(a,Vector3.ONE*.013,WAX,SKIN, Basis.IDENTITY,10)
		egg(b,Vector3.ONE*.009,WOUND,GLAZE, Basis.IDENTITY,10)
		rod(b,nail,.006,WET,LASH,7)
		rod(start,Vector3(.005,-.02,.022),.0035,WET,LASH,6)

func tissue():
	egg(Vector3.ZERO,Vector3(.052,.052,.044),VOID,SCRIM)
	for i in 46:
		var x=.049 if i%2 else -.049
		var z=.006+.017*cos(i*7.)
		var off=rng.randf_range(-.009,.008)
		var p=Vector3(x+off,-.052,z)
		var b=Vector3(x*1.11+off*.52,.052,z+.008)
		var m=(p+b)*.5+Vector3(-.014*signf(x),.003,-.009)
		sweep(PackedVector3Array([p,p.lerp(m,.62),m,m.lerp(b,.62),b]),rng.randf_range(.00052,.0025),GUM.lerp(WET,rng.randf()),GLAZE,6)

func token():
	# The small laundry check reappears over their eyes on collection day.
	soft(Vector3.ZERO,Vector3(.068,.006,.144),.002,Color("d5c5ac"),SKIN,FORWARD)
	for i in 3:
		box(Vector3(0,.054-i*.005,.003),Vector3(.064,.002,.001),WOUND)
	var deep=Color("7a1514")
	for x in [-.026,-.004,.021]: box(Vector3(x,0,.004),Vector3(.005,.046,.001),deep)
	for y in [-.021,.021]: box(Vector3(-.015,y,.004),Vector3(.023,.005,.001),deep)
	box(Vector3(.016,-.006,.004),Vector3(.029,.005,.001),deep)
	rod(Vector3(.004,-.006,.004),Vector3(.016,.023,.004),.0025,deep,PAINT,8)
	for i in 11:
		box(Vector3(-.027+.005*i,-.05,.003),Vector3(rng.randf_range(.001,.003),.012,.001),WET)

func sculpt(part: String) -> ArrayMesh:
	call(part)
	return bake()
