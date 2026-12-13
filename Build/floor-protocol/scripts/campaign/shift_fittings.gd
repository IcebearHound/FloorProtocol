extends "res://scripts/campaign/route_objects.gd"
## Repeated work stations and overnight quarters. All fittings are visual;
## cutouts around readers, displays and sliding doors are intentional.
static func intake(parent: Node3D):
	var hall=new()
	hall.intake_hall()
	hall.mount(parent,"IntakeJoinery",1,28)
	for east in [false,true]:
		var b=new()
		b.ward(east)
		b.mount(parent,"EastDorm" if east else "WestDorm")
		var x=7. if east else -7.
		b.task_light(parent,Vector3(x,2.85,-5.55),4.15,1.26,false)

func intake_hall():
	for side in [-1,1]:
		# Cove the public side of each opening; stop at the door leaves.
		for span in [[4.,6.06],[9.96,1.84]]:
			var x=span[0]*side
			box(Vector3(x,1.049,-1.875),Vector3(span[1],.102,.067),ENAMEL)
			box(Vector3(x,1.103,-1.863),Vector3(span[1],.017,.076),STEEL,METAL)
			box(Vector3(x,.186,-1.885),Vector3(span[1],.045,.061),JADE)
		for x in [7.018,8.987,.992]:
			box(Vector3(x*side,1.28,-1.881),Vector3(.064,2.56,.068),ENAMEL)
		for z in [1.72,5.66]:
			# Framed wall storage and supply dividers, shallow enough to
			# leave the walking lane beside each check-in desk unobstructed.
			locate(Vector3(10.905*side,1.536,z),-side*PI*.5)
			box(Vector3.ZERO,Vector3(2.4,1.058,.078),NAVY)
			for i in 4:
				var x=-.882+i*.588
				box(Vector3(x,0,.048),Vector3(.567,.995,.114),JADE if z<3 else ENAMEL)
				box(Vector3(x,.281,.112),Vector3(.201,.104,.016),IVORY)
				box(Vector3(x,.282,.122),Vector3(.137,.034,.006),ENAMEL)
				for j in 4: box(Vector3(x,-.288-.039*j,.11),Vector3(.32,.016,.024),RUBBER)
				tube([Vector3(x-.209,-.143,.103),Vector3(x-.209,-.143,.154),Vector3(x-.209,.049,.154),Vector3(x-.209,.049,.103)],.014,STEEL)
			pose=Transform3D.IDENTITY
	for i in 3:
		var at=[Vector3(-7,.955,3),Vector3(7,.955,3),Vector3(0,.955,-5)][i]
		var tint=[ENAMEL,CLAY,NAVY][i]
		locate(at)
		box(Vector3(0,-.429,.516),Vector3(1.746,.666,.076),tint)
		for y in [-.177,-.696]:
			box(Vector3(0,y,.558),Vector3(1.743,.024,.012),IVORY)
		for x in [-.788,.788]:
			box(Vector3(x,-.446,.563),Vector3(.052,.623,.03),STEEL,METAL)
		if i==1:
			for s in [Vector3(.252,.072,.021),Vector3(.072,.252,.021)]: box(Vector3(0,-.448,.574),s,PAPER)
		else:
			for j in 3: box(Vector3(0,-.364-.069*j,.571),Vector3(.439-j*.08,.023,.013),IVORY)
		# A flat inlaid waiting line, never a physical step.
		for side in [-1,1]:
			box(Vector3(side*.851,-.95,1.273),Vector3(.038,.008,.814),tint)
			box(Vector3(side*.682,-.95,1.68),Vector3(.378,.008,.038),tint)
		box(Vector3(0,-.95,1.68),Vector3(.798,.008,.038),tint)
	pose=Transform3D.IDENTITY
	for side in [-1,1]:
		box(Vector3(side*1.273,.004,3.147),Vector3(.044,.006,9.866),JADE)
		box(Vector3(side*1.341,.004,3.147),Vector3(.015,.006,9.866),IVORY)
	# Canteen rack on the far wall, not on the chapter's serving surface.
	locate(Vector3(-2.345,0,-7.909))
	for x in [-1.119,1.119]:
		box(Vector3(x,1.79,.04),Vector3(.063,1.566,.08),STEEL,METAL)
	for level in 2:
		var h=1.291+.617*level
		box(Vector3(0,h-.026,.188),Vector3(2.45,.052,.378),JADE)
		for i in 3:
			var p=Vector3(-.743+.743*i,h,.181)
			if i==level:
				for j in 4: flask(p+Vector3(.166*j-.25,0,0),JADE if level else CLAY,1.48)
			else: crate(p,[ENAMEL,IVORY,NAVY,CLAY][i])

