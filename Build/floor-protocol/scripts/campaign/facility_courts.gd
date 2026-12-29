extends "res://scripts/campaign/safe07_stations.gd"
## Working routes between the original departments. A whole room is an
## indexed mesh, one surface per finish and a few collision footprints.
const Hall=preload("res://scripts/campaign/facility_landmarks.gd")
const Water=preload("res://scripts/campaign/facility_clarifier.gd")
const Air=preload("res://scripts/campaign/facility_exhaust.gd")
const OCHRE=Color("ba7633")
const REEL=Color("b7bdaf")
const LACQUER=Color("563329")

static func fit(root: Node3D,materials: Dictionary):
	for job in fit_steps(root,materials): job.call()

static func fit_steps(root: Node3D,materials: Dictionary) -> Array:
	var jobs=[]
	for key in ["NightHall","Rotunda","Comparison","Sorting","Freight","FilterHouse","FanWalk"]:
		jobs.append(_build_court.bind(root,key,materials))
	return jobs

static func _build_court(root: Node3D,key: String,materials: Dictionary):
	var world=root.get_parent().get_parent()
	var game=world.game
	var section
	match key:
		"NightHall","Rotunda","Comparison": section=Hall.new()
		"FilterHouse": section=Water.new()
		"FanWalk": section=Air.new()
		_: section=new()
	section.begin(root,key,materials)
	match key:
		"NightHall": section.night_hall(world)
		"Rotunda": section.rotunda(world)
		"Comparison": section.comparison(world)
		"Sorting": section.sorting()
		"Freight": section.freight()
		"FilterHouse": section.filter_house(game)
		"FanWalk": section.fan_walk(game)
	section.finish()

# A returnable dispatch parcel, not a sealed plastic equipment tote.
func parcel(p: Vector3,size: Vector3,cover: Color):
	var h=size.y
	var center=p+Vector3.UP*h*.5
	soft(center,size,.024,cover,CLOTH)
	for side in [-1.,1.]:
		var x=side*size.x*.29
		box(center+Vector3(x,0,0),Vector3(.026,h+.009,size.z+.009),LACQUER)
		box(center+Vector3(x,0,size.z*.5+.006),Vector3(.052,.037,.012),BRASS,METAL)
	box(center,Vector3(size.x+.009,h+.008,.025),LACQUER)
	var slip=p+Vector3(0,h+.005,size.z*.22)
	box(slip,Vector3(.184,.006,.086),MILK)
	box(slip+Vector3(.05,.004,0),Vector3(.047,.004,.053),CLARET)

func delivery_lift(at: Vector3,yaw: float,cargo: bool):
	locate(at,yaw)
	# Heavy jambs, a two-speed chain, pressed chequer sill and the
	# collapsing diamond grille in front of the hoist platform.
	var accent=OCHRE if cargo else MOSS
	box(Vector3(0,1.356,.024),Vector3(3.25,2.711,.083),RUBBER)
	box(Vector3(0,.134,.375),Vector3(3.15,.268,.76),OXIDE,BRUSH)
	box(Vector3(0,.269,.378),Vector3(3.21,.035,.772),REEL,BRUSH)
	solid(Vector3(0,1.332,.389),Vector3(3.35,2.664,.79),"counter")
	for i in 12:
		box(Vector3(-1.43+i*.26,.142,.76),Vector3(.112,.21,.017),GOLD,PAINT,Basis(Vector3.BACK,-.44))
	for signum in [-1,1]:
		var s=signum*1.538
		box(Vector3(s,1.453,.325),Vector3(.213,2.88,.656),accent,SHEET)
		for dx in [-.089,.089]:
			box(Vector3(s+dx,1.35,.659),Vector3(.026,2.7,.048),ALLOY,BRUSH)
		for y in [.323,1.726,2.344]:
			box(Vector3(s,y,.671),Vector3(.184,.113,.019),RUBBER)
			for dx in [-.052,.052]:
				rod(Vector3(s+dx,y,.683),Vector3(s+dx,y,.695),.027,REEL,BRUSH,6)
		for dx in [.0,.123]: rod(Vector3(s*.87-dx*signum,.211,.493),Vector3(s*.87-dx*signum,2.75,.493),.026,INK,BRUSH)
	for i in 4:
		var z=.652 if i%2 else .627
		for j in 10:
			var x=-1.38+.276*j
			for slope in [0,1]:
				rod(Vector3(x+.276*slope,.314+i*.496,z),Vector3(x+.276*(1-slope),.81+i*.496,z),.013,REEL,BRUSH,5)
	for i in 6: box(Vector3((i-2.5)*.552,1.3,.667),Vector3(.036,2.05,.039),OXIDE,BRUSH)
	box(Vector3(0,2.597,.381),Vector3(3.426,.601,.791),accent,SHEET)
	for y in [2.32,2.87]:
		box(Vector3(0,y,.792),Vector3(3.394,.054,.067),REEL,BRUSH)
	for side in [-1.,1.]:
		for j in 5: box(Vector3(side*1.374,2.464+j*.064,.783),Vector3(.366,.026,.023),OXIDE)
	for i in 3:
		var p=Vector3((i-1)*.789,.288,.319)
		parcel(p,Vector3(.72,.423,.481),KRAFT if i else CLAY)
		if i!=1: parcel(p+Vector3(.038,.427,0),Vector3(.61,.239,.435),NAVY if cargo else MILK)
	enamel(Vector3(0,2.596,.796),2.184,.39,"货运厅" if cargo else "卷宗分拣")
	box(Vector3(0,2.97,.56),Vector3(3.491,.126,1.068),OXIDE,GLAZED)
	box(Vector3(0,2.901,.935),Vector3(2.592,.025,.12),MILK,STRIP)
	task_light(room,pose*Vector3(0,2.864,.937),3.19,.84,not cargo)

