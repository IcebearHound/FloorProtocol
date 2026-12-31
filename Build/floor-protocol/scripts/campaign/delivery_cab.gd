extends "res://scripts/campaign/parked_saloons.gd"
## Shared short-nose delivery cab, +Z forward. Keep the 4.34 m chassis,
## wheel openings, refrigerated box clearance and low registration mounts.
## The glass, returns, blade pivots and A-posts use the same two dies.
const RACK=Vector3(.366,1.032,1.108)
const TRIM=Color("383f40")
const PAD=Color("66574b")
const GRAIN=Color("997e63")
const LINING=Color("68665d")
const SEAL=Color("1b2225")
const EDGE=Color("899495")
const RIM=Color("c8d2d2")
const LIGHT=Color("efdcb6")

func coating(finish: int):
	if finish==PAINT:
		var enamel=ShaderMaterial.new()
		enamel.shader=preload("res://shaders/delivery_enamel.gdshader")
		enamel.set_shader_parameter("dust",preload("res://assets/fieldwork/rain_limewash.png"))
		return enamel
	if finish==PANE:
		var glass=ShaderMaterial.new()
		glass.shader=preload("res://shaders/delivery_glass.gdshader")
		glass.render_priority=3
		return glass
	return super.coating(finish)

# Raise the scuttle off the car sill and fold it down towards the grille.
# Leave every station aft of the cab, including the wheel wells, intact.
func sill(z: float,x: int) -> Array:
	var edge=super.sill(z,x)
	var lift=.052*smoothstep(0.,.41,z)+.1*smoothstep(.86,2.105,z)-.119*smoothstep(1.825,2.105,z)
	for i in range(2,edge.size()):
		edge[i].y+=lift
	if z>0.: edge[6].y-=.009
	return edge

static func wind(u: float,v: float) -> Vector3:
	return Vector3(u*(.696-.069*v),.826+.659*v,1.909-.411*v-.094*u*u+.057*v*(1.-v))

static func side_light(s: int,u: float,v: float) -> Vector3:
	return Vector3(s*(.77-.068*v+.027*v*(1.-v)),.826+.659*v,lerpf(.281,1.684-.411*v,u))

func pane(s: int):
	# One continuous, gently crowned windscreen; side returns meet the
	# rear pressing through a tapered window channel. UV is distance to frit.
	use(PANE)
	var steps=14 if not s else 4
	for j in 7:
		var v=j/6.
		for i in steps+1:
			var u=float(i)/steps
			var p: Vector3
			var n: Vector3
			if s:
				p=side_light(s,u,v)
				n=Vector3(s,(.041+.054*v)/.659,0.)
			else:
				var x=2.*u-1.
				p=wind(x,v)
				var slope=.188*x/(.696-.069*v)
				n=Vector3(slope,(.354+.114*v+.069*x*slope)/.659,1.)
			tool.set_uv(Vector2(u,v))
			point(p,n.normalized(),Color.WHITE)
			if i and j:
				var k=count-steps-3 # preceding row, preceding column
				if s>0:
					tri(k,k+1,count-1); tri(k,count-1,count-2)
				else:
					tri(k,count-1,k+1); tri(k,count-2,count-1)

