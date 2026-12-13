extends "res://scripts/campaign/route_objects.gd"
## Measure in the authored street frame. V8 translates whole lots; the two
## moving drum doors instead inherit their actual imported mesh transforms.
static func steps(map: Node3D) -> Array:
	var jobs=[]
	for row in [
		["B01","TriageBench"],["B02","CashWindow"],["B03","BreakfastService"],
		["B04","WashHouse"],["B05","TillFittings"],["B06","BakeHouse"],
		["B07","Dispatch"],["A01","WaterPoint"],["A09","WatchRoom"],
		["water-pump","PumpHead"]
	]:
		if not map.has_node(row[1]): jobs.append(build.bind(map,row[0],row[1]))
	if map.has_node("BoardingStop/StationNameplate") and not map.has_node("BoardingStop/BusTrim"):
		jobs.append(bus.bind(map.get_node("BoardingStop")))
	var car=map.get_node_or_null("ResidentialElevator/Car")
	if car and car.has_node("ElevatorNewCabin") and not car.has_node("CabinTrim"):
		jobs.append(lift.bind(car))
	return jobs

static func build(map: Node3D,zone: String,key: String):
	var b=new()
	var offset=map.get_meta("v8_offsets",{}).get(zone,Vector3.ZERO)
	# The V8 hangar and its separate civic dispatch desk have different offsets.
	if zone=="B07":
		var counter=map.get_node("Buildings/ParcelStation/DispatchCounter")
		offset=(map.global_transform.affine_inverse()*counter.global_transform*counter.get_aabb()).get_center()-Vector3(-38.8,.48,68.51)
	match zone:
		"B01": b.clinic()
		"B02": b.service_window()
		"B03": b.breakfast()
		"B04": b.laundry(map)
		"B05": b.checkout()
		"B06": b.bakery()
		"B07": b.dispatch()
		"A01": b.cooler()
		"A09": b.guard()
		"water-pump": b.waterworks()
	var host=b.mount(map,key)
	host.position=offset
	match zone:
		"B03": b.task_light(host,Vector3(-96.3,3.48,-78.52),3.45,2.4)
		"B04": b.task_light(host,Vector3(-45.78,3.32,-74.59),4.3,4.3,false)
		"B05": b.task_light(host,Vector3(3.52,4.12,-77.86),4.45,4.8,false)
		"B06": b.task_light(host,Vector3(58.86,2.77,-68.2),3.65,3.3)
		"B07": b.task_light(host,Vector3(-38.8,2.59,68.38),3.25,3.3)
	# Only the convenience store has a generator during the evening outage.
	if zone in ["B03","B04","B06","B07"]:
		host.get_node("Downlight").set_meta("circuit","shop")

func clinic():
	locate(Vector3(-86.65,1.048,-40.41),PI/2)
	tray(Vector3(.32,0,-.7),.62,.32,ENAMEL)
	for i in 4: flask(Vector3(.12+i*.132,.018,-.745),[JADE,CLAY,NAVY,JADE][i],1.23 if i==0 else .74,i==0)
	files(Vector3(.33,0,-.98),4,0)
	clipboard(Vector3(-.14,0,.81),-.22)
	stamp(Vector3(.089,0,.77))
	# Chrome stretcher and coloured end bands below the old folding tabletop.
	for x in [-.651,.651]:
		rod(Vector3(x,-.34,-1.03),Vector3(x,-.34,1.03),.021,STEEL)
		for z in [-1.03,1.03]:
			rod(Vector3(x,-1.041,z),Vector3(x,-.02,z),.022,STEEL)
			rod(Vector3(x,-1.048,z),Vector3(x,-.977,z),.031,RUBBER,PAINT)
			rod(Vector3(x,-.33,z),Vector3(x,-.25,z),.027,ENAMEL,PAINT)

	# The main hospital desk is separate from the pharmacy. Keep the
	# wheelchair corner and the civic copy-paper parcel free.
	locate(Vector3(-73.649,1.048,-41.411),PI)
	files(Vector3(.591,0,-.51),6,0)
	clipboard(Vector3(.778,0,.036),.23)
	stamp(Vector3(.481,0,.068))
	tray(Vector3(-.721,0,-.516),.553,.319,ENAMEL)
	flask(Vector3(-.884,.018,-.532),JADE,1.34,true)
	flask(Vector3(-.696,.018,-.467),IVORY,1.08)
	flask(Vector3(-.536,.018,-.535),CLAY,.86)

