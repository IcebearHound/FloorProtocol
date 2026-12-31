extends "res://scripts/campaign/arc_fit.gd"
## Corner showroom: north reception, west pedestrian exit and a separate
## open-air delivery court with clear manoeuvring room to the street.
const Fit=preload("res://scripts/campaign/arc_fit.gd")
const Catalog=preload("res://scripts/campaign/arc_catalog.gd")
const FRONT=7.12
const SLIDE=1.62
const SIDE_SLIDE=1.15
const Corner=Catalog.Corner

func build(hall: Node3D,power: Light3D,glass: ShaderMaterial,stairs: bool):
	var shell=fixed(hall,"Envelope")
	# A shallow polished floor with cut joints and a flush threshold.
	box(Vector3(0,.009,0),Vector3(21.7,.031,14.34),Color("eceffb"),STONE)
	block(shell,Vector3(0,-.038,0),Vector3(21.72,.124,14.34))
	for i in range(-7,8):
		box(Vector3(i*1.44,.025,0),Vector3(.007,.001,14.25),MINK)
	for i in range(-4,5):
		box(Vector3(0,.025,i*1.44),Vector3(21.61,.001,.007),MINK)
	returns(hall,shell,glass,9.8,true)
	for s in [-1,1]:
		# The panes meet at the corners. No masonry return in front of
		# the cars; just a slim aluminium fin behind each silicone joint.
		sheet(hall,"CurtainEast" if s<0 else "CurtainWest",Vector3(s*6.226,2.25,FRONT),Vector2(9.13,4.465),glass,0.,116.)
		block(shell,Vector3(s*6.226,2.27,FRONT),Vector3(9.13,4.54,.116))
		for x in [1.68,4.24,6.8,9.36]:
			box(Vector3(s*x,2.26,FRONT),Vector3(.062,4.52,.166),GRAPHITE,METAL)
			box(Vector3(s*x,2.26,FRONT+.086),Vector3(.022,4.52,.012),ALLOY,METAL)
		for y in [.086,4.423]:
			box(Vector3(s*6.225,y,FRONT),Vector3(9.13,.113,.162),GRAPHITE,METAL)
		# Two narrow safety bands, interrupted at the mullions.
		for x in [2.96,5.52,8.08]:
			for y in [.978,1.013]:
				box(Vector3(s*x,y,FRONT),Vector3(2.41,.012,.011),ASH)
		# Vertical acoustic baffles and a narrow perimeter cove.
		if s<0 and stairs: continue
		for i in 16:
			box(Vector3(s*(8.17+.151*i),4.38,.08),Vector3(.064,.22,13.94),WALNUT,WOOD)
		box(Vector3(s*8.018,4.402,.15),Vector3(.074,.081,13.92),FOG,OPAL)
	if not stairs: lantern(hall,shell,glass)
	ribbon(hall,true)
	soft(Vector3(0,4.453,7.81),Vector3(21.6,.085,1.19),.39,ALLOY,METAL)
	box(Vector3(0,4.394,8.253),Vector3(20.83,.042,.049),FOG,OPAL)
	for x in [-8.2,-5.39,-2.68,0.,2.68,5.39,8.2]:
		rod(Vector3(x,4.38,7.742),Vector3(x,4.429,7.742),.105,FOG,OPAL,20)
	for x in [-6.8,0.,6.8]:
		downlight(hall,"Canopy",Vector3(x,4.335,8.139),3.2,7.,53.,Color("ffedcf"))
	canopy(hall,glass)
	sheet(hall,"Transom",Vector3(0,3.965,FRONT),Vector2(3.29,.98),glass)
	block(shell,Vector3(0,3.95,FRONT),Vector3(3.3,1.06,.12))
	box(Vector3(0,3.375,FRONT),Vector3(3.44,.24,.35),INDIGO)
	box(Vector3(0,3.253,FRONT),Vector3(3.37,.02,.076),FOG,OPAL)
	box(Vector3(0,3.364,FRONT+.18),Vector3(.3,.08,.043),GRAPHITE)
	box(Vector3(.09,3.365,FRONT+.206),Vector3(.037,.019,.008),FOG,OPAL)
	soft(Vector3(0,.029,6.016),Vector3(3.465,.009,1.75),.1,INDIGO,CLOTH)
	for i in [-1,1]:
		box(Vector3(i*1.48,.035,6.016),Vector3(.018,.003,1.55),CHAMPAGNE,METAL)
		box(Vector3(0,.035,6.016+i*.777),Vector3(2.977,.003,.018),CHAMPAGNE,METAL)
		leaf(hall,power,glass,i,SLIDE,FRONT)
	west_entry(hall,power,glass)
	var mat=plaque(hall,"Maison",Vector3(0,.04,6.016),2.472,14.)
	mat.rotation.x=-PI/2
	finish_group(hall,"Arcade",power,119.)