func pillars(s: int):
	var right=Vector3.RIGHT*s
	var prev=[]
	var a_seal=PackedVector3Array()
	var b_seal=PackedVector3Array()
	var quarter=PackedVector3Array()
	for j in 7:
		var v=j/6.
		var a=wind(s,v)
		var b=side_light(s,1.,v)
		var rear=side_light(s,0.,v)
		var fold=[a,a+right*.032-Vector3.BACK*.011,b+right*.009+Vector3.BACK*.07,
			b+right*.011+Vector3.BACK*.022,b,b-right*.046,a-right*.013-Vector3.BACK*.047]
		var back=[rear,rear+right*.012-Vector3.BACK*.088,rear-right*.009-Vector3.BACK*.139,
			rear-right*.059-Vector3.BACK*.166,Vector3(0,rear.y,.115),Vector3(0,rear.y,.158),rear-right*.049-Vector3.BACK*.123,rear-right*.049]
		if j:
			for index in 2:
				var forward=index==0
				var group=fold if forward else back
				var last=prev[index]
				var normals=[Vector3.BACK,Vector3.BACK+right,right,right,-right,-right,-right] if forward else [
					right,right,-Vector3.BACK,-Vector3.BACK,right,Vector3.BACK,-right,Vector3.BACK]
				for k in group.size():
					if not forward and k==4: continue # centreline
					var next=(k+1)%group.size()
					var inner=k>=(4 if forward else 5)
					panel(last[k],group[k],group[next],last[next],normals[k],LINING if inner else LACQUER,GLAZE if inner else PAINT)
		prev=[fold,back]
		a_seal.append(a)
		b_seal.append(b)
		quarter.append(side_light(s,0.,v))
	for seal in [a_seal,b_seal,quarter]:
		sweep(seal,.011,SEAL,CLOTH,6)
	for v in [0.,1.]:
		rod(side_light(s,0.,v),side_light(s,1.,v),.019,SEAL,CLOTH,8)
	# Folded steel waist over the door, not a tube around a slab of glass.
	soft(Vector3(s*.752,.804,.974),Vector3(.075,.063,1.454),.027,LACQUER,PAINT,Basis.IDENTITY,.012)
	rod(Vector3(.724*s,1.49,.186),Vector3(.724*s,1.49,1.342),.009,EDGE,METAL,8)

func crown():
	# One die, rolled down towards both gutters. The leading edge bows
	# with the glass; the high point stays below the evaporator at 1.595.
	var ribs=[]
	for i in range(-10,11):
		var u=i*.1
		var x=u*.724
		var shoulder=pow(absf(u),12.)
		var rear=.1+.049*shoulder
		var brow=1.538-.105*u*u-.063*shoulder
		var h=1.591-.031*u*u-.033*shoulder
		ribs.append([Vector3(x,1.465,rear),Vector3(x,h-.046,rear),
			Vector3(x,h-.026,rear+.015),Vector3(x,h-.009,rear+.079),
			Vector3(x,h,.81),Vector3(x,h-.013,brow-.149),
			Vector3(x,h-.027,brow-.046),Vector3(x,h-.052,brow-.01),
			Vector3(x,1.465,brow)])
	use(PAINT)
	for i in ribs.size():
		var rib=ribs[i]
		var start=count
		for j in rib.size():
			var across=ribs[mini(i+1,ribs.size()-1)][j]-ribs[maxi(i-1,0)][j]
			var along=rib[mini(j+1,rib.size()-1)]-rib[maxi(j-1,0)]
			point(rib[j],along.cross(across),LACQUER)
			if i and j:
				var k=count-rib.size()-2
				tri(k,count-2,count-1)
				tri(k,count-1,k+1)
		if i==0 or i==ribs.size()-1: cap(start,rib.size(),i==0)
	for i in ribs.size()-1:
		panel(ribs[i][0],ribs[i][8],ribs[i+1][8],ribs[i+1][0],Vector3.DOWN,LINING,GLAZE)

func cab():
	shell(false)
	crown()
	# Only the short scuttle in front of the dashboard reaches the glass.
	soft(Vector3(0,.797,1.766),Vector3(1.572,.068,.336),.109,LACQUER,PAINT,Basis.IDENTITY,.012)
	soft(Vector3(0,.793,.205),Vector3(1.572,.076,.207),.057,LACQUER,PAINT,Basis.IDENTITY,.012)
	pane(0)
	for v in [0.,1.]:
		var seam=PackedVector3Array()
		for j in 15: seam.append(wind((j-7)/7.,v))
		sweep(seam,.014,SEAL,CLOTH)
	for s in [-1,1]:
		pane(s)
		pillars(s)
		mirror(s)
		for z in [FRONT,REAR]:
			var lip=PackedVector3Array()
			for j in 17:
				var a=PI*j/16.
				lip.append(Vector3(s*.783,.255+.316*sin(a),z+.319*cos(a)))
			sweep(lip,.017,BLACK,CLOTH)
	fascia()
	interior()

