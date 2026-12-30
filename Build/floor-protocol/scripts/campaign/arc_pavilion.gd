extends "res://scripts/campaign/arc_fit.gd"
## The disused southeast station plaza is already paved at y=0. The hall
## stays east of the x=73.5 alley and behind the former stair approach.
const Fit=preload("res://scripts/campaign/arc_fit.gd")
const Catalog=preload("res://scripts/campaign/arc_catalog.gd")
const FRONT=7.12
const SLIDE=1.62
const BAYS=[-4.25,2.86,6.25,9.65]
const DELIVERY=14.

func build(hall: Node3D,power: Light3D,glass: ShaderMaterial,stairs: bool):
	var shell=fixed(hall,"Envelope")
	# A shallow polished floor with cut joints and a flush threshold.
	box(Vector3(0,.009,0),Vector3(21.7,.031,14.34),Color("cfd1cf"),STONE)
	block(shell,Vector3(0,-.038,0),Vector3(21.72,.124,14.34))
	for i in range(-7,8):
		box(Vector3(i*1.44,.025,0),Vector3(.007,.001,14.25),MINK)
	for i in range(-4,5):
		box(Vector3(0,.025,i*1.44),Vector3(21.61,.001,.007),MINK)
	for s in [-1,1]:
		var side=Vector3(s*10.8,2.27,0)
		var size=Vector3(.2,4.54,14.4)
		box(side,size,ASH,STONE); block(shell,side,size)
		box(Vector3(s*10.674,.131,0),Vector3(.056,.21,14.14),GRAPHITE)
		box(Vector3(s*10.67,4.28,0),Vector3(.13,.36,14.14),EVERGREEN)
		box(Vector3(s*10.66,4.09,0),Vector3(.135,.036,14.11),FOG,OPAL)
		box(Vector3(s*10.095,2.28,7.133),Vector3(1.5,4.56,.46),GRAPHITE)
		block(shell,Vector3(s*10.095,2.28,7.13),Vector3(1.5,4.56,.46))
		for i in 15:
			box(Vector3(s*(9.42+.097*i),2.255,7.4),Vector3(.046,4.51,.195),WALNUT,WOOD)
		box(Vector3(s*9.36,2.23,7.404),Vector3(.024,4.46,.178),FOG,OPAL)
		# Laminated low-iron sheets behind a dark thermal-break frame.
		sheet(hall,"CurtainEast" if s<0 else "CurtainWest",Vector3(s*5.54,2.27,FRONT),Vector2(7.8,4.46),glass,0.,92.)
		block(shell,Vector3(s*5.54,2.27,FRONT),Vector3(7.76,4.54,.116))
		for x in [1.68,4.24,6.8,9.36]:
			box(Vector3(s*x,2.26,FRONT),Vector3(.077,4.52,.166),GRAPHITE,METAL)
			box(Vector3(s*x,2.26,FRONT+.086),Vector3(.022,4.52,.012),CHAMPAGNE,METAL)
		for y in [.086,3.42,4.423]:
			box(Vector3(s*5.52,y,FRONT),Vector3(7.68,.113,.162),GRAPHITE,METAL)
		# Two narrow safety bands, interrupted at the mullions.
		for x in [2.96,5.52,8.08]:
			for y in [.978,1.013]:
				box(Vector3(s*x,y,FRONT),Vector3(2.41,.012,.011),ASH)
		# Vertical acoustic baffles and a narrow perimeter cove.
		if s<0 and stairs: continue
		for i in 16:
			box(Vector3(s*(8.17+.151*i),4.38,.08),Vector3(.064,.22,13.94),WALNUT,WOOD)
		box(Vector3(s*8.018,4.402,.15),Vector3(.074,.081,13.92),FOG,OPAL)
	box(Vector3(0,2.25,-7.1),Vector3(21.58,4.5,.2),EVERGREEN)
	block(shell,Vector3(0,2.25,-7.1),Vector3(21.58,4.5,.2))
	if not stairs:
		box(Vector3(0,4.6,-.02),Vector3(21.85,.24,14.48),FOG)
		block(shell,Vector3(0,4.89,0),Vector3(21.85,.82,14.42))
	# A long floating return, fine brass reveals and round end caps.
	var centre=7.655 if stairs else .54
	var depth=1.65 if stairs else 15.88
	soft(Vector3(0,5.055,centre),Vector3(22.32,1.15,depth),.52,EVERGREEN,GLAZE,Basis.IDENTITY,.045)
	soft(Vector3(0,5.564,centre),Vector3(22.37,.079,depth+.05),.54,CHAMPAGNE,METAL)
	soft(Vector3(0,4.494,centre),Vector3(22.38,.065,depth+.06),.54,GRAPHITE,METAL)
	soft(Vector3(0,4.453,7.81),Vector3(21.6,.085,1.19),.39,WALNUT,WOOD)
	box(Vector3(0,4.394,8.253),Vector3(20.83,.042,.049),FOG,OPAL)
	for x in [-8.2,-5.39,-2.68,0.,2.68,5.39,8.2]:
		rod(Vector3(x,4.38,7.742),Vector3(x,4.429,7.742),.105,FOG,OPAL,20)
	for x in [-6.8,0.,6.8]:
		downlight(hall,"Canopy",Vector3(x,4.335,8.139),3.2,7.,53.,Color("ffedcf"))
	plaque(hall,"Entrance",Vector3(0,5.031,8.53),7.09,112.)
	sheet(hall,"Transom",Vector3(0,3.965,FRONT),Vector2(3.29,.98),glass)
	block(shell,Vector3(0,3.95,FRONT),Vector3(3.3,1.06,.12))
	box(Vector3(0,3.375,FRONT),Vector3(3.44,.24,.35),EVERGREEN)
	box(Vector3(0,3.253,FRONT),Vector3(3.37,.02,.076),FOG,OPAL)
	box(Vector3(0,3.364,FRONT+.18),Vector3(.3,.08,.043),GRAPHITE)
	box(Vector3(.09,3.365,FRONT+.206),Vector3(.037,.019,.008),FOG,OPAL)
	soft(Vector3(0,.029,6.016),Vector3(3.465,.009,1.75),.1,EVERGREEN,CLOTH)
	for i in [-1,1]:
		box(Vector3(i*1.48,.035,6.016),Vector3(.018,.003,1.55),CHAMPAGNE,METAL)
		box(Vector3(0,.035,6.016+i*.777),Vector3(2.977,.003,.018),CHAMPAGNE,METAL)
		leaf(hall,power,glass,i)
	var mat=plaque(hall,"Maison",Vector3(0,.04,6.016),2.472,14.)
	mat.rotation.x=-PI/2
	finish_group(hall,"Arcade",power,119.)

