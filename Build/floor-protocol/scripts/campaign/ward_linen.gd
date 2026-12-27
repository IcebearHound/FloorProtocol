extends RefCounted
## One fitter per SAFE-07 build. The live bed instances retain the meshes
## after fitting; the clinic's packed bed and all of its caches stay intact.
const WEAVE=preload("res://assets/library/residential_surfaces/Fabric028_2K_Color.jpg")
const RELIEF=preload("res://assets/library/residential_surfaces/Fabric028_2K_Normal.jpg")
const WASH=Color("94bad7")
const CASE=Color("efe9dc")
const CUFF=Color("dee9e6")
const STRIPE=Color("628fa2")
# bed.scn has one draw surface. Only the cover (280 faces) and pillow
# (672) are contiguous, disconnected islands. The four lower LODs and
# the shadow mesh keep the same ordering. Verified by qa_ward_linen.
# [source triangles, first cloth triangle, first retained triangle after]
const CUT=[[18488,17356,18308],[10544,9844,10420],[5272,4924,5196],[2636,2492,2600],[1318,1230,1282]]
const STYLE=[0,1,2,0,1,2,0,1]
var frame: ArrayMesh
var bolts={}
var cloth: StandardMaterial3D
var st: SurfaceTool
var count=0
var pattern=[]
var pillow_start=0

static func trim(mesh: ArrayMesh,vertices: int) -> ArrayMesh:
	if not mesh or mesh.get_surface_count()!=1 or mesh.surface_get_array_len(0)!=vertices: return null
	var surfaces=mesh.get("_surfaces").duplicate(true)
	var s=surfaces[0]
	if s.get("lods",[]).size()!=2*(CUT.size()-1): return null
	for level in CUT.size():
		var span=CUT[level]
		var bytes: PackedByteArray=s.index_data if not level else s.lods[2*level-1]
		if bytes.size()!=6*span[0]: return null
		var keep=bytes.slice(0,6*span[1])
		keep.append_array(bytes.slice(6*span[2]))
		if not level:
			s.index_data=keep; s.index_count=keep.size()/2
		else: s.lods[2*level-1]=keep
	var output=ArrayMesh.new()
	output.set("_surfaces",surfaces)
	output.resource_name=mesh.resource_name
	return output

func fit(bed: Node3D,slot: int):
	if bed.has_node("WardLinen"): return
	var base=bed.get_child(0) as MeshInstance3D
	if not frame:
		var original=base.mesh as ArrayMesh
		var rails=trim(original,13860)
		var shadows=trim(original.shadow_mesh,9310) if original else null
		if not rails or not shadows:
			push_warning("Unexpected bed.scn layout; leaving original covers intact")
			return
		frame=rails
		frame.shadow_mesh=shadows
		cloth=StandardMaterial3D.new()
		cloth.vertex_color_use_as_albedo=true; cloth.vertex_color_is_srgb=true
		cloth.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		# Remove the brown cast from the survey swatch before vat dyeing.
		cloth.albedo_color=Color(2.08,2.16,2.55)
		cloth.albedo_texture=WEAVE
		cloth.normal_enabled=true; cloth.normal_texture=RELIEF; cloth.normal_scale=.22
		cloth.roughness=.91; cloth.metallic_specular=.18
		cloth.diffuse_mode=BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
		st=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		blanket(); pillow_start=count
		pillow()
		st.generate_normals(); st.generate_tangents()
		pattern=st.commit_to_arrays()
		st=null
	var style=STYLE[slot]
	if not bolts.has(style):
		# Same sewing pattern. Leave the foot tucked in when the nurse
		# turns the cover farther down; the pillow slips independently.
		var arrays=pattern.duplicate()
		var pts: PackedVector3Array=pattern[Mesh.ARRAY_VERTEX]
		var shorter=[0.,.055,.029][style]
		var tuck=Transform3D(Basis.from_scale(Vector3(1.,1.,1.-shorter)),Vector3.BACK*(.94*shorter))
		var slip=Transform3D(Basis.IDENTITY,[Vector3.ZERO,Vector3(-.018,0,.018),Vector3(.064,0,.001)][style])
		pts=tuck*pts.slice(0,pillow_start)+slip*pts.slice(pillow_start)
		arrays[Mesh.ARRAY_VERTEX]=pts
		var dressing=ArrayMesh.new()
		dressing.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		dressing.surface_set_material(0,cloth)
		bolts[style]=dressing
	base.mesh=frame
	var linen=MeshInstance3D.new()
	linen.name="WardLinen"; linen.mesh=bolts[style]
	# Work in the fitted bed's metres: the new surface meets the existing
	# mattress at y=.68822 and tucks inside both rails at x=±.52123.
	linen.scale=Vector3(-1. if style==1 else 1.,1.,1.)/bed.scale
	linen.layers=base.layers; linen.cast_shadow=base.cast_shadow
	bed.add_child(linen)

