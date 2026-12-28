extends RefCounted
## The second night's half-landing: a wedding procession where the west
## wall should be. The paper hall, the guest and the sliding doors are one
## immutable, optical mesh. All motion is clipped to the same opening.
const Joinery=preload("res://scripts/campaign/feast_fittings.gd")
const WINDOW=preload("res://shaders/return_gallery.gdshader")
# The two plaster returns step from x=-2.372 to -2.395. The dado rail
# between them stands proud, so the paper jamb sits just in front of it.
const JAMBS=Vector3(-2.318,2.149,.56)
const HALF=.72
const HEIGHT=2.33
const FRAME=AABB(Vector3(-1.,0.,0.),Vector3(2.,2.65,.31))
const GLOW=.63
const LACQUER=Color("97311e")
const RED=Color("ba1b16")
const OLD=Color("502827")
const JET=Color("231a1a")
const OCHRE=Color("f3bc68")
var hall: Node3D
var spill: OmniLight3D
var scene: ShaderMaterial
var elapsed=0.
var progress=0.
var knocks=0
var sealed=false
var gone=false

class Relief extends "res://scripts/campaign/feast_fittings.gd":
	var channel=0
	func point(p: Vector3,n: Vector3,c: Color):
		tool.set_uv(Vector2(channel,1. if tool==sections.get(LAMP) else 0.))
		super.point(p,n,c)
	func surface(_finish: int) -> StandardMaterial3D: return null

func install(stage: Node3D):
	hall=stage.pivot("SeventhLanding",stage)
	hall.position=JAMBS
	hall.rotation.y=PI*.5
	var room=Relief.new()
	stage.pending.append(lintel.bind(stage))
	stage.pending.append(corridor.bind(room))
	for i in 6: stage.pending.append(bay.bind(room,i))
	stage.pending.append(guest.bind(room))
	for side in [-1.,1.]: stage.pending.append(door.bind(room,side))
	stage.pending.append(fit.bind(stage,room))

func lintel(stage: Node3D):
	var b=Joinery.new()
	for side in [-1.,1.]:
		var x=(HALF+.077)*side
		b.box(Vector3(x,HEIGHT*.5,.043),Vector3(.169,HEIGHT,.086),OLD,b.WOOD)
		b.box(Vector3(x-side*.065,HEIGHT*.5,.096),Vector3(.019,HEIGHT,.021),OCHRE)
		b.box(Vector3(x,1.38,.091),Vector3(.124,1.428,.007),RED if side>0. else Joinery.MILK)
		for y in [.091,.24,HEIGHT-.115]:
			b.box(Vector3(x,y,.054),Vector3(.184,.051,.112),JET,b.WOOD)
			b.box(Vector3(x,y+.019,.054),Vector3(.188,.009,.115),OCHRE,b.METAL)
		stage.inscription(hall,Vector3(x,1.38,.098),"恭迎新人" if side>0. else "恭送故人",.108,OCHRE if side>0. else JET)
	b.box(Vector3(0,HEIGHT+.118,.053),Vector3(1.91,.25,.103),OLD,b.WOOD)
	b.box(Vector3(0,HEIGHT+.248,.06),Vector3(1.99,.047,.126),JET,b.WOOD)
	b.box(Vector3(0,HEIGHT+.231,.13),Vector3(1.92,.009,.016),OCHRE)
	b.box(Vector3(0,.039,.056),Vector3(1.69,.079,.115),OLD,b.WOOD)
	for s in [-1.,1.]:
		b.swag(Vector3(0,HEIGHT+.17,.126),Vector3(s*.894,HEIGHT+.18,.123),.129)
	b.rosette(Vector3(0.,HEIGHT+.113,.19),.142)
	b.mount(hall,"Lintel",stage.layer,10.)
	b.mourning(false)

