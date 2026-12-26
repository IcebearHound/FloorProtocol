extends "res://scripts/campaign/casting_surface.gd"
## B07. Everything uses the original deck's metre space (+Z is the queue).
## The counter, speech collision, SMS display and 101 seal all stay put.
const Balance=preload("res://scripts/campaign/dispatch_balance.gd")
const STOCK=preload("res://assets/fieldwork/waybill.png")
const PAPER=preload("res://assets/fieldwork/carton.png")
const LABEL=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const STAMP=preload("res://assets/fonts/Oswald-Variable.ttf")
const BLUE=Color("2c4a53")
const WAX=Color("ab3623")
const BLACK=Color("202325")
const TOP=Basis(Vector3.RIGHT,-PI*.5)
enum { SLIP=11, MANILA, PAN }
var lettering=SurfaceTool.new()

static func install(counter: Node3D):
	var desk=new()
	desk.lettering.begin(Mesh.PRIMITIVE_TRIANGLES)
	desk.cupboard()
	desk.reader()
	desk.pigeonholes()
	desk.docket()
	desk.balance()
	var fitted=desk.mount(counter,"ParcelService",1,17.)
	# Keep all the ink (spines, index, dial) on a single opaque surface.
	var letter=StandardMaterial3D.new()
	letter.roughness=.89
	letter.albedo_color=Color("222429")
	desk.lettering.set_material(letter)
	desk.lettering.commit(fitted.mesh)
	var tray=new()
	tray.soft(Vector3(0,.224,0),Vector3(.567,.032,.473),.021,Color.WHITE,PAN,Basis.IDENTITY,.007)
	tray.soft(Vector3(0,.213,0),Vector3(.569,.006,.475),.021,LIGHT,ZINC)
	for side in [-1,1]:
		tray.rod(Vector3(.131*side,.154,0),Vector3(.131*side,.211,0),.039,LIGHT,ZINC,14)
	var pan=tray.mount(counter,"WeighPlaten",1,17.)
	var steel=ShaderMaterial.new()
	steel.shader=preload("res://shaders/dispatch_pan.gdshader")
	steel.set_shader_parameter(&"zinc",COATS[ZINC][0])
	pan.set_surface_override_material(0,steel)
	pan.position=Balance.CENTER+Vector3.UP*Balance.REST
	var needle=new()
	needle.box(Vector3(0,.041,0),Vector3(.005,.089,.002),Color("c52516"))
	needle.rod(Vector3(0,0,-.003),Vector3(0,0,.005),.009,BLACK,PAINT,16)
	needle.rod(Vector3(0,0,.005),Vector3(0,0,.007),.005,BRASS,PAINT,12)
	var pointer=needle.mount(counter,"PostalNeedle",1,12.)
	pointer.position=Balance.CENTER+Balance.AXIS
	pointer.basis=Balance.FACE*Basis(Vector3.FORWARD,Balance.ZERO)

func surface(finish: int) -> StandardMaterial3D:
	if finish==PAN: return super.surface(ZINC)
	if finish<SLIP: return super.surface(finish)
	var m=super.surface(PAINT)
	m.roughness=.85
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if finish==SLIP:
		m.albedo_texture=STOCK
		m.texture_repeat=false
	else:
		m.albedo_texture=PAPER
		m.uv1_triplanar=true
		m.uv1_scale=Vector3.ONE*3.46
		m.albedo_color=Color(1.33,1.41,1.62)
	return m

func printed(at: Vector3,words: String,height: float,cjk=false,rot=Basis.IDENTITY):
	var type=TextMesh.new()
	type.font=LABEL if cjk else STAMP
	type.font_size=56
	type.pixel_size=height/56.
	type.depth=0.
	type.text=words
	var center=type.get_aabb().get_center()
	lettering.append_from(type,0,pose*Transform3D(rot,at-rot*center))

func label(at: Vector3,w: float,h: float,rot=Basis.IDENTITY,c=Color.WHITE,crop=Rect2(0,0,1,1)):
	use(SLIP)
	var k=count
	for uv in [Vector2(0,1),Vector2.ZERO,Vector2.RIGHT,Vector2.ONE]:
		tool.set_uv(crop.position+uv*crop.size)
		point(at+rot*Vector3((uv.x-.5)*w,(.5-uv.y)*h,0),rot.z,c)
	tri(k,k+1,k+2);tri(k,k+2,k+3)