func point(p: Vector3,uv: Vector2,dye: Color):
	st.set_color(dye); st.set_uv(uv*2.25); st.add_vertex(p)
	count+=1

func cell(a: int,b: int,c: int,d: int):
	st.add_index(a); st.add_index(b); st.add_index(d)
	st.add_index(b); st.add_index(c); st.add_index(d)

static func ridge(distance: float) -> float:
	var v=distance/.052
	return exp(-v*v)-.56*exp(-1.5*(v+1.31)*(v+1.31))

func blanket():
	var phase=.15
	# From the dark tucked edge up the roll and across the mattress.
	const HALF=[0.,.049,.098,.147,.196,.245,.294,.343,.392,.441,.48,.493,.507,.518,.515]
	for i in range(1-HALF.size(),HALF.size()):
		var x: float=HALF[absi(i)]*signi(i)
		var u=x/.518
		var corner=pow(absf(u),6.)
		var slack=sin(8.*x+phase)
		var head=-.467+.024*slack+.027*u
		var turn=head+.155+.022*cos(6.*x+phase)-.027*u
		var foot=.939-.036*corner
		var side=maxi(0,absi(i)-10)
		var fall: float=[0.,.004,.014,.039,.071][side]
		var full: float=[1.,.95,.76,.38,.05][side]
		var gather=full*(.0036*slack+.002*sin(31.*x+phase))
		var fold=.738+gather+.006*sin(15.*x+phase)*full-fall
		var edge=sin(7.*x+phase)*.049
		var crease=.19-.47*x+edge
		var knee=.43+.45*x-edge
		var pull=.824-.21*absf(u)
		var start=count
		# First the white sheet wrapping back over the blanket, with two
		# narrow woven selvages. The rolled lip doubles back on itself.
		var path=PackedFloat32Array([head+.008,head-.002,head-.007,head,head+.018,turn-.052,turn-.046,turn-.04,turn-.034,turn-.03,turn-.026,turn-.021,turn-.009,turn,turn+.003,turn-.003,turn-.012])
		const ROLL=[-.065,-.037,-.019,-.005,0.,.002,.002,.001,.002,.002,.001,.002,.004,.002,-.005,-.012,-.018]
		const EDGE=[.36,.25,.12,.04,0.,0.,0.,0.,0.,0.,0.,0.,0.,.04,.13,.32,.46]
		var length=0.
		var prev=Vector3.ZERO
		for j in path.size():
			var dye=STRIPE if j in [6,9] else CUFF
			var p=Vector3(x,fold+ROLL[j]*full,path[j])
			if j==0: p.y=minf(p.y,.678-.041*corner)
			else: length+=p.distance_to(prev)
			point(p,Vector2(x,length),dye.darkened(EDGE[j]+.13*(1.-full)))
			prev=p
		# Long diagonal tension creases from alternating rails; softer folds
		# converge under the weight of the sheet at each hospital corner.
		for j in 29:
			var t=j/29.
			var z=lerpf(turn+.006,foot-.017,t)
			var lift=.018*ridge(z-crease)*smoothstep(-.34,.29,x)
			lift+=.017*ridge(z-knee)*(1.-smoothstep(-.31,.29,x))
			lift+=.014*ridge(z-pull)*u*u
			lift+=.004*sin(18.*z+8.*x+phase)+.003*sin(28.*x+3.*sin(6.*z+phase))
			lift-=.011*exp(-18.*(x*x+(z-.22)*(z-.22)))
			var y=.726-fall+full*lift
			var shade=.10*(1.-full)+clampf(-lift*6.,-.045,.15)
			if not j:
				y=minf(y,fold-.019*full)
				shade+=.19
			point(Vector3(x,y,z),Vector2(x,length+.012+z-turn),WASH.darkened(shade))
		for j in 4:
			var y=.726-fall-[.003,.013,.034,.072][j]*full
			point(Vector3(x,y,foot+[0.,.006,.007,.001][j]),Vector2(x,length+.012+foot-turn+.016*j),WASH.darkened(.045*j+.14*(1.-full)))
		var stride=count-start
		if start:
			for k in range(start,count-1): cell(k-stride,k,k+1,k+1-stride)

