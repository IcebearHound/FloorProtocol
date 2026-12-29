extends RefCounted
## Tie the v6 commercial lots to the *inside* of their respective walks.
## Heights are in the map frame: base soil -16 cm, road 0, sidewalks +15 cm.
const Paving=preload("res://scripts/campaign/huaiyin_paving.gd")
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
	for key in ["PATH_3","PATH_4","PATH_5"]: ground.get_node("Walkways/"+key).free()
	ground.get_node("NorthManholeApron").free()
	Paving.align_edges(map,ground.get_node("Walkways/PARK_PATH_1/ContinuousPaving"),{},{51.2:51.4})
	Paving.align_edges(map,ground.get_node("CompactOuterFrontages/NorthwestRearLane/ContinuousPaving"),{-66.11:-66.06,-68.51:-68.56},{})
	sidewalks(ground,grades,tile,concrete)
	fuel_station(map,grades,tile)
	diner(map,grades,tile)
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

static func sidewalks(ground: Node3D,grades: Node3D,tile: Material,concrete: Material):
	# Both gate paths have a disconnected stub on the far side of the
	# carriageway, exactly coplanar with the public walks. Keep only the
	# compound-side triangles, including the cut at the central manhole.
	for key in ["PATH_1","PATH_9"]:
		var gate=ground.get_node("Walkways/"+key)
		var original=gate.get_node("ContinuousPaving")
		var faces=Paving.snap_edges(Transform3D.IDENTITY,original.mesh.get_faces(),{},{-50.03:-47.6,53.83:51.4})
		var inner=Paving.new()
		for i in range(0,faces.size(),3):
			if absf(faces[i].z)<55: inner.triangle(faces[i],faces[i+1],faces[i+2])
		original.free()
		inner.build(gate,"ContinuousPaving",tile)
	# All four ends of the east-west crossing meet the backs of the walks.
	var crosswalk=ground.get_node("Walkways/PATH_6/ContinuousPaving")
	Paving.align_edges(ground,crosswalk,{-63.63:-66.06,-57.63:-55.2,37.63:35.2,43.63:46.06},{})
	Paving.lap_support(ground,crosswalk)
	# The perimeter mesh only has north/south end caps. From across the
	# road the missing east/west faces exposed the lawn under both gates.
	var kerbs=Paving.new()
	for strip in ground.get_node("PerimeterSidewalk").get_children():
		if not strip is MeshInstance3D: continue
		var box=Frame.relative(ground,strip)*strip.get_aabb()
		Paving.lap_support(ground,strip)
		if box.size.z<box.size.x: continue
		var a=box.position; var b=box.end
		if a.x<0: kerbs.skirt(Vector3(a.x,WALK,b.z),Vector3(a.x,WALK,a.z))
		else: kerbs.skirt(Vector3(b.x,WALK,a.z),Vector3(b.x,WALK,b.z))
	kerbs.build(grades,"GateKerbs",tile)
	var path=ground.get_node("Walkways/PATH_8")
	path.get_node("ContinuousPaving").free()
	var park=Paving.new()
	park.along_z(46.06,48.56,2.43,46.91689,WALK,WALK)
	for ends in [[2.43,38.92],[41.32,46.91689]]:
		park.skirt(Vector3(48.56,WALK,ends[0]),Vector3(48.56,WALK,ends[1]))
	park.skirt(Vector3(48.56,WALK,46.91689),Vector3(46.06,WALK,46.91689))
	Paving.lap_support(ground,park.build(path,"ContinuousPaving",tile))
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
	for strip in runs: Paving.lap_support(ground,strip)
	gutter.build(grades,"CornerGutters",concrete)

