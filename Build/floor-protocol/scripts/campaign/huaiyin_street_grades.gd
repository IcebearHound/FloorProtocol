extends RefCounted
## Tie the v6 commercial lots to the *inside* of their respective walks.
## Heights are in the map frame: base soil -16 cm, road 0, sidewalks +15 cm.
const Paving=preload("res://scripts/campaign/huaiyin_paving.gd")
const Crossings=preload("res://scripts/campaign/huaiyin_crossings.gd")
const Outer=preload("res://scripts/campaign/huaiyin_outer_walks.gd")
const Materials=preload("res://scripts/campaign/huaiyin_material_space.gd")
const Thresholds=preload("res://scripts/campaign/huaiyin_shop_thresholds.gd")
const CourtJoins=preload("res://scripts/campaign/huaiyin_court_joins.gd")
const Garden=preload("res://scripts/campaign/garden_plan.gd")
const Frame=preload("res://scripts/campaign/huaiyin_parcel_layout.gd")
const WALK=Paving.WALK
const BASE=Paving.BASE
# Shared boundary between the station and the L-shaped residential court.
const COURT_X=-90.29
const COURT_N=4.
const COURT_S=31.75
const COURT_END=33.35
# Corner, horizontal run, vertical run. The four inside compound corners
# belong to the gate layout, not to the twelve public sidewalk returns.
const CORNERS=[[25,1,13],[26,4,14],[27,2,16],[29,2,19],[31,3,22],[32,6,23],
	[33,7,14],[34,10,15],[36,11,18],[38,11,21],[39,9,23],[40,12,24]]

static func apply(map: Node3D):
	if map.get_meta("layout_revision","")!="huaiyin-v6" or map.has_node("Ground/StreetGrades"): return
	var ground=map.get_node("Ground")
	var grades=Node3D.new(); grades.name="StreetGrades"; ground.add_child(grades)
	var tile=ground.get_node("Sidewalks/SIDEWALK_2/ContinuousPaving").get_active_material(0)
	var concrete=ground.get_node("Ground_ServiceConcrete").material_override
	# The compact layout's short stubs sit on top of the continuous walks.
	# Retire both their triangles and their collision; do not stack new slabs.
	for key in ["B01","B03","B04","B05","B07","T05","T06","T07","T08","T09","T10","T11","T16","T17","T18"]:
		ground.get_node("CompactOuterFrontages/"+key).free()
	for key in ["PATH_1","PATH_3","PATH_4","PATH_5","PATH_11"]: ground.get_node("Walkways/"+key).free()
	ground.get_node("NorthManholeApron").free()
	sidewalks(ground,grades,tile)
	CourtJoins.fit(map)
	Outer.east(map,grades,tile)
	Materials.forecourt(map.get_node("Buildings/B05/Parking_lot"),true)
	fuel_station(map,grades)
	diner(map,grades,tile)
	Thresholds.fit(map,grades,tile)
	laundry(map,grades,tile,concrete)
	courts(map,grades)
	hospital(map,grades,tile)
	parcel(map,grades,tile)
	prepare_navigation(map)
	# The two baked walkable islands still end at the former shop divider
	# and guard rail. Land inside the station and parking polygons, away
	# from the lamp and the small disconnected planting-bed polygons.
	var passage=NavigationLink3D.new(); passage.name="StationToShop"
	passage.start_position=Vector3(-2.55,.10,-68)
	passage.end_position=Vector3(2.25,.495,-68)
	passage.bidirectional=true; ground.add_child(passage)
	passage.set_navigation_map(map.get_node("Navigation").neighborhood_map)

