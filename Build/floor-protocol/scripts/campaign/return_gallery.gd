extends RefCounted
## The second night's procession is still clipped to the plaster wall.
## In subsequent nights the same jambs frame a paper shrine and a theatre.
const Joinery=preload("res://scripts/campaign/seventh_craft.gd")
const Paper=preload("res://scripts/campaign/seventh_paper.gd")
const Witness=preload("res://scripts/campaign/seventh_witness.gd")
const WINDOW=preload("res://shaders/return_gallery.gdshader")
# The two plaster returns step from x=-2.372 to -2.395. The dado rail
# between them stands proud, so the paper jamb sits just in front of it.
const JAMBS=Vector3(-2.318,2.149,.56)
const HALF=.72
const HEIGHT=2.33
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
var reply=0.
var answered=0
var sealed=false
var night=2
var faces=[]
var streamers=[]
var locks: Array[MeshInstance3D]=[]

class Relief extends "res://scripts/campaign/feast_fittings.gd":
	var channel=0
	func point(p: Vector3,n: Vector3,c: Color):
		tool.set_uv(Vector2(channel,1. if tool==sections.get(LAMP) else 0.))
		super.point(p,n,c)
	func surface(_finish: int) -> StandardMaterial3D: return null

func install(stage: Node3D):
	night=stage.night
	hall=stage.pivot("SeventhLanding",stage)
	hall.position=JAMBS
	hall.rotation.y=PI*.5
	stage.pending.append(lintel.bind(stage))
	if night!=2:
		stage.pending.append(later.bind(stage))
		return
	var room=Relief.new()
	stage.pending.append(corridor.bind(room))
	for i in 6: stage.pending.append(bay.bind(room,i))
	stage.pending.append(guest.bind(room))
	for side in [-1.,1.]: stage.pending.append(door.bind(room,side))
	stage.pending.append(fit.bind(stage,room))

func lintel(stage: Node3D):
	var b=Joinery.new()
	var lines={2:["恭送故人","恭迎新人"],3:["故人用冷","生人趁热"],4:["散场还影","借影登台"]}[night]
	for side in [-1.,1.]:
		var x=(HALF+.077)*side
		b.box(Vector3(x,HEIGHT*.5,.043),Vector3(.169,HEIGHT,.086),OLD,b.WOOD)
		b.box(Vector3(x-side*.065,HEIGHT*.5,.096),Vector3(.019,HEIGHT,.021),OCHRE)
		var white=night==3 or (night==2 and side<0.)
		b.box(Vector3(x,1.38,.091),Vector3(.124,1.428,.007),Joinery.MILK if white else RED)
		for y in [.091,.24,HEIGHT-.115]:
			b.box(Vector3(x,y,.054),Vector3(.184,.051,.112),JET,b.WOOD)
			b.box(Vector3(x,y+.019,.054),Vector3(.188,.009,.115),OCHRE,b.METAL)
		stage.inscription(hall,Vector3(x,1.38,.098),lines[1 if side>0. else 0],.108,JET if white else OCHRE)
	b.box(Vector3(0,HEIGHT+.118,.053),Vector3(1.91,.25,.103),OLD,b.WOOD)
	b.box(Vector3(0,HEIGHT+.248,.06),Vector3(1.99,.047,.126),JET,b.WOOD)
	b.box(Vector3(0,HEIGHT+.231,.13),Vector3(1.92,.009,.016),OCHRE)
	b.box(Vector3(0,.039,.056),Vector3(1.69,.079,.115),OLD,b.WOOD)
	for s in [-1.,1.]:
		b.swag(Vector3(0,HEIGHT+.17,.126),Vector3(s*.894,HEIGHT+.18,.123),.129)
		# The same long ties reappear above the bridge. Their last bead is
		# within the lintel, leaving the centre of the landing unobstructed.
		for j in 5:
			var head=Vector3(s*(.51+.044*j),HEIGHT+.067,.159)
			var end=head-Vector3.UP*(.216+.049*j+.025*sin(j*1.4))
			b.rod(head,end,.004,OCHRE if night!=3 else Joinery.IVORY,b.PAINT,5)
			for rise in [.021,.054,.087]:
				b.turn(end+Vector3.UP*rise,[Vector2(.008,-.013),Vector2(.016,0.),Vector2(.008,.013)],OCHRE,b.METAL,8)
			if night==3: b.coin(end,.034)
			else: b.turn(end,[Vector2(.022,-.11),Vector2(.009,0.)],RED,b.SILK,8)
	b.rosette(Vector3(0.,HEIGHT+.113,.19),.142)
	b.mount(hall,"Lintel",stage.layer,10.)
	b.mourning(night==3)

func peephole(parent: Node3D,at: Vector3,size: float,side: float,layer: int):
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://shaders/seventh_lock.gdshader")
	mat.set_shader_parameter("print_sheet",Witness.PRINTS[night])
	mat.set_shader_parameter("side",side)
	mat.set_shader_parameter("night",night)
	var lock=Paper.quad(parent,Vector2.ONE*size,at,mat,"WatchingLock",layer)
	lock.visible=night!=2
	locks.append(lock)

