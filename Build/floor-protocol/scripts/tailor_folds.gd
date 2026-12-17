extends RefCounted
## Cloth, hems and turned cuffs are stitched into a single surface per item.
## UVs stay on the unprinted flax strip of the clinic's cotton atlas.
const WEAVE=preload("res://assets/fieldwork/clinic_linen.png")
const TICKET=preload("res://assets/fieldwork/washer_stub.png")
const BRASS=preload("res://assets/fieldwork/old_brass.png")
var cloth=SurfaceTool.new()
var snaps=SurfaceTool.new()
var count=0
var metal=0

func _init():
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	snaps.begin(Mesh.PRIMITIVE_TRIANGLES)

func vertex(point: Vector3,raw: Vector2,dye: Color):
	cloth.set_color(dye)
	cloth.set_uv(Vector2(.035,.052)+raw*Vector2(.393,.896))
	cloth.add_vertex(point)
	count+=1

func quad(a: int,b: int,c: int,d: int):
	for index in [a,b,d,b,c,d]: cloth.add_index(index)

func close_cell(row: int):
	quad(count-row-2,count-row-1,count-1,count-2)

func roll(dye: Color,at: Vector3,extent: Vector3,yaw=0.,phase=0.,hem: Color=Color.TRANSPARENT):
	var rot=Basis(Vector3.UP,yaw)
	var m=16
	var n=16
	var tiles=Vector2(4 if extent.x>.18 else 2 if extent.x>.089 else 1,2 if extent.z>.09 else 1)
	var base=count
	# Front and back are sewn together through a ruched six-point turn.
	var border=[]
	for side in [1,-1]:
		for j in n+1:
			var z=2.*j/n-1.
			for i in m+1:
				var x=side*(2.*i/m-1.)
				var edge=maxf(absf(z),absf(x))
				var corner=pow(absf(x*z),4.)
				var w=sin(13.*x-6.*z+phase)*.06+sin(17.*z+8.*x+phase)*.038
				var dent=smoothstep(.5,.94,edge)
				var y=side*(1.-edge*edge*.12-.19*dent-.26*corner)+w*edge
				var vertex_at=Vector3(x*(.944-.048*corner)+.013*sin(z*5.+phase),y,z*(.933-.03*corner)+.023*sin(5.*x+phase))
				var front=side==1 and (j in [1,n-1] or i in [1,m-1])
				var ink=hem if front and hem.a>.01 else dye
				var uv=Vector2(pingpong(tiles.x*i/m,1.),pingpong(tiles.y*j/n,1.))
				vertex(at+rot*(vertex_at*extent*.5),uv,ink.darkened(.13*dent+.14*corner))
				if i and j: close_cell(m+1)
				if side==1 and (i==0 or i==m or j==0 or j==n):
					var order=i if not j else m+j if i==m else 2*m+n-i if j==n else 2*(m+n)-j
					border.append([order,i,j,vertex_at])
	border.sort_custom(func(a,b): return a[0]<b[0])
	var outer=PackedInt32Array()
	var stride=m+1
	for p in border: outer.append(base+p[2]*stride+p[1])
	for k in range(1,5):
		var next=PackedInt32Array()
		var t=1.-.5*k
		for p in border:
			var v=p[3]
			var normal=Vector2(v.x if p[1] in [0,m] else 0.,v.z if p[2] in [0,n] else 0.).normalized()
			if k==4:
				next.append(base+stride*(n+1)+p[2]*stride+m-p[1])
				continue
			var bulge=(1.-t*t)*(.82+.13*sin(p[0]*.8+phase))
			var point=Vector3(v.x+.066*normal.x*bulge,t*v.y,v.z+.083*normal.y*bulge)
			next.append(count)
			var ink=hem if k==2 and hem.a>.01 else dye
			vertex(at+rot*(point*extent*.5),Vector2(float(p[0])/border.size(),float(k)/4.),ink.darkened(.21 if k<=1 or k>=3 else .035))
		for a in outer.size():
			var b=(a+1)%outer.size()
			quad(outer[b],outer[a],next[a],next[b])
		outer=next

func panel(front: Color,points: Array,lift: float,thread: Color):
	var n=10
	for j in n+1:
		var v=float(j)/n
		for i in n+1:
			var u=float(i)/n
			var a: Vector3=points[0].lerp(points[1],u)
			var b: Vector3=points[3].lerp(points[2],u)
			var pt=a.lerp(b,v)
			pt.y+=lift*sin(u*PI)*sin(v*PI)+.00058*cos(7.*u-5.*v)
			var sewn=(i in [1,n-1] or j in [1,n-1])
			var edge=i in [0,n] or j in [0,n]
			var dye=front.lerp(thread,.34) if sewn and (i+j)%2 else front
			vertex(pt,Vector2(u,v)*.77,dye.darkened(.31 if edge else 0.))
			if i and j: close_cell(n+1)