static func leaf(hall: Node3D,power: Light3D,glass: ShaderMaterial,side: int):
	var slide=fixed(hall,"WestDoor" if side==1 else "EastDoor")
	slide.set_meta("gameplay_dynamic",true)
	slide.position=Vector3(side*SLIDE*.5,0,FRONT-.186)
	block(slide,Vector3(0,1.636,0),Vector3(SLIDE,3.24,.059))
	sheet(slide,"Clear",Vector3(0,1.65,0),Vector2(SLIDE,3.19),glass,0.,64.)
	var frame=Fit.new()
	for x in [-.793,.793]:
		frame.box(Vector3(x,1.63,0),Vector3(.039,3.2,.061),CHAMPAGNE,METAL)
	for y in [.072,3.215]:
		frame.box(Vector3(0,y,0),Vector3(SLIDE,.083,.073),GRAPHITE,METAL)
	for y in [.977,1.013]:
		frame.box(Vector3(0,y,0),Vector3(1.549,.012,.014),ASH)
	frame.signature(Vector3(0,1.294,.006),.43,PAINT)
	frame.finish_group(slide,"Rails",power,60.)

func handover(hall: Node3D,power: Light3D):
	var stone=fixed(hall,"Forecourt")
	for i in BAYS.size():
		var x=BAYS[i]
		for s in [-1,1]:
			for t in [-1,1]:
				box(Vector3(x+s*1.535,.007,DELIVERY+t*2.25),Vector3(.068,.004,1.25),FOG)
				box(Vector3(x+s*1.168,.007,DELIVERY+t*2.838),Vector3(.77,.004,.074),FOG)
			box(Vector3(x+s*.73,.066,DELIVERY-2.83),Vector3(.58,.133,.145),GRAPHITE)
			block(stone,Vector3(x+s*.73,.066,DELIVERY-2.83),Vector3(.58,.133,.145))
			for j in [-1,1]:
				box(Vector3(x+s*.73+j*.16,.134,DELIVERY-2.83),Vector3(.117,.006,.137),MINK)
		var paint=plaque(hall,"Bay%d"%(i+1),Vector3(x,.013,DELIVERY-3.21),2.48,38.,PI)
		paint.rotation.x=-PI/2
		# The handset can guide a buyer to the driver's side, without
		# placing an E interaction over the delivered car's own doors.
		var guide=Area3D.new()
		guide.name=Catalog.BAY+str(i+1)
		guide.position=Vector3(x+1.37,1.,DELIVERY+.23)
		guide.collision_layer=0; guide.collision_mask=0; guide.monitoring=false
		guide.set_meta("campaign_target",str(guide.name))
		guide.set_meta("title","弧光 4S · %02d 号交车位"%(i+1))
		hall.add_child(guide)
	for s in [-1,1]:
		var planter=Vector3(s*9.06,.273,8.72)
		soft(planter,Vector3(2.82,.55,.93),.248,FOG,STONE)
		soft(planter+Vector3.UP*.277,Vector3(2.585,.052,.737),.171,GRAPHITE)
		block(stone,planter,Vector3(2.74,.589,.86))
		for i in 6:
			var leaf=planter+Vector3(-1.01+.414*i,.2,.088*sin(4.*i))
			pot(leaf,EVERGREEN,1.18+.22*sin(4.6*i))
		for x in [1.29,2.92]:
			var foot=Vector3(x*s,0,8.38)
			turn(foot,[Vector2(.095,0),Vector2(.095,.796),Vector2(.079,.84),Vector2(0,.84)],GRAPHITE,METAL,16)
			turn(foot,[Vector2(.096,.68),Vector2(.096,.72)],FOG,OPAL,16)
			block(stone,foot+Vector3.UP*.412,Vector3(.196,.824,.196))
	# Blade sign faces traffic on the south road; clear of the footpath
	# and the straight drive out of all four bays.
	var blade=Vector3(-6.86,1.668,12.452)
	soft(blade,Vector3(1.36,3.336,.345),.15,EVERGREEN,GLAZE)
	block(stone,blade,Vector3(1.34,3.34,.339))
	soft(Vector3(blade.x,.092,blade.z),Vector3(1.51,.19,.51),.154,MINK,STONE)
	for s in [-1,1]:
		var yaw=0. if s==1 else PI
		var at=blade+Vector3(0,0,s*.188)
		plaque(hall,"Tower" if s==1 else "Pickup",at+Vector3.UP*.068,1.323,72.,yaw)
	finish_group(hall,"DeliveryCourt",power,69.)