func sorting():
	delivery_lift(Vector3(-28.48,0,-23.296),0.,false)
	# Post-office pigeonholes run down the west wall opposite the roller
	# table. Leave the eastern lane entirely free for a trolley to turn.
	locate(Vector3(-31.364,0,-19.47),PI*.5)
	solid(Vector3(0,1.231,.277),Vector3(5.39,2.462,.619),"counter")
	counter(Vector3(0,0,.329),5.4,.872,.687,LACQUER)
	box(Vector3(0,1.674,.046),Vector3(5.38,1.618,.094),MOSS,SHEET)
	for j in 6:
		box(Vector3(0,.901+j*.315,.262),Vector3(5.428,.044,.472),KRAFT,WOOD)
		box(Vector3(0,.9+j*.315,.506),Vector3(5.425,.026,.019),BRASS,METAL)
	for i in 11:
		box(Vector3((i-5)*.535,1.693,.245),Vector3(.041,1.617,.467),KRAFT,WOOD)
		if i==10: break
		for j in 5:
			if (i+2*j)%5==0: continue
			var p=Vector3((i-4.5)*.535,.925+j*.315,.302)
			var h=.051+.032*((i*7+j)%5)
			box(p+Vector3.UP*h*.5,Vector3(.386,h,.359),[MILK,KRAFT,SAGE,CLAY][(i+3*j)%4])
			box(p+Vector3(.089,h*.5,.0),Vector3(.041,h+.006,.368),OXIDE)
			box(p+Vector3(-.044,h*.5+.013,.182),Vector3(.211,.015,.005),IVORY)
	# The rollers carry bundles straight out of the lift to the sort line.
	locate(Vector3(-28.425,0,-19.978),PI*.5)
	solid(Vector3(0,.45,0),Vector3(3.702,.902,1.32),"conveyor")
	for side in [-1.,1.]:
		box(Vector3(0,.802,side*.594),Vector3(3.69,.21,.109),MOSS,SHEET)
		rod(Vector3(-1.84,.936,side*.616),Vector3(1.84,.936,side*.616),.025,REEL,BRUSH)
		for x in [-1.687,0.,1.687]:
			box(Vector3(x,.416,side*.525),Vector3(.086,.799,.094),OXIDE,BRUSH)
			box(Vector3(x,.028,side*.525),Vector3(.194,.056,.218),RUBBER)
		rod(Vector3(-1.648,.318,side*.525),Vector3(1.648,.318,side*.525),.033,OXIDE,BRUSH)
	for i in 21:
		var x=-1.7+i*.17
		rod(Vector3(x,.804,-.559),Vector3(x,.804,.559),.078,REEL if i%4 else RUBBER,BRUSH,10)
	for i in 3:
		var p=Vector3(-1.187+i*1.14,.883,.076 if i%2 else -.053)
		parcel(p,Vector3(.858,.269,.603),KRAFT if i<2 else MOSS)
		if i==0: parcel(p+Vector3(0,.273,0),Vector3(.681,.148,.514),MILK)
	locate(Vector3(-25.7,0,-15.6))
	box(Vector3(0,3.017,0),Vector3(2.603,.366,.249),MOSS,SHEET)
	portal(Vector3.ZERO,2.477,0.,"卷宗分拣")
	locate(Vector3(-20.395,0,-21.992),PI*.5)
	portal(Vector3.ZERO,2.731,0.,"卷宗分拣")
	# Hand truck lanes read differently from public areas even in blackout.
	locate(Vector3(-24.3,0,-22.))
	for side in [-1,1]:
		box(Vector3(0,.004,side*.842),Vector3(7.715,.007,.055),OCHRE)
		box(Vector3(0,.004,side*.761),Vector3(7.715,.007,.019),MILK)
	files_chest(Vector3(-28.861,0,-16.101),PI,6)
	records_cart(Vector3(-21.606,0,-19.482),PI)

