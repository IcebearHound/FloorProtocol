extends SceneTree
## Authoring tool, never run during loading. All branch sockets come from
## the local trees. Bake one render mesh, not forty-three simulations.
const PACK="res://huaiyin_v6/map/prefabs/tree.tscn"
const BUNCH=1630
const TIPS=135
var rng=RandomNumberGenerator.new()
var vertices=PackedVector3Array()
var normals=PackedVector3Array()
var shades=PackedColorArray()
var uvs=PackedVector2Array()
var triangles=PackedInt32Array()
var near=PackedInt32Array()
var middle=PackedInt32Array()
var far=PackedInt32Array()
var anchors=PackedVector3Array()
var starts=PackedInt32Array()
var leaflets=0
var ribs=0

func _initialize(): call_deferred("grow")
func grow():
	var output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if output.is_empty(): quit(2); return
	rng.seed=736190
	var tree=load(PACK).instantiate()
	var canopy=PackedVector3Array()
	var wood=PackedVector3Array()
	for node in tree.get_children():
		if not node is MeshInstance3D: continue
		var mesh: ArrayMesh=node.mesh
		var points: PackedVector3Array=mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		if points.size()==TIPS*BUNCH: canopy=points
		else:
			for point in points:
				if point.y>=2.9: wood.append(point)
	tree.free()
	if canopy.is_empty() or wood.is_empty(): quit(1); return
	for i in TIPS:
		var group=canopy.slice(i*BUNCH,(i+1)*BUNCH)
		var bounds=AABB(group[0],Vector3.ZERO)
		for point in group: bounds=bounds.expand(point)
		if bounds.size.distance_to(Vector3.ONE*.66)>.026: quit(1); return
		var at=bounds.get_center()
		var base=wood[0]
		for point in wood:
			if point.distance_squared_to(at)<base.distance_squared_to(at): base=point
		anchors.append(at)
		starts.append(vertices.size())
		spray(at,base,i)
	var channels=[]
	channels.resize(Mesh.ARRAY_MAX)
	channels[Mesh.ARRAY_VERTEX]=vertices
	channels[Mesh.ARRAY_NORMAL]=normals
	channels[Mesh.ARRAY_COLOR]=shades
	channels[Mesh.ARRAY_TEX_UV]=uvs
	channels[Mesh.ARRAY_INDEX]=triangles
	# Error in metres, evaluated separately for every lens. The first two
	# tiers only drop the inner fold / simplify the leaf outline. Beyond
	# reading distance each shoot still has its own ruffled silhouette.
	var lods={.014:near,.031:middle,.092:far}
	var mesh=ArrayMesh.new()
	mesh.resource_name="槐荫路 • 07"
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,channels,[],lods)
	mesh.set_meta("sockets",anchors)
	mesh.set_meta("shoots",starts)
	mesh.set_meta("leaf_count",leaflets)
	mesh.set_meta("rachis_count",ribs)
	print("STREET_TREE tips=",anchors.size()," ribs=",ribs," leaves=",leaflets," vertices=",vertices.size()," bounds=",mesh.get_aabb()," tris=",[triangles.size()/3,near.size()/3,middle.size()/3,far.size()/3])
	var result=ResourceSaver.save(mesh,output.path_join("tree-canopy-lod.res"),ResourceSaver.FLAG_COMPRESS)
	quit(0 if result==OK and mesh.get("_surfaces")[0].lods.size()==6 else 1)

func _v(at: Vector3,n: Vector3,c: Color,uv: Vector2):
	vertices.append(at); normals.append(n.normalized())
	shades.append(c); uvs.append(uv)

# Carry three authored signals for the street shader: light within the
# crown, local age of a shoot, and mobility. Alpha is the vein/wood mask.
func rod(a: Vector3,b: Vector3,width: float,end: float,weight: float,flex: float,stem: bool):
	var axis=(b-a).normalized()
	var across=axis.cross(Vector3.RIGHT if absf(axis.y)>.85 else Vector3.UP).normalized()
	var k=vertices.size()
	for i in 3:
		var side=across.rotated(axis,TAU*i/3.)
		_v(a+side*width,side,Color(.56,.23,weight,0),Vector2.ZERO)
		_v(b+side*end,side,Color(.68,.3,flex,0),Vector2.ONE)
	for i in 3:
		var j=k+2*i
		var h=k+2*((i+1)%3)
		var tile=PackedInt32Array([j,h,j+1,h,h+1,j+1])
		triangles.append_array(tile)
		near.append_array(tile)
		if not stem or i!=2: middle.append_array(tile)
		if not stem: far.append_array(tile)