func service_window():
	# Floating pane becomes a working payment hatch. Leave the radio bay
	# and the view to the power pack on the right clear.
	locate(Vector3(-110.9,1.263,15.767))
	soft(Vector3(0,-.04,.166),Vector3(1.92,.081,.43),.029,ENAMEL,METAL)
	soft(Vector3(0,.004,.17),Vector3(1.86,.016,.398),.023,STEEL,METAL)
	tray(Vector3(-.12,.012,.16),.49,.292,NAVY)
	box(Vector3(-.12,.032,.16),Vector3(.421,.005,.23),STEEL,METAL)
	for side in [-1,1]:
		var x=side*.768
		tube([Vector3(x,-.39,-.12),Vector3(x,-.39,.035),Vector3(x,-.087,.312),Vector3(x,-.076,.312)],.023,STEEL)
		box(Vector3(x,-.23,-.046),Vector3(.084,.394,.11),ENAMEL)
		rod(Vector3(x,-.333,.006),Vector3(x,-.333,.024),.017,STEEL)
	box(Vector3(-.59,.552,-.113),Vector3(.044,1.16,.117),STEEL,METAL)
	box(Vector3(-.59,.551,-.037),Vector3(.235,.304,.086),ENAMEL)
	for i in 7: box(Vector3(-.59,.59+i*.014,.008),Vector3(.157,.007,.009),INK)
	rod(Vector3(-.59,.474,.006),Vector3(-.59,.474,.02),.027,STEEL)
	clipboard(Vector3(.5,.013,.142),-.039)

func breakfast():
	for i in 2:
		locate(Vector3(-96.311-5.008*i,1.333,-78.54),PI/2)
		for side in [-1,1]:
			var place=Vector3(.04*side,0,.435*side)
			box(place+Vector3.UP*.003,Vector3(.64,.006,.37),ENAMEL if i==0 else CLAY,CLOTH)
			for x in [-.29,.29]:
				box(place+Vector3(x,.007,0),Vector3(.008,.002,.361),IVORY)
			turn(place,[Vector2(.083,.006),Vector2(.095,.013),Vector2(.151,.032),Vector2(.152,.038),Vector2(.14,.038),Vector2(.095,.019),Vector2(0,.019)],PAPER,GLAZE)
			turn(place,[Vector2(.128,.033),Vector2(.134,.036)],ENAMEL,GLAZE)
			for x in [.19,.204]:
				rod(place+Vector3(x,.01,-.12),place+Vector3(x,.01,.12),.004,KRAFT,WOOD,7)
			mug(place+Vector3(-.207*side,.006,-.087*side),IVORY if i==0 else JADE,PI if side==1 else 0.)
		flask(Vector3(.36,0,0),CLAY,.93)
		flask(Vector3(.48,0,.055),SAFFRON,.81)

func laundry(map: Node3D):
	var machines=map.get_node("Buildings/B04")
	for cover in machines.find_children("Laundry*","MeshInstance3D",true,false):
		var label=str(cover.name)
		var dryer=label.begins_with("Laundry_S_conver")
		if not dryer and not label.begins_with("Laundry_cover"): continue
		if cover.has_node("PortSeal"): continue
		var t=map.global_transform.affine_inverse()*cover.global_transform
		var aabb=t*cover.get_aabb()
		var side=1 if dryer or aabb.get_center().z>-72.5+map.get_meta("v8_offsets",{}).get("B04",Vector3.ZERO).z else -1
		var at=aabb.get_center()+Vector3(0,0,side*aabb.size.z*.5)
		# Attach moving portals to their covers. Batch stationary ones.
		if label in ["Laundry_cover_009","Laundry_S_conver_02_003"]:
			var ring=new()
			var radius=.379 if dryer else .294
			ring.porthole(radius,dryer)
			# Inside seal and glazed return stay attached when the door opens.
			ring.locate(Vector3(0,0,-aabb.size.z),PI)
			ring.turn(Vector3.ZERO,[Vector2(.974*radius,-.006),Vector2(.946*radius,.016),Vector2(.724*radius,.019),Vector2(.675*radius,.006)],RUBBER,PAINT,24,FACE)
			ring.turn(Vector3.ZERO,[Vector2(.68*radius,.006),Vector2(.56*radius,.021),Vector2(0,.024)],Color("344e56"),GLAZE,24,FACE)
			ring.turn(Vector3.ZERO,[Vector2(.86*radius,.018),Vector2(.815*radius,.02)],STEEL,METAL,24,FACE)
			var lens=ring.mount(cover,"PortSeal",1,11)
			lens.transform=t.affine_inverse()*Transform3D(Basis(Vector3.UP,0. if side==1 else PI),at)
		else:
			locate(at-map.get_meta("v8_offsets",{}).get("B04",Vector3.ZERO),0. if side==1 else PI)
			porthole(.379 if dryer else .294,dryer)
	locate(Vector3(-45.84,1.409,-73.12),PI)
	tray(Vector3(-.02,0,0),.515,.34,ENAMEL)
	for i in 3: flask(Vector3(-.18+.155*i,.018,-.02),[JADE,SAFFRON,CLAY][i],1.47-i*.18,i==0)
	for i in 3:
		var at=Vector3(-1.64,i*.078,-.14)
		soft(at+Vector3.UP*.039,Vector3(.51,.078,.364),.044,[JADE,IVORY,NAVY][i],CLOTH,Basis.IDENTITY,.029)
		for x in [-.19,.19]:
			box(at+Vector3(x,.04,.182),Vector3(.019,.045,.002),IVORY,CLOTH)
			box(at+Vector3(x,.078,0),Vector3(.019,.002,.316),IVORY,CLOTH)