func ward(east: bool):
	var tint=ENAMEL if east else Color("52758a")
	var center=7.31 if east else -7.31
	locate(Vector3(center,0,-7.9))
	box(Vector3(0,1.333,.038),Vector3(6.384,.237,.092),tint)
	for y in [1.205,1.457]:
		box(Vector3(0,y,.086),Vector3(6.37,.022,.026),STEEL,METAL)
	for x in ([6.,8.6] if east else [-8.,-5.4]):
		locate(Vector3(x,1.326,-7.807))
		box(Vector3.ZERO,Vector3(.635,.174,.066),IVORY)
		for j in 3:
			var p=Vector3(-.236+.105*j,0,.034)
			rod(p,p+Vector3.BACK*.009,.039,NAVY,PAINT)
			for k in [-1,1]: box(p+Vector3(.011*k,0,.01),Vector3(.006,.023,.003),IVORY)
		rod(Vector3(.209,0,.026),Vector3(.209,0,.085),.03,CLAY,PAINT)
		# Twin reading shades with a protected strip below the enamel lip.
		for y in [0.,.046]:
			box(Vector3(0,.713+y,.077),Vector3(.853,.051,.292 if y else .232),tint if y else IVORY)
		box(Vector3(0,.68,.099),Vector3(.726,.022,.168),PAPER)
		for z in [-6.9,-4.7]:
			locate(Vector3(x,0,z))
			soft(Vector3(0,.15,.487),Vector3(.854,.193,.79),.044,tint)
			box(Vector3(0,.15,.884),Vector3(.206,.084,.016),IVORY)
			rod(Vector3(-.126,.165,.902),Vector3(.126,.165,.902),.016,STEEL)
	# Privacy tracks run down the side of the bunks. Gather the curtains at
	# the back, never across a bed reach volume or through the entry door.
	for x in ([4.39,7.296,10.44] if east else [-10.44,-6.704,-4.394]):
		locate(Vector3(x,0,-7.82))
		box(Vector3(0,2.858,2.228),Vector3(.054,.054,4.5),STEEL,METAL)
		for z in [.24,2.19,4.321]: rod(Vector3(0,2.85,z),Vector3(0,3.201,z),.014,STEEL)
		for j in 14:
			var k=1 if j%2 else -1
			var at=Vector3(0,1.685,.046+j*.091)
			var rot=Basis(Vector3.UP,.832*k)
			box(at,Vector3(.014,2.105,.14),JADE if east else Color("99b3c1"),CLOTH,rot)
			for y in [-.902,.86]:
				box(at+Vector3.UP*y,Vector3(.018,.067,.14),IVORY,CLOTH,rot)
			rod(at+Vector3.UP*1.04,at+Vector3.UP*1.17,.009,STEEL)

static func facility(parent: Node3D):
	for zone in ["Reception","Security","Stores","Elevator","Relays","Stacks"]:
		var b=new()
		match zone:
			"Reception": b.reception()
			"Security": b.security()
			"Stores": b.stores()
			"Elevator": b.elevator()
			"Relays": b.relays()
			"Stacks": b.stacks()
		b.mount(parent,"Shift"+zone,1,32. if zone=="Relays" else 20.)

func reception():
	locate(Vector3(-4,1.37,6))
	# Wide uninterrupted clearance directly in front of the clerk.
	for side in [-1,1]:
		var x=side*2.376
		box(Vector3(x,.007,0),Vector3(1.122,.014,.75),ENAMEL,CLOTH)
		for dx in [-.477,.477]:
			box(Vector3(x+dx,.015,0),Vector3(.009,.003,.717),KRAFT)
	clipboard(Vector3(2.32,.015,.07),-.12)
	stamp(Vector3(1.999,.015,.073))
	files(Vector3(-2.756,.015,-.106),7,2)
	book(Vector3(-2.032,.015,.048),CLAY,-.154,1.25)
	mug(Vector3(2.749,.015,-.113),IVORY)
	# Raised, service-bell profile at the front edge.
	var p=Vector3(.249,0,.351)
	turn(p,[Vector2(.115,0),Vector2(.115,.026),Vector2(.092,.04),Vector2(0,.04)],RUBBER)
	turn(p,[Vector2(.099,.047),Vector2(.096,.085),Vector2(.077,.116),Vector2(.042,.134),Vector2(0,.135)],BRASS,METAL)
	rod(p+Vector3.UP*.13,p+Vector3.UP*.163,.009,STEEL)
	rod(p+Vector3.UP*.163,p+Vector3.UP*.173,.036,BRASS)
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

func stores():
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
		for h in [.432,1.173,1.914]:
			box(Vector3(0,h,.346),Vector3(2.172,.047,.025),SAFFRON)
			for x in [-.654,0,.654]:
				box(Vector3(x,h,.361),Vector3(.269,.074,.015),IVORY)
				for k in 6: box(Vector3(x-.097+.024*k,h,.371),Vector3(.011,.047,.008),RUBBER)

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

func stacks():
	# Keep the north half free for the original books on every shelf.
	for row in [[-22,-16],[-22,-11],[-22,-53],[-18,-49],[-14,-53]]:
		locate(Vector3(row[0],0,row[1]),PI/2)
		files(Vector3(-.802,1.129,0),7,absi(row[1])%4)
		crate(Vector3(-.449,.422,0),NAVY)
		for h in [.394,1.103,1.809]:
			box(Vector3(-.355,h,.336),Vector3(.251,.089,.02),IVORY)
			box(Vector3(-.355,h,.349),Vector3(.196,.023,.007),CLAY)
