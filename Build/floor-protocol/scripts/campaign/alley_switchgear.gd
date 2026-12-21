extends "res://scripts/campaign/casting_surface.gd"
## enamel station / three feed indicators. All measurements are in the
## panel frame. The module slides straight clear of its four pins before it
## can descend and travel under the open door to the left catch.
const LINEN_INK=Color("f7edce")
const DARK=Color("252624")
const COVER_GRIP=Vector3(.092,.218,.060)
const SOCKET=Vector3(0,.178,.025)
const TAB=Vector3(0,.066,.102)
const SLED=Vector3(.132,.047,0)
const TEST=Vector3(-.263,.235,.082)
const HOME=Vector3(.283,.22,.093)
const MOTOR=Vector3(0,0,.104)
const SPARE=Vector3(.29,.043,.235)
const GOLD=Color("ffbd41")

func station():
	casting(Vector3(0,.16,-.039),Vector3(.828,.511,.076),.037,IRON)
	casting(Vector3(0,.169,0),Vector3(.804,.463,.019),.026,ZINC)
	casting(Vector3(0,.19,.017),Vector3(.794,.371,.03),.026,JADE)
	casting(Vector3(0,.353,.048),Vector3(.794,.104,.091),.018,IRON)
	casting(Vector3(-.25,.353,.095),Vector3(.27,.075,.006),.011,JADE)
	for i in 3:
		var at=Vector3(.296-.124*i,.353,.097)
		casting(at,Vector3(.121,.094,.012),.018,ZINC)
		casting(at+Vector3.BACK*.005,Vector3(.116,.088,.012),.014,RUBBER)
	# Stamped cowl; folded edges and an underside inspection strip.
	soft(Vector3(0,.419,.094),Vector3(.873,.032,.285),.032,Color.WHITE,JADE)
	soft(Vector3(0,.401,.204),Vector3(.784,.018,.038),.015,Color.WHITE,IRON)
	soft(Vector3(0,.393,.209),Vector3(.674,.011,.024),.01,LIGHT,PAINT)
	for x in [-.354,.354]:
		for y in [.094,.353]:
			stud(Vector3(x,y,.032 if y<.3 else .095),.75)
	casting(Vector3(-.265,.214,.049),Vector3(.18,.158,.042),.017,IRON)
	casting(Vector3(-.265,.214,.071),Vector3(.165,.144,.012),.014,RUBBER)
	casting(TEST,Vector3(.139,.059,.016),.018,ZINC)
	# Four feed pins, insulators and landing surfaces inside the recess.
	casting(Vector3(0,.218,.041),Vector3(.308,.184,.024),.013,IRON)
	casting(Vector3(0,.219,.056),Vector3(.262,.148,.022),.015,RUBBER)
	for x in [-1.,1.]:
		for i in 4:
			var stud_at=Vector3(x*(.071+.027*(i%2)),.187+.058*floori(i/2.),.074)
			rod(stud_at-Vector3.BACK*.009,stud_at+Vector3.BACK*.009,.012,LINEN_INK,PAINT,16)
			rod(stud_at+Vector3.BACK*.009,stud_at+Vector3.BACK*.014,.008,Color.WHITE,COPPER,6)
		for y in [.159,.273]: casting(Vector3(x*.109,y,.078),Vector3(.032,.016,.023),.006,JADE)
		var point_at=Vector3(.068*x,.168,.09)
		tube([point_at,point_at+Vector3(x*.024,.022,.012),point_at+Vector3(x*.039,.068,.009),point_at+Vector3(x*.057,.113,-.008)],.004,Color.WHITE,COPPER if x>0 else RUBBER)
		casting(Vector3(.062*x,.222,.087),Vector3(.012,.097,.037),.003,ZINC)
	casting(Vector3(0,.17,.078),Vector3(.159,.017,.109),.007,JADE)
	# Seal, hinge pin and two pressed eyes.
	rod(Vector3(-.15,.142,.158),Vector3(-.15,.3,.158),.009,Color.WHITE,ZINC,16)
	for y in [.163,.267]:
		rod(Vector3(-.15,y,.158),Vector3(-.15,y+.029,.158),.013,Color.WHITE,COPPER,16)
		casting(Vector3(-.148,y+.014,.105),Vector3(.023,.014,.096),.005,ZINC)
	casting(HOME+Vector3(0,-.009,-.037),Vector3(.144,.176,.057),.014,IRON)
	casting(HOME+Vector3(0,0,-.011),Vector3(.119,.146,.022),.014,ZINC)
	casting(HOME,Vector3(.086,.144,.012),.014,RUBBER)
	rod(HOME-Vector3.RIGHT*.036,HOME+Vector3.RIGHT*.036,.023,Color.WHITE,ZINC,14)
	# Oil tray, drainage ribs, retaining lip and the captive tester slide.
	soft(Vector3(0,.019,.18),Vector3(.816,.039,.34),.022,Color.WHITE,IRON)
	casting(Vector3(0,.022,.348),Vector3(.793,.038,.012),.007,JADE)
	for i in range(-8,9):
		soft(Vector3(i*.044,.039,.196),Vector3(.021,.007,.25),.01,Color.WHITE,ZINC,Basis.IDENTITY,.003)
	for side in [-1.,1.]:
		for sign_x in [-1.,1.]:
			soft(Vector3(side*.29+sign_x*.064,.052,.216),Vector3(.011,.024,.188),.005,Color.WHITE,RUBBER)
		var foot=Vector3(side*.31,-.072,.006)
		rod(foot,foot+Vector3(0,.09,.277),.014,Color.WHITE,JADE,12)
		rod(foot-Vector3.BACK*.016,foot+Vector3.BACK*.024,.028,Color.WHITE,ZINC,14)
		stud(foot+Vector3.BACK*.024,.77)
		for k in 4:
			box(Vector3((.304-.038*k)*side,.022,.355),Vector3(.015,.028,.002),BELT,PAINT,Basis(Vector3.BACK,-.38))
	casting(Vector3(.224,-.035,.209),Vector3(.328,.067,.052),.014,IRON)
	for y in [-.027,-.044]:
		rod(Vector3(.078,y,.235),Vector3(.37,y,.235),.006,Color.WHITE,ZINC,14)
	for x in [.078,.37]:
		casting(Vector3(x,-.035,.239),Vector3(.029,.064,.024),.009,RUBBER)
		stud(Vector3(x,-.035,.251),.71)

