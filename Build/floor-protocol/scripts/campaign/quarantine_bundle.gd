extends "res://scripts/tailor_folds.gd"
## Garage wrapping canvas. Same compressed folds at the floor, in the
## player's palms and under the inspection light. Local y=0 touches ground.
const Tools=preload("res://scripts/campaign/casting_surface.gd")
const FLAX=Color("b9c8a7")
const GUSSET=Color("849687")
const TAPE=Color("de985a")
const EDGE=Color("5d392e")
const HALF=.229
const BAND=.127
const BELLY=.111
const CRADLE=.86
const SEAM=-.48

static func power(x: float,gamma: float) -> float:
	return signf(x)*pow(absf(x),gamma)

static func skin(s: float,a: float) -> Vector3:
	var x=s*HALF
	var pinch=exp(-pow(absf((absf(x)-BAND)/.022),2.))
	var high=.54+.46*cos(s*2.35)
	var radius=pow(maxf(0.,1.-pow(absf(s),5.)),.46)
	var folds=sin(9.*a+3.*s)+.64*sin(13.*a-7.*s)+.38*sin(18.*a+11.*s)
	var wrinkle=folds*(.003+.003*absf(s))+.003*sin(9.*s-4.*a)
	var y=power(cos(a),.73)
	var z=power(sin(a),.69)
	var bottom=1.-smoothstep(-1.,-.63,y)
	var f=radius*(1.-.09*pinch)
	var off=(wrinkle-.008*s+.012*sin(s*3.))*(1.-bottom)*radius
	var p=Vector3(x,BELLY+y*f*(.092+.022*high)+off,z*f*(.131+wrinkle)+.009*sin(2.35*s))
	p.y=maxf(0.,p.y)
	return p

func wrapping():
	var m=56; var n=72
	for j in n+1:
		var a=j*TAU/n+SEAM
		cloth.set_uv2(Vector2(a,0))
		for i in m+1:
			var s=2.*i/m-1.
			var v=skin(s,a)
			var dye=FLAX.lerp(GUSSET,.25+.15*cos(a*3.)+.28*s*s)
			dye=dye.darkened(.17*pow(absf(s),4.)+.18*(1.-smoothstep(.0,.09,v.y)))
			if j in [0,1,n-1,n]: dye=GUSSET.darkened(.13)
			if i in [4,5,m-4,m-5]: dye=dye.darkened(.14)
			vertex(v,Vector2(pingpong(i/9.,1.),pingpong(j/6.,1.)),dye)
			if i and j: close_cell(m+1)
	cloth.set_uv2(Vector2(0,1))
	for end in [-1.,1.]:
		roll(GUSSET,Vector3(end*.214,.108,.01*end),Vector3(.064,.074,.118),end*.29,1.,FLAX)
	cloth.set_uv2(Vector2(0,2))
	# Hem of the overlap that tucks beneath both of the bindings.
	for j in 4:
		for i in m+1:
			var s=1.88*i/m-.94
			var p=skin(s,SEAM+.033*j)+Vector3(0,.004,-.002)
			vertex(p,Vector2(pingpong(i/9.,1.),j*.06),[GUSSET.darkened(.39),FLAX,FLAX,GUSSET][j])
			if i and j: close_cell(m+1)

static func stitch(x: float,a: float,extra:=.004) -> Vector3:
	var v=skin(x/HALF,a)
	var up=Vector3(0,cos(a),sin(a))
	v+=up*extra
	v.y=maxf(0.,v.y)
	return v

static func foot(side: float) -> Vector3:
	var a=PI+CRADLE
	return stitch(side*BAND,a,.0055*absf(sin(a*.5+PI*.5))+.002)

