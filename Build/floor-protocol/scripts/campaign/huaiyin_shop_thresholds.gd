extends RefCounted
## Lower only the lip opposite each door. Keep both the level landing and
## the original footprint: no wedge on the parking surface or through a sill.
const Frame=preload("res://scripts/campaign/huaiyin_parcel_layout.gd")
const Paving=preload("res://scripts/campaign/huaiyin_paving.gd")
const Cut=preload("res://scripts/campaign/vent_geometry_cut.gd")
const DECK=.12453
const DEPTH=1.02
const RIMS=["B02/Asphalt_01","B02/Asphalt_02","B03/Asphalt_01"]

static func fit(map: Node3D,grades: Node3D,tile: Material):
	var ramps=Paving.new()
	var shop=pocket(ramps,Vector3(-112.8,DECK,16.8591),Vector3.BACK,.79)
	var side=pocket(ramps,Vector3(-107.2788,DECK,2.429),Vector3.RIGHT,.71)
	var wash=pocket(ramps,Vector3(-99.44222,DECK,9.344),Vector3.LEFT,.64)
	refit(map,map.get_node("Buildings/"+RIMS[0]),[shop,side])
	refit(map,map.get_node("Buildings/"+RIMS[1]),[wash])
	refit(map,map.get_node("Buildings/"+RIMS[2]),[])
	var walk=ramps.build(grades,"FuelDoorways",tile)
	var xs={}; var zs={}
	for slot in [shop,side,wash]:
		xs[slot.position.x]=slot.position.x-.0005; xs[slot.end.x]=slot.end.x+.0005
		zs[slot.position.y]=slot.position.y-.0005; zs[slot.end.y]=slot.end.y+.0005
	Paving.align_support(map,walk,xs,zs)
	diner_support(map,map.get_node("Buildings/B03/Asphalt"))
	# The small door mat lies on the shop tiles. Carpet_001 in the back
	# room, by contrast, is the load-bearing floor and keeps its body.
	var mat=map.get_node("Buildings/B02/Carpet")
	var pose=Frame.relative(map,mat)
	pose.basis=pose.basis.scaled(Vector3(1,.25,1))
	pose.origin.y=DECK+(pose.origin.y-DECK)*.25
	mat.transform=Frame.relative(map,mat.get_parent()).affine_inverse()*pose
	mat.get_node("AssetCollision").free()

static func diner_support(map: Node3D,pad: MeshInstance3D):
	# The old collision rounds each endpoint to a centimetre, differently
	# on each side of this curved edge. Use the visible pad's exact outline.
	var points=Frame.relative(map,pad)*pad.mesh.get_faces()
	for i in points.size():
		var at=points[i]
		if at.y<0 and at.x>=-93.62 and at.x<=-90.73 and at.z>=-72.27 and at.z<=-71.73:
			at.z-=.0005
			points[i]=at
	var target=pad.get_node("AssetCollision").get_child(0)
	var surface=ConcavePolygonShape3D.new()
	surface.set_faces(Frame.relative(map,target).affine_inverse()*points)
	target.shape=surface

static func pocket(ramps,lip: Vector3,front: Vector3,half: float) -> Rect2:
	var axis=Vector3(front.z,0,-front.x)
	var width=half+.4
	var rear=lip-front*DEPTH
	var toe=Vector3(lip.x,.001,lip.z)
	var a=rear-axis*width; var b=rear+axis*width
	var c=lip+axis*width; var d=lip-axis*width
	var l=toe-axis*half; var r=toe+axis*half
	ramps.quad(rear-axis*half,rear+axis*half,r,l)
	ramps.triangle(a,rear-axis*half,l); ramps.triangle(a,l,d)
	ramps.triangle(rear+axis*half,b,r); ramps.triangle(b,c,r)
	ramps.triangle(d,l,d-Vector3.UP*DECK)
	ramps.triangle(c,c-Vector3.UP*DECK,r)
	# Extend the cutter past the originally rounded outside edge only.
	c+=front*.03
	return Rect2(Vector2(a.x,a.z),Vector2(c.x-a.x,c.z-a.z)).abs()

static func subtract(poly: Array,slot: Rect2,result: Array):
	for edge in [[0,slot.position.x,1.],[0,slot.end.x,-1.],[2,slot.position.y,1.],[2,slot.end.y,-1.]]:
		var pieces=Cut.split_polygon(poly,edge[0],edge[1],edge[2])
		if pieces[1].size()>=3: result.append(pieces[1])
		poly=pieces[0]
		if poly.size()<3: break

static func refit(map: Node3D,rim: MeshInstance3D,slots: Array):
	var arrays=rim.mesh.surface_get_arrays(0)
	var points: PackedVector3Array=Frame.relative(map,rim)*arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
	var ids: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	if slots.is_empty():
		# The diner has a curved nose and a matching cut in the asphalt.
		# Ease the four existing rim stations, retaining the curve and
		# both tangents. The two centre stations meet the road directly.
		for i in points.size():
			var at=points[i]
			if at.z < -72.4: continue
			if absf(at.x+92.941)<.01 or absf(at.x+91.25)<.01: at.y=-.0033
			elif at.y>.15 and absf(at.x+93.609)<.01: at.y=.088
			elif at.y>.15 and absf(at.x+90.956)<.01: at.y=.102
			points[i]=at
	var st=SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(rim.get_active_material(0))
	for i in range(0,ids.size(),3):
		var face=[]
		for k in 3:
			var j=ids[i+k]
			face.append({"p":points[j],"uv":uv[j],"n":Vector3.UP,"c":Color.WHITE})
		var parts=[face]
		for slot in slots:
			var rest=[]
			for poly in parts: subtract(poly,slot,rest)
			parts=rest
		for poly in parts:
			for j in range(1,poly.size()-1):
				var normal: Vector3=(poly[j+1].p-poly[0].p).cross(poly[j].p-poly[0].p)
				if normal.length_squared()<.0000000001: continue
				st.set_normal(normal.normalized())
				for v in [poly[0],poly[j],poly[j+1]]:
					st.set_uv(v.uv); st.add_vertex(v.p)
	# Both the imported 100x mesh and its independently quantized body
	# are replaced in map metres. No hidden vertical face across the ramp.
	rim.transform=Frame.relative(map,rim.get_parent()).affine_inverse()
	rim.mesh=st.commit()
	var body=rim.get_node("AssetCollision")
	body.transform=Transform3D.IDENTITY
	var surface=ConcavePolygonShape3D.new(); surface.set_faces(rim.mesh.get_faces())
	body.get_child(0).shape=surface
