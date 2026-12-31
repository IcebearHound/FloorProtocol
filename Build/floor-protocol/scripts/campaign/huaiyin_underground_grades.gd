extends RefCounted
## Finish the cut v6 tunnel kit in map space. Never edit a shared imported
## resource: the shaft, platform passage and well all reuse these parts.
const Frame=preload("res://scripts/campaign/huaiyin_parcel_layout.gd")
const Sewer=preload("res://scripts/campaign/huaiyin_sewer_layout.gd")
const Paving=preload("res://scripts/campaign/huaiyin_paving.gd")
const Fittings=preload("res://scripts/campaign/residential_mesh.gd")
const NORTH_CAP=-60.375 # inside face meets the back of shaft N, behind the ladder
const FLOOR=Sewer.FLOOR
const BANK=Sewer.BANK
const HALL=-5.88637
const PLATFORM_START=23.98725
const PLATFORM_END=70.78607
const BAY_END=29.1037
const BAY_SIDE=-76.0752
const X=Vector3.AXIS_X
const Z=Vector3.AXIS_Z
const LAP=.0005
var map: Node3D
var base: Node3D
var straight_bore: Mesh

static func apply(world: Node3D):
	var builder=new()
	builder.map=world
	builder.base=world.get_node("Underground")
	builder.drainage()
	builder.shafts()
	builder.station()

# The upper stair skirt was authored down to platform level, through
# the east running bore. Keep only the part above the ceiling. Run after
# either a packed or a live layout has supplied the mirrored shell.
static func fit_upper_return(world: Node3D,wall: MeshInstance3D) -> Dictionary:
	var builder=new(); builder.map=world
	if builder.bounds(wall).position.y>= -5.37: return {}
	var collider=wall.find_children("*","CollisionShape3D",true,false)[0]
	var original={"wall":wall,"mesh":wall.mesh,"collider":collider,"shape":collider.shape}
	builder.fit(wall,func(p: Vector3,_surface: int,_lap: float):
		p.y=maxf(p.y,-5.35)
		return p)
	return original

func bounds(node: MeshInstance3D) -> AABB:
	return Frame.relative(map,node)*node.get_aabb()

# These shells have a matching triangle body in a different, unscaled frame.
# Write both from the same vertices; undo the imported B10 reflection only
# for physics. Preserve the existing body, layers, surface order, UVs and
# cut materials. Zero-area remnants at the toes of the old cuts are omitted.
func fit(node: MeshInstance3D,adjust: Callable,vault: Array=[]):
	var pose=Frame.relative(map,node)
	var inverse=pose.affine_inverse()
	var collider: CollisionShape3D=node.find_children("*","CollisionShape3D",true,false)[0]
	var local=Frame.relative(map,collider).affine_inverse()
	var flip=(local*pose).basis.determinant()<0
	var faces=PackedVector3Array()
	var mesh=ArrayMesh.new()
	for surface in node.mesh.get_surface_count():
		var crossing=surface==1 and not vault.is_empty()
		var arrays=vault if crossing else node.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
		if indices.is_empty(): indices=PackedInt32Array(range(vertices.size()))
		var support=PackedVector3Array()
		for i in vertices.size():
			if crossing:
				# The shared ridges are already fitted in map space.
				support.append(local*vertices[i])
				vertices[i]=inverse*vertices[i]
				continue
			var point=pose*vertices[i]
			vertices[i]=inverse*adjust.call(point,surface,0.)
			support.append(local*adjust.call(point,surface,LAP))
		var kept=PackedInt32Array()
		for i in range(0,indices.size(),3):
			var a=indices[i]; var b=indices[i+1]; var c=indices[i+2]
			if (vertices[b]-vertices[a]).cross(vertices[c]-vertices[a]).length_squared()<1e-14: continue
			kept.append(a); kept.append(b); kept.append(c)
			faces.append(support[a]); faces.append(support[c if flip else b]); faces.append(support[b if flip else c])
		arrays[Mesh.ARRAY_INDEX]=kept; arrays[Mesh.ARRAY_VERTEX]=vertices
		var material=node.mesh.surface_get_material(surface)
		if crossing or (material and material.resource_name in ["concrete_base","brick_modern_01"]): arrays=ring_faces(arrays)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		mesh.surface_set_material(surface,material)
	node.mesh=mesh
	var shape=ConcavePolygonShape3D.new()
	shape.backface_collision=collider.shape.backface_collision
	shape.set_faces(faces); collider.shape=shape