func mirror(s: int):
	var rot=Basis(Vector3.UP,.29*s)
	var at=Vector3(s*.937,1.042,1.497)
	var bracket=Vector3(.775*s,.876,1.566)
	# Two fixing points on a triangular corner gusset. The elbow and
	# the pivot seat underneath the mirror rather than through its face.
	var out=Vector3.RIGHT*s*.006
	panel(side_light(s,.83,0.)+out,side_light(s,1.,0.)+out,side_light(s,1.,.234)+out,side_light(s,.972,.23)+out,
		Vector3.RIGHT*s,SEAL,CLOTH)
	soft(bracket,Vector3(.074,.043,.122),.023,TRIM,CLOTH,SIDE,.012)
	sweep(PackedVector3Array([bracket,bracket+Vector3(.079*s,-.012,.004),
		at+Vector3(-.019*s,-.173,.014),at+Vector3(0,-.156,.014),at+Vector3(0,-.094,.014)]),.018,TRIM,CLOTH)
	rod(at+Vector3(0,-.143,.014),at+Vector3(0,-.093,.014),.028,EDGE,METAL)
	soft(at,Vector3(.171,.104,.247),.044,TRIM,CLOTH,rot*END,.036)
	soft(at-rot.z*.038,Vector3(.165,.035,.235),.036,SEAL,CLOTH,rot*END,.009)
	soft(at-rot.z*.054,Vector3(.144,.008,.214),.031,Color("96afb5"),METAL,rot*END)

func fascia():
	# Recess between two headlight buckets, with a narrow, rolled upper lip.
	soft(Vector3(0,.542,2.102),Vector3(.671,.059,.211),.048,EDGE,METAL,END,.015)
	soft(Vector3(0,.541,2.12),Vector3(.646,.036,.188),.033,SEAL,CLOTH,END,.009)
	for i in 4:
		var y=.482+i*.039
		box(Vector3(0,y,2.14),Vector3(.605,.014,.019),TRIM,GLAZE,Basis(Vector3.RIGHT,-.25))
		box(Vector3(0,y+.006,2.149),Vector3(.599,.003,.004),EDGE,METAL)
	for x in [-.214,0.,.214]:
		box(Vector3(x,.54,2.14),Vector3(.012,.166,.011),TRIM,CLOTH)
	for s in [-1,1]:
		var at=Vector3(s*.524,.545,2.096)
		var socket=at-Vector3.RIGHT*s*.048
		soft(at,Vector3(.361,.063,.206),.041,SEAL,CLOTH,END,.013)
		soft(socket,Vector3(.249,.076,.187),.043,EDGE,METAL,END,.016)
		# Bright fluted reflectors with a bulb cap visible under the glass.
		for x in [-1,1]:
			var axis=socket+Vector3(x*.057,.0,.038)
			turn(axis,[Vector2(.058,0),Vector2(.049,.008),Vector2(.043,.004),Vector2(.017,.001),Vector2(0,.006)],RIM,METAL,16,END)
		var corner=at+Vector3(.136*s,0,.015)
		soft(corner,Vector3(.078,.062,.174),.022,AMBER,GLAZE,END,.016)
		var lamp=socket+Vector3.BACK*.052
		use(PANE)
		var start=count
		for p in [Vector2(-1,-1),Vector2(-1,1),Vector2(1,1),Vector2(1,-1)]:
			tool.set_uv(p*.5+Vector2.ONE*.5)
			point(lamp+Vector3(.115*p.x,.081*p.y,0),Vector3(.23*p.x,.14*p.y,1.),LIGHT)
		tri(start,start+1,start+2); tri(start,start+2,start+3)
		soft(Vector3(.492*s,.269,2.121),Vector3(.266,.028,.061),.019,SEAL,CLOTH,END)
		rod(Vector3(.37*s,.271,2.137),Vector3(.614*s,.271,2.137),.004,EDGE,METAL,6)

