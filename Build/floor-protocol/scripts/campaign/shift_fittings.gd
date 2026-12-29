extends "res://scripts/campaign/route_objects.gd"
## Repeated work stations and overnight quarters. All fittings are visual;
## cutouts around readers, displays and sliding doors are intentional.
const Press=preload("res://scripts/campaign/safe07_print.gd")

static func intake(parent: Node3D):
	var hall=new()
	hall.intake_hall()
	hall.mount(parent,"IntakeJoinery",1,28)
	counter_medallions(parent)
	for east in [false,true]:
		var b=new()
		b.ward(east)
		b.mount(parent,"EastDorm" if east else "WestDorm")
		var x=7. if east else -7.
		b.task_light(parent,Vector3(x,2.85,-5.55),4.15,1.26,false)

static func counter_medallions(parent: Node3D):
	for i in 3:
		var desk=[Vector3(-7,.507,3),Vector3(7,.507,3),Vector3(0,.507,-5)][i]
		var icon=Rect2i(225,Press.COUNTERS[i]+11,239,135)
		Press.face(parent,desk+Vector3.BACK*.583,Vector2(.396,.226),"counters",icon)

func intake_hall():
	for side in [-1,1]:
		# Cove the public side of each opening; stop at the door leaves.
		for span in [[5.52,3.01],[11.12,4.18]]:
			var x=span[0]*side
			box(Vector3(x,1.049,-1.875),Vector3(span[1],.102,.067),ENAMEL)
			box(Vector3(x,1.103,-1.863),Vector3(span[1],.017,.076),STEEL,METAL)
			box(Vector3(x,.186,-1.885),Vector3(span[1],.045,.061),JADE)
		for x in [7.018,8.987]:
			box(Vector3(x*side,1.28,-1.881),Vector3(.064,2.56,.068),ENAMEL)
	for i in 3:
		var at=[Vector3(-7,.955,3),Vector3(7,.955,3),Vector3(0,.955,-5)][i]
		var tint=[ENAMEL,CLAY,NAVY][i]
		locate(at)
		box(Vector3(0,-.429,.516),Vector3(1.746,.666,.076),tint)
		for y in [-.177,-.696]:
			box(Vector3(0,y,.558),Vector3(1.743,.024,.012),IVORY)
		for x in [-.788,.788]:
			box(Vector3(x,-.446,.563),Vector3(.052,.623,.03),STEEL,METAL)
		soft(Vector3(0,-.448,.569),Vector3(.428,.256,.022),.017,BRASS,METAL)
		# A flat inlaid waiting line, never a physical step.
		for side in [-1,1]:
			box(Vector3(side*.851,-.95,1.273),Vector3(.038,.008,.814),tint)
			box(Vector3(side*.682,-.95,1.68),Vector3(.378,.008,.038),tint)
		box(Vector3(0,-.95,1.68),Vector3(.798,.008,.038),tint)
	pose=Transform3D.IDENTITY
	for side in [-1,1]:
		box(Vector3(side*1.273,.004,2.49),Vector3(.044,.006,8.61),JADE)
		box(Vector3(side*1.341,.004,2.49),Vector3(.015,.006,8.61),IVORY)
	# Canteen rack on the far wall, not on the chapter's serving surface.
	locate(Vector3(-2.254,0,-7.909))
	for x in [-1.065,1.065]:
		box(Vector3(x,1.79,.04),Vector3(.063,1.566,.08),STEEL,METAL)
	for level in 2:
		var h=1.291+.617*level
		box(Vector3(0,h-.026,.188),Vector3(2.322,.052,.378),JADE)
		for i in 3:
			var p=Vector3(-.743+.743*i,h,.181)
			if i==level:
				for j in 4: flask(p+Vector3(.166*j-.25,0,0),JADE if level else CLAY,1.48)
			else: crate(p,[ENAMEL,IVORY,NAVY,CLAY][i])

