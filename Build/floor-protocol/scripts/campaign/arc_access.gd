extends RefCounted
## Refit the ground of the two exchanged parcels, on the private copy
## already made by street_grades. Keep the baked streets, shared seams,
## T11/T12 entrances, upper floors, underground links and resident routes.
const Corner=preload("res://scripts/campaign/arc_corner.gd")
# Footprints in the v6 survey, including the old and new lamp sockets.
const PARCELS=[
	Rect2(47.45,63.,50.66,29.21),Rect2(60.28,61.78,1.72,1.5),
	Rect2(66.,62.,2.,1.),Rect2(45.8,62.4,1.55,4.38),
	Rect2(44.7,90.05,2.68,5.39),Rect2(83.8,94.2,.32,.32)
]
var points: PackedVector3Array
var faces: Array[PackedInt32Array]=[]
var seams={}
var indices={}
var valid=true

func refit(nav: NavigationMesh):
	points=nav.vertices
	var inside={}
	for i in points.size():
		var v=points[i]
		if v.x<44.6 or v.x>98.2 or v.z<61.7 or v.z>95.5 or v.y<-.21 or v.y>.33: continue
		for lot in PARCELS:
			if lot.has_point(Vector2(v.x,v.z)):
				inside[i]=true
				break
	# The uncancelled directed edges form the outside rim and the old
	# obstacle loops. Follow only the rim, never a retired foundation.
	var edges={}
	for i in nav.get_polygon_count():
		var f=nav.get_polygon(i)
		if not (inside.has(f[0]) or inside.has(f[1]) or inside.has(f[2])):
			faces.append(f)
			continue
		for j in f.size():
			var edge=Vector2i(f[j-1],f[j])
			if not edges.erase(Vector2i(edge.y,edge.x)): edges[edge]=true
	for edge in edges:
		var a=Vector2(points[edge.x].x,points[edge.x].z)
		var b=Vector2(points[edge.y].x,points[edge.y].z)
		seams[a]=b
		indices[a]=edge.x
	frontages()
	collection()
	if not valid:
		push_error("ArcMotors: the v6 pavement survey no longer matches the corner.")
		return
	nav.clear_polygons()
	nav.vertices=points
	for face in faces: nav.add_polygon(face)
	nav.set_meta("arc_corner",true)

# Round-trip the actual survey points instead of rounding their positions
# or relying on polygon numbers (another shop can change those).
func rim(start: Vector2,end: Vector2) -> Array:
	var part=[]
	for point in seams:
		if point.distance_squared_to(start)>.001: continue
		var p=point
		for i in seams.size():
			part.append(p)
			if p.distance_squared_to(end)<.001: return part
			if not seams.has(p): break
			p=seams[p]
	valid=false
	return []

func vertex(p: Vector2) -> int:
	if not indices.has(p):
		indices[p]=points.size()
		points.append(Vector3(p.x,.04,p.y))
	return indices[p]

func fill(loop: Array):
	if not valid: return
	var tris=Geometry2D.triangulate_polygon(PackedVector2Array(loop))
	if tris.size()!=3*(loop.size()-2):
		valid=false
		return
	for i in range(0,tris.size(),3):
		faces.append(PackedInt32Array([vertex(loop[tris[i]]),vertex(loop[tris[i+1]]),vertex(loop[tris[i+2]])]))

const NW=Vector2(48.43,64.66)
const NE=Vector2(70.91,64.66)
const SW=Vector2(48.43,79.83)
const SE=Vector2(70.91,79.83)
const CROSSING=Vector2(45.4,64.09)
const ALLEY=Vector2(71.49,62.29)
const EAST=Vector2(107.65,66.65)
const SOUTH=Vector2(71.51,92.89)
const WEST=Vector2(46.3,79.41)

func frontages():
	var a=Vector2(66.11,61.41)
	var b=Vector2(68.98,61.78)
	var left=Vector2(66.25,61.85)
	var right=Vector2(67.98,61.85)
	var west=Vector2(58.46,NW.y)
	var east=Vector2(60.84,NW.y)
	fill(rim(a,b)+[right,left])
	fill(rim(CROSSING,a)+[left,Vector2(left.x,62.93),Vector2(right.x,62.93),right]+rim(b,ALLEY)+[NE,east,west,NW])
	# Keep the original L-shaped T04 recess and the through lane to T13.
	var end=Vector2(96.41,64.34)
	var rear=Vector2(74.58,92.18)
	var tower_side=rim(EAST,SOUTH)
	if not valid: return
	fill(rim(ALLEY,EAST)+[end,Vector2(83.58,64.34),Vector2(83.58,73.34),Vector2(74.58,73.34),rear,tower_side.back(),SE,NE])
	fill(tower_side+[rear,Vector2(96.41,92.18),end])
	# Two level thresholds, with a transverse aisle behind the west dais.
	var north=Vector2(SW.x,72.72)
	var south=Vector2(SW.x,74.15)
	var in_a=Vector2(west.x,north.y)
	var in_b=Vector2(west.x,south.y)
	fill(rim(WEST,CROSSING)+[NW,north,south,SW])
	fill([west,east,Vector2(east.x,74.59),Vector2(west.x,74.59),in_b,in_a])
	fill([north,Vector2(50.32,72.72),Vector2(51.8,73.39),Vector2(55.85,73.39),Vector2(57.51,72.72),in_a,in_b,south])

func collection():
	# The aisle between each pair of parked vehicles remains walkable.
	# Do not plan diagonally through a chassis, wheel stop or rear planter.
	var xs=[SW.x,49.04,55.65,58.66,61.74,62.84,65.56,67.06,70.14,SE.x]
	var zs=[SW.y]
	var cuts=[Rect2(62.84,82.72,2.72,5.22),Rect2(58.66,88.56,3.08,3.08),Rect2(67.06,88.56,3.08,3.08)]
	for cut in cuts:
		for z in [cut.position.y,cut.end.y]:
			if not zs.has(z): zs.append(z)
	for i in Corner.BAYS.size():
		var z=Corner.bay_at(i).z
		cuts.append(Rect2(49.04,z-1.415,6.61,2.83))
		zs.append(z-1.415); zs.append(z+1.415)
	zs.append(93.56)
	zs.sort()
	for i in xs.size()-1:
		for j in zs.size()-1:
			var mid=Vector2(xs[i]+xs[i+1],zs[j]+zs[j+1])*.5
			if cuts.any(func(cut): return cut.has_point(mid)): continue
			faces.append(PackedInt32Array([vertex(Vector2(xs[i],zs[j])),vertex(Vector2(xs[i+1],zs[j])),
				vertex(Vector2(xs[i+1],zs[j+1])),vertex(Vector2(xs[i],zs[j+1]))]))
	var bottom=[]; var side=[]; var lane=[]
	for x in xs:
		bottom.append(Vector2(x,zs.back()))
	for z in zs:
		side.append(Vector2(SW.x,z))
		lane.push_front(Vector2(SE.x,z))
	# Bridge the subdivided edge across the clear passage behind the hall.
	var approach=Vector2(54.7,97.85)
	var lamp_a=Vector2(46.29,96.51)
	var lamp_b=Vector2(43.61,93.8)
	var tl=Vector2(44.9,93.78)
	var tr=Vector2(46.62,93.78)
	var br=Vector2(46.62,94.88)
	fill(rim(lamp_a,lamp_b)+[tl,Vector2(tl.x,br.y),br])
	fill(rim(lamp_b,WEST)+side+[tr,tl])
	fill(rim(approach,lamp_a)+[br,tr,side.back()])
	fill(rim(SOUTH,approach)+bottom+lane.slice(1))
