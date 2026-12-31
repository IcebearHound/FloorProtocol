extends "res://scripts/campaign/arc_display.gd"
## Upper galleries: three long chassis per row, a clear transverse aisle,
## and a continuous public staircase separate from the vehicles.
const RISE=Catalog.RISE
const RUN=9.36
const STAIR_X=-9.734
const WALL_X=-8.767
const TOURING=preload("res://assets/dealership/touring.webp")
const SPORT=preload("res://assets/dealership/gt.webp")

func gallery(hall: Node3D,power: Light3D,glass: ShaderMaterial,floor_index: int,top: bool):
	var room=Node3D.new()
	room.name="Gallery%d"%(floor_index+1)
	room.position.y=RISE*floor_index
	hall.add_child(room)
	var walls=fixed(room,"Walls")
	bridge(room,walls)
	returns(room,walls,glass,5.982)
	sheet(room,"Panorama",Vector3(0,2.25,7.119),Vector2(21.58,4.46),glass,0.,116.)
	block(walls,Vector3(0,2.251,7.119),Vector3(21.58,4.53,.127))
	for i in range(-3,4):
		box(Vector3(i*2.698,2.24,7.12),Vector3(.069,4.48,.171),GRAPHITE,METAL)
		box(Vector3(i*2.698,2.24,7.21),Vector3(.029,4.48,.024),ALLOY,METAL)
	for h in [.089,4.423]:
		box(Vector3(0,h,7.12),Vector3(21.58,.124,.146),GRAPHITE,METAL)
	if top: lantern(room,walls,glass)
	else: ribbon(room,false)
	box(Vector3(0,4.428,7.354),Vector3(21.584,.043,.069),FOG,OPAL)
	# One floating panoramic print. The rear corners stay transparent.
	for side in [-1,1]:
		for i in 6:
			box(Vector3(side*(5.24+i*.127),2.244,-6.906),Vector3(.056,4.43,.168),WALNUT,WOOD)
		box(Vector3(side*5.098,2.25,-6.916),Vector3(.047,4.47,.163),FOG,OPAL)
	print_box(room,"Horizon",TOURING if floor_index==1 else SPORT,Vector3(0,2.492,-6.79),9.76,0.,power)
	# Signage faces people arriving at the top and walking back downstairs.
	suspended(room,"Gallery"+str(floor_index+1),Vector3(-8.12,3.398,-4.391),2.701,32.,PI/2)
	for z in [-1.,1.]:
		box(Vector3(.8,4.416,z*.95),Vector3(18.46,.081,.17),GRAPHITE,METAL)
		box(Vector3(.8,4.368,z*.95),Vector3(18.46,.018,.067),FOG,OPAL)
	for i in range(-3,4):
		for side in [-1,1]:
			box(Vector3(i*2.8,.0245,side*3.985),Vector3(.01,.002,6.21),MINK)
	for z in [-5.72,-2.86,2.86,5.72]:
		box(Vector3(.952,.0245,z),Vector3(19.409,.002,.01),MINK)
	var lineup=Catalog.stock(floor_index,hall.inventory)
	for x in [-4.387,5.77]:
		bounce(room,Vector3(x,3.271,.12),1.18,7.24)
	for i in lineup.size():
		var side=1. if i<3 else -1.
		# Leave a metre between the leftmost tail and the stair spine so
		# a customer can walk around to the foot of the next flight.
		var centre=Vector3(-4.9+(i%3)*6.10,0,side*3.537)
		var sku=lineup[i]
		# The hood faces the middle aisle. Keep the nameplate clear of the
		# wheel and low enough to see the vehicle from the stairs.
		var yaw=-PI*.5+.324*side
		soft(centre+Vector3.UP*.06,Vector3(5.971,.068,3.974),.535,GRAPHITE)
		soft(centre+Vector3.UP*.068,Vector3(5.955,.026,3.968),.534,FOG,OPAL)
		soft(centre+Vector3.UP*.098,Vector3(5.998,.028,4.),.545,Color("c9ccdc"),STONE)
		exhibit(room,sku,centre+Vector3.UP*TOP,yaw)
		placard(room,sku,centre+Vector3(-1.862,0,-2.126*side),PI if side>0 else 0.)
		halo(centre+Vector3.UP*3.956,Vector2(2.366,1.51),.526)
		downlight(room,"TrackLight",centre+Vector3(.45,4.234,-1.04*side),4.96,7.,53.,Color("fff5e9"))
	stairs(room,walls,power,floor_index,top)
	finish_group(room,"Architecture",power,99.)

func bridge(room: Node3D,walls: StaticBody3D):
	# Flush walk-on glazing under the roof lantern. One continuous
	# collider across glass and stone means no threshold on the aisle.
	var span=Vector3(19.53,1.163,14.4)
	block(walls,Vector3(.99,-.558,0),span)
	for side in [-1,1]:
		var landing=Vector3(STAIR_X,-.558,side*5.94)
		var size=Vector3(1.941,1.163,2.52)
		box(landing,size,FOG,STONE)
		block(walls,landing,size)
		box(Vector3(.99,-.558,side*4.04),Vector3(19.53,1.163,6.32),FOG,STONE)
		var width=.635 if side<0 else 2.615
		box(Vector3(side*(8.14+width*.5),-.558,0),Vector3(width,1.163,1.76),FOG,STONE)
		box(Vector3(0,-.169,.88*side),Vector3(16.34,.373,.099),ALLOY,METAL)
		box(Vector3(0,-.23,.829*side),Vector3(16.24,.032,.017),FOG,OPAL)
	for i in range(-5,6):
		box(Vector3(1.628*i,-.073,0),Vector3(.058,.188,1.687),ALLOY,METAL)
	var pane=sheet(room,"GlassBridge",Vector3(0,.023,0),Vector2(16.282,1.755),interior_glass(.37),0.,68.)
	pane.rotation.x=-PI*.5

