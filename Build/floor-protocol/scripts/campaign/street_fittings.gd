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
	if map.get_meta("layout_revision","")=="huaiyin-v6" and map.has_node("Underground/B10/Vending_machine") and not map.has_node("B10Concourse"):
		jobs.append(preload("res://scripts/campaign/old_station.gd").install.bind(map))
	if not map.has_node("Shopfronts"): jobs.append(preload("res://scripts/campaign/shop_signs.gd").install.bind(map))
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
		"B02":
			preload("res://scripts/campaign/fuel_service_window.gd").install(map,offset)
			return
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
		"B05":
			b.task_light(host,Vector3(3.52,4.12,-77.86),4.45,4.8,false)
			preload("res://scripts/campaign/display_stock.gd").install(map,host)
		"B06": b.task_light(host,Vector3(58.86,2.77,-68.2),3.65,3.3)
		"B07":
			b.task_light(host,Vector3(-38.8,2.59,68.38),3.25,3.3)
			b.dispatch_face(map,host)
	# Only the convenience store has a generator during the evening outage.
	if zone in ["B03","B04","B06","B07"]:
		host.get_node("Downlight").set_meta("circuit","shop")

func clinic():
	locate(Vector3(-86.65,1.048,-40.41),PI/2)
	tray(Vector3(.32,0,-.7),.62,.32,ENAMEL)
	for i in 4: flask(Vector3(.12+i*.132,.018,-.745),[JADE,CLAY,NAVY,JADE][i],1.23 if i==0 else .74,i==0)
	files(Vector3(.33,0,-.98),4,0)
	clipboard(Vector3(.253,0,.342),-.12)
	stamp(Vector3(.49,0,.337))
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
	var printer=preload("res://scripts/campaign/till_ribbon.gd")
	locate(printer.COUNTER,PI/2)
	# Short change track and thermal printer. Leave both the existing keypad
	# and the story slip on the customer side exposed.
	tray(Vector3(.211,0,.036),.353,.228,ENAMEL)
	for i in 5:
		var at=Vector3(.116+.034*i,.019,.019+.029*(i%2))
		rod(at,at+Vector3.UP*.005,.016,BRASS if i%2 else STEEL,METAL,14)
	soft(Vector3(-.156,.092,-.001),Vector3(.226,.184,.246),.037,NAVY,PAINT,Basis.IDENTITY,.021)
	soft(Vector3(-.156,.18,-.005),Vector3(.216,.03,.232),.028,STEEL)
	box(printer.SLOT-Vector3.UP*.001,Vector3(.163,.005,.022),INK)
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
	# Cups are independent moving props owned by the dinner, not baked into the shop.