func fit(stage: Node3D,room):
	var mesh=room.mount(hall,"ThroughTheWall",stage.layer,10.)
	mesh.custom_aabb=AABB(Vector3(-HALF,0,.001),Vector3(2.*HALF,HEIGHT,.045))
	mesh.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene=ShaderMaterial.new()
	scene.shader=WINDOW
	scene.set_shader_parameter("opening",Vector2(HALF,HEIGHT))
	mesh.material_override=scene
	spill=stage.glow(hall,Vector3(0,1.29,.596),Color("ff5032"),GLOW,3.2)

func corridor(b):
	b.channel=1
	b.box(Vector3(0,-.055,-8.01),Vector3(3.12,.11,15.98),Color("897c65"))
	b.box(Vector3(0,.004,-8.),Vector3(.92,.008,15.94),Color("ac2119"))
	for side in [-1.,1.]:
		for edge in [.407,.435]:
			b.box(Vector3(side*edge,.009,-8.),Vector3(.015,.003,15.94),OCHRE)
	b.channel=0
	b.box(Vector3(0,2.765,-8.01),Vector3(3.12,.123,15.98),JET)
	b.box(Vector3(0,1.4,-15.7),Vector3(3.1,2.8,.113),RED)
	for s in [-1.,1.]:
		b.box(Vector3(s*1.48,1.383,-8.01),Vector3(.12,2.77,15.98),Color("796758"))
		b.box(Vector3(s*1.37,.306,-8.01),Vector3(.19,.612,15.98),OLD)

func bay(b,i: int):
	var z=-1.54-2.64*i
	b.box(Vector3(0.,2.504,z),Vector3(2.92,.381,.235),LACQUER)
	b.box(Vector3(0.,2.362,z+.121),Vector3(2.84,.023,.022),OCHRE)
	for s in [-1.,1.]:
		var p=Vector3(s*1.218,0.,z)
		b.rod(p,p+Vector3.UP*2.4,.125,LACQUER,b.PAINT,16)
		for y in [.11,2.113,2.22]: b.rod(p+Vector3.UP*y,p+Vector3.UP*(y+.061),.15,OCHRE,b.PAINT,12)
		for j in range(1,8):
			b.box(p+Vector3(.174*s,1.484,-.33*j),Vector3(.074,1.86,.042),JET)
		for y in [.6,.812,1.97,2.17]:
			b.box(p+Vector3(.17*s,y,-1.32),Vector3(.068,.046,2.64),OLD)
		var lamp=Vector3(.853*s,1.961,z+.161)
		b.rod(lamp+Vector3.UP*.208,lamp+Vector3.UP*.51,.008,JET)
		b.turn(lamp,[Vector2(.104,-.199),Vector2(.19,-.105),Vector2(.19,.105),Vector2(.104,.199)],Color.WHITE,b.LAMP,14)
		for end in [-1.,1.]: b.rod(lamp+Vector3.UP*.19*end,lamp+Vector3.UP*.226*end,.115,OLD,b.PAINT)
		b.rod(lamp-Vector3.UP*.22,lamp-Vector3.UP*.416,.017,RED,b.PAINT,6)

# Layered cut cloth, not a floating decal. The hem, sleeves, fingers and
# head covering are separate rings, with uneven folds down to the shoes.
func folds(b,rows: Array,pleats: int):
	var steps=64
	b.use(b.PAINT)
	for row in rows:
		var y: float=row[0]
		var radius=Vector2(row[1],row[2])
		var tint: Color=row[3]
		for i in steps:
			var a=TAU*i/steps
			var pleat=sin(a*pleats+.53*y)
			var d=Vector3(cos(a),0,sin(a))
			var n=d.rotated(Vector3.UP,cos(a*pleats+.53*y)*.49)
			var at=Vector3(radius.x*d.x,y+.008*pleat,radius.y*d.z)+d*.015*pleat
			if b.channel==3: at.y-=veil_drop(d)*(1.-smoothstep(1.25,1.56,y))
			b.point(at,n,tint.darkened(.155*(1.-pleat)))
		if row!=rows.front(): b.join(b.count-steps*2,steps)