# The extension faces loose service corridors, not new scripted locks.
# A bolted arched soffit meets a flush wheeled threshold at each joint.
func portal(at: Vector3,width: float,yaw: float,title: String):
	var anchor=pose
	pose*=Transform3D(Basis(Vector3.UP,yaw),at)
	box(Vector3(0,2.646,0),Vector3(width+.131,.407,.303),OXIDE,GLAZED)
	box(Vector3(0,2.451,0),Vector3(width+.127,.039,.353),BRASS,METAL)
	box(Vector3(0,.006,0),Vector3(width,.012,.296),ALLOY,BRUSH)
	enamel(Vector3(0,2.655,.16),1.904,.34,title)
	for side in [-1.,1.]:
		var x=side*width*.5
		box(Vector3(x,1.263,0),Vector3(.095,2.526,.28),MOSS,SHEET)
		box(Vector3(x,.293,0),Vector3(.118,.586,.303),ALLOY,BRUSH)
		solid(Vector3(x,1.242,0),Vector3(.11,2.484,.266))
		var arch=PackedVector3Array()
		for j in 9:
			var a=j*PI/16.
			arch.append(Vector3(x-side*.391*(1.-cos(a)),2.052+.391*sin(a),.128))
		sweep(arch,.036,BRASS,METAL)
	pose=anchor

func freight():
	delivery_lift(Vector3(17.,0,11.885),PI,true)
	# Rack-and-pinion lift with a travelling block over the goods weighing
	# bay. Neither guide rail enters the live doors on the cross aisle.
	locate(Vector3(17.,0,0))
	portal(Vector3(-.8,0,-1.575),2.32,PI,"货运厅")
	for side in [-1,1]:
		box(Vector3(side*1.516,.006,6.011),Vector3(.081,.012,10.028),OCHRE)
		box(Vector3(side*1.425,.006,6.011),Vector3(.026,.012,10.028),MILK)
		# Stop the tracks short of the shutter hood and clear its enamel.
		var rail_x=side*1.375
		box(Vector3(rail_x,2.918,9.16),Vector3(.124,.245,3.10),OXIDE,BRUSH)
		for y in [2.791,3.047]: box(Vector3(rail_x,y,9.16),Vector3(.261,.039,3.10),OCHRE,SHEET)
		for z in [7.934,10.42]:
			box(Vector3(rail_x,3.069,z),Vector3(.048,.264,.131),ALLOY,BRUSH)
	# Park the entire trolley at the stores-side stop, sheaves fore and aft.
	var bridge_z=9.56
	box(Vector3(0,2.729,bridge_z),Vector3(3.68,.094,.22),MOSS,BRUSH)
	for side in [-1,1]:
		box(Vector3(side*1.803,2.687,bridge_z),Vector3(.074,.174,.278),OCHRE,SHEET)
	pose*=Transform3D(Basis(Vector3.UP,-PI*.5),Vector3(1.60,0,bridge_z))
	box(Vector3(0,2.656,0),Vector3(.952,.062,.314),MOSS,BRUSH)
	for side in [-1,1]:
		var axle=Vector3(side*.275,2.466,0)
		for z in [-.119,.119]:
			box(axle+Vector3(0,.081,z),Vector3(.094,.24,.022),MOSS,BRUSH)
		rod(axle-Vector3.BACK*.108,axle+Vector3.BACK*.108,.154,OCHRE,SHEET,16)
		rod(axle-Vector3.BACK*.144,axle+Vector3.BACK*.144,.067,ALLOY,BRUSH,12)
		rod(Vector3(side*.14,2.408,0),Vector3(side*.064,2.237,0),.014,INK)
	box(Vector3(0,2.273,0),Vector3(.241,.161,.142),OCHRE,GLAZED)
	# The hook swivels independently of the carriage, facing the approach.
	var hook=PackedVector3Array([Vector3(0,2.252,0)])
	var across=Vector3(.6,0,.8)
	for i in 10:
		var a=i*PI*.158
		hook.append(Vector3.UP*(2.083+.089*cos(a))-across*(.089*sin(a)))
	sweep(hook,.023,REEL,BRUSH)
	# Calibrated scale sunk into a side recess; chest and register sit
	# above a real flanged plinth, with more than two metres left to pass.
	locate(Vector3(18.642,0,1.55),-PI*.5)
	solid(Vector3(0,.576,.452),Vector3(2.095,1.152,1.311),"counter")
	box(Vector3(0,.116,.479),Vector3(2.086,.232,1.238),OXIDE,SHEET)
	for i in 11: box(Vector3((i-5)*.18,.249,.479),Vector3(.161,.04,1.188),REEL,BRUSH)
	for i in 2: parcel(Vector3(i-.51,.273,.632),Vector3(.856,.457,.733),KRAFT if i else CLAY)
	parcel(Vector3(.39,.738,.636),Vector3(.733,.292,.638),MOSS)
	rod(Vector3(0,.256,.052),Vector3(0,1.52,.052),.061,ALLOY,BRUSH)
	rod(Vector3(0,1.526,-.164),Vector3(0,1.526,.121),.341,MOSS,SHEET,28)
	dial(Vector3(0,1.526,.117),.321,.813)
	for z in [-.058,.059]:
		tube([Vector3(0,.261,z),Vector3(.69,.412,z),Vector3(.854,1.697,z)],.026,ALLOY,BRUSH)
	for y in [.401,1.442,2.463]: box(Vector3(0,y,-.209),Vector3(3.424,.073,.128),OCHRE,BRUSH)
