extends "res://scripts/campaign/night_tailor.gd"
## Hospital porters. One family of uniforms, different cuts for each job.
const Veil=preload("res://scripts/campaign/night_veil.gd")
const DYES={"watcher":Color("b2884e"),"brute":Color("505a60"),"listener":Color("85958a"),"stalker":Color("413e44")}
const BOOT=Color("392e29")
const GLOVE=Color("493b36")
const PANTS=Color("42423e")
const TAPE=Color("c1b893")
static var patterns={}

static func prepare():
	# Build the four shared cuts before control returns to the player.
	# Night patrol rotation never allocates vertex buffers in a chase.
	for kind in DYES: pattern(kind)

static func pattern(kind: String) -> Dictionary:
	if not patterns.has(kind):
		var tailor=load("res://scripts/campaign/night_uniform.gd").new()
		var pieces={"Hood":Veil.new().make(kind,DYES[kind])}
		if kind=="watcher": pieces.Optic=Veil.new().optic()
		pieces.Badge=tailor.pass_card()
		for part in ["Jacket","Hem","Tail","Upper","Cuff","Glove","Trouser","Shin","Boot"]:
			tailor=load("res://scripts/campaign/night_uniform.gd").new()
			tailor.sew(part,kind)
			pieces[part]=tailor.bake()
		patterns[kind]=pieces
	return patterns[kind]

func pass_card():
	rod(Vector3.ZERO,Vector3(0,-.048,0),.006,TAR)
	receipt(Vector3(0,-.04,0),Basis.IDENTITY,.13,.079)
	return bake()

func seam(points: Array,tint: Color):
	tube(points,.004,tint,CLOTH)

func jacket(dye: Color,heavy: bool):
	# Shaped shoulders, compressed folds over belt, centre fly and snaps.
	cut([[-.056,.162,.129],[.025,.213,.155],[.076,.196,.138,0,0,.53],[.131,.205,.148],[.162,.22,.165],[.198,.195,.147,0,0,.74],[.274,.215,.168],[.384,.241,.18],[.474,.254,.176,-.013],[.55,.227,.158,-.029],[.594,.152,.142,-.036],[.616,.115,.095]],dye,.024,36)
	band(.067,.215,.166,.082,TAR)
	band(.084,.217,.169,.005,IRON)
	box(Vector3(0,.065,.165),Vector3(.102,.061,.017),IRON,METAL)
	box(Vector3(.007,.065,.177),Vector3(.068,.039,.01),BOOT,WAX)
	seam([Vector3(0,.112,.161),Vector3(.004,.16,.179),Vector3(.003,.199,.154),Vector3(.002,.39,.193),Vector3(.004,.53,.156)],TAR)
	for i in 5:
		var at=Vector3(.009,.155+.073*i,[.176,.173,.19,.191,.182][i])
		turn(at,[Vector2(.012,-.011),Vector2(.012,.003),Vector2(.009,.006),Vector2(.001,.007)],IRON,METAL,12,FRONT)
	for side in [-1,1]:
		var turn_in=Basis(Vector3.UP,.34*side)
		box(Vector3(.115*side,.342,.158),Vector3(.135,.134,.025),dye.darkened(.13),CLOTH,turn_in)
		box(Vector3(.115*side,.392,.168),Vector3(.144,.046,.024),dye.lightened(.06),CLOTH,turn_in)
		seam([Vector3(.2*side,.088,.05),Vector3(.207*side,.311,.064),Vector3(.241*side,.42,.013)],TAR)
		seam([Vector3(.117*side,.583,-.12),Vector3(.147*side,.422,-.155),Vector3(.1*side,.11,-.146)],dye.lightened(.16))
	band(.471,.266,.19,.035,TAPE,-.011,0.,REFLECTOR)
	band(.436,.264,.192,.014,STAIN,-.011)
	if heavy:
		for side in [-1,1]:
			var v=Vector3(.169*side,.514,-.045)
			pose=Transform3D(Basis(Vector3.BACK,-.22*side),v)
			cut([[-.12,.135,.211],[-.1,.16,.219],[.016,.164,.195],[.102,.119,.167],[.13,.072,.091]],dye.darkened(.15),.017)
			band(-.092,.17,.23,.034,TAR)
			band(-.039,.174,.229,.027,TAPE,0.,0.,REFLECTOR)
			pose=Transform3D.IDENTITY
	# Back yoke and the two faded stencil figures of the receiving floor.
	box(Vector3(0,.343,-.176),Vector3(.251,.164,.02),dye.darkened(.36),CLOTH)
	for i in [-1,1]:
		box(Vector3(.048+i*.036,.343,-.19),Vector3(.016,.111,.007),TAPE,WAX)
		box(Vector3(.048,.343+i*.052,-.19),Vector3(.078,.014,.007),TAPE,WAX)
	box(Vector3(-.052,.395,-.19),Vector3(.08,.014,.007),TAPE,WAX)
	box(Vector3(-.059,.343,-.19),Vector3(.017,.12,.007),TAPE,WAX,Basis(Vector3.BACK,.4))
	cut([[.482,.187,.168],[.55,.196,.191],[.565,.181,.173],[.598,.201,.186],[.648,.168,.157],[.65,.148,.135]],dye.darkened(.13),.042,32)

