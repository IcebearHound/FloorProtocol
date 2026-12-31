extends RefCounted
## The outer lots use the imported props' foot level (0), not the soil
## beneath the map (-.16). Only the edges rise to the public walks (+.15).
const Paving=preload("res://scripts/campaign/huaiyin_paving.gd")
const WALK=Paving.WALK
const BASE=Paving.BASE
const CAMP_W=48.56
const CAMP_E=130.7034
const LANE_E=133.7034
const LANE_N=29.4
const LANE_S=32.7
const PARK_E=59.5323
const BLOCK_W=62.2323
const BLOCK_E=79.2323
const BLOCK_S=50.0142

static func refit(ground: Node3D,path: String,walk):
	var node=ground.get_node(path+"/ContinuousPaving")
	walk.refit(node)
	Paving.lap_support(ground,node)

static func east(map: Node3D,grades: Node3D,tile: Material):
	var ground=map.get_node("Ground")
	var apron=Paving.new()
	# Back of the east walk. PATH_6 occupies the middle 4.86 metres.
	apron.patch(46.06,CAMP_W,-47.6,-45.5,WALK,WALK,0,WALK)
	apron.along_x(46.06,CAMP_W,-45.5,-2.43,WALK,0)
	apron.along_z(CAMP_W,CAMP_E,-47.6,-45.5,WALK,0)
	apron.patch(CAMP_E,LANE_E,-47.6,-45.5,WALK,WALK,BASE,0)
	apron.along_z(LANE_E,151.36,-47.6,-45.5,WALK,BASE)
	apron.build(grades,"CampApproach",tile)
	var east_walk=Paving.new()
	east_walk.along_x(46.06,CAMP_W,2.43,BLOCK_S,WALK,0)
	east_walk.patch(46.06,CAMP_W,BLOCK_S,51.4,WALK,0,WALK,WALK)
	refit(ground,"Walkways/PATH_8",east_walk)

	# Seat the six trailers and the feet of both separate ladders at the
	# common datum. Leave their actual stair treads intact.
	var yard=Paving.new()
	yard.along_z(CAMP_W,CAMP_E,-45.5,LANE_N,0,0)
	yard.along_x(CAMP_E,LANE_E,-45.5,-11.6,0,BASE)
	yard.patch(CAMP_E,LANE_E,-11.6,-10,0,BASE,0,0)
	yard.along_z(CAMP_W,80,LANE_N,LANE_S,0,0)
	yard.along_z(CAMP_W,BLOCK_W,LANE_S,38.92,0,0)
	yard.along_z(BLOCK_W,BLOCK_E,LANE_S,33.0142,0,0)
	yard.patch(BLOCK_E,80,LANE_S,34.3,0,0,BASE,0)
	yard.along_x(BLOCK_E,80,34.3,BLOCK_S,0,BASE)
	yard.along_z(80,LANE_E,LANE_S,34.3,0,BASE)
	# Return around the original tent pitch and T15. Keep both tree
	# locations; the paved path opens around them instead of burying roots.
	yard.triangle(Vector3(LANE_E,BASE,-11.6),Vector3(LANE_E+1.6,BASE,-10),Vector3(LANE_E,0,-10))
	yard.along_x(LANE_E,LANE_E+1.6,-10,-1,0,BASE)
	yard.along_z(LANE_E,140.5,17,26,0,0)
	yard.along_x(140.5,142.1,17,26,0,BASE)
	yard.patch(LANE_E,LANE_E+1.6,26,27.6,0,0,BASE,0)
	yard.along_z(LANE_E+1.6,140.5,26,27.6,0,BASE)
	yard.triangle(Vector3(140.5,0,26),Vector3(142.1,BASE,26),Vector3(140.5,BASE,27.6))
	yard.along_x(LANE_E,LANE_E+1.6,27.6,LANE_S,0,BASE)
	yard.triangle(Vector3(LANE_E,0,LANE_S),Vector3(LANE_E+1.6,BASE,LANE_S),Vector3(LANE_E,BASE,34.3))

	var lane=Paving.new()
	lane.along_z(CAMP_E,LANE_E,-10,LANE_N,0,0)
	var left=80.
	for key in ["FEATURE-18","FEATURE-17"]:
		var tree=map.get_node("Decoration/"+key).position
		var w=tree.x-.56; var e=tree.x+.56
		lane.along_z(left,w,LANE_N,LANE_S,0,0)
		lane.along_z(w,e,LANE_N,tree.z-.56,0,0)
		lane.along_z(w,e,tree.z+.56,LANE_S,0,0)
		yard.along_z(w,e,tree.z-.56,tree.z+.56,0,0)
		left=e
	lane.along_z(left,LANE_E,LANE_N,LANE_S,0,0)
	refit(ground,"Walkways/PARK_PATH_2",lane)
	yard.build(grades,"CampCourt",ground.get_node("Ground_CampGrass").material_override)

	# B08: support the seats, stepping stones and tree trunks on one datum.
	# Both ends of the L-shaped pavement now meet full-width landings.
	var play=Paving.new()
	play.along_z(CAMP_W,PARK_E,41.32,BLOCK_S,0,0)
	play.build(grades,"ParkLawn",ground.get_node("Ground_Lawn").material_override)
	var park=Paving.new()
	park.along_z(CAMP_W,BLOCK_W,38.92,41.32,0,0)
	park.along_z(PARK_E,BLOCK_W,41.32,BLOCK_S,0,0)
	park.along_z(CAMP_W,BLOCK_E,BLOCK_S,51.4,0,WALK)
	park.patch(BLOCK_E,80,BLOCK_S,51.4,0,BASE,WALK,WALK)
	park.along_z(80,151.36,BLOCK_S,51.4,BASE,WALK)
	refit(ground,"Walkways/PARK_PATH_1",park)

