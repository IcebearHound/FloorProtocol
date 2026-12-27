extends "res://scripts/campaign/residential_mesh.gd"
## Offline pattern tools for the two people at the gate. Circles here start
## at the front (+Z); a panel is drawn from its top edge to its bottom edge.
const Rig=preload("res://scripts/campaign/rain_pattern.gd")
const VEIL=5
const ROBE=6
const HAIR=7
const HIDE=8
const WEFT=9
const CAST=10
const ROSIN=Color("845236")
const OXBLOOD=Color("762b20")
const KNOT=Color("a5422a")
const FLAX=Color("a19075")
const COAL=Color("211e21")
const GILT=Color("ba9053")
const GREEN=Color("594a36")
const COPPER=Color("89603c")
const TO_CAMERA=Basis(Vector3.RIGHT,PI*.5)
const FACE_SIZE=Vector2(1774,887)
const CUT_SIZE=Vector2(1536,1024)
static var swatches={}
var ash=false
var skinned=false
var pins=Vector4(Rig.BACK,0.,0.,0.)

func _init(pale=false):
	ash=pale

func surface(finish: int) -> StandardMaterial3D:
	if swatches.has(finish): return swatches[finish]
	var m=super.surface(finish if finish<=GLAZE else PAINT)
	match finish:
		METAL:
			m.metallic=.61; m.roughness=.47
			m.albedo_color=Color("bfac8f")
		HIDE:
			m.uv1_triplanar=true; m.uv1_scale=Vector3.ONE*4.2
			m.roughness=.58; m.metallic_specular=.29
			m.albedo_texture=LINEN
			m.albedo_color=Color(1.85,1.99,2.15)
			Surfaces.relief(m,Surfaces.WEAVE,.16)
	swatches[finish]=m
	return m

func hair_finish() -> ShaderMaterial:
	if not swatches.has(HAIR):
		var material=ShaderMaterial.new()
		material.shader=preload("res://shaders/rain_locks.gdshader")
		swatches[HAIR]=material
	return swatches[HAIR]

func fabric(finish: int) -> ShaderMaterial:
	if not swatches.has(finish):
		var m=ShaderMaterial.new()
		m.shader=preload("res://shaders/rain_weave.gdshader")
		var atlas=preload("res://assets/fieldwork/rain_brocade.png")
		if finish==VEIL: atlas=preload("res://assets/fieldwork/rain_veils.png")
		if finish==ROBE: atlas=preload("res://assets/fieldwork/rain_shrouds.png")
		m.set_shader_parameter("atlas",atlas)
		m.set_shader_parameter("sizing",.00055 if finish==VEIL else .0017)
		m.set_shader_parameter("bronze",finish==CAST)
		swatches[finish]=m
	return swatches[finish]

func bake() -> ArrayMesh:
	var mesh=ArrayMesh.new()
	for finish in sections:
		var st: SurfaceTool=sections[finish]
		if finish==HAIR: st.set_material(hair_finish())
		elif finish in [VEIL,ROBE,WEFT,CAST]: st.set_material(fabric(finish))
		else: st.set_material(surface(finish))
		st.commit(mesh)
	return mesh

# Each vertex blends its two closest joints. Toward the middle of the
# back an increasing share of the weight belongs to the common train.
func pin(anchor: int,other=0,weight=0.,train=0.):
	pins=Vector4(anchor,other,weight,train)

func point(p: Vector3,n: Vector3,c: Color):
	if skinned:
		var limb=1.-pins.w
		tool.set_bones(PackedInt32Array([int(pins.x),int(pins.y),Rig.TRAIN,0]))
		tool.set_weights(PackedFloat32Array([(1.-pins.z)*limb,pins.z*limb,pins.w,0.]))
	super.point(p,n,c)

# Mirrored repeats stay within a single swatch even under minification.
static func swatch(u: float,v: float,right: bool,bottom=false) -> Vector2:
	return Vector2(.013+.474*pingpong(u,1.)+.5*float(right),.012+.476*clampf(v,.0,1.)+.5*float(bottom))

static func tint(c: Color,f: float) -> Color:
	return Color(c.r*f,c.g*f,c.b*f)

static func ridge(x: float) -> float:
	return exp(-x*x)

