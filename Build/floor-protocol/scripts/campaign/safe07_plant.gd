extends "res://scripts/campaign/safe07_joinery.gd"
## Floor 07. The original targets, locks and tabletop mechanisms stay at
## their editor positions. All the load-bearing additions are solid.
const L=preload("res://scripts/campaign/safe07_levels.gd")
const WORKS=preload("res://scripts/campaign/safe07_workshops.gd")
const ROOMS=preload("res://scripts/campaign/safe07_departments.gd")
const STAFF_ONLY=Rect2(-7.14,2.,5.62,4.44)
static var floor_layout: WeakRef
static var changed: Array[Rect2]=[]
static var occupied: Array[Rect2]=[]
static var round_fittings: Array[Vector3]=[]

static func install(map: Node3D,frames: Array):
	for job in install_steps(map,frames): job.call()

# One room is an atomic build: it owns its mesh accumulator and colliders.
# Only the material palette and the original lift frames cross slices.
static func install_steps(map: Node3D,frames: Array) -> Array:
	var jobs=[]
	var floor_root=Node3D.new(); floor_root.name="FacilityJoinery"; map.add_child(floor_root)
	var world=map.get_parent()
	world.imprint=preload("res://scripts/campaign/safe07_reprises.gd").new()
	var materials={}
	for key in ["Admissions","Waiting","Guard","Lounge","Switchroom","Stores","Archive","Pump","Infirmary"]:
		jobs.append(_build_bay.bind(map,floor_root,key,materials))
	jobs.append_array(ROOMS.fit_steps(floor_root,materials,frames))
	jobs.append_array(preload("res://scripts/campaign/facility_courts.gd").fit_steps(floor_root,materials))
	jobs.append(world.imprint.clinical.install.bind(map,world))
	jobs.append(world.imprint.pressure.install.bind(map,world))
	jobs.append(world.imprint.filing.install.bind(map,world))
	jobs.append(world.imprint.filing.upstairs.bind(map,world))
	jobs.append(world.imprint.staff.install.bind(map,world))
	jobs.append(world.imprint.copies.desks.bind(map,world))
	return jobs

static func _build_bay(map: Node3D,floor_root: Node3D,key: String,materials: Dictionary):
	var bay=new() if key in ["Admissions","Waiting","Guard","Lounge"] else WORKS.new()
	bay.begin(floor_root,key,materials)
	match key:
		"Admissions": bay.admissions(map.get_parent())
		"Waiting": bay.waiting()
		"Guard": bay.guard()
		"Lounge": bay.lounge()
		_: bay.fabricate(key)
	bay.finish()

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
		if col.has_meta("stair_run"): continue
		var midpoint=bounds.get_center()
		var base=L.height(midpoint.x,midpoint.z)
		if bounds.end.y<base+.17 or bounds.position.y>base+1.72: continue
		var rect=Rect2(bounds.position.x,bounds.position.z,bounds.size.x,bounds.size.z)
		occupied.append(rect)
		if fitments.is_ancestor_of(col) or col.get_parent().has_meta("airlock") or col.find_parent("Staircases")!=null:
			changed.append(rect)

static func obstructed(p: Vector2,footprints: Array[Rect2],radius: float) -> bool:
	for disk in round_fittings:
		if p.distance_squared_to(Vector2(disk.x,disk.y))<pow(disk.z+radius,2.): return true
	for rect in footprints:
		if p.distance_squared_to(p.clamp(rect.position,rect.end))<radius*radius: return true
	return false

static func safe_return(at: Vector3) -> Vector3:
	at=preload("res://scripts/campaign/safe07_freight.gd").safe_landing(at)
	var floor_y=L.height(at.x,at.z)
	if absf(at.y-floor_y)>2.85 or at.y<floor_y: at.y=floor_y
	var p=Vector2(at.x,at.z)
	if not floor_layout or not obstructed(p,changed,.272): return at
	var layout=floor_layout.get_ref()
	if not layout: return at
	var zone=layout.at(at).id
	for ring in range(1,21):
		for i in (8*ring):
			var point=p+Vector2.DOWN.rotated(TAU*i/(8.*ring))*(ring*.25)
			var place=L.ground(point.x,point.y)
			if absf(place.y-floor_y)>1.35 or not L.survey(point): continue
			if not layout.contains(point) or layout.at(place).id!=zone: continue
			if not obstructed(point,occupied,.35): return place
	return layout.SPAWN

