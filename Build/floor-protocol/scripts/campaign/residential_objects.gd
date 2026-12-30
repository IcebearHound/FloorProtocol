extends "res://scripts/campaign/residential_mesh.gd"
## Shared stoneware, textiles and stationery. Positions refer to the surface
## supporting an object; +Z faces the reader.
const CLAY=Color("b95d40")
const JADE=Color("69948a")
const NAVY=Color("354957")

# Only triangle data crosses the worker boundary. Prepared packages already
# contain the immutable mesh, with surfaces in the same finish order.
func cut_pattern() -> Dictionary:
	var faces={}
	for finish in sections:
		faces[finish]=sections[finish].commit_to_arrays()
	return faces

func pattern_mesh(faces: Dictionary) -> ArrayMesh:
	var mesh=ArrayMesh.new()
	for finish in faces:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,faces[finish])
		mesh.surface_set_material(mesh.get_surface_count()-1,surface(finish))
	return mesh

func mount_pattern(parent: Node3D,key: String,faces: Dictionary,layer=1) -> MeshInstance3D:
	if not faces.has("mesh"):
		return mount_mesh(parent,key,pattern_mesh(faces),layer)
	# Keep sampler and lighting edits local to this map, not the cached mesh.
	var mesh: ArrayMesh=faces.mesh
	var node=mount_mesh(parent,key,mesh,layer)
	for i in mesh.get_surface_count():
		node.set_surface_override_material(i,mesh.surface_get_material(i).duplicate())
	return node

func book(at: Vector3,tint: Color,angle: float,scale=1.):
	var rot=Basis(Vector3.UP,angle)
	var size=Vector3(.2,.034,.264)*scale
	box(at+Vector3.UP*size.y*.5,size*.96,IVORY,PAINT,rot)
	for y in [.001,.034]:
		box(at+Vector3.UP*y*scale,Vector3(.204,.003,.268)*scale,tint,PAINT,rot)
	box(at+rot*Vector3(-.1,.017,0)*scale,Vector3(.009,.034,.267)*scale,tint,PAINT,rot)
	for z in [-.089,-.078,.081]:
		box(at+rot*Vector3(-.098,.035,z)*scale,Vector3(.024,.002,.004)*scale,BRASS,METAL,rot)
	box(at+rot*Vector3(.043,.036,-.058)*scale,Vector3(.065,.001,.068)*scale,IVORY,PAINT,rot)
	for x in [.026,.041,.056]:
		box(at+rot*Vector3(x,.037,-.059)*scale,Vector3(.005,.001,.049)*scale,tint,PAINT,rot)

func mug(at: Vector3,tint: Color,angle=0.):
	var rot=Basis(Vector3.UP,angle)
	turn(at,[Vector2(.036,0),Vector2(.047,.013),Vector2(.05,.111),Vector2(.045,.111),Vector2(.041,.013),Vector2(0,.013)],tint,GLAZE)
	turn(at,[Vector2(.0503,.094),Vector2(.0504,.099)],IVORY,GLAZE)
	var handle=[]
	for i in 10:
		var a=PI*i/9.
		handle.append(at+rot*Vector3(.044+.032*sin(a),.061+.034*cos(a),0))
	tube(handle,.006,tint,GLAZE)

func bouquet(at: Vector3):
	var old=pose
	pose.origin=at
	turn(Vector3.ZERO,[Vector2(.061,0),Vector2(.072,.016),Vector2(.086,.153),Vector2(.081,.187),Vector2(.04,.247),Vector2(.038,.291),Vector2(.045,.307),Vector2(.031,.307),Vector2(.028,.254)],IVORY,GLAZE,32)
	turn(Vector3.ZERO,[Vector2(.083,.12),Vector2(.086,.14)],JADE,GLAZE,32)
	for j in 7:
		var axis=Basis(Vector3.UP,2.4*j)
		var head=axis*Vector3(.059+.023*(j%3),.49+.034*j,0)
		var stem=axis*Vector3(.017,.286,0)
		rod(stem,head,.003,JADE,PAINT,6)
		var leaf=stem.lerp(head,.24)
		soft(leaf+axis*Vector3(.042,.021,0),Vector3(.118,.009,.041),.02,JADE,PAINT,axis*Basis(Vector3.BACK,.5))
		var normal=axis*Basis(Vector3.BACK,-1.05)
		var pink=Color("c66867") if j%2 else Color("e8ab89")
		for i in 6:
			var petal=normal*Basis(Vector3.UP,TAU*i/6.)
			var p=head+petal*Vector3(.024,.008,0)
			turn(p,[Vector2(.013,-.007),Vector2(.018,0),Vector2(.012,.006),Vector2(0,.007)],pink,PAINT,8,petal*Basis(Vector3.BACK,.47))
		turn(head,[Vector2(.015,0),Vector2(.012,.018),Vector2(0,.021)],BRASS,PAINT,10,normal)
	pose=old