func footwells():
	# Retain the rear undertray and drop the sheet between the two front
	# wheel tubs. The old flat engine pan ran up to seat height here.
	box(Vector3(0,.396,-.601),Vector3(1.245,.2,2.922),BLACK,CLOTH)
	box(Vector3(0,.318,1.461),Vector3(1.245,.044,1.202),BLACK,CLOTH)
	box(Vector3(0,.611,.165),Vector3(1.433,.438,.068),LINING,GLAZE)
	box(Vector3(0,.511,.526),Vector3(1.395,.138,.72),TRIM,GLAZE)
	box(Vector3(0,.573,1.515),Vector3(1.417,.511,.137),TRIM,GLAZE)
	soft(Vector3(0,.722,1.417),Vector3(1.396,.201,.304),.06,TRIM,GLAZE,Basis.IDENTITY,.034)
	soft(Vector3(0,.457,1.151),Vector3(.196,.239,.663),.079,TRIM,GLAZE,Basis.IDENTITY,.069)
	for s in [-1,1]:
		var x=.36*s
		box(Vector3(.614*s,.365,FRONT),Vector3(.117,.4,.63),BLACK,CLOTH)
		box(Vector3(.707*s,.69,.958),Vector3(.074,.268,1.55),TRIM,GLAZE)
		box(Vector3(.636*s,.561,FRONT),Vector3(.16,.026,.637),TRIM,GLAZE)
		box(Vector3(.331*s,.348,1.173),Vector3(.464,.022,.585),Color("373735"),GLAZE)
		# Seat plinth, rolled cushion and slightly lighter insert sit
		# behind the inner door pull, well below the painted waist.
		box(Vector3(x,.59,.64),Vector3(.438,.079,.435),SEAL,GLAZE)
		soft(Vector3(x,.65,.67),Vector3(.502,.17,.531),.079,PAD,GLAZE,Basis.IDENTITY,.055)
		soft(Vector3(x,.72,.708),Vector3(.37,.049,.394),.046,GRAIN,GLAZE,Basis.IDENTITY,.023)
		box(Vector3(.119*s,.688,.65),Vector3(.038,.154,.063),SEAL,GLAZE,Basis(Vector3.RIGHT,-.16))
		box(Vector3(.119*s,.762,.638),Vector3(.027,.008,.044),RUBY,GLAZE,Basis(Vector3.RIGHT,-.16))
		box(Vector3(.642*s,.697,.756),Vector3(.083,.058,.393),PAD,GLAZE)

func interior():
	# The rear bulkhead is opaque. Each seat, headrest and inner door
	# is physically behind the window; no camera-facing cabin impostor.
	footwells()
	soft(Vector3(0,.832,1.512),Vector3(1.417,.122,.547),.104,TRIM,GLAZE,Basis.IDENTITY,.038)
	soft(Vector3(.36,.915,1.381),Vector3(.48,.142,.271),.071,SEAL,GLAZE,Basis.IDENTITY,.058)
	rod(RACK,Vector3(.366,.901,1.375),.045,TRIM,GLAZE,12)
	for s in [-1,1]:
		var x=.36*s
		var lean=Basis(Vector3.RIGHT,-.148)
		soft(Vector3(x,.95,.425),Vector3(.522,.47,.176),.078,PAD,GLAZE,lean,.059)
		soft(Vector3(x,.969,.493),Vector3(.396,.407,.085),.04,GRAIN,GLAZE,lean,.033)
		for off in [-.072,.072]:
			rod(Vector3(x+off,1.159,.404),Vector3(x+off,1.26,.395),.012,EDGE,METAL,8)
		soft(Vector3(x,1.291,.386),Vector3(.29,.157,.14),.067,PAD,GLAZE,lean,.05)
		soft(Vector3(.674*s,.835,.819),Vector3(.086,.096,.974),.035,TRIM,GLAZE,Basis.IDENTITY,.021)
		box(Vector3(x,1.441,1.261),Vector3(.527,.036,.169),LINING,GLAZE,Basis(Vector3.RIGHT,.06))
	rod(Vector3(0,1.475,1.383),Vector3(0,1.363,1.268),.012,TRIM,CLOTH)
	soft(Vector3(0,1.36,1.261),Vector3(.211,.04,.076),.026,TRIM,CLOTH,END,.016)