func pillow():
	var at=Transform3D(Basis(Vector3.UP,-.061),Vector3(-.021,0,-.768))
	const XS=[-1.,-.955,-.89,-.79,-.67,-.54,-.41,-.28,-.14,0.,.14,.28,.41,.54,.65,.705,.717,.735,.76,.83,.91,.967,1.]
	var w=XS.size()
	var rings=[]
	for j in 11:
		var v=j/5.-1.
		for i in w:
			var u: float=XS[i]
			var corner=pow(u*v,4.)
			var edge=1.-(1.-pow(u,4.))*(1.-pow(v,4.))
			var pleat=.0034*sin(23.*u+8.*v)+.0024*sin(12.*v-6.*u)
			var x=.316*u*(1.-.057*corner)+pleat*u*u
			var z=.158*v*(1.-.084*corner)+.004*sin(11.*u)*v*v
			var hollow=exp(-7.*pow(u+.08,2.)-3.3*v*v)
			var y=.781-.045*edge-.036*hollow-.009*corner+pleat*edge
			if i==16: y-=.003
			var p=Vector3(x,y,z)
			var ink=Color("93abb0") if i==16 else CASE
			point(at*p,Vector2(x,z),ink.darkened(.11*hollow+.09*edge))
			var k=count-1
			if i and j: cell(k-w-1,k-w,k,k-1)
			if not i or not j or i==w-1 or j==10:
				var order=i if not j else w-1+j if i==w-1 else w+9+w-1-i if j==10 else 2*(w+9)-j
				rings.append([order,k,p])
	rings.sort_custom(func(a,b):return a[0]<b[0])
	# The perimeter seam sits just proud of the compressed lower half.
	const BULGE=[.008,.009,.014,.013,.009,-.003]
	const LOSS=[.21,.34,.38,.445,.60,1.]
	const STRAND=[.011,.017,.022,.026,.032,.055]
	for j in 6:
		var begin=count
		for entry in rings:
			var p: Vector3=entry[2]
			var normal=Vector3(pow(p.x/.316,5.),0.,pow(p.z/.158,5.)).normalized()
			var q: Vector3=p+normal*BULGE[j]
			q.y=lerpf(p.y,.685,LOSS[j])
			var seam=p+normal*STRAND[j]
			point(at*q,Vector2(seam.x,seam.z),STRIPE if j in [2,3] else CASE.darkened(.13+.045*j))
		for i in rings.size():
			var next=(i+1)%rings.size()
			cell(rings[next][1],rings[i][1],begin+i,begin+next)
		for i in rings.size(): rings[i][1]=begin+i
