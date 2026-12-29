extends Node3D
## The folded coat is made of counterfoils. Its only solid parts are the
## carton, the hardware, and the stitched face last seen on a shoulder.
const Forms=preload("res://shaders/refused_labels.gdshader")
const Stage=preload("res://scripts/campaign/guest_stage.gd")
const T=Stage.Meshwork
const Parts=preload("res://assets/plus_one/hitcher.res")
const BROWN=Color("ac764b")
const EDGE=Color("693a25")
const WHITE=Color("efe4c5")
const INK=Color("271919")
const SEAL=Color("a72313")
var crown
var chest
var loose
var arms=[]
var eye
var lids=[]
var tag
var slip
var pool

static func label(fit,root: Node3D,p: Vector3,words: String,size: float,tint=INK) -> Label3D:
	var ink=fit.print_on(root,p,words,size,tint)
	ink.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return ink

func carton(fit):
	# Worn fold-over box. Five separate surfaces around a real dark hollow.
	var b=T.new()
	b.box(Vector3(0.,.031,0.),Vector3(.451,.06,.346),INK)
	b.box(Vector3(0.,.212,0.),Vector3(.423,.051,.312),Color("211011"))
	for side in [-1,1]:
		b.box(Vector3(0.,.138,.174*side),Vector3(.464,.276,.011),BROWN)
		b.box(Vector3(.225*side,.138,0.),Vector3(.013,.276,.34),BROWN)
		b.box(Vector3(.178*side,.138,.18),Vector3(.024,.274,.002),EDGE)
		b.box(Vector3(.206*side,.138,.18),Vector3(.006,.274,.002),EDGE)
		b.box(Vector3(.182*side,.138,.181),Vector3(.003,.274,.002),Color("ceab64"))
		b.box(Vector3(.233*side,.136,0.),Vector3(.004,.268,.031),Color("e6c88c"))
		for j in 17:
			b.box(Vector3(.224*side,.277,j*.018-.143),Vector3(.012,.002,.007),EDGE)
		var hinge=Stage.branch(self,Vector3(0.,.276,.179*side))
		var flap=T.new()
		flap.box(Vector3(0.,.09,0.),Vector3(.452,.181,.009),Color("b48251"))
		flap.box(Vector3(0.,.174,0.),Vector3(.451,.022,.011),Color("78412c"))
		for j in 26:
			var h=absf(sin(j*57.))*.012
			flap.box(Vector3(-.216+j*.017,.183,0.),Vector3(.014,.006+h,.001),WHITE)
		Stage.prop(flap,hinge,"Fold")
		lids.append([hinge,side])
	b.soft(Vector3(.0,.128,.184),Vector3(.288,.19,.004),.011,WHITE)
	b.box(Vector3(0.,.17,.187),Vector3(.26,.003,.001),SEAL)
	for k in 36:
		b.box(Vector3(-.117+k*.005,.068,.187),Vector3(.001+.003*absf(sin(12.77*k)),.031,.001),INK)
	Stage.prop(b,self,"Kraft")
	label(fit,self,Vector3(.0,.195,.188),"槐荫驿站   ·   退件",.028,SEAL)
	label(fit,self,Vector3(.0,.13,.188),"101   /   壹件",.043)
	label(fit,self,Vector3(.106,.068,.188),"急",.032,SEAL)

static func triangle(st: SurfaceTool,v: Array,uv: Array,color: Color):
	for i in 3:
		st.set_uv(uv[i])
		st.set_color(color)
		st.add_vertex(v[i])

func cloak():
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 56:
		# Different cuts, widths and snags. Anchor at the shoulders so
		# an unrolling end can rise independently of its neighbours.
		var a=k*TAU/28.+.061*float(k/28)
		var dir=Vector3(sin(a),0.,cos(a))
		var across=dir.cross(Vector3.UP)
		var width=.036+.017*sin(412.*k)
		var length=.407+.177*cos(k*18.598)
		var dye=Color(.65+.31*sin(12.31*k),.31+.3*cos(6.17*k),.584+.31*sin(5.14*k))
		var prev=[]
		for j in 13:
			var f=j/12.
			var r=.162+.036*sin(f*8.+k*13.)+.027*float(k/28)
			var at=Vector3(0.,.47-f*length,.0)+dir*r*Vector3(1.31,.0,.723)
			at+=dir*(.024*sin(f*14.+k)+.098*pow(f,2.3))
			at.y+=.023*sin(k*3.+f*2.)
			var pair=[at-across*width,at+across*width]
			if j:
				var g=(j-1)/12.
				triangle(st,[prev[0],pair[0],pair[1]],[Vector2(0,g),Vector2(0,f),Vector2(1,f)],dye)
				triangle(st,[pair[1],prev[1],prev[0]],[Vector2(1,f),Vector2(1,g),Vector2(0,g)],dye)
			prev=pair
	st.generate_normals()
	loose=MeshInstance3D.new()
	loose.mesh=st.commit()
	loose.material_override=ShaderMaterial.new()
	loose.material_override.shader=Forms
	loose.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	loose.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	loose.set_meta("optical_only",true)
	chest.add_child(loose)

static func mask_piece(parent: Node3D,key: String):
	var mask=MeshInstance3D.new()
	mask.mesh=Parts.get_item_mesh(Parts.find_item_by_name(key))
	mask.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mask.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	mask.set_meta("optical_only",true)
	parent.add_child(mask)
	return mask