# One continuous strap with turned corners. Straight boxes passed through
# the lower two folds whenever a folded edge projected further than the top.
func bind(x: float,dye: Color):
	var travel=[]
	for corner in [Vector2(1,1),Vector2(-1,1),Vector2(-1,-1),Vector2(1,-1)]:
		var sy=corner.x; var sz=corner.y
		for j in 7:
			var t=j/6. if sy==sz else 1.-j/6.
			var a=t*PI*.5
			var centre=Vector2(.034*sy,.101*sz+.005)
			travel.append(centre+.012*Vector2(sy*cos(a),sz*sin(a)))
		var end=travel.back()
		for j in range(1,9):
			var t=j/9.
			var run=Vector2(end.x*(1.-2.*t),end.y) if sy==sz else Vector2(end.x,.005+(end.y-.005)*(1.-2.*t))
			travel.append(run)
	travel.append(travel[0])
	for j in travel.size():
		var p=travel[j]
		for i in 9:
			var u=float(i)/8.
			var pt=Vector3(x+.023*(u-.5)+.001*sin(p.x*70.),p.x,p.y)
			var edge=i in [0,8]
			var ink=dye.lightened(.35) if i in [1,7] and j%2 else dye
			vertex(pt,Vector2(u,pingpong(j/5.,1.)),ink.darkened(.32 if edge else .035))
			if i and j: close_cell(9)

func stud(at: Vector3,r: float):
	var i=0
	for point in [Vector2(.82,0),Vector2(1,.21),Vector2(.97,.48),Vector2(.68,.46),Vector2(.61,.25),Vector2(.27,.25),Vector2(.19,.1),Vector2(0,.1)]:
		for j in 14:
			var across=Vector2.from_angle(j*TAU/14.)
			snaps.set_uv(Vector2(.5,.5)+across*point.x*.445)
			snaps.set_color(Color("b18e61") if i<4 else Color("634222") if i<6 else Color("251914"))
			snaps.add_vertex(at+Vector3(across.x*point.x,point.y,across.y*point.x)*r)
			if i:
				var b=metal+1 if j<13 else metal-13
				for k in ([metal-14,b-14,metal] if i==7 else [metal-14,b-14,metal,metal,b-14,b]): snaps.add_index(k)
			metal+=1
		i+=1

func finish(parent: Node3D,name: String):
	var node=MeshInstance3D.new()
	node.name=name
	var mesh=ArrayMesh.new()
	for st in [cloth,snaps]:
		if st==snaps and not metal: continue
		var material=StandardMaterial3D.new()
		material.cull_mode=BaseMaterial3D.CULL_DISABLED
		material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		material.vertex_color_use_as_albedo=true; material.vertex_color_is_srgb=true
		material.albedo_texture=WEAVE if st==cloth else BRASS
		material.roughness=.91 if st==cloth else .39
		material.metallic=0. if st==cloth else .55
		st.generate_normals()
		st.set_material(material)
		st.commit(mesh)
	node.mesh=mesh
	parent.add_child(node)

static func laundry_mark(parent: Node3D,at: Vector3,yaw: float,width: float,tilt: float,stub=false):
	var label=MeshInstance3D.new(); label.name="Washer04"
	var mat=StandardMaterial3D.new()
	mat.albedo_texture=TICKET; mat.roughness=.79
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var st=SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 9:
		var v=j/8.
		for i in 7:
			var u=i/6.
			var p=Vector3(u-.5,.024*sin(PI*v)+.063*pow(u,5.)*pow(v,3.),(v-.5)*1.25)
			var uv=Vector2(u,v)
			if stub:
				uv=Vector2(.043,.269)+uv*Vector2(.414,.458)
				if not i or i==6: p.x+=.019*sin(31.*v)
			st.set_uv(uv); st.add_vertex(p*width)
			if i and j:
				var k=7*j+i
				for pos in [k-8,k-7,k-1,k-1,k-7,k]: st.add_index(pos)
	st.generate_normals()
	label.mesh=st.commit(); label.material_override=mat
	parent.add_child(label); label.position=at; label.rotation=Vector3(tilt,yaw,-.07)
