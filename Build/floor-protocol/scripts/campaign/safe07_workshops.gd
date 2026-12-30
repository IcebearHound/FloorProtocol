extends "res://scripts/campaign/safe07_joinery.gd"
## Distribution, instrument and records rooms use the same folded
## uprights, brass numbering and work lights as the public bays.

func fabricate(key: String):
	match key:
		"Switchroom": switchroom()
		"Stores": stores()
		"Archive": archive()
		"Pump": pump()
		"Infirmary": infirmary()

func switchroom():
	# The middle cell surrounds the live, removable circuit breaker.
	# No bar crosses its inspection camera or the two cartridge sockets.
	locate(Vector3(24.5,0,-16),-PI*.5)
	solid(Vector3(0,1.192,-.256),Vector3(3.807,2.384,.791))
	box(Vector3(0,.096,-.217),Vector3(3.846,.192,.903),RUBBER,BRUSH)
	box(Vector3(0,1.301,-.274),Vector3(3.72,2.269,.668),OXIDE,GLAZED)
	box(Vector3(0,2.348,-.229),Vector3(3.854,.132,.862),ALLOY,BRUSH)
	box(Vector3(0,.406,.081),Vector3(1.219,.527,.214),MOSS,SHEET)
	for i in 15:
		box(Vector3((i-7)*.069,.394,.196),Vector3(.034,.344,.012),RUBBER)
	box(Vector3(0,2.181,.063),Vector3(1.206,.174,.163),ALLOY,BRUSH)
	for x in [-1.873,-.631,.631,1.873]:
		box(Vector3(x,1.237,.087),Vector3(.065,2.127,.246),ALLOY,BRUSH)
		box(Vector3(x,1.236,.215),Vector3(.023,2.123,.015),OXIDE,GLAZED)
	for s in [-1,1]:
		var x=1.248*s
		box(Vector3(x,1.244,.111),Vector3(1.147,2.071,.151),SAGE,SHEET)
		box(Vector3(x,.922,.191),Vector3(1.051,.915,.021),OXIDE,GLAZED)
		for k in 9:
			box(Vector3(x,.703+k*.061,.214),Vector3(.785,.038,.041),SAGE,BRUSH,Basis(Vector3.RIGHT,-.34))
		# The incident controller drives the needles, including post-repair.
		for dx in [-.235,.235]: dial(Vector3(x+dx,1.769,.186),.187,0.,false)
		plaque(Vector3(x,2.105,.187),1.051,"1进线" if s<0 else "3母联",.185)
		var base=Vector3(x+s*.433,1.177,.213)
		for y in [0.,.361]:
			rod(base+Vector3.UP*y,base+Vector3.UP*y+Vector3.BACK*.084,.023,ALLOY,BRUSH)
		rod(base+Vector3.BACK*.084,base+Vector3(.0,.361,.084),.025,ALLOY,BRUSH)
		conduit(Vector3(x,2.41,-.279),Vector3(x,2.971,-.279),.078,CLARET)
		conduit(Vector3(x,2.971,-.279),Vector3(x,2.971,-2.413),.078,CLARET)
	# The outgoing bus actually connects the set to the back of the room.
	box(Vector3(0,2.91,-.397),Vector3(3.051,.218,.507),NAVY,BRUSH)
	box(Vector3(0,2.91,-.135),Vector3(3.059,.057,.026),GOLD)
	box_light(Vector3(0,2.747,.393),3.577)
	task_light(room,Vector3(23.842,2.641,-16),3.7,1.2,false)
	box(Vector3(0,.009,.996),Vector3(3.942,.018,1.494),RUBBER)
	for i in 22:
		box(Vector3(-1.839+i*.174,.019,1.648),Vector3(.101,.005,.181),GOLD,PAINT,Basis(Vector3.UP,.457))
	# Recesses and track under the original three generator sets.
	locate(Vector3(17,0,-18.6))
	for x in [-3.,0.,3.]:
		box(Vector3(x,.037,0),Vector3(2.457,.074,1.68),OXIDE,BRUSH)
		for end in [-1,1]:
			box(Vector3(x+1.228*end,.122,.34),Vector3(.062,.245,.972),ALLOY,BRUSH)
			conduit(Vector3(x+end*.433,.5,-.466),Vector3(x+end*.433,.5,-2.296),.086,NAVY if end==1 else MOSS)
	# Sleeved risers flank the flush controller. Both runs enter the
	# wall chases rather than stopping in mid-air behind the old box.
	locate(Vector3(12,0,-20.91))
	for side in [-1,1]:
		var x=.523*side
		conduit(Vector3(x,0,.053),Vector3(x,3.2,.053),.073,COBALT)
		for y in [.75,2.05]:
			box(Vector3(x,y,.036),Vector3(.218,.085,.135),ALLOY,BRUSH)
	box(Vector3(0,.161,.057),Vector3(1.31,.322,.254),OXIDE,GLAZED)
	solid(Vector3(0,.161,.057),Vector3(1.31,.322,.254),"counter")