func worktop():
	# Lay contact shading into the oak during fitting, so the standing
	# counter casts no extra shadow pass in shops without dynamic shadows.
	use(WOOD)
	const COLS=81
	const ROWS=31
	const PATCHES=[Vector4(-.7,.05,.243,.189),Vector4(.69,0,.232,.177),Vector4(.015,-.204,.24,.06),Vector4(.30,.058,.061,.046),Vector4(.007,.045,.114,.158)]
	var k=count
	for j in ROWS:
		for i in COLS:
			var x=-1.+2.*i/(COLS-1)
			var z=-.328+.665*j/(ROWS-1)
			var place=Vector2(x,z)
			var shade=1.
			for patch in PATCHES:
				var d=(place-Vector2(patch.x,patch.y)).abs()-Vector2(patch.z,patch.w)
				shade*=lerpf(.46,1.,smoothstep(-.015,.042,maxf(d.x,d.y)))
			var tint=Color("c7a077").lerp(Color("977851"),smoothstep(.12,.35,absf(z)))
			point(Vector3(x,.0014,z),Vector3.UP,tint*Color(shade,shade,shade))
			if i>0 and j>0:
				var a=k+j*COLS+i
				tri(a-COLS-1,a-COLS,a);tri(a-COLS-1,a,a-1)
	# The strap is rubbed bright only along the traffic edge.
	soft(Vector3(0,-.022,0),Vector3(2.023,.044,.689),.016,Color("d7a46b"),WOOD)
	box(Vector3(0,-.037,.347),Vector3(2.014,.014,.009),LIGHT,COPPER)
	for i in 11:
		stud(Vector3(-.977+.1954*i,-.037,.351),.43)
	for i in 33:
		var x=sin(i*8.3)*.947
		var where=Vector3(x,-.003-(i%3)*.002,.3447)
		box(where,Vector3(.004+.0035*(i%6),.002,.0005),Color("6c492e") if i%3 else Color("d8c7a1"),PAINT,Basis(Vector3.BACK,.16*cos(i)))

func cupboard():
	worktop()
	casting(Vector3(0,-.49,.331),Vector3(2.,.902,.025),.015,JADE,Color("c2ded6"))
	casting(Vector3(0,-.88,.345),Vector3(1.997,.115,.017),.01,IRON)
	for side in [-1.,1.]:
		var x=.489*side
		casting(Vector3(x,-.254,.344),Vector3(.929,.319,.013),.023,RUBBER)
		casting(Vector3(x,-.253,.357),Vector3(.921,.307,.033),.02,JADE)
		# Stamped recessed lip, ticket window and curved bail pull.
		casting(Vector3(x,-.234,.375),Vector3(.831,.185,.008),.021,JADE,Color("b1bfc1"))
		casting(Vector3(x,-.234,.38),Vector3(.811,.165,.011),.013,JADE)
		casting(Vector3(x,-.203,.387),Vector3(.179,.067,.012),.007,COPPER)
		label(Vector3(x,-.203,.394),.146,.047,Basis.IDENTITY,Color("d4c19d"),Rect2(.072,0,.928,.71))
		printed(Vector3(x,-.206,.395),"寄 存" if side<0 else "退 回",.027,true)
		for dx in [-.113,.113]: stud(Vector3(x+dx,-.283,.386),1.)
		sweep([Vector3(x-.113,-.283,.389),Vector3(x-.112,-.283,.404),Vector3(x-.098,-.29,.418),Vector3(x+.098,-.29,.418),Vector3(x+.112,-.283,.404),Vector3(x+.113,-.283,.389)],.01,LIGHT,COPPER,10)
		for i in 4:
			casting(Vector3(x,-.645+.031*i,.344),Vector3(.316,.018,.009),.008,RUBBER)
			casting(Vector3(x,-.639+.031*i,.349),Vector3(.322,.016,.014),.006,JADE)