# Interior trim, pivots and door hardware share the existing ranged mesh.
func near_cab(factory_wheel: bool):
	for s in [-1,1]:
		wiper(.466*s)
		var x=.811*s
		sweep(PackedVector3Array([Vector3(x,.233,.178),Vector3(x,.699,.178),
			Vector3(.803*s,.767,.181),Vector3(.78*s,.817,.202)]),.004,SEAL,GLAZE,6)
		sweep(PackedVector3Array([Vector3(x,.234,1.647),Vector3(x,.646,1.646),
			Vector3(.806*s,.75,1.672),Vector3(.781*s,.817,1.684)]),.004,SEAL,GLAZE,6)
		soft(Vector3(x,.659,.38),Vector3(.081,.019,.19),.033,SEAL,GLAZE,SIDE)
		soft(Vector3(.824*s,.669,.38),Vector3(.029,.027,.158),.013,EDGE,GLAZE,SIDE,.008)
		rod(Vector3(x,.608,.307),Vector3(.825*s,.608,.307),.013,RIM,GLAZE,8)
		for j in 6:
			var y=.482+j*.025
			rod(Vector3(s*.63,y,2.143),Vector3(s*.688,y,2.143),.003,LIGHT,GLAZE,6)
		# Piping follows the seat face, with the belt at the outside shoulder.
		for j in [-1,1]:
			var seam=Vector3(.36*s+j*.148,.973,.534)
			rod(seam-Vector3(0,.142,-.021),seam+Vector3(0,.142,-.021),.004,PAD,GLAZE,6)
		rod(Vector3(.651*s,1.352,.267),Vector3(.626*s,.804,.38),.016,SEAL,GLAZE,6)
	for i in 2:
		soft(Vector3(-.144+i*.162,.887,1.29),Vector3(.142,.086,.058),.024,SEAL,GLAZE)
		for k in 4:
			box(Vector3(-.144+i*.162,.863+k*.015,1.26),Vector3(.118,.006,.006),EDGE,GLAZE)
	if not factory_wheel:
		var tilt=Basis(Vector3.RIGHT,-1.12)
		var path=PackedVector3Array()
		for i in 25:
			path.append(RACK+tilt*Vector3(.177*cos(TAU*i/24.),0,.177*sin(TAU*i/24.)))
		sweep(path,.015,TRIM,GLAZE)
		soft(RACK,Vector3(.325,.054,.075),.032,TRIM,GLAZE,tilt,.016)
		soft(RACK,Vector3(.132,.079,.109),.039,SEAL,GLAZE,tilt,.02)

func wiper(u: float):
	# A sprung arm and its curved, offset squeegee hug the *same* die
	# as the pane. Keep the two blades parallel and parked below eye level.
	var foot=wind(u-.324,.015)
	rod(foot,foot+Vector3.BACK*.033,.024,SEAL,GLAZE)
	var centre=wind(u,.121)+Vector3.BACK*.026
	var arm=PackedVector3Array([foot+Vector3.BACK*.029,wind(u-.192,.054)+Vector3.BACK*.038,centre])
	sweep(arm,.0085,TRIM,GLAZE,6)
	var strip=PackedVector3Array()
	var spring=PackedVector3Array()
	for i in 9:
		var t=(i-4)*.25
		var p=wind(u+t*.413,.121+t*.044)
		strip.append(p+Vector3.BACK*.006)
		spring.append(p+Vector3.BACK*(.012+.014*(1.-t*t)))
	sweep(strip,.006,SEAL,GLAZE,6)
	sweep(spring,.004,TRIM,GLAZE,6)
	box(centre,Vector3(.046,.021,.023),TRIM,GLAZE,Basis(Vector3.UP,.2*u))