func canopy(hall: Node3D,glass: ShaderMaterial):
	# Cable-hung laminated canopy above the north pavement.
	var porch=sheet(hall,"GlassAwning",Vector3(0,3.766,8.675),Vector2(9.36,2.99),glass,0.,88.)
	porch.rotation.x=-PI*.5
	for z in [7.198,10.154]:
		box(Vector3(0,3.734,z),Vector3(9.454,.093,.098),ALLOY,METAL)
	box(Vector3(0,3.722,10.207),Vector3(9.37,.029,.014),FOG,OPAL)
	for i in range(-3,4):
		var x=i*1.56
		box(Vector3(x,3.742,8.659),Vector3(.052,.056,2.941),ALLOY,METAL)
		if absi(i) not in [1,3]: continue
		var nose=Vector3(x,3.791,9.92)
		var head=Vector3(x,4.453,8.13)
		rod(nose,head,.019,GRAPHITE,METAL,10)
		rod(nose,nose.lerp(head,.196),.036,ALLOY,METAL)
		rod(nose-Vector3.UP*.065,nose+Vector3.UP*.036,.083,CHAMPAGNE,METAL,20)
	for s in [-1,1]:
		for i in 4:
			box(Vector3(s*(4.235+.1*i),3.771,8.668),Vector3(.028,.006,2.94),FOG)
		box(Vector3(4.685*s,3.708,8.69),Vector3(.039,.035,2.98),FOG,OPAL)

func west_entry(hall: Node3D,power: Light3D,glass: ShaderMaterial):
	var entry=Node3D.new()
	entry.name="WestEntry"
	entry.position=SIDE_DOOR
	entry.rotation.y=PI*.5
	hall.add_child(entry)
	for s in [-1,1]:
		leaf(entry,power,glass,s,SIDE_SLIDE,0.)
	# Face the two approaches independently: looking out the court is
	# on the left; looking in from the street it is on the right.
	box(SIDE_DOOR+Vector3.UP*3.435,Vector3(.39,.416,2.924),INDIGO,PAINT)
	plaque(entry,"CourtLeft",Vector3(0,3.432,-.203),2.885,36.,PI)
	plaque(entry,"CourtRight",Vector3(0,3.432,.203),2.885,48.)
	box(SIDE_DOOR+Vector3.UP*3.221,Vector3(.28,.014,2.804),FOG,OPAL)
	var lip=sheet(entry,"SideAwning",Vector3(0,3.759,.844),Vector2(4.74,1.64),glass,0.,75.)
	lip.rotation.x=-PI*.5
	box(SIDE_DOOR+Vector3(1.664,3.734,0),Vector3(.089,.092,4.79),ALLOY,METAL)
	box(SIDE_DOOR+Vector3(1.71,3.741,0),Vector3(.014,.03,4.71),FOG,OPAL)
	for s in [-1,1]:
		var edge=SIDE_DOOR+Vector3(1.53,3.78,s*2.09)
		rod(edge,edge+Vector3(-1.16,.766,0),.022,GRAPHITE,METAL)
		box(SIDE_DOOR+Vector3(.844,3.735,2.34*s),Vector3(1.658,.086,.072),ALLOY,METAL)
	soft(SIDE_DOOR-Vector3(.991,-.029,0),Vector3(1.478,.009,2.51),.095,INDIGO,CLOTH)
	downlight(hall,"CollectionLight",SIDE_DOOR+Vector3(.42,4.409,0),2.8,6.,51.,Color("fff0d7"))