func hem():
	# Gather the trousers into the belt. The two skirt panels are cut
	# separately below and follow the moving legs, not the rigid pelvis.
	cut([[-.117,.184,.117],[-.091,.206,.122],[-.047,.216,.139],[.023,.219,.151],[.063,.195,.131]],PANTS,.016,24)

func tails(dye: Color,length: float):
	# One half of an open lab coat. Curl in at centre front and flare out
	# behind the knee. The other leg gets a mirrored copy.
	var rows=[[.0,.044],[.27,-.046],[.62,-length*.55],[.91,-length+.028],[1.,-length]]
	var rim=[]
	for row in rows:
		var amt=row[0]; var y=row[1]
		var arc=[]
		for i in 21:
			var a=PI*.615-PI*1.23*i/20.
			var x=(.127+.037*amt)*cos(a)+.008*sin(7*a+amt*2.)
			var z=(.158+.046*amt)*sin(a)-amt*.032+.006*sin(5*a-amt)
			# The inner edge of each front flap lies close to the trouser fly.
			arc.append(Vector3(lerpf(-.094+.025*amt,x,smoothstep(0.,3.,i)),y-.027*amt*sin(3*a),z))
		rim.append(arc)
	use(CLOTH)
	for j in rows.size():
		for i in 21:
			var along=rim[mini(4,j+1)][i]-rim[maxi(0,j-1)][i]
			var across=rim[j][mini(20,i+1)]-rim[j][maxi(0,i-1)]
			point(rim[j][i],along.cross(across).normalized(),dye.darkened(.14*j+.081*sin(i)))
		if j: join(count-42,21,false)
	tube(rim[4],.004,dye.darkened(.46),CLOTH)

func upper(dye: Color,heavy: bool):
	cut([[-.361,.056,.066],[-.317,.08,.076],[-.302,.085,.093],[-.29,.079,.072],[-.249,.089,.087],[-.106,.097,.104],[-.071,.119,.114],[.006,.123,.127],[.071,.08,.092],[.09,.044,.052]],dye,.032)
	band(-.166,.104,.108,.065,STAIN if heavy else TAPE,0.,0.,WAX if heavy else REFLECTOR)
	band(-.127,.105,.109,.007,TAPE if heavy else TAR,0.,0.,REFLECTOR if heavy else WAX)
	band(-.211,.103,.099,.008,TAR)

func cuff(dye: Color):
	cut([[-.362,.057,.063],[-.317,.054,.056],[-.282,.07,.068],[-.265,.061,.061,0,0,.65],[-.246,.071,.068],[-.136,.076,.078],[-.087,.084,.083],[-.069,.074,.079],[-.047,.083,.091],[.024,.078,.081],[.053,.061,.074]],dye,.038)
	band(-.347,.066,.067,.057,BOOT)
	band(-.307,.067,.065,.01,IRON)

func hand():
	# Point down in the rest pose. Longer fingers hook in towards the palm.
	cut([[-.132,.027,.043],[-.109,.043,.059],[-.058,.044,.056],[.035,.031,.038]],GLOVE,.02,16,WAX)
	for i in 4:
		var z=(i-1.5)*.026
		var drop=-.208-.019*sin(i)
		var root=Vector3(.004,-.102,z)
		var curl=Vector3(.002,-.161,z*1.12)
		var tip=Vector3(.022,drop,z*1.24+.004)
		rod(root,curl,.012,GLOVE,WAX,8)
		rod(curl,tip,.011,GLOVE,WAX,8)
		rod(tip,tip+Vector3(.02,-.009,0),.007,IRON,WAX,8)
	tube([Vector3(.002,-.033,.042),Vector3(.014,-.079,.079),Vector3(.04,-.124,.08)],.016,GLOVE,WAX)

func sew(part: String,kind: String):
	var dye=DYES[kind]; var heavy=kind=="brute"
	match part:
		"Jacket": jacket(dye,heavy)
		"Hem": hem()
		"Tail": tails(dye,{"brute":.21,"listener":.33,"watcher":.45,"stalker":.51}[kind])
		"Upper": upper(dye,heavy)
		"Cuff": cuff(dye)
		"Glove": hand()
		"Trouser":
			cut([[-.48,.075,.079],[-.417,.086,.092],[-.398,.094,.105],[-.361,.079,.086],[-.291,.091,.098],[-.085,.109,.113],[.05,.084,.09]],PANTS,.038)
		"Shin":
			cut([[-.431,.063,.074],[-.31,.064,.074],[-.26,.083,.085],[-.139,.081,.091,-.017],[-.068,.078,.093],[.019,.081,.088],[.054,.059,.072]],PANTS,.026)
			cut([[-.421,.069,.08],[-.344,.071,.084],[-.314,.062,.075],[-.236,.087,.094],[-.19,.092,.109]],BOOT,.026,18,WAX)
			band(-.189,.096,.11,.018,TAR)
			band(-.219,.092,.108,.009,TAPE,0.,0.,REFLECTOR)
		"Boot":
			cut([[-.108,.076,.157,.067],[-.077,.082,.167,.067],[-.046,.08,.16,.061],[-.023,.072,.148,.056],[.032,.069,.09],[.089,.067,.082]],BOOT,.011,18,WAX)
			band(-.089,.083,.168,.037,TAR,.067)