func stores():
	# Locker and tool wall behind the low numbered return case. There
	# are clear paths on both sides, including the approach from security.
	locate(Vector3(21,0,3.64),-PI*.5)
	counter(Vector3.ZERO,3.421,.793,.841,NAVY)
	solid(Vector3(0,.397,0),Vector3(3.421,.794,.841),"counter")
	box(Vector3(0,1.419,-.033),Vector3(3.367,1.283,.185),OXIDE,BRUSH)
	solid(Vector3(0,1.416,-.033),Vector3(3.367,1.282,.185))
	for j in 5:
		var x=(j-2)*.659
		for side in [-1,1]:
			var p=Vector3(x,1.426,.086*side)
			box(p,Vector3(.633,1.197,.07),MOSS if j%3 else SAGE,SHEET)
			for k in 5: box(p+Vector3(0,.441-k*.045,.04*side),Vector3(.385,.018,.023),OXIDE)
			box(p+Vector3(.207*side,-.039,.048*side),Vector3(.087,.224,.051),ALLOY,BRUSH)
			box(p+Vector3(0,.105,.049*side),Vector3(.183,.129,.02),MILK)
			token(Vector3(x,1.531,.149*side),.18,.105,21+j,0. if side>0 else PI)
	box_light(Vector3(0,2.647,.38),3.291)
	task_light(room,Vector3(20.53,2.545,4.381),3.618,1.05,false)
	locate(Vector3(21.777,0,9.511),PI)
	box(Vector3(0,1.664,0),Vector3(1.591,1.448,.102),MOSS,GLAZED)
	for side in [-1,1]:
		box(Vector3(side*.747,1.66,-.074),Vector3(.058,1.428,.093),OXIDE,BRUSH)
		for level in [1.233,2.143]:
			box(Vector3(side*.747,level,-.235),Vector3(.053,.072,.349),ALLOY,BRUSH)
	for i in 7:
		var x=(i-3)*.19
		rod(Vector3(x,1.443,.131),Vector3(x,2.121,.131),.02,ALLOY,BRUSH)
		box(Vector3(x,1.428,.133),Vector3(.082,.222,.073),CLAY if i%2 else OXIDE,GLAZED)
		for y in [1.61,2.058]: box(Vector3(x,y,.092),Vector3(.084,.036,.173),ALLOY,BRUSH)
	plaque(Vector3(0,2.33,.038),1.334,"备件领用",.205)