static func sidewalks(ground: Node3D,grades: Node3D,tile: ShaderMaterial):
	# LevelPaving already spans the four gates and the central manhole.
	# Retain only the outside arms and the strip inside the A04 cutout.
	var arms=Paving.new()
	arms.along_z(-91.31,-66.06,-2.43,2.43,WALK,WALK)
	arms.along_x(46.06,48.56,-2.43,2.43,WALK,0)
	var cross=ground.get_node("Walkways/PATH_6/ContinuousPaving")
	arms.refit(cross); Paving.lap_support(ground,cross)
	var inner=Paving.new()
	for cut in Garden.CUTS:
		var exposed=cut.intersection(Rect2(-2.43,2.43,4.86,48.97))
		if not exposed.has_area(): continue
		var n=exposed.position.y; var s=exposed.end.y
		inner.along_z(-2.43,2.43,n,n+.5,Garden.LEVEL,WALK)
		inner.along_z(-2.43,2.43,n+.5,s-.5,WALK,WALK)
		inner.along_z(-2.43,2.43,s-.5,s,WALK,Garden.LEVEL)
	var approach=ground.get_node("Walkways/PATH_9/ContinuousPaving")
	inner.refit(approach); Paving.lap_support(ground,approach)
	var gutter=Paving.new()
	var runs={}
	for row in CORNERS:
		var corner=ground.get_node("Sidewalks/SIDEWALK_%d"%row[0])
		var horizontal=ground.get_node("Sidewalks/SIDEWALK_%d/ContinuousPaving"%row[1])
		var vertical=ground.get_node("Sidewalks/SIDEWALK_%d/ContinuousPaving"%row[2])
		var bend=Paving.new()
		runs[horizontal]=true; runs[vertical]=true
		Paving.turn(horizontal.get_aabb(),vertical.get_aabb(),bend,gutter)
		corner.get_node("ContinuousPaving").free()
		bend.build(corner,"ContinuousPaving",tile)
	var asphalt=Crossings.fit(ground,runs.keys(),tile)
	gutter.build(grades,"CornerGutters",asphalt)
	Outer.ends(ground,grades,tile,asphalt)

static func fuel_station(map: Node3D,grades: Node3D):
	# Keep the pumps, raised islands and shop on the original level pad.
	# Terminate the L walk at PATH_6 instead of crossing it; the resulting
	# straight 1.25 m bevel replaces a 5 cm slot at the motorcycle entrance.
	var pad=map.get_node("Buildings/B02/AsphaltDamaged")
	# Cover the old garden edging (-4 cm) before falling to the lawn;
	# a bevel starting at the imported west edge would cut through it.
	const W=-129.5
	const E=-92.56
	const N=-4.0
	const S=48.934
	const JOIN=-91.31
	const WEST=-131.2
	const EAST=COURT_X
	Paving.align_edges(map,pad,{-128.4:W,E:E},{N:N,S:S})
	Paving.lap_support(map,pad)
	Paving.align_edges(map,map.get_node("Ground/Walkways/PATH_7/ContinuousPaving"),{-92.51:JOIN},{0:-2.43})
	var apron=Paving.new()
	apron.along_z(W,E,-5.55,N,WALK,0)
	apron.along_x(E,JOIN,N,2.43,0,WALK)
	apron.quad(Vector3(E,WALK,-5.55),Vector3(JOIN,WALK,-5.55),Vector3(JOIN,WALK,N),Vector3(E,0,N))
	# Meet the apartment court on the level. The old turf channel between
	# the pad and the brick edging was lower than both its neighbours.
	apron.quad(Vector3(JOIN,WALK,2.43),Vector3(EAST,0,COURT_N),Vector3(E,0,COURT_N),Vector3(E,0,2.43))
	apron.along_z(E,EAST,COURT_N,COURT_S,0,0)
	apron.quad(Vector3(E,0,COURT_S),Vector3(EAST,0,COURT_S),Vector3(EAST,BASE,COURT_END),Vector3(E,0,COURT_END))
	apron.along_x(E,EAST,COURT_END,S,0,BASE)
	apron.along_x(WEST,W,N,S,BASE,0)
	apron.quad(Vector3(WEST,WALK,-5.55),Vector3(W,WALK,-5.55),Vector3(W,0,N),Vector3(WEST,BASE,N))
	apron.along_z(W,E,S,51.4,0,WALK)
	apron.quad(Vector3(WEST,BASE,S),Vector3(W,0,S),Vector3(W,WALK,51.4),Vector3(WEST,WALK,51.4))
	apron.quad(Vector3(E,0,S),Vector3(EAST,BASE,S),Vector3(EAST,WALK,51.4),Vector3(E,WALK,51.4))
	apron.build(grades,"FuelApron",pad.get_active_material(0))
	# Continue onto soil instead of closing the three corners with walls.
	var verge=Paving.new()
	const PATH_END=-131.9952
	verge.along_x(PATH_END-2.47,PATH_END,-7.95,-5.55,BASE,WALK)
	verge.triangle(Vector3(PATH_END-2.47,BASE,-7.95),Vector3(PATH_END,BASE,-10.42),Vector3(PATH_END,WALK,-7.95))
	verge.triangle(Vector3(PATH_END-2.47,BASE,-5.55),Vector3(PATH_END,WALK,-5.55),Vector3(PATH_END,BASE,N))
	verge.along_z(PATH_END,WEST,-5.55,N,WALK,BASE)
	verge.along_z(PATH_END,-90.11,-10.42,-7.95,BASE,WALK)
	verge.triangle(Vector3(-90.11,BASE,-10.42),Vector3(-88.11,BASE,-7.95),Vector3(-90.11,WALK,-7.95))
	verge.along_z(-133.56,WEST,S,51.4,BASE,WALK)
	verge.along_z(EAST,-85.56,S,51.4,BASE,WALK)
	verge.triangle(Vector3(JOIN,WALK,2.43),Vector3(EAST,WALK,2.43),Vector3(EAST,0,COURT_N))
	verge.along_z(EAST,-80.56,2.43,COURT_N,WALK,0)
	verge.along_x(-90.11,-88.11,-7.95,-4.53,WALK,BASE)
	verge.quad(Vector3(-90.11,WALK,-4.53),Vector3(-88.11,BASE,-4.53),Vector3(-88.11,WALK,-2.43),Vector3(-90.11,WALK,-2.43))
	verge.along_z(-88.11,-70.2484,-4.53,-2.43,BASE,WALK)
	verge.build(grades,"FuelVerge",map.get_node("Ground/Ground_Lawn").material_override)

