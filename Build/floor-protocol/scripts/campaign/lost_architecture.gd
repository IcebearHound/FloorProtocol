extends "res://scripts/campaign/residential_mesh.gd"
## One instanced bay per location. The two ends meet exactly, including
## masonry joints, overhead wires and the pitch of the stair rail.
const Path=preload("res://scripts/campaign/lost_stride.gd")
const LIT=5
const WALL=6
const WET=7
const DEPTH_TAG=8
const CONCRETE=preload("res://assets/library/residential_surfaces/Concrete033_2K_Color.jpg")
const PLASTER=preload("res://assets/fieldwork/rain_limewash.png")
const ZINC=preload("res://assets/fieldwork/old_zinc.png")
const JADE=Color("46605a")
const RUST=Color("99412e")
const STEEL=Color("828883")
const ASH=Color("343937")
const SOOT=Color("171d1e")
const BONE=Color("d4c8ac")
const CORD=Color("bc2718")
const SIGNAL=Color("ff5530")
const ICE=Color("c4efe1")
const H=Path.RISE*8.
const STEP=Path.GOING
const L=Path.FLIGHT
const Z=-Path.STOP
const ORANGE=Color("ffb859")

func surface(finish: int) -> StandardMaterial3D:
	if finish==DEPTH_TAG:
		return enamel_print(preload("res://assets/fieldwork/half_landing/depth_07.png"),.46)
	if finish==LIT:
		var lit=StandardMaterial3D.new()
		lit.vertex_color_use_as_albedo=true
		lit.vertex_color_is_srgb=true
		lit.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		return lit
	var m=super.surface(PAINT if finish in [WALL,WET] else finish)
	if finish in [WALL,WET,METAL]:
		m.albedo_texture=PLASTER if finish==WALL else ZINC if finish==METAL else CONCRETE
		m.uv1_triplanar=true
		m.uv1_scale=Vector3.ONE*(.65 if finish==WALL else .46)
		m.albedo_color=Color(1.56,1.55,1.55)
		m.metallic=.32 if finish==METAL else 0.
		m.roughness=.81 if finish==WALL else .49 if finish==METAL else .23
	return m

# Baked front faces share the same mesh as their fittings. +Z faces the
# reader; the reverse of a hanging sign is separate, never mirrored text.
func transfer(at: Vector3,size: Vector2,finish: int):
	use(finish)
	var first=count
	for uv in [Vector2(0,1),Vector2.ZERO,Vector2.RIGHT,Vector2.ONE]:
		tool.set_uv(uv)
		point(at+Vector3((uv.x-.5)*size.x,(.5-uv.y)*size.y,0.),Vector3.BACK,Color.WHITE)
	tri(first,first+1,first+2)
	tri(first,first+2,first+3)

static func enamel_print(image: Texture2D,glow: float) -> StandardMaterial3D:
	var mat=StandardMaterial3D.new()
	mat.albedo_texture=image
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.texture_repeat=false
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold=.5
	mat.roughness=.53
	mat.metallic_specular=.19
	mat.emission_enabled=true
	mat.emission_texture=image
	mat.emission=Color.WHITE
	mat.emission_energy_multiplier=glow
	return mat

func slippers():
	# Shared with the fourth tread at home. The open heel and the piping
	# across the instep make the turn legible even in silhouette.
	for s in [-1,1]:
		pose=Transform3D(Basis(Vector3.UP,s*.062),Vector3(s*.096,0.,s*.053))
		soft(Vector3(0,-.006,0),Vector3(.147,.035,.312),.069,Color("731d14"))
		soft(Vector3(0,.011,0),Vector3(.144,.012,.307),.068,Color("c34427"))
		soft(Vector3(0,.017,0),Vector3(.124,.009,.286),.061,Color("562022"),CLOTH)
		var binding=PackedVector3Array()
		use(CLOTH)
		for j in 8:
			var a=j*PI/16.
			for k in 13:
				var b=(12-k)*PI/12.
				var normal=Vector3(cos(b)*cos(a),sin(b)*cos(a),sin(a))
				var p=Vector3(.072*normal.x,.012+.098*normal.y,-.008+.158*normal.z)
				point(p,normal,Color("e33721").darkened(.18*absf(normal.x)))
				if j==0: binding.append(p)
			if j>0: join(count-26,13,false)
		var toe=count
		point(Vector3(0,.012,.15),Vector3.BACK,Color("e33721"))
		for k in 12: tri(toe-13+k,toe-12+k,toe)
		sweep(binding,.006,Color("f2b579"),CLOTH)
	pose=Transform3D.IDENTITY

