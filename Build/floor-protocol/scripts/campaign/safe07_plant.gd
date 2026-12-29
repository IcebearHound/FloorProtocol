extends "res://scripts/campaign/safe07_joinery.gd"
## Floor 07. The original targets, locks and tabletop mechanisms stay at
## their editor positions. All the load-bearing additions are solid.
const WORKS=preload("res://scripts/campaign/safe07_workshops.gd")
const ROOMS=preload("res://scripts/campaign/safe07_departments.gd")
const STAFF_ONLY=Rect2(-7.14,2.,6.25,4.44)
static var floor_layout: WeakRef
static var changed: Array[Rect2]=[]
static var occupied: Array[Rect2]=[]
static var round_fittings: Array[Vector3]=[]

static func install(map: Node3D,frames: Array):
	var floor_root=Node3D.new(); floor_root.name="FacilityJoinery"; map.add_child(floor_root)
	var materials={}
	for key in ["Admissions","Waiting","Guard","Lounge","Switchroom","Stores","Archive","Pump","Infirmary"]:
		var bay=new() if key in ["Admissions","Waiting","Guard","Lounge"] else WORKS.new()
		bay.begin(floor_root,key,materials)
		match key:
			"Admissions": bay.admissions()
			"Waiting": bay.waiting()
			"Guard": bay.guard()
			"Lounge": bay.lounge()
			_: bay.fabricate(key)
		bay.finish()
	ROOMS.fit(floor_root,materials,frames)
	preload("res://scripts/campaign/facility_courts.gd").fit(floor_root,materials)
	record_footprints(map,floor_root)
	# Retire the three freestanding instructions under the new fascia.
	for tag in map.find_children("*","Label3D",true,false):
		for at in [Vector3(8.2,1.84,20.5),Vector3(9.7,1.84,20.5),Vector3(5.4,1.84,-1.5)]:
			if tag.position.distance_to(at)<.01: tag.hide()

# Saves predating the partitions may resume in a wall or behind the
# locked admissions window. Cache local footprints while binding, not
# physics queries during loading (the world may not be enabled yet).
static func record_footprints(map: Node3D,fitments: Node3D):
	floor_layout=weakref(map.get_parent().layout)
	changed.assign([STAFF_ONLY])
	occupied.assign([STAFF_ONLY])
	round_fittings.clear()
	var frame=map.global_transform.affine_inverse()
	for col in map.find_children("*","CollisionShape3D",true,false):
		if not col.get_parent() is StaticBody3D or col.disabled: continue
		if col.shape is CylinderShape3D and fitments.is_ancestor_of(col):
			# Keep the walkable corners around the clarifier. A bounding
			# square would displace valid saves on its diagonal approaches.
			var axis=frame*col.global_position
			round_fittings.append(Vector3(axis.x,axis.z,col.shape.radius))
			continue
		if not col.shape is BoxShape3D: continue
		var size=col.shape.size
		var bounds=frame*col.global_transform*AABB(-size*.5,size)
		if bounds.end.y<.17 or bounds.position.y>1.72: continue
		var rect=Rect2(bounds.position.x,bounds.position.z,bounds.size.x,bounds.size.z)
		occupied.append(rect)
		if fitments.is_ancestor_of(col): changed.append(rect)

static func obstructed(p: Vector2,footprints: Array[Rect2],radius: float) -> bool:
	for disk in round_fittings:
		if p.distance_squared_to(Vector2(disk.x,disk.y))<pow(disk.z+radius,2.): return true
	for rect in footprints:
		if p.distance_squared_to(p.clamp(rect.position,rect.end))<radius*radius: return true
	return false

static func safe_return(at: Vector3) -> Vector3:
	var p=Vector2(at.x,at.z)
	if not floor_layout or not obstructed(p,changed,.272): return at
	var layout=floor_layout.get_ref()
	if not layout: return at
	var zone=layout.at(at).id
	for ring in range(1,21):
		for i in (8*ring):
			var point=p+Vector2.DOWN.rotated(TAU*i/(8.*ring))*(ring*.25)
			var place=Vector3(point.x,0.,point.y)
			if not layout.contains(point) or layout.at(place).id!=zone: continue
			if not obstructed(point,occupied,.35): return place
	return layout.SPAWN