func porthole(r: float,dryer: bool):
	turn(Vector3.ZERO,[Vector2(r,-.014),Vector2(r,.004),Vector2(.95*r,.026),Vector2(.778*r,.026),Vector2(.75*r,.009)],STEEL if dryer else IVORY,PAINT,24,FACE)
	turn(Vector3.ZERO,[Vector2(.894*r,.027),Vector2(.858*r,.027)],BRASS if dryer else ENAMEL,PAINT,24,FACE)
	turn(Vector3.ZERO,[Vector2(.782*r,.024),Vector2(.699*r,.011),Vector2(.686*r,.003)],RUBBER,PAINT,24,FACE)
	turn(Vector3.ZERO,[Vector2(.69*r,.003),Vector2(.57*r,.014),Vector2(.31*r,.025),Vector2(0,.027)],Color("284451"),GLAZE,24,FACE)
	# An enamel pull rather than an opaque, flat octagon.
	var x=(.86 if dryer else -.86)*r
	tube([Vector3(x,-.082,.013),Vector3(x,-.072,.062),Vector3(x,.072,.062),Vector3(x,.082,.013)],.021,RUBBER,PAINT)

func checkout():
	locate(Vector3(3.97,1.887,-77.824),-PI/2)
	# Short change track and thermal printer. Leave both the existing keypad
	# and the story slip on the customer side exposed.
	tray(Vector3(.211,0,.036),.353,.228,ENAMEL)
	for i in 5:
		var at=Vector3(.116+.034*i,.019,.019+.029*(i%2))
		rod(at,at+Vector3.UP*.005,.016,BRASS if i%2 else STEEL,METAL,14)
	soft(Vector3(-.156,.092,-.001),Vector3(.226,.184,.246),.037,NAVY,PAINT,Basis.IDENTITY,.021)
	soft(Vector3(-.156,.18,-.005),Vector3(.216,.03,.232),.028,STEEL)
	box(Vector3(-.156,.196,.028),Vector3(.163,.005,.022),INK)
	box(Vector3(-.156,.232,.021),Vector3(.122,.09,.004),PAPER,PAINT,Basis(Vector3.RIGHT,-.22))
	for i in 5:
		box(Vector3(-.161,.208+i*.012,.029-.0027*i),Vector3(.079 if i!=3 else .045,.004,.002),NAVY)
	box(Vector3(-.156,.113,.124),Vector3(.143,.039,.013),INK)
	for i in 3: box(Vector3(-.202+i*.041,.113,.132),Vector3(.026,.018,.007),[JADE,IVORY,SAFFRON][i])
	locate(Vector3(3.736,1.878,-78.07),-PI/2)
	for y in [-.094,-.156,-1.067]:
		box(Vector3(0,y,.006),Vector3(7.5,.034,.023),BRASS if y==-.156 else ENAMEL)
	for x in [-2.89,-1.08,.93,2.92]:
		rod(Vector3(x,-.91,0),Vector3(x,-.91,.144),.025,STEEL)
	rod(Vector3(-3.16,-.91,.144),Vector3(3.16,-.91,.144),.031,STEEL)

