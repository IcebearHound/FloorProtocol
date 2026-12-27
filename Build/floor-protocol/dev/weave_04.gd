extends "res://scripts/campaign/residential_mesh.gd"
## Offline forms for B04. All placements are in the unrotated laundry prefab.
## The cut braid, sprung bin, turned ribs and towel edges share five surfaces.
const CANE=5
const TERRY=6
const WICKER=preload("res://assets/night_round/cane.png")
const TOWEL=preload("res://assets/night_round/terry.png")
const FLAX=Color("c28b54")
const LIGHT=Color("e1b781")
const BARK=Color("93603d")
const GREEN=Color("365f5c")
const SEAM=Color("dbbc8f")
const N=44

func surface(finish: int) -> StandardMaterial3D:
	if finish<CANE: return super.surface(finish)
	var m=super.surface(PAINT)
	m.albedo_texture=WICKER if finish==CANE else TOWEL
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness=.69 if finish==CANE else .94
	m.metallic_specular=.25 if finish==CANE else .14
	if finish==TERRY:
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
		m.texture_repeat=false
	return m

func plait():
	use(CANE)
	# Loops run up the outside and then down inside the rim. Darken the
	# bottom courses by vertex, rather than baking a camera-side highlight.
	var courses=[
		Vector4(.225,.020,.975,.47),Vector4(.237,.064,.876,.87),
		Vector4(.268,.258,.508,1.),Vector4(.284,.422,.217,.99),
		Vector4(.289,.490,.066,.94),Vector4(.289,.514,.024,.69),
		Vector4(.271,.514,.024,.85),Vector4(.269,.476,.097,.77),
		Vector4(.254,.281,.496,.60),Vector4(.219,.049,.962,.31)]
	for k in courses.size():
		var c=courses[k]
		for j in N+1:
			var a=TAU*j/N
			var axis=Vector3(cos(a),0,sin(a))
			var pos=axis*(c.x+.0018*sin(a*7.0)) + Vector3.UP*(c.y+.0017*sin(a*4.))
			var light=c.w*(.96+.04*cos(a*7.))
			tool.set_uv(Vector2(j*4./N,c.z))
			point(pos,(axis-Vector3.UP*.09).normalized()*(1 if k<6 else -1),Color(light,light,light))
		if k: join(count-2*(N+1),N+1,false)
	turn(Vector3.ZERO,[Vector2(0,0),Vector2(.218,0),Vector2(.232,.006),Vector2(.24,.025),Vector2(.238,.044),Vector2(.235,.049),Vector2(0,.050)],BARK,PAINT,N)
	for y in [.012,.029,.044]:
		ring(.235,y,.006,LIGHT if y==.029 else FLAX)
	# A double cane rim with dark separator and a lighter raised bead.
	ring(.276,.513,.014,BARK); ring(.290,.498,.008,FLAX)
	ring(.287,.515,.015,FLAX); ring(.285,.527,.006,LIGHT)
	for i in 16:
		var a=TAU*i/16.0
		var v=Vector3(cos(a),0,sin(a))
		var colour=BARK if i%4==0 else LIGHT
		for delta in ([-.005,.005] if i%4==0 else [0.]):
			var path=PackedVector3Array()
			for step in 7:
				var angle=PI*step/6.
				path.append(v*(.283+.021*cos(angle))+Vector3.UP*(.494+.04*sin(angle))+v.cross(Vector3.UP)*delta)
			sweep(path,.0033,colour,PAINT,4)
	for side in [-1,1]:
		var grip=PackedVector3Array()
		for i in 17:
			var t=PI*i/16.
			grip.append(Vector3(side*(.258+.018*sin(t)),.501+.084*sin(t),.105*cos(t)))
		sweep(grip,.016,BARK,PAINT)
		var cord=PackedVector3Array()
		for i in 61:
			var t=PI*i/60.
			var pt=Vector3(side*(.258+.018*sin(t)),.501+.084*sin(t),.105*cos(t))
			cord.append(pt+Vector3(cos(t*23.),sin(t*23.)*sin(t),sin(t*23.)*cos(t))*.014)
		sweep(cord,.0045,LIGHT,PAINT,4)

func ring(rad: float,h: float,bead: float,tint: Color,finish:=PAINT):
	var section=[]
	for i in 7:
		var a=TAU*i/6.
		section.append(Vector2(rad+bead*cos(a),h+bead*sin(a)))
	turn(Vector3.ZERO,section,tint,finish,32)