static func lawn_at(p: Vector3) -> bool:
	# The outer blade patches were rectangular, even across the west road
	# and the L walk. Only keep roots on exposed camp soil.
	if p.x<CAMP_W: return false
	if p.x<CAMP_E-.23 and p.z<LANE_N-.23:
		return not Rect2(112.1,5.05,6.4,15.7).has_point(Vector2(p.x,p.z))
	return p.x>LANE_E+.23 and p.x<140.3 and p.z>17.23 and p.z<19.8

static func south(map: Node3D,brick):
	var ground=map.get_node("Ground")
	# T07 and T11 have identical nine-metre recesses,
	# not a rectangular facade. Keep each recess level with its door.
	for w in [-89.56,99.]:
		brick.along_z(w,w+21,62.26,64.76,WALK,0)
		brick.along_z(w,w+9,64.76,73.76,0,0)
	brick.patch(-91.16,-89.56,62.26,64.76,WALK,WALK,0,BASE)
	brick.along_x(-91.16,-89.56,64.76,73.76,BASE,0)
	brick.along_z(-133.56,-91.16,62.26,64.76,WALK,BASE)
	brick.patch(120,121.6,62.26,64.76,WALK,WALK,BASE,0)
	brick.along_z(121.6,151.36,62.26,64.76,WALK,BASE)
	brick.patch(-68.56,-66.06,62.26,64.76,WALK,WALK,WALK,0)
	brick.along_x(-68.56,-66.06,64.76,91.76,0,WALK)
	brick.patch(-68.56,-66.06,91.76,93.26,0,WALK,WALK,BASE)
	# Flush retail frontage on both streets. Keep the fourth delivery
	# space level all the way to its outside edge before falling to soil.
	brick.patch(46.06,48.56,62.26,64.76,WALK,WALK,0,WALK)
	brick.along_z(48.56,69.56,62.26,64.76,WALK,0)
	brick.along_x(46.06,48.56,64.76,93.26,WALK,0)
	brick.along_z(48.56,69.56,64.76,93.26,0,0)
	brick.patch(46.06,48.56,93.26,94.76,WALK,0,BASE,WALK)
	brick.along_z(48.56,53.4,93.26,94.76,0,BASE)
	brick.patch(53.4,55,93.26,94.76,0,0,0,BASE)

	# This is the retired southeast station site. Refit the plaza itself
	# rather than spanning its old stair cut with a second overlapping box.
	map.get_node("Underground/MetroLayoutStudy/OldEntranceInfill").free()
	var plaza=Paving.new()
	plaza.along_z(69.56,99,62.26,64.76,WALK,0)
	# T04 carries its own foundation; retain the nine metre entrance
	# recess and the level through route centred on x=73.5.
	plaza.along_z(69.56,75,64.76,91.76,0,0)
	plaza.along_z(75,84,64.76,73.76,0,0)
	plaza.along_z(96,99,64.76,91.76,0,0)
	plaza.along_z(69.56,96,91.76,93.26,0,0)
	plaza.patch(96,99,91.76,93.26,0,0,BASE,0)
	refit(ground,"MetroEntrancePlaza",plaza)

	# T12/T13 flank the service passage. Close the old 30 cm soil slots
	# on both sides and carry the surface through to the back garden.
	brick.along_x(53.4,55,94.76,98.0765,BASE,0)
	brick.along_z(55,72,93.26,98.0765,0,0)
	brick.along_z(75,96,93.26,94.76,0,0)
	brick.along_z(75,84,94.76,103.76,0,0)
	brick.along_x(96,99,93.26,94.76,0,BASE)
	var lane=Paving.new()
	lane.along_z(72,75,93.26,121.76,0,0)
	lane.along_x(70.4,72,115.0765,121.76,BASE,0)
	lane.triangle(Vector3(70.4,BASE,121.76),Vector3(72,0,121.76),Vector3(72,BASE,123.36))
	lane.along_z(72,75,121.76,123.36,0,BASE)
	refit(ground,"CompactOuterFrontages/StationRearLane",lane)