func admissions():
	# Badge door on the waiting side. The opposite wall returns behind
	# the jamb of the existing sliding door, outside its travel.
	staff_door(Vector3(-7.139,0,2.823),-PI*.5,1.342,"内 勤 专 用")
	screen(Vector3(-7.139,0,4.971),-PI*.5,2.954)
	screen(Vector3(-1.382,0,2.67),PI*.5,1.149,true)
	screen(Vector3(-1.137,0,3.239),PI,.49,true)
	screen(Vector3(-.892,0,4.845),PI*.5,3.209)
	locate(Vector3(-4.,0,5.567))
	# A 51 cm document slot, below eye-level glazing. The bell and the
	# first tape remain on the public side. No collision across their rays.
	solid(Vector3(0,2.54,0),Vector3(6.22,1.32,.118),"")
	solid(Vector3(0,.68,.426),Vector3(6.18,1.36,.837),"counter")
	for i in 4:
		var x=-2.333+i*1.556
		var sealed=i<2
		var bottom=1.364 if sealed else 1.888
		if sealed: solid(Vector3(x,1.624,0),Vector3(1.56,.533,.108),"")
		box(Vector3(x,1.32+bottom*.5,0),Vector3(1.54,2.64-bottom,.014),Color("bedbd2"),SCREEN)
		box(Vector3(x,bottom,.008),Vector3(1.553,.049,.109),OXIDE,GLAZED)
		box(Vector3(x,bottom+.025,.071),Vector3(1.552,.014,.019),GOLD,METAL)
		if sealed:
			for y in [1.477,1.518]: box(Vector3(x,y,.013),Vector3(1.504,.013,.014),MILK)
		for j in 7:
			box(Vector3(x+(j-3)*.185,2.908,.088),Vector3(.114,.146,.009),OXIDE,BRUSH)
	for x in [-3.11,-1.555,0,1.555,3.11]:
		box(Vector3(x,2.28,0),Vector3(.057,1.841,.144),OXIDE,GLAZED)
		box(Vector3(x,2.279,.08),Vector3(.014,1.842,.012),GOLD,METAL)
	box(Vector3(0,2.925,0),Vector3(6.211,.55,.152),MOSS,SHEET)
	box(Vector3(0,2.601,0),Vector3(6.211,.084,.211),OXIDE,GLAZED)
	# Projected lightbox and deep ends give the counter its own roof.
	for x in [-3.11,3.11]:
		box(Vector3(x,2.707,.44),Vector3(.089,.197,1.06),OXIDE,BRUSH)
		box(Vector3(x,1.6,.855),Vector3(.135,3.2,.128),OXIDE,GLAZED)
	box(Vector3(0,2.679,.525),Vector3(6.3,.155,1.256),MOSS,SHEET)
	box(Vector3(0,2.598,1.141),Vector3(6.322,.037,.057),GOLD,BRUSH)
	for s in [-1,1]:
		box(Vector3(1.54*s,2.59,.762),Vector3(2.237,.026,.095),MILK,STRIP)
	plaque(Vector3(1.089,2.755,1.177),2.368,"07来访核验",.331)
	plaque(Vector3(-1.892,2.759,1.177),1.931,"A问询录音",.27)
	for x in [-6.27,-2.46]:
		task_light(room,Vector3(x,2.512,6.376),2.67,.67)
	# The staff side has its own sorting run facing the clerk.
	locate(Vector3(-6.63,0,4.591),PI*.5)
	counter(Vector3.ZERO,2.09,.971,.665,SAGE)
	files(Vector3(-.91,.971,.022),8,3)
	tray(Vector3(.37,.971,-.116),.669,.37,ENAMEL)
	for i in 3: book(Vector3(.393,.995+i*.047,-.117),[MILK,KRAFT,NAVY][i],.04*i,1.09)
	locate(Vector3(-3.481,0,3.6))
	box_light(Vector3(-.293,2.916,.15),1.991)
	task_light(room,Vector3(-3.71,2.785,3.743),3.84,.96)
	# A ticket ledge beneath the original key pigeonholes.
	locate(Vector3(-4.11,0,2.507))
	counter(Vector3.ZERO,2.881,.837,.543,Color("765641"))
	for x in [-.88,-.65]: flask(Vector3(x,.837,.067),OXIDE,1.37)
	# Pair the counter with a clearly separate onward corridor.
	locate(Vector3(1.03,0,6.496))
	for x in [-1.151,1.151]: rod(Vector3(x,2.711,0),Vector3(x,3.172,0),.021,ALLOY,BRUSH)
	box(Vector3(0,2.756,0),Vector3(2.798,.366,.149),OXIDE,GLAZED)
	box(Vector3(0,2.585,0),Vector3(2.8,.018,.155),GOLD,BRUSH)
	enamel(Vector3(0,2.763,.081),2.753,.326,"↑观察厅安保室→")
	enamel(Vector3(0,2.763,-.081),2.753,.326,"↑电梯前厅/07",PI)