func shaft():
	var span=Path.SHAFT
	for i in 16:
		var r=Basis(Vector3.UP,TAU*i/16.)
		box(r*Vector3(0,span*.5,-1.12),Vector3(.46,span,.12),Color("76746b") if i%2 else Color("887d6f"),WET,r)
		box(r*Vector3(0,.046,-1.026),Vector3(.425,.095,.075),RUST if i%3 else STEEL,METAL,r)
		box(r*Vector3(0,.048,-.986),Vector3(.037,.038,.024),BRASS,METAL,r)
	for side in [-1,1]:
		var rail=Vector3(side*.393,0,-.64)
		rod(rail,rail+Vector3.UP*span,.036,STEEL)
		for y in [.17,span-.17]:
			var pin=rail+Vector3.UP*y
			rod(pin,pin-Vector3.BACK*.42,.023,RUST)
			box(pin,Vector3(.107,.069,.103),RUST,METAL)
		var pipe=Vector3(.77*side,0,-.415)
		rod(pipe,pipe+Vector3.UP*span,.067,JADE if side<0 else RUST)
		for height in [.33,1.47]:
			rod(pipe+Vector3.UP*height,pipe+Vector3.UP*(height+.09),.091,STEEL)
	for i in 7:
		var at=Vector3(0,i*Path.RUNG,-.64)
		rod(at-Vector3.RIGHT*.394,at+Vector3.RIGHT*.394,.023,Color("ae9278"))
		for side in [-1,1]:
			for rib in 3:
				var grip=at+Vector3.RIGHT*side*(.237+rib*.021)
				rod(grip,grip+Vector3.RIGHT*.011,.028,ASH)
	# A real knot on every seventh rung. Broken strands disappear behind
	# the canary-coloured maintenance tag at the same place each time.
	for k in 6:
		var wrap=Vector3(-.2+.014*k,0,-.64)
		rod(wrap,wrap+Vector3.RIGHT*.015,.037,CORD,CLOTH)
	sweep(PackedVector3Array([Vector3(-.14,0,-.607),Vector3(-.1,-.093,-.59),Vector3(-.18,-.184,-.617),Vector3(-.14,-.267,-.601)]),.011,CORD,CLOTH)
	for x in [-.087,.199]:
		rod(Vector3(x,-.14,-1.08),Vector3(x,-.14,-.816),.021,STEEL)
	soft(Vector3(.056,-.14,-.818),Vector3(.344,.032,.145),.031,RUST,METAL,Basis(Vector3.RIGHT,PI*.5))
	transfer(Vector3(.056,-.14,-.799),Vector2(.36,.18),DEPTH_TAG)
	# The front wall is less than a metre away; every clamp casts a rim.
	for x in [-.292,.292]:
		box(Vector3(x,1.04,-.933),Vector3(.124,.565,.12),ASH,METAL)
		box(Vector3(x,1.04,-.851),Vector3(.07,.467,.072),SIGNAL if x>0. else ICE,LIT)
		for i in 5:
			box(Vector3(x,.84+.1*i,-.808),Vector3(.122,.009,.026),SOOT,METAL)
	for i in 3:
		var wire=PackedVector3Array()
		for j in 13:
			wire.append(Vector3(-.621+i*.027+.045*sin(TAU*j/12.),span*j/12.,-.737))
		sweep(wire,.014,SOOT)

func sleeve():
	# Continue the wrist to the edge of the first-person camera, so that
	# releasing a rung never exposes the end cap of the stock hand mesh.
	var cuff=Vector3(0,-.198,0)
	rod(cuff,cuff+Vector3(0,-.061,0),.067,Color("354341"),CLOTH,14)
	var elbow=cuff+Vector3(.34,-.39,.685)
	rod(cuff+Vector3(0,-.058,0),elbow,.079,Color("253237"),CLOTH,14)
	rod(cuff+Vector3(0,-.064,.004),cuff+Vector3(0,-.078,.008),.08,Color("686952"),CLOTH,14)