static func northwest(ground: Node3D,pad_y: float):
	# The diner has a non-rectangular footprint. Match the ends of its
	# two battered shoulders and the actual rear edge of T01–T03.
	const N=-104.9185
	const S=-102.2185
	var lane=Paving.new()
	lane.triangle(Vector3(-131.16,BASE,N),Vector3(-129.56,0,N),Vector3(-129.56,BASE,S))
	lane.along_z(-129.56,-112.7324,N,S,0,BASE)
	lane.patch(-112.7324,-111.1324,N,S,0,0,pad_y,BASE)
	lane.along_z(-111.1324,-79.4178,N,S,0,pad_y)
	lane.patch(-79.4178,-77.8178,N,S,0,0,BASE,pad_y)
	lane.along_z(-77.8178,-70.16,N,S,0,BASE)
	lane.patch(-70.16,-68.56,N,S,0,0,0,BASE)
	for x in [-112.56,-92.56]: lane.along_z(x,x+3,N-1.6,N,BASE,0)
	lane.triangle(Vector3(-68.56,BASE,N-1.6),Vector3(-66.06,BASE,N),Vector3(-68.56,0,N))
	lane.along_x(-68.56,-66.06,N,-99,0,BASE)
	lane.along_x(-70.16,-68.56,S,-99,BASE,0)
	lane.triangle(Vector3(-70.16,BASE,-99),Vector3(-68.56,0,-99),Vector3(-68.56,BASE,-96.53))
	lane.ribbon(Vector3(-68.56,0,-99),Vector3(-66.06,BASE,-99),Vector3(-66.06,WALK,-96.53),Vector3(-68.56,BASE,-96.53),6)
	lane.along_x(-68.56,-66.06,-96.53,-71.744,BASE,WALK)
	lane.patch(-68.56,-66.06,-71.744,-61.2,BASE,WALK,WALK,pad_y)
	refit(ground,"CompactOuterFrontages/NorthwestRearLane",lane)

static func ends(ground: Node3D,grades: Node3D,tile: Material,asphalt: Material):
	var shoulders=Paving.new()
	var road=Paving.new()
	# Retain the raised curb between the two materials, tapering it to
	# zero over the last 2.47 m. A zero flank meets an existing side lane.
	for row in [
		[Vector3(-60.63,0,-96.53),Vector3.FORWARD,1.71,0.],
		[Vector3(40.63,0,-96.53),Vector3.FORWARD,2.94,0.],
		[Vector3(-60.63,0,105.19),Vector3.BACK,2.5,2.5],
		[Vector3(40.63,0,105.19),Vector3.BACK,1.95,2.5],
		[Vector3(-133.56,0,-53.03),Vector3.LEFT,2.74,2.5],
		[Vector3(-133.56,0,56.83),Vector3.LEFT,2.466,2.5],
		[Vector3(151.36,0,-53.03),Vector3.RIGHT,2.1,3.18],
		[Vector3(151.36,0,56.83),Vector3.RIGHT,2.5,51.4-BLOCK_S],
	]:
		var origin: Vector3=row[0]; var direction: Vector3=row[1]
		var side=Vector3(direction.z,0,-direction.x)
		var end=origin+direction*2.47+Vector3.UP*BASE
		road.quad(origin-side*3,origin+side*3,end+side*3,end-side*3)
		var lip=origin+Vector3.UP*WALK
		shoulders.quad(lip-side*5.43,lip-side*3,end-side*3,end-side*5.43)
		shoulders.quad(lip+side*3,lip+side*5.43,end+side*5.43,end+side*3)
		shoulders.triangle(lip-side*3,origin-side*3,end-side*3)
		shoulders.triangle(origin+side*3,lip+side*3,end+side*3)
		if row[2]>0: shoulders.triangle(origin-side*(5.43+row[2])+Vector3.UP*BASE,lip-side*5.43,end-side*5.43)
		if row[3]>0: shoulders.triangle(lip+side*5.43,origin+side*(5.43+row[3])+Vector3.UP*BASE,end+side*5.43)
	# Exposed sides of the long approaches south of the last entrances.
	shoulders.along_x(-68.56,-66.06,93.26,105.19,BASE,WALK)
	shoulders.along_x(-55.2,-52.7,66.76,105.19,WALK,BASE)
	shoulders.along_x(33.25,35.2,83.36,105.19,BASE,WALK)
	shoulders.along_x(46.06,48.56,94.76,105.19,WALK,BASE)
	shoulders.along_x(46.06,49,-96.53,-83.12,WALK,BASE)
	shoulders.build(grades,"Shoulders",tile)
	road.build(grades,"RoadEnds",asphalt)