# Imported normals blend across the 77 cm bevel into the flat bank. The
# lime shader then projects the foot of a wall like a floor, stretching
# one texel over the whole panel. Crease the kit at its actual folds.
static func ring_faces(arrays: Array) -> Array:
	var builder=SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	builder.set_smooth_group(-1)
	for i in arrays[Mesh.ARRAY_INDEX]:
		builder.set_uv(arrays[Mesh.ARRAY_TEX_UV][i])
		if arrays[Mesh.ARRAY_COLOR]!=null: builder.set_color(arrays[Mesh.ARRAY_COLOR][i])
		builder.add_vertex(arrays[Mesh.ARRAY_VERTEX][i])
	builder.generate_normals(); builder.generate_tangents()
	return builder.commit_to_arrays()

# The two mirrored halves of one bore overlap by 2 mm. Its junction pieces
# also have slightly different bevels. Match every ring to the same profile.
static func ring(value: float,center: float) -> float:
	var offset=value-center
	if absf(offset)<.003: return center
	for radius in [Sewer.CHANNEL,Sewer.SHOULDER,Sewer.OUTER,1.4686,3.3009]:
		if absf(absf(offset)-radius)<.003: return center+signf(offset)*radius
	return value

static func tee(p: Vector3,_surface: int,_lap: float,x: float) -> Vector3:
	p.x=ring(p.x,x); p.z=ring(p.z,-6.75)
	if absf(p.y-FLOOR)<.001: p.y=FLOOR
	if absf(p.y-BANK)<.001: p.y=BANK
	return p

static func bore(p: Vector3,surface: int,lap: float,axis: int,center: float,span: Vector2,source: Vector2,side: int,lift: float) -> Vector3:
	var across=Z if axis==X else X
	p.y+=lift
	if absf(p[axis]-source.x)<.0002: p[axis]=span.x
	elif absf(p[axis]-source.y)<.0002: p[axis]=span.y
	else: p[axis]=clampf(p[axis],span.x,span.y)
	if absf(p[axis]-span.x)<.0001: p[axis]=span.x-lap
	elif absf(p[axis]-span.y)<.0001: p[axis]=span.y+lap
	p[across]=ring(p[across],center)
	if absf(p[across]-center)<.0001: p[across]-=side*lap
	if absf(p.y-BANK)<.0002: p.y=BANK
	if absf(p.y-FLOOR)<.0002: p.y=FLOOR
	# The bathroom saw cut stopped 20 mm above the channel. Terminate its
	# low strip at the toe, not across the perpendicular paving.
	if absf(p.y-FLOOR-.02)<.0002:
		p.y=FLOOR; p[across]=center+side*Sewer.CHANNEL
	if axis==Z and center==0 and absf(p.y-BANK-.015)<.0002 and absf(p.z+55.5)<1.601:
		p.y=BANK-.002
	if surface==0 and axis==Z and center==0 and absf(absf(p.z-Sewer.BRANCH_Z)-1.5)<.001:
		p.z=Sewer.BRANCH_Z+signf(p.z-Sewer.BRANCH_Z)*Sewer.HALF_CROSSING
	return p