func ward(east: bool):
	var tint=ENAMEL if east else Color("52758a")
	var center=7.31 if east else -7.31
	locate(Vector3(center,0,-9.9))
	box(Vector3(0,1.333,.038),Vector3(6.384,.237,.092),tint)
	for y in [1.205,1.457]:
		box(Vector3(0,y,.086),Vector3(6.37,.022,.026),STEEL,METAL)
	for x in ([6.,8.6] if east else [-8.,-5.4]):
		locate(Vector3(x,1.326,-9.807))
		box(Vector3.ZERO,Vector3(.635,.174,.066),IVORY)
		for j in 3:
			var p=Vector3(-.236+.105*j,0,.034)
			rod(p,p+Vector3.BACK*.009,.039,NAVY,PAINT)
			for k in [-1,1]: box(p+Vector3(.011*k,0,.01),Vector3(.006,.023,.003),IVORY)
		rod(Vector3(.209,0,.026),Vector3(.209,0,.085),.03,CLAY,PAINT)
		# Twin reading shades with a protected strip below the enamel lip.
		for y in [0.,.046]:
			box(Vector3(0,.713+y,.077),Vector3(.853,.051,.292 if y else .232),tint if y else IVORY)
	# Privacy tracks run down the side of the bunks. Gather the curtains at
	# the back, never across a bed reach volume or through the entry door.
	for x in ([4.39,7.296,10.44] if east else [-10.44,-6.704,-3.854]):
		locate(Vector3(x,0,-9.82))
		box(Vector3(0,2.858,3.21),Vector3(.054,.054,6.42),STEEL,METAL)
		for z in [.24,2.19,4.321,6.29]: rod(Vector3(0,2.85,z),Vector3(0,3.201,z),.014,STEEL)
		for j in 7:
			var k=1 if j%2 else -1
			var at=Vector3(0,1.685,.046+j*.091)
			var rot=Basis(Vector3.UP,.832*k)
			box(at,Vector3(.014,2.105,.14),JADE if east else Color("99b3c1"),CLOTH,rot)
			for y in [-.902,.86]:
				box(at+Vector3.UP*y,Vector3(.018,.067,.14),IVORY,CLOTH,rot)
			rod(at+Vector3.UP*1.04,at+Vector3.UP*1.17,.009,STEEL)

static func facility(parent: Node3D):
	preload("res://scripts/campaign/induction_meter.gd").security_desk(parent.get_node_or_null("Areas/security/Props/exploration_EMF_Detector"))
	for zone in ["Reception","Security","Stores","Elevator","Relays","Stacks"]:
		var b=new()
		match zone:
			"Reception": b.reception(parent)
			"Security": b.security()
			"Stores": b.stores(parent)
			"Elevator": b.elevator()
			"Relays": b.relays()
			"Stacks": b.stacks(parent)
		b.mount(parent,"Shift"+zone,1,32. if zone=="Relays" else 20.)

func reception(parent: Node3D):
	locate(Vector3(-4,1.37,6))
	# Wide uninterrupted clearance directly in front of the clerk.
	for side in [-1,1]:
		var x=side*2.376
		box(Vector3(x,.007,0),Vector3(1.122,.014,.75),ENAMEL,CLOTH)
		for dx in [-.477,.477]:
			box(Vector3(x+dx,.015,0),Vector3(.009,.003,.717),KRAFT)
	var board=preload("res://scripts/campaign/safe07_joinery.gd").new()
	board.begin(parent,"RegisterLog",{})
	board.pose=pose
	board.day_sheet(Vector3(2.32,.015,.07),-.12,0)
	board.finish()
	stamp(Vector3(1.999,.015,.073))
	files(Vector3(-2.756,.015,-.106),7,2)
	book(Vector3(-2.032,.015,.048),CLAY,-.154,1.25)
	mug(Vector3(2.749,.015,-.113),IVORY)
	for y in [-.183,-1.27]:
		box(Vector3(0,y,.444),Vector3(5.996,.049,.043),BRASS,METAL)
	for i in 9:
		if i in [3,4,5]: continue
		box(Vector3((i-4)*.711,-.715,.436),Vector3(.034,1.041,.031),KRAFT,WOOD)

func security():
	locate(Vector3(9,.88,2.5))
	soft(Vector3(0,.028,.416),Vector3(.773,.056,.229),.027,RUBBER)
	for j in 4:
		for i in 14:
			if j==3 and i in range(4,10): continue
			box(Vector3((i-6.5)*.052,.064,.34+j*.051),Vector3(.045,.022,.04),CLAY if i==13 else STEEL)
	box(Vector3(0,.064,.493),Vector3(.307,.022,.04),STEEL)
	soft(Vector3(.609,.038,.434),Vector3(.127,.077,.178),.053,NAVY,PAINT,Basis.IDENTITY,.032)
	tube([Vector3(.609,.037,.36),Vector3(.72,.016,.315),Vector3(.775,.018,.204),Vector3(.721,.021,-.055),Vector3(.683,.058,-.19)],.009,RUBBER,PAINT)
	for side in [-1,1]:
		for j in 11: box(Vector3(.653*side,.382+j*.038,.23),Vector3(.055,.009,.016),INK)
	mug(Vector3(-.817,0,.043),KRAFT)
	locate(Vector3(13,0,6.6),PI)
	files(Vector3(-.873,1.129,0),6,3)
	crate(Vector3(.471,.422,0),JADE)