func build():
	var kit=Stage.Fit.new()
	carton(kit)
	chest=Stage.branch(self,Vector3.UP*.221)
	var b=T.new()
	b.turn(Vector3.ZERO,[Vector2(.12,0.),Vector2(.148,.06),Vector2(.102,.28),Vector2(.16,.445),Vector2(.024,.521)],INK,b.PAINT)
	b.rod(Vector3(0.,.37,0.),Vector3(0.,.712,0.),.059,EDGE,b.GLAZE)
	Stage.prop(b,chest,"FoldedUniform")
	cloak()
	for side in [-1,1]:
		var sleeve=Stage.branch(chest,Vector3(.182*side,.354,.049))
		var roll=T.new()
		roll.turn(Vector3.ZERO,[Vector2(.067,-.049),Vector2(.083,.03),Vector2(.071,.093),Vector2(.051,.23),Vector2(.039,.24)],BROWN,roll.PAINT,11)
		for i in 10:
			var r=.081-.003*i
			roll.turn(Vector3.UP*(.005+i*.023),[Vector2(r,.0),Vector2(r+.002,.013),Vector2(r,.017)],WHITE if i%5 else SEAL,roll.PAINT,11)
		Stage.prop(roll,sleeve,"Sleeve")
		var wrist=Stage.Hand.new()
		sleeve.add_child(wrist)
		wrist.position.y=.289
		wrist.scale=Vector3(side,1.12,1.1)
		wrist.flesh.set_shader_parameter("ambient",.28)
		wrist.flesh.set_shader_parameter("cuff",-.091)
		arms.append([sleeve,wrist,side])
	crown=Stage.branch(chest,Vector3.UP*.637)
	mask_piece(crown,"mask")
	eye=mask_piece(crown,"marble")
	eye.position=Vector3(0.,-.071,.093)
	crown.scale=Vector3.ONE*1.24
	var wrap=T.new()
	for i in 6:
		var a=(i-2.5)*.059
		var fold=Basis(Vector3.BACK,a)
		wrap.box(Vector3(0.,.126+i*.003,.07),Vector3(.21,.034,.022),WHITE if i%3 else SEAL,wrap.PAINT,fold)
		for j in 2:
			wrap.rod(Vector3(.096*(2*j-1),.131,.08),Vector3((.111+.01*sin(i*17.))*(2*j-1),-.042*i,0.),.008,BROWN,wrap.PAINT)
	# Two split pins keep the sheet clear of the relief of the nose
	# until the entire address flips up on its hinge.
	for side in [-1.,1.]:
		wrap.rod(Vector3(side*.069,.128,.077),Vector3(side*.069,.115,.196),.0041,EDGE,wrap.METAL)
	wrap.rod(Vector3(-.097,.115,.196),Vector3(.097,.115,.196),.0041,EDGE,wrap.METAL)
	Stage.prop(wrap,crown,"PackingTwine")
	tag=Stage.branch(crown,Vector3(0.,.115,.196))
	var ticket=T.new()
	ticket.box(Vector3(0.,-.111,0.),Vector3(.197,.221,.002),WHITE)
	for line in [.021,.067,.197]:
		ticket.box(Vector3(0.,-line,.0014),Vector3(.18,.002,.001),SEAL)
	for i in 29:
		ticket.box(Vector3(-.078+i*.0054,-.177,.0014),Vector3(.001+.003*absf(sin(21.13*i)),.025,.001),INK)
	Stage.prop(ticket,tag,"Waybill")
	slip=label(kit,tag,Vector3(0.,-.043,.0024),"随 行 壹 人",.025,SEAL)
	label(kit,tag,Vector3(0.,-.112,.0024),"101",.079)
	pool=kit.light(chest,Vector3(-.07,.72,.48),Color("ffd096"),.33,1.326)
	kit.free()

func pose(t: float,unseal: float,age: float,attention: Vector3):
	var turn=smoothstep(.027,.44,age)
	var down=smoothstep(1.89,3.06,age)
	var lifted=unseal*(1.-down)
	var cough=exp(-pow((age-.49)*5.,2.))
	var peek=smoothstep(.0,.76,lifted)
	var breath=.037*sin(t*3.51)
	var shake=.058*sin(t*27.)*cough
	for flap in lids: flap[0].rotation.x=flap[1]*lerpf(-1.542,.93+.044*sin(t*7.),smoothstep(.0,.26,lifted))
	chest.visible=lifted>.02
	chest.scale=Vector3(lerpf(.62,1.,peek),maxf(.008,lifted*(1.+breath)),lerpf(.53,1.,peek))
	chest.rotation.x=.12+.082*sin(t*1.94)+.15*cough
	chest.rotation.z=breath+shake
	var seek=attention-Vector3(0.,.893,.18)
	crown.rotation.y=clampf(atan2(seek.x,maxf(.01,seek.z)),-.76,.76)
	crown.rotation.z=-.15+.12*cos(t*3.11)+shake+.53*turn
	crown.rotation.x=clampf(-atan2(seek.y,Vector2(seek.x,seek.z).length()),-.42,.48)+.071*sin(t*4.1)
	tag.rotation.x=-(.09+.051*sin(t*4.1)+1.46*turn+.64*cough)
	eye.rotation=Vector3(breath*2.,.2*sin(t*3.1),shake)
	eye.scale.y=.91-.41*smoothstep(.92,1.,sin(t*2.38))
	for row in arms:
		var side=row[2]
		var hand_t=t+side
		row[0].rotation=Vector3(.84+.19*sin(hand_t*2.2)+.46*cough,-side*.23,side*(.73+breath+.19*turn))
		row[1].rotation.x=-.77-.133*sin(hand_t*4.1)
		row[1].reach(hand_t,.32+.26*sin(hand_t*4.31)+.25*cough,.77,turn)
	loose.material_override.set_shader_parameter("unpack",Vector3(t,lifted,cough))
	pool.light_energy=lifted*(.27+breath+.21*cough)