func waiting():
	# Keep a continuous path from the rear staff door to the west
	# supply bin and the order terminal. The seats face the service area.
	seats(Vector3(-11.985,0,8.726),PI*.5,5)
	seats(Vector3(-12.623,0,8.726),-PI*.5,5)
	seats(Vector3(-9.74,0,14.48),PI,4)
	locate(Vector3(-8.524,0,11.715),-PI*.5)
	counter(Vector3.ZERO,2.715,.941,.661)
	solid(Vector3(0,.47,0),Vector3(2.715,.941,.661),"counter")
	for i in [-1,0,1]:
		var x=i*.863
		day_sheet(Vector3(x,.945,.045),i*.053,0)
		var base=Vector3(x+.271,.949,-.161)
		rod(base,base+Vector3.UP*.034,.059,OXIDE)
		rod(base+Vector3.UP*.031,base+Vector3(-.062,.229,-.019),.011,CLAY)
		tube([base+Vector3(-.062,.218,-.019),base+Vector3(.081,.039,-.057),base+Vector3(.079,.014,.106),base+Vector3.LEFT*.036],.004,RUBBER,PAINT)
		box(Vector3(x,1.23,-.268),Vector3(.848,.613,.039),MOSS,SHEET)
		box(Vector3(x,1.303,-.241),Vector3(.273,.36,.019),MILK)
		for k in 8: box(Vector3(x,1.412-k*.029,-.227),Vector3(.218,.01,.009),OXIDE)
		if i!=1: box(Vector3(x+.421,1.057,0),Vector3(.028,.229,.659),SAGE)
	box_light(Vector3(0,2.765,.083),2.114)
	task_light(room,Vector3(-8.95,2.661,11.786),3.7,.79)
	locate(Vector3(-4.,0,8.382))
	for x in [-.843,.843]:
		box(Vector3(x,.005,-.43),Vector3(.031,.01,1.386),KRAFT)
	box(Vector3(0,.005,.26),Vector3(1.74,.01,.053),KRAFT)

func guard():
	# Central observation desk with flank drawers, two recorder racks,
	# under-desk conduit and a dedicated instrument cradle.
	locate(Vector3(9,0,2.5))
	for s in [-1,1]:
		var side=1.419*s
		counter(Vector3(side,0,0),.877,.891,1.173,NAVY)
		solid(Vector3(side,.442,0),Vector3(.877,.89,1.173),"counter")
		box(Vector3(s*.718,.465,0),Vector3(.05,.809,.916),OXIDE,SHEET)
		var x=side+s*.247
		box(Vector3(x,1.423,-.329),Vector3(.347,1.101,.556),OXIDE,GLAZED)
		solid(Vector3(x,1.423,-.329),Vector3(.347,1.101,.556),"")
		for j in 8:
			var panel=Vector3(x,1.012+j*.117,-.046)
			box(panel,Vector3(.317,.104,.022),NAVY,GLAZED)
			box(panel+Vector3(-.025,0,.013),Vector3(.141,.018,.014),RUBBER)
			box(panel+Vector3(.111,0,.019),Vector3(.029,.027,.012),CLAY if j==s+3 else MOSS,STRIP if j%3 else PAINT)
		tube([Vector3(x,1.581,-.608),Vector3(x,1.216,-.717),Vector3(x,.124,-.737),Vector3(x,.009,-.646)],.023,RUBBER,PAINT)
	box(Vector3(0,.487,-.451),Vector3(1.812,.716,.067),MOSS,SHEET)
	tray(Vector3(1.162,.894,.061),.43,.357,NAVY)
	for x in [.98,1.332]: box(Vector3(x,.928,-.096),Vector3(.063,.064,.299),ALLOY,BRUSH)
	box_light(Vector3(0,2.66,-.074),2.672)
	task_light(room,Vector3(9.,2.55,2.628),3.1,.94,false)
	# Battery test bank on the north wall. The old red pilot stays live.
	locate(Vector3(5.4,0,-1.72))
	counter(Vector3(.537,0,.189),3.154,.827,.765,NAVY)
	solid(Vector3(.537,.414,.189),Vector3(3.154,.828,.764),"counter")
	box(Vector3(0,1.434,.189),Vector3(1.127,1.171,.201),OXIDE,GLAZED)
	plaque(Vector3(.436,2.199,.111),1.573,"DC充电/检测",.286)
	for x in [-.229,.229]:
		dial(Vector3(x,1.716,.285),.171,.406+x*4.)
		for side in [-1,1]:
			var end=Vector3(x+.081*side,1.386,.3)
			rod(end,end+Vector3.BACK*.054,.048,CLAY if side<0 else RUBBER)
			tube([end+Vector3.BACK*.042,end+Vector3(.03,.0,.113),end+Vector3(.048*side,-.341,.172),end+Vector3(0,-.467,.021)],.011,CLAY if side<0 else INK,PAINT)
	box(Vector3(1.367,1.432,.054),Vector3(1.452,1.248,.34),OXIDE,BRUSH)
	solid(Vector3(1.367,1.432,.054),Vector3(1.452,1.248,.34),"wall")
	for j in 2:
		for i in 4:
			var at=Vector3(.86+i*.34,1.149+j*.55,.307)
			soft(at,Vector3(.295,.439,.246),.026,CLAY if i+j==2 else MOSS,GLAZED)
			box(at+Vector3(0,.113,.128),Vector3(.163,.087,.012),MILK)
			for h in 3: box(at+Vector3(0,-.032-h*.041,.127),Vector3(.227,.013,.013),RUBBER)
	box_light(Vector3(.543,2.594,.483),2.735)
	task_light(room,Vector3(5.946,2.482,-1.067),3.54,.99,false)