func leaf(hall: Node3D,power: Light3D,glass: ShaderMaterial,side: int,width: float,front: float):
	var slide=fixed(hall,"WestDoor" if side==1 else "EastDoor")
	slide.set_meta("gameplay_dynamic",true)
	slide.position=Vector3(side*width*.5,0,front-.186)
	block(slide,Vector3(0,1.636,0),Vector3(width,3.24,.059))
	sheet(slide,"Clear",Vector3(0,1.65,0),Vector2(width,3.19),glass,0.,64.)
	var frame=Fit.new()
	for s in [-1,1]:
		frame.box(Vector3(s*(width*.5-.017),1.63,0),Vector3(.039,3.2,.061),CHAMPAGNE,METAL)
	for y in [.072,3.215]:
		frame.box(Vector3(0,y,0),Vector3(width,.083,.073),GRAPHITE,METAL)
	for y in [.977,1.013]:
		frame.box(Vector3(0,y,0),Vector3(width-.071,.012,.014),ASH)
	frame.signature(Vector3(0,1.294,.006),.405,PAINT)
	frame.finish_group(slide,"Rails",power,60.)

func handover(hall: Node3D,power: Light3D):
	var court=Node3D.new()
	court.name="WestCourt"
	court.position=Catalog.PLAZA-Corner.DELIVERY
	court.rotation.y=PI*.5
	hall.add_child(court)
	var stone=fixed(court,"Forecourt")
	for i in Corner.BAYS.size():
		var x=Corner.BAYS[i]
		for s in [-1,1]:
			for t in [-1,1]:
				box(Vector3(x+s*1.535,.007,t*2.25),Vector3(.068,.004,1.25),FOG)
				box(Vector3(x+s*1.168,.007,t*2.838),Vector3(.77,.004,.074),FOG)
			box(Vector3(x+s*.73,.066,-2.83),Vector3(.58,.133,.145),GRAPHITE)
			block(stone,Vector3(x+s*.73,.066,-2.83),Vector3(.58,.133,.145))
			for j in [-1,1]:
				box(Vector3(x+s*.73+j*.16,.134,-2.83),Vector3(.117,.006,.137),MINK)
		var paint=plaque(court,"Bay%d"%(i+1),Vector3(x,.013,-3.21),2.48,38.,PI)
		paint.rotation.x=-PI/2
		var guide=Area3D.new()
		guide.name=Catalog.BAY+str(i+1)
		guide.position=Vector3(x+1.66,1.,.23)
		guide.collision_layer=0; guide.collision_mask=0; guide.monitoring=false
		guide.set_meta("campaign_target",str(guide.name))
		guide.set_meta("title","弧光 4S · 西侧 %02d 号交车位"%(i+1))
		court.add_child(guide)
	finish_group(court,"DeliveryCourt",power,73.)
	# A wall-mounted lightbox identifies the collection area without
	# putting a signpost or planter in front of either display window.
	var rear=Fit.new()
	var header=Vector3(6.32,3.82,-7.235)
	rear.soft(header,Vector3(6.134,.097,.902),.082,ALLOY,METAL,FACE)
	plaque(hall,"Collection",header+Vector3.FORWARD*.053,6.06,62.,PI)
	rear.print_box(hall,"CollectionPrint",Catalog.photo("jade"),Vector3(6.32,1.823,-7.339),4.43,PI,power)
	for x in [4.1,8.54]:
		downlight(hall,"HandoverLight",Vector3(x,4.392,-7.669),4.1,9.2,62.,Color("fff1d9"))
	# Flush grilles seat the transplanted trees behind the building.
	for tree in Corner.REAR_TREES.values():
		var root=Catalog.PLAZA-tree
		rear.turn(root,[Vector2(.986,0),Vector2(.986,.016),Vector2(.928,.016)],ALLOY,METAL,48)
		rear.turn(root,[Vector2(.935,.012),Vector2(0,.012)],GRAPHITE,PAINT,48)
		for j in 32:
			var spoke=Basis(Vector3.UP,j*TAU/32.)
			rear.box(root+spoke*Vector3(0,.016,.675),Vector3(.037,.009,.498),MINK,METAL,spoke)
	rear.finish_group(hall,"CollectionTrim",power,75.)