func lid():
	casting(Vector3(0,.225,.003),Vector3(.287,.157,.022),.013,IRON)
	casting(Vector3(0,.225,.015),Vector3(.276,.15,.014),.01,JADE)
	for i in 4:
		var vent=Vector3(-.032,.179+i*.03,.022)
		casting(vent,Vector3(.14,.015,.005),.007,RUBBER)
		soft(vent+Vector3(0,.006,.006),Vector3(.146,.008,.016),.004,Color.WHITE,IRON,Basis(Vector3.RIGHT,.337),.002)
	for y in [.178,.259]:
		var at=Vector3(.092,y,.022)
		rod(at,at+Vector3.BACK*.038,.011,Color.WHITE,COPPER,16)
		rod(at,at+Vector3.BACK*.006,.017,Color.WHITE,ZINC,16)
	rod(COVER_GRIP-Vector3.UP*.047,COVER_GRIP+Vector3.UP*.047,.013,GOLD,PAINT,18)
	for i in [-1.,1.]:
		stud(Vector3(-.116,.225+.053*i,.023),.52)

func lever():
	rod(Vector3.ZERO,MOTOR,.015,Color.WHITE,ZINC,18)
	for z in [.023,.041,.059]:
		rod(Vector3(0,0,z),Vector3(0,0,z+.009),.02,Color.WHITE,RUBBER)
	casting(MOTOR,Vector3(.127,.046,.041),.017,PAINT,GOLD)
	for i in range(-5,6): box(MOTOR+Vector3(.009*i,.001,.021),Vector3(.003,.027,.001),Color("e99422"))
	for side in [-1.,1.]: rod(MOTOR+Vector3(side*.058,0,0),MOTOR+Vector3(side*.067,0,0),.017,Color.WHITE,IRON,14)