func admissions(world):
	staff_door(Vector3(-7.139,0,2.823),-PI*.5,1.342,"内 勤 专 用")
	screen(Vector3(-7.139,0,4.641),-PI*.5,2.294)
	world.checkpoint=preload("res://scripts/campaign/safe07_checkpoint.gd").new()
	world.checkpoint.fit(self,world)
	# The staff side has its own sorting run facing the clerk.
	locate(Vector3(-6.63,0,4.591),PI*.5)
	counter(Vector3.ZERO,2.09,.971,.665,SAGE)
	files(Vector3(-.91,.971,.022),8,3)
	tray(Vector3(.37,.971,-.116),.669,.37,COBALT)
	for i in 3: book(Vector3(.393,.995+i*.047,-.117),[MILK,KRAFT,NAVY][i],.04*i,1.09)
	locate(Vector3(-3.481,0,3.6))
	box_light(Vector3(-.293,2.916,.15),1.991)
	task_light(room,Vector3(-3.71,2.785,3.743),3.84,.96)
	# A ticket ledge beneath the original key pigeonholes.
	locate(Vector3(-4.11,0,2.507))
	counter(Vector3.ZERO,2.881,.837,.543,Color("765641"))
	for x in [-.88,-.65]: flask(Vector3(x,.837,.067),OXIDE,1.37)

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
	# A contact dock below the inset display; every socket terminates in
	# the dielectric pad. The adjacent battery bank returns to the wall.
	locate(Vector3(5.4,0,-1.72))
	counter(Vector3(.537,0,.189),3.154,.827,.765,NAVY)
	solid(Vector3(.537,.414,.189),Vector3(3.154,.828,.764),"counter")
	soft(Vector3(0,.8595,.078),Vector3(.732,.068,.49),.045,OXIDE,GLAZED)
	soft(Vector3(0,.893,.078),Vector3(.63,.016,.384),.029,RUBBER)
	for side in [-1,1]:
		var x=side*.187
		soft(Vector3(x,.907,.065),Vector3(.226,.023,.31),.024,ALLOY,BRUSH)
		soft(Vector3(x,.921,.065),Vector3(.19,.013,.282),.019,OXIDE,GLAZED)
		for i in 4:
			box(Vector3(x+.027*(i-1.5),.928,-.015),Vector3(.013,.004,.065),BRASS,BRUSH)
		box(Vector3(x,.935,.189),Vector3(.16,.034,.023),NAVY)
	box(Vector3(1.367,1.432,.016),Vector3(1.452,1.248,.419),OXIDE,BRUSH)
	solid(Vector3(1.367,1.432,.016),Vector3(1.452,1.248,.419),"wall")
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
	# The service face is flush; the spout has to reach the actual cup.
	# Seat the grate on the worktop, with its rear lip under the feed.
	locate(Vector3(8.2,0,20.91),PI)
	soft(Vector3(0,1.034,.017),Vector3(.655,.401,.081),.025,OXIDE,GLAZED)
	soft(Vector3(0,1.18,.208),Vector3(.482,.103,.416),.032,ALLOY,BRUSH)
	soft(Vector3(0,1.144,.218),Vector3(.423,.051,.345),.024,NAVY)
	rod(Vector3(0,1.066,.311),Vector3(0,1.144,.311),.035,ALLOY,BRUSH)
	rod(Vector3(0,1.062,.311),Vector3(0,1.08,.311),.043,RUBBER)
	tray(Vector3(0,.839,.308),.645,.47,ALLOY)
	for i in 11: box(Vector3((i-5)*.052,.862,.308),Vector3(.025,.012,.384),INK)
	mug(Vector3(0,.868,.311),IVORY)
	for x in [.55,-.55]: flask(Vector3(x,.839,.407),MILK,1.266,true)
	locate(Vector3(9.7,0,20.91),PI)
	# Flush speaker grille and a table microphone in its wired stand.
	soft(Vector3(0,1.068,.01),Vector3(.758,.297,.061),.022,NAVY,SHEET)
	for i in 8: box(Vector3(0,.981+i*.025,.04),Vector3(.644,.012,.013),RUBBER)
	soft(Vector3(.074,.882,.45),Vector3(.307,.087,.247),.031,OXIDE)
	tube([Vector3(.074,.896,.403),Vector3(.074,1.085,.457),Vector3(.158,1.185,.546)],.014,ALLOY,BRUSH)
	rod(Vector3(.141,1.167,.528),Vector3(.201,1.24,.611),.046,INK)
	tube([Vector3(.081,.877,.341),Vector3(.082,.851,.307),Vector3(.253,.851,.137),Vector3(.253,.851,0)],.009,RUBBER,PAINT)
	# The desk phone sits on a wired end unit, at the height of its cradle.
	locate(Vector3(11.877,0,17.1),PI)
	counter(Vector3.ZERO,.681,.85,.932,Color("775339"))
	solid(Vector3(0,.427,0),Vector3(.681,.85,.932),"counter")
	tube([Vector3(-.097,.891,-.12),Vector3(.083,.87,-.346),Vector3(.23,.834,-.472),Vector3(.23,.077,-.5),Vector3(.211,.018,-.438)],.014,RUBBER,PAINT)
	locate(Vector3(17.553,0,17),-PI*.5)
	counter(Vector3.ZERO,1.763,.897,.652,Color("805840"))
	solid(Vector3(0,.447,0),Vector3(1.763,.897,.652),"counter")
	# The staff furniture and tea service join this bay after the glass.