static func diner(map: Node3D,grades: Node3D,tile: Material):
	# The 100x imported asphalt and its independently rounded physics mesh
	# disagree by millimetres along a 49 m edge. Snap both to one joint.
	const W=-117.57
	const E=-68.56
	const Z=-61.2
	const Y=-.0033
	var pad=map.get_node("Buildings/B03/Asphalt")
	Paving.align_edges(map,pad,{W:W,E:E},{Z:Z})
	Outer.northwest(map.get_node("Ground"),Y)
	var walk=Paving.new()
	walk.along_z(W,E,Z,-58.46,Y,WALK)
	walk.quad(Vector3(W-1.6,BASE,Z),Vector3(W,Y,Z),Vector3(W,WALK,-58.46),Vector3(W-1.6,WALK,-58.46))
	walk.along_z(-133.56,W-1.6,Z,-58.46,BASE,WALK)
	walk.patch(E,-66.06,Z,-58.46,Y,WALK,WALK,WALK)
	walk.build(grades,"DinerApproach",tile)
	# Follow the two diagonal cuts of the imported pad. A rectangular fill
	# here would leave the west edge floating, or cover the parking stripes.
	var verge=Paving.new()
	var west=[Vector2(-111.1324,-101.9185),Vector2(-111.1324,-77.1433),Vector2(-114.4735,-74.2408),Vector2(W,Z)]
	for i in west.size()-1:
		var a: Vector2=west[i]; var b: Vector2=west[i+1]
		verge.quad(Vector3(a.x-1.6,BASE,a.y),Vector3(a.x,Y,a.y),Vector3(b.x,Y,b.y),Vector3(b.x-1.6,BASE,b.y))
	verge.along_x(-112.7324,-111.1324,-102.2185,-101.9185,BASE,Y)
	verge.along_z(-111.1324,-79.4178,-102.2185,-101.9185,Y,Y)
	verge.along_x(-79.4178,-77.8178,-102.2185,-97.8936,Y,BASE)
	verge.triangle(Vector3(-79.655,Y,-71.744),Vector3(E,BASE,-71.744),Vector3(E,Y,Z))
	verge.triangle(Vector3(-79.655,BASE,-73.34),Vector3(E,BASE,-71.744),Vector3(-79.655,Y,-71.744))
	verge.build(grades,"DinerVerge",Materials.forecourt(pad,false))