static func fuel_station(map: Node3D,grades: Node3D,tile: Material):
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
	# Cap only the ends against exposed grass, not the traversable joints.
	var curbs=Paving.new()
	curbs.skirt(Vector3(WEST,BASE,N),Vector3(WEST,WALK,-5.55))
	curbs.skirt(Vector3(EAST,BASE,S),Vector3(EAST,WALK,51.4))
	curbs.skirt(Vector3(WEST,WALK,51.4),Vector3(WEST,BASE,S))
	curbs.build(grades,"FuelCurbs",tile)
	var verge=Paving.new()
	verge.triangle(Vector3(JOIN,WALK,2.43),Vector3(EAST,WALK,2.43),Vector3(EAST,0,COURT_N))
	verge.along_z(EAST,-80.56,2.43,COURT_N,WALK,0)
	verge.along_x(-90.11,-88.11,-7.95,-4.53,WALK,BASE)
	verge.skirt(Vector3(-90.11,WALK,-7.95),Vector3(-88.11,BASE,-7.95))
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
	var walk=Paving.new()
	walk.along_z(W,E,Z,-58.46,Y,WALK)
	walk.quad(Vector3(W-1.6,BASE,Z),Vector3(W,Y,Z),Vector3(W,WALK,-58.46),Vector3(W-1.6,WALK,-58.46))
	walk.along_z(E,-66.06,-59.7,-58.46,WALK,WALK)
	walk.skirt(Vector3(W-1.6,WALK,-58.46),Vector3(W-1.6,BASE,Z))
	walk.skirt(Vector3(E,WALK,-58.46),Vector3(E,WALK,-59.7))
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
	verge.build(grades,"DinerVerge",map.get_node("Ground/Ground_CommercialAsphalt").material_override)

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
	apron.quad(Vector3(-55.2,BASE,BACK-2.5),Vector3(-53.49,BASE,BACK-2.5),Vector3(-53.49,FLOOR,BACK),Vector3(-55.2,WALK,BACK))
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
	brick.along_z(70.3,111,-61.64,-58.46,BASE,WALK)
	brick.skirt(Vector3(111,BASE,-61.64),Vector3(111,WALK,-58.46))
	# T18 meets the hospital walk and turns up to the west gate path.
	brick.along_x(-70.2484,-68.6484,-26.412,-4.53,BASE,0)
	brick.along_x(-68.6484,-66.06,-26.412,-4.53,0,WALK)
	brick.quad(Vector3(-70.2484,BASE,-4.53),Vector3(-68.6484,0,-4.53),Vector3(-68.6484,WALK,-2.43),Vector3(-70.2484,WALK,-2.43))
	brick.quad(Vector3(-68.6484,0,-4.53),Vector3(-66.06,WALK,-4.53),Vector3(-66.06,WALK,-2.43),Vector3(-68.6484,WALK,-2.43))
	brick.skirt(Vector3(-70.2484,BASE,-26.412),Vector3(-68.6484,0,-26.412))
	# Follow the recess of T16, including the inset service entrance.
	brick.along_z(-80.56,-68.56,2.43,COURT_N,WALK,0)
	brick.quad(Vector3(-68.56,WALK,2.43),Vector3(-66.06,WALK,2.43),Vector3(-66.06,WALK,COURT_N),Vector3(-68.56,0,COURT_N))
	brick.along_z(COURT_X,-80.56,COURT_N,13,0,0)
	brick.along_z(COURT_X,-89.46,13,31,0,0)
	brick.along_z(COURT_X,-68.56,31,COURT_S,0,0)
	brick.along_z(COURT_X,-70.16,COURT_S,COURT_END,0,BASE)
	brick.quad(Vector3(-70.16,0,COURT_S),Vector3(-68.56,0,COURT_S),Vector3(-68.56,0,COURT_END),Vector3(-70.16,BASE,COURT_END))
	brick.along_x(-70.16,-68.56,COURT_END,51.4,BASE,0)
	brick.along_x(-68.56,-66.06,COURT_N,51.4,0,WALK)
	# T07, relocated T04 and T11. The L-shaped courtyards continue past
	# the facade line (64.76); taper back to the existing paving there.
	for row in [[-90.8,-68.56],[48.56,70.8],[97.7,121.3]]:
		var w=row[0]; var e=row[1]
		brick.along_z(w,e,62.26,64.76,WALK,0)
		brick.along_z(w,e,64.76,66.36,0,BASE)
		if w!=48.56:
			brick.skirt(Vector3(w,BASE,66.36),Vector3(w,0,64.76))
			brick.skirt(Vector3(w,0,64.76),Vector3(w,WALK,62.26))
		if e!=-68.56:
			brick.skirt(Vector3(e,WALK,62.26),Vector3(e,0,64.76))
			brick.skirt(Vector3(e,0,64.76),Vector3(e,BASE,66.36))
	for pair in [[-68.56,-66.06],[48.56,46.06]]:
		var a=pair[0]; var b=pair[1]
		for interval in [[62.26,64.76,WALK,0],[64.76,66.36,0,BASE]]:
			var n=interval[0]; var s=interval[1]
			var points=[Vector3(a,interval[2],n),Vector3(b,WALK,n),Vector3(b,WALK,s),Vector3(a,interval[3],s)]
			if a>b: points.reverse()
			brick.quad(points[0],points[1],points[2],points[3])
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
	map.get_node("Buildings/B01/HospitalUpper/AccessibleEntrance").free()
	var walk=Paving.new()
	walk.along_z(-92.6484,-68.6484,-47.6,-46.412,WALK,0)
	walk.along_x(-68.6484,-66.06,-46.412,-26.412,0,WALK)
	walk.quad(Vector3(-68.6484,WALK,-47.6),Vector3(-66.06,WALK,-47.6),Vector3(-66.06,WALK,-46.412),Vector3(-68.6484,0,-46.412))
	walk.skirt(Vector3(-92.6484,0,-46.412),Vector3(-92.6484,WALK,-47.6))
	walk.skirt(Vector3(-66.06,WALK,-26.412),Vector3(-68.6484,0,-26.412))
	walk.build(grades,"HospitalApproach",tile)