func sew_band(x: float):
	# The ochre seal squeezes the very same cloth surface. Close each
	# loop on the underside, under the palm, not over the folded hem.
	for j in 73:
		var a=PI+j*TAU/72.
		cloth.set_uv2(Vector2(fposmod(a,TAU),3))
		for i in 9:
			var u=i*.125
			var p=stitch(x+(u-.5)*.028,a,.0055*absf(sin(a*.5+PI*.5))+.002)
			var dye=TAPE
			if i==0 or i==8: dye=EDGE
			elif i in [1,7]: dye=Color("ffc568") if j%2 else Color("efa14c")
			elif j in [9,11,58,60]: dye=EDGE
			vertex(p,Vector2(.15*u,pingpong(j*.28,1.)),dye)
			if i and j: close_cell(9)

func seal(press):
	for side in [-1.,1.]:
		var x=side*BAND
		sew_band(x)
		# Stamped steel slide and a returned webbing end.
		var f=stitch(x,0.,.01)
		press.pose=Transform3D(Basis(Vector3.RIGHT,-.11),f)
		for s in [-1.,1.]:
			press.rod(Vector3(s*.016,0,-.02),Vector3(s*.016,0,.02),.0027,Color.WHITE,press.ZINC)
			press.rod(Vector3(-.016,0,s*.018),Vector3(.016,0,s*.018),.0027,Color.WHITE,press.ZINC)
		press.rod(Vector3(-.016,0,0),Vector3(.016,0,0),.003,Color.WHITE,press.COPPER)
		press.pose=Transform3D.IDENTITY
		var start=stitch(x,-.16,.008)
		var last=stitch(x,-.77,.010)
		panel(TAPE,[start+Vector3(-.012,0,0),start+Vector3(.012,0,0),last+Vector3(.015,0,-.003),last+Vector3(-.008,0,-.005)],.007,EDGE)
	# A red X over the fold. No food, medical or parcel label.
	for side in [-1.,1.]:
		for j in 27:
			var t=j/26.
			cloth.set_uv2(Vector2(t if side<0. else 1.+t,4))
			var a=lerpf(-.75,.5,t)
			for i in 4:
				var v=i/3.
				var x=side*lerpf(-.081,.081,t)+(v-.5)*.028
				var at=stitch(x,a,.009+.0025*side)
				vertex(at,Vector2(v*.21,pingpong(t*2.,1.)),Color("742e22") if i in [0,3] else Color("d95128"))
				if i and j: close_cell(4)

func assemble() -> Node3D:
	var node=Node3D.new(); node.name="QuarantineBundle"
	wrapping()
	var press=Tools.new()
	seal(press)
	finish(node,"FoldedShroud")
	press.attach(node,"SealSlides")
	return node

static func used_sheet() -> Node3D:
	var node=Node3D.new(); node.name="SoiledSheet"
	var textile=preload("res://scripts/tailor_folds.gd").new()
	for i in 3:
		var dye=[GUSSET,FLAX,GUSSET][i]
		textile.roll(dye,Vector3(.006*i,-.028+i*.029,.009*sin(i*3.7)),Vector3(.442,.034,.322),.061-.064*i,2.31*i,EDGE)
	textile.panel(Color("a8987d"),[Vector3(-.19,.045,-.13),Vector3(.063,.051,-.126),Vector3(.21,.05,.11),Vector3(-.025,.05,.13)],.012,Color("917551"))
	textile.panel(Color("834936"),[Vector3(-.13,.056,-.102),Vector3(-.109,.059,-.1),Vector3(-.028,.067,-.017),Vector3(-.056,.068,-.022)],.003,Color("763c34"))
	textile.finish(node,"StainedTurn")
	return node

# Only the floor copy ever runs this shader. Record the fold angle in
# UV2; moving it never regenerates a mesh or consumes a second item.
static func cinch_at(node: Node3D,f: float):
	var cloth_mesh=node.get_node("FoldedShroud")
	node.get_node("SealSlides").visible=f>=.87
	if f>=1.:
		cloth_mesh.material_override=null
		return
	if not cloth_mesh.material_override:
		var fold=ShaderMaterial.new()
		fold.shader=preload("res://shaders/isolation_canvas.gdshader")
		fold.set_shader_parameter("weave",WEAVE)
		cloth_mesh.material_override=fold
		cloth_mesh.extra_cull_margin=.37
	cloth_mesh.material_override.set_shader_parameter("cinch",f)