# The original rectangular cuts stop below the crown. Reuse the intact
# Serwers_009 brick profile, not the clipped triangles above either lintel.
# Equal bores meet on |x| = |z - branch| at every course, right up to the
# apex. The through panel supplies two arms; each side panel supplies one.
func crossing_vault(node: MeshInstance3D,axis: int,center: float,ends: Array) -> Array:
	var pose=Frame.relative(map,node)
	var midpoint=(pose*straight_bore.get_aabb()).get_center()[axis]
	var across=X if axis==Z else Z
	var junction=Sewer.BRANCH_Z if axis==Z else 0.
	var source=straight_bore.surface_get_arrays(1)
	var points: PackedVector3Array=pose*source[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array=source[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array=source[Mesh.ARRAY_INDEX] if source[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
	if indices.is_empty(): indices=PackedInt32Array(range(points.size()))
	# U runs along this kit. Keep the same brick lengths on the short
	# haunches as at the crown, including before the campaign lime wash.
	var rate=0.
	for i in points.size():
		var run_length=points[i][axis]-points[0][axis]
		if absf(run_length)>1.:
			rate=(uv[i].x-uv[0].x)/run_length
			break
	var wall=SurfaceTool.new()
	wall.begin(Mesh.PRIMITIVE_TRIANGLES)
	for end in ends:
		var direction=signf(end-junction)
		for i in indices:
			var p=points[i]
			p[across]=ring(p[across],center)
			if absf(p.y-BANK)<.0002: p.y=BANK
			if (p[axis]-midpoint)*direction>0:
				p[axis]=end
			else:
				# Lap opposing cuts by half a millimetre at the 3 km map origin.
				p[axis]=junction+direction*(absf(p[across]-center)-LAP)
			wall.set_uv(uv[i]+Vector2(rate*(p[axis]-points[i][axis]),0))
			wall.add_vertex(p)
	return wall.commit_to_arrays()

func section(node: MeshInstance3D,axis: int,center: float,span: Vector2,lift=0.):
	var old=bounds(node)
	var side=signf(old.get_center()[Z if axis==X else X]-center)
	var vault=[]
	if axis==Z and center==0. and span.x<Sewer.BRANCH_Z and span.y>Sewer.BRANCH_Z:
		vault=crossing_vault(node,axis,center,[span.x,span.y])
	elif axis==X and center==Sewer.BRANCH_Z:
		if is_equal_approx(span.x,Sewer.BRANCH_CUT): vault=crossing_vault(node,axis,center,[span.y])
		elif is_equal_approx(span.y,-Sewer.BRANCH_CUT): vault=crossing_vault(node,axis,center,[span.x])
	fit(node,bore.bind(axis,center,span,Vector2(old.position[axis],old.end[axis]),int(side),lift),vault)

# Assign one seam per adjoining pair rather than laying another floor over
# several metres of overlap. Only the end rows move; shaft cuts stay fixed.
func run(parent: String,axis: int,center: float,start: float,finish: float):
	var pieces=[]
	for node in base.get_node(parent).get_children():
		if not node is MeshInstance3D or node.mesh.get_surface_count()!=2: continue
		var box=bounds(node)
		if box.end[axis]<=start or box.position[axis]>=finish: continue
		pieces.append([box.position[axis],box.end[axis],node])
	pieces.sort_custom(func(a,b): return a[0]<b[0])
	assert(pieces.size()%2==0)
	var edge=start
	for i in range(0,pieces.size(),2):
		var next=finish if i+2==pieces.size() else (pieces[i][1]+pieces[i+2][0])*.5
		if axis==Z and pieces[i][0]<Sewer.BRANCH_Z and pieces[i][1]>Sewer.BRANCH_Z:
			# Keep the whole mitred arch on this panel.
			next=Sewer.BRANCH_Z+3.8
		for k in [i,i+1]:
			section(pieces[k][2],axis,center,Vector2(edge,next))
		edge=next

func drainage():
	var junction=base.get_node("Serwers_001")
	var workshop=base.get_node("AuthoredCutPart12")
	var bath=base.get_node("HouseBathroomBranches")
	straight_bore=bath.get_node("AuthoredCutPart2").mesh
	var middle=bounds(junction); var spur=bounds(workshop)
	fit(junction,tee.bind(0.)); fit(workshop,tee.bind(-55.))
	# Both west runs already reach the workshop tee. The four short
	# adapters were entirely inside them, including their walls and roofs.
	for i in range(13,17): base.get_node("AuthoredCutPart"+str(i)).free()
	var west=bounds(base.get_node("AuthoredCutPart10")).position.x
	var north=bounds(base.get_node("Serwers_008")).position.z
	var south=bounds(base.get_node("AuthoredCutPart8")).end.z
	for key in ["AuthoredCutPart10","AuthoredCutPart11"]:
		section(base.get_node(key),X,-6.75,Vector2(west,middle.position.x),-.005)
	for key in ["Serwers_008","AuthoredCutPart7"]:
		section(base.get_node(key),Z,0.,Vector2(north,middle.position.z),-.005)
	for key in ["AuthoredCutPart8","AuthoredCutPart9"]:
		section(base.get_node(key),Z,0.,Vector2(middle.end.z,south),-.005)
	run("ue0",X,-6.75,-137.65,spur.position.x)
	run("ue0",X,-6.75,spur.end.x,west)
	run("ue1",Z,0.,NORTH_CAP,north)
	run("ue3",Z,0.,south,59.9)
	for key in ["Serwers_009","AuthoredCutPart47"]:
		section(base.get_node("MineWorkshop/"+key),Z,-55.,Vector2(spur.end.z,-.25))
	var first=bounds(bath.get_node("AuthoredCutPart4")).position.x
	var last=bounds(bath.get_node("AuthoredCutPart13")).end.x
	run("HouseBathroomBranches",X,Sewer.BRANCH_Z,first,-Sewer.BRANCH_CUT)
	run("HouseBathroomBranches",X,Sewer.BRANCH_Z,Sewer.BRANCH_CUT,last)
	# The arch is 6.602 m across. Carry the end masonry past both
	# spring lines, the crown and the invert without moving its front face.
	for key in ["ServiceEndWall_3","ServiceEndWall_4"]:
		resize_block(bath.get_node(key),Vector3(.14,6.36,6.70))

static func resize_block(part: MeshInstance3D,size: Vector3):
	var block=part.mesh.duplicate() as BoxMesh
	block.size=size
	part.mesh=block
	var solid=BoxShape3D.new()
	solid.size=size
	part.get_node("AssetCollision").get_child(0).shape=solid

func shafts():
	# The 1.10 m throat cuts the crown at -3.807 ... -3.933. Seat
	# the curb just below that cut, not 1.54 m down inside the bore.
	const TOE=-3.97
	for shaft in map.get_node("AccessShafts").get_children():
		var ladder=shaft.get_node_or_null("AlignedLadder")
		if not ladder: continue
		var lid=shaft.get_node("CoverHinge")
		var street=lid.get_meta("cover_type")=="manhole"
		var top=lid.position.y-(.02 if street else .0565)
		for i in 4:
			var wall=shaft.get_node("ShaftLining_"+str(i))
			var size=wall.mesh.size
			size.y=top-TOE
			if i<2: size.z=1.34
			wall.position.y=(top+TOE)*.5
			resize_block(wall,size)
		# Use the ladder frame: the back wall is always local X=-.55.
		# Leave the rung faces and the climb path completely unobstructed.
		var mount=Fittings.new()
		var iron=Color("49454a")
		for side in [-1.,1.]:
			var z=side*.418
			mount.box(Vector3(-.384,-.014,z),Vector3(.18,.036,.14),iron,Fittings.METAL)
			if street:
				var seat=lid.position.y-ladder.position.y-.012
				mount.box(Vector3(side*.578,seat,0),Vector3(.056,.024,1.212),iron,Fittings.METAL)
				mount.box(Vector3(0,seat,side*.578),Vector3(1.10,.024,.056),iron,Fittings.METAL)
			for y in [6.32,8.1,9.8]:
				mount.box(Vector3(-.544,y,z),Vector3(.026,.17,.13),iron,Fittings.METAL)
				mount.box(Vector3(-.464,y,z),Vector3(.154,.07,.065),iron,Fittings.METAL)
		mount.mount(shaft,"LadderAnchors",1,0.).transform=ladder.transform

# Retiring House B removes its shaft, not the accessible tunnel below.
# Fit the adjoining uncut profile to these same two nodes and their bodies.
static func close_house_b_shaft(world: Node3D):
	var builder=new(); builder.map=world
	var branch=world.get_node("Underground/HouseBathroomBranches")
	for i in [13,14]:
		var end=branch.get_node("AuthoredCutPart"+str(i))
		var box=builder.bounds(end)
		end.mesh=branch.get_node("AuthoredCutPart"+str(i-2)).mesh
		builder.section(end,X,Sewer.BRANCH_Z,Vector2(box.position.x,box.end.x))

# Start from the straight pair, not the adjacent A02 shaft: copying that
# pair left a second hole through the vault, 1.82 m short of the lift.
static func well_extension(world: Node3D,parent: Node3D,branch: Node3D) -> Array:
	var builder=new(); builder.map=world
	var end=builder.bounds(branch.get_node("AuthoredCutPart4")).position.x
	var span=Vector2(end-6.67,end)
	var panels=[]
	for key in ["AuthoredCutPart2","AuthoredCutPart3"]:
		var source=branch.get_node(key)
		var part=source.duplicate()
		parent.add_child(part); part.global_transform=source.global_transform
		part.position.x+=(span.x+span.y)*.5-builder.bounds(part).get_center().x
		builder.section(part,X,Sewer.BRANCH_Z,span)
		panels.append(part)
	return panels

static func threshold(p: Vector3,_surface: int,_lap: float) -> Vector3:
	# The cached wall cuts leave a 15 mm tile sill plus the whole underside
	# of each wall coplanar with the passage.
	if p.y<BANK+.016: p.y=BANK-.005
	return p

static func platform(p: Vector3,surface: int,lap: float,left: float,right: float,last: bool) -> Vector3:
	if absf(p.x-left)<.001: p.x=left-lap
	if absf(p.x-right)<.021: p.x=right+lap
	if absf(p.x-BAY_END)<.001: p.x=BAY_END
	if absf(p.z-BAY_SIDE)<.001: p.z=BAY_SIDE
	if absf(p.y-FLOOR)<.0002: p.y=FLOOR
	if absf(p.z+77.7661)<.0003: p.z=-77.7661
	if absf(p.z+78.529)<.0003: p.z=-78.529
	if absf(p.y-HALL-.015)<.0003 and p.x< -11.69 and absf(p.z+74)<1.401:
		p.y=HALL-.003
	# Recess just the last metre of the rail lip and warning strip for
	# the service landing. Leave the rest of the platform and cap intact.
	if last and p.x>70.3 and (surface==1 or (surface==0 and p.z< -78.52)):
		p.x-=1.1
	return p

func station():
	var service=base.get_node("MetroLayoutStudy")
	for leg in ["ServiceGallery","StairApproach"]:
		fit(service.get_node(leg+"/Wall1"),threshold)
	var enclosure=base.get_node("MetroEnclosure")
	var station_root=base.get_node("B10")
	# St_03 already reaches the bottom riser. The second slab covered its
	# tiles, and the spare bay was larger than the rectangular opening.
	enclosure.get_node("StairArrivalFloor").free()
	var bay=enclosure.get_node("UnusedBayFloor")
	Paving.align_edges(map,bay,{23.9872:PLATFORM_START,29.4185:BAY_END},{-76.28:BAY_SIDE})
	Paving.lap_support(map,bay)
	# Double-sided shading on these reflected imports flips the normal on
	# the visible side. Light the tread and the infill from the same side.
	var stairs=station_root.get_node("Stairs").get_active_material(0).duplicate()
	stairs.cull_mode=BaseMaterial3D.CULL_BACK
	for name in ["Stairs","Stairs_01"]: station_root.get_node(name).set_surface_override_material(0,stairs)
	var warning=station_root.get_node("St").get_active_material(1).duplicate()
	warning.cull_mode=BaseMaterial3D.CULL_BACK
	var deck=stairs.duplicate()
	deck.uv1_triplanar=true; deck.uv1_world_triplanar=true
	deck.uv1_scale=Vector3.ONE*.5
	bay.material_override=deck
	var names=["St_03","St_02","St_01","St"]
	var seams=[-INF,PLATFORM_START,41.6056,54.10754,PLATFORM_END]
	for i in names.size():
		var piece=station_root.get_node(names[i])
		fit(piece,platform.bind(seams[i],seams[i+1],i==3))
		piece.set_surface_override_material(0,deck)
		piece.set_surface_override_material(1,warning)

	# Fit the full 1.20 m track-side walk outside the coach's swept gauge
	# before any story, culling or decoration pass takes its measurements.
	for key in ["MaintenanceLanding","ServiceToPlatformGrade","TunnelServiceLedge"]:
		var item=enclosure.get_node(key)
		var pose=Frame.relative(map,item)
		pose.origin.z+=-79.276-bounds(item).position.z
		item.transform=Frame.relative(map,enclosure).affine_inverse()*pose
	var landing=enclosure.get_node("MaintenanceLanding")
	Paving.align_edges(map,landing,{bounds(landing).end.x:PLATFORM_END},{bounds(landing).end.z:-77.7661})
	Paving.lap_support(map,landing)
	landing.material_override=service.get_node("ServiceGallery/Floor").get_active_material(0)
