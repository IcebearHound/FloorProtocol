extends "res://scripts/campaign/residential_mesh.gd"
## West double bed. Cut the frame in A02 metres, then return it to the
## existing bed_01 mesh space (local -Y faces the foot, -X runs across).
const Cases=preload("res://scripts/campaign/walnut_cases.gd")
const MID=.916626 # between the inner faces of the two unequal posts
const SEAT=4.236075
const FLOOR_Y=3.737729
enum Cut { SIDE, POST, RAIL, PAIR }
var grain=Cut.RAIL

static func fit(visual: Node3D):
	var bed=visual.get_node("bed_01") as MeshInstance3D
	var source=bed.mesh as ArrayMesh
	if source.get_surface_count()!=1: return
	# PrintedCotton has taken out the old pillows. The mattress, its atlas
	# and the original bounds stay on surface zero. The 156 timber faces go.
	var data=source.surface_get_arrays(0)
	var ids: PackedInt32Array=data[Mesh.ARRAY_INDEX]
	var points: PackedVector3Array=bed.transform*data[Mesh.ARRAY_VERTEX]
	var keep=PackedInt32Array()
	for i in range(0,ids.size(),3):
		# Three courses of ticking: base, shoulder and bevelled top.
		var ticking=true
		for j in 3:
			var y=points[ids[i+j]].y
			if absf(y-SEAT)>.001 and (y<4.432 or y>4.481):
				ticking=false
				break
		if ticking:
			for j in 3: keep.append(ids[i+j])
	if ids.size()!=194*3 or keep.size()!=38*3:
		push_warning("West bed: expected the bed_01 frame after PrintedCotton")
		return
	var fitted=ArrayMesh.new()
	data[Mesh.ARRAY_INDEX]=keep
	fitted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	fitted.surface_set_name(0,source.surface_get_name(0))
	fitted.surface_set_material(0,bed.get_active_material(0))
	var b=new()
	b.pose=bed.transform.affine_inverse()
	b.base()
	b.head()
	b.tool.generate_tangents()
	b.tool.set_material(Cases.new().surface(WOOD))
	b.tool.commit(fitted)
	fitted.surface_set_name(1,"WestWalnut")
	# FurnitureInteraction takes its seat from the bounds and its heading
	# from all vertices above the top 82% cut; keep the crest symmetric.
	fitted.custom_aabb=source.get_aabb()
	bed.mesh=fitted
	bed.material_override=null
	bed.set_meta("home_receiver_mesh",fitted)

# Wood006 runs along V. Turn the flitches with each joint and open the
# two leaves like a book. Project across the end cuts as well as the face.
func point(p: Vector3,n: Vector3,c: Color):
	var uv: Vector2
	match grain:
		Cut.POST: uv=Vector2(p.z*1.32+p.x,p.y*.72+p.x*.19)
		Cut.SIDE: uv=Vector2(p.y*1.28+p.z,p.x*.54+p.z*.18)
		Cut.PAIR: uv=Vector2((p.y-4.4)*1.24+p.x+7.64,absf(p.z-MID)*.82+.12)
		_: uv=Vector2(p.y*1.27+p.x,p.z*.56+p.x*.16)
	tool.set_uv(uv)
	super.point(p,n,c)

func base():
	# Same foot, seat plane and side edges. The two lips end outside the
	# ticking but below the scalloped hem, which hangs as low as 4.289.
	grain=Cut.SIDE
	box(Vector3(-6.144,(4.044+SEAT)*.5,MID),Vector3(2.442,SEAT-4.044,1.930),Cases.RAIL,WOOD)
	for side in [-1,1]:
		var z=.917876+.966*side
		soft(Vector3(-6.143,4.163,z),Vector3(2.435,.235,.034),.011,Cases.RAIL,WOOD)
	grain=Cut.RAIL
	soft(Vector3(-4.911115,4.1633,.917876),Vector3(.052,.2386,1.96836),.016,Cases.RAIL,WOOD)
	grain=Cut.POST
	for z in [.00037,1.83413]:
		soft(Vector3(-4.961,(4.054+FLOOR_Y)*.5,z),Vector3(.138,4.054-FLOOR_Y,.13),.018,Cases.RAIL,WOOD)

func head():
	# Home_004 leans into the room: stop the back of the rounded cap at
	# -7.424 instead of carrying its old square corners through the wall.
	grain=Cut.RAIL
	soft(Vector3(-7.334118,5.063514,.917876),Vector3(.18,.03627,2.02503),.029,Cases.HONEY,WOOD,Basis.IDENTITY,.009)
	box(Vector3(-7.347,5.041,.917876),Vector3(.148,.013,1.966),Cases.REBATE,WOOD)
	soft(Vector3(-7.36,5.00131,MID),Vector3(.112,.070,1.775),.014,Cases.RAIL,WOOD,Basis.IDENTITY,.006)
	# Leave the original 125 mm daylight between rails. At pillow height
	# even the proudest piece of the raised field stays back of -7.34.
	box(Vector3(-7.396,4.516,MID),Vector3(.044,.604,1.727),Cases.RAIL,WOOD)
	soft(Vector3(-7.371,4.821437,MID),Vector3(.094,.040,1.747),.012,Cases.HONEY,WOOD,Basis.IDENTITY,.007)
	grain=Cut.PAIR
	for side in [-1,1]: field(MID+.416*side)
	grain=Cut.POST
	for post in [Vector2(.00037,.13335),Vector2(1.83413,.13585)]:
		var z=post.x
		soft(Vector3(-7.3825,(5.036+FLOOR_Y)*.5,z),Vector3(.081,5.036-FLOOR_Y,post.y),.014,Cases.RAIL,WOOD)
		# Stepped shoulders catch the rail ends; flush dark end-grain pegs
		# line up with the two tenons. No metal fittings or extra surfaces.
		soft(Vector3(-7.321,4.904,z),Vector3(.089,.264,post.y-.016),.013,Color("d99966"),WOOD,Basis.IDENTITY,.009)
		for y in [5.00131,4.821437]:
			rod(Vector3(-7.28,y,z),Vector3(-7.275,y,z),.011,Cases.REBATE,WOOD,12)

# One stopped bevel around each clipped panel, not concentric solid boxes.
# The outer edge seats in the backboard. Vary the slope and stain through
# the quirk, the high bead and the much wider, flatter inner bevel.
func field(z: float):
	var rings=[
		[0.,-7.375,.1,Cases.REBATE],[.004,-7.369,.45,Cases.OIL],
		[.012,-7.368,.85,Cases.REBATE],[.018,-7.358,.51,Cases.HONEY],
		[.029,-7.350,.90,Color("e7a770")],[.033,-7.349,1.,Color("e7a770")]]
	var first=count
	for row in rings:
		var w=.397-row[0]; var h=.197-row[0]; var cut=.041-.55*row[0]
		var rise: float=row[2]
		for p in [Vector2(-w,-h+cut),Vector2(-w+cut,-h),Vector2(w-cut,-h),Vector2(w,-h+cut),
				Vector2(w,h-cut),Vector2(w-cut,h),Vector2(-w+cut,h),Vector2(-w,h-cut)]:
			var edge=Vector2(signf(p.x),signf(p.y))
			if absf(p.x)>w-.001: edge.y*=.41
			else: edge.x*=.41
			edge=edge.normalized()*sqrt(1.-rise*rise)
			point(Vector3(row[1],4.595+p.y,z+p.x),Vector3(rise,edge.y,edge.x),row[3])
		if count>first+8: join(count-16,8)
	cap(count-8,8,true)