func stores(parent: Node3D):
	for i in 2:
		locate(Vector3(24,0,1+3*i),-PI/2)
		for j in 3:
			for h in [.444,1.189]:
				if j==1 and i==0: continue
				var at=Vector3((j-1)*.65,h,0)
				if j==i and h>1:
					tray(at,.552,.366,ENAMEL)
					for k in 3: flask(at+Vector3(.158*(k-1),.018,0),IVORY,1.26)
				else: crate(at,[ENAMEL,CLAY,NAVY][(i+j)%3])
		crate(Vector3(-.6+i*.61,1.933,0),KRAFT)
		var cell=0
		for h in [1.914,1.173,.432]:
			box(Vector3(0,h,.346),Vector3(2.172,.047,.025),SAFFRON)
			for x in [-.654,0,.654]:
				box(Vector3(x,h,.361),Vector3(.135,.074,.015),RUBBER)
				Press.number(parent,pose*Vector3(x,h,.371),Vector2(.125,.068),cell,pose.basis)
				cell+=1

func elevator():
	locate(Vector3(0,0,19.8),PI)
	box(Vector3(0,2.717,.051),Vector3(3.096,.184,.233),STEEL,METAL)
	for side in [-1,1]:
		var x=side*1.458
		box(Vector3(x,1.35,.031),Vector3(.116,2.7,.17),STEEL,METAL)
		box(Vector3(x,1.35,.124),Vector3(.037,2.7,.023),NAVY)
		box(Vector3(x,.194,.14),Vector3(.113,.387,.036),BRASS,METAL)
	for i in 4:
		box(Vector3(0,.011,.138+i*.058),Vector3(2.811,.022,.044),STEEL,METAL)

func relays():
	for at in [Vector3(-9,1.4,-37.39),Vector3(23,1.4,-45.39),Vector3(12,1.4,-59.39),Vector3(24.35,1.4,-16)]:
		var power=at.x>24
		var half=.55 if power else .65
		locate(at,-PI*.5 if power else 0.)
		var tint=CLAY if power else ENAMEL
		# Retain every live indicator, lever and its existing reader aperture.
		for side in [-1,1]:
			var x=side*(half-.038)
			box(Vector3(x,0,.015),Vector3(.061,1.386,.043),STEEL,METAL)
			for y in [-.61,-.324,.324,.61]:
				rod(Vector3(x,y,.032),Vector3(x,y,.059),.023,BRASS,METAL,6)
			conduit(Vector3(x*.718,-1.4,-.139),Vector3(x*.718,-.582,-.139),.055,tint)
			conduit(Vector3(x*.693,.684,-.139),Vector3(x*.693,1.8,-.139),.048,tint)
		for j in 9: box(Vector3(-.304+.076*j,-.561,.01),Vector3(.046,.095,.017),INK)
		for x in [-.243,.243]:
			var at_dial=Vector3(x*1.46,.623,.018)
			rod(at_dial-Vector3.BACK*.036,at_dial,.096,tint,PAINT,18)
			dial(at_dial,.089,-.793 if x<0 else .91)

func stacks(parent: Node3D):
	# Keep the north half free for the original books on every shelf.
	for row in [[-22,-16],[-22,-11],[-22,-53],[-18,-49],[-14,-53]]:
		locate(Vector3(row[0],0,row[1]),PI/2)
		files(Vector3(-.802,1.129,0),7,absi(row[1])%4)
		crate(Vector3(-.449,.422,0),NAVY)
		var section=0
		for h in [1.809,1.103,.394]:
			box(Vector3(-.355,h,.336),Vector3(.192,.089,.02),RUBBER)
			Press.number(parent,pose*Vector3(-.355,h,.349),Vector2(.184,.082),12+section if row[1]>-20 else 20+section,pose.basis)
			section+=1