func veil_drop(d: Vector3) -> float:
	return .126*pow(absf(d.z),4.)

func sleeve(b,s: float):
	b.pose=Transform3D(Basis(Vector3.BACK,s*.105),Vector3(s*.299,.72,.016))
	b.turn(Vector3.ZERO,[Vector2(.122,0),Vector2(.121,.028),Vector2(.137,.183),Vector2(.086,.513),Vector2(.09,.614),Vector2(.02,.692)],RED,b.PAINT,18)
	for y in [.007,.042,.14]: b.turn(Vector3.UP*y,[Vector2(.124,0),Vector2(.126,.011)],OCHRE,b.PAINT,18)
	# The hands hang well below the cuffs; each joint kinks towards the eye.
	var ash=Color("ded2bc")
	b.turn(Vector3(0.,-.071,.029),[Vector2(.019,0.),Vector2(.048,.024),Vector2(.044,.091),Vector2(.037,.148)],ash,b.PAINT,12,Basis.from_scale(Vector3(1.,1.,.49)))
	for i in 5:
		var at=Vector3(s*(i-2)*.017,-.044,.039)
		var knuckle=at+Vector3(s*(i-2)*.008,-.117+.016*absf(i-2),.026)
		var tip=knuckle+Vector3(s*(i-2)*.006,-.086+.014*absf(i-2),.048)
		b.rod(at,knuckle,.008,ash,b.PAINT,6)
		b.rod(knuckle,tip,.0068,ash,b.PAINT,6)
		b.rod(tip,tip+Vector3(.005*s,-.031,.036),.0056,JET,b.PAINT,6)
	b.pose=Transform3D.IDENTITY
	# Strands disappear behind the veil at the top but are not sewn to it.
	for i in 9:
		var path=PackedVector3Array()
		for j in 10:
			var t=j/9.
			var x=.083+.009*i+.061*sin(t*3.1)+.015*sin(t*8.+i*2.)
			var z=.103+.078*smoothstep(0.,.28,t)+t*t*.076+.013*sin(t*5.+i*.91)
			path.append(Vector3(s*x,1.292-t*(.612+.194*sin(i*1.83+s)),z))
		b.sweep(path,.003+i%3*.0016,Color("170f10"),b.PAINT,4)

func guest(b):
	b.channel=2
	folds(b,[
		[.027,.395,.22,JET],[.064,.39,.223,OCHRE],
		[.087,.387,.224,LACQUER],[.69,.243,.139,RED],
		[1.075,.186,.125,LACQUER],[1.38,.24,.143,RED],
		[1.449,.16,.127,JET]],16)
	for s in [-1.,1.]: sleeve(b,s)
	b.channel=3
	folds(b,[
		[1.162,.285,.227,JET],[1.172,.285,.227,OCHRE],
		[1.186,.284,.226,RED],[1.204,.282,.224,OCHRE],
		[1.214,.28,.222,RED],[1.411,.24,.201,RED],
		[1.628,.175,.179,RED],[1.774,.161,.146,RED],
		[1.824,.106,.112,RED],[1.853,.065,.071,RED],[1.86,.0,.0,RED]],11)
	for i in 36:
		var d=Vector3.RIGHT.rotated(Vector3.UP,TAU*i/36.)
		var at=Vector3(.272*d.x,1.177-veil_drop(d),.218*d.z)
		var end=at-Vector3.UP*(.079+.027*cos(i*2.4))
		b.rod(at,end,.003,OCHRE,b.PAINT,4)
		b.rod(end,end-Vector3.UP*.014,.007,OCHRE,b.PAINT,5)