func dispatch():
	locate(Vector3(-38.8,.96,68.51),PI)
	# Faceplate and two ledger drawers.
	box(Vector3(0,-.465,.33),Vector3(1.99,.887,.026),ENAMEL)
	box(Vector3(0,-.061,.35),Vector3(1.99,.018,.018),BRASS,METAL)
	for x in [-.474,.474]:
		box(Vector3(x,-.306,.354),Vector3(.889,.328,.04),JADE)
		tube([Vector3(x-.126,-.307,.37),Vector3(x-.126,-.307,.427),Vector3(x+.126,-.307,.427),Vector3(x+.126,-.307,.37)],.014,BRASS)
	# The dispatch tray stays behind when the courier hands over the box.
	var center=Vector3(-.7,0,.05)
	for sign_x in [-1,1]:
		for sign_z in [-1,1]:
			soft(center+Vector3(.197*sign_x,.012,.15*sign_z),Vector3(.066,.024,.057),.01,RUBBER)
	soft(center+Vector3(0,.092,0),Vector3(.519,.142,.403),.03,ENAMEL,PAINT,Basis.IDENTITY,.017)
	soft(center+Vector3(0,.157,0),Vector3(.526,.019,.41),.022,JADE)
	soft(center+Vector3(0,.186,0),Vector3(.36,.052,.28),.024,RUBBER)
	soft(center+Vector3(0,.224,0),Vector3(.566,.032,.473),.016,STEEL,METAL)
	for side in [-1,1]:
		rod(center+Vector3(-.259,.239,.219*side),center+Vector3(.259,.239,.219*side),.006,STEEL)
	box(center+Vector3(-.046,.093,.204),Vector3(.252,.081,.009),RUBBER)
	box(center+Vector3(-.046,.093,.21),Vector3(.226,.063,.004),PAPER)
	for i in 19:
		box(center+Vector3(i*.011-.145,.113,.213),Vector3(.003,.011 if i%3 else .019,.002),INK)
	box(center+Vector3(-.131,.091,.215),Vector3(.005,.05,.003),CLAY,PAINT,Basis(Vector3.BACK,.33))
	rod(center+Vector3(.151,.092,.183),center+Vector3(.151,.092,.226),.038,BRASS)
	box(center+Vector3(.151,.092,.226),Vector3(.005,.038,.002),INK)
	clipboard(Vector3(.045,0,.034),.148)
	stamp(Vector3(.304,0,.046))
	tray(Vector3(.686,0,0),.48,.368,NAVY)
	files(Vector3(.537,.018,0),5,1)
	# Suspended sorting lamp with a broad folded shade.
	for x in [-.78,.78]: rod(Vector3(x,1.73,.09),Vector3(x,4.18,.09),.014,INK)
	soft(Vector3(0,1.751,.09),Vector3(1.89,.162,.314),.051,ENAMEL)
	soft(Vector3(0,1.663,.09),Vector3(1.84,.025,.275),.041,IVORY)

	# Hung behind the counter, not painted over the street in screen space.
	for side in [-1,1]:
		rod(Vector3(side*.655,1.26,-.91),Vector3(side*.655,4.18,-.91),.009,INK)
	soft(Vector3(0,1.137,-.916),Vector3(1.62,.54,.026),.019,ENAMEL,METAL)
	for x in [-.783,.783]:
		for y in [.892,1.382]:
			rod(Vector3(x,y,-.926),Vector3(x,y,-.887),.013,BRASS)
	# Desk clerk's rolling code display with a physical name plate.
	soft(Vector3(.015,.012,-.204),Vector3(.493,.024,.131),.012,INK)
	for x in [-.141,.171]:
		rod(Vector3(x,.024,-.204),Vector3(x,.157,-.204),.015,BRASS)
	soft(Vector3(.015,.175,-.204),Vector3(.48,.202,.086),.015,ENAMEL)
	box(Vector3(.015,.209,-.159),Vector3(.446,.098,.009),RUBBER)
	box(Vector3(.015,.12,-.157),Vector3(.447,.058,.007),PAPER)
	for x in [-.193,.224]:
		rod(Vector3(x,.12,-.17),Vector3(x,.12,-.149),.006,BRASS)

func dispatch_face(map: Node3D,host: Node3D):
	# Keep the staff actor and spatial audio anchor, but replace its
	# floating white title with the actual attendant's name on the desk.
	for child in map.get_node("Buildings/ParcelStation/驿站小方").get_children():
		if child is Label3D and child.text=="驿站小方": child.hide()
	var counter=preload("res://scripts/campaign/field_hardware.gd").new()
	counter.name="Counter"
	host.add_child(counter); counter.transform=pose
	var sign=MeshInstance3D.new(); var print_face=QuadMesh.new()
	print_face.size=Vector2(1.616,.539)
	sign.name="Magpie"; sign.mesh=print_face
	var glaze=StandardMaterial3D.new()
	glaze.albedo_texture=preload("res://assets/fieldwork/dispatch.png")
	glaze.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	glaze.roughness=.76; sign.material_override=glaze
	counter.add_child(sign); sign.position=Vector3(0,1.137,-.901)
	var clerk=counter.print_on(counter,Vector3(.015,.12,-.152),"当班   /   小 方",.042,INK)
	clerk.name="Clerk"
	var digits=counter.print_on(counter,Vector3(.015,.209,-.152),"",.073,Color("86ffce"))
	digits.name="Readout"
	digits.font=preload("res://assets/fonts/Oswald-Variable.ttf")
	for node in [sign,clerk,digits]:
		node.visibility_range_end=host.visibility_range_end
	# One localized lamp for the sorting face, on the shop circuit.
	var spot=task_light(counter,Vector3(-1.15,1.67,.87),3.46,2.9,false)
	spot.set_meta("circuit","shop")
	spot.transform=spot.transform.looking_at(Vector3(-.62,.97,-.52),Vector3.UP)
	spot.spot_angle=58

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