func pizza(at: Vector3,kind: int):
	turn(at,[Vector2(.178,0),Vector2(.202,.012),Vector2(.202,.025),Vector2(.195,.025),Vector2(.185,.014),Vector2(0,.014)],STEEL,METAL)
	turn(at,[Vector2(.17,.014),Vector2(.18,.029),Vector2(.175,.046),Vector2(.161,.051),Vector2(.152,.041),Vector2(0,.041)],Color("d28642"),PAINT,32)
	turn(at,[Vector2(.155,.041),Vector2(.15,.045),Vector2(0,.045)],Color("ffc961"),PAINT,32)
	for i in 11:
		var angle=i*2.4
		var point=at+Vector3(sin(angle),0,cos(angle))*(.128 if i>3 else .066)
		rod(point+Vector3.UP*.045,point+Vector3.UP*.051,.023,Color("aa3924") if kind!=1 else IVORY,PAINT,10)
		box(point+Vector3(.026,.048,.014),Vector3(.012,.006,.029),ENAMEL if kind else CLAY,PAINT,Basis(Vector3.UP,angle))

func bakery():
	locate(Vector3(58.57,1.07,-68.88))
	for i in 3:
		pizza(Vector3((i-1)*.574,0,0),i)
		box(Vector3((i-1)*.574,.06,.251),Vector3(.149,.079,.01),IVORY,PAINT,Basis(Vector3.RIGHT,-.26))
		box(Vector3((i-1)*.574,.072,.254),Vector3(.119,.018,.006),CLAY)
	for j in 2:
		var at=Vector3(-.571+j*.682,.313,0)
		for i in 2:
			soft(at+Vector3.UP*(.036+.074*i),Vector3(.47,.072,.449),.015,KRAFT)
			box(at+Vector3(0,.06+.074*i,.226),Vector3(.458,.011,.004),CLAY)
		rod(at+Vector3.UP*.148,at+Vector3.UP*.15,.116,CLAY,PAINT,16)
	soft(Vector3(0,.545,0),Vector3(1.93,.026,.69),.025,CLAY)
	box(Vector3(0,.546,.345),Vector3(1.84,.008,.004),IVORY)
	# Leave the west story seat clear for the hand-over.
	locate(Vector3(58.53,.858,-63.11),PI/2)
	for i in 2:
		var at=Vector3(.269*(1-i*2),0,-.19+.135*i)
		turn(at,[Vector2(.042,0),Vector2(.061,.159),Vector2(.061,.163),Vector2(0,.163)],CLAY if i else ENAMEL)
		turn(at,[Vector2(.053,.077),Vector2(.058,.116)],IVORY)
		turn(at,[Vector2(.064,.158),Vector2(.064,.171),Vector2(.055,.179),Vector2(0,.179)],PAPER)
		rod(at+Vector3.UP*.173,at+Vector3(.019,.25,0),.005,SAFFRON,PAINT)

func dispatch():
	locate(Vector3(-38.8,.96,68.51),PI)
	# Faceplate and two ledger drawers. The scripted document stack is at
	# local x=-.7, exactly .243 m above the original plain block.
	box(Vector3(0,-.465,.33),Vector3(1.99,.887,.026),ENAMEL)
	box(Vector3(0,-.061,.35),Vector3(1.99,.018,.018),BRASS,METAL)
	for x in [-.474,.474]:
		box(Vector3(x,-.306,.354),Vector3(.889,.328,.04),JADE)
		tube([Vector3(x-.126,-.307,.37),Vector3(x-.126,-.307,.427),Vector3(x+.126,-.307,.427),Vector3(x+.126,-.307,.37)],.014,BRASS)
	soft(Vector3(-.7,.12,.05),Vector3(.568,.239,.521),.026,KRAFT)
	for z in [-.208,.308]: box(Vector3(-.7,.12,z),Vector3(.079,.237,.009),IVORY)
	clipboard(Vector3(.045,0,.034),.148)
	stamp(Vector3(.304,0,.046))
	tray(Vector3(.686,0,0),.48,.368,NAVY)
	files(Vector3(.537,.018,0),5,1)
	# Suspended sorting lamp with a broad folded shade.
	for x in [-.78,.78]: rod(Vector3(x,1.73,.09),Vector3(x,4.18,.09),.014,INK)
	soft(Vector3(0,1.751,.09),Vector3(1.89,.162,.314),.051,ENAMEL)
	soft(Vector3(0,1.663,.09),Vector3(1.84,.025,.275),.041,IVORY)