func reader():
	# Preserve the height where Xiao Fang's left wrist comes to rest,
	# and the exact front plane used by Readout for SMS and later orders.
	pose=Transform3D(Basis.IDENTITY,Vector3(.015,0,-.204))
	soft(Vector3(0,.013,0),Vector3(.493,.022,.131),.017,Color.WHITE,RUBBER)
	for x in [-.156,.156]:
		rod(Vector3(x,.02,0),Vector3(x,.114,0),.013,LIGHT,COPPER)
		rod(Vector3(x,.023,0),Vector3(x,.043,0),.019,LIGHT,ZINC)
	casting(Vector3(0,.175,0),Vector3(.48,.202,.086),.019,JADE)
	casting(Vector3(0,.209,.042),Vector3(.457,.112,.009),.01,ZINC)
	casting(Vector3(0,.209,.046),Vector3(.444,.098,.007),.006,RUBBER)
	# Lined metal rim and an aged card insert behind the existing Clerk.
	casting(Vector3(0,.12,.044),Vector3(.446,.059,.009),.005,COPPER)
	label(Vector3(0,.12,.0495),.433,.05,Basis.IDENTITY,Color("efe5d8"),Rect2(.071,.018,.928,.268))
	for x in [-.205,.205]:
		stud(Vector3(x,.12,.049),.42)
		for i in 4: box(Vector3(.24*signf(x),.142+.013*i,.006),Vector3(.002,.004,.047),BLACK)
	pose=Transform3D.IDENTITY

func pigeonholes():
	# Linen binders between two kraft folders. Separate
	# leaves, tabs, rivets and a reinforced thumb-hole; no trigger surfaces.
	soft(Vector3(.688,.012,-.014),Vector3(.481,.021,.365),.021,LIGHT,RUBBER)
	for x in [.458,.919]:
		soft(Vector3(x,.078,-.018),Vector3(.009,.139,.34),.003,LIGHT,JADE)
		rod(Vector3(x,.146,-.174),Vector3(x,.146,.139),.006,LIGHT,ZINC)
	casting(Vector3(.688,.047,.162),Vector3(.478,.059,.014),.006,JADE)
	for i in 5:
		var front=[.134,.099,.124,.104,.132][i]
		var height=[.306,.324,.294,.337,.31][i]
		var width=[.078,.077,.064,.084,.061][i]
		var offset=[.509,.592,.673,.758,.838][i]
		var base=Vector3(offset,.023,front)
		pose=Transform3D(Basis(Vector3.UP,.034*sin(i*2.1))*Basis(Vector3.BACK,-.094 if i==4 else -.009),base)
		var tint=[Color("905230"),BLUE,Color("974944"),Color("26645c"),Color("735432")][i]
		var h=height*.5
		var w=width*.5
		for side in [-1.,1.]:
			soft(Vector3(w*side,h,-.126),Vector3(.004,height,.263),.002,tint,CLOTH)
		var sand=Color("d7bd92")
		box(Vector3(0,h-.003,-.13),Vector3(width-.005,height-.012,.238),sand,MANILA)
		for n in 6:
			var tab=height-.004+.004*sin(n*.7+3.*i)
			box(Vector3(w*(n-2.5)*.279,tab,-.13),Vector3(w*.259,.004,.236-.006*(n%4)),Color("f7ebd2") if n%3 else Color("cfbfa3"),MANILA)
		if i in [1,3]:
			box(Vector3(.01,height+.003,-.068),Vector3(.002,.019,.041),WAX if i==1 else Color("e9c589"),MANILA)
		# Wrap alternate spines in the original kraft and linen stocks.
		casting(Vector3(0,h,0),Vector3(width+.001,height,.013),.005,MANILA if i%4==0 else CLOTH,tint)
		for y in [.019,.031,height-.017]:
			box(Vector3(0,y,.0068),Vector3(width-.008,.002,.001),Color("c39e5e"))
		rod(Vector3(0,.092,.006),Vector3(0,.092,.009),.016,LIGHT,COPPER,20)
		rod(Vector3(0,.092,.009),Vector3(0,.092,.010),.011,BLACK,PAINT,20)
		var angle=Basis(Vector3.BACK,sin(i*9.+2.)*.041)
		var at=Vector3(0,height-.102,.0075)
		label(at,.052,.139,angle,Color("e1d6bd").lightened(.018*i),Rect2(.075,.352,.422,.647))
		printed(at+Vector3(.0,.011,.001),["寄\n件","签\n收","退\n件","回\n单","对\n账"][i],.024,true,angle)
		box(at+angle*Vector3(0,.051,.0009),Vector3(.036,.005,.001),WAX if i==2 else tint,PAINT,angle)
	pose=Transform3D.IDENTITY