func pot(at: Vector3,tint: Color,s=1.):
	var previous=pose
	pose*=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*s),at)
	turn(Vector3.ZERO,[Vector2(.085,0),Vector2(.091,.015),Vector2(.115,.146),Vector2(.121,.148),Vector2(.121,.173),Vector2(.106,.173),Vector2(.1,.146)],tint,GLAZE)
	turn(Vector3.ZERO,[Vector2(.11,.154),Vector2(0,.154)],Color("423229"))
	# Creased leaves turn and droop at different heights around the stem.
	for i in 17:
		var rot=Basis(Vector3.UP,i*2.4)
		var h=.185+.012*i
		var spread=.29-.012*i
		var tint_leaf=Color("497a54").lerp(Color("a5ad65"),.5+.45*sin(i*17.))
		use(CLOTH)
		for j in 8:
			var t=j/7.
			var width=.039*pow(sin(PI*t),.72) if j>0 and j<7 else .001
			for side in [-1,0,1]:
				var p=Vector3(spread*t,.15+h*(sin(2.43*t)+.11*t)+absf(side)*width*.38,side*width)
				point(rot*p,rot*Vector3(-h*2.43*cos(2.43*t),spread,-.05*side).normalized(),tint_leaf.darkened(.19 if side==1 else .0))
			if j>0: join(count-6,3,false)
	pose=previous

func cushion(at: Vector3,tint: Color,turn_angle: float):
	var rot=Basis(Vector3.UP,turn_angle)*Basis(Vector3.RIGHT,-.21)
	soft(at,Vector3(.435,.425,.187),.082,tint,CLOTH,rot,.067)
	for side in [-1,1]:
		rod(at+rot*Vector3(-.14,.064*side,.093),at+rot*Vector3(.14,.064*side,.093),.003,IVORY,CLOTH)
	soft(at+rot*Vector3(0,0,.094),Vector3(.081,.081,.005),.002,IVORY,CLOTH,rot*Basis(Vector3.BACK,.785))

func runner(at: Vector3,span: Vector2,tint: Color):
	# Flat woven border and stepped lozenges, above the floor but below
	# the furniture feet. All ornament shares the same cloth draw.
	soft(at+Vector3.UP*.004,Vector3(span.x,.009,span.y),.013,tint,CLOTH)
	for side in [-1,1]:
		for j in 3:
			var off=[.04,.078,.13][j]
			var w=[.014,.032,.009][j]
			var color=IVORY if j!=1 else tint.darkened(.49)
			box(at+Vector3(0,.009,side*(span.y/2-off)),Vector3(span.x-2*off+w,.001,w),color,CLOTH)
			box(at+Vector3(side*(span.x/2-off),.009,0),Vector3(w,.001,span.y-2*off-w),color,CLOTH)
		for j in 29:
			var z=span.y*((j+.5)/29.-.5)
			box(at+Vector3(side*(span.x/2+.022),.001,z),Vector3(.05,.004,.011),IVORY,CLOTH)
	var diamond=Basis(Vector3.UP,PI*.25)
	for i in range(-2,3):
		for j in range(-1,2):
			var pos=at+Vector3(i*(span.x-.28)/5,.009,j*(span.y-.28)/3)
			var r=minf((span.x-.28)/5,(span.y-.28)/3)*.59
			box(pos,Vector3(r,.002,r),tint.darkened(.32),CLOTH,diamond)
			box(pos+Vector3.UP*.0017,Vector3(r*.68,.002,r*.68),IVORY if (i+j)%2==0 else tint.lightened(.21),CLOTH,diamond)
			box(pos+Vector3.UP*.003,Vector3(r*.45,.002,r*.45),tint,CLOTH,diamond)

func pillowcase(at: Vector3,size: Vector3,tint: Color,angle: float):
	# Rounded rectangular sections: compressed piping at the middle, then
	# a curved crown. The coloured rows follow the seam instead of hovering.
	var rot=Basis(Vector3.BACK,angle)
	var h=size*.5
	use(CLOTH)
	var start=count
	for section in [[.43,-.94],[.86,-.69],[.97,-.27],[1.,-.036],[1.,.036],[.97,.27],[.88,.62],[.72,.86],[.42,.98],[.21,1.]]:
		for i in 48:
			var a=TAU*i/48.
			var x=cos(a); var z=sin(a)
			var edge=pow(pow(x,10.)+pow(z,10.),-.1)
			var p=Vector3(x*edge*section[0],section[1],z*edge*section[0])
			var n=Vector3(pow(p.x,9.),p.y,pow(p.z,9.)).normalized()
			var cloth=tint if absf(p.y)<.05 else IVORY
			point(at+rot*(p*h),rot*n,cloth)
		if count>start+48: join(count-96,48)
	cap(start,48,false); cap(count-48,48,true)