func cooler():
	locate(Vector3(-34.255,.17,-8.585),-PI/2)
	soft(Vector3(0,.01,0),Vector3(.616,.023,.71),.057,NAVY)
	for i in 10: box(Vector3(-.224+i*.049,.024,.28),Vector3(.019,.006,.102),STEEL,METAL)
	# Nested paper cups in a sprung sleeve attached to the dispenser.
	box(Vector3(.216,1.095,.049),Vector3(.133,.141,.104),ENAMEL)
	turn(Vector3(.268,1.122,.049),[Vector2(.059,-.135),Vector2(.068,-.122),Vector2(.068,.169),Vector2(.072,.18),Vector2(.054,.18)],IVORY)
	for i in 5:
		var at=Vector3(.268,1.297+.015*i,.049)
		turn(at,[Vector2(.044,0),Vector2(.055,.014),Vector2(.053,.016),Vector2(.046,.016),Vector2(.041,0)],PAPER,PAINT,16)
	for i in 4:
		turn(Vector3(.268,1.027+.068*i,.049),[Vector2(.069,0),Vector2(.069,.015)],ENAMEL,PAINT,16)

func guard():
	locate(Vector3(-16.68,1.731,46.194),PI/2)
	box(Vector3.ZERO,Vector3(1.922,1.116,.062),NAVY)
	box(Vector3(0,0,.032),Vector3(1.844,1.035,.026),KRAFT,WOOD)
	for i in 3:
		clipboard(Vector3(-.687+.314*i,.19,.048),0,true)
	for i in 6:
		var at=Vector3(.313+.195*(i%3),.223-.38*floori(i/3.),.057)
		rod(at,at+Vector3.BACK*.051,.01,STEEL)
		box(at+Vector3(0,-.091,.05),Vector3(.093,.179,.01),[ENAMEL,CLAY,JADE][i%3])
		box(at+Vector3(0,-.127,.058),Vector3(.073,.047,.003),IVORY)
	box(Vector3(-.443,-.431,.096),Vector3(.867,.142,.118),ENAMEL)
	for x in [-.714,-.495,-.26]: box(Vector3(x,-.322,.09),Vector3(.207,.242,.041),IVORY)

func waterworks():
	locate(Vector3(-44,.654,40))
	turn(Vector3.ZERO,[Vector2(.44,-.042),Vector2(.468,.009),Vector2(.463,.046),Vector2(.425,.056),Vector2(.398,.031),Vector2(.32,.026)],ENAMEL,PAINT,36)
	for i in 10:
		var at=Vector3(sin(.6283*i)*.427,.039,cos(.6283*i)*.427)
		rod(at,at+Vector3.UP*.029,.023,STEEL,METAL,6)
	conduit(Vector3(.226,0,-.159),Vector3(.226,.426,-.159),.052,ENAMEL)
	rod(Vector3(.226,.426,-.247),Vector3(.226,.426,-.06),.135,ENAMEL,PAINT,20)
	dial(Vector3(.226,.426,-.059),.128,.85)
	tube([Vector3(.226,.242,-.163),Vector3(.145,.242,-.23),Vector3(-.14,.242,-.23),Vector3(-.216,.177,-.23),Vector3(-.216,0,-.23)],.032,BRASS)

static func lift(car: Node3D):
	var b=new()
	# Attach to the car, never to a particular storey. The right console,
	# existing mirror and sliding leaf paths stay clear of the inlay.
	b.locate(Vector3(0,0,-1.181))
	for x in [-1.094,-.664,.664,1.094]:
		b.box(Vector3(x,1.348,0),Vector3(.019,2.59,.065),BRASS,METAL)
	b.box(Vector3(0,.109,.02),Vector3(2.534,.142,.074),NAVY)
	b.box(Vector3(0,2.414,.02),Vector3(2.54,.088,.059),ENAMEL)
	b.box(Vector3(0,1.881,.039),Vector3(1.124,.49,.066),ENAMEL)
	for i in 7:
		var x=(i-3)*.144
		b.box(Vector3(x,1.882,.081),Vector3(.1,.347,.021),IVORY)
		b.box(Vector3(x,1.97,.099),Vector3(.062,.121,.021),CLAY if i==0 else JADE)
		for j in 3: b.box(Vector3(x,1.848-.036*j,.097),Vector3(.061,.012,.007),NAVY)
	b.locate(Vector3.ZERO)
	for side in [-1,1]:
		b.box(Vector3(1.029*side,.009,-.254),Vector3(.044,.012,1.593),ENAMEL)
		b.box(Vector3(0,.009,-.254+.798*side),Vector3(2.104,.012,.042),ENAMEL)
	b.mount(car,"CabinTrim",1,11)

