extends RefCounted
## Shared surveyed coordinates for geometry, planting and traversal checks.
const LEVEL=.155
const SOIL_INSET=.06
const SOIL_EDGE_RISE=.19
const PAVING_INFILL=Rect2(-27.4,-34.3,3.2,30.9)
# Include navigation clearance around the sliver so the planting raster is clear.
const GARAGE_REAR_PAVING=[Rect2(-18.9,-35.2,4.5,2.0),Rect2(12.69,-35.2,4.5,2.0)]
const POND_LIFT=LEVEL-.003785
const POND_RECTS=[Rect2(-21.7,-45.5,9.7,5.9),Rect2(9.89,-45.5,9.7,5.9)]
const PLOTS=[
	Rect2(-53.2,3.1,39.4,23.7), Rect2(-38.8,29.5,25,16),
	Rect2(-12.7,3.1,10.2,40.4), Rect2(-53.3,-45.6,23.3,10.8),
	Rect2(-32.5,-33.4,7.5,29.1), Rect2(-22.2,-13.9,19.3,10.1),
	Rect2(9.3,-13.9,21,10.1), Rect2(-22.2,-45.2,19.3,12),
	Rect2(9.3,-45.2,21,12), Rect2(-.7,-45.2,9.2,41.2),
	Rect2(29.8,-44,4.4,39.8), Rect2(-2,43,33.6,5.8),
	Rect2(-24,-32.8,4.9,17.3), Rect2(-4,-32.8,4.7,17.3), Rect2(7.5,-32.8,4.7,17.3), Rect2(27.8,-32.8,6.4,17.3)
]
# Core building interiors, garden ponds and known underground access openings.
const APARTMENT=Rect2(-54,-34.2,20.7,27.6)
const OLD_HOUSE=Rect2(-3.8,12.8,37.3,28.3)
const POWER=Rect2(-52,30,6,7)
const TOWER=Rect2(-53,40.5,8,7)
const BOOTH=Rect2(-18.8,43.4,7.6,8)
const CUTS=[APARTMENT,Rect2(-13.83,-30.91,8.45,14.03),Rect2(17.76,-30.91,8.45,14.03),OLD_HOUSE,POWER,TOWER,BOOTH,Rect2(-21.7,-45.5,9.7,5.9),Rect2(9.89,-45.5,9.7,5.9)]
const CLEARINGS=[Rect2(-55,16,14.5,10),Rect2(-54,28,15.5,22),Rect2(-3.5,-3.5,7,7),Rect2(-2.5,8.5,7,6)]
const DRIVES=[Rect2(-18.85,-31.12,4.51,22.36),Rect2(12.74,-31.12,4.51,22.36)]
const PORCHES=[Rect2(-14,-18,9.7,2.3),Rect2(17.59,-18,9.7,2.3),Rect2(-11.5,-35.8,6.3,4.5),Rect2(20.09,-35.8,6.3,4.5)]
const ACCENTS=[Vector2(-22,14),Vector2(-34,36)]
const BINS=[Vector2(-40.5,7),Vector2(-20,42)]
# Paths are [name, width, centreline]. Public cross and perimeter paths remain.
const PATHS=[
	["WestGardenLoop",3.2,[Vector2(-49,2),Vector2(-46,8),Vector2(-44,13),Vector2(-39,16),Vector2(-34,17),Vector2(-29,20),Vector2(-26,28)]],
	["GardenEastLink",3.2,[Vector2(-15,2),Vector2(-21,7),Vector2(-25,10),Vector2(-30,12),Vector2(-37,13),Vector2(-43,15)]],
	["GardenSouthCross",3.4,[Vector2(-40,27.9),Vector2(-28,27.9),Vector2(-16,27.9),Vector2(-7,27.9)]],
	["SouthGardenLoop",3.2,[Vector2(-39,34),Vector2(-33,33),Vector2(-29,35),Vector2(-26,40),Vector2(-21,44),Vector2(-18,47)]],
	["SouthGateLink",3.4,[Vector2(-16,28),Vector2(-16,39),Vector2(-8,44),Vector2(0,48),Vector2(0,51.4)]],
	["EastPromenade",3.2,[Vector2(-6,2),Vector2(-7,10),Vector2(-8,18),Vector2(-8,27),Vector2(-7,36),Vector2(-8,44)]],
	["NorthwestLink",3,[Vector2(-54,-39),Vector2(-44,-39),Vector2(-35,-39),Vector2(-28,-39),Vector2(-28,-31),Vector2(-28,-20),Vector2(-28,-8),Vector2(-27,0)]],
	["HouseAFront",3.4,[Vector2(-12.7,0),Vector2(-12.7,-7),Vector2(-12.7,-17)]],
	["HouseBFront",3.4,[Vector2(18.89,0),Vector2(18.89,-7),Vector2(18.89,-17)]],
	["HouseABack",2.8,[Vector2(-20,-8),Vector2(-20,-31),Vector2(-20,-36),Vector2(-17,-36),Vector2(-11,-35),Vector2(-7,-35)]],
	["HouseBBack",2.8,[Vector2(11.59,-8),Vector2(11.59,-31),Vector2(11.59,-36),Vector2(14.59,-36),Vector2(20.59,-35),Vector2(24.59,-35)]],
	["MedianWalk",2.8,[Vector2(4,-47),Vector2(4,-38),Vector2(5,-28),Vector2(4,-18),Vector2(4,-8),Vector2(4,0)]],
	["SouthFrontage",3.2,[Vector2(0,46),Vector2(12,46),Vector2(25,46),Vector2(35,46)]]
]
const BENCHES=[ [Vector2(-39,8.5),.5], [Vector2(-33,22.9),PI], [Vector2(-20,14),-PI/2], [Vector2(-33,40),PI*.75], [Vector2(-10.3,33),-PI/2], [Vector2(-34,-42),0] ]
const LAMPS=[Vector2(-50.5,5),Vector2(-42,9),Vector2(-38,19),Vector2(-30,8),Vector2(-23,23),Vector2(-19,2.4),Vector2(-34,30.5),Vector2(-30,39),Vector2(-19,40),Vector2(-10,8),Vector2(-10.5,22),Vector2(-4.3,36),Vector2(-9,46),Vector2(4,48),Vector2(23,48),Vector2(-30,-7),Vector2(-30,-25),Vector2(-40,-42),Vector2(-10,-6),Vector2(22,-6),Vector2(-5,-38),Vector2(26,-38),Vector2(7,-32),Vector2(2,-13)]
static func rect_distance(p: Vector2,r: Rect2) -> float:
	var q=(p-r.get_center()).abs()-r.size*.5
	return -(q.max(Vector2.ZERO).length()+minf(maxf(q.x,q.y),0))