func lounge():
	# Canteen and internal PA share a built-in sideboard, not a pair
	# of generic electrical boxes stuck to the wall.
	locate(Vector3(8.95,0,20.72),PI)
	counter(Vector3(0,0,.223),3.243,.84,.826,Color("84644b"))
	solid(Vector3(0,.42,.223),Vector3(3.243,.84,.826),"counter")
	for s in [-1,1]:
		var x=1.599*s
		box(Vector3(x,1.557,.127),Vector3(.076,1.512,.61),KRAFT,WOOD)
		solid(Vector3(x,1.557,.127),Vector3(.076,1.512,.61),"")
	box(Vector3(0,2.34,.157),Vector3(3.277,.111,.718),KRAFT,WOOD)
	box(Vector3(0,2.266,.388),Vector3(3.03,.041,.068),MILK,STRIP)
	task_light(room,Vector3(9.,2.184,20.115),2.811,1.344)
	locate(Vector3(8.2,0,20.72),PI)
	soft(Vector3(0,1.414,.208),Vector3(1.099,1.139,.22),.048,Color("93492e"),GLAZED)
	plaque(Vector3(0,1.876,.327),1.057,"A热咖啡",.184)
	soft(Vector3(-.118,1.245,.322),Vector3(.661,.66,.099),.043,OXIDE)
	rod(Vector3(-.127,1.395,.442),Vector3(-.127,1.607,.442),.034,ALLOY,BRUSH)
	soft(Vector3(-.119,1.574,.424),Vector3(.57,.147,.247),.054,MILK,GLAZED)
	tray(Vector3(-.119,.926,.453),.639,.318,ALLOY)
	for i in 10: box(Vector3(-.357+i*.053,.948,.447),Vector3(.012,.013,.217),INK)
	mug(Vector3(-.127,.952,.477),IVORY)
	dial(Vector3(.324,1.554,.31),.132,-.66)
	for j in 3:
		var at=Vector3(.342,1.263-j*.126,.31)
		rod(at,at+Vector3.BACK*.041,.048,CLAY if j==0 else MILK,GLAZED)
	for x in [.667,-.67]: flask(Vector3(x,.841,.447),MILK,1.266,true)
	locate(Vector3(9.7,0,20.72),PI)
	box(Vector3(0,1.413,.188),Vector3(1.118,1.199,.211),NAVY,SHEET)
	plaque(Vector3(0,1.889,.302),1.039,"B区内广播",.181)
	for j in 11: box(Vector3(-.182,1.268+j*.041,.302),Vector3(.569,.019,.023),RUBBER)
	dial(Vector3(.254,1.515,.298),.168,.153)
	for x in [-.387,-.194,.0,.193,.386]:
		rod(Vector3(x,1.109,.294),Vector3(x,1.109,.359),.063,ALLOY,BRUSH)
		box(Vector3(x,1.137,.36),Vector3(.011,.054,.009),INK)
	soft(Vector3(-.314,.888,.453),Vector3(.271,.088,.216),.031,OXIDE)
	tube([Vector3(-.329,.916,.413),Vector3(-.357,1.215,.476),Vector3(-.304,1.406,.562)],.015,ALLOY,BRUSH)
	rod(Vector3(-.318,1.354,.538),Vector3(-.286,1.458,.596),.057,INK)
	# The desk phone sits on a wired end unit, at the height of its cradle.
	locate(Vector3(11.877,0,17.1),PI)
	counter(Vector3.ZERO,.681,.85,.932,Color("775339"))
	solid(Vector3(0,.427,0),Vector3(.681,.85,.932),"counter")
	tube([Vector3(-.097,.891,-.12),Vector3(.083,.87,-.346),Vector3(.23,.834,-.472),Vector3(.23,.077,-.5),Vector3(.211,.018,-.438)],.014,RUBBER,PAINT)
	locate(Vector3(17.553,0,17),-PI*.5)
	counter(Vector3.ZERO,1.763,.897,.652,Color("805840"))
	solid(Vector3(0,.447,0),Vector3(1.763,.897,.652),"counter")
	# Tables and the continuous glazing both originate upstairs.
	locate(Vector3(13.,0,17.1))
	tray(Vector3(.193,.737,.044),.663,.422,OXIDE)
	flask(Vector3(.084,.762,.036),CLAY,1.71)
	mug(Vector3(.38,.759,.054),MILK)