static func laundry(map: Node3D,grades: Node3D,tile: Material,concrete: Material):
	# Match the tile threshold and support the vending machine. Wrap the
	# foundation without raising the shop interior or the neighbouring park.
	const FLOOR=.1344
	const FRONT=-68.91146
	const BACK=-78.989
	const BED=.04
	Paving.align_support(map,map.get_node("Buildings/B04/TilesPlain"),{},{FRONT:FRONT})
	var landing=Paving.new()
	landing.along_x(-55.2,-53.49,FRONT,-67,WALK,FLOOR)
	landing.along_z(-53.49,-37.9,FRONT,-67,FLOOR,FLOOR)
	Paving.lap_support(grades,landing.build(grades,"LaundryLanding",tile))
	var apron=Paving.new()
	apron.quad(Vector3(-55.2,WALK,-67),Vector3(-53.49,FLOOR,-67),Vector3(-53.49,WALK,-60.9),Vector3(-55.2,WALK,-60.9))
	apron.along_z(-53.49,-37.9,-67,-60.9,FLOOR,WALK)
	apron.along_x(-55.2,-53.49,BACK,FRONT,WALK,FLOOR)
	apron.along_z(-39.14,-37.9,BACK,FRONT,FLOOR,FLOOR)
	apron.along_x(-37.9,-35.9,BACK,-67,FLOOR,BED)
	apron.quad(Vector3(-37.9,FLOOR,-67),Vector3(-35.9,BED,-67),Vector3(-35.9,WALK,-60.9),Vector3(-37.9,WALK,-60.9))
	apron.along_x(-55.2,-53.49,-96.53,BACK-2.5,WALK,BASE)
	apron.patch(-55.2,-53.49,BACK-2.5,BACK,WALK,BASE,FLOOR,WALK)
	apron.along_z(-53.49,-37.9,BACK-2.5,BACK,BASE,FLOOR)
	apron.quad(Vector3(-37.9,BASE,BACK-2.5),Vector3(-35.9,BASE,BACK-2.5),Vector3(-35.9,BED,BACK),Vector3(-37.9,FLOOR,BACK))
	apron.build(grades,"LaundryCourt",concrete)
	# The grove was an asphalt pit between two ramps, with its tree roots
	# up to 17 cm in the air. Follow the edge of the station plaza at right.
	var grove=Paving.new()
	grove.along_z(-35.9,-22,BACK-2.5,BACK,BASE,BED)
	grove.along_z(-35.9,-22,BACK,-67,BED,BED)
	grove.along_z(-35.9,-22,-67,-60.9,BED,WALK)
	grove.triangle(Vector3(-22,BASE,BACK-2.5),Vector3(-19.5,BASE,BACK),Vector3(-22,BED,BACK))
	grove.quad(Vector3(-22,BED,BACK),Vector3(-19.5,BASE,BACK),Vector3(-19.5,-.15,-63.4),Vector3(-22,BED,-67))
	grove.quad(Vector3(-22,BED,-67),Vector3(-19.5,-.15,-63.4),Vector3(-19.5,WALK,-60.9),Vector3(-22,WALK,-60.9))
	grove.build(grades,"StationGrove",map.get_node("Ground/Ground_Lawn").material_override)

static func courts(map: Node3D,grades: Node3D):
	# Replace the raised, dead-end strips running into apartment windows
	# with brick paving between the sidewalk and the row of facades.
	var brick=Paving.new()
	# T05–06 continue the pizza shop's east wing.
	brick.along_z(70.3,151.36,-61.64,-58.46,BASE,WALK)
	# T18 meets the hospital walk and turns up to the west gate path.
	brick.along_x(-70.2484,-68.6484,-24.812,-4.53,BASE,0)
	brick.along_x(-68.6484,-66.06,-26.412,-4.53,0,WALK)
	brick.quad(Vector3(-70.2484,BASE,-4.53),Vector3(-68.6484,0,-4.53),Vector3(-68.6484,WALK,-2.43),Vector3(-70.2484,WALK,-2.43))
	brick.quad(Vector3(-68.6484,0,-4.53),Vector3(-66.06,WALK,-4.53),Vector3(-66.06,WALK,-2.43),Vector3(-68.6484,WALK,-2.43))
	# Follow the recess of T16, including the inset service entrance.
	brick.along_z(-80.56,-68.56,2.43,COURT_N,WALK,0)
	brick.quad(Vector3(-68.56,WALK,2.43),Vector3(-66.06,WALK,2.43),Vector3(-66.06,WALK,COURT_N),Vector3(-68.56,0,COURT_N))
	brick.along_z(COURT_X,-80.56,COURT_N,13,0,0)
	brick.along_z(COURT_X,-89.46,13,31,0,0)
	brick.along_z(COURT_X,-68.56,31,COURT_S,0,0)
	brick.along_z(COURT_X,-70.16,COURT_S,COURT_END,0,BASE)
	brick.quad(Vector3(-70.16,0,COURT_S),Vector3(-68.56,0,COURT_S),Vector3(-68.56,0,COURT_END),Vector3(-70.16,BASE,COURT_END))
	brick.along_x(-70.16,-68.56,COURT_END,34,BASE,0)
	brick.along_x(-68.56,-66.06,COURT_N,51,0,WALK)
	brick.patch(-68.56,-66.06,51,51.4,0,WALK,WALK,WALK)
	brick.patch(-85.56,-68.56,51,51.4,lerpf(BASE,WALK,inverse_lerp(48.934,51.4,51)),0,WALK,WALK)
	Outer.south(map,brick)
	brick.build(grades,"BlockCourts",map.get_node("Ground/Ground_ResidentialBrick").material_override)

	# The imported blocks end at road zero, above the surrounding soil.
	# Follow the actual bottom wall edges, including door recesses and
	# L-shaped returns, without moving the buildings or their occluders.
	var foot=Paving.new()
	for i in range(1,19):
		var tower=map.get_node("Buildings/T%02d"%i)
		for mesh in tower.find_children("flat_*","MeshInstance3D",true,false):
			var faces=Frame.relative(map,mesh)*mesh.mesh.get_faces()
			for k in range(0,faces.size(),3):
				for j in 3:
					var a=faces[k+j]; var b=faces[k+(j+1)%3]
					if absf(a.y)<.001 and absf(b.y)<.001 and faces[k+(j+2)%3].y>.001:
						foot.skirt(a,b)
	foot.build(grades,"BlockFootings",map.get_node("Ground/Ground_ServiceConcrete").material_override)