func throw_over(at: Vector3,width: float,length: float,tint: Color,yaw=0.):
	# A continuous woven strip with curved returns down the two sides.
	var rot=Basis(Vector3.UP,yaw)
	var edges=[0.,.053,.085,.12,.17,.185,.5,.815,.83,.88,.915,.947,1.]
	var trail=[Vector3(-width/2-.009,-.247,0),Vector3(-width/2-.001,-.056,0),Vector3(-width/2+.009,-.009,0)]
	for i in 21: trail.append(Vector3((width-.073)*(i/20.-.5),0,0))
	for i in range(2,-1,-1): trail.append(trail[i]*Vector3(-1,1,1))
	use(CLOTH)
	for j in range(1,edges.size()):
		var c=IVORY if j in [2,4,9,11] else tint.darkened(.3) if j in [3,10] else tint
		for i in trail.size():
			var p=trail[i]
			var normal=Vector3.UP
			if i<3 or i>=trail.size()-3: normal=Vector3(signf(p.x),.11 if p.y<-.05 else .76,0).normalized()
			for t in [edges[j-1],edges[j]]:
				var q=p+Vector3(.006*sin(9*t+p.x),.012+.005*sin(18*p.x+6*t),length*(t-.5)+.013*sin(5*p.x))
				point(at+rot*q,rot*normal,c)
			if i>0:
				tri(count-4,count-2,count-1); tri(count-4,count-1,count-3)

func towel(at: Vector3,tint: Color,yaw=0.):
	var old=pose
	pose*=Transform3D(Basis(Vector3.UP,yaw),at)
	for side in [-1,1]:
		var p=Vector3(.31*side,0,0)
		rod(p,p+Vector3.BACK*.104,.014,BRASS)
		rod(p,p+Vector3.BACK*.018,.036,INK)
	rod(Vector3(-.334,0,.102),Vector3(.334,0,.102),.014,BRASS)
	var heights=[.019,-.009,-.408,-.431,-.445,-.489,-.522]
	use(CLOTH)
	for i in range(1,heights.size()):
		for j in 21:
			var x=.018*j-.24
			var angle=j*PI*.31
			for y in [heights[i-1],heights[i]]:
				var p=Vector3(x,y,.131+.012*sin(angle)+.011*y)
				point(p,Vector3(-.57*cos(angle),.012,1).normalized(),IVORY if i in [3,5] else tint)
			if j>0: join(count-4,2,false)
	soft(Vector3(-.06,.009,.108),Vector3(.365,.032,.068),.014,tint,CLOTH)
	pose=old

func print_frame(at: Vector3,size: float,tint: Color,seed: int,yaw=0.):
	# A small series of cut-paper river views, in the palette of the
	# house's ferry print. No quest markings or emissive illustration.
	var old=pose
	pose*=Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*size),at)
	box(Vector3(0,0,.021),Vector3(1,.656,.044),Color("b8865b"),WOOD)
	box(Vector3(0,0,.045),Vector3(.953,.605,.009),IVORY)
	box(Vector3(0,0,.051),Vector3(.825,.49,.006),Color("e2d1b1"))
	var sun=Vector3(-.205+.08*seed,.096,.055)
	turn(sun,[Vector2(.092,0),Vector2(0,0)],CLAY,PAINT,36,Basis(Vector3.RIGHT,PI*.5))
	for j in 3:
		use(PAINT)
		var c=tint.lerp(IVORY,.43-j*.205)
		for i in 31:
			var x=.82*(i/30.-.5)
			var y=.03-.083*j+.061*sin(x*(7.+j)+seed+2*j)+.017*cos(x*31.+j)+.007*sin(i*7.)
			var z=.057+.002*j
			point(Vector3(x,y,z),Vector3.BACK,c)
			point(Vector3(x,-.243,z),Vector3.BACK,c)
			if i>0:
				tri(count-4,count-2,count-1); tri(count-4,count-1,count-3)
	for i in 6:
		box(Vector3(sun.x+.041*sin(i*7.),-.155-.013*i,.064),Vector3(.139-i*.014,.004,.002),BRASS)
	pose=old