func cartridge(holder: Node3D,spent: bool):
	var finish=Color("ae3931") if spent else GOLD
	for part in holder.get_children():
		if part is MeshInstance3D: part.hide()
	var label=holder.get_node("ModuleID")
	label.text=("旧" if spent else "新")+"  24V"
	label.position=Vector3(0,.031,.091)
	label.modulate=INK; label.font_size=42; label.pixel_size=.000413
	label.outline_size=0
	soft(Vector3(0,.044,0),Vector3(.111,.088,.169),.012,Color.WHITE,IRON if spent else JADE)
	soft(Vector3(0,.087,0),Vector3(.112,.011,.166),.011,finish,PAINT)
	for x in [-1.,1.]:
		soft(Vector3(.045*x,.093,0),Vector3(.008,.008,.127),.003,Color.WHITE,RUBBER)
		casting(Vector3(.045*x,.065,.085),Vector3(.014,.034,.014),.005,ZINC)
		rod(Vector3(.037*x,.066,.088),Vector3(.037*x,.066,.102),.008,Color.WHITE,ZINC)
		stud(Vector3(.046*x,.065,.092),.46)
		for z in [-.064,.064]:
			stud(Vector3(.037*x,.09,z),.32,Basis.IDENTITY)
	for i in 6:
		box(Vector3(0,.093,.021*i-.052),Vector3(.057,.004,.008),DARK)
	for i in 4:
		var socket=Vector3((i-1.5)*.019,.042,-.082)
		rod(socket,socket-Vector3.BACK*.022,.006,Color.WHITE,COPPER,12)
	casting(Vector3(0,.031,.086),Vector3(.093,.03,.007),.005,PAINT,LINEN_INK)
	rod(TAB-Vector3(.039,0,0),TAB+Vector3(.039,0,0),.008,finish,PAINT,16)
	attach(holder,"ContactShoe")

func tester_meter(tester: Node3D):
	# The moving runner wraps the upper case of the original meter. A
	# horizontal pull handle keeps the reading clear of the thumb.
	soft(Vector3(.025,.015,-.115),Vector3(.104,.053,.043),.009,Color.WHITE,RUBBER)
	soft(Vector3(.023,.002,-.127),Vector3(.099,.034,.032),.009,Color.WHITE,ZINC)
	soft(Vector3(.067,.035,0),Vector3(.028,.045,.108),.012,Color.WHITE,IRON)
	for z in [-.041,.041]:
		rod(Vector3(.072,.045,z),Vector3(.132,.047,z),.009,Color.WHITE,ZINC)
	rod(SLED-Vector3(0,0,.054),SLED+Vector3(0,0,.054),.014,GOLD,PAINT,18)
	# Return both leads to the insulated shoes of the sliding pickup.
	for side in [-1.,1.]:
		var lead=Vector3(.08*side,.009,.21 if side>0 else .22)
		var boot=Vector3(.048*side,.023,-.092)
		var tint=Color("b1371d") if side>0 else INK
		tube([lead,lead+Vector3(.006*side,-.03,.008),Vector3(.083*side,-.038,.183),Vector3(.059*side,-.03,.036),Vector3(.055*side,-.02,-.071),boot],.004,tint,PAINT)
		rod(boot,boot-Vector3.BACK*.042,.006,Color.WHITE,COPPER,12)
	attach(tester,"Runner")

static func round_light(parent: Node3D,at: Vector3,dims: Vector3) -> MeshInstance3D:
	var seat=preload("res://scripts/campaign/casting_surface.gd").new()
	seat.casting(Vector3.ZERO,dims,.009,seat.PAINT)
	var panel=seat.attach(parent,"Lens")
	panel.position=at; panel.material_override=panel.get_active_material(0).duplicate()
	panel.material_override.roughness=.29
	return panel

static func move_case(part: Node3D,side: float,t: float):
	var at=SOCKET
	at.z=lerpf(SOCKET.z,SPARE.z,smoothstep(.025,.42,t))
	at.y=lerpf(SOCKET.y,SPARE.y,smoothstep(.35,.694,t))
	at.x=side*SPARE.x*smoothstep(.69,.983,t)
	part.position=at