static func hospital(map: Node3D,grades: Node3D,tile: Material):
	# The former entrance box climbed from soil, underneath the raised walk.
	var clinic=map.get_node("Buildings/B01")
	clinic.get_node("HospitalUpper/AccessibleEntrance").free()
	# Keep full precision at the open threshold. Snapping the surveyed
	# north face to millimetres left a fine line of soil in the doorway.
	var sill=clinic.position.z-10.
	var turnout=lerpf(WALK,BASE,(sill+47.6)/2.5)
	var walk=Paving.new()
	walk.along_z(-92.6484,-68.6484,-47.6,sill,WALK,0)
	walk.along_x(-68.6484,-66.06,sill,-26.412,0,WALK)
	walk.quad(Vector3(-68.6484,WALK,-47.6),Vector3(-66.06,WALK,-47.6),Vector3(-66.06,WALK,sill),Vector3(-68.6484,0,sill))
	walk.along_z(-133.56,-94.2484,-47.6,-45.1,WALK,BASE)
	walk.patch(-94.2484,-92.6484,-47.6,sill,WALK,WALK,0,turnout)
	walk.patch(-94.2484,-92.6484,sill,-45.1,turnout,0,0,BASE)
	walk.along_x(-94.2484,-92.6484,-45.1,-26.412,BASE,0)
	walk.triangle(Vector3(-94.2484,BASE,-26.412),Vector3(-92.6484,0,-26.412),Vector3(-92.6484,BASE,-24.812))
	walk.along_z(-92.6484,-70.2484,-26.412,-24.812,0,BASE)
	walk.patch(-70.2484,-68.6484,-26.412,-24.812,0,0,0,BASE)
	walk.build(grades,"HospitalApproach",tile)

static func parcel(map: Node3D,grades: Node3D,tile: Material):
	map.get_node("Buildings/B07/PostalEntrance/ParcelThreshold").free()
	# Keep the mailboxes and emergency shelter level. Recess the loading
	# bay between them, ending just before the first truck tyre.
	const BAY=-31.7
	const BAY_END=-28.9
	const BACK=64.76
	const LOW=65.5
	const EDGE=-33.015
	const BLOCK=-27.75
	var sill=lerpf(WALK,BASE,inverse_lerp(63.5,LOW,BACK))
	var stop=Paving.new()
	stop.along_z(-55.2,EDGE,62.26,BACK,WALK,WALK)
	stop.along_z(EDGE,BLOCK,62.26,63.5,WALK,WALK)
	stop.patch(EDGE,BAY,63.5,BACK,WALK,WALK,sill,WALK)
	stop.along_z(BAY,BAY_END,63.5,BACK,WALK,sill)
	stop.patch(BAY_END,BLOCK,63.5,BACK,WALK,WALK,WALK,sill)
	stop.along_z(BLOCK,35.2,62.26,BACK,WALK,WALK)
	Outer.refit(map.get_node("Ground"),"Walkways/PATH_10",stop)

	var ramp=Paving.new()
	ramp.patch(-55.2,-52.7,BACK,66.76,WALK,WALK,BASE,WALK)
	ramp.along_z(-52.7,EDGE,BACK,66.76,WALK,BASE)
	var jamb=lerpf(WALK,BASE,inverse_lerp(BACK,66.76,LOW))
	var flat=lerpf(WALK,0,inverse_lerp(BACK,66.76,LOW))
	ramp.patch(EDGE,BAY,BACK,LOW,WALK,sill,BASE,jamb)
	ramp.patch(EDGE,BAY,LOW,66.76,jamb,BASE,BASE,BASE)
	ramp.along_z(BAY,BAY_END,BACK,LOW,sill,BASE)
	ramp.patch(BAY_END,BLOCK,BACK,LOW,sill,WALK,flat,BASE)
	ramp.patch(BAY_END,BLOCK,LOW,66.76,BASE,flat,0,BASE)
	ramp.along_x(BAY_END,BLOCK,66.76,73.76,BASE,0)
	ramp.along_z(BLOCK,-18.75,BACK,66.76,WALK,0)
	ramp.along_z(BLOCK,-18.75,66.76,73.76,0,0)
	# Both passages behind the shelter used to drop by 31 cm.
	for x in [-6.75,13.25]: ramp.along_z(x,x+3,BACK,67.26,WALK,BASE)
	ramp.patch(33.25,35.2,BACK,66.76,WALK,WALK,WALK,0)
	ramp.along_x(33.25,35.2,66.76,81.76,0,WALK)
	ramp.patch(33.25,35.2,81.76,83.36,0,WALK,WALK,BASE)
	ramp.build(grades,"ParcelThreshold",tile)