func later(stage: Node3D):
	sealed=true
	var b=Joinery.new()
	var white=night==3
	b.box(Vector3(0,1.172,.014),Vector3(1.449,2.348,.028),JET,b.WOOD)
	for s in [-1.,1.]:
		var center=Vector3(.36*s,1.174,.041)
		b.box(center,Vector3(.712,2.288,.018),Joinery.DUSK if white else LACQUER,b.WOOD)
		for y in [.149,.67,2.145,2.244]:
			b.box(Vector3(.356*s,y,.063),Vector3(.706,.052,.029),JET)
			for x in [.07,.319,.568]:
				var pin=Vector3(x*s,y,.076)
				b.rod(pin,pin+Vector3.BACK*.021,.015,OCHRE,b.PAINT)
		if white:
			b.box(center+Vector3(0,.282,.021),Vector3(.53,.672,.019),JET)
			var mask=stage.pivot("LookingOut",hall)
			mask.position=center+Vector3(.021*s,.254,.039)
			peephole(mask,Vector3.ZERO,.472,s,stage.layer)
			faces.append(mask)
			for x in [.116,.237,.48,.602]:
				b.box(Vector3(s*x,1.455,.102),Vector3(.026,.749,.026),Joinery.DUSK,b.WOOD)
			for y in [1.121,1.786]:
				b.box(Vector3(s*.358,y,.104),Vector3(.583,.042,.028),Joinery.IVORY)
			var strips=Joinery.new()
			strips.streamers(Vector3.ZERO,.77)
			var tail=strips.finish_at(hall,"WhitePaper",true,stage.layer)
			tail.position=Vector3(s*.581,2.284,.137)
			streamers.append(tail)
			b.box(Vector3(.325*s,.845,.081),Vector3(.459,.131,.011),Joinery.MILK,b.CLOTH,Basis(Vector3.BACK,s*.41))
		else:
			for y in [.817,2.008]:
				b.box(Vector3(.349*s,y,.087),Vector3(.706,.057,.042),OCHRE)
			for x in [.57,.646]:
				b.box(Vector3(s*x,1.396,.064),Vector3(.032,1.214,.033),OCHRE)
			b.lantern(Vector3(.559*s,1.894,.244),2.415,.424)
	if white:
		b.rosette(Vector3(0,.982,.137),.169)
	else:
		scene=Paper.theatre(hall,Vector2(1.103,1.146),Vector3(0,1.412,.088),stage.layer,true)
		for s in [-1.,1.]:
			peephole(hall,Vector3(s*.316,.504,.111),.426,s,stage.layer)
			for j in 4:
				b.rod(Vector3(s*(.115+.128*j),.834,.134),Vector3(s*(.316+.035*j),.506,.104),.005,RED,b.THREAD,6)
	b.finish_at(hall,"PaperShutters" if white else "ShadowBox",white,stage.layer)
	spill=stage.glow(hall,Vector3(0,1.49,.739),Color("b3e2ea") if white else Color("ff982e"),.794,3.3)

func fit(stage: Node3D,room):
	peephole(hall,Vector3(0.,1.783,.057),.628,1.,stage.layer)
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
	b.channel=6 if s<0. else 7
	b.sweep(ring,.013,OCHRE,b.PAINT)

func watch(c,eye: Camera3D,dt: float):
	if night==2 and answered==2: return
	var here=hall.to_local(eye.global_position)
	if here.z<.09 or here.z>4.96 or absf(here.x)>1.29 or here.y<-.46 or here.y>2.46: return
	var spot=hall.to_global(Vector3(clampf(here.x,-.53,.53),clampf(here.y,1.16,1.65),.09))
	if not eye.is_position_in_frustum(spot):
		spot=hall.to_global(Vector3(0.,1.35,.09))
		if not eye.is_position_in_frustum(spot): return
	if not c.game.clear_line(eye.global_position,spot): return
	elapsed+=dt
	var close_up=1.-smoothstep(.76,2.45,here.z)
	for i in locks.size():
		var near_time=reply if night==2 else elapsed
		var wake=smoothstep(.09+.31*i,.46+.31*i,near_time)
		locks[i].material_override.set_shader_parameter("awake",wake*(.42+.58*close_up))
		locks[i].material_override.set_shader_parameter("seconds",near_time)
	if night==3:
		for i in faces.size():
			var face=faces[i]
			var tilt=smoothstep(.43+i*.26,.55+i*.26,elapsed)
			var side=-1. if i==0 else 1.
			var reach=tilt*close_up
			var follow=clampf(here.x-side*.38,-.61,.61)
			face.rotation.z=(.29 if i==0 else -.41)*tilt
			face.position.x=side*.381+.142*reach*follow
			face.position.y=1.409+(.049 if i==0 else -.068)*tilt+clampf(here.y-1.48,-.3,.3)*reach*.25
			# The three strings of cash lift against gravity toward each cheek.
			streamers[i].rotation.z=-side*reach*(.48+.16*sin(3.2*elapsed+i))
			streamers[i].rotation.x=-reach*(.35+.23*cos(3.2*elapsed+i))
		if knocks==0 and elapsed>.43:
			c.game.sound.spatial("locker_tap",spot,-14.); knocks=1
		return
	if night==4:
		scene.set_shader_parameter("seconds",elapsed)
		scene.set_shader_parameter("bow",.72*smoothstep(.3,1.26,elapsed))
		scene.set_shader_parameter("shadow_x",clampf(here.x,-.79,.79)*.89)
		scene.set_shader_parameter("pull",smoothstep(.27,1.19,elapsed)*(.39+.37*close_up))
		if knocks==0 and elapsed>.34:
			c.game.sound.spatial("bell",spot,-19.); knocks=1
		return
	if sealed:
		# Do not delay the interaction. Stay to see the second knocker
		# lift and strike in reply, or walk straight through.
		reply+=dt
		var swing=Vector2.ZERO
		for i in 2:
			var t=reply-.19-.42*i
			swing[i]=smoothstep(.0,.21,t)*(1.-smoothstep(.21,.31,t))
			if t>=.31 and answered==i:
				var pin=Vector3(-.18 if i==0 else .18,1.28,.054)
				c.game.sound.spatial("locker_tap",hall.to_global(pin),-17.)
				answered+=1
		scene.set_shader_parameter("knock",swing)
		return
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
		locks[0].show()
		sealed=true