func door(b,s: float):
	b.channel=4 if s<0 else 5
	# The leaves slide into pockets in the wall. Continue past the opening
	# so a side view at the top step cannot see through the closed jamb.
	var mid=Vector3(s*.534,HEIGHT*.5,-.132)
	b.box(mid,Vector3(1.07,HEIGHT+.12,.064),Color("701610"))
	for i in 9:
		b.box(mid+Vector3((i-4)*.119,0,.041),Vector3(.014,HEIGHT,.019),OLD)
	b.box(Vector3(s*.015,HEIGHT*.5,-.09),Vector3(.028,HEIGHT,.026),JET)
	for y in [-1.14,-.60,.67,1.12]:
		b.box(mid+Vector3(0,y,.065),Vector3(1.068,.098,.038),JET)
		for x in [.108,.37,.632,.894]:
			var rivet=Vector3(x*s,HEIGHT*.5+y,-.052)
			b.rod(rivet,rivet+Vector3.BACK*.025,.024,OCHRE,b.PAINT)
	var latch=Vector3(s*.18,1.28,-.082)
	b.rod(latch,latch+Vector3.BACK*.018,.12,OCHRE,b.PAINT,24)
	b.rod(latch+Vector3.BACK*.019,latch+Vector3.BACK*.03,.094,OLD,b.PAINT,24)
	b.rod(latch+Vector3.BACK*.028,latch+Vector3.BACK*.066,.027,OCHRE,b.PAINT)
	var ring=PackedVector3Array()
	for i in 25:
		var a=TAU*i/24.
		ring.append(latch+Vector3(.084*cos(a),.084*sin(a)-.075,.046))
	b.sweep(ring,.013,OCHRE,b.PAINT)

func left_behind(eye: Camera3D) -> bool:
	var here=hall.to_local(eye.global_position)
	var forward=hall.global_basis.inverse()*(-eye.global_basis.z)
	if (FRAME.get_support(forward)-here).dot(forward)<-.04: return true
	# Looking up the next flight can keep one high corner ahead of the
	# eye plane, even though all four field-of-view rays leave the wall.
	if here.z<=FRAME.end.z or forward.z<=0.: return false
	var view=eye.get_viewport().get_visible_rect()
	for corner in [view.position,view.end,Vector2(view.end.x,view.position.y),Vector2(view.position.x,view.end.y)]:
		if eye.project_ray_normal(corner).dot(hall.global_basis.z)<0.: return false
	return true

func watch(c,eye: Camera3D,dt: float):
	if gone: return
	var here=hall.to_local(eye.global_position)
	# Even a player who sprints past without looking gets the original
	# wall on turning back from the upper flight. Never erase it in view.
	if sealed or (here.z<1.12 and here.y>1.29 and here.x<-.28):
		if left_behind(eye):
			hall.hide()
			gone=true
		if gone or sealed: return
	if here.z<.09 or here.z>4.96 or absf(here.x)>1.29 or here.y<-.46 or here.y>2.46: return
	var spot=hall.to_global(Vector3(0.,1.35,.09))
	if not eye.is_position_in_frustum(spot) or not c.game.clear_line(eye.global_position,spot): return
	elapsed+=dt
	var climbing=clampf((3.84-here.z)/2.91,0.,1.)
	progress=maxf(progress,minf(progress+dt*1.7,maxf(climbing,elapsed/4.8)))
	# Three irregular advances; on a fast climb the guest never trails the eye.
	var near=.41*smoothstep(.07,.185,progress)+.37*smoothstep(.35,.474,progress)+.22*smoothstep(.635,.758,progress)
	var close=smoothstep(.874,.974,progress)
	scene.set_shader_parameter("approach",near)
	scene.set_shader_parameter("bow",smoothstep(.53,.81,progress))
	scene.set_shader_parameter("shut",close)
	spill.light_energy=lerpf(GLOW,.164,close)
	if knocks<3 and progress>=[.095,.366,.655][knocks]:
		c.game.sound.spatial("step_scrape",spot,[-19.,-15.,-11.][knocks])
		knocks+=1
	if close>=1.:
		c.game.sound.spatial("locker_rattle",spot,-12.)
		sealed=true