static func prepare_navigation(map: Node3D):
	var region=map.get_node("Navigation")
	var grades=map.get_node_or_null("Ground/StreetGrades")
	if region.navigation_mesh.has_meta("street_grades_revision" if grades else "shop_finish_revision"): return
	# Project existing ground vertices once, after the last district navmesh
	# selection. Preserve doors, links, upper floors and underground topology.
	var faces=PackedVector3Array()
	var panels=map.get_node("Ground/ShopForecourt").get_children()
	panels.append(map.get_node("Buildings/B05/Parking_lot"))
	if grades:
		panels.append_array(grades.get_children())
		for key in Thresholds.RIMS: panels.append(map.get_node("Buildings/"+key))
		for path in [CourtJoins.PORCH,CourtJoins.LANDING,"Buildings/SecurityBooth/OfficeFloor","Ground/CommunityLandscape/ServiceYard"]:
			panels.append(map.get_node(path))
		panels.append_array(map.get_node("Ground/PerimeterSidewalk").get_children())
		panels.append_array(map.get_node("Ground/Sidewalks").find_children("ContinuousPaving","MeshInstance3D",true,false))
		for key in ["PATH_6","PATH_8","PATH_9","PATH_10","PARK_PATH_1","PARK_PATH_2"]:
			panels.append(map.get_node("Ground/Walkways/"+key+"/ContinuousPaving"))
		panels.append(map.get_node("Ground/MetroEntrancePlaza/ContinuousPaving"))
		panels.append(map.get_node("Ground/CompactOuterFrontages/StationRearLane/ContinuousPaving"))
		panels.append(map.get_node("Ground/CompactOuterFrontages/NorthwestRearLane/ContinuousPaving"))
		panels.append(map.get_node("Ground/PizzaLayout/ShopWalkRamp"))
		panels.append(map.get_node("Ground/PizzaLayout/ShopSurround"))
		panels.append(map.get_node("Underground/MetroLayoutStudy/StreetToStairRamp"))
	for panel in panels: faces.append_array(panel.mesh.get_faces())
	var surface=TriangleMesh.new(); surface.create_from_faces(faces)
	var nav=region.navigation_mesh.duplicate()
	if grades and not nav.has_meta("arc_corner"):
		preload("res://scripts/campaign/arc_access.gd").new().refit(nav)
	var vertices=nav.vertices
	for i in vertices.size():
		var at=vertices[i]
		if at.y<-.22 or at.y>.95: continue
		if at.y>.3:
			var shop=at.x>=-3.5 and at.x<=30 and at.z<=-60.9 and at.z>=-96
			var porch=at.x>=22.544 and at.x<=25.044 and at.z>=35.903 and at.z<=41.1
			if not shop and not porch: continue
		var hit=surface.intersect_segment(Vector3(at.x,1,at.z),Vector3(at.x,-.3,at.z))
		if not hit.is_empty():
			at.y=hit.position.y+.04; vertices[i]=at
	nav.vertices=vertices
	nav.set_meta("shop_finish_revision",map.get_meta("shop_finish_revision"))
	if grades: nav.set_meta("street_grades_revision",3)
	region.navigation_mesh=nav