static func path_distance(p: Vector2) -> float:
	var d=INF
	for route in PATHS:
		for i in route[2].size()-1:
			d=minf(d,p.distance_to(Geometry2D.get_closest_point_to_segment(p,route[2][i],route[2][i+1]))-route[1]*.5)
	return d
static var bench_links=[]
static func prepare_links():
	if not bench_links.is_empty(): return
	for row in BENCHES:
		var closest=Vector2.INF; var distance=INF
		for route in PATHS:
			for i in route[2].size()-1:
				var foot=Geometry2D.get_closest_point_to_segment(row[0],route[2][i],route[2][i+1])
				if foot.distance_to(row[0])<distance: closest=foot; distance=foot.distance_to(row[0])
		bench_links.append([row[0],closest])
static func garden_distance(p: Vector2) -> float:
	prepare_links()
	var d=-INF
	for r in PLOTS: d=maxf(d,rect_distance(p,r.grow(-.45))-.45)
	# Remove the isolated 40 cm ribbon between the northwest walkways.
	d=minf(d,-rect_distance(p,PAVING_INFILL))
	# Keep both rear garage approaches free of the isolated 30 cm planting sliver.
	for r in GARAGE_REAR_PAVING: d=minf(d,-rect_distance(p,r))
	d=minf(d,path_distance(p))
	for r in CUTS+CLEARINGS+PORCHES: d=minf(d,-rect_distance(p,r.grow(.6)))
	for r in DRIVES: d=minf(d,-rect_distance(p,r.grow(.65)))
	for row in BENCHES:
		d=minf(d,p.distance_to(row[0])-1.7)
	for link in bench_links: d=minf(d,p.distance_to(Geometry2D.get_closest_point_to_segment(p,link[0],link[1]))-.85)
	for p2 in LAMPS: d=minf(d,p.distance_to(p2)-.48)
	for p2 in BINS: d=minf(d,p.distance_to(p2)-.65)
	for p2 in ACCENTS: d=minf(d,p.distance_to(p2)-1.1)
	return d
static func bench_yaw(index: int) -> float:
	prepare_links()
	var forward: Vector2=(bench_links[index][1]-bench_links[index][0]).normalized()
	# Bench backs are +Z; the seat must face the opening toward the path.
	return atan2(-forward.x,-forward.y)
static func paving_height(_p: Vector2) -> float:
	# Public paving is one plane; only planted soil has terrain variation.
	return LEVEL
static func terrain_height(p: Vector2) -> float:
	var d=maxf(garden_distance(p),0)
	var shape=.45+.18*sin(p.x*.22+p.y*.17)+.17*cos(p.y*.26-p.x*.13)
	# Retained soil sits about 6cm below the original 25cm concrete cap.
	return paving_height(p)+SOIL_EDGE_RISE+shape*smoothstep(.18,2.5,d)
