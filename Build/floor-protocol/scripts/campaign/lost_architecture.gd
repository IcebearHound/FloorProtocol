extends "res://scripts/campaign/residential_mesh.gd"
## One instanced bay per location. The two ends meet exactly, including
## masonry joints, overhead wires and the pitch of the stair rail.
const Path=preload("res://scripts/campaign/lost_stride.gd")
const LIT=5
const WALL=6
const WET=7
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

func sleeve():
	# Continue the wrist to the edge of the first-person camera, so that
	# releasing a rung never exposes the end cap of the stock hand mesh.
	var cuff=Vector3(0,-.198,0)
	rod(cuff,cuff+Vector3(0,-.061,0),.067,Color("354341"),CLOTH,14)
	var elbow=cuff+Vector3(.34,-.39,.685)
	rod(cuff+Vector3(0,-.058,0),elbow,.079,Color("253237"),CLOTH,14)
	rod(cuff+Vector3(0,-.064,.004),cuff+Vector3(0,-.078,.008),.08,Color("686952"),CLOTH,14)