# A double-folded piece resting on the lip. Use a centreline arc for the UVs:
# the swallows have the same size over the crown and down the hanging end.
func towel(crossing: bool,colour: Color):
	var path=PackedVector2Array([
		Vector2(-.142,.446),Vector2(-.123,.510),Vector2(-.066,.552),
		Vector2(.034,.574),Vector2(.132,.560),Vector2(.224,.545),
		Vector2(.288,.543),Vector2(.309,.524),Vector2(.311,.485),
		Vector2(.305,.372),Vector2(.299,.246),Vector2(.319,.184)])
	var rail=PackedVector2Array()
	for k in path.size()-1:
		for i in 4:
			rail.append(path[k].cubic_interpolate(path[k+1],path[maxi(k-1,0)],path[mini(k+2,path.size()-1)],i*.25))
	rail.append(path[-1])
	var length=0.
	for i in range(1,rail.size()): length+=rail[i].distance_to(rail[i-1])
	var travel=0.
	var points=[]
	var samples=[]
	const WIDTH=32
	for row in rail.size():
		var axis=rail[row]
		if row: travel+=axis.distance_to(rail[row-1])
		var v=travel/length
		samples.append(v)
		var t=smoothstep(.5,.74,v)
		points.append([])
		for i in WIDTH+1:
			var u=i/float(WIDTH)
			var x=(u-.5)*.301
			var fold=.009*sin(u*PI*7.+v*4.)+.004*sin(u*39.-v*4.)
			var rise=(.022*sin(x*12.+.35)+.011*cos(x*31.))*(1.-t)
			var dip=(.014*sin(u*8.)+.012*cos(u*5.4)+x*.106)*smoothstep(.67,.94,v)
			var pos=Vector3(x+.011*sin(v*8.+u),axis.y+rise+dip+fold*(1.-t),axis.x+t*fold)
			if crossing:
				pos.z+=.009*t
				pos.x+=.018*sin(5.*v)
			points[row].append(pos)
	use(TERRY)
	var seam=PackedVector3Array()
	var start=count
	for row in rail.size():
		for i in WIDTH+1:
			var base=points[row][i]
			var across=points[row][mini(i+1,WIDTH)]-points[row][maxi(0,i-1)]
			var onward=points[mini(rail.size()-1,row+1)][i]-points[maxi(0,row-1)][i]
			var normal=onward.cross(across).normalized()
			var dark=1.0 if i>0 and i<WIDTH else .76
			tool.set_uv(Vector2(i/float(WIDTH),.01+.98*samples[row]))
			point(base,normal,colour.darkened(1.-dark))
			if row==rail.size()-1: seam.append(base)
		if row: join(start+(row-1)*(WIDTH+1),WIDTH+1,false)
	sweep(seam,.0045,Color("9d4631"),PAINT,6)

func hamper(full: bool,crossing: bool):
	plait()
	if not full: return
	# Inside the basket rather than laid on its rim: the cotton has a
	# separate folded edge behind the draped towel.
	for i in 3:
		var depth=.411-.021*i
		var tint=[INK,Color("a8c6bf"),IVORY][i]
		soft(Vector3(0,.381+.052*i,-.035),Vector3(.34,.057,depth),.042,tint,CLOTH,Basis(Vector3.UP,.092*(i-1)),.014)
	for side in [-1,1]:
		var centre=Vector3(.174*side,.482,-.026)
		var tilt=Basis(Vector3.UP,side*.2)*Basis(Vector3.RIGHT,PI*.5)
		turn(centre,[Vector2(.008,-.126),Vector2(.046,-.126),Vector2(.069,-.118),Vector2(.069,.124),Vector2(.065,.133),Vector2(.008,.133)],IVORY if side>0 else GREEN,CLOTH,24,tilt)
		turn(centre,[Vector2(.04,.133),Vector2(.043,.136),Vector2(.023,.135)],SEAM,CLOTH,20,tilt)
	towel(crossing,Color("e1cfd4") if crossing else Color.WHITE)

func disposal():
	# Rolled foot, fluted steel, a cream swivel cap recessed within a dark collar.
	turn(Vector3.ZERO,[Vector2(0,0),Vector2(.232,0),Vector2(.25,.009),Vector2(.252,.047),Vector2(.244,.063),Vector2(.232,.064)],INK,PAINT,36)
	turn(Vector3.ZERO,[Vector2(.236,.05),Vector2(.244,.059),Vector2(.267,.651),Vector2(.274,.680),Vector2(.273,.704),Vector2(0,.705)],GREEN,PAINT,36)
	for i in 24:
		var angle=TAU*i/24.
		var normal=Vector3(cos(angle),0,sin(angle))
		rod(normal*.245+Vector3.UP*.126,normal*.263+Vector3.UP*.583,.006,Color("54736b"),PAINT,6)
	for y in [.095,.612,.642]:
		ring(.244+.037*y,y,.006,Color("bca786"),METAL)
	turn(Vector3.ZERO,[Vector2(.268,.681),Vector2(.285,.696),Vector2(.286,.739),Vector2(.273,.764),Vector2(.233,.778),Vector2(.230,.755),Vector2(0,.745)],INK,PAINT,40)
	ring(.285,.709,.006,Color("b8b4a2"),METAL)
	var hood=[Vector2(.227,-.015)]
	for i in 10:
		var angle=PI*.5*i/9.
		hood.append(Vector2(.225*cos(angle),.223*sin(angle)))
	var hub=Vector3.UP*.762
	var rot=Basis(Vector3.RIGHT,-.14)
	turn(hub,hood,IVORY,PAINT,40,rot)
	turn(hub,[Vector2(.226,-.003),Vector2(.227,.014)],BARK,METAL,40,rot)
	for side in [-1,1]:
		var a=Vector3.RIGHT*side
		rod(hub+a*.215,hub+a*.279,.034,Color("bbac90"))
		rod(hub+a*.27,hub+a*.284,.017,INK)
	# Steel foot pedal and anti-slip tread.
	var foot=Vector3(0,.039,.273)
	soft(foot,Vector3(.152,.029,.109),.015,Color("b1ad99"),METAL)
	for i in 4:
		box(foot+Vector3(0,.016,-.028+i*.02),Vector3(.121,.005,.009),INK)