func docket():
	pose=Transform3D(Basis(Vector3.UP,.123),Vector3(.007,.0016,.045))
	soft(Vector3(0,.005,0),Vector3(.252,.01,.348),.011,Color("9b683f"),WOOD)
	for i in 3:
		var tint=[BLUE,Color("e6ad91"),Color("edcfa6")][i]
		box(Vector3(.003*sin(i),.011+.0022*i,.008),Vector3(.224,.0022,.311),tint,MANILA,Basis(Vector3.UP,.024*cos(2*i)))
	label(Vector3(0,.0174,.009),.217,.313,TOP,Color("bcb9b0"))
	printed(Vector3(.0,.0181,-.099),"槐荫驿站    /    交接联",.014,true,TOP)
	for j in 7:
		var y=-.034+.022*j
		box(Vector3(.008,.018,y),Vector3(.182,.0006,.001),BLUE)
		if j>4: continue
		# Ballpoint notes and ticks die out one line above the carbon stamp.
		for n in 7:
			box(Vector3(-.07+.008*n,.0182,y-.009+.0015*sin(n+j*6.)),Vector3(.01,.0006,.00125),BLUE,PAINT,Basis(Vector3.UP,.83*sin(.31+j+n*2.1)))
		box(Vector3(.009,.0181,y-.006),Vector3(.008,.0006,.0018),WAX,PAINT,Basis(Vector3.UP,-.94))
		box(Vector3(.017,.0181,y-.009),Vector3(.016,.0006,.0018),WAX,PAINT,Basis(Vector3.UP,.78))
	for x in [-.082,-.011,.044,.098]:
		box(Vector3(x,.0181,.023),Vector3(.001,.0006,.129),BLUE)
	soft(Vector3(0,.021,-.148),Vector3(.097,.012,.033),.005,LIGHT,ZINC)
	sweep([Vector3(-.034,.028,-.142),Vector3(-.031,.022,-.127),Vector3(.031,.022,-.127),Vector3(.034,.028,-.142)],.0025,LIGHT,ZINC)
	var tip=Vector3(.039,.024,-.044)
	var axis=Vector3(.31,0,.95)
	rod(tip,tip+axis*.015,.003,LIGHT,ZINC)
	rod(tip+axis*.012,tip+axis*.138,.0058,BLUE,GLAZE)
	rod(tip+axis*.103,tip+axis*.143,.0061,LIGHT,ZINC)
	rod(tip+axis*.096+Vector3.UP*.007,tip+axis*.133+Vector3.UP*.006,.0018,LIGHT,ZINC)
	pose=Transform3D(Basis(Vector3.UP,-.157),Vector3(.301,.002,.058))
	soft(Vector3(0,.01,0),Vector3(.121,.02,.078),.009,LIGHT,RUBBER)
	soft(Vector3(0,.02,0),Vector3(.108,.004,.067),.006,WAX,CLOTH)
	turn(Vector3.ZERO,[Vector2(.031,.022),Vector2(.031,.034),Vector2(.015,.039),Vector2(.011,.076),Vector2(.023,.096),Vector2(.024,.107),Vector2(.021,.112),Vector2(.012,.115),Vector2(0,.115)],Color("a54731"),WOOD,16)
	turn(Vector3.ZERO,[Vector2(.018,.039),Vector2(.017,.051),Vector2(.014,.052)],LIGHT,COPPER,16)
	pose=Transform3D.IDENTITY