func spray(at: Vector3,root_at: Vector3,i: int):
	var outward=(at-Vector3(.08,4.24,.07)).normalized()
	var angle=i*2.39996
	var lateral=Vector3(cos(angle),0,sin(angle))
	var nudge=rng.randf_range(-.135,.24)
	var hub=at+outward*nudge+lateral*.115
	hub.y+=rng.randf_range(-.18,.22)
	var spur=hub.lerp(root_at,.54)+Vector3.UP*rng.randf_range(.03,.18)+lateral*.075
	rod(root_at,spur,.025,.016,0.,.18,false)
	rod(spur,hub,.017,.008,.18,.42,false)
	var tangent=outward.cross(Vector3.RIGHT if absf(outward.y)>.85 else Vector3.UP).normalized()
	var age=rng.randf()
	var count=rng.randi_range(4,6)
	var reach=rng.randf_range(.89,1.3)
	var exposure=clampf((hub.y-2.9)*.165+.36*Vector2(hub.x,hub.z).length()+nudge,.06,1.)
	for j in count:
		var dir=tangent.rotated(outward,angle+TAU*j/count)
		var bend=rng.randf_range(-.54,.28)
		var axis=(dir+outward*rng.randf_range(.14,1.26)+Vector3.UP*bend).normalized()
		var across=axis.cross(Vector3.UP if absf(axis.y)<.96 else Vector3.BACK).normalized().rotated(axis,rng.randf_range(-.99,.99))
		var run=reach*rng.randf_range(.27,.47)
		compound(hub,axis,across,run,exposure,age)

func compound(hub: Vector3,axis: Vector3,across: Vector3,run: float,light: float,age: float):
	var tip=hub+axis*run
	var size=clampf(run*.32,.102,.146)
	var n=across.cross(axis).normalized()
	if n.y<0: n=-n
	var pairs=rng.randi_range(4,5)
	rod(hub,tip,.0064,.003,.42,.85,true)
	ribs+=1
	var reach=PackedInt32Array()
	var end_leaf=0
	for j in pairs:
		for side in [-1.,1.]:
			var along=(.53+j+side*.096)/pairs
			var start=hub.lerp(tip,along)
			var spoke=(axis*(.29+.48*along)+side*across+n*rng.randf_range(-.34,.47)).normalized()
			var width=n.cross(spoke).normalized()
			var span=size*rng.randf_range(.77,1.17)
			var k=vertices.size()
			leaf(start,spoke*span,width*span*.30,n,light,age,along)
			if j==1 or j==pairs-1: reach.append(k+3)
	end_leaf=vertices.size()
	leaf(tip,axis*size,across*size*.31,n,light,age,1.)
	# Fold the whole feather into two short fans. All six corners are
	# real tips, so no hidden proxy vertices expand the culling bounds.
	var start_leaf=end_leaf-2*pairs*7
	var left=reach[0]; var right=reach[1]
	var tail=reach[2]; var head=reach[3]
	far.append_array(PackedInt32Array([start_leaf,left,end_leaf,start_leaf,end_leaf,right,left,tail,end_leaf+3,right,end_leaf+3,head,left,end_leaf+3,end_leaf,right,end_leaf,end_leaf+3]))

func leaf(at: Vector3,axis: Vector3,width: Vector3,n: Vector3,light: float,age: float,along: float):
	var k=vertices.size()
	var crown=(at-Vector3(.03,4.1,.1)).normalized()
	var face=(n*.69+crown*.71+Vector3.UP*.32).normalized()
	var brightness=clampf(.39*light+.24*along+rng.randf_range(.04,.41),0.,1.)
	var tone=clampf(age*.65+rng.randf_range(-.12,.49),.0,1.)
	var ride=.42+along*.43
	var bow=n*axis.length()*.11
	var bend=width.normalized()*.29
	var curl=-Vector3.UP*axis.length()*rng.randf_range(.04,.32)
	_v(at,face,Color(brightness*.83,tone,ride),Vector2(0,0))
	_v(at+axis*.31-width+bow,face-bend,Color(brightness,tone,ride+.04),Vector2(-1,.31))
	_v(at+axis*.72-width*.66+bow+curl*.45,face-bend,Color(brightness,tone,ride+.09),Vector2(-.68,.72))
	_v(at+axis+curl,face-Vector3.UP*.2,Color(minf(brightness+.14,1.),tone,ride+.15),Vector2(0,1))
	_v(at+axis*.72+width*.67+bow+curl*.45,face+bend,Color(brightness,tone,ride+.09),Vector2(.68,.72))
	_v(at+axis*.31+width+bow,face+bend,Color(brightness,tone,ride+.04),Vector2(1,.31))
	_v(at+axis*.46+bow*1.66,face,Color(brightness,tone,ride+.067),Vector2(0,.46))
	for j in 6:
		triangles.append(k+j); triangles.append(k+6); triangles.append(k+(j+1)%6)
	near.append_array(PackedInt32Array([k,k+1,k+5,k+1,k+2,k+5,k+2,k+4,k+5,k+2,k+3,k+4]))
	middle.append_array(PackedInt32Array([k,k+1,k+3,k,k+3,k+5]))
	leaflets+=1