static func parcel(map: Node3D,grades: Node3D,tile: Material):
	# Drop inside the opening, not through the sidewalk. The mail trucks,
	# packages and sorting shelves all use the original warehouse floor.
	map.get_node("Buildings/B07/PostalEntrance/ParcelThreshold").free()
	var ramp=Paving.new()
	ramp.along_z(-40.2,-37.4,64.76,66.76,WALK,BASE)
	ramp.triangle(Vector3(-41.8,BASE,64.76),Vector3(-40.2,WALK,64.76),Vector3(-40.2,BASE,66.76))
	ramp.triangle(Vector3(-37.4,WALK,64.76),Vector3(-35.8,BASE,64.76),Vector3(-37.4,BASE,66.76))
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
		panels.append(map.get_node("Ground/PizzaLayout/ShopWalkRamp"))
		panels.append(map.get_node("Ground/PizzaLayout/ShopSurround"))
		panels.append(map.get_node("Underground/MetroLayoutStudy/StreetToStairRamp"))
	for panel in panels: faces.append_array(panel.mesh.get_faces())
	var surface=TriangleMesh.new(); surface.create_from_faces(faces)
	var nav=region.navigation_mesh.duplicate(); var vertices=nav.vertices
	for i in vertices.size():
		var at=vertices[i]
		if at.y<-.22 or at.y>.95: continue
		if at.y>.3 and not (at.x>=-3.5 and at.x<=30 and at.z<=-60.9 and at.z>=-96): continue
		var hit=surface.intersect_segment(Vector3(at.x,1,at.z),Vector3(at.x,-.3,at.z))
		if not hit.is_empty():
			at.y=hit.position.y+.04; vertices[i]=at
	nav.vertices=vertices
	nav.set_meta("shop_finish_revision",map.get_meta("shop_finish_revision"))
	if grades: nav.set_meta("street_grades_revision",1)
	region.navigation_mesh=nav