func balance():
	pose=Transform3D(Basis.IDENTITY,Balance.CENTER)
	for s in [-1.,1.]:
		for t in [-1.,1.]:
			var bolt=Vector3(.194*s,0,.147*t)
			turn(bolt,[Vector2(.032,.002),Vector2(.031,.019),Vector2(.027,.021)],LIGHT,RUBBER,14)
			turn(bolt,[Vector2(.025,.021),Vector2(.025,.034)],LIGHT,ZINC,12)
		var at=Vector3(.131*s,0,0)
		turn(at,[Vector2(.064,.165),Vector2(.063,.181),Vector2(.053,.188),Vector2(.046,.188)],LIGHT,RUBBER,16)
	soft(Vector3(0,.037,0),Vector3(.519,.022,.404),.025,LIGHT,RUBBER)
	soft(Vector3(0,.097,0),Vector3(.522,.131,.406),.034,Color.WHITE,JADE,Basis.IDENTITY,.016)
	soft(Vector3(0,.153,0),Vector3(.524,.004,.408),.029,LIGHT,RUBBER)
	soft(Vector3(0,.163,0),Vector3(.531,.016,.412),.031,LIGHT,ZINC)
	for s in [-1.,1.]:
		for t in [-.168,-.15,-.132,-.114,-.096,-.078,-.06,-.042]:
			box(Vector3(s*.261,.093,t),Vector3(.002,.065,.006),BLACK)
		for z in [-.128,.121]:
			stud(Vector3(.261*s,.063,z),.55,Basis(Vector3.BACK,-PI*.5*s))
	# A sloped rail turns the scale towards a standing reader. Needle,
	# engraved arc, stops and numerals share a single centre of rotation.
	var tilt=Balance.FACE
	var glass=Balance.DIAL
	pose*=Transform3D(tilt,glass)
	casting(Vector3(0,0,-.024),Vector3(.309,.136,.046),.016,RUBBER)
	casting(Vector3(0,0,-.01),Vector3(.299,.132,.023),.016,ZINC)
	casting(Vector3(0,0,0),Vector3(.284,.118,.008),.011,RUBBER)
	label(Vector3(0,0,.0045),.271,.107,Basis.IDENTITY,Color("e0d7bb"),Rect2(.07,.026,.92,.246))
	for i in 51:
		var rot=Basis(Vector3.FORWARD,Balance.ZERO+Balance.SWEEP*i/50.)
		var len=.014 if i%5==0 else .007
		var origin=Vector3(0,-.042,.0053)
		box(origin+rot*Vector3.UP*(.089-len*.5),Vector3(.0028 if i%5==0 else .00125,len,.0007),WAX if i>44 else BLACK,PAINT,rot)
		if i%10==0:
			printed(origin+rot*Vector3.UP*.063,str(int(i/5)),.017)
	printed(Vector3(.104,.019,.0057),"千克",.016,true)
	printed(Vector3(.103,-.018,.0057),"200克",.013,true)
	printed(Vector3(-.107,.022,.0057),"台秤",.016,true)
	box(Vector3(-.107,.009,.0053),Vector3(.042,.002,.0005),WAX)
	for s in [-1.,1.]:
		for y in [-.042,.042]: stud(Vector3(.128*s,y,.004),.36)
	pose=Transform3D(Basis.IDENTITY,Balance.CENTER+Vector3(.166,.098,.198))
	turn(Vector3.ZERO,[Vector2(.054,0),Vector2(.052,.011),Vector2(.046,.015),Vector2(0,.015)],LIGHT,ZINC,24,FACE)
	turn(Vector3.ZERO,[Vector2(.037,.014),Vector2(.037,.031),Vector2(.033,.035),Vector2(0,.035)],LIGHT,RUBBER,24,FACE)
	for i in 15:
		var rot=Basis(Vector3.BACK,i*TAU/15.)
		box(rot*Vector3(.037,0,.023),Vector3(.003,.005,.016),LIGHT,COPPER,rot)
	box(Vector3(0,.013,.036),Vector3(.003,.029,.002),IVORY)
	box(Vector3(0,.046,.014),Vector3(.003,.007,.003),WAX)
	pose=Transform3D.IDENTITY