static func axis(a: float) -> Vector3:
	return Vector3(sin(a),0,cos(a))

# Interpolate the measured cross-sections at their actual heights. The end
# radii are held at the first/last station even for a torn edge.
static func line(rows: Array,y: float) -> Vector3:
	var i=0
	while i<rows.size()-2 and y<rows[i+1][0]: i+=1
	var a=rows[maxi(0,i-1)]; var b=rows[i]
	var c=rows[i+1]; var d=rows[mini(i+2,rows.size()-1)]
	var t=clampf(inverse_lerp(b[0],c[0],y),0.,1.)
	var front=Vector3(b[1],b[2],b[3])
	return front.cubic_interpolate(Vector3(c[1],c[2],c[3]),Vector3(a[1],a[2],a[3]),Vector3(d[1],d[2],d[3]),t)

# The seam is duplicated for UVs but its normal includes both sides.
# Store geometry first, then take derivatives on the wrinkled surface.
func panel(finish: int,cols: int,rows: int,sample: Callable,closed=true,flip=false):
	use(finish)
	var saved=pins
	var stride=cols+1
	var data=[]
	for j in rows+1:
		for i in stride:
			var v: Array=sample.call(float(i)/cols,float(j)/rows)
			if skinned: v.append(pins)
			data.append(v)
	var first=count
	for j in rows+1:
		for i in stride:
			var k=j*stride+i
			var lx=k-1 if i else (k+cols-1 if closed else k)
			var rx=k+1 if i<cols else (k-cols+1 if closed else k)
			var up=k-stride if j else k
			var down=k+stride if j<rows else k
			var dy: Vector3=data[down][0]-data[up][0]
			var dx: Vector3=data[rx][0]-data[lx][0]
			var n=dy.cross(dx).normalized()
			if n.length_squared()<.5: n=Vector3.UP
			var v=data[k]
			if skinned: pins=v[-1]
			if finish in [VEIL,ROBE,WEFT,CAST]: tool.set_uv(v[1])
			point(v[0],-n if flip else n,v[2])
		if j==0: continue
		if not flip:
			join(first+(j-1)*stride,stride,false)
		else:
			for i in cols:
				var k=first+(j-1)*stride+i
				tri(k,k+stride+1,k+1); tri(k,k+stride,k+stride+1)
	pins=saved

func seed_bead(p: Vector3,size: Vector3,dye: Color,finish=METAL,steps=10,rot=Basis.IDENTITY):
	use(finish)
	var start=count
	for i in 7:
		var b=lerpf(.495*PI,-.495*PI,i/6.)
		for j in steps:
			var n=axis(TAU*j/steps)*cos(b)+Vector3.UP*sin(b)
			point(p+rot*(n*size),rot*(n/size).normalized(),dye)
		if i: join(start+(i-1)*steps,steps)
	cap(start,steps,false); cap(count-steps,steps,true)

# Tapered sweep with a frame carried along the path. Used for the twisted
# threads, knuckles, strands of wet hair and flattened cord ends.
func strand(path: PackedVector3Array,radii: PackedFloat32Array,dye: Color,finish=CLOTH,steps=6,flat=1.):
	use(finish)
	var start=count
	var d=(path[1]-path[0]).normalized()
	var x=d.cross(Vector3.UP if absf(d.y)<.94 else Vector3.RIGHT).normalized()
	for j in path.size():
		var tangent=(path[mini(j+1,path.size()-1)]-path[maxi(j-1,0)]).normalized()
		var z=x.cross(tangent).normalized()
		x=tangent.cross(z)
		for i in steps:
			var a=TAU*i/steps
			var r=x*cos(a)+z*sin(a)*flat
			var n=(x*cos(a)+z*sin(a)/flat).normalized()
			point(path[j]+r*radii[j],n,dye)
		if j: join(count-steps*2,steps)
	cap(start,steps,false)
	cap(count-steps,steps,true)

static func curve(path: Array,n=3) -> PackedVector3Array:
	var out=PackedVector3Array()
	for j in path.size()-1:
		var a: Vector3=path[j]; var b: Vector3=path[j+1]
		for k in n:
			out.append(a.cubic_interpolate(b,path[maxi(0,j-1)],path[mini(j+2,path.size()-1)],float(k)/n))
	out.append(path.back())
	return out
