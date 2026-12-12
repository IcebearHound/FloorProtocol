extends RefCounted
## Folded work coat. The lower fold sits on the same palm in the world
## and the equipment viewport. Local Y is up, +Z faces the wearer.
const Parts=preload("res://scripts/campaign/phone_device.gd")
const FONT=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")

static func textile(tint: String) -> StandardMaterial3D:
	var mat=Parts.material(Color(tint))
	mat.roughness=.95
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	return mat

static func fold(parent: Node3D,at: Vector3,size: Vector3,turn: float,mat: Material) -> MeshInstance3D:
	# Octagonal creases taper into the tucked edges of each fold.
	var rim=[Vector2(-.83,1),Vector2(.85,.94),Vector2(1,.5),Vector2(.98,-.62),Vector2(.68,-1),Vector2(-.77,-1),Vector2(-1,-.41),Vector2(-1,.5)]
	var rings=[]
	for v in [-1.,-.87,-.27,.48,.91,1.]:
		var ring=PackedVector3Array()
		var tucked=absf(v)==1.
		for pt in rim:
			var x=pt.x*(.87 if tucked else 1.)+.024*sin(7*v)
			var y=pt.y*(.4 if tucked else 1.)+.08*sin(11*v+4*pt.x)
			ring.append(Vector3(x,y,v)*size*.5)
		rings.append(ring)
	var surface=SurfaceTool.new(); surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rim.size():
		var j=(i+1)%rim.size()
		for n in rings.size()-1:
			var a=rings[n]; var b=rings[n+1]
			for vertex in [a[i],a[j],b[i],b[i],a[j],b[j]]: surface.add_vertex(vertex)
		if i>0 and j>0:
			for vertex in [rings[0][0],rings[0][j],rings[0][i],rings[-1][0],rings[-1][i],rings[-1][j]]: surface.add_vertex(vertex)
	surface.generate_normals()
	var mesh=MeshInstance3D.new()
	mesh.mesh=surface.commit(); mesh.material_override=mat
	parent.add_child(mesh); mesh.position=at; mesh.rotation.y=turn
	return mesh

static func create() -> Node3D:
	var root=Node3D.new(); root.name="Held_dirty_sheet"
	var lining=textile("273534"); var canvas=textile("536963"); var seam=textile("819087")
	var copper=Parts.material(Color("cb9153"),.45)
	fold(root,Vector3(0,-.024,0),Vector3(.219,.039,.17),-.05,lining)
	fold(root,Vector3(0,.003,0),Vector3(.226,.038,.175),.016,canvas)
	Parts.block(root,Vector3(.003,.022,0),Vector3(.011,.004,.161),lining)
	Parts.block(root,Vector3(.003,.024,0),Vector3(.002,.002,.161),copper)
	Parts.block(root,Vector3(.006,.027,.053),Vector3(.009,.003,.026),copper).rotation.y=.22
	var sleeve=fold(root,Vector3(-.017,.031,-.002),Vector3(.076,.027,.19),.98,canvas)
	var cuff=fold(sleeve,Vector3(0,0,.068),Vector3(.079,.031,.042),0.,lining)
	for z in [-.01,.012]:
		Parts.block(cuff,Vector3(0,.016,z),Vector3(.067,.002,.003),seam)
	Parts.block(cuff,Vector3(-.021,.018,.003),Vector3(.009,.004,.009),copper)
	var tag=Parts.block(root,Vector3(-.05,.047,-.026),Vector3(.062,.003,.047),textile("e4d1a2"))
	tag.rotation.y=-.23
	Parts.block(tag,Vector3(-.024,.002,0),Vector3(.006,.001,.047),textile("ac442c"))
	var number=Label3D.new()
	number.font=FONT; number.font_size=58; number.pixel_size=.00065
	number.text="04"; number.outline_size=0; number.modulate=Color("252927")
	tag.add_child(number); number.position=Vector3(.004,.0035,0); number.rotation.x=-PI/2
	return root