func archive():
	# Two working surfaces with a return. The aisle at z=-8 remains
	# open for the desk chair and for the independent archive objective.
	locate(Vector3(-17,0,-6.5))
	for side in [-1,1]:
		var x=1.546*side
		counter(Vector3(x,0,0),1.249,.821,1.083,Color("775643"))
		solid(Vector3(x,.411,0),Vector3(1.249,.822,1.083),"counter")
		box(Vector3(x,1.386,-.462),Vector3(1.247,1.172,.119),OXIDE,SHEET)
		solid(Vector3(x,1.371,-.462),Vector3(1.247,1.134,.119),"")
		for j in 3:
			var base=Vector3(x,.829+j*.367,-.189)
			box(base,Vector3(1.262,.041,.44),KRAFT,WOOD)
			if side<0:
				files(base+Vector3(-.507,.021,.01),[11,14,9][j],j)
			else:
				for dx in [-.297,.297]: crate(base+Vector3(dx,.022,0),KRAFT if j!=1 else NAVY)
		for edge in [-.614,.614]: box(Vector3(x+edge,1.386,-.219),Vector3(.053,1.134,.499),OXIDE)
		box(Vector3(x,1.959,-.219),Vector3(1.294,.059,.557),KRAFT,WOOD)
	# Enclose the adjacent, previously loose document sealing table.
	locate(Vector3(-17.5,0,-10))
	counter(Vector3(-1.489,0,0),1.033,.887,1.188,SAGE)
	solid(Vector3(-1.489,.443,0),Vector3(1.033,.886,1.188),"counter")
	files(Vector3(-1.831,.889,-.241),9,2)
	tray(Vector3(-1.487,.891,.289),.801,.372,OXIDE)
	box(Vector3(0,.443,-.434),Vector3(1.619,.772,.162),MOSS,SHEET)
	stamp(Vector3(.515,.891,.044))
	box_light(Vector3(-.404,2.744,-.042),2.72)
	task_light(room,Vector3(-17.83,2.617,-10),3.67,1.17)
	locate(Vector3(-16.954,0,-6.756))
	box_light(Vector3(0,2.793,0),3.657)
	plaque(Vector3(0,2.529,.046),2.014,"转运档案",.26)
	for x in [-.879,.879]:
		rod(Vector3(x,2.684,.046),Vector3(x,2.786,.046),.021,ALLOY,BRUSH)
	task_light(room,Vector3(-16.551,2.65,-6.012),3.49,.92)

func pump():
	# The maintenance phone is part of a weatherproof ladder call point.
	locate(Vector3(9.,0,-58.839))
	solid(Vector3(0,1.201,-.134),Vector3(.91,2.402,.532))
	box(Vector3(0,1.201,-.134),Vector3(.81,2.402,.482),OXIDE,BRUSH)
	box(Vector3(0,.429,.109),Vector3(.824,.859,.074),MOSS,SHEET)
	for s in [-1,1]:
		var x=.431*s
		box(Vector3(x,1.184,-.108),Vector3(.091,2.369,.58),ALLOY,BRUSH)
		box(Vector3(x,1.357,.244),Vector3(.065,1.017,.129),GOLD)
		conduit(Vector3(x*.662,2.269,0),Vector3(x*.662,3.697,0),.051,COBALT)
	box(Vector3(0,2.125,.199),Vector3(1.106,.089,.819),SAGE,BRUSH)
	box(Vector3(0,2.064,.396),Vector3(.653,.027,.125),MILK,STRIP)
	plaque(Vector3(0,1.884,.181),.801,"R维护",.175)
	tube([Vector3(-.094,1.184,.367),Vector3(-.092,.679,.355),Vector3(-.192,.55,.325),Vector3(-.314,.646,.234),Vector3(-.308,1.183,.133)],.014,INK,PAINT)
	task_light(room,Vector3(9.,1.972,-58.213),2.543,.732)
	locate(Vector3(5.391,0,-59.613))
	for x in [-.413,.413]:
		conduit(Vector3(x,.164,0),Vector3(x,3.112,0),.042,ALLOY)
		for y in [.477,1.816,2.982]: rod(Vector3(x,y,0),Vector3(x,y,-.314),.034,ALLOY,BRUSH)
	for i in 10:
		rod(Vector3(-.421,.293+.285*i,0),Vector3(.421,.293+.285*i,0),.034,GOLD,BRUSH)
	box(Vector3(0,3.118,.192),Vector3(1.253,.105,1.079),OXIDE,BRUSH)
	solid(Vector3(0,1.592,-.073),Vector3(1.018,3.184,.263))

func infirmary():
	# Wash-up drawers and sanitary splash returns below the live packs.
	locate(Vector3(10.743,0,-35.54))
	counter(Vector3.ZERO,2.55,.628,.742,SAGE)
	solid(Vector3(0,.314,0),Vector3(2.55,.628,.742),"counter")
	box(Vector3(.698,1.451,-.247),Vector3(1.062,1.65,.25),SAGE,SHEET)
	for j in 3:
		var y=.652+j*.436
		box(Vector3(.698,y,.052),Vector3(1.044,.041,.354),ALLOY,BRUSH)
		for i in 4:
			flask(Vector3(.343+.224*i,y+.021,.079),[MOSS,IVORY,CLAY,KRAFT][(j+i)%4],1.425,i==0)
	box_light(Vector3(.004,2.658,.188),2.431)
	task_light(room,Vector3(10.729,2.553,-35.246),3.521,1.213,false)