static func bus(stop: Node3D):
	var b=new()
	b.locate(Vector3(.35,2.63,-.9),PI)
	for side in [-1,1]:
		b.box(Vector3(0,.283*side,.026),Vector3(2.419,.038,.096),KRAFT)
		b.box(Vector3(1.18*side,0,.026),Vector3(.033,.567,.096),STEEL,METAL)
		for y in [-.204,.204]:
			var base=Vector3(1.082*side,y,.03)
			b.rod(base,base+Vector3.BACK*.016,.024,BRASS,METAL,8)
	# Raised route strip with studs on the shelter's narrow end panel.
	b.locate(Vector3(-2.073,1.552,-.084),PI/2)
	b.box(Vector3.ZERO,Vector3(1.129,1.587,.064),ENAMEL)
	b.box(Vector3(0,0,.034),Vector3(1.065,1.509,.029),IVORY)
	b.box(Vector3(-.229,.015,.061),Vector3(.041,1.232,.016),ENAMEL)
	for j in 7:
		var at=Vector3(-.229,.596-j*.194,.067)
		b.rod(at,at+Vector3.BACK*.019,.054,CLAY if j==3 else ENAMEL,PAINT,14)
		b.rod(at+Vector3.BACK*.019,at+Vector3.BACK*.024,.025,IVORY,PAINT)
		var w=.257+.082*(j%3)
		b.box(at+Vector3(.129+w*.5,.013,0),Vector3(w,.043,.017),CLAY if j==3 else NAVY)
		b.box(at+Vector3(.205,-.044,0),Vector3(.151,.014,.012),JADE)
	b.locate(Vector3(.35,2.95,-.9),PI)
	b.soft(Vector3(0,.03,.198),Vector3(2.522,.079,.488),.043,ENAMEL)
	b.soft(Vector3(0,-.016,.354),Vector3(2.344,.029,.083),.024,IVORY)
	var trim=b.mount(stop,"BusTrim",1,27)
	var lamp=b.task_light(trim,Vector3(.35,2.884,-1.28),2.17,.46)
	lamp.rotation.x=-2.37
	lamp.spot_angle=71

static func gate(gate_switch: Node3D,head: Node3D):
	var post=new()
	post.box(Vector3(0,-.211,0),Vector3(.173,1.55,.405),NAVY)
	var drive=new()
	drive.soft(Vector3(0,.78,0),Vector3(.248,.071,.553),.037,ENAMEL)
	for side in [-1,1]:
		post.box(Vector3(0,.14,.216*side),Vector3(.22,.391,.091),ENAMEL)
		post.box(Vector3(0,.141,.269*side),Vector3(.176,.324,.029),IVORY)
		for j in 2:
			var at=Vector3(0,.217-.151*j,.286*side)
			post.rod(at,at+Vector3.BACK*.016*side,.062,RUBBER,PAINT,14)
			post.rod(at+Vector3.BACK*.016*side,at+Vector3.BACK*.034*side,.046,CLAY if j else JADE,GLAZE,14)
		drive.box(Vector3(0,.465,side*.266),Vector3(.216,.311,.027),ENAMEL)
		for j in 5: drive.box(Vector3(0,.562-.044*j,side*.282),Vector3(.149,.021,.02),RUBBER)
		for y in [-.459,-.344,.651]:
			drive.box(Vector3(0,y,0),Vector3(.24,.055,.534),SAFFRON)
		drive.rod(Vector3(0,-.701,side*.203),Vector3(0,-.701,side*.283),.095,RUBBER,PAINT,16)
		drive.rod(Vector3(0,-.701,side*.28),Vector3(0,-.701,side*.296),.045,STEEL,METAL)
	post.mount(gate_switch,"GateButtons")
	drive.mount(head,"GateDrive")