func stairs(room: Node3D,walls: StaticBody3D,power: Light3D,floor_index: int,top: bool):
	# A single collision ramp under 32 individually nosed treads. The
	# landing and incline meet at exactly the same foot height on both ends.
	var slope=atan2(RISE,RUN)
	var tilt=Basis(Vector3.RIGHT,slope)
	var mid=Vector3(STAIR_X,.0235-RISE*.5,0)
	var shape=CollisionShape3D.new()
	shape.shape=BoxShape3D.new()
	shape.shape.size=Vector3(1.925,.139,Vector2(RISE,RUN).length())
	shape.basis=tilt; shape.position=mid-tilt.y*.0695
	walls.add_child(shape)
	for j in 32:
		var step=mid+Vector3(0,RISE,-RUN)*((j+.5)/32.-.5)
		box(step-Vector3.UP*.071,Vector3(1.857,.204,RUN/32.+.002),WALNUT,WOOD)
		box(step+Vector3(0,.032,RUN/64.-.019),Vector3(1.845,.004,.036),CHAMPAGNE,METAL)
		if j%4==1:
			box(step+Vector3(.837,-.023,RUN/64.+.005),Vector3(.131,.033,.012),FOG,OPAL)
	for s in [-1,1]:
		var rail=mid+Vector3(.804*s,.943,0)
		var rise=Vector3(0,RISE,-RUN)*.5
		rod(rail-rise,rail+rise,.039,CHAMPAGNE,METAL)
		for j in 9:
			var at=rail+rise*(-1.+.25*j)
			rod(at,at-Vector3.UP*.956,.022,GRAPHITE)
	# The spine protects the tall side of each opening. Above the final
	# landing it becomes a waist-height balustrade instead of a blank wall.
	var spine=Vector3(WALL_X,-RISE*.5,0)
	var clear=interior_glass(.158)
	sheet(room,"StairGlass",spine,Vector2(RUN,RISE),clear,PI/2,80.)
	for i in range(-3,4):
		var post=spine+Vector3(0,0,i*RUN/6.)
		box(post,Vector3(.085,RISE,.045),ALLOY,METAL)
	box(spine+Vector3.UP*(RISE*.5-.084),Vector3(.099,.163,RUN),ALLOY,METAL)
	block(walls,spine,Vector3(.092,RISE,RUN))
	box(Vector3(WALL_X-.051,-RISE*.5+1.33,0),Vector3(.034,.054,Vector2(RISE,RUN).length()),FOG,OPAL,tilt)
	if top:
		sheet(room,"Balustrade",Vector3(WALL_X,.571,0),Vector2(RUN,1.151),clear,PI/2)
		for i in range(-3,4): box(Vector3(WALL_X,.562,i*RUN/6.),Vector3(.073,1.15,.048),ALLOY,METAL)
		block(walls,Vector3(WALL_X,.575,0),Vector3(.092,1.15,RUN))
		box(Vector3(WALL_X,1.17,0),Vector3(.136,.06,RUN),CHAMPAGNE,METAL)
		sheet(room,"Guard",Vector3(STAIR_X,.574,RUN*.5),Vector2(1.998,1.148),clear)
		block(walls,Vector3(STAIR_X,.574,RUN*.5),Vector3(1.998,1.148,.08))
		box(Vector3(STAIR_X,1.17,RUN*.5),Vector3(2.,.059,.146),CHAMPAGNE,METAL)
	# A projecting blade reads from the store entrance as well as the landing.
	var sign=Vector3(-9.441,3.14-RISE,4.723)
	soft(sign,Vector3(2.24,.087,.968),.08,INDIGO,PAINT,FACE)
	for s in [-1,1]:
		rod(sign+Vector3(s*.985,.341,0),sign+Vector3(s*.985,1.359,0),.013,GRAPHITE)
		rod(Vector3(-9.544+s*.644,2.48,-4.714),Vector3(-9.544+s*.644,4.486,-4.714),.013,GRAPHITE)
	plaque(room,"Up"+str(floor_index+1),sign+Vector3(0,0,.054),2.2,24.)
	plaque(room,"Return",Vector3(-9.544,2.447,-4.738),1.796,21.,PI)
	box(Vector3(-9.544,2.447,-4.714),Vector3(1.831,.762,.041),INDIGO)
	downlight(room,"Landing",Vector3(-9.573,3.77,-5.73),3.99,6.74,47.,Color("ffe6c5"))
	for t in [-.32,.32]:
		bounce(room,mid+Vector3(0,RISE,-RUN)*t+Vector3.UP*1.89,1.53,4.24)
