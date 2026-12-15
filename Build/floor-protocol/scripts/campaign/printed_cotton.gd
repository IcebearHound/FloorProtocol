extends RefCounted
## A single cloth surface in house coordinates. The mattress, collision,
## charger, bedside props, remote and bed interaction keep their own anchors.
const PRINT=preload("res://assets/fieldwork/forget_me_not.png")
const CENTER_Z=.917
const HEM=Color("738892")
const IVORY=Color("fcfaf6")
var cloth=SurfaceTool.new()
var count=0

static func install(home: Node3D,visual: Node3D,layer: int):
	var bed=visual.get_node("bed_01") as MeshInstance3D
	var b=new()
	b.retain_frame(bed)
	b.cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	b.cover()
	b.pillow(Vector3(-7.025,4.58,.482),-.06,true)
	b.pillow(Vector3(-7.039,4.59,1.351),.018,false)
	b.cloth.generate_normals()
	var material=StandardMaterial3D.new()
	material.albedo_texture=PRINT
	material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.roughness=.96; material.vertex_color_use_as_albedo=true; material.vertex_color_is_srgb=true
	b.cloth.set_material(material)
	var node=MeshInstance3D.new()
	node.mesh=b.cloth.commit(); node.name="PrintedCotton"; node.layers=layer
	node.visibility_range_end=22.
	home.add_child(node)

func retain_frame(bed: MeshInstance3D):
	# Both old pillows use the same isolated rectangle in the 256px atlas.
	# Remove only their faces on this instance; the other beds share assets.
	var data=bed.mesh.surface_get_arrays(0)
	var indices=data[Mesh.ARRAY_INDEX]; var coords=data[Mesh.ARRAY_TEX_UV]
	var patch=Rect2(.08,.424,.143,.084)
	var kept=PackedInt32Array()
	for i in range(0,indices.size(),3):
		if patch.has_point(coords[indices[i]]) and patch.has_point(coords[indices[i+1]]) and patch.has_point(coords[indices[i+2]]): continue
		for j in 3: kept.append(indices[i+j])
	var mat=bed.get_active_material(0)
	data[Mesh.ARRAY_INDEX]=kept
	var frame=ArrayMesh.new()
	frame.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	frame.surface_set_material(0,mat)
	frame.surface_set_name(0,bed.mesh.surface_get_name(0))
	bed.mesh=frame; bed.set_meta("home_receiver_mesh",frame)

func vertex(p: Vector3,uv: Vector2,color: Color):
	cloth.set_color(color); cloth.set_uv(uv); cloth.add_vertex(p)
	count+=1

func quad(a: int,b: int,c: int,d: int):
	for id in [a,b,c,a,c,d]: cloth.add_index(id)

func cover():
	# Cross sections bend just past the edges; no blanket plane poking
	# through the joinery. Compress the foot beneath the throw and remote.
	var trail=[Vector2(-.971,-.194),Vector2(-.971,-.18),Vector2(-.97,-.171),Vector2(-.967,-.083),Vector2(-.958,-.024),Vector2(-.936,-.004)]
	for i in 37: trail.append(Vector2(-.896+1.792*i/36.,0.))
	for i in range(5,-1,-1): trail.append(trail[i]*Vector2(-1,1))
	var rows=[-7.3,-7.17,-6.87,-6.78,-6.747,-6.729,-6.716,-6.696,-6.68,-6.624,-6.597,-6.584,-6.573,-6.56]
	for i in 27: rows.append(-6.52+1.528*i/26.)
	var width=trail.size()
	for row in rows.size():
		for j in width:
			var z=trail[j].x
			var fold=smoothstep(-6.78,-6.72,rows[row])*(1.-smoothstep(-6.573,-6.52,rows[row]))
			var x=rows[row]+fold*(.041*sin(5.*z+.3)+.025*z)
			var weight=smoothstep(-6.89,-6.68,x)*(1.-smoothstep(-5.867,-5.606,x))
			var side=smoothstep(.85,.97,absf(z))
			var wave=.014*sin(x*7.+4.*z)+.008*sin(x*13.-11.*z)+.007*sin(z*32.+x*7.)
			var height=.003+weight*(.04+wave)*(1.-.71*side)+.026*fold
			var depth=z+side*.01*sin(x*24.+z*3.)+CENTER_Z
			var color=HEM if row in [5,6,10,11] or j in [1,2,width-2,width-3] else IVORY
			var uv=Vector2(x+7.3,z+trail[j].y*signf(z)*-1.+1.18)*.475
			vertex(Vector3(x,4.48+height+trail[j].y,depth),uv,color.darkened(.26*side+.1*(1.-weight)))
			if row and j: quad(count-width-2,count-2,count-1,count-width-1)

func pillow(at: Vector3,yaw: float,slept: bool):
	# Sewn side seam, wrinkles towards the corners, a single head dent.
	# Ring vertices are shared across the seam to keep the normals soft.
	var rot=Basis(Vector3.UP,yaw)*Basis(Vector3.BACK,-.14)
	var rings=[Vector2(.32,-.94),Vector2(.74,-.81),Vector2(.91,-.47),Vector2(.983,-.075),
		Vector2(1.,-.026),Vector2(1.,.026),Vector2(.977,.09),Vector2(.94,.37),
		Vector2(.86,.64),Vector2(.73,.83),Vector2(.56,.935),Vector2(.38,.98),Vector2(.19,.995)]
	const N=48
	var start=count
	for r in rings.size():
		for i in N:
			var a=TAU*i/N
			var x=cos(a); var z=sin(a)
			var scale=pow(pow(x,8.)+pow(z,8.),-.125)*rings[r].x
			var u=x*scale; var v=z*scale
			var seam=sin(9.*a+at.z)*.005+cos(a*16.)*.003
			var y=rings[r].y*.137+seam*scale
			if slept and y>0.: y-=.066*exp(-3.9*((u-.015)*(u-.015)+v*v))
			var tint=(HEM if r in [4,5] else IVORY).darkened(clampf((.085-y)*1.4,0.,.4))
			vertex(at+rot*Vector3(u*(.283+seam),y,v*(.421+seam)),Vector2(.5+u*.26,at.z+v*.39),tint)
		if r==0: continue
		for j in N:
			var k=count-2*N+j; var n=count-2*N+(j+1)%N
			quad(k,n,n+N,k+N)
	for j in range(1,N-1):
		for id in [start,start+j+1,start+j,count-N,count-N+j,count-N+j+1]: cloth.add_index(id)
